SUMMARY = "Syskey OS visual branding"

inherit dpkg-raw

SRC_URI = " \
    file://logo.png \
    file://splash.png \
    file://grub \
    file://grub-theme/theme.txt \
    file://grub-theme/background.png \
    file://grub-theme/logo.png \
"

do_install() {
    install -D -m 0644 ${WORKDIR}/logo.png \
        ${D}/usr/share/syskey-os/logo.png

    install -D -m 0644 ${WORKDIR}/splash.png \
        ${D}/usr/share/syskey-os/splash.png

    install -D -m 0644 ${WORKDIR}/grub \
        ${D}/etc/default/grub

    install -D -m 0644 ${WORKDIR}/grub-theme/theme.txt \
        ${D}/usr/share/grub/themes/syskey/theme.txt

    install -D -m 0644 ${WORKDIR}/grub-theme/background.png \
        ${D}/usr/share/grub/themes/syskey/background.png

    install -D -m 0644 ${WORKDIR}/grub-theme/logo.png \
        ${D}/usr/share/grub/themes/syskey/logo.png
}