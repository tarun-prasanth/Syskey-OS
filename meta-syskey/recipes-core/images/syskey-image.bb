inherit image

DESCRIPTION = "Syskey OS - minimal Debian-based Linux operating system"

IMAGE_INSTALL += "syskey-branding syskey-customizations syskey-installer"

# Boot essentials only. All other packages are listed in syskey-customizations.
IMAGE_PREINSTALL += " init udev kmod"
