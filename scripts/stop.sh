#!/bin/bash
# ApplicationStop : arrêter l'application avant de copier la nouvelle version.
# Ne doit jamais faire échouer le déploiement (service absent au premier lancement).
systemctl stop helpdesk 2>/dev/null || true
echo "[stop] service helpdesk arrete (ou absent)"
exit 0
