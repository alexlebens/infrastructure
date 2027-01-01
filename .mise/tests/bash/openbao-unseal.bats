#!/usr/bin/env bats
# Unit tests for app:openbao-unseal task.

setup() {
  load 'test_helper/common-setup'
  _common_setup
  chmod +x "${MISE_TASKS_DIR}/app/openbao-unseal"
  export TEST_KEY_FILE="${BATS_TEST_TMPDIR}/openbao/cl02tl-unseal.age"
  export TEST_ID_FILE="${BATS_TEST_TMPDIR}/keys.txt"
  touch "${TEST_ID_FILE}"
}

@test "app:openbao-unseal: --help prints usage" {
  run "${MISE_TASKS_DIR}/app/openbao-unseal" --help
  assert_success
  assert_output --partial "Usage: mise run app:openbao-unseal -c <cluster>"
}

@test "app:openbao-unseal: requires explicit cluster even when CLUSTER is set" {
  CLUSTER=cl01tl run "${MISE_TASKS_DIR}/app/openbao-unseal" status
  assert_failure
  assert_output --partial "target cluster is required"
}

@test "app:openbao-unseal: encrypt shows target cluster, trims whitespace, and encrypts with age" {
  local age_log="${BATS_TEST_TMPDIR}/age.log"
  local age_in="${BATS_TEST_TMPDIR}/age_in.txt"
  _stub age-keygen 'echo "age1testrecipient000000000000000000000000000000000000000000"'
  _stub age "printf '%s\n' \"\$*\" > '${age_log}'; cat > '${age_in}'"

  run bash -c "printf '  key-one  \n\tkey-two\r\n\n' | '${MISE_TASKS_DIR}/app/openbao-unseal' -c cl02tl -i '${TEST_ID_FILE}' -f '${TEST_KEY_FILE}' encrypt"
  assert_success
  assert_output --partial "Cluster: cl02tl"
  assert_output --partial "Target file: ${TEST_KEY_FILE}"
  assert_output --partial "encrypted 2 key(s) to ${TEST_KEY_FILE}"
  assert_equal "$(cat "${age_log}")" "-e -r age1testrecipient000000000000000000000000000000000000000000 -o ${TEST_KEY_FILE}"
  assert_equal "$(cat "${age_in}")" $'key-one\nkey-two'
}

@test "app:openbao-unseal: decrypt calls age -d with identity and file" {
  mkdir -p "$(dirname "${TEST_KEY_FILE}")"
  touch "${TEST_KEY_FILE}"
  _stub age 'printf "key-one\nkey-two\n"'

  run "${MISE_TASKS_DIR}/app/openbao-unseal" -c cl02tl -i "${TEST_ID_FILE}" -f "${TEST_KEY_FILE}" decrypt
  assert_success
  assert_line --index 0 "key-one"
  assert_line --index 1 "key-two"
}

@test "app:openbao-unseal: status reports running/sealed and pending pods" {
  _stub kubectl '
if [[ "$*" == *"get pods"* ]]; then
  cat <<JSON
{
  "items": [
    {
      "metadata": {"name": "openbao-0"},
      "status": {"phase": "Running", "conditions": [{"type": "Ready", "status": "False"}]}
    },
    {
      "metadata": {"name": "openbao-1"},
      "status": {"phase": "Pending", "conditions": []}
    }
  ]
}
JSON
elif [[ "$*" == *"exec openbao-0"* && "$*" == *"bao status"* ]]; then
  echo "{\"sealed\":true,\"initialized\":true,\"progress\":1,\"t\":3,\"ha_enabled\":true,\"is_self\":true}"
  echo "command terminated with exit code 2" >&2
  exit 2
elif [[ "$*" == *"config get-contexts"* ]]; then
  exit 1
fi
'

  run "${MISE_TASKS_DIR}/app/openbao-unseal" -c cl02tl status
  assert_success
  assert_output --partial "openbao-0: phase=Running ready=false sealed=true initialized=true progress=1/3 ha=true self=true"
  assert_output --partial "openbao-1: phase=Pending ready=false"
}

@test "app:openbao-unseal: unseal skips unsealed pod and stops once threshold met" {
  local count_file="${BATS_TEST_TMPDIR}/unseal_calls"
  local log_file="${BATS_TEST_TMPDIR}/unseal_keys"
  echo 0 > "${count_file}"
  mkdir -p "$(dirname "${TEST_KEY_FILE}")"
  touch "${TEST_KEY_FILE}"
  export COUNT_FILE="${count_file}"
  export LOG_FILE="${log_file}"

  _stub age 'printf "key-1\nkey-2\nkey-3\n"'
  _stub kubectl '
if [[ "$*" == *"get pods"* ]]; then
  cat <<JSON
{
  "items": [
    {
      "metadata": {"name": "openbao-0"},
      "status": {"phase": "Running", "conditions": [{"type": "Ready", "status": "True"}]}
    },
    {
      "metadata": {"name": "openbao-1"},
      "status": {"phase": "Running", "conditions": [{"type": "Ready", "status": "False"}]}
    }
  ]
}
JSON
elif [[ "$*" == *"exec openbao-0"* && "$*" == *"bao status"* ]]; then
  echo "{\"sealed\":false,\"initialized\":true,\"progress\":0,\"t\":2,\"ha_enabled\":true,\"is_self\":true}"
  exit 0
elif [[ "$*" == *"exec openbao-1"* && "$*" == *"bao status"* ]]; then
  echo "{\"sealed\":true,\"initialized\":true,\"progress\":0,\"t\":2,\"ha_enabled\":true,\"is_self\":true}"
  echo "command terminated with exit code 2" >&2
  exit 2
elif [[ "$*" == *"exec -i openbao-1"* && "$*" == *"bao operator unseal"* ]]; then
  key="$(cat)"
  printf "%s\n" "$key" >> "${LOG_FILE}"
  c=$(( $(cat "${COUNT_FILE}") + 1 ))
  echo "$c" > "${COUNT_FILE}"
  if (( c >= 2 )); then
    echo "{\"sealed\":false,\"progress\":0,\"t\":2}"
  else
    echo "{\"sealed\":true,\"progress\":${c},\"t\":2}"
  fi
elif [[ "$*" == *"config get-contexts"* ]]; then
  exit 1
fi
'

  run "${MISE_TASKS_DIR}/app/openbao-unseal" -c cl02tl -i "${TEST_ID_FILE}" -f "${TEST_KEY_FILE}" unseal
  assert_success
  assert_output --partial "openbao-0 is already unsealed"
  assert_output --partial "openbao-1 progress: 1/2"
  assert_output --partial "openbao-1 unsealed (threshold 2/2)"
  assert_equal "$(cat "${count_file}")" "2"
  assert_equal "$(cat "${log_file}")" $'key-1\nkey-2'
}

@test "app:openbao-unseal: unseal fails when pod is not Running" {
  mkdir -p "$(dirname "${TEST_KEY_FILE}")"
  touch "${TEST_KEY_FILE}"
  _stub age 'printf "key-1\n"'
  _stub kubectl '
if [[ "$*" == *"get pods"* ]]; then
  echo "{\"items\":[{\"metadata\":{\"name\":\"openbao-0\"},\"status\":{\"phase\":\"Pending\",\"conditions\":[]}}]}"
elif [[ "$*" == *"config get-contexts"* ]]; then
  exit 1
fi
'

  run "${MISE_TASKS_DIR}/app/openbao-unseal" -c cl02tl -i "${TEST_ID_FILE}" -f "${TEST_KEY_FILE}" unseal
  assert_failure
  assert_output --partial "openbao-0: ERROR is not Running (phase=Pending)"
}
