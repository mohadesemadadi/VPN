#!/bin/bash

# ==========================================
# 1. Helper Functions
# ==========================================

confirm() {
    read -p "❓ Do you want to $1? (y/n): " choice
    [[ "$choice" == [Yy]* ]]
}

# ==========================================
# 2. Input and Validation
# ==========================================

while true; do
    read -p "Enter New Username: " USERNAME
    if [[ "$USERNAME" =~ ^[a-z][-a-z0-9]*$ ]]; then break
    else echo "❌ Invalid username! Use lowercase letters and numbers only."; fi
done

while true; do
    read -p "Enter SSH Port (1024-65535): " SSH_PORT
    if [[ "$SSH_PORT" =~ ^[0-9]+$ ]] && [ "$SSH_PORT" -ge 1024 ] && [ "$SSH_PORT" -le 65535 ]; then break
    else echo "❌ Invalid Port! Range: 1024-65535."; fi
done

read -p "Enter extra ports to open (e.g. 80 443): " EXTRA_PORTS

# ==========================================
# 3. Execution Modules
# ==========================================

module_update() {
    echo "🔄 Updating & Installing core tools..."
    apt update && apt upgrade -y
    apt install -y wget curl zip unzip nano ufw
}

module_ssh() {
    echo "🔐 Hardening SSH..."
    
    cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
    
    echo -e "\n\e[1;33m⚠️  ATTENTION - CRITICAL CHECKPOINT ⚠️\e[0m"
    echo "--------------------------------------------------------"
    echo "1. Open a NEW terminal window/tab right now."
    echo "2. Keep this current session OPEN (Don't close it!)."
    echo "3. Make sure you can log in as '$USERNAME' via SSH Key."
    echo "4. Only after a successful test, come back here."
    echo "--------------------------------------------------------"
    read -p "Type 'CONFIRM' to apply changes and disable password login: " confirmation

    if [ "$confirmation" != "CONFIRM" ]; then
        echo "❌ Action aborted by user. No changes were made."
        return 1
    fi

    sed -i -e "s/^#\?Port.*/Port $SSH_PORT/" \
           -e "s/^#\?PermitRootLogin.*/PermitRootLogin no/" \
           -e "s/^#\?PasswordAuthentication.*/PasswordAuthentication no/" \
           -e "s/^#\?PubkeyAuthentication.*/PubkeyAuthentication yes/" /etc/ssh/sshd_config

    if sshd -t; then
        if systemctl restart ssh; then
            echo "✅ SSH configured and restarted successfully!"
        else
            echo "❌ Restart failed! Reverting to backup..."
            cp /etc/ssh/sshd_config.bak /etc/ssh/sshd_config
            systemctl restart ssh
        fi
    else
        echo "❌ Syntax error in new config! Reverting..."
        cp /etc/ssh/sshd_config.bak /etc/ssh/sshd_config
    fi
}

module_ufw() {
    echo "🛡 Configuring Firewall..."
    ufw default deny incoming
    ufw allow "$SSH_PORT"/tcp
    for p in $EXTRA_PORTS; do ufw allow "$p"/tcp; done
    ufw --force enable
}

# ==========================================
# 4. Main Menu
# ==========================================

if confirm "Update system and install tools (wget, nano, etc.)"; then module_update; fi

if confirm "Set timezone to Tehran"; then timedatectl set-timezone Asia/Tehran; fi

if confirm "Create user $USERNAME"; then
    adduser --disabled-password --gecos "" "$USERNAME"
    usermod -aG sudo "$USERNAME"
fi

if confirm "Apply SSH Hardening (Disable Pass/Root)"; then module_ssh; fi

if confirm "Enable UFW Firewall"; then module_ufw; fi

echo "✅ Script Execution Finished!"
