#!/bin/bash
set -e

# Apply CNB Registry patch to axoupdater source code
# This script automatically modifies the source code to add CNB Registry support

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

echo "Applying CNB Registry support patch..."
echo "Project root: $PROJECT_ROOT"

# 1. Add Cnb variant to ReleaseSourceType enum
echo "[1/6] Adding Cnb to ReleaseSourceType enum..."

if grep -q "Cnb," "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    echo "  ✓ Cnb variant already exists"
else
    # Insert Cnb variant into the enum
    sed -i '/pub enum ReleaseSourceType {/,/}/ {
        /Axo,/a\
    \    /// CNB Registry Releases\
    \    Cnb,
    }' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"

    echo "  ✓ Cnb variant added"
fi

# 2. Update Display implementation
echo "[2/6] Updating Display implementation..."

if grep -q 'Self::Cnb =>' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    echo "  ✓ Display implementation already updated"
else
    sed -i '/Self::Axo => write!(f, "axodotdev"),/a\
            Self::Cnb => write!(f, "cnb.cool"),' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"
    echo "  ✓ Display implementation updated"
fi

# 3. Add module declaration
echo "[3/6] Adding cnb_cool module declaration..."

if grep -q 'cnb_cool;' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    echo "  ✓ Module declaration already exists"
else
    sed -i '/github;/a\
#[cfg(feature = "cnb_registry")]\
pub(crate) mod cnb_cool;' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"
    echo "  ✓ Module declaration added"
fi

# 4. Add cnb field to AuthorizationTokens
echo "[4/6] Adding cnb field to AuthorizationTokens..."

if grep -q 'cnb: Option<String>,' "$PROJECT_ROOT/axoupdater/src/lib.rs"; then
    echo "  ✓ cnb field already exists"
else
    sed -i '/struct AuthorizationTokens {/,/^};$/ {
        /axodotdev: Option<String>,$/a\
    \    cnb: Option<String>,
    }' "$PROJECT_ROOT/axoupdater/src/lib.rs"
    echo "  ✓ cnb field added"
fi

# 5. Add set_cnb_token method
echo "[5/6] Adding set_cnb_token method..."

if grep -q 'pub fn set_cnb_token' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    echo "  ✓ set_cnb_token method already exists"
else
    # Find the end of set_axo_token method and add new method after it
    sed -i '/pub fn set_axo_token(&mut self, token: &str) -> &mut AxoUpdater {/,/}/ {
        /self$/a\
\
    }\
\
    /// Configures AxoUpdater to use a specific CNB Registry token when performing requests.\
    pub fn set_cnb_token(&mut self, token: &str) -> &mut AxoUpdater {\
        self.tokens.cnb = Some(token.to_owned());\
        self\
    }
    }' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"
    echo "  ✓ set_cnb_token method added"
fi

# 6. Update get_specific_version function
echo "[6/6] Updating get_specific_version function..."

if grep -q 'ReleaseSourceType::Cnb =>' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    echo "  ✓ get_specific_version already updated"
else
    # Add CNB variant handling to match statement
    sed -i '/ReleaseSourceType::Axo => {/,/^        \[cfg(not(feature = "axo_releases"))\]/ {
        /^        \[cfg(not(feature = "axo_releases"))\]/a\
        }\
        #[cfg(feature = "cnb_registry")]\
        ReleaseSourceType::Cnb => {\
            cnb_cool::get_specific_cnb_version(name, owner, app_name, version, tokens.cnb.clone()).await?\
        }\
        #[cfg(not(feature = "cnb_registry"))]\
        ReleaseSourceType::Cnb => {\
            return Err(AxoupdateError::BackendDisabled {\
                backend: "cnb.cool".to_owned(),\
            })\
        }
    }' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"
    echo "  ✓ get_specific_version updated"
fi

# 7. Update get_specific_tag function
echo "[7/8] Updating get_specific_tag function..."

