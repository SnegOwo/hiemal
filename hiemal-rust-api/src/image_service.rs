use crate::{
    cache_service::CacheService,
    file_storage_service::{FileStorageService, SignedURLResponse}, model::File,
};

pub struct ImageService {
    pub storage_service: FileStorageService,
    pub cache_service: CacheService,
}
impl ImageService {
    pub async fn get_image_url(&self, image_type: String, image_id: String) -> SignedURLResponse {
        check_image_type(&image_type);
        let cached_image: Option<SignedURLResponse> = self
            .cache_service
            .get_cache_by_id(image_type.as_str(), image_id.clone())
            .await;
        match cached_image {
            Some(response) => response,
            None => {
                let expiry = 3600 * 24 *30;
                let image_path = public_image(&image_id);
                let signed_urlresponse = self
                    .storage_service
                    .get_image_url(image_type.to_string(), image_path, expiry)
                    .await;
                self.cache_service
                    .set_cache_by_id(&image_type, image_id, &signed_urlresponse, Some(expiry))
                    .await;
                signed_urlresponse
            }
        }
    }

    pub async fn save_image(&self, image_type: String, image_id: String, file: File) {
        check_image_type(&image_type);
        let image_path = public_image(&image_id);
        self.storage_service
            .save_image(image_type.to_string(), image_path, file)
            .await;
        self.cache_service
            .delete_by_id(image_type.as_str(), image_id)
            .await;
    }

    pub async fn delete_image(&self, image_type: String, image_id: String) {
        check_image_type(&image_type);
        let image_path = public_image(&image_id);
        self.storage_service
            .delete_image(image_type.to_string(), image_path)
            .await;
        self.cache_service
            .delete_by_id(image_type.as_str(), image_id)
            .await;
    }
    
}

fn check_image_type(image_type: &String) {
    if *image_type != "user-bgs" {
        panic!("Invalid image type");
    }
}

fn public_image(image_id: &String) -> String {
    format!("public/{}.image", image_id)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn public_image_builds_the_storage_path() {
        assert_eq!(
            public_image(&"avatar".to_string()),
            "public/avatar.image".to_string()
        );
        assert_eq!(
            public_image(&"user-42".to_string()),
            "public/user-42.image".to_string()
        );
    }

    #[test]
    fn public_image_keeps_ids_verbatim() {
        assert_eq!(
            public_image(&"../escape".to_string()),
            "public/../escape.image".to_string()
        );
    }

    #[test]
    fn check_image_type_accepts_user_backgrounds() {
        check_image_type(&"user-bgs".to_string());
    }

    #[test]
    #[should_panic(expected = "Invalid image type")]
    fn check_image_type_rejects_other_buckets() {
        check_image_type(&"avatars".to_string());
    }

    #[test]
    fn image_service_can_be_built_without_network_access() {
        let service = crate::test_support::image_service();
        assert_eq!(
            service.storage_service.config.secrets.subastorage_url,
            "https://storage.example.test"
        );
    }
}
