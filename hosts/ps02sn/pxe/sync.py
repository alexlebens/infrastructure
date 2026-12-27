#!/usr/bin/env python3
"""Sync Talos Image Factory PXE assets and RPi 4 U-Boot TFTP files."""

from __future__ import annotations

import io
import json
import lzma
import os
import re
import shutil
import signal
import struct
import sys
import tarfile
import time
import urllib.request
from pathlib import Path

import compression.zstd as zstd

BOOT_IPXE = Path("/config/boot.ipxe")
SCHEMATICS_DIR = Path("/schematics")
TALOS_DIR = Path("/talos")
RPI_DIR = Path("/rpi")
TFTPBOOT_DIR = Path("/tftpboot")

IMAGE_FACTORY_URL = "https://factory.talos.dev"
RPI_FW_BASE_URL = "https://raw.githubusercontent.com/raspberrypi/firmware/stable/boot"
RPI_FW_FILES = ("start4.elf", "fixup4.dat", "bcm2711-rpi-4-b.dtb")
UBOOT_DEB_URL = (
    "https://deb.debian.org/debian/pool/main/u/u-boot/u-boot-rpi_2025.01-3+deb13u1_arm64.deb"
)
UBOOT_VERSION = "2025.01-3+deb13u1-patched"
UBOOT_MEMBER = "./usr/lib/u-boot/rpi_4/u-boot.bin"
UBOOT_ENV_PATCHES = (
    (b"pxefile_addr_r=0x02500000", b"pxefile_addr_r=0x05500000"),
    (b"fdt_addr_r=0x02600000", b"fdt_addr_r=0x05600000"),
    (b"ramdisk_addr_r=0x02700000", b"ramdisk_addr_r=0x05700000"),
)
ARCHES = ("amd64", "arm64")

_stop = False


def _handle_stop(_signum: int, _frame: object) -> None:
    global _stop
    _stop = True


def _atomic_copy(src: Path, dst: Path) -> None:
    tmp = dst.with_name(f"{dst.name}.tmp")
    shutil.copyfile(src, tmp)
    tmp.replace(dst)


def _download_atomic(url: str, dst: Path, retries: int = 3, delay: float = 2.0) -> None:
    tmp = dst.with_name(f"{dst.name}.tmp")
    last_err: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            with urllib.request.urlopen(url, timeout=120) as resp, tmp.open("wb") as out:
                shutil.copyfileobj(resp, out)
            if tmp.stat().st_size == 0:
                raise RuntimeError(f"downloaded asset is empty: {url}")
            tmp.replace(dst)
            return
        except Exception as err:
            last_err = err
            tmp.unlink(missing_ok=True)
            if attempt < retries:
                time.sleep(delay)
    raise RuntimeError(f"failed to download {url}: {last_err}")


def _parse_talos_version() -> str:
    text = BOOT_IPXE.read_text(encoding="utf-8")
    for line in text.splitlines():
        line = line.rstrip("\r")
        if line.startswith("set talos_version "):
            return line.split(" ", 2)[2].strip()
    raise RuntimeError(f"could not parse talos_version from {BOOT_IPXE}")


