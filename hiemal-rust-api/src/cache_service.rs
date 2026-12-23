use std::collections::HashMap;

use crate::config::Config;
use aws_sdk_dynamodb::types::AttributeValue;
use serde::{de::DeserializeOwned, Serialize};

#[derive(Debug, Clone)]
pub struct CacheService {
    pub config: Config,
}

impl CacheService {
    pub async fn check_aws_get_item(&self) -> () {
        match self
            .config
            .secrets
            .dynamo_db
            .get_item()
            .table_name(self.config.secrets.table_name.clone())
            .key("pk", AttributeValue::S("PK#HEALTH".to_string()))
            .key("sk", AttributeValue::S("HEALTH".to_string()))
            .send()
            .await
            .unwrap()
            .item
        {
            Some(item) => {
                println!("Item found in AWS DynamoDB, {:?}", item);
            }
            None => {
                panic!("No item found in AWS DynamoDB");
            }
        }
    }
    pub async fn get_cache_by_id<T: DeserializeOwned + Clone>(
        &self,
        content_type: &str,
        id: String,
    ) -> Option<T> {
        self.get_by_id(content_type, id, "CACHE").await
    }
    pub async fn get_link_by_id<T: DeserializeOwned + Clone>(
        &self,
        content_type: &str,
        id: String,
    ) -> Option<T> {
        self.get_by_id(content_type, id, "LINK").await
    }
    pub async fn get_by_id<T: DeserializeOwned + Clone>(
        &self,
        content_type: &str,
        id: String,
        pk_type: &str,
    ) -> Option<T> {
        let client = self.config.secrets.dynamo_db.clone();
        let pk = format!("{}#{}_{}", pk_type, content_type, id);
        let result = client
            .get_item()
            .table_name(self.config.secrets.table_name.clone())
            .key("pk", AttributeValue::S(pk))
            .key("sk", AttributeValue::S("metadata".to_string()))
            .send()
            .await
            .map(|x| x.item)
            .map(|item| match item {
                Some(item) => deserialize_item(item),
                None => None,
            });
        match result {
            Ok(item) => item,
            Err(_) => None,
        }
    }

    fn add_ttl_in_secs_to_current_time(&self, ttl: i64) -> i64 {
        let current_time = chrono::Utc::now().timestamp();
        return current_time + ttl;
    }

    pub async fn set_cache_by_id<T: Serialize + std::marker::Sync + std::marker::Send>(
        &self,
        content_type: &str,
        id: String,
        data: &T,
        expiry: Option<i64>,
    ) -> Option<()> {
        self.set_by_id("CACHE", format!("{}_{}", content_type, id), data, expiry).await
    }

    pub async fn set_by_id<T: Serialize + std::marker::Sync + std::marker::Send>(
        &self,
        pk_type: &str,
        id: String,
        data: &T,
        expiry: Option<i64>,
    ) -> Option<()> {
        let pk = format!("{}#{}", pk_type, id);
        let vec_data = vec![data];
        let value = serde_json::to_string(&vec_data).unwrap();
        let mut item_builder = self
            .config
            .secrets
            .dynamo_db
            .put_item()
            .table_name(self.config.secrets.table_name.clone())
            .item("pk".to_string(), AttributeValue::S(pk))
            .item("sk".to_string(), AttributeValue::S("metadata".to_string()))
            .item("cached_data".to_string(), AttributeValue::S(value));
        if expiry.is_some() {
            let ttl = self.add_ttl_in_secs_to_current_time(expiry.unwrap());
            item_builder = item_builder.item("ttl".to_string(), AttributeValue::N(ttl.to_string()));
        }
        let result = item_builder.send().await;
        match result {
            Ok(_) => Some(()),
            Err(_) => None,
        }
    }


