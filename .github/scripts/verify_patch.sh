#!/bin/bash
set -e

# Verification script for CNB Registry patch
# This script checks if all CNB changes have been applied correctly

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

echo "Verifying CNB Registry patch application..."
echo "Project root: $PROJECT_ROOT"
echo ""

PASSED=0
FAILED=0

# Helper function
check_result() {
    local test_name="$1"
    local result="$2"

    if [ "$result" -eq 0 ]; then
        echo "  ✅ $test_name"
        PASSED=$((PASSED + 1))
    else
        echo "  ❌ $test_name"
        FAILED=$((FAILED + 1))
    fi
}

# 1. Check ReleaseSourceType enum has Cnb variant
echo "[1/8] Checking ReleaseSourceType enum..."
if grep -q 'Cnb,' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    check_result "ReleaseSourceType::Cnb exists" 0
else
    check_result "ReleaseSourceType::Cnb exists" 1
fi

# 2. Check Display implementation includes Cnb
echo "[2/8] Checking Display implementation..."
if grep -q 'Self::Cnb =>' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    check_result "Display includes Cnb" 0
else
    check_result "Display includes Cnb" 1
fi

# 3. Check cnb_cool module is declared
echo "[3/8] Checking module declaration..."
if grep -q 'mod cnb_cool;' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    check_result "cnb_cool module declared" 0
else
    check_result "cnb_cool module declared" 1
fi

# 4. Check cnb field in AuthorizationTokens
echo "[4/8] Checking AuthorizationTokens..."
if grep -q 'cnb: Option<String>,' "$PROJECT_ROOT/axoupdater/src/lib.rs"; then
    check_result "cnb field in AuthorizationTokens" 0
else
    check_result "cnb field in AuthorizationTokens" 1
fi

# 5. Check set_cnb_token method exists
echo "[5/8] Checking set_cnb_token method..."
if grep -q 'pub fn set_cnb_token' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    check_result "set_cnb_token method exists" 0
else
    check_result "set_cnb_token method exists" 1
fi

# 6. Check get_specific_version handles Cnb
echo "[6/8] Checking get_specific_version..."
if grep -q 'ReleaseSourceType::Cnb =>' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    check_result "get_specific_version handles Cnb" 0
else
    check_result "get_specific_version handles Cnb" 1
fi

# 7. Check get_specific_tag handles Cnb
echo "[7/8] Checking get_specific_tag..."
if grep -q 'get_specific_cnb_tag' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    check_result "get_specific_tag handles Cnb" 0
else
    check_result "get_specific_tag handles Cnb" 1
fi

# 8. Check get_release_list handles Cnb
echo "[8/8] Checking get_release_list..."
if grep -q 'get_cnb_releases' "$PROJECT_ROOT/axoupdater/src/release/mod.rs"; then
    check_result "get_release_list handles Cnb" 0
else
    check_result "get_release_list handles Cnb" 1
fi

# 9. Check cnb_registry feature in Cargo.toml
echo "[9/9] Checking Cargo.toml features..."
if grep -q 'cnb_registry' "$PROJECT_ROOT/axoupdater/Cargo.toml"; then
    check_result "cnb_registry feature exists" 0
else
    check_result "cnb_registry feature exists" 1
fi

# 10. Check cnb_cool.rs module exists
echo "[10/10] Checking cnb_cool.rs module..."
if [ -f "$PROJECT_ROOT/axoupdater/src/release/cnb_cool.rs" ]; then
    check_result "cnb_cool.rs module exists" 0
else
    check_result "cnb_cool.rs module exists" 1
fi

# Summary
echo ""
echo "========================================"
echo "Verification Results:"
echo "========================================"
echo "Passed: $PASSED/10"
echo "Failed: $FAILED/10"
echo ""

if [ $FAILED -eq 0 ]; then
    echo "✅ All checks passed! CNB Registry patch is correctly applied."
    echo ""
    echo "Next steps:"
    echo "  1. Build with: cargo build --features cnb_registry"
    echo "  2. Test with: cargo test --features cnb_registry"
    echo "  3. Run example: cargo run --example cnb_example --features cnb_registry"
    exit 0
else
    echo "❌ Some checks failed. Please review the errors above."
    echo ""
    echo "Troubleshooting:"
    echo "  1. Run the patch script again: .github/scripts/apply_cnb_patch.sh"
    echo "  2. Review git diff to see what changed"
    echo "  3. Check for merge conflicts"
    exit 1
fi
