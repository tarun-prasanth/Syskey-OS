
#!/bin/bash

# Syskey OS system installation module.

SYSKEY_INSTALL_ROOT="/mnt/syskey"

# Discover the partitions created by the partition manager.

get_syskey_partitions() {
    local disk="$SYSKEY_TARGET_DISK"
    local partition_number
    local partition_device

    SYSKEY_EFI_PARTITION=""
    SYSKEY_ROOT_PARTITION=""

    if [[ ! -b "$disk" ]]; then
        echo "ERROR: Invalid installation disk: $disk"
        return 1
    fi

    if [[ "$SYSKEY_BOOT_MODE" != "uefi" &&
          "$SYSKEY_BOOT_MODE" != "bios" ]]; then
        echo "ERROR: Invalid boot mode."
        return 1
    fi

    while read -r partition_device partition_number; do
        case "$partition_number" in
            1)
                SYSKEY_EFI_PARTITION="$partition_device"
                ;;
            2)
                SYSKEY_ROOT_PARTITION="$partition_device"
                ;;
        esac
    done < <(
        lsblk -nrpo NAME,PARTN "$disk" |
        sort -k2,2n
    )

    if [[ -z "$SYSKEY_ROOT_PARTITION" ]]; then
        echo "ERROR: Root partition not found."
        return 1
    fi

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" &&
          -z "$SYSKEY_EFI_PARTITION" ]]; then
        echo "ERROR: EFI partition not found."
        return 1
    fi

    local root_type
    root_type=$(blkid -s TYPE -o value "$SYSKEY_ROOT_PARTITION" 2>/dev/null || true)

    if [[ "$root_type" != "ext4" ]]; then
        echo "ERROR: Root partition is not EXT4."
        return 1
    fi

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then
        local efi_type
        efi_type=$(blkid -s TYPE -o value "$SYSKEY_EFI_PARTITION" 2>/dev/null || true)

        if [[ "$efi_type" != "vfat" ]]; then
            echo "ERROR: EFI partition is not FAT32."
            return 1
        fi
    fi

    return 0
}


# Clean up mounts created by the installer.
cleanup_syskey_mounts() {
    local root="$SYSKEY_INSTALL_ROOT"

    if mountpoint -q "$root/run"; then
        umount -R "$root/run" 2>/dev/null || true
    fi

    if mountpoint -q "$root/sys"; then
        umount -R "$root/sys" 2>/dev/null || true
    fi

    if mountpoint -q "$root/proc"; then
        umount -R "$root/proc" 2>/dev/null || true
    fi

    if mountpoint -q "$root/dev"; then
        umount -R "$root/dev" 2>/dev/null || true
    fi

    if mountpoint -q "$root/boot/efi"; then
        umount "$root/boot/efi" 2>/dev/null || true
    fi

    if mountpoint -q "$root"; then
        umount "$root" 2>/dev/null || true
    fi
}