    pub async fn set_link_by_id(
        &self,
        id: &str,
        data: HashMap<String, String>,
        expiry: Option<i64>,
    ) -> Option<()> {
        let pk = format!("LINK#{}", id);
        let mut item_builder = self
            .config
            .secrets
            .dynamo_db
            .put_item()
            .table_name(self.config.secrets.table_name.clone())
            .item("pk".to_string(), AttributeValue::S(pk))
            .item("sk".to_string(), AttributeValue::S("metadata".to_string()));
        for (key, value) in data {
            item_builder = item_builder.item(key, AttributeValue::S(value));
        }
        if expiry.is_some() {
            let ttl = self.add_ttl_in_secs_to_current_time(expiry.unwrap());
            item_builder = item_builder.item("ttl".to_string(), AttributeValue::N(ttl.to_string()));
        }
        let result = item_builder.send().await;
        match result {
            Ok(_) => Some(()),
            Err(_) => None,
        }
    }

    pub async fn delete_by_id(&self, content_type: &str, id: String) {
        let pk = format!("CACHE#{}_{}", content_type, id);
        let client = self.config.secrets.dynamo_db.clone();
        let result = client
            .delete_item()
            .table_name(self.config.secrets.table_name.clone())
            .key("pk", AttributeValue::S(pk))
            .key("sk", AttributeValue::S("metadata".to_string()))
            .send()
            .await;
        match result {
            Ok(_) => (),
            Err(_) => (),
        }
    }
}

fn deserialize_item<T: DeserializeOwned + Clone>(
    item: std::collections::HashMap<String, AttributeValue>,
) -> Option<T> {
    let json = item
        .get("cached_data")
        .or(item.get("data"))
        .unwrap()
        .as_s()
        .as_ref()
        .unwrap()
        .to_string();
    let vector: Vec<T> = serde_json::from_str(&json).unwrap();
    Some(vector[0].clone())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn item(entries: &[(&str, &str)]) -> HashMap<String, AttributeValue> {
        let mut item: HashMap<String, AttributeValue> = HashMap::new();
        item.insert(
            "pk".to_string(),
            AttributeValue::S("CACHE#anime_5114".to_string()),
        );
        for (key, value) in entries {
            item.insert(key.to_string(), AttributeValue::S(value.to_string()));
        }
        item
    }

    #[test]
    fn ttl_is_added_on_top_of_the_current_time() {
        let service = crate::test_support::cache_service();
        let before = chrono::Utc::now().timestamp();
        let ttl = service.add_ttl_in_secs_to_current_time(3600);
        let after = chrono::Utc::now().timestamp();
        assert!(ttl >= before + 3600);
        assert!(ttl <= after + 3600);
    }

    #[test]
    fn ttl_of_zero_expires_immediately() {
        let service = crate::test_support::cache_service();
        let before = chrono::Utc::now().timestamp();
        let ttl = service.add_ttl_in_secs_to_current_time(0);
        let after = chrono::Utc::now().timestamp();
        assert!(ttl >= before);
        assert!(ttl <= after);
    }

    #[test]
    fn ttl_supports_a_month_long_cache_window() {
        let service = crate::test_support::cache_service();
        let month = 3600 * 24 * 30;
        let before = chrono::Utc::now().timestamp();
        let ttl = service.add_ttl_in_secs_to_current_time(month);
        assert_eq!(ttl - before, month);
    }

    #[test]
    fn deserialize_item_reads_the_first_cached_element() {
        let payload = serde_json::to_string(&vec![json!({"id": 5114})]).unwrap();
        let value: Option<serde_json::Value> = deserialize_item(item(&[("cached_data", &payload)]));
        assert_eq!(value.unwrap()["id"], json!(5114));
    }

    #[test]
    fn deserialize_item_accepts_the_legacy_data_key() {
        let payload = serde_json::to_string(&vec![json!({"signedURL": "/object/sign/x"})]).unwrap();
        let value: Option<serde_json::Value> = deserialize_item(item(&[("data", &payload)]));
        assert_eq!(value.unwrap()["signedURL"], json!("/object/sign/x"));
    }

    #[test]
    fn deserialize_item_round_trips_a_typed_struct() {
        let payload = serde_json::to_string(&vec![json!({"id": 1, "title": "Cached"})]).unwrap();
        let value: Option<crate::model::Anime> =
            deserialize_item(item(&[("cached_data", &payload)]));
        let anime = value.unwrap();
        assert_eq!(anime.id, 1);
        assert_eq!(anime.title, "Cached");
    }
}
