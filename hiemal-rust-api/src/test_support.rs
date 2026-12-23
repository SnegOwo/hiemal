// Test-only helpers that build service graphs without touching the network.
// The DynamoDB client is constructed from an explicit static configuration so no
// credential provider chain, region lookup or IMDS call is ever contacted.

use std::collections::HashMap;
use std::sync::Arc;

use futures::lock::Mutex;

use crate::anime_link_service::AnimeLinkService;
use crate::anime_service::AnimeService;
use crate::cache_service::CacheService;
use crate::config::{Config, Secrets};
use crate::file_storage_service::FileStorageService;
use crate::image_service::ImageService;
use crate::mal_api::MalAPI;
use crate::model::AnimeLink;

pub(crate) fn dynamo_client() -> aws_sdk_dynamodb::Client {
    let config = aws_sdk_dynamodb::Config::builder()
        .behavior_version(aws_sdk_dynamodb::config::BehaviorVersion::latest())
        .region(aws_sdk_dynamodb::config::Region::new("us-east-1"))
        .build();
    aws_sdk_dynamodb::Client::from_conf(config)
}

pub(crate) fn test_config() -> Config {
    Config {
        base_url: "https://api.myanimelist.net/v2".to_string(),
        secrets: Secrets {
            mal_client_id: "test-client-id".to_string(),
            bearer_secret: "test-bearer-secret".to_string(),
            rediscloud_url: "redis://localhost:6379".to_string(),
            subastorage_url: "https://storage.example.test".to_string(),
            subastorage_key: "test-storage-key".to_string(),
            dynamo_db: dynamo_client(),
            table_name: "hiemal-test".to_string(),
            anime_db_url: "https://anime-db.example.test/data.json".to_string(),
        },
    }
}

pub(crate) fn cache_service() -> CacheService {
    CacheService {
        config: test_config(),
    }
}

pub(crate) fn anime_link_service() -> AnimeLinkService {
    AnimeLinkService {
        config: test_config(),
        link_map: Arc::new(Mutex::new(HashMap::new())),
    }
}

pub(crate) fn anime_service() -> AnimeService {
    let config = test_config();
    AnimeService {
        config: config.clone(),
        mal_api: MalAPI {
            config: config.clone(),
        },
        cache_service: CacheService {
            config: config.clone(),
        },
        anime_link_service: AnimeLinkService {
            config,
            link_map: Arc::new(Mutex::new(HashMap::new())),
        },
    }
}

pub(crate) fn image_service() -> ImageService {
    let config = test_config();
    ImageService {
        storage_service: FileStorageService {
            config: config.clone(),
        },
        cache_service: CacheService { config },
    }
}

pub(crate) fn anime_link(title: Option<&str>, synonyms: Option<Vec<&str>>, mean: f64) -> AnimeLink {
    AnimeLink {
        title: title.map(|t| t.to_string()),
        picture: None,
        year: None,
        synonyms: synonyms.map(|s| s.into_iter().map(|v| v.to_string()).collect()),
        mean,
        mal_id: None,
        anilist_id: None,
        kitsu_id: None,
        anime_planet: None,
    }
}
