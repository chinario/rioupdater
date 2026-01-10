//! CNB Registry Update Example
//!
//! This example demonstrates using axoupdater with CNB Registry
//! as the release source.

use axoupdater::{AxoUpdater, ReleaseSource, ReleaseSourceType};
use std::env;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    println!("================================================");
    println!("  CNB Registry Update Example");
    println!("================================================");
    println!();

    // Get CNB Registry token from environment
    let cnb_token = env::var("CNB_TOKEN")
        .unwrap_or_else(|_| {
            eprintln!("Warning: CNB_TOKEN not set, using dummy token");
            "dummy-token-for-example-only".to_string()
        });

    println!("Configuration:");
    println!("  CNB Registry URL: https://api.cnb.cool");
    println!("  Token: {}...", &cnb_token[..8.min(cnb_token.len())]);
    println!();

    // Create updater with CNB Registry as source
    let mut updater = AxoUpdater::new_for("uv");

    let source = ReleaseSource {
        release_type: ReleaseSourceType::Cnb,
        owner: "astral-sh".to_string(),
        name: "uv".to_string(),
        app_name: "uv".to_string(),
    };

    println!("Release Source:");
    println!("  Type: {}", source.release_type);
    println!("  Organization: {}", source.owner);
    println!("  Repository: {}", source.name);
    println!("  App Name: {}", source.app_name);
    println!();

    // Configure the updater
    updater
        .set_release_source(source)
        .set_cnb_token(&cnb_token);

    println!("[1/3] Checking for updates...");
    let result = updater.run().await;

    match result {
        Ok(Some(update_result)) => {
            println!("[2/3] Update available!");
            println!("  Old version: {:?}", update_result.old_version);
            println!("  New version: {}", update_result.new_version);
            println!("  Tag: {}", update_result.new_version_tag);
            println!();
            println!("[3/3] Performing update...");
            println!();
            println!("================================================");
            println!("  ✅ Update completed successfully!");
            println!("================================================");
            println!();
            println!("The application has been updated to version {}.",
                update_result.new_version);
        }
        Ok(None) => {
            println!();
            println!("================================================");
            println!("  ✓ Already up to date!");
            println!("================================================");
            println!();
            println!("No update is available. The application is already");
            println!("running the latest version.");
        }
        Err(e) => {
            println!();
            println!("================================================");
            println!("  ❌ Update failed!");
            println!("================================================");
            println!();
            eprintln!("Error: {}", e);
            println!();
            println!("Troubleshooting:");
            println!("  1. Check your internet connection");
            println!("  2. Verify CNB_TOKEN is correct");
            println!("  3. Ensure the repository exists: astral-sh/uv");
            println!("  4. Check if CNB Registry is accessible:");
            println!("     curl https://api.cnb.cool/astral-sh/uv/-/releases");
            std::process::exit(1);
        }
    }

    Ok(())
}
