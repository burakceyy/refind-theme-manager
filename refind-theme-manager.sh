#!/usr/bin/env bash

# ==============================================================================
# rEFInd CLI Theme Manager
# Description: A lightweight shell utility to manage rEFInd boot manager themes.
# License: MIT
# ==============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Global Variables
INSTALL_PATH="/usr/local/bin/refind-theme-manager"
BIN_PATH="/usr/bin/refind-theme-manager"
ALIAS_PATH="/usr/bin/rtm"
TEMP_MOUNT="/mnt/refind_tm_efi"
MOUNTED_BY_SCRIPT=false
EFI_MOUNT=""
REFIND_DIR=""
CONF_FILE=""
THEMES_DIR=""
BACKUP_DIR=""

# Cleanup function on exit
cleanup() {
    if [ "$MOUNTED_BY_SCRIPT" = true ] && mountpoint -q "$TEMP_MOUNT"; then
        umount "$TEMP_MOUNT" 2>/dev/null || true
        rmdir "$TEMP_MOUNT" 2>/dev/null || true
    fi
}
trap cleanup EXIT

# Check Root Privileges
check_root() {
    if [ "$EUID" -ne 0 ]; then
        echo -e "${RED}[ERROR] Please run this script as root (use sudo).${NC}"
        exit 1
    fi
}

# Print Header
print_header() {
    clear
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo -e "${CYAN}${BOLD}           rEFInd CLI Theme Manager                 ${NC}"
    echo -e "${CYAN}${BOLD}====================================================${NC}"
}

