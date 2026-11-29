# rEFInd CLI Theme Manager (`rtm`)

A lightweight, dependency-free Bash utility to easily install, switch, backup, and remove themes for the **rEFInd Boot Manager** on Linux.

## ✨ Features

- **Multi-EFI Partition Support:** Automatically scans and lists all EFI System Partitions (ESP), mounting them safely on the fly if needed.
- **Easy Theme Switching:** Detects installed themes and updates `refind.conf` cleanly without breaking existing settings.
- **Built-in Theme Installer:** Install themes directly from a **GitHub Repository URL** (automatically strips `.git` to save precious EFI partition space) or from a **Local Directory**.
- **Automatic Config Backups:** Creates timestamped backups of `refind.conf` inside `EFI/refind/backups/` before any modification.
- **Theme Removal:** Delete unwanted themes and automatically comment out their references in `refind.conf`.
- **One-Click Default Reset:** Revert back to the stock built-in rEFInd theme anytime.
- **Clean Uninstaller:** Completely removes the tool and its global symlinks from your system while keeping your rEFInd setup intact.

## 🚀 Installation

Clone the repository and run the installer script:

```bash
git clone https://github.com/burakceyy/refind-theme-manager
cd refind-theme-manager
chmod +x install.sh
sudo ./install.sh
```

## 🛠️ Usage

Launch the interactive CLI menu with root privileges using either the full command or the short alias **`rtm`**:

```bash
sudo rtm
```
*(or `sudo refind-theme-manager`)*

### Main Menu Options
1. **Change / Apply Theme** – Select and activate an installed theme.
2. **Install / Add a Theme** – Clone a theme directly from GitHub or copy from a local folder.
3. **Delete an Installed Theme** – Remove a theme directory safely.
4. **Restore Default rEFInd Theme** – Disable custom themes and restore default look.
5. **Backup Current `refind.conf`** – Manually trigger a timestamped config backup.
6. **Switch EFI Partition** – Rescan and select a different EFI partition.
7. **Uninstall `refind-theme-manager`** – Remove this utility from your system.

## 📸 Preview

```text
====================================================
           rEFInd CLI Theme Manager                 
====================================================
EFI Partition : /dev/sda1 (/boot/efi)
rEFInd Path   : /boot/efi/EFI/refind
Active Theme  : themes/refind-theme-regular/theme.conf
----------------------------------------------------
  [1] Change / Apply Theme
  [2] Install / Add a Theme (GitHub / Local)
  [3] Delete an Installed Theme
  [4] Restore Default rEFInd Theme
  [5] Backup Current refind.conf
  [6] Switch EFI Partition
  [7] Uninstall refind-theme-manager
  [0] Exit
----------------------------------------------------
```

## 📄 License

This project is licensed under the **MIT License** - see the [LICENSE](LICENSE) file for details.

