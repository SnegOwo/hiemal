use seahash::SeaHasher;
use std::collections::{HashMap, HashSet};
use std::error::Error;
use std::hash::Hasher;
use std::sync::{Arc, Mutex};

use crate::model::{
    Anime, AnimeLink, AnimeQuery, Edge, RelatedAnime, RelationType,
};

use crate::config::Config;
use crate::model_dto::{ContentGraphDTO, ContentNodeDTO};
use async_recursion::async_recursion;
use chrono::{DateTime, Utc};
use futures::{stream, StreamExt};

pub struct AnimeService {
    pub config: Config,
    pub mal_api: crate::mal_api::MalAPI,
    pub cache_service: crate::cache_service::CacheService,
    pub anime_link_service: crate::anime_link_service::AnimeLinkService,
}

impl AnimeService {
    pub async fn get_related_anime(&self, id: i64) -> Result<ContentGraphDTO, Box<dyn Error>> {
        let mut graph = ContentGraphDTO {
            nodes: HashSet::new(),
            edges: Vec::new(),
        };
        self.get_related_anime_with_graph(id, &mut graph, false, true)
            .await?;
        return Ok(graph);
    }

    #[async_recursion]
    pub async fn get_related_anime_with_graph(
        &self,
        id: i64,
        graph: &mut ContentGraphDTO,
        from_cache: bool,
        include_others: bool,
    ) -> Result<(), Box<dyn Error>> {
        let anime = self.get_anime_by_id(id, from_cache).await.unwrap();
        graph.nodes.insert(anime.clone().into());

        let unvisited_edges = self.filter_by_nodes(
            self.get_unvisited_edges(id, anime.related_anime.clone(), include_others),
            &graph.nodes,
        );

        let combined_edges: Arc<Mutex<Vec<Edge>>> = Arc::new(Mutex::new(Vec::new()));
        let combined_anime: Arc<Mutex<Vec<ContentNodeDTO>>> = Arc::new(Mutex::new(Vec::new()));

        stream::iter(unvisited_edges.clone())
            .for_each_concurrent(5, |edge| {
                let combined_edges = Arc::clone(&combined_edges);
                let combined_anime = Arc::clone(&combined_anime);
                async move {
                    let (anime, edges_from_id) = self.get_edges_from_id(edge.target).await;
                    let mut combined_edges = combined_edges.lock().unwrap();
                    combined_edges.extend(edges_from_id);
                    combined_anime.lock().unwrap().push(anime.clone().into());
                }
            })
            .await;

        graph
            .edges
            .extend(unvisited_edges.iter().map(|e| e.clone().into()));
        graph
            .nodes
            .extend(combined_anime.lock().unwrap().clone().into_iter());
        let filter_by_nodes =
            self.filter_by_nodes(combined_edges.lock().unwrap().clone(), &graph.nodes);

        for edge in filter_by_nodes.iter() {
            graph.edges.push(edge.clone().into());
            let _ = self
                .get_related_anime_with_graph(edge.target, graph, true, false)
                .await;
        }
        return Ok(());
    }

    async fn get_edges_from_id(&self, id: i64) -> (Anime, Vec<Edge>) {
        let anime = self.get_anime_by_id(id, true).await.unwrap();
        let vec = anime.related_anime.clone();
        (anime, self.get_unvisited_edges(id, vec, false))
    }

    fn get_unvisited_edges(
        &self,
        id: i64,
        related_anime: Option<Vec<RelatedAnime>>,
        include_others: bool,
    ) -> Vec<Edge> {
        let mut unvisited_edges: Vec<Edge> = Vec::new();
        if related_anime.is_some() {
            unvisited_edges.extend(
                related_anime
                    .unwrap()
                    .iter()
                    .filter(|related_anime| {
                        self.valid_relation(&related_anime.relation_type, include_others)
                    })
                    .map(|related_anime| Edge {
                        source: id,
                        target: related_anime.node.id,
                        relation_type: related_anime.relation_type.clone(),
                    })
                    .collect::<Vec<Edge>>(),
            );
        }
        unvisited_edges
    }

    fn filter_by_nodes(&self, edges: Vec<Edge>, nodes: &HashSet<ContentNodeDTO>) -> Vec<Edge> {
        edges
            .iter()
            .filter(|edge| {
                !nodes.contains(&ContentNodeDTO {
                    id: edge.target,
                    ..Default::default()
                })
            })
            .map(|e| e.clone())
            .collect()
    }

