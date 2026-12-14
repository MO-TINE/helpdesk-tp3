#!/bin/bash
# ApplicationStart : (re)démarrer Gunicorn (service helpdesk) et Nginx.
set -euo pipefail
systemctl daemon-reload
systemctl enable helpdesk nginx
systemctl restart helpdesk
if systemctl is-active --quiet nginx; then
  systemctl reload nginx
else
  systemctl start nginx
fi
echo "[start] helpdesk et nginx demarres"
