#!/bin/bash
# User Data du Launch Template LT-HELPDESK (atelier 2).
# 1) Installe et active l'agent CodeDeploy (deploiements des ateliers 5 a 7).
# 2) Installe HelpDesk au premier demarrage avec les scripts du depot, pour que
#    chaque instance creee par l'ASG soit operationnelle avant meme le pipeline.
# Aucun mot de passe ni secret ici : scripts/install.sh lit DATABASE_URL et
# SECRET_KEY dans SSM Parameter Store grace au role IAM de l'instance.
set -euxo pipefail
exec > >(tee -a /var/log/user-data-helpdesk.log) 2>&1

REGION=eu-north-1
REPO=https://github.com/MO-TINE/helpdesk-tp3.git

dnf install -y ruby wget git

# --- Agent CodeDeploy (bucket regional) ---
cd /tmp
wget -q "https://aws-codedeploy-${REGION}.s3.${REGION}.amazonaws.com/latest/install"
chmod +x ./install
./install auto
systemctl enable --now codedeploy-agent
systemctl is-active codedeploy-agent

# --- Installation initiale de HelpDesk (memes scripts que CodeDeploy) ---
if [ ! -f /opt/helpdesk/wsgi.py ]; then
  rm -rf /opt/helpdesk
  git clone --depth 1 "$REPO" /opt/helpdesk
fi
cd /opt/helpdesk
bash scripts/before_install.sh
bash scripts/install.sh
bash scripts/start.sh
bash scripts/validate.sh
echo "[user-data] HelpDesk installe et valide"
