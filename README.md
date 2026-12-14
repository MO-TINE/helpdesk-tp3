# HelpDesk – Application support pour le TP AWS 2

## 1. Objectif pédagogique
Déployer une application Web Flask derrière Nginx et un Application Load Balancer (ALB), avec une base PostgreSQL Amazon RDS dans un subnet privé.

Fonctionnalités :
- afficher les demandes d'assistance ;
- créer une demande (nom, e-mail, objet, description) ;
- vérifier la santé applicative avec `/health` ;
- vérifier la disponibilité de la base avec `/ready`.

## 2. Architecture cible
Navigateur -> ALB public (HTTP/HTTPS) -> Nginx:80 sur EC2 privée -> Gunicorn:5000 sur localhost -> RDS PostgreSQL:5432.

Le port 5000 n'est pas exposé dans le Security Group. Nginx et Gunicorn tournent sur la même EC2.

## 3. Lancer en local (test rapide)
Prérequis : Python 3.10 ou supérieur.

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
export SECRET_KEY='une-cle-locale-de-test'
export DATABASE_URL='sqlite:///helpdesk.db'
python init_db.py
flask --app wsgi run --host 127.0.0.1 --port 5000
```
Ouvrir http://127.0.0.1:5000. Tester aussi :
```bash
curl -i http://127.0.0.1:5000/health
curl -i http://127.0.0.1:5000/ready
```

## 4. Déploiement sur EC2 Amazon Linux 2023 (résumé)
Depuis une session Systems Manager :

```bash
sudo dnf update -y
sudo dnf install -y python3 python3-pip nginx git
sudo mkdir -p /opt/helpdesk /etc/helpdesk
sudo chown -R ec2-user:ec2-user /opt/helpdesk
```

Copier le dossier du projet dans `/opt/helpdesk`, puis :

```bash
cd /opt/helpdesk
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

Créer `/etc/helpdesk/helpdesk.env` (droits stricts) :
```bash
sudo sh -c 'cat > /etc/helpdesk/helpdesk.env <<EOF
SECRET_KEY=REMPLACER_PAR_UN_SECRET_LONG
DATABASE_URL=postgresql+psycopg://helpdesk_user:MOT_DE_PASSE@ENDPOINT_RDS:5432/helpdesk
EOF'
sudo chown root:root /etc/helpdesk/helpdesk.env
sudo chmod 600 /etc/helpdesk/helpdesk.env
```

Initialiser les tables :
```bash
cd /opt/helpdesk
source venv/bin/activate
set -a; source /etc/helpdesk/helpdesk.env; set +a
python init_db.py
```

Installer les fichiers de service :
```bash
sudo cp deploy/helpdesk.service /etc/systemd/system/
sudo cp deploy/nginx-helpdesk.conf /etc/nginx/conf.d/helpdesk.conf
sudo nginx -t
sudo systemctl daemon-reload
sudo systemctl enable --now helpdesk
sudo systemctl enable --now nginx
```

Vérifier localement sur l'EC2 :
```bash
curl -i http://127.0.0.1/health
curl -i http://127.0.0.1/ready
sudo systemctl status helpdesk nginx
sudo journalctl -u helpdesk -n 50 --no-pager
```

## 5. Configuration AWS attendue
- EC2 dans un subnet privé, sans IP publique.
- Rôle IAM EC2 avec `AmazonSSMManagedInstanceCore` pour Session Manager.
- SG-ALB : entrée TCP 80 (et 443 si certificat ACM) depuis Internet.
- SG-APP : entrée TCP 80 uniquement depuis SG-ALB.
- SG-DB : entrée TCP 5432 uniquement depuis SG-APP.
- RDS PostgreSQL : accès public désactivé, subnet group privé multi-AZ.
- Target Group ALB : instance/port 80, protocole HTTP, health check `/health`.
- Ne jamais ouvrir PostgreSQL à `0.0.0.0/0`, ni exposer le port 5000 à Internet.

## 6. Notes formateur / limites
- Pour simplifier le TP, `init_db.py` crée les tables au premier déploiement. Dans un vrai projet, utiliser un outil de migrations (ex. Alembic/Flask-Migrate).
- Le fichier `.env.example` est un modèle. Ne pas committer de vrais secrets dans Git.
- Pour le TP, le secret peut être placé dans un fichier protégé. En environnement réel, préférer AWS Secrets Manager ou SSM Parameter Store avec IAM.
- `/health` vérifie que l'application répond ; `/ready` vérifie également la connexion PostgreSQL. Configurer le health check ALB sur `/health`.
- Ajouter une protection CSRF, authentification, gestion des rôles, migrations, sauvegardes, rotation des secrets, tests automatisés et supervision avant toute mise en production.
- Le code est pédagogique : il n'est pas présenté comme une application prête pour la production.

## 7. TP 3 – Déploiement continu (CodePipeline → CodeBuild → CodeDeploy)

Fichiers ajoutés pour le TP 3 :

| Fichier | Rôle |
|---|---|
| `buildspec.yml` | CodeBuild : contrôle de la structure, compilation, test de fumée, artefact ZIP |
| `tests/smoke_test.py` | Démarre l'application sur SQLite en mémoire et teste `/health`, `/ready` et la création d'un ticket |
| `appspec.yml` | CodeDeploy : copie dans `/opt/helpdesk` et ordre des scripts |
| `scripts/stop.sh` | ApplicationStop : arrête le service `helpdesk` |
| `scripts/before_install.sh` | BeforeInstall : installe Python, pip et Nginx |
| `scripts/install.sh` | AfterInstall : lit les secrets dans Parameter Store, écrit `/etc/helpdesk/helpdesk.env` (600), crée le venv, installe les services, crée les tables |
| `scripts/start.sh` | ApplicationStart : redémarre `helpdesk` et Nginx |
| `scripts/validate.sh` | ValidateService : vérifie `/health` via Nginx |
| `deploy/user-data-lt.sh` | User Data du Launch Template : installe l'agent CodeDeploy puis HelpDesk au premier démarrage |

Aucun secret n'est stocké dans ce dépôt : `DATABASE_URL` et `SECRET_KEY` sont lus au déploiement dans
AWS Systems Manager Parameter Store (`/helpdesk/*`, type SecureString).
