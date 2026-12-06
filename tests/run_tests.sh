#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ ! -f "$PROJECT_ROOT/project.godot" ]]; then
	echo "ERROR: Could not locate project.godot at $PROJECT_ROOT" >&2
	exit 1
fi

if ! command -v godot >/dev/null 2>&1; then
	echo "ERROR: 'godot' binary not found in PATH" >&2
	exit 1
fi

TMP_XDG_ROOT="/tmp/spf_test_$$"
trap 'rm -rf "$TMP_XDG_ROOT"' EXIT

export XDG_DATA_HOME="$TMP_XDG_ROOT/data"
export XDG_CONFIG_HOME="$TMP_XDG_ROOT/config"
export XDG_CACHE_HOME="$TMP_XDG_ROOT/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"

if [[ ! -d "$PROJECT_ROOT/.godot" ]]; then
	godot --headless --path "$PROJECT_ROOT" --import --quit >/dev/null 2>&1 || true
fi

set +e
if [[ $# -gt 0 ]]; then
	OUTPUT="$(godot --headless --path "$PROJECT_ROOT" res://tests/test_runner.tscn -- "$@" 2>&1)"
else
	OUTPUT="$(godot --headless --path "$PROJECT_ROOT" res://tests/test_runner.tscn 2>&1)"
fi
GODOT_RC=$?
set -e

printf '%s\n' "$OUTPUT"

if [[ $GODOT_RC -ne 0 ]]; then
	exit $GODOT_RC
fi

if printf '%s\n' "$OUTPUT" | grep -Eq 'SCRIPT ERROR:|Parse Error:|Compile Error:|TEST_SUITE_FAILED|\[FAIL\]'; then
	exit 1
fi

if ! printf '%s\n' "$OUTPUT" | grep -q 'TEST_SUITE_PASSED'; then
	echo "ERROR: Test runner did not report TEST_SUITE_PASSED" >&2
	exit 1
fi

exit 0
