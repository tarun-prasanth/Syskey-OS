DESCRIPTION = "Syskey OS Command Line Installer"
MAINTAINER = "Syskey OS Team <syskey-os@example.com>"

SRC_URI = " \
    file://syskey-install \
    file://ui/cli.sh \
    file://core/disk-manager.sh \
    file://core/partition-manager.sh \
    file://core/system-installer.sh \
"

inherit dpkg-raw

DEBIAN_DEPENDS = " \
    bash, \
    util-linux, \
    parted, \
    dosfstools, \
    e2fsprogs, \
    rsync, \
    grub2-common, \
    grub-pc-bin, \
    grub-efi-amd64-bin, \
    efibootmgr \
"

do_install() {
    install -d ${D}/usr/bin
    install -d ${D}/usr/lib/syskey-installer/ui
    install -d ${D}/usr/lib/syskey-installer/core

    # Main installer command
    install -m 0755 ${WORKDIR}/syskey-install \
        ${D}/usr/bin/syskey-install

    # CLI interface
    install -m 0644 ${WORKDIR}/ui/cli.sh \
        ${D}/usr/lib/syskey-installer/ui/cli.sh

    # Disk management
    install -m 0644 ${WORKDIR}/core/disk-manager.sh \
        ${D}/usr/lib/syskey-installer/core/disk-manager.sh

    # Partition management
    install -m 0644 ${WORKDIR}/core/partition-manager.sh \
        ${D}/usr/lib/syskey-installer/core/partition-manager.sh

    # System installation and GRUB
    install -m 0644 ${WORKDIR}/core/system-installer.sh \
        ${D}/usr/lib/syskey-installer/core/system-installer.sh
}
