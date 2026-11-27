"""Application entry point.

Run with:   python app.py        (or: flask --app app run)
"""
import os

from flask import Flask, abort, flash, g, redirect, render_template, request, session, url_for

from config import Config
from db import DBError, close_db
from utils.helpers import check_csrf, csrf_token, dt_input, fmt_dt, fmt_num, json_list


def create_app(test_config=None):
    app = Flask(__name__)
    app.config.from_object(Config)
    if test_config:
        app.config.update(test_config)
    os.makedirs(app.config["UPLOAD_FOLDER"], exist_ok=True)
    os.makedirs(app.config["REPORT_FOLDER"], exist_ok=True)
    if not app.config.get("SECRET_KEY_FROM_ENV") and not app.config.get("TESTING"):
        app.logger.warning("SECRET_KEY is not set in .env - using a random key; users will be logged out on restart.")

    from modules import admin, authentication, student, teacher
    app.register_blueprint(authentication.bp)
    app.register_blueprint(admin.bp)
    app.register_blueprint(teacher.bp)
    app.register_blueprint(student.bp)

    app.teardown_appcontext(close_db)
    app.jinja_env.filters.update(dt=fmt_dt, dtinput=dt_input, num=fmt_num, jlist=json_list,
                                 lines=lambda s: [l.strip("- ").strip() for l in (s or "").splitlines() if l.strip()])
    app.jinja_env.globals["csrf_token"] = csrf_token

    @app.before_request
    def _before():
        check_csrf()
        authentication.load_current_user()

    @app.after_request
    def _security_headers(resp):
        resp.headers["X-Content-Type-Options"] = "nosniff"
        resp.headers["X-Frame-Options"] = "DENY"
        resp.headers["Referrer-Policy"] = "same-origin"
        resp.headers["Content-Security-Policy"] = (
            "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self'; img-src 'self' data:; frame-ancestors 'none'")
        if request.endpoint != "static":
            resp.headers["Cache-Control"] = "no-store"  # do not cache pages that may contain student data
        return resp

    @app.route("/")
    def index():
        if g.user:
            return redirect(authentication.dashboard_for(g.user["role"]))
        return render_template("index.html")

    @app.errorhandler(400)
    def e400(e):
        return render_template("error.html", code=400, title="Bad request", message=getattr(e, "description", "")), 400

    @app.errorhandler(403)
    def e403(e):
        return render_template("error.html", code=403, title="Access denied", message="You do not have permission to open this page."), 403

    @app.errorhandler(404)
    def e404(e):
        return render_template("error.html", code=404, title="Page not found", message="The page you asked for does not exist."), 404

    @app.errorhandler(413)
    def e413(e):
        return render_template("error.html", code=413, title="File too large", message="The uploaded file is larger than the allowed size."), 413

    @app.errorhandler(DBError)
    def edb(e):
        app.logger.error("Database error: %s", e)
        return render_template("error.html", code=500, title="Database problem",
                               message="The database could not complete the request. Please try again, or contact the administrator."), 500

    @app.errorhandler(500)
    def e500(e):
        return render_template("error.html", code=500, title="Something went wrong", message="An unexpected error occurred."), 500

    return app


if __name__ == "__main__":
    create_app().run(host="127.0.0.1", port=5000, debug=Config.DEBUG)
