//! CNB Registry 发布后端
//!
//! 此模块提供与 CNB Cool 注册表交互的功能，用于获取版本发布信息

use crate::errors::*;
use crate::release::{Asset, Release};
use crate::Version;

use axoasset::reqwest::Client;
use serde::Deserialize;

// CNB API 基础 URL
const CNB_API_BASE: &str = "https://api.cnb.cool";

// CNB 发布信息响应结构（列表接口返回数组）
#[derive(Debug, Deserialize)]
#[serde(untagged)]
enum CnbReleasesResponse {
    Array(Vec<CnbRelease>),
}

// CNB 单个发布信息
#[derive(Debug, Deserialize)]
struct CnbRelease {
    #[allow(dead_code)]
    id: String,
    // Git 标签名（如 v1.0.0）
    tag_name: String,
    // 发布名称
    name: String,
    #[serde(default)]
    #[allow(dead_code)]
    // 是否为草稿
    draft: bool,
    #[serde(default)]
    // 是否为预发布版本
    prerelease: bool,
    #[serde(default)]
    #[allow(dead_code)]
    // 是否为最新版本
    is_latest: bool,
    #[allow(dead_code)]
    // 创建时间
    created_at: String,
    #[allow(dead_code)]
    // 更新时间
    updated_at: String,
    #[allow(dead_code)]
    // 发布时间
    published_at: String,
    // 附件列表
    assets: Vec<CnbAsset>,
}

// CNB 附件结构
#[derive(Debug, Deserialize)]
struct CnbAsset {
    #[allow(dead_code)]
    id: String,
    // 附件名称
    name: String,
    #[serde(default)]
    #[allow(dead_code)]
    // 附件大小（字节）
    size: i64,
    // 附件 API URL
    url: String,
    // 浏览器下载 URL（字段名拼写错误，保持原样以匹配 API）
    #[serde(rename = "brower_download_url")]
    browser_download_url: String,
    #[allow(dead_code)]
    #[serde(rename = "content_type")]
    // 内容类型
    content_type: String,
}

// 构建 HTTP 客户端
fn build_client(token: Option<&str>) -> AxoupdateResult<Client> {
    let mut builder = Client::builder();

    if let Some(token) = token {
        let mut headers = axoasset::reqwest::header::HeaderMap::new();

        // CNB API 需要直接使用 token 值，而不是 "Bearer {token}" 格式
        let auth_value = axoasset::reqwest::header::HeaderValue::from_str(token).map_err(|e| {
            AxoupdateError::Io(std::io::Error::new(
                std::io::ErrorKind::InvalidInput,
                e.to_string(),
            ))
        })?;
        headers.insert("Authorization", auth_value);

        // CNB API 需要特定的 Accept 头
        let accept_value =
            axoasset::reqwest::header::HeaderValue::from_static("application/vnd.cnb.api+json");
        headers.insert("Accept", accept_value);

        builder = builder.default_headers(headers);
    }

    Ok(builder.build()?)
}

