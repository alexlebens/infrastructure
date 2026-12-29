#!/usr/bin/env bats
# Smoke tests for migrated CI/CD and check .mise tasks.

setup() {
  load 'test_helper/common-setup'
  _common_setup
}

@test "check:bash: --help prints usage" {
  run "${MISE_TASKS_DIR}/check/bash" --help
  assert_success
  assert_output --partial "Usage: mise run check:bash"
}

@test "check:docker: --help prints usage" {
  run "${MISE_TASKS_DIR}/check/docker" --help
  assert_success
  assert_output --partial "Usage: mise run check:docker"
}

@test "check:kubectl: --help prints usage" {
  run "${MISE_TASKS_DIR}/check/kubectl" --help
  assert_success
  assert_output --partial "Usage: mise run check:kubectl"
}

@test "check:python: --help prints usage" {
  run "${MISE_TASKS_DIR}/check/python" --help
  assert_success
  assert_output --partial "Usage: mise run check:python"
}

@test "check:talos: --help prints usage" {
  run "${MISE_TASKS_DIR}/check/talos" --help
  assert_success
  assert_output --partial "Usage: mise run check:talos"
}

@test "check:tofu: --help prints usage" {
  run "${MISE_TASKS_DIR}/check/tofu" --help
  assert_success
  assert_output --partial "Usage: mise run check:tofu"
}

@test "check:workflows: --help prints usage" {
  run "${MISE_TASKS_DIR}/check/workflows" --help
  assert_success
  assert_output --partial "Usage: mise run check:workflows"
}

@test "tofu:fetch-secrets: --help prints usage" {
  run "${MISE_TASKS_DIR}/tofu/fetch-secrets" --help
  assert_success
  assert_output --partial "Usage: mise run tofu:fetch-secrets"
}

@test "tofu:plan: --help prints usage" {
  run "${MISE_TASKS_DIR}/tofu/plan" --help
  assert_success
  assert_output --partial "Usage: mise run tofu:plan"
}

@test "host:deploy-compose: --help prints usage" {
  run "${MISE_TASKS_DIR}/host/deploy-compose" --help
  assert_success
  assert_output --partial "Usage: mise run host:deploy-compose"
}

@test "host:update-periphery: --help prints usage" {
  run "${MISE_TASKS_DIR}/host/update-periphery" --help
  assert_success
  assert_output --partial "Usage: mise run host:update-periphery"
}

@test "ci:argocd-diff: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/argocd-diff" --help
  assert_success
  assert_output --partial "Usage: mise run ci:argocd-diff"
}

@test "ci:detect-docker: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/detect-docker" --help
  assert_success
  assert_output --partial "Usage: mise run ci:detect-docker"
}

@test "ci:detect-helm: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/detect-helm" --help
  assert_success
  assert_output --partial "Usage: mise run ci:detect-helm"
}

@test "ci:detect-manifest-mode: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/detect-manifest-mode" --help
  assert_success
  assert_output --partial "Usage: mise run ci:detect-manifest-mode"
}

@test "ci:detect-manifests: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/detect-manifests" --help
  assert_success
  assert_output --partial "Usage: mise run ci:detect-manifests"
}

@test "ci:detect-periphery: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/detect-periphery" --help
  assert_success
  assert_output --partial "Usage: mise run ci:detect-periphery"
}

@test "ci:harbor-warm: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/harbor-warm" --help
  assert_success
  assert_output --partial "Usage: mise run ci:harbor-warm"
}

@test "ci:prepare-manifest-pr: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/prepare-manifest-pr" --help
  assert_success
  assert_output --partial "Usage: mise run ci:prepare-manifest-pr"
}

@test "ci:release-models: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/release-models" --help
  assert_success
  assert_output --partial "Usage: mise run ci:release-models"
}

@test "ci:ssh-cert: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/ssh-cert" --help
  assert_success
  assert_output --partial "Usage: SSH_USER=<user> mise run ci:ssh-cert"
}

@test "ci:test-chart: --help prints usage" {
  run "${MISE_TASKS_DIR}/ci/test-chart" --help
  assert_success
  assert_output --partial "Usage: mise run ci:test-chart"
}

@test "kube:kargo-pending: --help prints usage" {
  run "${MISE_TASKS_DIR}/kube/kargo-pending" --help
  assert_success
  assert_output --partial "Usage: mise run kube:kargo-pending"
}

@test "kube:sync-kargo-api-versions: --help prints usage" {
  run "${MISE_TASKS_DIR}/kube/sync-kargo-api-versions" --help
  assert_success
  assert_output --partial "Usage: mise run kube:sync-kargo-api-versions"
}

@test "check:docker: positional dir overrides COMPOSE env var and rejects extra positional args" {
  local compose_dir="${BATS_TEST_TMPDIR}/compose"
  local docker_log="${BATS_TEST_TMPDIR}/docker.log"
  mkdir -p "${compose_dir}"
  _stub docker "printf '%s\n' \"\$*\" > '${docker_log}'"

  COMPOSE="hosts/other/stack" run "${MISE_TASKS_DIR}/check/docker" "${compose_dir}" --step config
  assert_success
  assert_equal "$(cat "${docker_log}")" "compose --project-directory ${compose_dir} config --quiet"

  COMPOSE="hosts/other/stack" run "${MISE_TASKS_DIR}/check/docker" "${compose_dir}" extra-arg --step config
  assert_failure
  assert_output --partial "Unknown argument: extra-arg"
}
