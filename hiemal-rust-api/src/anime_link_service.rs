use std::{cmp::{min, Ordering}, collections::HashMap, sync::Arc};

use serde_json::Value;

use crate::{
    config::Config,
    model::{AnimeLink, AnimeQuery},
};
use futures::{lock::Mutex, TryFutureExt};

pub struct AnimeLinkService {
    pub config: Config,
    pub link_map: Arc<Mutex<HashMap<String, AnimeLink>>>,
}

impl AnimeLinkService {
    async fn get_anime_db(&self) -> Option<Value> {
        let anime_db_url = self.config.secrets.anime_db_url.clone();
        println!("Fetching anime DB from: {}", anime_db_url);

        reqwest::get(&anime_db_url)
            .map_ok(|res| res.text())
            .try_flatten()
            .map_ok(|body| serde_json::from_str(&body).unwrap())
            .await
            .ok()
    }

    fn extract_sources(&self, anime: &Value) -> Option<(String, AnimeLink)> {
        let sources_opt = anime.get("sources").map(|f| f.as_array()).flatten();
        if sources_opt.is_none() {
            return None;
        } else {
            let anime_link: AnimeLink = anime.clone().into();
            let mal_id = anime_link.mal_id.clone();
            if mal_id.is_none() {
                return None;
            }
            let mal_id = mal_id.unwrap();
            return Some((mal_id, anime_link));
        }
    }

    fn parse_db_links(&self, anime_db: Value) -> HashMap<String, AnimeLink> {
        let sources: HashMap<String, AnimeLink> = anime_db
            .get("data")
            .unwrap()
            .as_array()
            .unwrap()
            .iter()
            .filter_map(|anime| self.extract_sources(anime))
            .into_iter()
            .map(|(mal_id, map)| (mal_id, map.into()))
            .collect();
        sources
    }

    pub(crate) async fn setup_links(&self) {
        let anime_db_optional = self.get_anime_db().await;
        println!("Anime DB captured at time: {}", chrono::Local::now());
        if anime_db_optional.is_none() {
            println!("Failed to fetch anime DB");
            return;
        }
        let anime_db = anime_db_optional.unwrap();
        let links = self.parse_db_links(anime_db);

        let link_map = self.link_map.clone();
        let mut link_map = link_map.lock().await;

        for (mal_id, sources) in links.clone() {
            link_map.insert(mal_id.clone(), sources.clone());
        }

        println!("Inserted {} links into link map", link_map.len());
    }

    pub(crate) async fn search(&self, anime_query: &AnimeQuery) -> Vec<AnimeLink> {
        let query = anime_query.query.clone().unwrap();
        let page = anime_query.page.unwrap_or(1);
        let size = anime_query.size.unwrap_or(20);
        let mut links = vec![];
        let link_map = self.link_map.clone();
        let link_map = link_map.lock().await;
        let results = search_in_links_map(query, &link_map);
        let start = min(0, (page - 1) * size);
        let end = min(start.saturating_add(size), results.len());
        for result in &results[start..end] {
            links.push(result.clone());
        }
        links
    }

    pub(crate) async fn get_link_by_id(&self, mal_id: &String) -> AnimeLink {
        let link_map = self.link_map.clone();
        let link_map = link_map.lock().await;
        let link = link_map.get(mal_id);
        if link.is_none() {
            return AnimeLink {
                mal_id: Some(mal_id.to_string()),
                title: None,
                anilist_id: None,
                kitsu_id: None,
                anime_planet: None,
                picture: None,
                year: None,
                synonyms: None,
                mean: 0.0,
            };
        }
        link.unwrap().clone()
    }

    pub(crate) async fn get_all_anime(&self) -> Vec<AnimeLink> {
        let link_map = self.link_map.clone();
        let link_map = link_map.lock().await;
        let mut links: Vec<AnimeLink> = link_map.values().cloned().collect();
        links.sort_by(|a, b| self.compare_anime_links_by_mean_score(a, b));
        links
    }

    fn compare_anime_links_by_mean_score(&self, a: &AnimeLink, b: &AnimeLink) -> Ordering {
        let a_mean = a.mean;
        let b_mean = b.mean;
        if a_mean > b_mean {
            Ordering::Less
        } else if a_mean < b_mean {
            Ordering::Greater
        } else {
            Ordering::Equal
        }
    }
}

