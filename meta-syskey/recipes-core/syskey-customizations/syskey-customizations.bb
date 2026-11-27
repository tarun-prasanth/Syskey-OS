
SUMMARY = "Syskey OS default configuration and selected packages"
inherit dpkg-raw

# ---- Selected Debian packages ----
# Installation tools and package management utilities.

DEBIAN_DEPENDS = "systemd, \
    apt, dpkg, \
    fdisk, parted, gdisk, \
    e2fsprogs, dosfstools, \
    util-linux, \
    rsync, squashfs-tools, \
    grub2-common, grub-pc-bin, grub-efi-amd64-bin, \
    efibootmgr, \
    iproute2, iputils-ping, pciutils, usbutils, \
    less, nano"

SRC_URI = " \
    file://10-ethernet.network \
    file://10-syskey.issue \
"

do_install() {
    install -D -m 0644 ${WORKDIR}/10-ethernet.network ${D}/etc/systemd/network/10-ethernet.network

    install -D -m 0644 ${WORKDIR}/10-syskey.issue ${D}/etc/issue.d/10-syskey.issue

    install -d ${D}/etc/systemd/system/multi-user.target.wants

    ln -sf /lib/systemd/system/systemd-networkd.service \
        ${D}/etc/systemd/system/multi-user.target.wants/systemd-networkd.service
}
