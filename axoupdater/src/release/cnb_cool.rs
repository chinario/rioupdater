//! CNB Registry release backend

use crate::errors::*;
use crate::release::{Asset, Release};
use crate::Version;

use axoasset::reqwest::Client;
use serde::Deserialize;

const CNB_API_BASE: &str = "https://api.cnb.cool";

#[derive(Debug, Deserialize)]
struct CnbReleaseResponse {
    #[serde(default)]
    releases: Vec<CnbRelease>,
}

#[derive(Debug, Deserialize)]
struct CnbRelease {
    id: String,
    tag_name: String,
    name: String,
    #[serde(default)]
    draft: bool,
    #[serde(default)]
    prerelease: bool,
    #[serde(default)]
    is_latest: bool,
    created_at: String,
    updated_at: String,
    published_at: String,
    assets: Vec<CnbAsset>,
}

#[derive(Debug, Deserialize)]
struct CnbAsset {
    id: String,
    name: String,
    size: i64,
    url: String,
    #[serde(rename = "brower_download_url")]
    browser_download_url: String,
    #[serde(rename = "content_type")]
    content_type: String,
}

fn build_client(token: Option<&str>) -> AxoupdateResult<Client> {
    let mut builder = Client::builder();

    if let Some(token) = token {
        let mut headers = axoasset::reqwest::header::HeaderMap::new();

        // CNB API requires direct token value, not "Bearer {token}"
        headers.insert(
            "Authorization",
            axoasset::reqwest::header::HeaderValue::from_str(token)?,
        );

        // CNB API requires specific Accept header
        headers.insert(
            "Accept",
            axoasset::reqwest::header::HeaderValue::from_str("application/vnd.cnb.api+json")?,
        );

        builder = builder.default_headers(headers);
    }

    Ok(builder.build()?)
}

fn cnb_release_to_release(cnb_release: CnbRelease, repo_url: &str) -> Release {
    Release {
        tag_name: cnb_release.tag_name.clone(),
        version: Version::parse(&cnb_release.tag_name).unwrap_or_else(|_| Version::new(0, 0, 0)),
        name: cnb_release.name,
        url: repo_url.to_string(),
        assets: cnb_release
            .assets
            .into_iter()
            .map(|asset| Asset {
                url: asset.url.clone(),
                browser_download_url: asset.browser_download_url,
                name: asset.name,
            })
            .collect(),
        prerelease: cnb_release.prerelease,
    }
}

/// Get all CNB releases for a repository
pub(crate) async fn get_cnb_releases(
    name: &str,
    owner: &str,
    _app_name: &str,
    token: Option<String>,
) -> AxoupdateResult<Vec<Release>> {
    let repo_slug = format!("{}/{}", owner, name);
    let url = format!("{}/{}/-/releases", CNB_API_BASE, repo_slug);

    let client = build_client(token.as_deref())?;
    let response = client
        .get(&url)
        .send()
        .await?;

    if !response.status().is_success() {
        let status = response.status();
        let message = response.text().await.unwrap_or_default();
        return Err(AxoupdateError::Reqwest(
            axoasset::reqwest::Error::from(axoasset::reqwest::StatusCode::from_u16(status.as_u16()).unwrap()),
        ));
    }

    let cnb_response: CnbReleaseResponse = response.json().await?;
    let repo_url = format!("{}/{}/-/releases", "https://cnb.cool", repo_slug);

    Ok(cnb_response
        .releases
        .into_iter()
        .map(|r| cnb_release_to_release(r, &repo_url))
        .collect())
}

/// Get a specific CNB release by version
pub(crate) async fn get_specific_cnb_version(
    name: &str,
    owner: &str,
    _app_name: &str,
    version: &Version,
    token: Option<String>,
) -> AxoupdateResult<Release> {
    let releases = get_cnb_releases(name, owner, "", token).await?;

    releases
        .into_iter()
        .find(|r| r.version == *version)
        .ok_or_else(|| AxoupdateError::VersionNotFound {
            name: owner.to_string(),
            app_name: name.to_string(),
            version: version.to_string(),
        })
}

/// Get a specific CNB release by tag
pub(crate) async fn get_specific_cnb_tag(
    name: &str,
    owner: &str,
    _app_name: &str,
    tag: &str,
    token: Option<String>,
) -> AxoupdateResult<Release> {
    let releases = get_cnb_releases(name, owner, "", token).await?;

    releases
        .into_iter()
        .find(|r| r.tag_name == tag)
        .ok_or_else(|| AxoupdateError::VersionNotFound {
            name: owner.to_string(),
            app_name: name.to_string(),
            version: tag.to_string(),
        })
}
