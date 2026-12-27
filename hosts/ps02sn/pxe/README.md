# `ps02sn` PXE Boot Stack (`dnsmasq` + Caddy HTTP)

Out-of-band PXE install and recovery stack on `ps02sn` (`10.232.1.61`), serving TFTP (`UDP/69`) + proxyDHCP
(`UDP/67,4011`) via `dnsmasq` and static HTTP (`TCP/8080`) via Caddy for both `cl01tl` (`amd64` Intel NUCs) and `cl02tl`
(`arm64` Raspberry Pi 4).

No secrets or machine configs are stored on `ps02sn`. Nodes with blank or wiped disks PXE boot Talos into **maintenance
mode**, and machine configs are pushed manually from `talos-config` via `talosctl apply-config --insecure`.

## Prerequisites on `ps02sn`

1. **Disable Synology's built-in TFTP service** (**Control Panel -> File Services -> TFTP**) so `pxe-dnsmasq` can bind
   `UDP/69`.
2. **Create data directories** on `/volume1/docker/pxe/` (or migrate from `/volume1/docker/matchbox/`):

```sh
mkdir -p /volume1/docker/pxe/tftpboot \
         /volume1/docker/pxe/www/talos/v1.14.6/amd64 \
         /volume1/docker/pxe/www/talos/v1.14.6/arm64
```

## TFTP Boot Files (`/volume1/docker/pxe/tftpboot/`)

- **`cl02tl` (`arm64` Raspberry Pi 4):** U-Boot (`u-boot.bin`, automatically extracted by `pxe-sync` from Debian
  `u-boot-rpi` `2025.01-3+deb13u1` `rpi_4/u-boot.bin` with `pxefile_addr_r`/`fdt_addr_r`/`ramdisk_addr_r` patched to
  `0x05500000`/`0x05600000`/`0x05700000`) + `pxelinux.cfg/default` booting the uncompressed ARM64 `Image` +
  `initramfs.xz` via `booti` in non-UEFI Device Tree mode. `start4.elf`, `fixup4.dat`, `bcm2711-rpi-4-b.dtb`,
  `config.txt`, `pxelinux.cfg/default`, and `talos/{Image,initramfs.xz}` are all synced automatically by `pxe-sync`
  (`sync.py`). U-Boot bypasses `start4.elf`'s 91.7 MiB TFTP cap (16-bit block counter without wraparound), and non-UEFI
  boot ensures Talos installs **GRUB** instead of `sd-boot` (required for in-place `talosctl upgrade` on SBCs). Legacy
  `RPI_EFI.fd`, `ipxe-arm64.efi`, `cmdline.txt`, and `talos/vmlinuz` are removed automatically.

- **`cl01tl` (`amd64` Intel NUC):** Place `ipxe.efi` in `/volume1/docker/pxe/tftpboot/`. `dnsmasq` proxyDHCP serves
  `ipxe.efi` to UEFI PXE clients on Tanuki (`10.232.0.0/22`) and chains iPXE to `http://10.232.1.61:8080/boot.ipxe`.

## Talos PXE Assets (`/volume1/docker/pxe/www/talos/<version>/<arch>/`)

The `pxe-sync` service in `compose.yaml` automatically resolves the schematic IDs from `schematics/amd64.yaml` and
`schematics/arm64.yaml` against [Image Factory](https://factory.talos.dev) and downloads `vmlinuz` and `initramfs.xz`
for the `talos_version` pinned in `boot.ipxe` whenever Komodo deploys the stack (keeping the single most recent previous
version for rollback).

Ensure `/volume1/docker/pxe/www/talos` and `/volume1/docker/pxe/tftpboot` on `ps02sn` are writable by UID `100`
(`curl_user` inside `curlimages/curl`), e.g.:

```sh
sudo chown -R 100:100 /volume1/docker/pxe/www/talos /volume1/docker/pxe/tftpboot
```

## One-Time Boot Order Setup

- **Raspberry Pi 4 (`cl02tl`):** Set `BOOT_ORDER=0xf21` and `TFTP_PREFIX=0` via `sudo rpi-eeprom-config --edit` (SD card
  first, network second).
- **Intel NUC (`cl01tl`):** Set BIOS boot order to internal NVMe first, UEFI IPv4 PXE second.