# Detect and Select EFI Partition
select_efi_partition() {
    print_header
    echo -e "${BLUE}[*] Scanning for EFI System Partitions...${NC}\n"

    mapfile -t EFI_PARTS < <(lsblk -rnpo NAME,PARTTYPE,FSTYPE,SIZE,MOUNTPOINT | grep -iE "c12a7328-f81f-11d2-ba4b-00a0c93ec93b|vfat" | awk '{print $1 "|" $4 "|" $5}')

    if [ ${#EFI_PARTS[@]} -eq 0 ]; then
        echo -e "${RED}[ERROR] No EFI partitions found on this system.${NC}"
        exit 1
    fi

    echo -e "${BOLD}Available EFI Partitions:${NC}"
    local i=1
    for part in "${EFI_PARTS[@]}"; do
        DEV=$(echo "$part" | cut -d'|' -f1)
        SIZE=$(echo "$part" | cut -d'|' -f2)
        MNT=$(echo "$part" | cut -d'|' -f3)
        [ -z "$MNT" ] && MNT="Not Mounted"
        echo -e "  ${GREEN}[$i]${NC} $DEV (${SIZE}) - Mountpoint: ${YELLOW}$MNT${NC}"
        ((i++))
    done

    echo ""
    read -rp "Select the EFI partition number [1-${#EFI_PARTS[@]}]: " choice

    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#EFI_PARTS[@]} ]; then
        echo -e "${RED}[ERROR] Invalid selection.${NC}"
        exit 1
    fi

    SELECTED_PART="${EFI_PARTS[$((choice-1))]}"
    SELECTED_DEV=$(echo "$SELECTED_PART" | cut -d'|' -f1)
    EXISTING_MNT=$(echo "$SELECTED_PART" | cut -d'|' -f3)

    if [ -n "$EXISTING_MNT" ]; then
        EFI_MOUNT="$EXISTING_MNT"
        MOUNTED_BY_SCRIPT=false
    else
        mkdir -p "$TEMP_MOUNT"
        mount "$SELECTED_DEV" "$TEMP_MOUNT"
        EFI_MOUNT="$TEMP_MOUNT"
        MOUNTED_BY_SCRIPT=true
    fi

    if [ -d "$EFI_MOUNT/EFI/refind" ]; then
        REFIND_DIR="$EFI_MOUNT/EFI/refind"
    elif [ -d "$EFI_MOUNT/refind" ]; then
        REFIND_DIR="$EFI_MOUNT/refind"
    else
        echo -e "${RED}[ERROR] rEFInd installation not found on $SELECTED_DEV!${NC}"
        exit 1
    fi

    CONF_FILE="$REFIND_DIR/refind.conf"
    THEMES_DIR="$REFIND_DIR/themes"
    BACKUP_DIR="$REFIND_DIR/backups"

    if [ ! -f "$CONF_FILE" ]; then
        echo -e "${RED}[ERROR] refind.conf not found at $CONF_FILE!${NC}"
        exit 1
    fi

    mkdir -p "$THEMES_DIR" "$BACKUP_DIR"
}

# Create Backup of refind.conf
backup_config() {
    local timestamp
    timestamp=$(date +"%Y%m%d_%H%M%S")
    local backup_file="$BACKUP_DIR/refind.conf.bak_$timestamp"
    cp "$CONF_FILE" "$backup_file"
    echo -e "${GREEN}[OK] Backup created:${NC} $backup_file"
}

# Get Currently Active Theme
get_current_theme() {
    local active
    active=$(grep -E "^[[:space:]]*include[[:space:]]+themes/" "$CONF_FILE" | tail -n 1 | awk '{print $2}')
    if [ -z "$active" ]; then
        echo "Default (Built-in)"
    else
        echo "$active"
    fi
}

# Add / Install a Theme (GitHub or Local)
add_theme() {
    echo -e "\n${BOLD}Install New Theme:${NC}"
    echo -e "  ${GREEN}[1]${NC} Install from GitHub URL"
    echo -e "  ${GREEN}[2]${NC} Install from Local Directory"
    echo -e "  ${YELLOW}[0]${NC} Cancel"
    echo ""
    read -rp "Choose source [0-2]: " src_choice

    case "$src_choice" in
        1)
            if ! command -v git &> /dev/null; then
                echo -e "${RED}[ERROR] 'git' is not installed. Please install git first.${NC}"
                return
            fi

            read -rp "Enter GitHub Repository URL (e.g., https://github.com/user/refind-theme): " repo_url
            if [ -z "$repo_url" ]; then
                echo -e "${RED}[ERROR] URL cannot be empty.${NC}"
                return
            fi

            # Extract clean repo name
            repo_name=$(basename "$repo_url" .git)
            target_path="$THEMES_DIR/$repo_name"

            if [ -d "$target_path" ]; then
                echo -e "${YELLOW}[!] Theme directory '$repo_name' already exists.${NC}"
                read -rp "Overwrite existing directory? [y/N]: " ow
                if [[ "$ow" =~ ^[Yy]$ ]]; then
                    rm -rf "$target_path"
                else
                    echo -e "${YELLOW}[*] Installation cancelled.${NC}"
                    return
                fi
            fi

            echo -e "${BLUE}[*] Cloning $repo_name into $THEMES_DIR...${NC}"
            if git clone --depth 1 "$repo_url" "$target_path"; then
                rm -rf "$target_path/.git" # Save space on EFI partition
                if [ ! -f "$target_path/theme.conf" ]; then
                    echo -e "${YELLOW}[WARNING] 'theme.conf' was not found in the root of '$repo_name'.${NC}"
                    echo -e "          Make sure the repository structure matches a valid rEFInd theme."
                else
                    echo -e "${GREEN}[SUCCESS] Theme '$repo_name' installed successfully!${NC}"
                fi
            else
                echo -e "${RED}[ERROR] Failed to clone repository.${NC}"
            fi
            ;;

        2)
            read -rp "Enter full path to local theme folder: " local_path
            # Expand tilde if provided
            local_path="${local_path/#\~/$HOME}"

            if [ ! -d "$local_path" ]; then
                echo -e "${RED}[ERROR] Directory does not exist: $local_path${NC}"
                return
            fi

            if [ ! -f "$local_path/theme.conf" ]; then
                echo -e "${YELLOW}[WARNING] 'theme.conf' not found inside '$local_path'.${NC}"
                read -rp "Continue copying anyway? [y/N]: " cont
                if [[ ! "$cont" =~ ^[Yy]$ ]]; then
                    echo -e "${YELLOW}[*] Installation cancelled.${NC}"
                    return
                fi
            fi

            theme_name=$(basename "$local_path")
            target_path="$THEMES_DIR/$theme_name"

            if [ -d "$target_path" ]; then
                echo -e "${YELLOW}[!] Theme '$theme_name' already exists in $THEMES_DIR.${NC}"
                read -rp "Overwrite? [y/N]: " ow
                if [[ "$ow" =~ ^[Yy]$ ]]; then
                    rm -rf "$target_path"
                else
                    echo -e "${YELLOW}[*] Installation cancelled.${NC}"
                    return
                fi
            fi

            cp -r "$local_path" "$target_path"
            echo -e "${GREEN}[SUCCESS] Theme '$theme_name' copied to $THEMES_DIR!${NC}"
            ;;

        0)
            return
            ;;
        *)
            echo -e "${RED}[ERROR] Invalid choice.${NC}"
            ;;
    esac
}

