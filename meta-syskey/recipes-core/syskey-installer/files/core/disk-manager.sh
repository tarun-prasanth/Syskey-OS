
#!/bin/bash

# Selected installation disk
SYSKEY_TARGET_DISK=""

# Identify the disk containing the live installation medium.
is_live_media_disk() {
    local mountpoint="$1"
    local disk="$2"
    local source parent

    source=$(findmnt -rn -o SOURCE --target "$mountpoint" 2>/dev/null || true)

    [[ -z "$source" ]] && return 1

    source="${source%%\[*}"

    parent=$(lsblk -no PKNAME "$source" 2>/dev/null | head -n1)

    if [[ -n "$parent" ]]; then
        source="/dev/$parent"
    fi

    [[ "$(readlink -f "$source" 2>/dev/null)" == \
       "$(readlink -f "$disk" 2>/dev/null)" ]]
}

# Exclude the disk containing the live ISO.
is_live_media_device() {
    local disk="$1"
    local mountpoint

    for mountpoint in /run/live/medium /cdrom; do
        if is_live_media_disk "$mountpoint" "$disk"; then
            return 0
        fi
    done

    return 1
}

# Discover available physical disks.
get_installation_disks() {
    SYSKEY_DISKS=()

    local disk size type removable readonly

    while read -r disk size type removable readonly; do
        [[ "$type" != "disk" ]] && continue
        [[ "$readonly" == "1" ]] && continue

        if is_live_media_device "$disk"; then
            continue
        fi

        SYSKEY_DISKS+=("$disk")

    done < <(lsblk -dnpo NAME,SIZE,TYPE,RM,RO)
}

# Validate the selected installation disk.
validate_installation_disk() {
    local disk="$1"
    local mountpoints

    if [[ ! -b "$disk" ]]; then
        echo "ERROR: Invalid block device."
        return 1
    fi

    if [[ "$(lsblk -dn -o TYPE "$disk")" != "disk" ]]; then
        echo "ERROR: Selected device is not a physical disk."
        return 1
    fi

    mountpoints=$(lsblk -nrpo MOUNTPOINTS "$disk" |
        sed '/^[[:space:]]*$/d')

    if [[ -n "$mountpoints" ]]; then
        echo "ERROR: Disk contains mounted filesystems."
        echo
        echo "$mountpoints"
        echo
        echo "Choose another installation disk."
        return 1
    fi

    return 0
}

# Display available disk information.
show_disk_information() {
    clear

    echo "========================================"
    echo "          DISK INFORMATION"
    echo "========================================"
    echo

    get_installation_disks

    if [[ ${#SYSKEY_DISKS[@]} -eq 0 ]]; then
        echo "No eligible disks found."
    else
        local disk

        for disk in "${SYSKEY_DISKS[@]}"; do
            lsblk -dnpo NAME,SIZE,MODEL "$disk"
            echo
        done
    fi

    echo "========================================"
    read -rp "Press Enter to return to menu..."
}

# Select an installation disk.
select_installation_disk() {
    clear

    SYSKEY_TARGET_DISK=""

    echo "========================================"
    echo "       SELECT INSTALLATION DISK"
    echo "========================================"
    echo

    get_installation_disks

    if [[ ${#SYSKEY_DISKS[@]} -eq 0 ]]; then
        echo "No eligible disks found."
        read -rp "Press Enter to continue..."
        return 1
    fi

    local i=1
    local disk
    local choice

    for disk in "${SYSKEY_DISKS[@]}"; do
        echo "$i. $(lsblk -dnpo NAME,SIZE,MODEL "$disk")"
        ((i++))
    done

    echo
    echo "0. Cancel"
    echo

    read -rp "Select installation disk: " choice

    if [[ "$choice" == "0" ]]; then
        return 1
    fi

    if ! [[ "$choice" =~ ^[0-9]+$ ]] ||
       (( choice < 1 || choice > ${#SYSKEY_DISKS[@]} )); then
        echo "Invalid selection."
        read -rp "Press Enter to continue..."
        return 1
    fi

    SYSKEY_TARGET_DISK="${SYSKEY_DISKS[$((choice-1))]}"

    # Validate the selected disk before proceeding.
    if ! validate_installation_disk "$SYSKEY_TARGET_DISK"; then
        SYSKEY_TARGET_DISK=""
        read -rp "Press Enter to continue..."
        return 1
    fi

    echo
    echo "Selected disk: $SYSKEY_TARGET_DISK"
    echo

    lsblk -o NAME,PATH,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINTS,MODEL \
        "$SYSKEY_TARGET_DISK"

    echo
    echo "Disk selected successfully."
    echo "No disk changes have been made."

    read -rp "Press Enter to continue..."
}