def _resolve_schematic_id(arch: str) -> str:
    schematic_path = SCHEMATICS_DIR / f"{arch}.yaml"
    body = schematic_path.read_bytes()
    req = urllib.request.Request(
        f"{IMAGE_FACTORY_URL}/schematics",
        data=body,
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    schematic_id = data.get("id", "")
    if not isinstance(schematic_id, str) or not re.fullmatch(r"[0-9a-f]+", schematic_id):
        raise RuntimeError(f"failed to resolve schematic ID for {arch}: {data}")
    return schematic_id


def _extract_arm64_image(zboot_path: Path, dst: Path) -> None:
    """Extract raw uncompressed ARM64 Image from EFI zboot (MZ..zimg..zstd) kernel."""
    data = zboot_path.read_bytes()
    if len(data) < 16:
        raise RuntimeError(f"kernel too small: {zboot_path}")
    magic, zimg, offset, size = struct.unpack("<2s2x4sII", data[:16])
    if magic != b"MZ" or zimg != b"zimg":
        raise RuntimeError(f"unexpected ARM64 kernel header: magic={magic!r} zimg={zimg!r}")
    payload = data[offset : offset + size]
    image = zstd.decompress(payload)
    if len(image) < 0x40 or image[0x38:0x3C] != b"ARMd":
        raise RuntimeError("decompressed kernel does not have ARMd magic at offset 0x38")
    tmp = dst.with_name(f"{dst.name}.tmp")
    tmp.write_bytes(image)
    tmp.replace(dst)


def _extract_deb_member(deb_bytes: bytes, member_name: str) -> bytes:
    """Extract a file from a Debian .deb (ar + data.tar.xz) archive using stdlib."""
    if not deb_bytes.startswith(b"!<arch>\n"):
        raise RuntimeError("downloaded file is not a valid ar/.deb archive")
    pos = 8
    while pos + 60 <= len(deb_bytes):
        header = deb_bytes[pos : pos + 60]
        name = header[0:16].decode("ascii").strip().rstrip("/")
        size = int(header[48:58].decode("ascii").strip())
        pos += 60
        payload = deb_bytes[pos : pos + size]
        pos += size + (size % 2)
        if name == "data.tar.xz":
            with lzma.open(io.BytesIO(payload)) as xz_file, tarfile.open(fileobj=xz_file) as tf:
                extracted = tf.extractfile(member_name)
                if extracted is None:
                    raise RuntimeError(f"missing {member_name} in {name}")
                return extracted.read()
    raise RuntimeError("data.tar.xz not found in .deb archive")


def _sync_uboot() -> None:
    dst = TFTPBOOT_DIR / "u-boot.bin"
    version_file = TFTPBOOT_DIR / ".uboot-version"
    if (
        dst.is_file()
        and dst.stat().st_size > 0
        and version_file.is_file()
        and version_file.read_text(encoding="utf-8").strip() == UBOOT_VERSION
    ):
        return

    print(f">> Downloading and patching RPi 4 U-Boot ({UBOOT_VERSION}) ...")
    with urllib.request.urlopen(UBOOT_DEB_URL, timeout=120) as resp:
        deb_bytes = resp.read()
    uboot = _extract_deb_member(deb_bytes, UBOOT_MEMBER)
    for old, new in UBOOT_ENV_PATCHES:
        count = uboot.count(old)
        if count != 1:
            raise RuntimeError(f"expected 1 occurrence of {old!r} in u-boot.bin, found {count}")
        uboot = uboot.replace(old, new, 1)

    tmp = dst.with_name("u-boot.bin.tmp")
    tmp.write_bytes(uboot)
    tmp.replace(dst)
    ver_tmp = version_file.with_name(".uboot-version.tmp")
    ver_tmp.write_text(f"{UBOOT_VERSION}\n", encoding="utf-8")
    ver_tmp.replace(version_file)
    print(f">> Synced RPi 4 U-Boot ({UBOOT_VERSION})")


def _sync_rpi_tftp(version: str, arm64_schematic_id: str) -> None:
    if not TFTPBOOT_DIR.is_dir() or not RPI_DIR.is_dir():
        return

    talos_tftp = TFTPBOOT_DIR / "talos"
    pxelinux_dir = TFTPBOOT_DIR / "pxelinux.cfg"
    talos_tftp.mkdir(parents=True, exist_ok=True)
    pxelinux_dir.mkdir(parents=True, exist_ok=True)

    _atomic_copy(RPI_DIR / "config.txt", TFTPBOOT_DIR / "config.txt")
    _atomic_copy(RPI_DIR / "pxelinux.cfg", pxelinux_dir / "default")
    _sync_uboot()

    for fw in RPI_FW_FILES:
        dst = TFTPBOOT_DIR / fw
        if not dst.is_file() or dst.stat().st_size == 0:
            print(f">> Downloading RPi 4 firmware {fw} ...")
            _download_atomic(f"{RPI_FW_BASE_URL}/{fw}", dst)

    # Remove legacy EDK2 / direct-kernel / EFI iPXE TFTP files so RPi 4 always boots
    # via U-Boot in non-UEFI Device Tree mode (ensuring Talos installs GRUB instead of sd-boot).
    for legacy in (
        TFTPBOOT_DIR / "RPI_EFI.fd",
        TFTPBOOT_DIR / "ipxe-arm64.efi",
        TFTPBOOT_DIR / "cmdline.txt",
        talos_tftp / "vmlinuz",
    ):
        legacy.unlink(missing_ok=True)

    desired = f"{version}:{arm64_schematic_id}"
    version_file = talos_tftp / ".version"
    image_dst = talos_tftp / "Image"
    initrd_dst = talos_tftp / "initramfs.xz"
    if (
        image_dst.is_file()
        and image_dst.stat().st_size > 0
        and initrd_dst.is_file()
        and initrd_dst.stat().st_size > 0
        and version_file.is_file()
        and version_file.read_text(encoding="utf-8").strip() == desired
    ):
        print(f">> RPi 4 TFTP assets ({desired}) already synced")
        return

    print(f">> Syncing RPi 4 TFTP assets ({desired}) ...")
    arm64_src = TALOS_DIR / version / "arm64"
    _extract_arm64_image(arm64_src / "vmlinuz", image_dst)
    _atomic_copy(arm64_src / "initramfs.xz", initrd_dst)
    version_tmp = version_file.with_name(".version.tmp")
    version_tmp.write_text(f"{desired}\n", encoding="utf-8")
    version_tmp.replace(version_file)
    print(f">> Synced RPi 4 TFTP assets ({desired})")


def _prune_old_versions(current_version: str) -> None:
    def _ver_key(name: str) -> tuple[int, ...]:
        parts = re.findall(r"\d+", name)
        return tuple(int(p) for p in parts)

    versions = [
        p.name
        for p in TALOS_DIR.iterdir()
        if p.is_dir() and p.name.startswith("v") and p.name != current_version
    ]
    prev_version = max(versions, key=_ver_key) if versions else None

    for name in versions:
        if name != prev_version:
            print(f">> Pruning old Talos PXE version {name}")
            shutil.rmtree(TALOS_DIR / name)


def sync_once() -> None:
    version = _parse_talos_version()
    print(f">> Syncing Talos PXE assets for {version}")

    arm64_schematic_id = ""
    for arch in ARCHES:
        schematic_id = _resolve_schematic_id(arch)
        if arch == "arm64":
            arm64_schematic_id = schematic_id

        target_dir = TALOS_DIR / version / arch
        target_dir.mkdir(parents=True, exist_ok=True)
        vmlinuz = target_dir / "vmlinuz"
        initramfs = target_dir / "initramfs.xz"
        schematic_file = target_dir / ".schematic"

        if (
            vmlinuz.is_file()
            and vmlinuz.stat().st_size > 0
            and initramfs.is_file()
            and initramfs.stat().st_size > 0
            and schematic_file.is_file()
            and schematic_file.read_text(encoding="utf-8").strip() == schematic_id
        ):
            print(f">> {version}/{arch} ({schematic_id}) already synced")
            continue

        print(f">> Downloading {version}/{arch} (schematic {schematic_id}) ...")
        _download_atomic(
            f"{IMAGE_FACTORY_URL}/image/{schematic_id}/{version}/kernel-{arch}", vmlinuz
        )
        _download_atomic(
            f"{IMAGE_FACTORY_URL}/image/{schematic_id}/{version}/initramfs-{arch}.xz",
            initramfs,
        )
        schematic_tmp = schematic_file.with_name(".schematic.tmp")
        schematic_tmp.write_text(f"{schematic_id}\n", encoding="utf-8")
        schematic_tmp.replace(schematic_file)
        print(f">> Synced {version}/{arch}")

    if arm64_schematic_id:
        _sync_rpi_tftp(version, arm64_schematic_id)

    _prune_old_versions(version)


def main() -> int:
    signal.signal(signal.SIGTERM, _handle_stop)
    signal.signal(signal.SIGINT, _handle_stop)
    interval = int(os.environ.get("SYNC_INTERVAL", "604800"))

    while not _stop:
        try:
            sync_once()
        except Exception as err:
            print(f"WARN: sync failed, will retry in {interval}s: {err}", file=sys.stderr)
        deadline = time.monotonic() + interval
        while not _stop and time.monotonic() < deadline:
            time.sleep(min(1.0, max(0.0, deadline - time.monotonic())))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
