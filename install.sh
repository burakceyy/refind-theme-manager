#!/usr/bin/env bash

set -e

if [ "$EUID" -ne 0 ]; then
    echo "Please run as root (sudo ./install.sh)"
    exit 1
fi

INSTALL_DIR="/usr/local/bin"
BIN_DIR="/usr/bin"
SCRIPT_NAME="refind-theme-manager"
ALIAS_NAME="rtm"

echo "Installing $SCRIPT_NAME..."
cp refind-theme-manager.sh "$INSTALL_DIR/$SCRIPT_NAME"
chmod +x "$INSTALL_DIR/$SCRIPT_NAME"

# Create global symlinks so 'sudo rtm' and 'sudo refind-theme-manager' work everywhere
ln -sf "$INSTALL_DIR/$SCRIPT_NAME" "$BIN_DIR/$SCRIPT_NAME"
ln -sf "$INSTALL_DIR/$SCRIPT_NAME" "$BIN_DIR/$ALIAS_NAME"

echo "===================================================="
echo "Installation complete!"
echo "Run 'sudo $SCRIPT_NAME' or 'sudo $ALIAS_NAME' anytime."
echo "===================================================="
