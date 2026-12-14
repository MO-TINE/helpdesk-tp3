from flask import Blueprint, current_app, render_template, request, redirect, url_for, flash, jsonify
from sqlalchemy import text
from app import db
from app.models import Ticket

bp = Blueprint("main", __name__)

@bp.get("/")
def index():
    tickets = Ticket.query.order_by(Ticket.created_at.desc()).all()
    return render_template("index.html", tickets=tickets)

@bp.post("/tickets")
def create_ticket():
    requester = request.form.get("requester", "").strip()
    email = request.form.get("email", "").strip()
    subject = request.form.get("subject", "").strip()
    description = request.form.get("description", "").strip()

    if not all([requester, email, subject, description]):
        flash("Tous les champs sont obligatoires.", "error")
        return redirect(url_for("main.index"))
    if len(requester) > 100 or len(email) > 150 or len(subject) > 160 or len(description) > 4000:
        flash("Un ou plusieurs champs dépassent la taille autorisée.", "error")
        return redirect(url_for("main.index"))
    if "@" not in email or "." not in email.split("@")[-1]:
        flash("Veuillez saisir une adresse e-mail valide.", "error")
        return redirect(url_for("main.index"))

    ticket = Ticket(requester=requester, email=email, subject=subject,
                    description=description)
    db.session.add(ticket)
    db.session.commit()
    flash("Votre demande a été enregistrée.", "success")
    return redirect(url_for("main.index"))

@bp.get("/health")
def health():
    # Contrôle léger pour le health check de l'ALB : le processus répond.
    return jsonify(status="ok", application="HelpDesk"), 200

@bp.get("/ready")
def ready():
    # Contrôle plus complet : vérifie aussi l'accès à la base de données.
    try:
        db.session.execute(text("SELECT 1"))
        return jsonify(status="ready", database="ok"), 200
    except Exception:
        current_app.logger.exception("Database readiness check failed")
        return jsonify(status="not_ready", database="unavailable"), 503
