#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

SKIP_EXPORT=false
IMAGE_TAG="${IMAGE_TAG:-spf-clicker:latest}"
WEB_BUILD_DIR="build/web"

for arg in "$@"; do
  case "${arg}" in
    --skip-export)
      SKIP_EXPORT=true
      ;;
    -h|--help)
      cat <<'EOF'
Usage: deploy/build_web_container.sh [--skip-export]

Exports SPF Clicker for Web (unless --skip-export is passed) and builds
the non-root Nginx container image serving /spf-clicker/ on port 2088.

Environment variables:
  IMAGE_TAG      Image tag to build (default: spf-clicker:latest)
  CONTAINER_CLI  Container CLI override (docker or podman)
EOF
      exit 0
      ;;
    *)
      echo "ERROR: Unknown argument: ${arg}" >&2
      exit 1
      ;;
  esac
done

if [[ "${SKIP_EXPORT}" == "false" ]]; then
  if ! command -v godot >/dev/null 2>&1; then
    echo "ERROR: 'godot' binary not found on PATH. Install Godot 4.7.2 or pass --skip-export with a pre-exported build/web/." >&2
    exit 1
  fi
  mkdir -p "${WEB_BUILD_DIR}"
  godot --headless --path . --import --quit
  godot --headless --path . --export-release "Web" "${WEB_BUILD_DIR}/index.html"
fi

if [[ ! -f "${WEB_BUILD_DIR}/index.html" ]]; then
  echo "ERROR: Missing ${WEB_BUILD_DIR}/index.html. Export the Web preset first or run without --skip-export." >&2
  exit 1
fi

CLI="${CONTAINER_CLI:-}"
if [[ -z "${CLI}" ]]; then
  if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    CLI="docker"
  elif command -v podman >/dev/null 2>&1; then
    CLI="podman"
  elif command -v docker >/dev/null 2>&1; then
    CLI="docker"
  else
    echo "ERROR: Neither docker nor podman found on PATH." >&2
    exit 1
  fi
fi

echo "Building ${IMAGE_TAG} using ${CLI}..."
"${CLI}" build -t "${IMAGE_TAG}" .
echo "Built ${IMAGE_TAG} successfully."
