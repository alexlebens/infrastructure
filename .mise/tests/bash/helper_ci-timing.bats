#!/usr/bin/env bats
# Tests for .mise/lib/ci-timing.sh

setup() {
  load 'test_helper/common-setup'
  _common_setup

  source "${MISE_LIB_DIR}/ci-timing.sh"
}

@test "ci-timing: local mode runs step and prints idempotent summary" {
  unset GITLAB_CI
  ci_timing_init "cl01tl/alpha"

  run bash -c "
    source '${MISE_LIB_DIR}/ci-timing.sh'
    ci_timing_init 'cl01tl/alpha'
    ci_run_step 'helm:lint' echo 'lint ok'
    ci_timing_summary
    ci_timing_summary
  "
  assert_success
  assert_output --partial ">> [helm:lint]"
  assert_output --partial "lint ok"
  assert_output --partial ">> Timing summary (cl01tl/alpha):"
  assert_output --partial "TOTAL"
  local summary_count
  summary_count=$(printf '%s\n' "${output}" | grep -c ">> Timing summary (cl01tl/alpha):")
  assert_equal "${summary_count}" "1"
}

@test "ci-timing: GITLAB_CI mode emits collapsible section markers with sanitized id" {
  run env GITLAB_CI=true bash -c "
    source '${MISE_LIB_DIR}/ci-timing.sh'
    ci_timing_init 'cl01tl/alpha'
    ci_run_step 'helm:lint' echo 'ok'
    ci_timing_summary
  "
  assert_success
  assert_output --partial "section_start:"
  assert_output --partial ":cl01tl_alpha_helm_lint[collapsed=true]"
  assert_output --partial "section_end:"
  assert_output --partial ">> helm:lint (cl01tl/alpha)"
}

@test "ci-timing: propagates failure exit code and marks step FAILED" {
  unset GITLAB_CI
  run bash -c "
    set -euo pipefail
    source '${MISE_LIB_DIR}/ci-timing.sh'
    trap ci_timing_summary EXIT
    ci_timing_init 'cl01tl/alpha'
    ci_run_step 'check:trivy' false
  "
  assert_failure
  assert_output --partial "check:trivy"
  assert_output --partial "(FAILED)"
  assert_output --partial "TOTAL"
}
