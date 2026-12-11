# `ps02sn` PXE Boot Stack (Matchbox + `dnsmasq`)

Out-of-band PXE boot stack for `ps02sn` (`10.232.1.61`), serving TFTP (`UDP/69`) via `dnsmasq` and HTTP Ignition/PXE
assets (`TCP/8080`) via Matchbox for both `cl02fd` (`aarch64` Raspberry Pi 4) and `cl03fd` (`amd64` Intel NUC).

## Prerequisites on `ps02sn`

1. **Disable Synology's built-in TFTP service** (**Control Panel -> File Services -> TFTP**) so `matchbox-dnsmasq` can
   bind `UDP/69`.
2. **Create data directories** on `/volume1/docker/matchbox/`:

```sh
mkdir -p /volume1/docker/matchbox/tftpboot \
         /volume1/docker/matchbox/assets/fcos/aarch64 \
         /volume1/docker/matchbox/ignition
```

## TFTP Boot Files (`/volume1/docker/matchbox/tftpboot/`)

- **`cl02fd` (`aarch64` Raspberry Pi 4):** Place the Pi 4 EDK2 UEFI firmware files (`start4.elf`, `fixup4.dat`,
  `RPI_EFI.fd`, `config.txt`) from `pftf/RPi4`, an ARM64 iPXE binary (`snponly.efi`) saved as `ipxe-arm64.efi`, and
  `autoexec.ipxe` (chainloading `http://10.232.1.61:8080/boot.ipxe`).
- **`cl03fd` (`amd64` Intel NUC, later):** Place `ipxe.efi` in the same `/volume1/docker/matchbox/tftpboot/` directory.

## FCOS Live PXE Assets (`/volume1/docker/matchbox/assets/fcos/aarch64/`)

Download the Fedora CoreOS `aarch64` PXE artifacts (`coreos-installer download -a aarch64 -f pxe`) and rename or symlink
them to the stable filenames referenced by `profiles/cl02fd-rpi-01.json`:

- `fedora-coreos-live-kernel-aarch64`
- `fedora-coreos-live-initramfs.aarch64.img`
- `fedora-coreos-live-rootfs.aarch64.img`

## Syncing Rendered Ignition Files

Rendered `.ign` files contain secrets and are gitignored under `clusters/<cluster>/os/dist/`. Render on your macOS host
and sync to `ps02sn` (use `scp -O` since SFTP is disabled on Synology DSM, or `rsync` if enabled):

```zsh
cd /Users/alexlebens/projects/infrastructure && mise run fcos:render cl02fd rpi-01
scp -O clusters/cl02fd/os/dist/rpi-01.ign ps02sn:/volume1/docker/matchbox/ignition/
```

## One-Time Raspberry Pi 4 EEPROM Setup

Boot each Pi 4 once into Raspberry Pi OS / rescue media, run `sudo rpi-eeprom-config --edit`, and configure SD-first
boot with network fallback (installs from PXE when the SD card is blank, then boots locally after install) plus a shared
TFTP root:

```ini
BOOT_ORDER=0xf21
TFTP_PREFIX=0
```

Replace the placeholder MAC address in `groups/cl02fd-rpi-01.json` with `rpi-01`'s real MAC address before booting.
