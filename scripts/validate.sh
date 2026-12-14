#!/bin/bash
# ValidateService : le déploiement n'est validé que si /health répond via Nginx.
for i in $(seq 1 20); do
  if curl -fsS http://127.0.0.1/health; then
    echo
    echo "[validate] /health OK (tentative $i)"
    echo "[validate] etat de la base (/ready, non bloquant) :"
    curl -sS http://127.0.0.1/ready || true
    echo
    exit 0
  fi
  sleep 3
done
echo "[validate] ECHEC : /health ne repond pas apres 60 s"
systemctl status helpdesk nginx --no-pager || true
journalctl -u helpdesk -n 30 --no-pager || true
exit 1
