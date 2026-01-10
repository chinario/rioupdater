# axoupdater with CNB Registry Support

This is a **mirrored version** of [axoupdater](https://github.com/axodotdev/axoupdater) with added support for [CNB Registry](https://cnb.cool).

## What's Different?

### Added Features

- **CNB Registry Support**: Use `https://api.cnb.cool` as a release source
- **Feature Flag**: CNB support is behind the `cnb_registry` Cargo feature
- **Automatic Patching**: CI/CD automatically applies CNB patches when syncing with upstream

### Original axoupdater Features

All original features remain available:
- GitHub Releases
- Axo Releases
- Blocking/non-blocking modes

## Quick Start

### Using CNB Registry

```rust
use axoupdater::{AxoUpdater, ReleaseSource, ReleaseSourceType};

let mut updater = AxoUpdater::new_for("my-app");

updater
    .set_release_source(ReleaseSource {
        release_type: ReleaseSourceType::Cnb,
        owner: "org-name".to_string(),
        name: "repo-name".to_string(),
        app_name: "my-app".to_string(),
    })
    .set_cnb_token("your-cnb-token");

let result = updater.run().await?;
```

### Building with CNB Support

```bash
# Build with CNB Registry feature
cargo build --features cnb_registry

# Or with multiple features
cargo build --features "github_releases,cnb_registry"
```

### Running the Example

```bash
# Set your CNB Registry token
export CNB_TOKEN="your-cnb-token-here"

# Run the example
cargo run --example cnb_example --features cnb_registry
```

## CI/CD Pipeline

This repository automatically applies CNB Registry patches via GitHub Actions:

```mermaid
graph TD
    A[Upstream Update] --> B[Push to Mirror]
    B --> C[CI Workflow Triggers]
    C --> D[Apply CNB Patch]
    D --> E[Run Tests]
    E --> F{Tests Pass?}
    F -->|Yes| G[Commit & Push]
    F -->|No| H[Report Error]
```

### Workflow Files

- `.github/workflows/patch-cnb-registry.yml`: Main CI workflow
- `.github/scripts/apply_cnb_patch.sh`: Patch application script
- `.github/scripts/verify_patch.sh`: Verification script

### Manual Patching

If you need to manually apply patches:

```bash
# Apply the patch
.github/scripts/apply_cnb_patch.sh

# Verify the patch
.github/scripts/verify_patch.sh

# Test the changes
cargo test --features cnb_registry
```

## Configuration

### Release Source Types

| Type | Enum Variant | Example URL |
|-------|--------------|-------------|
| GitHub | `ReleaseSourceType::GitHub` | `https://api.github.com/repos/{owner}/{repo}/releases` |
| Axo | `ReleaseSourceType::Axo` | `https://releases.axodotdev.org/...` |
| CNB | `ReleaseSourceType::Cnb` | `https://api.cnb.cool/{org}/{repo}/-/releases` |

### Feature Flags

| Feature | Description | Dependencies |
|---------|-------------|--------------|
| `github_releases` | Enable GitHub Releases support | `axoasset/remote` |
| `axo_releases` | Enable Axo Releases support | `gazenot` |
| `cnb_registry` | Enable CNB Registry support | (none) |
| `blocking` | Enable blocking API | `tokio` |
| `tls_native_roots` | Use system TLS roots | `axoasset/tls-native-roots` |

## Examples

### Example 1: Simple Update

```rust
use axoupdater::{AxoUpdater, ReleaseSource, ReleaseSourceType};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut updater = AxoUpdater::new_for("my-app");

    updater
        .set_release_source(ReleaseSource {
            release_type: ReleaseSourceType::Cnb,
            owner: "my-org".to_string(),
            name: "my-repo".to_string(),
            app_name: "my-app".to_string(),
        })
        .set_cnb_token(std::env::var("CNB_TOKEN")?);

    let result = updater.run().await?;
    println!("Updated to {}", result.new_version);

    Ok(())
}
```

### Example 2: Check for Updates Only

```rust
use axoupdater::{AxoUpdater, ReleaseSource, ReleaseSourceType, UpdateRequest};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut updater = AxoUpdater::new_for("my-app");

    updater
        .set_release_source(ReleaseSource {
            release_type: ReleaseSourceType::Cnb,
            owner: "my-org".to_string(),
            name: "my-repo".to_string(),
            app_name: "my-app".to_string(),
        })
        .set_cnb_token(std::env::var("CNB_TOKEN")?)
        .set_version_specifier(UpdateRequest::Latest);

    if let Some(version) = updater.query_new_version().await? {
        println!("Update available: {}", version);
    } else {
        println!("Already up to date");
    }

    Ok(())
}
```

### Example 3: Specific Version

```rust
use axoupdater::{AxoUpdater, ReleaseSource, ReleaseSourceType, UpdateRequest};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut updater = AxoUpdater::new_for("my-app");

    updater
        .set_release_source(ReleaseSource {
            release_type: ReleaseSourceType::Cnb,
            owner: "my-org".to_string(),
            name: "my-repo".to_string(),
            app_name: "my-app".to_string(),
        })
        .set_cnb_token(std::env::var("CNB_TOKEN")?)
        .set_version_specifier(UpdateRequest::SpecificVersion("1.0.0".to_string()));

    let result = updater.run().await?;
    println!("Installed version {}", result.new_version);

    Ok(())
}
```

## Development

### Setting Up

```bash
# Clone this mirror
git clone https://github.com/YOUR-ORG/axoupdater.git
cd axoupdater

# Install Rust
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh

# Build
cargo build --features cnb_registry

# Test
cargo test --features cnb_registry
```

### Making Changes

If you need to modify the CNB integration:

1. Edit the relevant files:
   - `axoupdater/src/release/cnb_cool.rs` - CNB API client
   - `axoupdater/src/release/mod.rs` - Release source logic
   - `axoupdater/Cargo.toml` - Feature flags

2. Test your changes:
   ```bash
   cargo test --features cnb_registry
   cargo clippy --features cnb_registry
   ```

3. Commit and push:
   ```bash
   git add -A
   git commit -m "feat: update CNB integration"
   git push
   ```

## Syncing with Upstream

### Automatic Sync (Recommended)

Simply push upstream updates to your mirror, and CI will handle the rest:

```bash
git remote add upstream https://github.com/axodotdev/axoupdater.git
git fetch upstream
git merge upstream/main
git push origin main
```

CI will automatically:
- Apply CNB patches
- Run tests
- Commit the patched version

### Manual Sync

If CI fails, you can manually apply patches:

```bash
# Merge upstream changes
git fetch upstream
git merge upstream/main

# Apply CNB patches
.github/scripts/apply_cnb_patch.sh

# Resolve any conflicts
# (Edit files with conflicts)

# Verify patches
.github/scripts/verify_patch.sh

# Test
cargo test --features cnb_registry

# Commit
git add -A
git commit -m "chore: merge upstream and apply CNB patches"
git push
```

## Troubleshooting

### Build Error: feature "cnb_registry" not found

**Cause**: Cargo.toml doesn't have the feature defined

**Solution**: Ensure `axoupdater/Cargo.toml` includes:
```toml
[features]
cnb_registry = []
```

### Build Error: BackendDisabled

**Cause**: Trying to use CNB without the feature enabled

**Solution**: Build with the feature:
```bash
cargo build --features cnb_registry
```

### Runtime Error: Request Failed

**Cause**: CNB token is invalid or expired

**Solution**:
1. Verify token is correct
2. Check token permissions
3. Test manually:
   ```bash
   curl -H "Authorization: YOUR_TOKEN" \
        https://api.cnb.cool/astral-sh/uv/-/releases
   ```

### CI Workflow Not Running

**Cause**: Workflow file permissions or syntax errors

**Solution**:
1. Check Actions tab in GitHub for logs
2. Verify workflow YAML syntax
3. Ensure `.github/workflows/` directory exists
4. Check repository Actions permissions

## Support

### Documentation

- [CNB Registry Integration Guide](./CNB_REGISTRY_PATCH.md) - Detailed integration documentation
- [axoupdater README](https://github.com/axodotdev/axoupdater#readme) - Original README
- [CNB Registry API](https://api.cnb.cool/swagger.json) - API documentation

### Issues

Report issues to:
- This repository for CNB-specific issues
- Upstream axoupdater for general issues

## Contributing

We welcome contributions! Please:

1. Fork this repository
2. Make your changes
3. Add tests if applicable
4. Ensure `cargo test --features cnb_registry` passes
5. Submit a pull request

## License

This project follows the same license as the original axoupdater:
- MIT OR Apache-2.0

## Acknowledgments

- Original axoupdater by [Axo](https://axo.dev)
- CNB Registry by [Tencent Cloud](https://cloud.tencent.com/)

---

**Last Updated**: 2026-01-10
**Mirror Maintainer**: Your Organization
**Upstream**: https://github.com/axodotdev/axoupdater