if grep -q 'get_specific_cnb_tag' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    echo "  ✓ get_specific_tag already updated"
else
    sed -i '/ReleaseSourceType::Axo => {/,/^        \[cfg(not(feature = "axo_releases"))\]/ {
        /^        \[cfg(not(feature = "axo_releases"))\]/a\
        }\
        #[cfg(feature = "cnb_registry")]\
        ReleaseSourceType::Cnb => {\
            cnb_cool::get_specific_cnb_tag(name, owner, app_name, tag, tokens.cnb.clone()).await?\
        }\
        #[cfg(not(feature = "cnb_registry"))]\
        ReleaseSourceType::Cnb => {\
            return Err(AxoupdateError::BackendDisabled {\
                backend: "cnb.cool".to_owned(),\
            })\
        }
    }' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"
    echo "  ✓ get_specific_tag updated"
fi

# 8. Update get_release_list function
echo "[8/8] Updating get_release_list function..."

if grep -q 'get_cnb_releases' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    echo "  ✓ get_release_list already updated"
else
    sed -i '/ReleaseSourceType::Axo => axodotdev::get_axo_releases(name, owner, app_name).await?,/ {
        /axodotdev::get_axo_releases(name, owner, app_name).await?,/a\
        #[cfg(feature = "cnb_registry")]\
        ReleaseSourceType::Cnb => {\
            cnb_cool::get_cnb_releases(name, owner, app_name, tokens.cnb.clone()).await?\
        }\
        #[cfg(not(feature = "cnb_registry"))]\
        ReleaseSourceType::Cnb => {\
            return Err(AxoupdateError::BackendDisabled {\
                backend: "cnb.cool".to_owned(),\
            })\
        }
    }' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"
    echo "  ✓ get_release_list updated"
fi

# 9. Add cnb_registry feature to Cargo.toml
echo "[9/9] Adding cnb_registry feature to Cargo.toml..."

if grep -q 'cnb_registry' "$PROJECT_ROOT/axoupdater/Cargo.toml"; then
    echo "  ✓ cnb_registry feature already exists"
else
    sed -i '/\[features\]/,/^\[/{/\
        \[features\]/a\
default = \["axo_releases", "github_releases"\]\
axo_releases = \["gazenot"\]\
blocking = \["tokio"\]\
github_releases = \["axoasset/remote"\]\
tls_native_roots = \["axoasset/tls-native-roots"\]\
cnb_registry = []\
    }' "$PROJECT_ROOT/axoupdater/Cargo.toml"
    echo "  ✓ cnb_registry feature added"
fi

# 10. Create cnb_cool.rs module if it doesn't exist
echo "[10/10] Creating cnb_cool.rs module..."

if [ ! -f "$PROJECT_ROOT/axoupdater/src/release/cnb_cool.rs" ]; then
    cat > "$PROJECT_ROOT/axoupdater/src/release/cnb_cool.rs" << 'EOF'
//! CNB Registry release backend

use crate::errors::*;
use crate::release::{Asset, Release};
use crate::Version;

use reqwest::Client;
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
        let mut headers = reqwest::header::HeaderMap::new();

        // CNB API requires direct token value, not "Bearer {token}"
        headers.insert(
            "Authorization",
            reqwest::header::HeaderValue::from_str(token)?,
        );

        // CNB API requires specific Accept header
        headers.insert(
            "Accept",
            reqwest::header::HeaderValue::from_str("application/vnd.cnb.api+json")?,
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
            axoasset::reqwest::Error::from(
                axoasset::reqwest::StatusCode::from_u16(status.as_u16()).unwrap()
            )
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
EOF
    echo "  ✓ cnb_cool.rs module created"
else
    echo "  ✓ cnb_cool.rs already exists"
fi

echo ""
echo "========================================"
echo "✅ CNB Registry patch applied successfully!"
echo "========================================"
echo ""
echo "Summary of changes:"
echo "  - Added Cnb variant to ReleaseSourceType enum"
echo "  - Updated Display implementation for Cnb"
echo "  - Added cnb_cool module declaration"
echo "  - Added cnb field to AuthorizationTokens"
echo "  - Added set_cnb_token method"
echo "  - Updated get_specific_version function"
echo "  - Updated get_specific_tag function"
echo "  - Updated get_release_list function"
echo "  - Added cnb_registry feature to Cargo.toml"
echo "  - Created cnb_cool.rs module"
echo ""
echo "Next steps:"
echo "  1. Review the changes with: git diff"
echo "  2. Test the changes with: cargo test --features cnb_registry"
echo "  3. Commit the changes"
echo ""
