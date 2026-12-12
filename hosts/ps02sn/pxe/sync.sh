#!/bin/sh
set -eu

trap 'exit 0' TERM INT

sync_once() {
  VERSION=$(sed -n 's/^set talos_version //p' /config/boot.ipxe | head -n 1 | tr -d '\r')
  if [ -z "${VERSION}" ]; then
    echo "ERROR: could not parse talos_version from /config/boot.ipxe" >&2
    return 1
  fi

  echo ">> Syncing Talos PXE assets for ${VERSION}"

  for ARCH in amd64 arm64; do
    SCHEMATIC_FILE="/schematics/${ARCH}.yaml"
    if ! RESP=$(curl -fsSL -X POST --data-binary "@${SCHEMATIC_FILE}" "https://factory.talos.dev/schematics"); then
      echo "ERROR: failed to query Image Factory for ${ARCH}" >&2
      return 1
    fi
    SCHEMATIC_ID=$(printf '%s\n' "${RESP}" | sed -n 's/.*"id":"\([0-9a-f]*\)".*/\1/p')
    if [ -z "${SCHEMATIC_ID}" ]; then
      echo "ERROR: failed to resolve schematic ID for ${ARCH} from: ${RESP}" >&2
      return 1
    fi

    TARGET_DIR="/talos/${VERSION}/${ARCH}"
    mkdir -p "${TARGET_DIR}"

    if [ -s "${TARGET_DIR}/vmlinuz" ] && [ -s "${TARGET_DIR}/initramfs.xz" ] && \
       [ -f "${TARGET_DIR}/.schematic" ] && [ "$(cat "${TARGET_DIR}/.schematic")" = "${SCHEMATIC_ID}" ]; then
      echo ">> ${VERSION}/${ARCH} (${SCHEMATIC_ID}) already synced"
      continue
    fi

    echo ">> Downloading ${VERSION}/${ARCH} (schematic ${SCHEMATIC_ID}) ..."
    if ! curl -fL --retry 3 --retry-delay 2 \
      "https://factory.talos.dev/image/${SCHEMATIC_ID}/${VERSION}/kernel-${ARCH}" \
      -o "${TARGET_DIR}/vmlinuz.tmp" || \
       ! curl -fL --retry 3 --retry-delay 2 \
      "https://factory.talos.dev/image/${SCHEMATIC_ID}/${VERSION}/initramfs-${ARCH}.xz" \
      -o "${TARGET_DIR}/initramfs.xz.tmp"; then
      echo "ERROR: failed to download assets for ${VERSION}/${ARCH}" >&2
      rm -f "${TARGET_DIR}/vmlinuz.tmp" "${TARGET_DIR}/initramfs.xz.tmp"
      return 1
    fi

    if [ ! -s "${TARGET_DIR}/vmlinuz.tmp" ] || [ ! -s "${TARGET_DIR}/initramfs.xz.tmp" ]; then
      echo "ERROR: downloaded asset for ${VERSION}/${ARCH} is empty" >&2
      rm -f "${TARGET_DIR}/vmlinuz.tmp" "${TARGET_DIR}/initramfs.xz.tmp"
      return 1
    fi

    mv -f "${TARGET_DIR}/vmlinuz.tmp" "${TARGET_DIR}/vmlinuz"
    mv -f "${TARGET_DIR}/initramfs.xz.tmp" "${TARGET_DIR}/initramfs.xz"
    printf '%s\n' "${SCHEMATIC_ID}" > "${TARGET_DIR}/.schematic"
    echo ">> Synced ${VERSION}/${ARCH}"
  done

  # Keep current version plus the single most recent previous version for rollback
  PREV_VERSION=$(
    find /talos -mindepth 1 -maxdepth 1 -type d -name 'v*' -exec basename {} \; \
      | grep -vxF "${VERSION}" \
      | sort -V \
      | tail -n 1 || true
  )

  for DIR in /talos/v*; do
    [ -d "${DIR}" ] || continue
    BASE=$(basename "${DIR}")
    if [ "${BASE}" != "${VERSION}" ] && [ "${BASE}" != "${PREV_VERSION}" ]; then
      echo ">> Pruning old Talos PXE version ${BASE}"
      rm -rf "${DIR}"
    fi
  done
}

while true; do
  sync_once || echo "WARN: sync failed, will retry in ${SYNC_INTERVAL:-604800}s" >&2
  sleep "${SYNC_INTERVAL:-604800}" &
  wait $!
done
