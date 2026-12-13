#!/usr/bin/env bats
# Tests for .mise/tasks/gitea/detect-manifests

setup() {
  load 'test_helper/common-setup'
  _common_setup
  _init_fixture_repo

  _fixture_write "clusters/cl01tl/helm/alpha/Chart.yaml" "name: alpha"
  _fixture_write "clusters/cl01tl/helm/beta/Chart.yaml" "name: beta"
  _fixture_write "clusters/cl01tl/helm/gamma/Chart.yaml" "name: gamma"
  _fixture_commit "baseline"
  BASE_SHA="$(git rev-parse HEAD)"
}

@test "detect-manifest-changes: diff target lists changed charts in csv and multiline outputs" {
  _fixture_write "clusters/cl01tl/helm/alpha/values.yaml" "a: 1"
  _fixture_write "clusters/cl01tl/helm/gamma/values.yaml" "c: 1"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_equal "$(_output_value changes-detected)" "true"
  assert_equal "$(_output_value render-dir-csv)" "alpha,gamma"
  run _output_multiline render-dir
  assert_output "alpha
gamma"
}

@test "detect-manifest-changes: deleted charts are still reported so manifests get pruned" {
  git rm -q -r clusters/cl01tl/helm/beta
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_equal "$(_output_value render-dir-csv)" "beta"
}

@test "detect-manifest-changes: without diff target falls back to HEAD^..HEAD" {
  _fixture_write "clusters/cl01tl/helm/beta/values.yaml" "b: 1"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir .
  assert_success
  assert_output --partial "falling back to HEAD^..HEAD"
  assert_equal "$(_output_value render-dir-csv)" "beta"
}

@test "detect-manifest-changes: render-all discovers every chart directory" {
  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --render-all true
  assert_success
  assert_equal "$(_output_value changes-detected)" "true"
  assert_equal "$(_output_value render-dir-csv)" "alpha,beta,gamma"
}

@test "detect-manifest-changes: no helm changes yields empty outputs" {
  _fixture_write "README.md" "x"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_output --partial "No chart changes detected"
  assert_equal "$(_output_value changes-detected)" "false"
  assert_equal "$(_output_value render-dir-csv)" ""
}

@test "detect-manifest-changes: missing main dir falls back to cwd when it is the infra repo" {
  _fixture_write "clusters/cl01tl/helm/alpha/values.yaml" "a: 1"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir does-not-exist --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_equal "$(_output_value render-dir-csv)" "alpha"
}

@test "detect-manifest-changes: missing main dir outside the infra repo fails" {
  cd "${BATS_TEST_TMPDIR}"
  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir does-not-exist
  assert_failure
  assert_output --partial "Directory 'does-not-exist' not found"
}

@test "detect-manifest-changes: runs from parent directory via --main-dir" {
  _fixture_write "clusters/cl01tl/helm/alpha/values.yaml" "a: 1"
  _fixture_commit
  cd "${BATS_TEST_TMPDIR}"

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir repo --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_equal "$(_output_value render-dir-csv)" "alpha"
}

@test "detect-manifest-changes: with manifest-dir skips existing Kargo-managed chart updates" {
  mkdir -p manifests/clusters/cl01tl/manifests/{alpha,beta,gamma}
  _fixture_write "clusters/cl01tl/helm/alpha/values.yaml" "a: 1"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --manifest-dir manifests --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_output --partial "Skipping Kargo-managed chart(s): alpha"
  assert_equal "$(_output_value changes-detected)" "false"
  assert_equal "$(_output_value render-dir-csv)" ""
}

@test "detect-manifest-changes: with manifest-dir bootstraps brand-new charts" {
  mkdir -p manifests/clusters/cl01tl/manifests/{alpha,beta,gamma}
  _fixture_write "clusters/cl01tl/helm/delta/Chart.yaml" "name: delta"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --manifest-dir manifests --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_output --partial "Bootstrapping new chart(s): delta"
  assert_equal "$(_output_value changes-detected)" "true"
  assert_equal "$(_output_value render-dir-csv)" "delta"
}

@test "detect-manifest-changes: with manifest-dir prunes deleted charts" {
  mkdir -p manifests/clusters/cl01tl/manifests/{alpha,beta,gamma}
  git rm -q -r clusters/cl01tl/helm/beta
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --manifest-dir manifests --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_output --partial "Pruning deleted chart(s): beta"
  assert_equal "$(_output_value changes-detected)" "true"
  assert_equal "$(_output_value render-dir-csv)" "beta"
}

@test "detect-manifest-changes: with manifest-dir handles mixed bootstrap, delete, and skip" {
  mkdir -p manifests/clusters/cl01tl/manifests/{alpha,beta,gamma}
  _fixture_write "clusters/cl01tl/helm/alpha/values.yaml" "a: 1"
  _fixture_write "clusters/cl01tl/helm/delta/Chart.yaml" "name: delta"
  git rm -q -r clusters/cl01tl/helm/beta
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --manifest-dir manifests --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_output --partial "Bootstrapping new chart(s): delta"
  assert_output --partial "Pruning deleted chart(s): beta"
  assert_output --partial "Skipping Kargo-managed chart(s): alpha"
  assert_equal "$(_output_value changes-detected)" "true"
  assert_equal "$(_output_value render-dir-csv)" "beta,delta"
}

@test "detect-manifest-changes: render-all with manifest-dir still discovers every chart" {
  mkdir -p manifests/clusters/cl01tl/manifests/{alpha,beta,gamma}
  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --main-dir . --manifest-dir manifests --render-all true
  assert_success
  assert_equal "$(_output_value changes-detected)" "true"
  assert_equal "$(_output_value render-dir-csv)" "alpha,beta,gamma"
}

@test "detect-manifest-changes: --list-clusters emits changed clusters and skips Kargo-managed updates" {
  mkdir -p manifests/clusters/cl01tl/manifests/{alpha,beta,gamma}
  mkdir -p manifests/clusters/cl02tl/manifests
  _fixture_write "clusters/cl01tl/helm/alpha/values.yaml" "a: 1"
  _fixture_write "clusters/cl02tl/helm/spoke-app/Chart.yaml" "name: spoke-app"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --list-clusters --main-dir . --manifest-dir manifests --diff-target "${BASE_SHA}..HEAD"
  assert_success
  assert_equal "$(_output_value clusters-detected)" "true"
  assert_equal "$(_output_value clusters-matrix)" '["cl02tl"]'
}

@test "detect-manifest-changes: --list-clusters with render-all discovers all clusters with charts" {
  _fixture_write "clusters/cl02tl/helm/spoke-app/Chart.yaml" "name: spoke-app"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --list-clusters --main-dir . --render-all true
  assert_success
  assert_equal "$(_output_value clusters-detected)" "true"
  assert_equal "$(_output_value clusters-matrix)" '["cl01tl","cl02tl"]'
}

@test "detect-manifest-changes: --list-clusters with --cluster filters to requested cluster" {
  _fixture_write "clusters/cl02tl/helm/spoke-app/Chart.yaml" "name: spoke-app"
  _fixture_commit

  run "${MISE_TASKS_DIR}/gitea/detect-manifests" --list-clusters --main-dir . --render-all true --cluster cl02tl
  assert_success
  assert_equal "$(_output_value clusters-detected)" "true"
  assert_equal "$(_output_value clusters-matrix)" '["cl02tl"]'
}