fn search_in_links_map(
    query: String,
    link_map: &futures::lock::MutexGuard<'_, HashMap<String, AnimeLink>>,
) -> Vec<AnimeLink> {
    link_map
        .iter()
        .filter(|(_, anime)| {
            if anime.title.is_none() {
                return false;
            }
            let title = anime.title.as_ref().unwrap();
            title.to_lowercase().contains(&query.to_lowercase())
                || anime
                    .synonyms
                    .as_ref()
                    .unwrap_or(&vec![])
                    .iter()
                    .any(|synonym| synonym.to_lowercase().contains(&query.to_lowercase()))
        })
        .map(|(_, anime)| anime.clone())
        .collect::<Vec<AnimeLink>>()
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn anime_entry(title: &str, sources: serde_json::Value) -> Value {
        json!({
            "title": title,
            "picture": "https://cdn/p.jpg",
            "animeSeason": {"year": "2009", "season": "spring"},
            "score": {"median": 9.1},
            "synonyms": [format!("{} alt", title)],
            "sources": sources
        })
    }

    fn link(id: &str, title: Option<&str>, synonyms: Option<Vec<&str>>, mean: f64) -> AnimeLink {
        AnimeLink {
            mal_id: Some(id.to_string()),
            title: title.map(|value| value.to_string()),
            synonyms: synonyms.map(|values| {
                values
                    .into_iter()
                    .map(|value| value.to_string())
                    .collect::<Vec<String>>()
            }),
            mean,
            picture: None,
            year: None,
            anilist_id: None,
            kitsu_id: None,
            anime_planet: None,
        }
    }

    #[tokio::test]
    async fn extract_sources_keys_the_link_by_mal_id() {
        let service = crate::test_support::anime_link_service();
        let entry = anime_entry(
            "Fullmetal Alchemist",
            json!(["https://myanimelist.net/anime/5114", "https://anilist.co/anime/5114"]),
        );
        let (mal_id, link) = service.extract_sources(&entry).unwrap();
        assert_eq!(mal_id, "5114");
        assert_eq!(link.mal_id, Some("5114".to_string()));
        assert_eq!(link.anilist_id, Some("5114".to_string()));
        assert_eq!(link.title, Some("Fullmetal Alchemist".to_string()));
        assert_eq!(link.mean, 9.1);
    }

    #[tokio::test]
    async fn extract_sources_skips_entries_without_sources() {
        let service = crate::test_support::anime_link_service();
        let entry = json!({"title": "No sources"});
        assert!(service.extract_sources(&entry).is_none());
    }

    #[tokio::test]
    async fn extract_sources_skips_entries_without_a_mal_id() {
        let service = crate::test_support::anime_link_service();
        let entry = anime_entry(
            "AniList only",
            json!(["https://anilist.co/anime/1", "https://kitsu.io/anime/2"]),
        );
        assert!(service.extract_sources(&entry).is_none());
    }

    #[tokio::test]
    async fn parse_db_links_indexes_only_entries_with_a_mal_id() {
        let service = crate::test_support::anime_link_service();
        let anime_db = json!({
            "data": [
                anime_entry("First", json!(["https://myanimelist.net/anime/1"])),
                json!({"title": "Second"}),
                anime_entry("Third", json!(["https://kitsu.io/anime/3"])),
                anime_entry("Fourth", json!(["https://myanimelist.net/anime/4"])),
            ]
        });

        let links = service.parse_db_links(anime_db);
        assert_eq!(links.len(), 2);
        assert_eq!(links["1"].title, Some("First".to_string()));
        assert_eq!(links["4"].title, Some("Fourth".to_string()));
    }

    #[tokio::test]
    async fn parse_db_links_with_an_empty_dataset_is_empty() {
        let service = crate::test_support::anime_link_service();
        assert!(service.parse_db_links(json!({"data": []})).is_empty());
    }

    #[tokio::test]
    async fn search_in_links_map_matches_titles_case_insensitively() {
        let service = crate::test_support::anime_link_service();
        service
            .link_map
            .lock()
            .await
            .insert("1".to_string(), link("1", Some("Fullmetal Alchemist"), None, 9.1));

        let guard = service.link_map.lock().await;
        let results = search_in_links_map("FULLMETAL".to_string(), &guard);
        assert_eq!(results.len(), 1);
        assert_eq!(results[0].mal_id, Some("1".to_string()));
    }

    #[tokio::test]
    async fn search_in_links_map_matches_synonyms() {
        let service = crate::test_support::anime_link_service();
        service.link_map.lock().await.insert(
            "1".to_string(),
            link(
                "1",
                Some("Fullmetal Alchemist"),
                Some(vec!["Hagane no Renkinjutsushi"]),
                9.1,
            ),
        );

        let guard = service.link_map.lock().await;
        assert_eq!(search_in_links_map("hagane".to_string(), &guard).len(), 1);
        assert_eq!(search_in_links_map("bleach".to_string(), &guard).len(), 0);
    }

    #[tokio::test]
    async fn search_in_links_map_ignores_links_without_a_title() {
        let service = crate::test_support::anime_link_service();
        service
            .link_map
            .lock()
            .await
            .insert("1".to_string(), link("1", None, Some(vec!["Untitled"]), 1.0));

        let guard = service.link_map.lock().await;
        assert!(search_in_links_map("untitled".to_string(), &guard).is_empty());
    }

    #[tokio::test]
    async fn search_in_links_map_returns_every_match() {
        let service = crate::test_support::anime_link_service();
        {
            let mut map = service.link_map.lock().await;
            map.insert("1".to_string(), link("1", Some("Fullmetal Alchemist"), None, 9.1));
            map.insert(
                "2".to_string(),
                link("2", Some("Fullmetal Alchemist: Brotherhood"), None, 9.2),
            );
            map.insert("3".to_string(), link("3", Some("Bleach"), None, 7.0));
        }

        let guard = service.link_map.lock().await;
        let mut ids: Vec<String> = search_in_links_map("fullmetal".to_string(), &guard)
            .iter()
            .map(|anime| anime.mal_id.clone().unwrap())
            .collect();
        ids.sort();
        assert_eq!(ids, vec!["1".to_string(), "2".to_string()]);
    }

    #[tokio::test]
    async fn get_all_anime_sorts_by_mean_descending() {
        let service = crate::test_support::anime_link_service();
        {
            let mut map = service.link_map.lock().await;
            map.insert("1".to_string(), link("1", Some("Low"), None, 5.0));
            map.insert("2".to_string(), link("2", Some("High"), None, 9.5));
            map.insert("3".to_string(), link("3", Some("Mid"), None, 7.5));
        }

        let means: Vec<f64> = service
            .get_all_anime()
            .await
            .iter()
            .map(|anime| anime.mean)
            .collect();
        assert_eq!(means, vec![9.5, 7.5, 5.0]);
    }

    #[tokio::test]
    async fn compare_anime_links_by_mean_score_is_reversed() {
        let service = crate::test_support::anime_link_service();
        let high = link("1", Some("High"), None, 9.5);
        let low = link("2", Some("Low"), None, 5.0);
        assert_eq!(
            service.compare_anime_links_by_mean_score(&high, &low),
            std::cmp::Ordering::Less
        );
        assert_eq!(
            service.compare_anime_links_by_mean_score(&low, &high),
            std::cmp::Ordering::Greater
        );
        assert_eq!(
            service.compare_anime_links_by_mean_score(&low, &low),
            std::cmp::Ordering::Equal
        );
    }

    #[tokio::test]
    async fn get_link_by_id_falls_back_to_an_empty_link() {
        let service = crate::test_support::anime_link_service();
        let anime = service.get_link_by_id(&"999".to_string()).await;
        assert_eq!(anime.mal_id, Some("999".to_string()));
        assert!(anime.title.is_none());
        assert!(anime.anilist_id.is_none());
        assert!(anime.kitsu_id.is_none());
        assert!(anime.anime_planet.is_none());
        assert!(anime.picture.is_none());
        assert!(anime.year.is_none());
        assert!(anime.synonyms.is_none());
        assert_eq!(anime.mean, 0.0);
    }

    #[tokio::test]
    async fn get_link_by_id_returns_the_indexed_link() {
        let service = crate::test_support::anime_link_service();
        service.link_map.lock().await.insert(
            "1".to_string(),
            link("1", Some("Indexed"), None, 8.0),
        );
        assert_eq!(
            service.get_link_by_id(&"1".to_string()).await.title,
            Some("Indexed".to_string())
        );
    }
}
