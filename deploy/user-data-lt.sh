#!/bin/bash
# User Data du Launch Template LT-HELPDESK (atelier 2).
# Installe uniquement l'agent CodeDeploy ; l'application est installée par CodeDeploy.
# Aucun mot de passe ni secret ici : ils sont lus dans Parameter Store au déploiement.
set -euxo pipefail
dnf install -y ruby wget
cd /tmp
wget -q https://aws-codedeploy-eu-north-1.s3.eu-north-1.amazonaws.com/latest/install
chmod +x ./install
./install auto
systemctl enable --now codedeploy-agent
systemctl status codedeploy-agent --no-pager