# Copy the running live operating system.
copy_syskey_rootfs() {
    local root="$SYSKEY_INSTALL_ROOT"

    if ! command -v rsync >/dev/null 2>&1; then
        echo "ERROR: rsync is not installed."
        return 1
    fi

    echo
    echo "========================================"
    echo "       COPYING SYSKEY OS"
    echo "========================================"
    echo

    echo "Mounting target root partition..."

    mkdir -p "$root"

    mount "$SYSKEY_ROOT_PARTITION" "$root" || {
        echo "ERROR: Failed to mount target root."
        return 1
    }

    echo "Copying live operating system..."
    echo "This may take several minutes."

    rsync -aHAXx --numeric-ids \
        --exclude=/dev/*** \
        --exclude=/proc/*** \
        --exclude=/sys/*** \
        --exclude=/run/*** \
        --exclude=/tmp/*** \
        --exclude=/mnt/*** \
        --exclude=/media/*** \
        --exclude=/lost+found \
        / "$root/" || {
            echo "ERROR: Failed to copy the live filesystem."
            return 1
        }
            echo
            echo "Preparing installed filesystem directories..."

            mkdir -p "$root/dev"
            mkdir -p "$root/proc"
            mkdir -p "$root/sys"
            mkdir -p "$root/run"
            mkdir -p "$root/tmp"
            mkdir -p "$root/mnt"
            mkdir -p "$root/media"
            mkdir -p "$root/boot/efi"

    chmod 1777 "$root/tmp"

    echo
    echo "Syskey OS filesystem copied successfully."
}

# Generate the installed system's fstab.
configure_syskey_fstab() {
    local root="$SYSKEY_INSTALL_ROOT"
    local root_uuid

    root_uuid=$(blkid -s UUID -o value "$SYSKEY_ROOT_PARTITION")

    if [[ -z "$root_uuid" ]]; then
        echo "ERROR: Could not determine root filesystem UUID."
        return 1
    fi

    echo "Generating /etc/fstab..."

    mkdir -p "$root/etc"

    cat > "$root/etc/fstab" <<EOF
# Syskey OS filesystem table
UUID=$root_uuid / ext4 defaults,noatime 0 1
EOF

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then
        local efi_uuid

        efi_uuid=$(blkid -s UUID -o value "$SYSKEY_EFI_PARTITION")

        if [[ -z "$efi_uuid" ]]; then
            echo "ERROR: Could not determine EFI partition UUID."
            return 1
        fi

        cat >> "$root/etc/fstab" <<EOF
UUID=$efi_uuid /boot/efi vfat umask=0077 0 1
EOF
    fi

    echo "fstab configured."
}

# Prepare the target system for chroot.
prepare_syskey_chroot() {
    local root="$SYSKEY_INSTALL_ROOT"

    echo "Preparing target system..."

    mkdir -p "$root/dev"
    mkdir -p "$root/proc"
    mkdir -p "$root/sys"

    mount --rbind /dev "$root/dev" || return 1
    mount --make-rslave "$root/dev" || return 1

    mount -t proc proc "$root/proc" || return 1

    mount --rbind /sys "$root/sys" || return 1
    mount --make-rslave "$root/sys" || return 1

    return 0
}
# Configure GRUB inside the installed operating system.

install_syskey_grub() {
    local root="$SYSKEY_INSTALL_ROOT"
    local disk="$SYSKEY_TARGET_DISK"
    local log_file="$root/var/log/syskey-grub-install.log"
    local status

    mkdir -p "$root/var/log"
    : > "$log_file"

    echo "========================================"
    echo "       INSTALLING SYSKEY GRUB"
    echo "========================================"

    echo "Installation root: $root" | tee -a "$log_file"
    echo "Target disk: $disk" | tee -a "$log_file"
    echo "Boot mode: $SYSKEY_BOOT_MODE" | tee -a "$log_file"
    echo "Started: $(date)" | tee -a "$log_file"

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then
        mkdir -p "$root/boot/efi"

        echo "Mounting EFI partition..." | tee -a "$log_file"

        if ! mount "$SYSKEY_EFI_PARTITION" "$root/boot/efi" 2>&1 | tee -a "$log_file"; then
            echo "ERROR: EFI mount failed." | tee -a "$log_file"
            return 1
        fi

        echo "Running UEFI grub-install..." | tee -a "$log_file"

        if chroot "$root" grub-install \
            --target=x86_64-efi \
            --efi-directory=/boot/efi \
            --bootloader-id=Syskey \
            --no-nvram \
            --removable \
            --recheck 2>&1 | tee -a "$log_file"; then
            echo "grub-install exit status: 0" | tee -a "$log_file"
        else
            status=$?
            echo "ERROR: grub-install failed with status $status" | tee -a "$log_file"
            return 1
        fi

    elif [[ "$SYSKEY_BOOT_MODE" == "bios" ]]; then
        echo "Running BIOS grub-install..." | tee -a "$log_file"

        if chroot "$root" grub-install \
            --target=i386-pc \
            --recheck \
            "$disk" 2>&1 | tee -a "$log_file"; then
            echo "grub-install exit status: 0" | tee -a "$log_file"
        else
            status=$?
            echo "ERROR: grub-install failed with status $status" | tee -a "$log_file"
            return 1
        fi
    else
        echo "ERROR: Unsupported boot mode." | tee -a "$log_file"
        return 1
    fi

    echo "Running update-grub..." | tee -a "$log_file"

    if chroot "$root" update-grub 2>&1 | tee -a "$log_file"; then
        echo "update-grub exit status: 0" | tee -a "$log_file"
    else
        status=$?
        echo "ERROR: update-grub failed with status $status" | tee -a "$log_file"
        return 1
    fi

    echo "Checking generated GRUB configuration..." | tee -a "$log_file"

    if [[ ! -s "$root/boot/grub/grub.cfg" ]]; then
        echo "ERROR: grub.cfg is missing or empty." | tee -a "$log_file"
        return 1
    fi

    ls -lh "$root/boot/grub/grub.cfg" 2>&1 | tee -a "$log_file"

    if chroot "$root" grub-script-check /boot/grub/grub.cfg 2>&1 | tee -a "$log_file"; then
        echo "GRUB syntax validation: PASSED" | tee -a "$log_file"
    else
        status=$?
        echo "ERROR: GRUB syntax validation failed: $status" | tee -a "$log_file"
        return 1
    fi

    echo "Generated menu entries:" | tee -a "$log_file"
    grep -nE '^[[:space:]]*(menuentry|submenu) ' \
        "$root/boot/grub/grub.cfg" | tee -a "$log_file" || true

    echo "Finished: $(date)" | tee -a "$log_file"
    echo "Diagnostic log: $log_file"

    echo "GRUB installation completed successfully."
}


# Main installation function.
install_syskey_system() {

    echo
    echo "========================================"
    echo "       SYSKEY OS INSTALLATION"
    echo "========================================"

    get_syskey_partitions || return 1

    echo
    echo "Target disk : $SYSKEY_TARGET_DISK"
    echo "Boot mode   : $SYSKEY_BOOT_MODE"
    echo "Root        : $SYSKEY_ROOT_PARTITION"

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then
        echo "EFI         : $SYSKEY_EFI_PARTITION"
    fi

    echo

    if ! copy_syskey_rootfs; then
        cleanup_syskey_mounts
        return 1
    fi

    if ! configure_syskey_fstab; then
        cleanup_syskey_mounts
        return 1
    fi

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then
        mkdir -p "$SYSKEY_INSTALL_ROOT/boot/efi"
    fi

    if ! prepare_syskey_chroot; then
        echo "ERROR: Failed to prepare chroot."
        cleanup_syskey_mounts
        return 1
    fi

    if ! install_syskey_grub; then
        echo "ERROR: GRUB installation failed."
        cleanup_syskey_mounts
        return 1
    fi

    cleanup_syskey_mounts

    echo
    echo "========================================"
    echo "       SYSKEY OS INSTALLED"
    echo "========================================"
    echo
    echo "Target disk: $SYSKEY_TARGET_DISK"
    echo "Boot mode  : $SYSKEY_BOOT_MODE"
    echo
    echo "Installation completed successfully."
    echo "You can reboot and test Syskey OS."
    echo

    return 0
}
