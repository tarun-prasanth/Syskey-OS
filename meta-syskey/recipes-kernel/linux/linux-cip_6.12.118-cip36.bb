# CIP SLTS kernel 6.12 for Syskey OS
PN .= "-${DISTRO_ARCH}"

inherit linux-kernel

SRC_URI += " \
    git://git.kernel.org/pub/scm/linux/kernel/git/cip/linux-cip.git;protocol=https;nobranch=1;destsuffix=${P} \
"

# CIP release tag v6.12.118-cip36
SRCREV = "bdc067e0e7b1c5cdc346e9bd6894aec37b252766"

SRC_URI:append:amd64 = " file://${KERNEL_DEFCONFIG} file://syskey-live.cfg"
KERNEL_DEFCONFIG:amd64 = "syskey_defconfig"
