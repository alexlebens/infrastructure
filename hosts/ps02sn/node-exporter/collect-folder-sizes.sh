#!/usr/bin/env bash
set -euo pipefail

TEXTFILE_DIR="${TEXTFILE_DIR:-/volume1/docker/node-exporter/textfile}"
LOCK_DIR="${LOCK_DIR:-/tmp/collect-folder-sizes.lock}"
OUT_FILE="${TEXTFILE_DIR}/folder_sizes.prom"
TMP_FILE="${OUT_FILE}.$$"

TOP_LEVEL_DIRS=(
  "/volume1/Data"
  "/volume1/docker"
  "/volume1/Garage"
  "/volume1/TimeMachine"
)

SUBFOLDER_PARENTS=(
  "/volume1/Share"
  "/volume1/Storage"
)

cleanup() {
  rm -f "$TMP_FILE"
  rmdir "$LOCK_DIR" 2>/dev/null || true
}

if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  exit 0
fi
trap cleanup EXIT

mkdir -p "$TEXTFILE_DIR"

run_du() {
  if command -v ionice >/dev/null 2>&1; then
    ionice -c 3 nice -n 19 du "$@"
  else
    nice -n 19 du "$@"
  fi
}

escape_label() {
  local val="$1"
  val="${val//\\/\\\\}"
  val="${val//\"/\\\"}"
  printf '%s' "$val"
}

sizes_out=""
durations_out=""

for dir in "${TOP_LEVEL_DIRS[@]}"; do
  if [[ ! -d "$dir" ]]; then
    continue
  fi

  start_ts="$(date +%s)"
  du_line="$(run_du -s -B 1 --exclude='#snapshot' "$dir" 2>/dev/null || true)"
  end_ts="$(date +%s)"
  duration="$((end_ts - start_ts))"

  if [[ -n "$du_line" ]]; then
    IFS=$'\t' read -r bytes path <<< "$du_line"
    if [[ -n "$bytes" && -n "$path" ]]; then
      esc_path="$(escape_label "$path")"
      esc_name="$(escape_label "$(basename "$path")")"
      sizes_out+="node_directory_size_bytes{path=\"${esc_path}\",name=\"${esc_name}\",parent=\"/volume1\",depth=\"top\"} ${bytes}"$'\n'
    fi
  fi

  esc_target="$(escape_label "$dir")"
  durations_out+="node_directory_size_scan_duration_seconds{target=\"${esc_target}\"} ${duration}"$'\n'
done

for parent in "${SUBFOLDER_PARENTS[@]}"; do
  if [[ ! -d "$parent" ]]; then
    continue
  fi

  start_ts="$(date +%s)"
  du_output="$(run_du -d 1 -B 1 --exclude='#snapshot' "$parent" 2>/dev/null || true)"
  end_ts="$(date +%s)"
  duration="$((end_ts - start_ts))"

  if [[ -n "$du_output" ]]; then
    while IFS=$'\t' read -r bytes path; do
      if [[ -z "$bytes" || -z "$path" ]]; then
        continue
      fi

      esc_path="$(escape_label "$path")"
      esc_name="$(escape_label "$(basename "$path")")"
      if [[ "$path" == "$parent" ]]; then
        sizes_out+="node_directory_size_bytes{path=\"${esc_path}\",name=\"${esc_name}\",parent=\"/volume1\",depth=\"top\"} ${bytes}"$'\n'
      else
        esc_parent="$(escape_label "$parent")"
        sizes_out+="node_directory_size_bytes{path=\"${esc_path}\",name=\"${esc_name}\",parent=\"${esc_parent}\",depth=\"subfolder\"} ${bytes}"$'\n'
      fi
    done <<< "$du_output"
  fi

  esc_target="$(escape_label "$parent")"
  durations_out+="node_directory_size_scan_duration_seconds{target=\"${esc_target}\"} ${duration}"$'\n'
done

last_run_ts="$(date +%s)"

{
  printf '# HELP node_directory_size_bytes Apparent disk usage of monitored directories in bytes.\n'
  printf '# TYPE node_directory_size_bytes gauge\n'
  printf '%s' "$sizes_out"
  printf '# HELP node_directory_size_scan_duration_seconds Duration of the directory size scan in seconds.\n'
  printf '# TYPE node_directory_size_scan_duration_seconds gauge\n'
  printf '%s' "$durations_out"
  printf '# HELP node_directory_size_last_run_timestamp_seconds Unix timestamp of the last completed directory size scan.\n'
  printf '# TYPE node_directory_size_last_run_timestamp_seconds gauge\n'
  printf 'node_directory_size_last_run_timestamp_seconds %s\n' "$last_run_ts"
} > "$TMP_FILE"

chmod 644 "$TMP_FILE"
mv "$TMP_FILE" "$OUT_FILE"
