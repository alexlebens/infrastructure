#!/usr/bin/env bash
# Sourceable helper library for Helm mise tasks.
#
# Provides common initialization, environment resolution, and chart discovery.
#
# Usage:
#   source "${REPO_ROOT}/.mise/lib/helm.sh"
#   helm_init "$@"
#
# Populates:
#   REPO_ROOT   - Absolute path to git root
#   CLUSTER     - Active cluster name (default: cl01tl)
#   HELM_DIR    - Path to clusters/${CLUSTER}/helm
#   CHARTS      - Array of target chart names
#   UNPARSED_ARGS - Array of any script-specific flags left over

# Prevent double-sourcing
if [[ -n "${_MISE_LIB_HELM_LOADED:-}" ]]; then
  return 0
fi
_MISE_LIB_HELM_LOADED=1

# Ensure log.sh is sourced
_HELM_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)"
# shellcheck source=./log.sh
source "${_HELM_LIB_DIR}/log.sh"

helm_init() {
  local SCRIPT_SOURCE="${BASH_SOURCE[1]}"
  local SCRIPT_DIR
  SCRIPT_DIR="$(cd -- "$(dirname -- "${SCRIPT_SOURCE}")" &>/dev/null && pwd -P)"

  REPO_ROOT="${REPO_ROOT:-${MISE_PROJECT_ROOT:-$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null || (cd -- "$SCRIPT_DIR/../../.." &>/dev/null && pwd -P))}}"
  local CLUSTER_EXPLICIT=false
  if [[ -n "${CLUSTER:-}" ]]; then
    CLUSTER_EXPLICIT=true
  else
    CLUSTER="cl01tl"
  fi
  CHARTS=()
  UNPARSED_ARGS=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --main-dir)
        REPO_ROOT="$2"
        shift 2
        ;;
      --cluster)
        CLUSTER="$2"
        CLUSTER_EXPLICIT=true
        shift 2
        ;;
      --chart)
        CHARTS+=("$2")
        shift 2
        ;;
      --charts)
        local SPLIT_CHARTS=()
        read -ra SPLIT_CHARTS <<< "$2"
        CHARTS+=("${SPLIT_CHARTS[@]}")
        shift 2
        ;;
      *)
        # Positional arguments not starting with "-" are considered chart names if no specific flag
        if [[ "$1" != -* ]]; then
          CHARTS+=("$1")
          shift
        else
          UNPARSED_ARGS+=("$1")
          shift
        fi
        ;;
    esac
  done

  HELM_DIR="${REPO_ROOT}/clusters/${CLUSTER}/helm"

  if [ ! -d "${HELM_DIR}" ]; then
    log_fatal "Directory not found: ${HELM_DIR}"
  fi

  # Discover all valid charts if none specified
  if [ ${#CHARTS[@]} -eq 0 ]; then
    for path in "${HELM_DIR}"/*; do
      if [ -d "${path}" ] && [ -f "${path}/Chart.yaml" ]; then
        CHARTS+=("$(basename "${path}")")
      fi
    done
  else
    # Normalize chart names from chart paths or changed files (e.g. clusters/cl01tl/helm/foo/values.yaml -> foo)
    local NORMALIZED_CHARTS=()
    local c normalized existing seen inferred_cluster=""
    for c in "${CHARTS[@]}"; do
      if [[ "${c}" =~ (^|/)clusters/([^/]+)/helm/([^/]+)(/|$) ]]; then
        if [[ "${CLUSTER_EXPLICIT}" == false && -z "${inferred_cluster}" ]]; then
          inferred_cluster="${BASH_REMATCH[2]}"
          CLUSTER="${inferred_cluster}"
          HELM_DIR="${REPO_ROOT}/clusters/${CLUSTER}/helm"
          if [ ! -d "${HELM_DIR}" ]; then
            log_fatal "Directory not found: ${HELM_DIR}"
          fi
        fi
        normalized="${BASH_REMATCH[3]}"
      else
        normalized="$(basename "${c}")"
      fi

      seen=false
      for existing in "${NORMALIZED_CHARTS[@]+"${NORMALIZED_CHARTS[@]}"}"; do
        if [[ "${existing}" == "${normalized}" ]]; then
          seen=true
          break
        fi
      done
      if [[ "${seen}" == false ]]; then
        NORMALIZED_CHARTS+=("${normalized}")
      fi
    done
    CHARTS=("${NORMALIZED_CHARTS[@]}")
  fi
}

resolve_namespace() {
  local CHART="$1"
  case "${CHART}" in
    "stack")
      echo "argocd"
      ;;
    "cilium" | "coredns" | "metrics-server")
      echo "kube-system"
      ;;
    *)
      echo "${CHART}"
      ;;
  esac
}

render_helm_chart() {
  local CHART="" CHART_PATH="" OUTPUT_FILE=""
  local API_VERSIONS="" KUBE_VERSION="" BUILD_DEPS=false

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --chart) CHART="$2"; shift 2 ;;
      --chart-path) CHART_PATH="$2"; shift 2 ;;
      --output-file|--raw-output-file) OUTPUT_FILE="$2"; shift 2 ;;
      --api-versions) API_VERSIONS="$2"; shift 2 ;;
      --kube-version) KUBE_VERSION="$2"; shift 2 ;;
      --build-deps) BUILD_DEPS=true; shift ;;
      *) echo "Unknown argument to render_helm_chart: $1" >&2; return 1 ;;
    esac
  done

  if [ -z "${CHART}" ] || [ -z "${CHART_PATH}" ]; then
    echo "Error: --chart and --chart-path are required." >&2
    return 1
  fi

  # Resolve namespace via shared helper
  local NAMESPACE
  NAMESPACE=$(resolve_namespace "${CHART}")

  # Build values args
  local VALUES_ARGS=()
  if [ -f "${CHART_PATH}/values.yaml" ]; then
    VALUES_ARGS+=("-f" "${CHART_PATH}/values.yaml")
  fi

  # Build helm template args
  local HELM_ARGS=("${CHART}" "${CHART_PATH}" "${VALUES_ARGS[@]}" --include-crds --namespace "${NAMESPACE}")
  if [ -n "${KUBE_VERSION}" ]; then
    HELM_ARGS+=(--kube-version "${KUBE_VERSION}")
  fi
  if [ -n "${API_VERSIONS}" ]; then
    HELM_ARGS+=(--api-versions "${API_VERSIONS}")
  fi

  # Build dependencies if requested
  if [ "${BUILD_DEPS}" = true ]; then
    pushd "${CHART_PATH}" > /dev/null || exit 1
    helm dependency build --skip-refresh > /dev/null 2>&1 || helm dependency update --skip-refresh > /dev/null 2>&1 || true
    popd > /dev/null || exit 1
  fi

  echo ">> Rendering chart '${CHART}' into '${NAMESPACE}' namespace ..."

  # Render to output file (or temp file if none specified)
  local OUT_FILE
  local OUT_IS_TEMP=false
  if [ -n "${OUTPUT_FILE}" ]; then
    OUT_FILE="${OUTPUT_FILE}"
    mkdir -p "$(dirname "${OUT_FILE}")"
  else
    OUT_FILE="$(mktemp)"
    OUT_IS_TEMP=true
  fi

  local HELM_ERR_FILE RAW_TMP
  HELM_ERR_FILE="$(mktemp)"
  RAW_TMP="$(mktemp)"
  if ! helm template "${HELM_ARGS[@]}" > "${RAW_TMP}" 2>"${HELM_ERR_FILE}"; then
    echo ">> Failed helm template for ${CHART}" >&2
    if [ -s "${HELM_ERR_FILE}" ]; then
      cat "${HELM_ERR_FILE}" >&2
    fi
    rm -f "${RAW_TMP}" "${OUT_FILE}" "${HELM_ERR_FILE}"
    return 1
  fi
  rm -f "${HELM_ERR_FILE}"

  awk '
    /^# Source: / { is_crd = (index($0, "/crds/") > 0) }
    /^[[:space:]]*$/ { blank = blank $0 "\n"; next }
    /^---$/ {
      if (is_crd && blank != "") { printf "%s", blank }
      blank = ""
      is_crd = 0
      print
      next
    }
    { if (blank != "") { printf "%s", blank; blank = "" } print }
  ' "${RAW_TMP}" > "${OUT_FILE}"
  rm -f "${RAW_TMP}"

  if [ "${OUT_IS_TEMP}" = false ]; then
    echo ">> Rendered manifests saved to ${OUT_FILE}"
  else
    rm -f "${OUT_FILE}"
  fi
}
