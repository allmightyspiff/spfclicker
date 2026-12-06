#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUNNER_GD="$SCRIPT_DIR/verify_runner.gd"

find_project_root() {
	local start_dir="$1"
	local cur="$start_dir"
	while [[ "$cur" != "/" && -n "$cur" ]]; do
		if [[ -f "$cur/project.godot" ]]; then
			printf '%s\n' "$cur"
			return 0
		fi
		cur="$(dirname "$cur")"
	done
	return 1
}

PROJECT_ROOT=""
if [[ -n "${SPF_PROJECT_ROOT:-}" && -f "${SPF_PROJECT_ROOT}/project.godot" ]]; then
	PROJECT_ROOT="$SPF_PROJECT_ROOT"
elif [[ $# -gt 0 ]]; then
	first_arg="$1"
	if [[ -e "$first_arg" ]]; then
		start_path="$(cd "$(dirname "$first_arg")" && pwd)"
		PROJECT_ROOT="$(find_project_root "$start_path" || true)"
	fi
fi

if [[ -z "$PROJECT_ROOT" ]]; then
	PROJECT_ROOT="$(find_project_root "$PWD" || true)"
fi
if [[ -z "$PROJECT_ROOT" ]]; then
	PROJECT_ROOT="$(find_project_root "$SCRIPT_DIR" || true)"
fi

if [[ -z "$PROJECT_ROOT" || ! -f "$PROJECT_ROOT/project.godot" ]]; then
	echo "ERROR: Could not locate project.godot" >&2
	exit 1
fi

if ! command -v godot >/dev/null 2>&1; then
	echo "ERROR: 'godot' binary not found in PATH" >&2
	exit 1
fi

export XDG_DATA_HOME="${XDG_DATA_HOME:-/tmp/godot_data}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-/tmp/godot_config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-/tmp/godot_cache}"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"

declare -a GODOT_TARGETS=()
declare -a JSON_TARGETS=()

normalize_target() {
	local item="$1"
	if [[ "$item" == res://* ]]; then
		printf '%s\n' "$item"
		return 0
	fi
	local abs_item
	if [[ -e "$item" ]]; then
		abs_item="$(cd "$(dirname "$item")" && pwd)/$(basename "$item")"
	else
		abs_item="$item"
	fi
	if [[ "$abs_item" == "$PROJECT_ROOT/"* ]]; then
		printf 'res://%s\n' "${abs_item#"$PROJECT_ROOT/"}"
	else
		printf '%s\n' "$abs_item"
	fi
}

if [[ $# -gt 0 ]]; then
	for arg in "$@"; do
		if [[ "$arg" == *.json ]]; then
			JSON_TARGETS+=("$arg")
		else
			GODOT_TARGETS+=("$(normalize_target "$arg")")
		fi
	done
else
	while IFS= read -r -d '' json_file; do
		JSON_TARGETS+=("$json_file")
	done < <(find "$PROJECT_ROOT/data" -type f -name '*.json' -print0 2>/dev/null | sort -z || true)

	while IFS= read -r -d '' res_file; do
		GODOT_TARGETS+=("$(normalize_target "$res_file")")
	done < <(
		find "$PROJECT_ROOT" \
			\( -path "$PROJECT_ROOT/.agents" -o -path "$PROJECT_ROOT/.godot" -o -path "$PROJECT_ROOT/.git" \) -prune \
			-o -type f \( -name '*.gd' -o -name '*.tscn' -o -name '*.gdshader' \) -print0 \
		| sort -z
	)
fi

for jf in "${JSON_TARGETS[@]}"; do
	if [[ -f "$jf" ]]; then
		python3 -m json.tool "$jf" >/dev/null
		echo "JSON_OK: $jf"
	fi
done

if [[ ${#GODOT_TARGETS[@]} -eq 0 ]]; then
	exit 0
fi

TMP_TSCN="/tmp/spf_verify_runner_$$.tscn"
trap 'rm -f "$TMP_TSCN"' EXIT

cat > "$TMP_TSCN" <<EOF
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="${RUNNER_GD}" id="1"]

[node name="VerifyRunner" type="Node"]
script = ExtResource("1")
EOF

set +e
OUTPUT="$(godot --headless --path "$PROJECT_ROOT" "$TMP_TSCN" -- "${GODOT_TARGETS[@]}" 2>&1)"
GODOT_RC=$?
set -e

printf '%s\n' "$OUTPUT"

if [[ $GODOT_RC -ne 0 ]]; then
	exit $GODOT_RC
fi

if printf '%s\n' "$OUTPUT" | grep -Eq 'SCRIPT ERROR:|Parse Error:|Compile Error:|VERIFY_FAIL|ERROR: Failed to load'; then
	exit 1
fi

exit 0
