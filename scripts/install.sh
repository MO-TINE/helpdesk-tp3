#!/bin/bash
# AfterInstall : secrets (Parameter Store) -> fichier d'environnement protégé,
# dépendances Python, fichiers systemd/Nginx, création des tables.
# IMPORTANT : ne jamais afficher la valeur des secrets (les journaux CodeDeploy les conserveraient).
set -euo pipefail

APP_DIR=/opt/helpdesk
ENV_FILE=/etc/helpdesk/helpdesk.env
PARAM_PATH=/helpdesk

# 1. Région de l'instance (IMDSv2), eu-north-1 par défaut
TOKEN=$(curl -sS -X PUT "http://169.254.169.254/latest/api/token" \
          -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)
REGION=$(curl -sS -H "X-aws-ec2-metadata-token: ${TOKEN}" \
          "http://169.254.169.254/latest/meta-data/placement/region" || true)
REGION=${REGION:-eu-north-1}

# 2. Lecture des secrets SecureString (droit ssm:GetParameter du rôle EC2-ROLE-SSM-TP2)
get_param() {
  aws ssm get-parameter --region "$REGION" --name "${PARAM_PATH}/$1" \
      --with-decryption --query Parameter.Value --output text
}
echo "[install] lecture de ${PARAM_PATH}/DATABASE_URL et ${PARAM_PATH}/SECRET_KEY (valeurs non affichees)"
DATABASE_URL=$(get_param DATABASE_URL)
SECRET_KEY=$(get_param SECRET_KEY)
for v in "$DATABASE_URL" "$SECRET_KEY"; do
  case "$v" in
    ""|"None"|*"'"*) echo "[install] ERREUR : parametre vide ou contenant une apostrophe"; exit 1 ;;
  esac
done

# 3. Écriture atomique du fichier d'environnement : root:root, droits 600
umask 077
TMP=$(mktemp /etc/helpdesk/.helpdesk.env.XXXXXX)
printf "DATABASE_URL='%s'\nSECRET_KEY='%s'\n" "$DATABASE_URL" "$SECRET_KEY" > "$TMP"
unset DATABASE_URL SECRET_KEY
chown root:root "$TMP"
chmod 600 "$TMP"
mv -f "$TMP" "$ENV_FILE"
umask 022
echo "[install] $ENV_FILE ecrit (root:root, 600)"

# 4. Environnement virtuel Python et dépendances
cd "$APP_DIR"
if [ ! -x venv/bin/python ]; then
  python3 -m venv venv
fi
venv/bin/pip install --quiet --disable-pip-version-check -r requirements.txt
echo "[install] dependances Python installees"

# 5. Service systemd et site Nginx
install -m 644 deploy/helpdesk.service /etc/systemd/system/helpdesk.service
install -m 644 deploy/nginx-helpdesk.conf /etc/nginx/conf.d/helpdesk.conf
nginx -t

# 6. Création des tables (idempotente). Non bloquant : /ready signalera un problème de base.
if ( set -a; . "$ENV_FILE"; set +a; cd "$APP_DIR" && venv/bin/python init_db.py ); then
  echo "[install] tables verifiees"
else
  echo "[install] AVERTISSEMENT : init_db a echoue (base injoignable ?) - verifier /ready"
fi

# 7. Le service tourne sous ec2-user
chown -R ec2-user:ec2-user "$APP_DIR"
echo "[install] termine"
