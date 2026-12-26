#!/bin/sh
set -eu

trap 'exit 0' TERM INT

sync_rpi_tftp() {
  VERSION="$1"
  ARM64_SCHEMATIC_ID="$2"

  if [ ! -d /tftpboot ] || [ ! -d /rpi ]; then
    return 0
  fi

  mkdir -p /tftpboot/talos

  for CFG in config.txt cmdline.txt; do
    cp -f "/rpi/${CFG}" "/tftpboot/${CFG}.tmp"
    mv -f "/tftpboot/${CFG}.tmp" "/tftpboot/${CFG}"
  done

  for FW in start4.elf fixup4.dat bcm2711-rpi-4-b.dtb; do
    if [ ! -s "/tftpboot/${FW}" ]; then
      echo ">> Downloading RPi 4 firmware ${FW} ..."
      if ! curl -fL --retry 3 --retry-delay 2 \
        "https://raw.githubusercontent.com/raspberrypi/firmware/stable/boot/${FW}" \
        -o "/tftpboot/${FW}.tmp"; then
        echo "ERROR: failed to download RPi 4 firmware ${FW}" >&2
        rm -f "/tftpboot/${FW}.tmp"
        return 1
      fi
      mv -f "/tftpboot/${FW}.tmp" "/tftpboot/${FW}"
    fi
  done

  # Remove legacy EDK2 firmware so RPi 4 always boots in native Device Tree mode
  # (ensuring Talos installs GRUB instead of sd-boot).
  rm -f /tftpboot/RPI_EFI.fd

  DESIRED="${VERSION}:${ARM64_SCHEMATIC_ID}"
  if [ -s /tftpboot/talos/vmlinuz ] && [ -s /tftpboot/talos/initramfs.xz ] && \
     [ -f /tftpboot/talos/.version ] && [ "$(cat /tftpboot/talos/.version)" = "${DESIRED}" ]; then
    echo ">> RPi 4 TFTP assets (${DESIRED}) already synced"
    return 0
  fi

  echo ">> Syncing RPi 4 TFTP assets (${DESIRED}) ..."
  cp -f "/talos/${VERSION}/arm64/vmlinuz" /tftpboot/talos/vmlinuz.tmp
  cp -f "/talos/${VERSION}/arm64/initramfs.xz" /tftpboot/talos/initramfs.xz.tmp
  mv -f /tftpboot/talos/vmlinuz.tmp /tftpboot/talos/vmlinuz
  mv -f /tftpboot/talos/initramfs.xz.tmp /tftpboot/talos/initramfs.xz
  printf '%s\n' "${DESIRED}" > /tftpboot/talos/.version
  echo ">> Synced RPi 4 TFTP assets (${DESIRED})"
}

sync_once() {
  VERSION=$(sed -n 's/^set talos_version //p' /config/boot.ipxe | head -n 1 | tr -d '\r')
  if [ -z "${VERSION}" ]; then
    echo "ERROR: could not parse talos_version from /config/boot.ipxe" >&2
    return 1
  fi

  echo ">> Syncing Talos PXE assets for ${VERSION}"

  ARM64_SCHEMATIC_ID=""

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

    if [ "${ARCH}" = "arm64" ]; then
      ARM64_SCHEMATIC_ID="${SCHEMATIC_ID}"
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

  if [ -n "${ARM64_SCHEMATIC_ID}" ]; then
    sync_rpi_tftp "${VERSION}" "${ARM64_SCHEMATIC_ID}"
  fi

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
