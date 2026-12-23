use std::{
    collections::HashSet,
    hash::{Hash, Hasher},
};

use serde::{Deserialize, Serialize};

use crate::model::{Anime, AnimeLink};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ContentGraphDTO {
    pub nodes: HashSet<ContentNodeDTO>,
    pub edges: Vec<EdgeDTO>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ContentNodeDTO {
    pub id: i64,
    pub title: String,
    pub main_picture: Option<MainPictureDTO>,
    pub mean: Option<f64>,
    pub media_type: Option<String>,
    pub status: Option<String>,
    pub start_season: Option<SeasonDTO>,
    pub alternative_titles: Option<AlternateTitlesDTO>,
}

impl Eq for ContentNodeDTO {}

impl PartialEq for ContentNodeDTO {
    fn eq(&self, other: &Self) -> bool {
        self.id == other.id
    }
}

impl Hash for ContentNodeDTO {
    fn hash<H: Hasher>(&self, state: &mut H) {
        self.id.hash(state);
    }
}

impl From<Anime> for ContentNodeDTO {
    fn from(anime: Anime) -> Self {
        ContentNodeDTO {
            id: anime.id,
            title: anime.title,
            main_picture: anime.main_picture.map(|main_picture| main_picture.into()),
            mean: anime.mean,
            media_type: anime.media_type,
            status: anime.status,
            start_season: anime.start_season.map(|season| season.into()),
            alternative_titles: anime
                .alternative_titles
                .map(|alternate_titles| alternate_titles.into()),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AlternateTitlesDTO {
    pub en: Option<String>,
    pub ja: Option<String>,
}

impl From<crate::model::AlternateTitles> for AlternateTitlesDTO {
    fn from(alternate_titles: crate::model::AlternateTitles) -> Self {
        AlternateTitlesDTO {
            en: alternate_titles.en,
            ja: alternate_titles.ja,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EdgeDTO {
    pub source: i64,
    pub target: i64,
    pub relation_type: RelationTypeDTO,
}

impl From<crate::model::Edge> for EdgeDTO {
    fn from(edge: crate::model::Edge) -> Self {
        EdgeDTO {
            source: edge.source,
            target: edge.target,
            relation_type: edge.relation_type.into(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct MainPictureDTO {
    pub medium: String,
    pub large: String,
}

impl From<crate::model::MainPicture> for MainPictureDTO {
    fn from(main_picture: crate::model::MainPicture) -> Self {
        MainPictureDTO {
            medium: main_picture.medium,
            large: main_picture.large,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SeasonDTO {
    pub year: i64,
    pub season: String,
}

impl From<crate::model::Season> for SeasonDTO {
    fn from(season: crate::model::Season) -> Self {
        SeasonDTO {
            year: season.year,
            season: season.season,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub enum RelationTypeDTO {
    #[serde(rename(serialize = "sequel", deserialize = "sequel"))]
    Sequel,
    #[serde(rename(serialize = "prequel", deserialize = "prequel"))]
    Prequel,
    #[serde(rename(serialize = "alternative_setting", deserialize = "alternative_setting"))]
    AlternativeSetting,
    #[serde(rename(serialize = "alternative_version", deserialize = "alternative_version"))]
    AlternativeVersion,
    #[serde(rename(serialize = "side_story", deserialize = "side_story"))]
    SideStory,
    #[serde(rename(serialize = "parent_story", deserialize = "parent_story"))]
    ParentStory,
    #[serde(rename(serialize = "summary", deserialize = "summary"))]
    Summary,
    #[serde(rename(serialize = "full_story", deserialize = "full_story"))]
    FullStory,
    #[serde(rename(serialize = "spin_off", deserialize = "spin_off"))]
    SpinOff,
    #[serde(rename(serialize = "character", deserialize = "character"))]
    Character,
    #[serde(rename(serialize = "other", deserialize = "other"))]
    Other,
}

impl From<crate::model::RelationType> for RelationTypeDTO {
    fn from(relation_type: crate::model::RelationType) -> Self {
        match relation_type {
            crate::model::RelationType::Sequel => RelationTypeDTO::Sequel,
            crate::model::RelationType::Prequel => RelationTypeDTO::Prequel,
            crate::model::RelationType::AlternativeSetting => RelationTypeDTO::AlternativeSetting,
            crate::model::RelationType::AlternativeVersion => RelationTypeDTO::AlternativeVersion,
            crate::model::RelationType::SideStory => RelationTypeDTO::SideStory,
            crate::model::RelationType::ParentStory => RelationTypeDTO::ParentStory,
            crate::model::RelationType::Summary => RelationTypeDTO::Summary,
            crate::model::RelationType::FullStory => RelationTypeDTO::FullStory,
            crate::model::RelationType::SpinOff => RelationTypeDTO::SpinOff,
            crate::model::RelationType::Character => RelationTypeDTO::Character,
            crate::model::RelationType::Other => RelationTypeDTO::Other,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AnimeLinkDTO {
    pub title: Option<String>,
    pub picture: Option<String>,
    pub year: Option<String>,
    #[serde(rename(serialize = "malId", deserialize = "malId"))]
    pub mal_id: Option<String>,
    #[serde(rename(serialize = "anilistId", deserialize = "anilistId"))]
    pub anilist_id: Option<String>,
    #[serde(rename(serialize = "kitsuId", deserialize = "kitsuId"))]
    pub kitsu_id: Option<String>,
    #[serde(rename(serialize = "animePlanet", deserialize = "animePlanet"))]
    pub anime_planet: Option<String>,
}

impl From<AnimeLink> for AnimeLinkDTO {
    fn from(anime: AnimeLink) -> Self {
        AnimeLinkDTO {
            title: anime.title,
            anilist_id: anime.anilist_id,
            mal_id: anime.mal_id,
            kitsu_id: anime.kitsu_id,
            anime_planet: anime.anime_planet,
            picture: anime.picture,
            year: anime.year,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{AlternateTitles, MainPicture, RelationType, Season};
    use serde_json::json;

    fn anime(related: bool) -> Anime {
        Anime {
            id: 5114,
            title: "Fullmetal Alchemist: Brotherhood".to_string(),
            main_picture: Some(MainPicture {
                medium: "m.jpg".to_string(),
                large: "l.jpg".to_string(),
            }),
            mean: Some(9.1),
            media_type: Some("tv".to_string()),
            status: Some("finished_airing".to_string()),
            start_season: Some(Season {
                year: 2009,
                season: "spring".to_string(),
            }),
            related_anime: None,
            alternative_titles: if related {
                Some(AlternateTitles {
                    en: Some("FMA:B".to_string()),
                    ja: None,
                })
            } else {
                None
            },
        }
    }

    #[test]
    fn content_node_copies_every_field_from_an_anime() {
        let node = ContentNodeDTO::from(anime(true));
        assert_eq!(node.id, 5114);
        assert_eq!(node.title, "Fullmetal Alchemist: Brotherhood");
        assert_eq!(node.mean, Some(9.1));
        assert_eq!(node.media_type.as_deref(), Some("tv"));
        assert_eq!(node.status.as_deref(), Some("finished_airing"));
        assert_eq!(node.main_picture.as_ref().unwrap().large, "l.jpg");
        assert_eq!(node.start_season.as_ref().unwrap().year, 2009);
        assert_eq!(node.start_season.as_ref().unwrap().season, "spring");
        assert_eq!(
            node.alternative_titles.as_ref().unwrap().en.as_deref(),
            Some("FMA:B")
        );
    }

    #[test]
    fn content_node_keeps_missing_options_empty() {
        let mut source = anime(false);
        source.main_picture = None;
        source.mean = None;
        source.media_type = None;
        source.status = None;
        source.start_season = None;

        let node = ContentNodeDTO::from(source);
        assert!(node.main_picture.is_none());
        assert!(node.mean.is_none());
        assert!(node.media_type.is_none());
        assert!(node.status.is_none());
        assert!(node.start_season.is_none());
        assert!(node.alternative_titles.is_none());
    }

    #[test]
    fn content_nodes_are_equal_and_hash_by_id_only() {
        let first = ContentNodeDTO {
            id: 7,
            title: "First".to_string(),
            ..Default::default()
        };
        let second = ContentNodeDTO {
            id: 7,
            title: "Different title".to_string(),
            mean: Some(1.0),
            ..Default::default()
        };
        assert_eq!(first, second);

        let mut nodes: HashSet<ContentNodeDTO> = HashSet::new();
        nodes.insert(first);
        nodes.insert(second);
        assert_eq!(nodes.len(), 1);
    }

    #[test]
    fn content_nodes_with_different_ids_stay_distinct() {
        let mut nodes: HashSet<ContentNodeDTO> = HashSet::new();
        nodes.insert(ContentNodeDTO {
            id: 1,
            ..Default::default()
        });
        nodes.insert(ContentNodeDTO {
            id: 2,
            ..Default::default()
        });
        assert_eq!(nodes.len(), 2);
    }

    #[test]
    fn edge_dto_maps_source_target_and_relation() {
        let edge = EdgeDTO::from(crate::model::Edge {
            source: 1,
            target: 2,
            relation_type: RelationType::SideStory,
        });
        assert_eq!(edge.source, 1);
        assert_eq!(edge.target, 2);
        assert_eq!(
            serde_json::to_value(&edge.relation_type).unwrap(),
            json!("side_story")
        );
    }

    #[test]
    fn relation_type_dto_matches_the_mal_names() {
        let cases = [
            (RelationTypeDTO::Sequel, "sequel"),
            (RelationTypeDTO::Prequel, "prequel"),
            (RelationTypeDTO::AlternativeSetting, "alternative_setting"),
            (RelationTypeDTO::AlternativeVersion, "alternative_version"),
            (RelationTypeDTO::SideStory, "side_story"),
            (RelationTypeDTO::ParentStory, "parent_story"),
            (RelationTypeDTO::Summary, "summary"),
            (RelationTypeDTO::FullStory, "full_story"),
            (RelationTypeDTO::SpinOff, "spin_off"),
            (RelationTypeDTO::Character, "character"),
            (RelationTypeDTO::Other, "other"),
        ];
        for (relation_type, name) in cases {
            let serialized = serde_json::to_value(&relation_type).unwrap();
            assert_eq!(serialized, json!(name));
            let restored: RelationTypeDTO = serde_json::from_value(serialized).unwrap();
            assert_eq!(serde_json::to_value(&restored).unwrap(), json!(name));
        }
    }

    #[test]
    fn relation_type_dto_rejects_unknown_values() {
        assert!(serde_json::from_value::<RelationTypeDTO>(json!("unknown")).is_err());
    }

    #[test]
    fn season_and_picture_dto_convert_directly() {
        let season = SeasonDTO::from(Season {
            year: 2024,
            season: "winter".to_string(),
        });
        assert_eq!(season.year, 2024);
        assert_eq!(season.season, "winter");

        let picture = MainPictureDTO::from(MainPicture {
            medium: "m.jpg".to_string(),
            large: "l.jpg".to_string(),
        });
        assert_eq!(picture.medium, "m.jpg");
        assert_eq!(picture.large, "l.jpg");
    }

    #[test]
    fn alternate_titles_dto_keeps_both_languages() {
        let titles = AlternateTitlesDTO::from(AlternateTitles {
            en: Some("English".to_string()),
            ja: Some("日本語".to_string()),
        });
        assert_eq!(titles.en.as_deref(), Some("English"));
        assert_eq!(titles.ja.as_deref(), Some("日本語"));
    }

    #[test]
    fn anime_link_dto_serializes_camel_case_tracker_ids() {
        let dto = AnimeLinkDTO::from(crate::model::AnimeLink {
            title: Some("Fullmetal Alchemist".to_string()),
            picture: Some("https://cdn/p.jpg".to_string()),
            year: Some("2009".to_string()),
            synonyms: Some(vec!["FMA".to_string()]),
            mean: 9.1,
            mal_id: Some("5114".to_string()),
            anilist_id: Some("5114".to_string()),
            kitsu_id: Some("11".to_string()),
            anime_planet: Some("fma".to_string()),
        });
        let value = serde_json::to_value(&dto).unwrap();
        assert_eq!(value["malId"], json!("5114"));
        assert_eq!(value["anilistId"], json!("5114"));
        assert_eq!(value["kitsuId"], json!("11"));
        assert_eq!(value["animePlanet"], json!("fma"));
        assert_eq!(value["title"], json!("Fullmetal Alchemist"));
        assert_eq!(value["year"], json!("2009"));
    }

    #[test]
    fn anime_link_dto_round_trips_from_camel_case_json() {
        let dto: AnimeLinkDTO =
            serde_json::from_value(json!({"malId": "5114", "anilistId": "5114"})).unwrap();
        assert_eq!(dto.mal_id.as_deref(), Some("5114"));
        assert_eq!(dto.anilist_id.as_deref(), Some("5114"));
        assert!(dto.title.is_none());
        assert!(dto.picture.is_none());
    }

    #[test]
    fn content_graph_round_trips_through_json() {
        let mut nodes: HashSet<ContentNodeDTO> = HashSet::new();
        nodes.insert(ContentNodeDTO::from(anime(false)));
        let graph = ContentGraphDTO {
            nodes,
            edges: vec![EdgeDTO::from(crate::model::Edge {
                source: 5114,
                target: 121,
                relation_type: RelationType::Sequel,
            })],
        };

        let value = serde_json::to_value(&graph).unwrap();
        assert_eq!(value["edges"][0]["source"], json!(5114));
        assert_eq!(value["edges"][0]["relation_type"], json!("sequel"));

        let restored: ContentGraphDTO = serde_json::from_value(value.clone()).unwrap();
        assert_eq!(serde_json::to_value(&restored).unwrap(), value);
    }
}