# Change / Apply Theme
apply_theme() {
    echo -e "\n${BLUE}[*] Scanning installed themes in $THEMES_DIR...${NC}"
    mapfile -t THEME_CONFS < <(find "$THEMES_DIR" -maxdepth 2 -name "theme.conf" 2>/dev/null)

    if [ ${#THEME_CONFS[@]} -eq 0 ]; then
        echo -e "${YELLOW}[!] No themes found in $THEMES_DIR.${NC}"
        echo -e "    Use 'Install / Add a Theme' from the main menu first."
        return
    fi

    echo -e "\n${BOLD}Available Themes:${NC}"
    local i=1
    for tconf in "${THEME_CONFS[@]}"; do
        REL_PATH="${tconf#$REFIND_DIR/}"
        THEME_NAME=$(dirname "$REL_PATH" | xargs basename)
        echo -e "  ${GREEN}[$i]${NC} $THEME_NAME (${CYAN}$REL_PATH${NC})"
        ((i++))
    done

    echo ""
    read -rp "Select a theme to apply [1-${#THEME_CONFS[@]}] (or 0 to cancel): " tchoice

    if [ "$tchoice" == "0" ]; then
        return
    fi

    if ! [[ "$tchoice" =~ ^[0-9]+$ ]] || [ "$tchoice" -lt 1 ] || [ "$tchoice" -gt ${#THEME_CONFS[@]} ]; then
        echo -e "${RED}[ERROR] Invalid theme selection.${NC}"
        return
    fi

    SELECTED_TCONF="${THEME_CONFS[$((tchoice-1))]}"
    REL_INCLUDE="${SELECTED_TCONF#$REFIND_DIR/}"

    backup_config

    # Comment out any existing theme includes
    sed -i -E 's|^[[:space:]]*(include[[:space:]]+themes/.*)|#\1|g' "$CONF_FILE"

    # Append new theme include
    echo "" >> "$CONF_FILE"
    echo "# Added by refind-theme-manager" >> "$CONF_FILE"
    echo "include $REL_INCLUDE" >> "$CONF_FILE"

    echo -e "${GREEN}[SUCCESS] Theme applied:${NC} $REL_INCLUDE"
}

# Delete a Theme
delete_theme() {
    mapfile -t THEME_DIRS < <(find "$THEMES_DIR" -mindepth 1 -maxdepth 1 -type d 2>/dev/null)

    if [ ${#THEME_DIRS[@]} -eq 0 ]; then
        echo -e "\n${YELLOW}[!] No theme directories found to delete.${NC}"
        return
    fi

    echo -e "\n${BOLD}Installed Theme Directories:${NC}"
    local i=1
    for tdir in "${THEME_DIRS[@]}"; do
        echo -e "  ${GREEN}[$i]${NC} $(basename "$tdir")"
        ((i++))
    done

    echo ""
    read -rp "Select a theme to DELETE [1-${#THEME_DIRS[@]}] (or 0 to cancel): " dchoice

    if [ "$dchoice" == "0" ]; then
        return
    fi

    if ! [[ "$dchoice" =~ ^[0-9]+$ ]] || [ "$dchoice" -lt 1 ] || [ "$dchoice" -gt ${#THEME_DIRS[@]} ]; then
        echo -e "${RED}[ERROR] Invalid selection.${NC}"
        return
    fi

    TARGET_DIR="${THEME_DIRS[$((dchoice-1))]}"
    TARGET_NAME=$(basename "$TARGET_DIR")

    read -rp "Are you sure you want to permanently delete '$TARGET_NAME'? [y/N]: " confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        backup_config
        sed -i -E "s|^[[:space:]]*(include[[:space:]]+themes/$TARGET_NAME/.*)|#\1|g" "$CONF_FILE"
        rm -rf "$TARGET_DIR"
        echo -e "${GREEN}[SUCCESS] Theme '$TARGET_NAME' has been deleted.${NC}"
    else
        echo -e "${YELLOW}[*] Deletion cancelled.${NC}"
    fi
}

# Restore Default Theme
restore_default() {
    read -rp "Reset rEFInd to the default built-in theme? [y/N]: " confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        backup_config
        sed -i -E 's|^[[:space:]]*(include[[:space:]]+themes/.*)|#\1|g' "$CONF_FILE"
        echo -e "${GREEN}[SUCCESS] Restored to default rEFInd theme.${NC}"
    else
        echo -e "${YELLOW}[*] Operation cancelled.${NC}"
    fi
}

# Uninstall This Tool
uninstall_tool() {
    echo -e "\n${RED}${BOLD}WARNING: This will remove refind-theme-manager from your system.${NC}"
    echo -e "Your rEFInd configuration and themes will remain untouched."
    read -rp "Proceed with uninstallation? [y/N]: " confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        rm -f "$INSTALL_PATH" "$BIN_PATH" "$ALIAS_PATH"
        echo -e "${GREEN}[SUCCESS] Uninstalled refind-theme-manager and its shortcuts.${NC}"
        echo -e "${CYAN}Goodbye!${NC}"
        exit 0
    else
        echo -e "${YELLOW}[*] Uninstallation cancelled.${NC}"
    fi
}

# Main Menu Loop
main_menu() {
    while true; do
        print_header
        echo -e "EFI Partition : ${GREEN}$SELECTED_DEV${NC} ($EFI_MOUNT)"
        echo -e "rEFInd Path   : ${GREEN}$REFIND_DIR${NC}"
        echo -e "Active Theme  : ${YELLOW}$(get_current_theme)${NC}"
        echo -e "${CYAN}----------------------------------------------------${NC}"
        echo -e "  ${GREEN}[1]${NC} Change / Apply Theme"
        echo -e "  ${GREEN}[2]${NC} Install / Add a Theme (GitHub / Local)"
        echo -e "  ${GREEN}[3]${NC} Delete an Installed Theme"
        echo -e "  ${GREEN}[4]${NC} Restore Default rEFInd Theme"
        echo -e "  ${GREEN}[5]${NC} Backup Current refind.conf"
        echo -e "  ${GREEN}[6]${NC} Switch EFI Partition"
        echo -e "  ${RED}[7]${NC} Uninstall refind-theme-manager"
        echo -e "  ${YELLOW}[0]${NC} Exit"
        echo -e "${CYAN}----------------------------------------------------${NC}"
        read -rp "Choose an option [0-7]: " opt
        case "$opt" in
            1) apply_theme ;;
            2) add_theme ;;
            3) delete_theme ;;
            4) restore_default ;;
            5) backup_config ;;
            6) cleanup; select_efi_partition ;;
            7) uninstall_tool ;;
            0) echo -e "${CYAN}Exiting...${NC}"; exit 0 ;;
            *) echo -e "${RED}[ERROR] Invalid option.${NC}" ;;
        esac
        echo ""
        read -rp "Press [Enter] to continue..."
    done
}

# Entrypoint
check_root
select_efi_partition
main_menu
