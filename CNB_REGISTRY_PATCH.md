# CNB Registry Integration Guide

This document describes the CNB Registry integration for axoupdater, including CI/CD setup for automatic patching.

## Overview

The CNB Registry integration adds support for using `https://api.cnb.cool` as a release source alongside GitHub and Axo Releases.

## Design Philosophy

### Automatic Patching Strategy

The integration uses a **CI/CD-first approach** where:

1. **Upstream Repository**: Maintains the original axoupdater code without CNB changes
2. **Mirror Repository**: Your GitHub mirror runs CI workflows to automatically apply CNB patches
3. **Feature Gates**: CNB support is behind the `cnb_registry` Cargo feature
4. **Dynamic Patching**: When upstream updates, CI automatically re-applies the CNB patches

### Why This Approach?

- ✅ **Easy Upstream Sync**: Your mirror can always sync with upstream without merge conflicts
- ✅ **Maintainable**: Patches are centralized in one script
- ✅ **Automated**: CI/CD handles patching, testing, and committing
- ✅ **Backward Compatible**: Without the `cnb_registry` feature, builds work as before
- ✅ **Minimal Changes**: Upstream changes are isolated from CNB additions

## Architecture

### Files Modified

1. **axoupdater/src/lib.rs**
   - Adds `cnb: Option<String>` field to `AuthorizationTokens`

2. **axoupdater/src/release/mod.rs**
   - Adds `Cnb` variant to `ReleaseSourceType` enum
   - Updates `Display` implementation
   - Adds `set_cnb_token()` method
   - Updates `get_specific_version()`, `get_specific_tag()`, `get_release_list()`

3. **axoupdater/src/release/cnb_cool.rs** (new file)
   - Implements CNB Registry API client
   - Provides `get_cnb_releases()`, `get_specific_cnb_version()`, `get_specific_cnb_tag()`

4. **axoupdater/Cargo.toml**
   - Adds `cnb_registry = []` feature

### CI/CD Flow

```
┌─────────────────────────────────────────────────────────────┐
│  Upstream axoupdater Repository                        │
│  (e.g., axodotdev/axoupdater)                  │
└─────────────────────┬───────────────────────────────────┘
                    │ git push/fork
                    ▼
┌─────────────────────────────────────────────────────────────┐
│  Your Mirror Repository                                │
│  (e.g., your-org/axoupdater)                      │
└─────────────────────┬───────────────────────────────────┘
                    │
                    ▼
         ┌──────────────────┐
         │ GitHub Actions   │
         │  CI Workflow   │
         └────────┬─────────┘
                  │
                  ▼
         ┌──────────────────┐
         │ Patch Script    │
         │ apply_cnb_     │
         │ patch.sh       │
         └────────┬─────────┘
                  │
                  ▼
         ┌──────────────────┐
         │ Modified Code    │
         │ + CNB Support   │
         └────────┬─────────┘
                  │
                  ▼
         ┌──────────────────┐
         │ Automated       │
         │ Commit & Push   │
         └──────────────────┘
```

## Setup Instructions

### 1. Create Your Mirror Repository

```bash
# Fork or mirror the upstream repository
git clone https://github.com/axodotdev/axoupdater.git
cd axoupdater
git remote add mirror https://github.com/YOUR_ORG/axoupdater.git
```

### 2. Add CI/CD Files

The following files should be in your mirror repository:

```
.github/
  workflows/
    patch-cnb-registry.yml  # Main CI workflow
  scripts/
    apply_cnb_patch.sh      # Patch application script
```

### 3. Update Workflow Configuration

Edit `.github/workflows/patch-cnb-registry.yml`:

```yaml
name: Apply CNB Registry Patch

on:
  workflow_dispatch:  # Manual trigger
    inputs:
      reason:
        description: 'Reason for patching'
        required: false
        type: string
  workflow_run:       # Auto-run after CI
    workflows: ["CI"]
    types: [completed]
  push:             # Run on changes
    paths:
      - '.github/scripts/apply_cnb_patch.sh'

jobs:
  patch-cnb-registry:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: dtolnay/rust-toolchain@stable
      - name: Apply CNB Registry patch
        run: .github/scripts/apply_cnb_patch.sh
      - name: Run tests
        run: cargo test --all-features --workspace
      - name: Commit and push
        run: |
          git config user.name "GitHub Actions"
          git config user.email "actions@github.com"
          git add -A
          git diff --quiet && git diff --staged --quiet ||
          git commit -m "chore: apply CNB Registry support patch"
          git push
```

### 4. Configure Secrets

Add the following to your repository settings:

**No secrets required!** The CNB Registry token is provided by users at runtime via `set_cnb_token()`.

## Usage Examples

### As a Library User

