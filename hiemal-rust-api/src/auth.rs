use crate::AppState;
use axum::{
    body::Body,
    extract::State,
    http::{header, HeaderMap, Request, StatusCode},
    middleware::Next,
    response::IntoResponse,
    Json,
};
use serde::Serialize;
use std::sync::Arc;

#[derive(Debug, Serialize)]
pub struct ErrorResponse {
    pub status: &'static str,
    pub message: String,
}

pub async fn auth(
    State(data): State<Arc<AppState>>,
    req: Request<Body>,
    next: Next,
) -> Result<impl IntoResponse, (StatusCode, Json<ErrorResponse>)> {
    let token_opt = bearer_token(req.headers());

    let token_result = token_opt.ok_or_else(|| {
        let json_error = ErrorResponse {
            status: "fail",
            message: "No token found to validate".to_string(),
        };
        (StatusCode::UNAUTHORIZED, Json(json_error))
    });

    let secret: &str = data.config.secrets.bearer_secret.as_str();
    match token_result {
        Ok(token) => {
            if token == secret {
                Ok(next.run(req).await)
            } else {
                let json_error = ErrorResponse {
                    status: "fail",
                    message: "Provided token is invalid".to_string(),
                };
                Err((StatusCode::UNAUTHORIZED, Json(json_error)))
            }
        }
        Err(err) => Err(err),
    }
}

fn bearer_token(headers: &HeaderMap) -> Option<String> {
    headers
        .get(header::AUTHORIZATION)
        .and_then(|auth_header| auth_header.to_str().ok())
        .and_then(|token| {
            if token.starts_with("Bearer") {
                Some(token[7..].to_string())
            } else {
                None
            }
        })
}

#[cfg(test)]
mod tests {
    use super::*;
    use axum::http::HeaderValue;

    fn headers(value: Option<&'static str>) -> HeaderMap {
        let mut map = HeaderMap::new();
        if let Some(value) = value {
            map.insert(header::AUTHORIZATION, HeaderValue::from_static(value));
        }
        map
    }

    #[test]
    fn bearer_token_returns_the_credentials() {
        assert_eq!(
            bearer_token(&headers(Some("Bearer s3cr3t"))),
            Some("s3cr3t".to_string())
        );
    }

    #[test]
    fn bearer_token_requires_the_authorization_header() {
        assert_eq!(bearer_token(&headers(None)), None);
    }

    #[test]
    fn bearer_token_rejects_other_schemes() {
        assert_eq!(bearer_token(&headers(Some("Basic dXNlcjpwYXNz"))), None);
        assert_eq!(bearer_token(&headers(Some("s3cr3t"))), None);
    }

    #[test]
    fn bearer_token_rejects_non_utf8_values() {
        let mut map = HeaderMap::new();
        map.insert(
            header::AUTHORIZATION,
            HeaderValue::from_bytes(&[0xff, 0xfe]).unwrap(),
        );
        assert_eq!(bearer_token(&map), None);
    }

    /// Pins today's semantics: the scheme check only looks for the "Bearer"
    /// prefix and then drops seven bytes, so no separator is required and the
    /// first character after the prefix is lost when there is no space.
    #[test]
    fn bearer_token_matches_the_prefix_without_a_separator() {
        assert_eq!(
            bearer_token(&headers(Some("Bearers3cr3t"))),
            Some("3cr3t".to_string())
        );
    }
}
