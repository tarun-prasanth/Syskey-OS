
#!/bin/bash

# Display the partition layout before making changes.
show_partition_plan() {
    echo
    echo "========================================"
    echo "       SYSKEY PARTITION PLAN"
    echo "========================================"
    echo
    echo "Target disk : $SYSKEY_TARGET_DISK"
    echo "Boot mode   : $SYSKEY_BOOT_MODE"
    echo "Partition table: GPT"
    echo

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then
        echo "Partition 1: 512 MB  FAT32  EFI System"
        echo "Partition 2: Remaining space  EXT4  Root (/)"
    elif [[ "$SYSKEY_BOOT_MODE" == "bios" ]]; then
        echo "Partition 1: 2 MB    BIOS boot"
        echo "Partition 2: Remaining space  EXT4  Root (/)"
    else
        echo "ERROR: Unknown boot mode."
        return 1
    fi

    echo
    echo "WARNING: Proceeding will erase all data on:"
    echo "$SYSKEY_TARGET_DISK"
    echo
}

# Create and format the selected disk.
partition_and_format_disk() {
    local disk="$SYSKEY_TARGET_DISK"
    local confirmation
    local -a partitions=()

    if [[ "$SYSKEY_BOOT_MODE" != "uefi" &&
          "$SYSKEY_BOOT_MODE" != "bios" ]]; then
        echo "ERROR: Invalid boot mode."
        return 1
    fi

    if ! validate_installation_disk "$disk"; then
        echo "ERROR: Disk validation failed."
        return 1
    fi

    if ! command -v parted >/dev/null 2>&1 ||
       ! command -v partprobe >/dev/null 2>&1 ||
       ! command -v mkfs.ext4 >/dev/null 2>&1; then
        echo "ERROR: Required disk utilities are missing."
        echo "Required: parted, partprobe, e2fsprogs."
        return 1
    fi

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]] &&
       ! command -v mkfs.vfat >/dev/null 2>&1; then
        echo "ERROR: mkfs.vfat is missing."
        echo "Install the dosfstools package."
        return 1
    fi

    show_partition_plan || return 1

    read -rp "Type '$disk' to confirm disk erasure: " confirmation

    if [[ "$confirmation" != "$disk" ]]; then
        echo "Confirmation did not match. Cancelled."
        return 1
    fi

    # Recheck immediately before modifying the disk.
    if ! validate_installation_disk "$disk"; then
        echo "ERROR: Disk is no longer safe to modify."
        return 1
    fi

    echo
    echo "Cleaning old filesystem signatures..."
    if ! wipefs --all "$disk"; then
        echo "ERROR: Failed to clean old filesystem signatures."
        return 1
    fi

    echo "Creating GPT partition table..."
    if ! parted --script "$disk" mklabel gpt; then
        echo "ERROR: Failed to create GPT partition table."
        return 1
    fi

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then

        echo "Creating EFI System Partition..."
        parted --script "$disk" \
            mkpart ESP fat32 1MiB 513MiB || return 1

        parted --script "$disk" set 1 esp on || return 1

        echo "Creating root partition..."
        parted --script "$disk" \
            mkpart ROOT ext4 513MiB 100% || return 1

    else

        echo "Creating BIOS boot partition..."
        parted --script "$disk" \
            mkpart BIOSBOOT 1MiB 3MiB || return 1

        parted --script "$disk" \
            set 1 bios_grub on || return 1

        echo "Creating root partition..."
        parted --script "$disk" \
            mkpart ROOT ext4 3MiB 100% || return 1
    fi

    echo "Updating partition information..."

    partprobe "$disk" || return 1
    udevadm settle || true

    local attempt
    for attempt in {1..10}; do
        mapfile -t partitions < <(
            lsblk -lnpo NAME,TYPE "$disk" |
                awk '$2 == "part" {print $1}'
        )

        [[ ${#partitions[@]} -eq 2 ]] && break
        sleep 1
    done

    if [[ ${#partitions[@]} -ne 2 ]]; then
        echo "ERROR: Expected two partitions, but could not detect them."
        echo "Inspect the disk before continuing."
        return 1
    fi

    echo
    echo "Formatting partitions..."

    if [[ "$SYSKEY_BOOT_MODE" == "uefi" ]]; then
        mkfs.vfat -F 32 -n SYSKEY_EFI "${partitions[0]}" ||
            return 1
    fi

    mkfs.ext4 -F -L SYSKEY_ROOT "${partitions[1]}" ||
        return 1

    echo
    echo "========================================"
    echo "    PARTITIONING COMPLETED"
    echo "========================================"
    echo

    lsblk -o NAME,PATH,SIZE,TYPE,FSTYPE,LABEL "$disk"

    echo
    echo "EFI partition and root partition are ready."
    echo "The operating system has not been installed yet."
    echo

    read -rp "Press Enter to continue..."
}
