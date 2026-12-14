#!/bin/bash
# BeforeInstall : préparer le système avant la copie des fichiers.
# Exécuté par CodeDeploy et par le User Data du Launch Template (premier démarrage).
set -euo pipefail
echo "[before_install] installation des paquets systeme"
dnf install -y python3 python3-pip nginx
mkdir -p /opt/helpdesk /etc/helpdesk
chmod 755 /etc/helpdesk
echo "[before_install] termine"
