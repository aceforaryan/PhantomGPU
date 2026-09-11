#!/bin/bash
#
# test_phantom_gpu.sh — Safe (non-destructive) tests for phantom-gpu
#
# These tests verify CLI behavior, argument parsing, PCI address validation,
# GPU discovery logic (via mocked lspci), and other safely-testable aspects.
#
# Hardware-facing operations (PCI removal, module loading) are NOT tested here.
#
# Usage:
#   bash tests/test_phantom_gpu.sh
#

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$SCRIPT_DIR/phantom-gpu"

PASS=0
FAIL=0
SKIP=0

# ── Test helpers ─────────────────────────────────────────────────────────────

pass() {
    PASS=$((PASS + 1))
    printf '  \033[32m✓\033[0m %s\n' "$1"
}

fail() {
    FAIL=$((FAIL + 1))
    printf '  \033[31m✗\033[0m %s: %s\n' "$1" "$2"
}

skip() {
    SKIP=$((SKIP + 1))
    printf '  \033[33m○\033[0m %s (skipped: %s)\n' "$1" "$2"
}

assert_eq() {
    local got="$1" expected="$2" label="$3"
    if [[ "$got" == "$expected" ]]; then
        pass "$label"
    else
        fail "$label" "expected '$expected', got '$got'"
    fi
}

assert_contains() {
    local haystack="$1" needle="$2" label="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        pass "$label"
    else
        fail "$label" "output does not contain '$needle'"
    fi
}

# Run the script and capture exit code.  All output suppressed.
run_exit_code() {
    local ec=0
    "$SCRIPT" "$@" >/dev/null 2>&1 || ec=$?
    printf '%s' "$ec"
}

# Run a bash snippet that sources the script and executes a function.
# Returns the exit code of the snippet.
run_sourced() {
    local ec=0
    bash -c 'source "'"$SCRIPT"'"; '"$1" 2>/dev/null || ec=$?
    printf '%s' "$ec"
}

# ── Test: syntax ─────────────────────────────────────────────────────────────

test_syntax() {
    printf '\n%s\n' "== Syntax =="
    local ec=0
    bash -n "$SCRIPT" 2>/dev/null || ec=$?
    assert_eq "$ec" "0" "bash -n syntax check passes"
}

# ── Test: CLI behavior ──────────────────────────────────────────────────────

test_cli_no_args() {
    printf '\n%s\n' "== CLI: no arguments =="
    local ec
    ec=$(run_exit_code)
    assert_eq "$ec" "1" "No arguments exits 1"
}

test_cli_help() {
    printf '\n%s\n' "== CLI: help =="
    local ec output

    ec=$(run_exit_code --help)
    assert_eq "$ec" "0" "--help exits 0"

    ec=$(run_exit_code -h)
    assert_eq "$ec" "0" "-h exits 0"

    ec=$(run_exit_code help)
    assert_eq "$ec" "0" "'help' command exits 0"

    output=$("$SCRIPT" --help 2>&1)
    assert_contains "$output" "phantom-gpu" "--help output contains 'phantom-gpu'"
    assert_contains "$output" "off" "--help output mentions 'off'"
    assert_contains "$output" "on" "--help output mentions 'on'"
    assert_contains "$output" "status" "--help output mentions 'status'"
    assert_contains "$output" "--force" "--help output mentions '--force'"
}

test_cli_version() {
    printf '\n%s\n' "== CLI: version =="
    local ec output

    ec=$(run_exit_code --version)
    assert_eq "$ec" "0" "--version exits 0"

    ec=$(run_exit_code -V)
    assert_eq "$ec" "0" "-V exits 0"

    output=$("$SCRIPT" --version 2>&1)
    assert_contains "$output" "phantom-gpu" "--version output contains 'phantom-gpu'"
    assert_contains "$output" "." "--version output contains version number"
}

test_cli_unknown() {
    printf '\n%s\n' "== CLI: unknown command =="
    local ec
    ec=$(run_exit_code badcommand)
    assert_eq "$ec" "1" "Unknown command exits 1"

    ec=$(run_exit_code --badoption)
    assert_eq "$ec" "1" "Unknown option exits 1"
}

test_cli_root_required() {
    printf '\n%s\n' "== CLI: root requirement =="
    if [[ "$EUID" -eq 0 ]]; then
        skip "Root check for 'status'" "already running as root"
        skip "Root check for 'off'" "already running as root"
        skip "Root check for 'on'" "already running as root"
    else
        local ec output

        ec=0
        output=$("$SCRIPT" status 2>&1) || ec=$?
        assert_eq "$ec" "1" "'status' as non-root exits 1"
        assert_contains "$output" "root" "Error message mentions root"

        ec=0
        output=$("$SCRIPT" off 2>&1) || ec=$?
        assert_eq "$ec" "1" "'off' as non-root exits 1"

        ec=0
        output=$("$SCRIPT" on 2>&1) || ec=$?
        assert_eq "$ec" "1" "'on' as non-root exits 1"

        # Help and version should work WITHOUT root
        ec=$(run_exit_code --help)
        assert_eq "$ec" "0" "--help works without root"
        ec=$(run_exit_code --version)
        assert_eq "$ec" "0" "--version works without root"
    fi
}

