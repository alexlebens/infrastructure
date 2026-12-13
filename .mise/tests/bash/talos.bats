#!/usr/bin/env bats
# Unit and smoke tests for .mise/lib/talos.sh and .mise/tasks/talos/*.

setup() {
  load 'test_helper/common-setup'
  _common_setup

  export FAKE_REPO="${BATS_TEST_TMPDIR}/repo"
  mkdir -p "${FAKE_REPO}/clusters/cl02tl/talos/patches" "${FAKE_REPO}/talos/patches"
  cat <<'EOF' >"${FAKE_REPO}/clusters/cl02tl/talos/cluster.yaml"
cluster:
  name: cl02tl
  endpoint: https://cl02tl-api.alexlebens.dev:6443
  talos_version: v1.14.6
  kubernetes_version: v1.37.2
  talos_context: cl02tl
  kube_context: admin@cl02tl
  workload_checks: [pods]

profiles:
  rpi-controlplane:
    type: controlplane
    schematic: abc123
    patches:
      - common
  rpi-worker:
    type: worker
    schematic: def456
    patches:
      - common

nodes:
  talos-cp-1: { ip: 10.232.5.11, profile: rpi-controlplane }
  talos-cp-2: { ip: 10.232.5.12, profile: rpi-controlplane }
  talos-wk-1: { ip: 10.232.5.21, profile: rpi-worker }
EOF

  export REPO_ROOT="${FAKE_REPO}"
  # shellcheck source=/dev/null
  source "${MISE_LIB_DIR}/talos.sh"
}

@test "talos_require_cluster: refuses to default when TALOS_CLUSTER is unset" {
  CLUSTER="cl01tl" TALOS_CLUSTER="" run talos_require_cluster
  assert_failure
  assert_output --partial "TALOS_CLUSTER (or --cluster) is required"
}

@test "talos_require_cluster: loads cluster metadata and inventory helpers work" {
  talos_require_cluster "cl02tl"

  assert_equal "${CLUSTER_NAME}" "cl02tl"
  assert_equal "${TALOS_CONTEXT}" "cl02tl"
  assert_equal "${KUBE_CONTEXT}" "admin@cl02tl"
  assert_equal "$(node_field 10.232.5.12 name)" "talos-cp-2"
  assert_equal "$(node_field talos-wk-1 ip)" "10.232.5.21"
  assert_equal "$(node_role talos-cp-1)" "controlplane"
  assert_equal "$(node_role talos-wk-1)" "worker"
  assert_equal "$(role_ips controlplane)" "10.232.5.11,10.232.5.12"
  assert_equal "$(role_ips worker)" "10.232.5.21"
  assert_equal "$(installer_image rpi-worker)" "factory.talos.dev/metal-installer/def456:v1.14.6"
  assert_equal "$(all_nodes | tr '\n' ' ')" "talos-cp-1 talos-cp-2 talos-wk-1 "

  run has_workload_check pods
  assert_success
  run has_workload_check cnpg
  assert_failure
}

@test "talos_gen_config: appends per-node patches only for that node" {
  cat <<'EOF' >"${FAKE_REPO}/talos/patches/common.yaml"
apiVersion: v1alpha1
kind: HostnameConfig
auto: stable
EOF
  cat <<'EOF' >"${FAKE_REPO}/talos/patches/extra-node.yaml"
apiVersion: v1alpha1
kind: KernelModuleConfig
name: rbd
EOF
  cat <<'EOF' >"${FAKE_REPO}/clusters/cl02tl/talos/cluster.yaml"
cluster:
  name: cl02tl
  endpoint: https://cl02tl-api.alexlebens.dev:6443
  talos_version: v1.14.6
  kubernetes_version: v1.37.4
profiles:
  rpi-controlplane:
    type: controlplane
    patches: [common]
nodes:
  talos-cp-1: { ip: 10.232.5.11, profile: rpi-controlplane, patches: [extra-node] }
  talos-cp-2: { ip: 10.232.5.12, profile: rpi-controlplane }
EOF

  talos_require_cluster "cl02tl"
  local out_dir="${BATS_TEST_TMPDIR}/out"

  run talos_gen_config "rpi-controlplane" "$out_dir" "true" "talos-cp-1"
  assert_success
  assert_line "${out_dir}/talos-cp-1.yaml"
  run grep -q "kind: KernelModuleConfig" "${out_dir}/talos-cp-1.yaml"
  assert_success

  run talos_gen_config "rpi-controlplane" "$out_dir" "true" "talos-cp-2"
  assert_success
  assert_line "${out_dir}/talos-cp-2.yaml"
  run grep -q "kind: KernelModuleConfig" "${out_dir}/talos-cp-2.yaml"
  assert_failure
}

@test "talos:cluster:apply: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/cluster/apply" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:cluster:apply"
}

@test "talos:cluster:health: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/cluster/health" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:cluster:health"
}

@test "talos:cluster:upgrade: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/cluster/upgrade" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade"
}

@test "talos:cluster:upgrade-k8s: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/cluster/upgrade-k8s" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade-k8s"
}

@test "talos:cluster:workload-health: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/cluster/workload-health" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:cluster:workload-health"
}

@test "talos:config:gen: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/config/gen" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:config:gen"
}

@test "talos:config:validate: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/config/validate" --help
  assert_success
  assert_output --partial "Usage: mise run talos:config:validate"
}

@test "talos:creds:kubeconfig: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/creds/kubeconfig" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:creds:kubeconfig"
}

@test "talos:creds:talosconfig: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/creds/talosconfig" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:creds:talosconfig"
}

@test "talos:node:apply: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/apply" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:apply"
}

@test "talos:node:diff: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/diff" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:diff"
}

@test "talos:node:evict-singletons: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/evict-singletons" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:evict-singletons"
}

@test "talos:node:health: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/health" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:health"
}

@test "talos:node:list: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/list" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:list"
}

@test "talos:node:promote-primaries: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/promote-primaries" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:promote-primaries"
}

@test "talos:node:reboot: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/reboot" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:reboot"
}

@test "talos:node:upgrade: --help prints usage" {
  run "${MISE_TASKS_DIR}/talos/node/upgrade" --help
  assert_success
  assert_output --partial "Usage: TALOS_CLUSTER=<cluster> mise run talos:node:upgrade"
}
