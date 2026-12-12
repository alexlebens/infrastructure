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

- **`cl02tl` (`arm64` Raspberry Pi 4):** Pi 4 EDK2 UEFI firmware (`start4.elf`, `fixup4.dat`, `RPI_EFI.fd`, `config.txt`
  from `pftf/RPi4`), ARM64 iPXE (`snponly.efi` saved as `ipxe-arm64.efi`), and static `autoexec.ipxe` chaining to Caddy:

```ipxe
#!ipxe
dhcp
chain http://10.232.1.61:8080/boot.ipxe
```

- **`cl01tl` (`amd64` Intel NUC):** Place `ipxe.efi` in `/volume1/docker/pxe/tftpboot/`. `dnsmasq` proxyDHCP serves
  `ipxe.efi` to UEFI PXE clients on Tanuki (`10.232.0.0/22`) and chains iPXE to `http://10.232.1.61:8080/boot.ipxe`.

## Talos PXE Assets (`/volume1/docker/pxe/www/talos/<version>/<arch>/`)

Download `vmlinuz` and `initramfs.xz` for both architectures at the cluster's `talos_version` (`v1.14.6`) from
[Image Factory](https://factory.talos.dev):

```sh
VERSION="v1.14.6"
NUC_SCHEMATIC="f4349dcbef28747e322c54118ff80d982d4046ae1874c052918714d2dbbd2ae9"
RPI_SCHEMATIC="070e27760c2adc547b8942693b3465d10f6b5b3333df5406fafd969ccc0c6d9f"

curl -fL "https://factory.talos.dev/image/${NUC_SCHEMATIC}/${VERSION}/kernel-amd64" \
  -o "/volume1/docker/pxe/www/talos/${VERSION}/amd64/vmlinuz"
curl -fL "https://factory.talos.dev/image/${NUC_SCHEMATIC}/${VERSION}/initramfs-amd64.xz" \
  -o "/volume1/docker/pxe/www/talos/${VERSION}/amd64/initramfs.xz"

curl -fL "https://factory.talos.dev/image/${RPI_SCHEMATIC}/${VERSION}/kernel-arm64" \
  -o "/volume1/docker/pxe/www/talos/${VERSION}/arm64/vmlinuz"
curl -fL "https://factory.talos.dev/image/${RPI_SCHEMATIC}/${VERSION}/initramfs-arm64.xz" \
  -o "/volume1/docker/pxe/www/talos/${VERSION}/arm64/initramfs.xz"
```

## One-Time Boot Order Setup

- **Raspberry Pi 4 (`cl02tl`):** Set `BOOT_ORDER=0xf21` and `TFTP_PREFIX=0` via `sudo rpi-eeprom-config --edit` (SD card
  first, network second).
- **Intel NUC (`cl01tl`):** Set BIOS boot order to internal NVMe first, UEFI IPv4 PXE second.