// 将 CNB 发布信息转换为通用 Release 结构
fn cnb_release_to_release(cnb_release: CnbRelease, repo_url: &str) -> Release {
    Release {
        tag_name: cnb_release.tag_name.clone(),
        // 尝试从标签名解析版本号，失败则返回 0.0.0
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

// 从 CNB 发布信息创建 Release，过滤掉没有安装器的发布
fn cnb_release_to_release_checked(
    cnb_release: CnbRelease,
    repo_url: &str,
    app_name: &str,
) -> Option<Release> {
    // 检查是否包含安装器附件
    let has_installer = cnb_release
        .assets
        .iter()
        .any(|asset| asset.name.starts_with(&format!("{app_name}-installer")));

    if has_installer {
        Some(cnb_release_to_release(cnb_release, repo_url))
    } else {
        None
    }
}

/// 获取最新的 CNB 发布信息
pub(crate) async fn get_latest_cnb_release(
    name: &str,            // 仓库名称
    owner: &str,           // 仓库所有者
    app_name: &str,        // 应用名称
    token: Option<String>, // 可选的访问令牌
) -> AxoupdateResult<Option<Release>> {
    let repo_slug = format!("{}/{}", owner, name);
    let url = format!("{}/{}/-/releases/latest", CNB_API_BASE, repo_slug);

    let client = build_client(token.as_deref())?;
    let response = client.get(&url).send().await?;

    if !response.status().is_success() {
        // 如果没有稳定版本，返回 None
        if response.status().as_u16() == 404 {
            return Ok(None);
        }
        let status = response.status();
        let message = response.text().await.unwrap_or_default();
        return Err(AxoupdateError::Io(std::io::Error::other(format!(
            "CNB API 错误: {} - {}",
            status.as_u16(),
            message
        ))));
    }

    let cnb_release: CnbRelease = response.json().await?;
    let repo_url = format!("{}/{}/-/releases", "https://cnb.cool", repo_slug);

    // 检查是否包含安装器附件
    let has_installer = cnb_release
        .assets
        .iter()
        .any(|asset| asset.name.starts_with(&format!("{app_name}-installer")));

    if has_installer {
        Ok(Some(cnb_release_to_release(cnb_release, &repo_url)))
    } else {
        // 如果 latest 发布没有安装器，返回 None 以便回退到遍历发布列表
        Ok(None)
    }
}

/// 获取指定仓库的所有 CNB 发布信息（支持分页）
pub(crate) async fn get_cnb_releases(
    name: &str,            // 仓库名称
    owner: &str,           // 仓库所有者
    app_name: &str,        // 应用名称
    token: Option<String>, // 可选的访问令牌
) -> AxoupdateResult<Vec<Release>> {
    let repo_slug = format!("{}/{}", owner, name);
    let repo_url = format!("{}/{}/-/releases", "https://cnb.cool", repo_slug);
    let mut all_releases: Vec<Release> = vec![];
    let mut page: u32 = 1;
    let page_size: u32 = 100; // 使用较大的页面大小以减少请求次数
    let mut has_more = true;

    let client = build_client(token.as_deref())?;

    while has_more {
        let url = format!(
            "{}/{}/-/releases?page={}&page_size={}",
            CNB_API_BASE, repo_slug, page, page_size
        );

        let response = client.get(&url).send().await?;

        if !response.status().is_success() {
            let status = response.status();
            let message = response.text().await.unwrap_or_default();
            return Err(AxoupdateError::Io(std::io::Error::other(format!(
                "CNB API 错误: {} - {}",
                status.as_u16(),
                message
            ))));
        }

        let cnb_releases: Vec<CnbRelease> = response.json().await?;

        // 如果当前页没有数据，说明已到最后一页
        if cnb_releases.is_empty() {
            has_more = false;
        } else {
            // 过滤掉没有安装器的发布
            let original_len = cnb_releases.len();
            let releases: Vec<Release> = cnb_releases
                .into_iter()
                .filter_map(|r| cnb_release_to_release_checked(r, &repo_url, app_name))
                .collect();

            all_releases.extend(releases);

            // 如果返回的数量少于页面大小，说明已到最后一页
            if original_len < page_size as usize {
                has_more = false;
            } else {
                page += 1;
            }
        }
    }

    Ok(all_releases)
}

/// 根据版本号获取特定的 CNB 发布信息
pub(crate) async fn get_specific_cnb_version(
    name: &str,            // 仓库名称
    owner: &str,           // 仓库所有者
    app_name: &str,        // 应用名称
    version: &Version,     // 要查找的版本号
    token: Option<String>, // 可选的访问令牌
) -> AxoupdateResult<Release> {
    let releases = get_cnb_releases(name, owner, app_name, token).await?;

    releases
        .into_iter()
        .find(|r| r.version == *version)
        .ok_or_else(|| AxoupdateError::VersionNotFound {
            name: owner.to_string(),
            app_name: name.to_string(),
            version: version.to_string(),
        })
}

/// 根据标签获取特定的 CNB 发布信息
pub(crate) async fn get_specific_cnb_tag(
    name: &str,            // 仓库名称
    owner: &str,           // 仓库所有者
    _app_name: &str,       // 应用名称
    tag: &str,             // 要查找的标签（如 v1.0.0）
    token: Option<String>, // 可选的访问令牌
) -> AxoupdateResult<Release> {
    let repo_slug = format!("{}/{}", owner, name);
    let url = format!("{}/{}/-/releases/tags/{}", CNB_API_BASE, repo_slug, tag);

    let client = build_client(token.as_deref())?;
    let response = client.get(&url).send().await?;

    if !response.status().is_success() {
        return Err(AxoupdateError::VersionNotFound {
            name: owner.to_string(),
            app_name: name.to_string(),
            version: tag.to_string(),
        });
    }

    let cnb_release: CnbRelease = response.json().await?;
    let repo_url = format!("{}/{}/-/releases", "https://cnb.cool", repo_slug);

    Ok(cnb_release_to_release(cnb_release, &repo_url))
}
