#!/usr/bin/env bash
# Sourceable helper library for Kubernetes cluster discovery and API version resolution.
#
# Provides:
#   k8s_resolve_context [cluster] - Resolve kubeconfig context from KUBE_CONTEXT or clusters/<cluster>/talos/cluster.yaml
#   k8s_kubectl [args...] - Run kubectl with resolved --context when available
#   k8s_get_openapi_index [index_file] - Fetch and optionally persist sorted OpenAPI v3 serverRelativeURLs
#   k8s_get_fingerprint [index_file] - Compute SHA256 of cluster OpenAPI v3 discovery index (/openapi/v3)
#   k8s_get_api_versions [cache_file] - Resolve comma-separated API versions/kinds for Helm
#   k8s_get_crd_hash - Compute SHA256 of cluster OpenAPI v3 discovery index (/openapi/v3)
#
# Usage:
#   source "${REPO_ROOT}/.mise/lib/k8s.sh"
#   API_VERSIONS=$(k8s_get_api_versions ~/.cache/k8s-api-versions/api-versions.txt)
#   CRD_HASH=$(k8s_get_crd_hash)

if [[ -n "${_MISE_LIB_K8S_LOADED:-}" ]]; then
  return 0
fi
_MISE_LIB_K8S_LOADED=1

_K8S_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)"
REPO_ROOT="${REPO_ROOT:-${MISE_PROJECT_ROOT:-$(git -C "$_K8S_LIB_DIR" rev-parse --show-toplevel 2>/dev/null || (cd -- "$_K8S_LIB_DIR/../.." &>/dev/null && pwd -P))}}"
# shellcheck source=./log.sh
source "${_K8S_LIB_DIR}/log.sh"

k8s_resolve_context() {
  if [ -n "${KUBE_CONTEXT:-}" ]; then
    printf '%s\n' "${KUBE_CONTEXT}"
    return 0
  fi

  local cluster="${1:-${CLUSTER:-}}"
  [ -n "${cluster}" ] || return 0

  local inventory="${REPO_ROOT}/clusters/${cluster}/talos/cluster.yaml"
  if [ ! -f "${inventory}" ] || ! command -v yq >/dev/null 2>&1 || ! command -v kubectl >/dev/null 2>&1; then
    return 0
  fi

  local ctx
  ctx="$(yq -r '.cluster.kube_context // ""' "${inventory}" 2>/dev/null || true)"
  if [ -n "${ctx}" ] && kubectl config get-contexts -o name 2>/dev/null | grep -Fxq "${ctx}"; then
    printf '%s\n' "${ctx}"
  fi
}

k8s_kubectl() {
  local ctx
  ctx="$(k8s_resolve_context "${CLUSTER:-}" || true)"
  if [ -n "${ctx}" ]; then
    kubectl --context "${ctx}" "$@"
  else
    kubectl "$@"
  fi
}

_k8s_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{print $1}'
  else
    shasum -a 256 | awk '{print $1}'
  fi
}

k8s_get_openapi_index() {
  local INDEX_FILE="${1:-${K8S_OPENAPI_INDEX_FILE:-}}"

  if [ -n "${INDEX_FILE}" ] && [ -f "${INDEX_FILE}" ] && [ -s "${INDEX_FILE}" ]; then
    cat "${INDEX_FILE}"
    return 0
  fi

  if ! command -v kubectl >/dev/null 2>&1; then
    return 1
  fi

  local OPENAPI_V3
  OPENAPI_V3=$(k8s_kubectl get --raw /openapi/v3 2>/dev/null | jq -r '.paths | to_entries[] | select(.key | startswith("api/") or startswith("apis/")) | .value.serverRelativeURL' 2>/dev/null | sort || true)

  if [ -n "${INDEX_FILE}" ] && [ -n "${OPENAPI_V3}" ]; then
    mkdir -p "$(dirname "${INDEX_FILE}")"
    printf "%s\n" "${OPENAPI_V3}" > "${INDEX_FILE}"
  fi

  printf "%s\n" "${OPENAPI_V3}"
}

k8s_get_fingerprint() {
  local INDEX_FILE="${1:-${K8S_OPENAPI_INDEX_FILE:-}}"
  local OPENAPI_V3
  if ! OPENAPI_V3=$(k8s_get_openapi_index "${INDEX_FILE}"); then
    return 1
  fi
  printf "%s\n" "${OPENAPI_V3}" | _k8s_sha256
}

k8s_get_crd_hash() {
  k8s_get_fingerprint "$@"
}

k8s_get_api_versions() {
  local CACHE_FILE="${1:-}"

  if [ -n "${CACHE_FILE}" ] && [ -f "${CACHE_FILE}" ] && [ -s "${CACHE_FILE}" ]; then
    cat "${CACHE_FILE}"
    return 0
  fi

  if ! command -v kubectl >/dev/null 2>&1; then
    return 1
  fi

  # Verify cluster connectivity
  if ! k8s_kubectl version --request-timeout=3s >/dev/null 2>&1; then
    return 1
  fi

  local CLUSTER_API_VERSIONS CLUSTER_CRD_KINDS MERGED_VERSIONS
  CLUSTER_API_VERSIONS=$(k8s_kubectl api-versions 2>/dev/null | tr '\n' ',' || true)
  CLUSTER_CRD_KINDS=$(k8s_kubectl get crd -o go-template='{{if .items}}{{range .items}}{{$g := .spec.group}}{{$k := .spec.names.kind}}{{range .spec.versions}}{{if .served}}{{$g}}/{{.name}}/{{$k}}{{"\n"}}{{end}}{{end}}{{end}}{{else}}{{$g := .spec.group}}{{$k := .spec.names.kind}}{{range .spec.versions}}{{if .served}}{{$g}}/{{.name}}/{{$k}}{{"\n"}}{{end}}{{end}}{{end}}' 2>/dev/null | paste -sd, - || true)

  MERGED_VERSIONS="${CLUSTER_API_VERSIONS},${CLUSTER_CRD_KINDS}"
  MERGED_VERSIONS=$(echo "${MERGED_VERSIONS}" | awk -F, '{for(i=1;i<=NF;i++) if($i!="") print $i}' | sort -u | paste -sd, -)

  if [ -n "${CACHE_FILE}" ] && [ -n "${MERGED_VERSIONS}" ]; then
    mkdir -p "$(dirname "${CACHE_FILE}")"
    echo "${MERGED_VERSIONS}" > "${CACHE_FILE}"
  fi

  echo "${MERGED_VERSIONS}"
}
