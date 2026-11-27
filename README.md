# Syskey OS

**Syskey OS** is a custom, minimal, Debian Trixie (`amd64`) live-bootable and disk-installable Linux distribution built with **ISAR** and **kas**, running the **CIP SLTS kernel** (`6.12.118-cip36`) with a custom CLI disk installer (`syskey-install`).

---

## Repository Contents

- `build.sh` — Main build wrapper script
- `kas-container` — Siemens `kas-container` (v5.5) wrapper
- `kas-syskey.yml` — Base kas configuration (`debian-trixie`, `isar-rootless`, pinned `isar` commit, layers)
- `kas/` — Optional/machine kas fragments (`machine/amd64-iso.yml`, `opt/firmware.yml`, `test-access.yml`)
- `meta-syskey/` — Custom BitBake/ISAR layer:
  - `conf/machine/syskey-amd64-iso.conf` — Target machine & hybrid ISO settings
  - `recipes-kernel/linux/` — CIP 6.12 kernel recipe, `syskey_defconfig`, and `syskey-live.cfg`
  - `recipes-core/images/syskey-image.bb` — Image recipe
  - `recipes-core/syskey-branding/` — Logos, splash screen, and GRUB theme
  - `recipes-core/syskey-customizations/` — Selected Debian packages, DHCP (`systemd-networkd`), `/etc/issue`
  - `recipes-core/syskey-installer/` — Interactive CLI installer (`syskey-install`) for UEFI and Legacy BIOS
  - `wic/isohybrid-efi.wks.in` — Hybrid BIOS + UEFI live ISO layout

---

## Host Prerequisites

1. **Linux host (`x86_64`)** running as a **non-root user** (`kas-container` blocks running as `root`).
2. **Container engine**: **Podman** or **Docker** installed and usable by your user.
   - Because `kas-syskey.yml` uses `build_system: isar-rootless`, `kas-container` automatically uses `podman` if available, or falls back to `docker`. You can force one with `KAS_CONTAINER_ENGINE=docker` or `KAS_CONTAINER_ENGINE=podman`.
3. **Git** and **internet access** (to pull `ghcr.io/siemens/kas:5.5`, clone `isar`, fetch the CIP kernel from `git.kernel.org`, and download Debian Trixie `.deb` packages).
4. **Disk space**: At least **20 GB** of free disk space (a full build tree under `build/` takes ~15 GB).

---

## 1. Clone the Repository

```sh
git clone <YOUR_REPO_URL> syskey-os
cd syskey-os
chmod +x build.sh kas-container
```

*(Note: `isar/` and `build/` do not need to be in the repo — `kas-container` automatically clones `isar` at the commit pinned in `kas-syskey.yml` and populates `build/`.)*

---

## 2. Build the ISO / WIC Image

### Standard Build
```sh
./build.sh
```
This runs:
```sh
./kas-container build "kas-syskey.yml:kas/machine/amd64-iso.yml:kas/opt/firmware.yml"
```

### Test Build (with `root` / `root` login enabled)
```sh
./build.sh test
```
This appends `kas/test-access.yml`, setting the `root` password to `root` for local VM testing.

---

## 3. Getting the ISO Output

After the build finishes, all deployed artifacts are in:
```text
build/tmp/deploy/images/syskey-amd64-iso/
```

Key generated files:
- `syskey-image-debian-trixie-syskey-amd64-iso.wic` — **Hybrid BIOS + UEFI bootable ISO 9660 image**
- `syskey-image-debian-trixie-syskey-amd64-iso.wic.bmap` — Block map for `bmaptool`
- `syskey-image-debian-trixie-syskey-amd64-iso.squashfs` — Live compressed rootfs
- `syskey-image-debian-trixie-syskey-amd64-iso.ext4` — Raw ext4 rootfs image
- `*-vmlinuz` / `*-initrd.img` — CIP kernel and initramfs
- `*.manifest`, `*.dpkg_status`, `*.cdx.json`, `*.spdx.json` — Package manifests and SBOMs

Because the `.wic` file is already an `isohybrid` ISO 9660 image, copy or rename it to `.iso` if your hypervisor or flashing tool expects a `.iso` extension:
```sh
cp build/tmp/deploy/images/syskey-amd64-iso/syskey-image-debian-trixie-syskey-amd64-iso.wic \
   build/tmp/deploy/images/syskey-amd64-iso/syskey-os.iso
```

---

## 4. Flashing, Booting, and Installing

### Write to a USB Drive
Using `bmaptool` (faster) or `dd`:
```sh
sudo bmaptool copy \
  build/tmp/deploy/images/syskey-amd64-iso/syskey-image-debian-trixie-syskey-amd64-iso.wic \
  /dev/sdX
```

### Boot in QEMU (Example)
```sh
# Legacy BIOS
qemu-system-x86_64 -m 2048 -cdrom build/tmp/deploy/images/syskey-amd64-iso/syskey-os.iso

# UEFI (requires OVMF)
qemu-system-x86_64 -m 2048 -bios /usr/share/ovmf/OVMF.fd \
  -cdrom build/tmp/deploy/images/syskey-amd64-iso/syskey-os.iso
```

### Install from Live Session to Disk
Once booted into the live environment, run the built-in CLI installer:
```sh
sudo syskey-install
```

---

## 5. Useful Maintenance & Clean Commands

| Task | Command |
| :--- | :--- |
| Open interactive BitBake shell | `./kas-container shell kas-syskey.yml:kas/machine/amd64-iso.yml:kas/opt/firmware.yml` |
| Rebuild one custom recipe (e.g. installer) | Inside kas shell: `bitbake -c cleanall syskey-installer && bitbake syskey-image` |
| Clean `build/tmp` (keep `sstate-cache` & `downloads`) | `./kas-container clean kas-syskey.yml:kas/machine/amd64-iso.yml:kas/opt/firmware.yml` |
| Full clean (`build/tmp` + `sstate-cache`) | `./kas-container cleansstate kas-syskey.yml:kas/machine/amd64-iso.yml:kas/opt/firmware.yml` |
