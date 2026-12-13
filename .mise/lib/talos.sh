# shellcheck shell=bash
# Shared Talos multi-cluster helpers, SOPS/dummy-secret resolution, and context-pinned wrappers.
# Sourced by Talos mise tasks; do not execute directly.

_TALOS_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd -P)"
REPO_ROOT="${REPO_ROOT:-${MISE_PROJECT_ROOT:-$(git -C "$_TALOS_LIB_DIR" rev-parse --show-toplevel 2>/dev/null || (cd -- "$_TALOS_LIB_DIR/../.." &>/dev/null && pwd -P))}}"
TALOS_SHARED_DIR="${REPO_ROOT}/talos"
TALOS_PATCHES_DIR="${TALOS_SHARED_DIR}/patches"
TALOS_SCHEMATICS_DIR="${TALOS_SHARED_DIR}/schematics"
export TALOS_SHARED_DIR TALOS_PATCHES_DIR TALOS_SCHEMATICS_DIR

talos_list_clusters() {
  local manifest
  local clusters=()
  for manifest in "${REPO_ROOT}"/clusters/*/talos/cluster.yaml; do
    [ -f "$manifest" ] || continue
    clusters+=("$(basename "$(dirname "$(dirname "$manifest")")")")
  done
  if [ ${#clusters[@]} -gt 0 ]; then
    printf '%s\n' "${clusters[@]}" | sort
  fi
}

talos_require_cluster() {
  local requested="${1:-${TALOS_CLUSTER:-}}"
  if [ -z "$requested" ]; then
    echo "Error: TALOS_CLUSTER (or --cluster) is required; refusing to default to a cluster." >&2
    return 1
  fi

  local cluster_dir="${REPO_ROOT}/clusters/${requested}/talos"
  local inventory="${cluster_dir}/cluster.yaml"
  if [ ! -f "$inventory" ]; then
    echo "Error: Talos cluster manifest not found at ${inventory}" >&2
    return 1
  fi

  TALOS_CLUSTER="$requested"
  TALOS_CLUSTER_DIR="$cluster_dir"
  TALOS_INVENTORY="$inventory"
  TALOS_GEN_DIR="${cluster_dir}/generated"

  CLUSTER_NAME="$(yq -r '.cluster.name // ""' "$inventory")"
  CLUSTER_ENDPOINT="$(yq -r '.cluster.endpoint // ""' "$inventory")"
  TALOS_VERSION="$(yq -r '.cluster.talos_version // ""' "$inventory")"
  KUBERNETES_VERSION="$(yq -r '.cluster.kubernetes_version // ""' "$inventory")"
  TALOS_CONTEXT="$(yq -r '.cluster.talos_context // ""' "$inventory")"
  KUBE_CONTEXT="$(yq -r '.cluster.kube_context // ""' "$inventory")"

  export TALOS_CLUSTER TALOS_CLUSTER_DIR TALOS_INVENTORY TALOS_GEN_DIR
  export CLUSTER_NAME CLUSTER_ENDPOINT TALOS_VERSION KUBERNETES_VERSION TALOS_CONTEXT KUBE_CONTEXT
}

talosctl() {
  local subcmd="${1:-}"
  case "$subcmd" in
    gen | validate | completion | version | "")
      command talosctl "$@"
      ;;
    *)
      if [ -n "${TALOS_CONTEXT:-}" ]; then
        command talosctl --context "${TALOS_CONTEXT}" "$@"
      else
        command talosctl "$@"
      fi
      ;;
  esac
}

kubectl() {
  if [ -n "${KUBE_CONTEXT:-}" ]; then
    command kubectl --context "${KUBE_CONTEXT}" "$@"
  else
    command kubectl "$@"
  fi
}

talos_resolve_secrets() {
  local output_file="$1"
  local dummy_mode="${2:-${TALOS_DUMMY_SECRETS:-false}}"

  if [ "$dummy_mode" = "true" ]; then
    command talosctl gen secrets -o "$output_file" >/dev/null
    chmod 600 "$output_file"
    return 0
  fi

  local encrypted_secrets="${TALOS_CLUSTER_DIR}/secrets.sops.yaml"
  if [ ! -f "$encrypted_secrets" ]; then
    echo "Error: Encrypted Talos secrets not found at ${encrypted_secrets}" >&2
    return 1
  fi

  sops -d "$encrypted_secrets" >"$output_file"
  chmod 600 "$output_file"
}

talos_resolve_patch() {
  local patch_spec="$1"
  local candidate

  if [[ "$patch_spec" == @cluster/* ]]; then
    local name="${patch_spec#@cluster/}"
    for candidate in \
      "${TALOS_CLUSTER_DIR}/patches/${name}.yaml" \
      "${TALOS_CLUSTER_DIR}/patches/${name}.sops.yaml"; do
      if [ -f "$candidate" ]; then
        printf '%s\n' "$candidate"
        return 0
      fi
    done
  else
    for candidate in \
      "${TALOS_PATCHES_DIR}/${patch_spec}.yaml" \
      "${TALOS_PATCHES_DIR}/${patch_spec}.sops.yaml"; do
      if [ -f "$candidate" ]; then
        printf '%s\n' "$candidate"
        return 0
      fi
    done
  fi

  echo "Error: Talos patch '${patch_spec}' not found." >&2
  return 1
}

talos_gen_config() {
  local profile="$1"
  local out_dir="$2"
  local dummy_mode="${3:-${TALOS_DUMMY_SECRETS:-false}}"

  local profile_type
  profile_type="$(yq -r ".profiles[\"${profile}\"].type // \"\"" "$TALOS_INVENTORY")"
  if [ -z "$profile_type" ]; then
    echo "Error: Profile '${profile}' not found or missing 'type' in ${TALOS_INVENTORY}" >&2
    return 1
  fi

  mkdir -p "$out_dir"

  local tmp_dir
  tmp_dir="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf '${tmp_dir}'" RETURN

  local secrets_file="${tmp_dir}/secrets.yaml"
  talos_resolve_secrets "$secrets_file" "$dummy_mode"

  local patch_args=()
  local patch_spec patch_path
  local patch_idx=0
  while IFS= read -r patch_spec; do
    [ -n "$patch_spec" ] || continue
    patch_path="$(talos_resolve_patch "$patch_spec")"
    if [[ "$patch_path" == *.sops.yaml ]] || [[ "$patch_path" == *.sops.yml ]]; then
      if [ "$dummy_mode" = "true" ]; then
        continue
      fi
      local dec_patch="${tmp_dir}/patch-${patch_idx}.yaml"
      sops -d "$patch_path" >"$dec_patch"
      chmod 600 "$dec_patch"
      patch_args+=(--config-patch "@${dec_patch}")
      patch_idx=$((patch_idx + 1))
    else
      patch_args+=(--config-patch "@${patch_path}")
    fi
  done < <(yq -r ".profiles[\"${profile}\"].patches[]? // \"\"" "$TALOS_INVENTORY")

  local gen_args=(
    "${CLUSTER_NAME}"
    "${CLUSTER_ENDPOINT}"
    --with-secrets "$secrets_file"
    --output-types "$profile_type"
    --output "${out_dir}/${profile}.yaml"
    --force
  )
  if [ -n "${TALOS_VERSION:-}" ]; then
    gen_args+=(--talos-version "$TALOS_VERSION")
  fi
  if [ -n "${KUBERNETES_VERSION:-}" ]; then
    gen_args+=(--kubernetes-version "$KUBERNETES_VERSION")
  fi

  command talosctl gen config "${gen_args[@]}" "${patch_args[@]}" >/dev/null
}