# ── Test: PCI address validation ─────────────────────────────────────────────

test_pci_address_validation() {
    printf '\n%s\n' "== PCI address validation =="
    local ec

    # Valid addresses
    ec=$(run_sourced 'validate_pci_address "0000:01:00.0"')
    assert_eq "$ec" "0" "Valid address 0000:01:00.0 accepted"

    ec=$(run_sourced 'validate_pci_address "0000:3f:1a.7"')
    assert_eq "$ec" "0" "Valid address with max function (.7) accepted"

    ec=$(run_sourced 'validate_pci_address "abcd:ef:01.2"')
    assert_eq "$ec" "0" "Valid address with hex digits accepted"

    # Invalid addresses
    ec=$(run_sourced 'validate_pci_address "invalid"')
    assert_eq "$ec" "1" "Rejects 'invalid'"

    ec=$(run_sourced 'validate_pci_address ""')
    assert_eq "$ec" "1" "Rejects empty string"

    ec=$(run_sourced 'validate_pci_address "0000:01:00.8"')
    assert_eq "$ec" "1" "Rejects function > 7"

    ec=$(run_sourced 'validate_pci_address "01:00.0"')
    assert_eq "$ec" "1" "Rejects address without domain"

    ec=$(run_sourced 'validate_pci_address "0000:01:00"')
    assert_eq "$ec" "1" "Rejects address without function"

    ec=$(run_sourced 'validate_pci_address "/sys/bus/../../etc/shadow"')
    assert_eq "$ec" "1" "Rejects path traversal attempt"
}

# ── Test: PCI slot extraction ────────────────────────────────────────────────

test_pci_slot_extraction() {
    printf '\n%s\n' "== PCI slot extraction =="
    local result

    result=$(bash -c 'source "'"$SCRIPT"'"; get_pci_slot "0000:01:00.0"' 2>/dev/null)
    assert_eq "$result" "0000:01:00" "Slot from 0000:01:00.0"

    result=$(bash -c 'source "'"$SCRIPT"'"; get_pci_slot "0000:3f:1a.7"' 2>/dev/null)
    assert_eq "$result" "0000:3f:1a" "Slot from 0000:3f:1a.7"

    result=$(bash -c 'source "'"$SCRIPT"'"; get_pci_slot "abcd:ef:01.2"' 2>/dev/null)
    assert_eq "$result" "abcd:ef:01" "Slot from abcd:ef:01.2"
}

# ── Test: GPU discovery with mocked lspci ────────────────────────────────────

