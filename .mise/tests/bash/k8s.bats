#!/usr/bin/env bats
# Tests for k8s_get_fingerprint and k8s_get_api_versions in .mise/lib/k8s.sh

setup() {
  load 'test_helper/common-setup'
  _common_setup

  export KUBECTL_LOG="${BATS_TEST_TMPDIR}/kubectl.log"

  # Stub kubectl: simulates openapi/v3, version, crd, and api-versions endpoints
  _stub kubectl '
echo "$*" >> "${KUBECTL_LOG}"
if [[ "$1" == "get" && "$2" == "--raw" && "$3" == "/openapi/v3" ]]; then
  printf "{\"paths\":{\"api/v1\":{\"serverRelativeURL\":\"/openapi/v3/api/v1?hash=abc\"}}}\n"
elif [[ "$1" == "version" ]]; then
  exit 0
elif [[ "$1" == "get" && "$2" == "crd" ]]; then
  printf "monitoring.coreos.com/v1/Prometheus\n"
  printf "monitoring.coreos.com/v1/ServiceMonitor\n"
elif [[ "$1" == "api-versions" ]]; then
  printf "v1\napps/v1\nbatch/v1\n"
fi
exit 0
'

  source "${MISE_LIB_DIR}/k8s.sh"
}

@test "k8s_get_fingerprint: computes fingerprint hash" {
  run k8s_get_fingerprint
  assert_success
  assert_output --regexp '^[a-f0-9]{64}$'
}

@test "k8s_get_fingerprint: persists and reuses OpenAPI v3 index file" {
  local index_file="${BATS_TEST_TMPDIR}/openapi_index.txt"
  run k8s_get_fingerprint "${index_file}"
  assert_success
  local fp1="${output}"
  assert [ -f "${index_file}" ]

  rm -f "${KUBECTL_LOG}"
  run k8s_get_fingerprint "${index_file}"
  assert_success
  assert_output "${fp1}"
  # Should not invoke kubectl when index file already exists
  assert [ ! -f "${KUBECTL_LOG}" ]
}

@test "k8s_get_api_versions: reads from cache file when present" {
  local cache="${BATS_TEST_TMPDIR}/cache.txt"
  echo "v1,apps/v1,cached/v1/MyKind" > "${cache}"

  run k8s_get_api_versions "${cache}"
  assert_success
  assert_output "v1,apps/v1,cached/v1/MyKind"
  # Should NOT query kubectl when cache is valid
  assert [ ! -f "${KUBECTL_LOG}" ]
}

@test "k8s_get_api_versions: fetches from cluster and populates cache file" {
  local cache="${BATS_TEST_TMPDIR}/cache.txt"
  : > "${cache}"

  run k8s_get_api_versions "${cache}"
  assert_success
  assert_output "apps/v1,batch/v1,monitoring.coreos.com/v1/Prometheus,monitoring.coreos.com/v1/ServiceMonitor,v1"
  run cat "${cache}"
  assert_output "apps/v1,batch/v1,monitoring.coreos.com/v1/Prometheus,monitoring.coreos.com/v1/ServiceMonitor,v1"
}

@test "k8s_get_api_versions: fetches from cluster without cache file" {
  run k8s_get_api_versions
  assert_success
  assert_output "apps/v1,batch/v1,monitoring.coreos.com/v1/Prometheus,monitoring.coreos.com/v1/ServiceMonitor,v1"
}

@test "k8s_kubectl: passes explicit KUBE_CONTEXT as --context" {
  KUBE_CONTEXT="admin@cl02tl" run k8s_kubectl get pods
  assert_success
  assert_equal "$(tail -n 1 "${KUBECTL_LOG}")" "--context admin@cl02tl get pods"
}

@test "k8s_kubectl: resolves kube_context from cluster.yaml when present in kubeconfig" {
  local fake_repo="${BATS_TEST_TMPDIR}/repo"
  mkdir -p "${fake_repo}/clusters/cl02tl/talos"
  printf 'cluster:\n  kube_context: admin@cl02tl\n' > "${fake_repo}/clusters/cl02tl/talos/cluster.yaml"

  _stub kubectl '
echo "$*" >> "${KUBECTL_LOG}"
if [[ "$1" == "config" && "$2" == "get-contexts" ]]; then
  printf "admin@cl01tl\nadmin@cl02tl\n"
fi
exit 0
'

  REPO_ROOT="${fake_repo}" CLUSTER="cl02tl" KUBE_CONTEXT="" run k8s_kubectl get nodes
  assert_success
  assert_equal "$(tail -n 1 "${KUBECTL_LOG}")" "--context admin@cl02tl get nodes"
}

@test "k8s_kubectl: falls back to bare kubectl when cluster.yaml context is absent from kubeconfig" {
  local fake_repo="${BATS_TEST_TMPDIR}/repo"
  mkdir -p "${fake_repo}/clusters/cl02tl/talos"
  printf 'cluster:\n  kube_context: admin@cl02tl\n' > "${fake_repo}/clusters/cl02tl/talos/cluster.yaml"

  _stub kubectl '
echo "$*" >> "${KUBECTL_LOG}"
if [[ "$1" == "config" && "$2" == "get-contexts" ]]; then
  printf "agent-readonly@cl01tl\n"
fi
exit 0
'

  REPO_ROOT="${fake_repo}" CLUSTER="cl02tl" KUBE_CONTEXT="" run k8s_kubectl get nodes
  assert_success
  assert_equal "$(tail -n 1 "${KUBECTL_LOG}")" "get nodes"
}
