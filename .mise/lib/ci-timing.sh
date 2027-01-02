#!/usr/bin/env bash
# Sourceable CI step-timing library for mise tasks.
#
# Wraps commands with GitLab CI collapsible log sections (when GITLAB_CI is set)
# and prints a compact per-step timing summary table (idempotent, safe in EXIT traps).
#
# Usage:
#   source "${REPO_ROOT}/.mise/lib/ci-timing.sh"
#   trap ci_timing_summary EXIT
#   ci_timing_init "${CLUSTER}/${CHART}"
#   ci_run_step "helm:lint" mise run helm:lint --cluster "${CLUSTER}" --chart "${CHART}"
#   ci_timing_summary

# Prevent double-sourcing
if [[ -n "${_MISE_LIB_CI_TIMING_LOADED:-}" ]]; then
  return 0
fi
_MISE_LIB_CI_TIMING_LOADED=1

_CI_TIMING_SCOPE=""
_CI_TIMING_START_SEC=0
_CI_TIMING_PRINTED=false
_CI_TIMING_ENTRIES=()

ci_timing_init() {
  _CI_TIMING_SCOPE="${1:-}"
  _CI_TIMING_START_SEC=${SECONDS}
  _CI_TIMING_PRINTED=false
  _CI_TIMING_ENTRIES=()
}

ci_timing_summary() {
  if [ "${_CI_TIMING_PRINTED}" = "true" ] || [ "${#_CI_TIMING_ENTRIES[@]}" -eq 0 ]; then
    return 0
  fi
  local total_elapsed=$((SECONDS - _CI_TIMING_START_SEC))
  echo ""
  if [ -n "${_CI_TIMING_SCOPE}" ]; then
    echo ">> Timing summary (${_CI_TIMING_SCOPE}):"
  else
    echo ">> Timing summary:"
  fi
  local line
  for line in "${_CI_TIMING_ENTRIES[@]}"; do
    echo "${line}"
  done
  printf '  %-24s %4ds\n' "TOTAL" "${total_elapsed}"
  _CI_TIMING_PRINTED=true
}

ci_run_step() {
  local step_name="$1"
  shift
  local raw_id section_id start_sec start_epoch end_epoch elapsed rc=0
  raw_id="${_CI_TIMING_SCOPE:+${_CI_TIMING_SCOPE}_}${step_name}"
  section_id="$(printf '%s' "${raw_id}" | tr -cs 'a-zA-Z0-9_-' '_')"
  start_sec=${SECONDS}
  start_epoch=$(date +%s)

  if [ -n "${GITLAB_CI:-}" ]; then
    if [ -n "${_CI_TIMING_SCOPE}" ]; then
      printf '\e[0Ksection_start:%s:%s[collapsed=true]\r\e[0K>> %s (%s)\n' "${start_epoch}" "${section_id}" "${step_name}" "${_CI_TIMING_SCOPE}"
    else
      printf '\e[0Ksection_start:%s:%s[collapsed=true]\r\e[0K>> %s\n' "${start_epoch}" "${section_id}" "${step_name}"
    fi
  else
    echo ">> [${step_name}]"
  fi

  set +e
  "$@"
  rc=$?
  set -e

  elapsed=$((SECONDS - start_sec))
  end_epoch=$(date +%s)

  if [ -n "${GITLAB_CI:-}" ]; then
    printf '\e[0Ksection_end:%s:%s\r\e[0K\n' "${end_epoch}" "${section_id}"
  fi

  if [ "${rc}" -eq 0 ]; then
    _CI_TIMING_ENTRIES+=("$(printf '  %-24s %4ds' "${step_name}" "${elapsed}")")
  else
    _CI_TIMING_ENTRIES+=("$(printf '  %-24s %4ds (FAILED)' "${step_name}" "${elapsed}")")
  fi

  return "${rc}"
}