test_gpu_discovery_single() {
    printf '\n%s\n' "== GPU discovery: single GPU =="
    local result ec

    result=$(bash -c '
        source "'"$SCRIPT"'"
        lspci() {
            printf "%s\n" \
                "0000:00:02.0 0300: 8086:46a6 (rev 0c)" \
                "0000:01:00.0 0302: 10de:2520 (rev a1)" \
                "0000:01:00.1 0403: 10de:228e (rev a1)"
        }
        export -f lspci
        get_nvidia_gpu_address
    ' 2>/dev/null)
    assert_eq "$result" "0000:01:00.0" "Finds NVIDIA 3D controller (10de, class 0302)"
}

test_gpu_discovery_vga() {
    printf '\n%s\n' "== GPU discovery: VGA class =="
    local result

    result=$(bash -c '
        source "'"$SCRIPT"'"
        lspci() {
            printf "%s\n" \
                "0000:00:02.0 0300: 8086:46a6 (rev 0c)" \
                "0000:01:00.0 0300: 10de:1c03 (rev a1)"
        }
        export -f lspci
        get_nvidia_gpu_address
    ' 2>/dev/null)
    assert_eq "$result" "0000:01:00.0" "Finds NVIDIA VGA controller (class 0300)"
}

test_gpu_discovery_none() {
    printf '\n%s\n' "== GPU discovery: no NVIDIA GPU =="
    local ec

    ec=0
    bash -c '
        source "'"$SCRIPT"'"
        lspci() { printf "%s\n" "0000:00:02.0 0300: 8086:46a6 (rev 0c)"; }
        export -f lspci
        get_nvidia_gpu_address
    ' 2>/dev/null || ec=$?
    assert_eq "$ec" "1" "Returns 1 when no NVIDIA GPU found"
}

test_gpu_discovery_multiple() {
    printf '\n%s\n' "== GPU discovery: multiple GPUs =="
    local result stderr_output

    result=$(bash -c '
        source "'"$SCRIPT"'"
        lspci() {
            printf "%s\n" \
                "0000:01:00.0 0302: 10de:2520 (rev a1)" \
                "0000:02:00.0 0302: 10de:2684 (rev a1)"
        }
        export -f lspci
        get_nvidia_gpu_address
    ' 2>/dev/null)
    assert_eq "$result" "0000:01:00.0" "Multi-GPU returns first address"

    # Check that a warning is emitted
    stderr_output=$(bash -c '
        source "'"$SCRIPT"'"
        lspci() {
            printf "%s\n" \
                "0000:01:00.0 0302: 10de:2520 (rev a1)" \
                "0000:02:00.0 0302: 10de:2684 (rev a1)"
        }
        export -f lspci
        get_nvidia_gpu_address >/dev/null
    ' 2>&1)
    assert_contains "$stderr_output" "Multiple" "Multi-GPU emits warning"
}

test_gpu_discovery_ignores_non_gpu() {
    printf '\n%s\n' "== GPU discovery: ignores non-GPU NVIDIA functions =="
    local ec

    ec=0
    bash -c '
        source "'"$SCRIPT"'"
        lspci() {
            # Only audio controller (0403), no VGA/3D
            printf "%s\n" "0000:01:00.1 0403: 10de:228e (rev a1)"
        }
        export -f lspci
        get_nvidia_gpu_address
    ' 2>/dev/null || ec=$?
    assert_eq "$ec" "1" "Audio-only NVIDIA function not treated as GPU"
}

# ── Test: BASH_SOURCE guard ──────────────────────────────────────────────────

test_sourceable() {
    printf '\n%s\n' "== Sourceable without side effects =="
    local ec

    ec=0
    bash -c 'source "'"$SCRIPT"'"; echo "sourced_ok"' 2>/dev/null || ec=$?
    assert_eq "$ec" "0" "Script can be sourced without executing main"
}

# ── Test: Force flag parsing ─────────────────────────────────────────────────

test_force_flag() {
    printf '\n%s\n' "== Force flag parsing =="

    # --force and -f should be accepted without error (root check will stop execution)
    local output
    output=$("$SCRIPT" off --force 2>&1 || true)
    # Should fail with root error, not with "unknown option"
    if [[ "$output" != *"Unknown"* ]]; then
        pass "--force accepted as valid option"
    else
        fail "--force accepted as valid option" "got 'Unknown' error"
    fi

    output=$("$SCRIPT" off -f 2>&1 || true)
    if [[ "$output" != *"Unknown"* ]]; then
        pass "-f accepted as valid option"
    else
        fail "-f accepted as valid option" "got 'Unknown' error"
    fi
}

# ── Test: version constant ──────────────────────────────────────────────────

test_version_format() {
    printf '\n%s\n' "== Version format =="
    local version
    version=$("$SCRIPT" --version 2>&1)
    if [[ "$version" =~ ^phantom-gpu\ [0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        pass "Version follows semver format"
    else
        fail "Version follows semver format" "got '$version'"
    fi
}

# ── Run all tests ───────────────────────────────────────────────────────────

main() {
    printf 'phantom-gpu test suite\n'
    printf '======================\n'
    printf 'Script: %s\n' "$SCRIPT"

    if [[ ! -f "$SCRIPT" ]]; then
        printf 'ERROR: Script not found at %s\n' "$SCRIPT" >&2
        exit 1
    fi

    test_syntax
    test_cli_no_args
    test_cli_help
    test_cli_version
    test_cli_unknown
    test_cli_root_required
    test_pci_address_validation
    test_pci_slot_extraction
    test_gpu_discovery_single
    test_gpu_discovery_vga
    test_gpu_discovery_none
    test_gpu_discovery_multiple
    test_gpu_discovery_ignores_non_gpu
    test_sourceable
    test_force_flag
    test_version_format

    printf '\n======================\n'
    printf 'Results: \033[32m%d passed\033[0m, \033[31m%d failed\033[0m, \033[33m%d skipped\033[0m\n' \
        "$PASS" "$FAIL" "$SKIP"

    if [[ "$FAIL" -gt 0 ]]; then
        exit 1
    fi

    printf '\n== Hardware-dependent tests (NOT executed) ==\n'
    printf '  ○ cmd_off full cycle (requires: root, NVIDIA GPU)\n'
    printf '  ○ cmd_on full cycle (requires: root, NVIDIA GPU)\n'
    printf '  ○ cmd_status with real GPU (requires: root, NVIDIA GPU)\n'
    printf '  ○ Module unload verification (requires: root, loaded nvidia modules)\n'
    printf '  ○ PCI function removal (requires: root, NVIDIA GPU)\n'
    printf '  ○ Companion PCI function detection (requires: NVIDIA GPU)\n'
    printf '  ○ DRM node association (requires: root, NVIDIA GPU, nvidia-drm)\n'
    printf '  ○ Process termination (requires: root, GPU process)\n'
    printf '  ○ Concurrency lock test (requires: root)\n'
    printf '  ○ nvidia-persistenced save/restore (requires: root, systemd)\n'
}

main "$@"