```rust
use axoupdater::AxoUpdater;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut updater = AxoUpdater::new();

    // Configure to use CNB Registry
    updater
        .set_name("my-app")
        .set_release_source(ReleaseSource {
            release_type: ReleaseSourceType::Cnb,
            owner: "astral-sh".to_string(),
            name: "uv".to_string(),
            app_name: "uv".to_string(),
        })
        .set_cnb_token("your-cnb-token-here");

    // Run the update
    let result = updater.run().await?;
    println!("Updated to version: {}", result.new_version);

    Ok(())
}
```

### Building with CNB Support

```bash
# Build with CNB Registry feature
cargo build --features cnb_registry

# Or use it with other features
cargo build --features "github_releases,cnb_registry"
```

## Troubleshooting

### Patch Script Fails

**Issue**: The patch script encounters conflicts

**Solution**:
1. Check the specific error message
2. Manually resolve conflicts in the affected files
3. Test with `cargo test --features cnb_registry`
4. Update the patch script if needed

### CI Workflow Doesn't Run

**Issue**: Workflow not triggering

**Solution**:
1. Check Actions tab in GitHub for workflow logs
2. Ensure workflow file is in `.github/workflows/` directory
3. Verify YAML syntax is correct
4. Check repository permissions for Actions

### Feature Not Found

**Issue**: `error: feature "cnb_registry" not found`

**Solution**:
1. Verify `axoupdater/Cargo.toml` has the feature:
   ```toml
   [features]
   cnb_registry = []
   ```
2. Rebuild the project
3. Ensure you're building the correct package

## Updating When Upstream Changes

### Scenario 1: Minor Upstream Updates

When upstream axoupdater updates (e.g., bug fixes, new features):

```bash
# In your mirror
git fetch upstream
git merge upstream/main

# Push to your mirror
git push origin main

# GitHub Actions will automatically:
# 1. Apply CNB patches
# 2. Run tests
# 3. Commit the changes
```

### Scenario 2: Conflicting Upstream Changes

If upstream changes conflict with CNB patches:

```bash
# Apply patches manually
.github/scripts/apply_cnb_patch.sh

# Resolve conflicts
# Edit files with conflicts as needed

# Test
cargo test --features cnb_registry

# Update patch script if the pattern has changed
# Edit .github/scripts/apply_cnb_patch.sh
```

### Scenario 3: New Files Added

If upstream adds new files:

1. Review if new files affect release sources
2. If yes, update `apply_cnb_patch.sh` to handle them
3. Test thoroughly before committing

## Advanced Customization

### Adding CNB-Specific Features

You can extend the CNB integration by modifying:

1. **Custom API Endpoints** (cnb_cool.rs):
   ```rust
   const CNB_API_BASE: &str = "https://api.cnb.cool";
   // Change to your custom CNB instance
   ```

2. **Enhanced Error Handling** (errors.rs):
   ```rust
   #[error("CNB Registry error: {message}")]
   CnbRegistryError {
       message: String,
   }
   ```

3. **Additional Metadata** (release/mod.rs):
   ```rust
   pub struct Release {
       // ... existing fields
       pub cnb_metadata: Option<CnbMetadata>,
   }
   ```

## Testing

### Local Testing

```bash
# Clone your mirror
git clone https://github.com/YOUR_ORG/axoupdater.git
cd axoupdater

# Apply patches
.github/scripts/apply_cnb_patch.sh

# Test
cargo test --features cnb_registry

# Build examples
cargo build --examples --features cnb_registry
```

### Integration Testing

Create a test application:

```rust
// examples/cnb_test.rs
use axoupdater::{AxoUpdater, ReleaseSource, ReleaseSourceType};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut updater = AxoUpdater::new_for("test-app");

    let source = ReleaseSource {
        release_type: ReleaseSourceType::Cnb,
        owner: "test-org".to_string(),
        name: "test-repo".to_string(),
        app_name: "test-app".to_string(),
    };

    updater
        .set_release_source(source)
        .set_cnb_token(std::env::var("CNB_TOKEN")?);

    match updater.run().await {
        Ok(result) => println!("Updated to {}", result.new_version),
        Err(e) => eprintln!("Update failed: {}", e),
    }

    Ok(())
}
```

## Contributing

### Improving the Patch Script

To improve `.github/scripts/apply_cnb_patch.sh`:

1. Keep changes atomic (one operation at a time)
2. Add clear success/failure messages
3. Test on both clean and already-patched code
4. Document the change in this README

### Submitting Improvements

If you improve the CNB integration:

1. Submit a PR to your mirror repository
2. Update this documentation
3. Add tests for new features
4. Ensure backward compatibility

## References

- **CNB Registry API**: https://api.cnb.cool/swagger.json
- **axoupdater Source**: https://github.com/axodotdev/axoupdater
- **Rust Features**: https://doc.rust-lang.org/cargo/reference/features.html

## License

The CNB Registry integration follows the same license as axoupdater (MIT OR Apache-2.0).

---

**Last Updated**: 2026-01-10
**Maintained By**: Your Organization