    fn valid_relation(&self, relation_type: &RelationType, include_others: bool) -> bool {
        match relation_type {
            RelationType::AlternativeSetting => true,
            RelationType::Sequel => true,
            RelationType::Prequel => true,
            RelationType::AlternativeVersion => true,
            RelationType::SideStory => true,
            RelationType::ParentStory => true,
            RelationType::Summary => true,
            RelationType::FullStory => true,
            RelationType::SpinOff => true,
            RelationType::Character => false,
            RelationType::Other => include_others,
        }
    }

    async fn get_anime_by_id(&self, id: i64, from_cache: bool) -> Result<Anime, Box<dyn Error>> {
        let now = chrono::Utc::now();
        let result = match from_cache {
            true => {
                self.cache_service
                    .get_cache_by_id("anime", id.to_string())
                    .await
            }
            false => None,
        };

        if result.is_none() {
            println!(
                "{}: Cache miss anime: {}",
                now.format("%d/%m/%Y %H:%M:%S"),
                id
            );
            // If the anime is not in the cache, get it from the MAL API
            let anime = self.mal_api.get_anime_details(id).await?;

            // Store the anime in the cache for future use
            self.cache_service
                .set_cache_by_id("anime", id.to_string(), &anime, None)
                .await;
            let then = chrono::Utc::now();
            self.log_anime(&anime, "Saved".to_string(), then, now);
            Ok(anime)
        } else {
            let anime = result.unwrap();
            let then = chrono::Utc::now();
            self.log_anime(&anime, "Cache hit".to_string(), then, now);
            Ok(anime)
        }
    }

    fn log_anime(
        &self,
        anime: &Anime,
        hit_or_miss: String,
        then: DateTime<Utc>,
        now: DateTime<Utc>,
    ) {
        println!(
            "{}: {} anime: {} and {} in {}ms",
            then.format("%d/%m/%Y %H:%M:%S"),
            hit_or_miss,
            anime.id,
            anime.title,
            then.timestamp_millis() - now.timestamp_millis()
        );
    }

    pub async fn get_anime(&self, query: AnimeQuery) -> Vec<HashMap<String, String>> {
        let link: Vec<AnimeLink>;
        if query.query.is_some() {
            link = self.get_anime_by_query(&query).await;
        } else if query.mal_id.is_some() {
            link = self.get_anime_by_mal_id(&query).await;
        } else {
            link = self.get_all_anime().await;
        }
        create_map_using_fields(link, &query.fields)
    }

    async fn get_all_anime(&self) -> Vec<AnimeLink> {
        self.anime_link_service.get_all_anime().await
    }

    async fn get_anime_by_mal_id(&self, query: &AnimeQuery) -> Vec<AnimeLink> {
        let mal_id = &query.mal_id.clone().unwrap().clone();
        let anime_link: AnimeLink = self.anime_link_service.get_link_by_id(mal_id).await;
        return Vec::from([anime_link]);
    }

    async fn get_anime_by_query(&self, query: &AnimeQuery) -> Vec<AnimeLink> {
        self.anime_link_service.search(query).await
    }
}

