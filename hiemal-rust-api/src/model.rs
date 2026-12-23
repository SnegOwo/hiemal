use std::collections::HashMap;

use serde::{Deserialize, Serialize};
use serde_json::Value;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Anime {
    pub id: i64,
    pub title: String,
    pub main_picture: Option<MainPicture>,
    pub mean: Option<f64>,
    pub media_type: Option<String>,
    pub status: Option<String>,
    pub start_season: Option<Season>,
    pub related_anime: Option<Vec<RelatedAnime>>,
    pub alternative_titles: Option<AlternateTitles>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AlternateTitles {
    pub en: Option<String>,
    pub ja: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MainPicture {
    pub medium: String,
    pub large: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RelatedAnime {
    pub node: Node,
    pub relation_type: RelationType,
    pub relation_type_formatted: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Node {
    pub id: i64,
    pub title: String,
    pub main_picture: MainPicture,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Season {
    pub year: i64,
    pub season: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Edge {
    pub source: i64,
    pub target: i64,
    pub relation_type: RelationType,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub enum RelationType {
    #[serde(rename = "sequel")]
    Sequel,
    #[serde(rename = "prequel")]
    Prequel,
    #[serde(rename = "alternative_setting")]
    AlternativeSetting,
    #[serde(rename = "alternative_version")]
    AlternativeVersion,
    #[serde(rename = "side_story")]
    SideStory,
    #[serde(rename = "parent_story")]
    ParentStory,
    #[serde(rename = "summary")]
    Summary,
    #[serde(rename = "full_story")]
    FullStory,
    #[serde(rename = "spin_off")]
    SpinOff,
    #[serde(rename = "character")]
    Character,
    #[serde(rename = "other")]
    Other,
}

#[derive(Debug, Clone)]
pub struct AnimeQuery {
    pub mal_id: Option<String>,
    pub query: Option<String>,
    pub size: Option<usize>,
    pub page: Option<usize>,
    pub fields: Vec<String>,
}
impl AnimeQuery {
    pub fn from_headers(headers: axum::http::HeaderMap) -> AnimeQuery {
        AnimeQuery {
            mal_id: headers
                .get("mal_id")
                .map(|v| v.to_str().unwrap().to_string()),
            query: headers
                .get("query")
                .map(|v| v.to_str().unwrap().to_string()),
            size: headers
                .get("size")
                .map(|v| v.to_str().unwrap().parse().unwrap()),
            page: headers
                .get("page")
                .map(|v| v.to_str().unwrap().parse().unwrap()),
            fields: extract_fields(headers).unwrap_or(default_fields()),
        }
    }
}

fn default_fields() -> Vec<String> {
    vec![
        "title".to_string(),
        "picture".to_string(),
        "year".to_string(),
        "synonyms".to_string(),
        "malId".to_string(),
        "anilistId".to_string(),
        "kitsuId".to_string(),
        "animePlanet".to_string(),
        "mean".to_string(),
    ]
}

fn extract_fields(headers: axum::http::HeaderMap) -> Option<Vec<String>> {
    headers.get("fields").map(|v| {
        v.to_str()
            .unwrap()
            .split(",")
            .map(|s| s.to_string().trim().to_string())
            .collect()
    })
}

pub struct File {
    pub content: Vec<u8>,
    pub content_type: String,
    pub file_name: String,
}

#[derive(Clone, Deserialize, Serialize, Debug)]
pub struct AnimeLink {
    pub title: Option<String>,
    pub picture: Option<String>,
    pub year: Option<String>,
    pub synonyms: Option<Vec<String>>,
    pub mean: f64,
    #[serde(rename(serialize = "malId", deserialize = "malId"))]
    pub mal_id: Option<String>,
    #[serde(rename(serialize = "anilistId", deserialize = "anilistId"))]
    pub anilist_id: Option<String>,
    #[serde(rename(serialize = "kitsuId", deserialize = "kitsuId"))]
    pub kitsu_id: Option<String>,
    #[serde(rename(serialize = "animePlanet", deserialize = "animePlanet"))]
    pub anime_planet: Option<String>,
}

impl From<HashMap<String, String>> for AnimeLink {
    fn from(map: HashMap<String, String>) -> AnimeLink {
        AnimeLink {
            title: map.get("title").cloned(),
            mal_id: map.get("malId").cloned(),
            anilist_id: map.get("anilistId").cloned(),
            kitsu_id: map.get("kitsuId").cloned(),
            anime_planet: map.get("animePlanet").cloned(),
            mean: 0.0,
            picture: None,
            year: None,
            synonyms: None,
        }
    }
}

impl From<Value> for AnimeLink {
    fn from(anime: Value) -> AnimeLink {
        let sources_opt = anime.get("sources").unwrap().as_array();
        let sources = sources_opt.unwrap();
        let map: HashMap<String, String> = sources
            .iter()
            .filter_map(|source| {
                source
                    .as_str()
                    .map(|link| parse_link(link.to_string()))
                    .flatten()
            })
            .collect();
        let mut anime_link: AnimeLink = map.into();
        let title = anime.get("title").map(|f| f.as_str()).flatten();
        let picture = anime.get("picture").map(|f| f.as_str()).flatten();
        anime_link.synonyms = get_synonyms(&anime);
        anime_link.title = title.map(|f| f.to_string());
        anime_link.picture = picture.map(|f| f.to_string());
        anime_link.year = get_year(&anime);
        anime_link.mean = get_score(&anime);
        anime_link
    }
}

fn parse_link(link: String) -> Option<(String, String)> {
    let parts: Vec<&str> = link.split("/").collect();
    let id = parts.last().unwrap_or(&"").to_string();
    if id.is_empty() {
        return None;
    }
    if link.contains("myanimelist") {
        return Some(("malId".to_string(), id));
    } else if link.contains("anilist") {
        return Some(("anilistId".to_string(), id));
    } else if link.contains("kitsu") {
        return Some(("kitsuId".to_string(), id));
    } else if link.contains("anime-planet") {
        return Some(("animePlanet".to_string(), id));
    }
    return None;
}

fn get_synonyms(anime: &Value) -> Option<Vec<String>> {
    let mut synonyms: Option<Vec<String>> = Option::None;
    anime
        .get("synonyms")
        .map(|f| f.as_array())
        .flatten()
        .map(|f| {
            synonyms = Some(
                f.iter()
                    .filter_map(|f| f.as_str())
                    .map(|f| f.to_string())
                    .collect(),
            )
        });
    synonyms
}

fn get_year(anime: &Value) -> Option<String> {
    anime
        .get("animeSeason")
        .map(|f| f.as_object())
        .flatten()
        .map(|f| f.get("year"))
        .flatten()
        .map(|f| f.as_str())
        .flatten()
        .map(|f| f.to_string())
}

fn get_score(anime: &Value) -> f64 {
    anime
        .get("score")
        .map(|f| f.as_object())
        .flatten()
        .map(|f| f.get("median"))
        .flatten()
        .map(|f| f.to_string())
        .map(|f| f.parse::<f64>().unwrap())
        .or_else(|| Some(0.0))
        .unwrap_or(0.0)
}

#[cfg(test)]
mod tests {
    use super::*;
    use axum::http::{HeaderMap, HeaderName, HeaderValue};
    use serde_json::json;

    fn headers(pairs: &[(&'static str, &str)]) -> HeaderMap {
        let mut map = HeaderMap::new();
        for (name, value) in pairs {
            map.insert(
                HeaderName::from_static(name),
                HeaderValue::from_str(value).unwrap(),
            );
        }
        map
    }

    fn node(id: i64) -> Node {
        Node {
            id,
            title: format!("Anime {}", id),
            main_picture: MainPicture {
                medium: "medium.jpg".to_string(),
                large: "large.jpg".to_string(),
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

    fn anime_with(related_anime: Option<Vec<RelatedAnime>>) -> Anime {
        Anime {
            id: 1,
            title: "Root".to_string(),
            main_picture: Some(MainPicture {
                medium: "medium.jpg".to_string(),
                large: "large.jpg".to_string(),
            }),
            mean: Some(8.5),
            media_type: Some("tv".to_string()),
            status: Some("finished_airing".to_string()),
            start_season: Some(Season {
                year: 2011,
                season: "spring".to_string(),
            }),
            related_anime,
            alternative_titles: Some(AlternateTitles {
                en: Some("Root EN".to_string()),
                ja: Some("ルート".to_string()),
            }),
        }
    }

    #[test]
    fn anime_query_reads_every_header() {
        let query = AnimeQuery::from_headers(headers(&[
            ("mal_id", "5114"),
            ("query", "fullmetal"),
            ("size", "5"),
            ("page", "2"),
            ("fields", "title,malId"),
        ]));
        assert_eq!(query.mal_id, Some("5114".to_string()));
        assert_eq!(query.query, Some("fullmetal".to_string()));
        assert_eq!(query.size, Some(5));
        assert_eq!(query.page, Some(2));
        assert_eq!(query.fields, vec!["title".to_string(), "malId".to_string()]);
    }

    #[test]
    fn anime_query_falls_back_to_default_fields() {
        let query = AnimeQuery::from_headers(headers(&[]));
        assert_eq!(query.mal_id, None);
        assert_eq!(query.query, None);
        assert_eq!(query.size, None);
        assert_eq!(query.page, None);
        assert_eq!(query.fields, default_fields());
        assert_eq!(query.fields.len(), 9);
        assert!(query.fields.contains(&"animePlanet".to_string()));
        assert!(query.fields.contains(&"mean".to_string()));
    }

    #[test]
    fn anime_query_trims_whitespace_around_fields() {
        let query = AnimeQuery::from_headers(headers(&[("fields", " title , malId ,year ")]));
        assert_eq!(
            query.fields,
            vec!["title".to_string(), "malId".to_string(), "year".to_string()]
        );
    }

    #[test]
    fn anime_query_keeps_unknown_fields_verbatim() {
        let query = AnimeQuery::from_headers(headers(&[("fields", "notAField")]));
        assert_eq!(query.fields, vec!["notAField".to_string()]);
    }

    #[test]
    fn parse_link_maps_each_known_source() {
        assert_eq!(
            parse_link("https://myanimelist.net/anime/5114".to_string()),
            Some(("malId".to_string(), "5114".to_string()))
        );
        assert_eq!(
            parse_link("https://anilist.co/anime/16498".to_string()),
            Some(("anilistId".to_string(), "16498".to_string()))
        );
        assert_eq!(
            parse_link("https://kitsu.io/anime/11".to_string()),
            Some(("kitsuId".to_string(), "11".to_string()))
        );
        assert_eq!(
            parse_link("https://www.anime-planet.com/anime/fullmetal-alchemist".to_string()),
            Some(("animePlanet".to_string(), "fullmetal-alchemist".to_string()))
        );
    }

    #[test]
    fn parse_link_ignores_unknown_hosts_and_empty_tails() {
        assert_eq!(parse_link("https://example.com/anime/1".to_string()), None);
        assert_eq!(parse_link("".to_string()), None);
        assert_eq!(parse_link("https://myanimelist.net/anime/5114/".to_string()), None);
        assert_eq!(parse_link("/".to_string()), None);
    }

    #[test]
    fn parse_link_prefers_myanimelist_when_hosts_collide() {
        assert_eq!(
            parse_link("https://anilist.co/redirect/myanimelist.net/anime/5114".to_string()),
            Some(("malId".to_string(), "5114".to_string()))
        );
    }

    #[test]
    fn get_year_requires_a_string_year() {
        assert_eq!(
            get_year(&json!({"animeSeason": {"year": "2011", "season": "spring"}})),
            Some("2011".to_string())
        );
        assert_eq!(get_year(&json!({"animeSeason": {}})), None);
        assert_eq!(get_year(&json!({})), None);
        assert_eq!(get_year(&json!({"animeSeason": {"year": 2011}})), None);
        assert_eq!(get_year(&json!({"animeSeason": "2011"})), None);
    }

    #[test]
    fn get_score_reads_the_median() {
        assert_eq!(get_score(&json!({"score": {"median": 8.62}})), 8.62);
        assert_eq!(get_score(&json!({"score": {"median": 8}})), 8.0);
    }

    #[test]
    fn get_score_defaults_to_zero() {
        assert_eq!(get_score(&json!({})), 0.0);
        assert_eq!(get_score(&json!({"score": {}})), 0.0);
        assert_eq!(get_score(&json!({"score": "8.62"})), 0.0);
    }

    #[test]
    fn get_synonyms_keeps_only_strings() {
        assert_eq!(
            get_synonyms(&json!({"synonyms": ["Hagane", 42, "FMA"]})),
            Some(vec!["Hagane".to_string(), "FMA".to_string()])
        );
        assert_eq!(get_synonyms(&json!({"synonyms": []})), Some(vec![]));
        assert_eq!(get_synonyms(&json!({})), None);
        assert_eq!(get_synonyms(&json!({"synonyms": "Hagane"})), None);
    }

    #[test]
    fn anime_link_from_value_extracts_sources_and_metadata() {
        let link = AnimeLink::from(json!({
            "title": "Fullmetal Alchemist: Brotherhood",
            "picture": "https://cdn.example/picture.jpg",
            "animeSeason": {"year": "2009", "season": "spring"},
            "score": {"median": 9.1},
            "synonyms": ["Hagane no Renkinjutsushi", 42, "FMA:B"],
            "sources": [
                "https://myanimelist.net/anime/5114",
                "https://anilist.co/anime/5114",
                "https://kitsu.io/anime/11",
                "https://www.anime-planet.com/anime/fullmetal-alchemist-brotherhood",
                "https://not-a-tracker.example/anime/5114"
            ]
        }));
        assert_eq!(link.mal_id, Some("5114".to_string()));
        assert_eq!(link.anilist_id, Some("5114".to_string()));
        assert_eq!(link.kitsu_id, Some("11".to_string()));
        assert_eq!(
            link.anime_planet,
            Some("fullmetal-alchemist-brotherhood".to_string())
        );
        assert_eq!(link.title, Some("Fullmetal Alchemist: Brotherhood".to_string()));
        assert_eq!(link.picture, Some("https://cdn.example/picture.jpg".to_string()));
        assert_eq!(link.year, Some("2009".to_string()));
        assert_eq!(link.mean, 9.1);
        assert_eq!(
            link.synonyms,
            Some(vec![
                "Hagane no Renkinjutsushi".to_string(),
                "FMA:B".to_string()
            ])
        );
    }

    #[test]
    fn anime_link_from_value_defaults_missing_metadata() {
        let link = AnimeLink::from(json!({
            "sources": ["https://myanimelist.net/anime/1"]
        }));
        assert_eq!(link.mal_id, Some("1".to_string()));
        assert_eq!(link.anilist_id, None);
        assert_eq!(link.title, None);
        assert_eq!(link.picture, None);
        assert_eq!(link.year, None);
        assert_eq!(link.synonyms, None);
        assert_eq!(link.mean, 0.0);
    }

    #[test]
    fn anime_link_from_map_reads_the_tracker_keys() {
        let mut map: HashMap<String, String> = HashMap::new();
        map.insert("title".to_string(), "Fullmetal Alchemist".to_string());
        map.insert("malId".to_string(), "5114".to_string());
        map.insert("anilistId".to_string(), "5114".to_string());
        map.insert("kitsuId".to_string(), "11".to_string());
        map.insert("animePlanet".to_string(), "fma".to_string());
        map.insert("mean".to_string(), "9.1".to_string());

        let link = AnimeLink::from(map);
        assert_eq!(link.title, Some("Fullmetal Alchemist".to_string()));
        assert_eq!(link.mal_id, Some("5114".to_string()));
        assert_eq!(link.anilist_id, Some("5114".to_string()));
        assert_eq!(link.kitsu_id, Some("11".to_string()));
        assert_eq!(link.anime_planet, Some("fma".to_string()));
        assert_eq!(link.mean, 0.0);
    }

    #[test]
    fn anime_link_from_map_ignores_unrelated_keys() {
        let mut map: HashMap<String, String> = HashMap::new();
        map.insert("unexpected".to_string(), "value".to_string());
        let link = AnimeLink::from(map);
        assert_eq!(link.title, None);
        assert_eq!(link.mal_id, None);
        assert_eq!(link.year, None);
    }

    #[test]
    fn anime_deserializes_a_mal_payload() {
        let anime: Anime = serde_json::from_value(json!({
            "id": 5114,
            "title": "Fullmetal Alchemist: Brotherhood",
            "main_picture": {"medium": "m.jpg", "large": "l.jpg"},
            "mean": 9.1,
            "media_type": "tv",
            "status": "finished_airing",
            "start_season": {"year": 2009, "season": "spring"},
            "alternative_titles": {"en": "FMA:B", "ja": "鋼の錬金術師"},
            "related_anime": [
                {
                    "node": {"id": 121, "title": "Sequel movie", "main_picture": {"medium": "n.jpg", "large": "o.jpg"}},
                    "relation_type": "sequel",
                    "relation_type_formatted": "Sequel"
                }
            ]
        }))
        .unwrap();

        assert_eq!(anime.id, 5114);
        assert_eq!(anime.start_season.as_ref().unwrap().year, 2009);
        assert_eq!(
            anime.alternative_titles.as_ref().unwrap().ja.as_deref(),
            Some("鋼の錬金術師")
        );
        let related = anime.related_anime.as_ref().unwrap();
        assert_eq!(related.len(), 1);
        assert_eq!(related[0].node.id, 121);
        assert_eq!(
            serde_json::to_value(&related[0].relation_type).unwrap(),
            json!("sequel")
        );
        assert_eq!(related[0].relation_type_formatted, "Sequel");
    }

    #[test]
    fn anime_deserializes_with_missing_optional_fields() {
        let anime: Anime = serde_json::from_value(json!({"id": 1, "title": "Minimal"})).unwrap();
        assert_eq!(anime.id, 1);
        assert_eq!(anime.title, "Minimal");
        assert!(anime.main_picture.is_none());
        assert!(anime.mean.is_none());
        assert!(anime.media_type.is_none());
        assert!(anime.status.is_none());
        assert!(anime.start_season.is_none());
        assert!(anime.related_anime.is_none());
        assert!(anime.alternative_titles.is_none());
    }

    #[test]
    fn anime_rejects_payloads_without_an_id() {
        let result = serde_json::from_value::<Anime>(json!({"title": "No id"}));
        assert!(result.is_err());
    }

    #[test]
    fn anime_round_trips_through_json() {
        let anime = anime_with(Some(vec![
            related(2, RelationType::Sequel),
            related(3, RelationType::AlternativeSetting),
        ]));
        let value = serde_json::to_value(&anime).unwrap();
        let restored: Anime = serde_json::from_value(value.clone()).unwrap();
        assert_eq!(serde_json::to_value(&restored).unwrap(), value);
    }

    #[test]
    fn relation_type_uses_the_mal_names() {
        let cases = [
            (RelationType::Sequel, "sequel"),
            (RelationType::Prequel, "prequel"),
            (RelationType::AlternativeSetting, "alternative_setting"),
            (RelationType::AlternativeVersion, "alternative_version"),
            (RelationType::SideStory, "side_story"),
            (RelationType::ParentStory, "parent_story"),
            (RelationType::Summary, "summary"),
            (RelationType::FullStory, "full_story"),
            (RelationType::SpinOff, "spin_off"),
            (RelationType::Character, "character"),
            (RelationType::Other, "other"),
        ];
        for (relation_type, name) in cases {
            assert_eq!(serde_json::to_value(&relation_type).unwrap(), json!(name));
            let parsed: RelationType = serde_json::from_value(json!(name)).unwrap();
            assert_eq!(serde_json::to_value(&parsed).unwrap(), json!(name));
        }
    }

    #[test]
    fn relation_type_rejects_unknown_values() {
        assert!(serde_json::from_value::<RelationType>(json!("reboot")).is_err());
        assert!(serde_json::from_value::<RelationType>(json!("Sequel")).is_err());
    }

    #[test]
    fn anime_link_round_trips_through_json() {
        let link = AnimeLink::from(json!({
            "title": "Fullmetal Alchemist",
            "animeSeason": {"year": "2009"},
            "score": {"median": 9.1},
            "synonyms": ["FMA"],
            "sources": ["https://myanimelist.net/anime/5114", "https://kitsu.io/anime/11"]
        }));
        let value = serde_json::to_value(&link).unwrap();
        assert_eq!(value["malId"], json!("5114"));
        assert_eq!(value["kitsuId"], json!("11"));
        let restored: AnimeLink = serde_json::from_value(value.clone()).unwrap();
        assert_eq!(serde_json::to_value(&restored).unwrap(), value);
    }
}
