
#!/bin/bash

# Main installer menu.
show_installer_menu() {
    while true; do
        clear

        echo "========================================"
        echo "          SYSKEY OS INSTALLER"
        echo "========================================"
        echo
        echo " Version: $INSTALLER_VERSION"
        echo
        echo " 1. Install Syskey OS"
        echo " 2. View Disk Information"
        echo " 3. Exit"
        echo
        echo "========================================"

        local choice
        read -rp "Select an option [1-3]: " choice

        case "$choice" in
            1)
                SYSKEY_TARGET_DISK=""
                SYSKEY_BOOT_MODE=""

                select_installation_disk

                if [[ -n "$SYSKEY_TARGET_DISK" ]]; then
                    if select_boot_mode; then
                        if partition_and_format_disk; then
                            install_syskey_system
                            read -rp "Press Enter to continue..."
                        fi
                    fi
                fi
                ;;
            2)
                show_disk_information
                ;;
            3)
                echo
                echo "Exiting Syskey OS Installer."
                exit 0
                ;;
            *)
                echo
                echo "Invalid selection."
                sleep 1
                ;;
        esac
    done
}

# Select installation boot mode.
select_boot_mode() {
    clear

    echo "========================================"
    echo "          SELECT BOOT MODE"
    echo "========================================"
    echo
    echo " 1. UEFI"
    echo " 2. Legacy BIOS"
    echo " 0. Back"
    echo

    local choice
    read -rp "Select boot mode [0-2]: " choice

    case "$choice" in
        1)
            SYSKEY_BOOT_MODE="uefi"
            ;;
        2)
            SYSKEY_BOOT_MODE="bios"
            ;;
        0)
            SYSKEY_BOOT_MODE=""
            return 1
            ;;
        *)
            echo "Invalid selection."
            read -rp "Press Enter to continue..."
            return 1
            ;;
    esac

    echo
    echo "Selected installation disk: $SYSKEY_TARGET_DISK"
    echo "Selected boot mode: $SYSKEY_BOOT_MODE"
    echo
    echo "No disk changes have been made."

    read -rp "Press Enter to continue..."

    return 0
}