fn create_map_using_fields(
    link: Vec<AnimeLink>,
    fields: &Vec<String>,
) -> Vec<HashMap<String, String>> {
    let mut map: Vec<HashMap<String, String>> = Vec::new();
    for anime in &link {
        let mut hash_map: HashMap<String, String> = HashMap::new();
        for field in fields.iter() {
            match field.as_str() {
                "title" => {
                    if anime.title.is_some() {
                        hash_map
                            .insert("title".to_string(), anime.title.clone().unwrap_or_default());
                    }
                }
                "malId" => {
                    if anime.mal_id.is_some() {
                        hash_map.insert(
                            "malId".to_string(),
                            anime.mal_id.clone().unwrap_or_default(),
                        );
                    }
                }
                "anilistId" => {
                    if anime.anilist_id.is_some() {
                        hash_map.insert(
                            "anilistId".to_string(),
                            anime.anilist_id.clone().unwrap_or_default(),
                        );
                    }
                }
                "kitsuId" => {
                    if anime.kitsu_id.is_some() {
                        hash_map.insert(
                            "kitsuId".to_string(),
                            anime.kitsu_id.clone().unwrap_or_default(),
                        );
                    }
                }
                "animePlanet" => {
                    if anime.anime_planet.is_some() {
                        hash_map.insert(
                            "animePlanet".to_string(),
                            anime.anime_planet.clone().unwrap_or_default(),
                        );
                    }
                }
                "picture" => {
                    if anime.picture.is_some() {
                        hash_map.insert(
                            "picture".to_string(),
                            anime.picture.clone().unwrap_or_default(),
                        );
                    }
                }
                "synonyms" => {
                    if anime.synonyms.is_some() {
                        hash_map.insert(
                            "synonyms".to_string(),
                            anime
                                .synonyms
                                .clone()
                                .unwrap_or_default()
                                .join(",")
                                .to_string(),
                        );
                    }
                }
                "year" => {
                    if anime.year.is_some() {
                        hash_map.insert("year".to_string(), anime.year.clone().unwrap_or_default());
                    }
                }
                "mean" => {
                    hash_map.insert("mean".to_string(), anime.mean.to_string());
                }
                _ => {}
            }
        }
        map.push(hash_map);
    }
    map
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{MainPicture, Node};

    fn fields(names: &[&str]) -> Vec<String> {
        names.iter().map(|name| name.to_string()).collect()
    }

    fn full_link() -> AnimeLink {
        AnimeLink {
            title: Some("Fullmetal Alchemist".to_string()),
            picture: Some("https://cdn/p.jpg".to_string()),
            year: Some("2009".to_string()),
            synonyms: Some(vec!["FMA".to_string(), "Hagane".to_string()]),
            mean: 9.1,
            mal_id: Some("5114".to_string()),
            anilist_id: Some("5114".to_string()),
            kitsu_id: Some("11".to_string()),
            anime_planet: Some("fma".to_string()),
        }
    }

    fn node(id: i64) -> Node {
        Node {
            id,
            title: format!("Anime {}", id),
            main_picture: MainPicture {
                medium: "m.jpg".to_string(),
                large: "l.jpg".to_string(),
            },
        }
    }

    fn related(id: i64, relation_type: RelationType) -> RelatedAnime {
        RelatedAnime {
            node: node(id),
            relation_type,
            relation_type_formatted: "Formatted".to_string(),
        }
    }

    fn graph_nodes(ids: &[i64]) -> HashSet<ContentNodeDTO> {
        ids.iter()
            .map(|id| ContentNodeDTO {
                id: *id,
                ..Default::default()
            })
            .collect()
    }

    #[tokio::test]
    async fn valid_relation_keeps_every_graph_relation() {
        let service = crate::test_support::anime_service();
        let allowed = [
            RelationType::Sequel,
            RelationType::Prequel,
            RelationType::AlternativeSetting,
            RelationType::AlternativeVersion,
            RelationType::SideStory,
            RelationType::ParentStory,
            RelationType::Summary,
            RelationType::FullStory,
            RelationType::SpinOff,
        ];
        for relation_type in allowed {
            assert!(service.valid_relation(&relation_type, false));
            assert!(service.valid_relation(&relation_type, true));
        }
    }

    #[tokio::test]
    async fn valid_relation_drops_characters_and_gates_others() {
        let service = crate::test_support::anime_service();
        assert!(!service.valid_relation(&RelationType::Character, false));
        assert!(!service.valid_relation(&RelationType::Character, true));
        assert!(!service.valid_relation(&RelationType::Other, false));
        assert!(service.valid_relation(&RelationType::Other, true));
    }

    #[tokio::test]
    async fn get_unvisited_edges_returns_empty_without_relations() {
        let service = crate::test_support::anime_service();
        assert!(service.get_unvisited_edges(1, None, true).is_empty());
        assert!(service
            .get_unvisited_edges(1, Some(vec![]), true)
            .is_empty());
    }

    #[tokio::test]
    async fn get_unvisited_edges_filters_relations_and_sets_the_source() {
        let service = crate::test_support::anime_service();
        let edges = service.get_unvisited_edges(
            1,
            Some(vec![
                related(2, RelationType::Sequel),
                related(3, RelationType::Character),
                related(4, RelationType::Other),
                related(5, RelationType::SideStory),
            ]),
            false,
        );
        let targets: Vec<i64> = edges.iter().map(|edge| edge.target).collect();
        assert_eq!(targets, vec![2, 5]);
        assert!(edges.iter().all(|edge| edge.source == 1));
        assert_eq!(
            serde_json::to_value(&edges[0].relation_type).unwrap(),
            serde_json::json!("sequel")
        );
    }

    #[tokio::test]
    async fn get_unvisited_edges_includes_other_relations_when_allowed() {
        let service = crate::test_support::anime_service();
        let edges = service.get_unvisited_edges(
            1,
            Some(vec![related(4, RelationType::Other)]),
            true,
        );
        assert_eq!(edges.len(), 1);
        assert_eq!(edges[0].target, 4);
    }

    #[tokio::test]
    async fn filter_by_nodes_drops_edges_to_known_nodes() {
        let service = crate::test_support::anime_service();
        let edges = vec![
            Edge {
                source: 1,
                target: 2,
                relation_type: RelationType::Sequel,
            },
            Edge {
                source: 1,
                target: 3,
                relation_type: RelationType::Sequel,
            },
        ];
        let kept = service.filter_by_nodes(edges, &graph_nodes(&[2]));
        assert_eq!(kept.len(), 1);
        assert_eq!(kept[0].target, 3);
    }

    #[tokio::test]
    async fn filter_by_nodes_keeps_everything_without_nodes() {
        let service = crate::test_support::anime_service();
        let edges = vec![Edge {
            source: 1,
            target: 2,
            relation_type: RelationType::Sequel,
        }];
        assert_eq!(service.filter_by_nodes(edges, &graph_nodes(&[])).len(), 1);
    }

    #[test]
    fn create_map_using_fields_projects_every_requested_field() {
        let rows = create_map_using_fields(
            vec![full_link()],
            &fields(&[
                "title",
                "malId",
                "anilistId",
                "kitsuId",
                "animePlanet",
                "picture",
                "year",
                "synonyms",
                "mean",
            ]),
        );
        assert_eq!(rows.len(), 1);
        let row = &rows[0];
        assert_eq!(row.len(), 9);
        assert_eq!(row["title"], "Fullmetal Alchemist");
        assert_eq!(row["malId"], "5114");
        assert_eq!(row["anilistId"], "5114");
        assert_eq!(row["kitsuId"], "11");
        assert_eq!(row["animePlanet"], "fma");
        assert_eq!(row["picture"], "https://cdn/p.jpg");
        assert_eq!(row["year"], "2009");
        assert_eq!(row["synonyms"], "FMA,Hagane");
        assert_eq!(row["mean"], "9.1");
    }

    #[test]
    fn create_map_using_fields_only_returns_requested_fields() {
        let rows = create_map_using_fields(vec![full_link()], &fields(&["title", "malId"]));
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].len(), 2);
        assert!(rows[0].get("synonyms").is_none());
    }

    #[test]
    fn create_map_using_fields_skips_missing_values() {
        let mut link = full_link();
        link.title = None;
        link.synonyms = None;
        link.year = None;

        let rows = create_map_using_fields(vec![link], &fields(&["title", "synonyms", "year", "mean"]));
        assert_eq!(rows[0].len(), 1);
        assert_eq!(rows[0]["mean"], "9.1");
    }

    #[test]
    fn create_map_using_fields_ignores_unknown_fields() {
        let rows = create_map_using_fields(vec![full_link()], &fields(&["notAField"]));
        assert!(rows[0].is_empty());
    }

    #[test]
    fn create_map_using_fields_keeps_one_row_per_link() {
        let rows = create_map_using_fields(vec![full_link(), full_link()], &fields(&["title"]));
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[0]["title"], rows[1]["title"]);
    }

    #[test]
    fn create_map_using_fields_without_links_returns_nothing() {
        let rows = create_map_using_fields(vec![], &fields(&["title"]));
        assert!(rows.is_empty());
    }

    #[test]
    fn create_map_using_fields_without_fields_returns_empty_rows() {
        let rows = create_map_using_fields(vec![full_link()], &fields(&[]));
        assert_eq!(rows.len(), 1);
        assert!(rows[0].is_empty());
    }
}
