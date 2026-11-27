"""Application configuration.

All secrets and environment-specific values are read from environment variables
(optionally loaded from a local .env file). Nothing secret is stored in code.
"""
import os
import secrets
from dotenv import load_dotenv

BASE_DIR = os.path.abspath(os.path.dirname(__file__))
load_dotenv(os.path.join(BASE_DIR, ".env"))


def _bool(name, default=False):
    return os.getenv(name, str(default)).strip().lower() in ("1", "true", "yes", "on")


def _int(name, default):
    try:
        return int(os.getenv(name, default))
    except ValueError:
        return default


def _float(name, default):
    try:
        return float(os.getenv(name, default))
    except ValueError:
        return default


class Config:
    # --- Flask / session -------------------------------------------------
    # If SECRET_KEY is not set, a random one is generated for this run only
    # (users will be logged out when the server restarts). Set a real one in .env.
    SECRET_KEY = os.getenv("SECRET_KEY") or secrets.token_hex(32)
    SECRET_KEY_FROM_ENV = bool(os.getenv("SECRET_KEY"))
    DEBUG = _bool("FLASK_DEBUG", False)
    SESSION_COOKIE_HTTPONLY = True
    SESSION_COOKIE_SAMESITE = "Lax"
    SESSION_COOKIE_SECURE = _bool("SESSION_COOKIE_SECURE", False)  # True only behind HTTPS
    PERMANENT_SESSION_LIFETIME = _int("SESSION_HOURS", 2) * 3600

    # --- Database ----------------------------------------------------------
    # DB_BACKEND=mysql is the real backend. "sqlite" is only for the quick trial mode (setup_demo.py)
    # and the automated tests, for machines without MySQL.
    DB_BACKEND = os.getenv("DB_BACKEND", "mysql").lower()
    DB_HOST = os.getenv("DB_HOST", "localhost")
    DB_PORT = _int("DB_PORT", 3306)
    DB_USER = os.getenv("DB_USER", "root")
    DB_PASSWORD = os.getenv("DB_PASSWORD", "")
    DB_NAME = os.getenv("DB_NAME", "genai_assignment_evaluation")
    SQLITE_PATH = os.getenv("SQLITE_PATH", os.path.join(BASE_DIR, "demo_db.sqlite3"))

    # --- Files -------------------------------------------------------------
    UPLOAD_FOLDER = os.getenv("UPLOAD_FOLDER", os.path.join(BASE_DIR, "uploads"))
    REPORT_FOLDER = os.getenv("REPORT_FOLDER", os.path.join(BASE_DIR, "reports"))
    MAX_UPLOAD_MB = _int("MAX_UPLOAD_MB", 5)
    MAX_CONTENT_LENGTH = (MAX_UPLOAD_MB + 1) * 1024 * 1024  # request-size guard
    ALLOWED_EXTENSIONS = {"pdf", "docx"}
    MAX_PDF_PAGES = _int("MAX_PDF_PAGES", 60)

    # --- LLM ---------------------------------------------------------------
    # gemini = real Google Gemini API.  mock = offline keyword-based stand-in
    # for demos/tests only (it is NOT an AI model and is labelled as such in the UI).
    LLM_PROVIDER = os.getenv("LLM_PROVIDER", "gemini").lower()
    GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "")
    GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-2.5-flash")
    LLM_TEMPERATURE = _float("LLM_TEMPERATURE", 0.2)
    LLM_TIMEOUT = _int("LLM_TIMEOUT", 60)
    LLM_MAX_RETRIES = _int("LLM_MAX_RETRIES", 1)
    MAX_ANSWER_CHARS = _int("MAX_ANSWER_CHARS", 12000)

    # --- Registration policy ----------------------------------------------
    ALLOW_TEACHER_SELF_REGISTRATION = _bool("ALLOW_TEACHER_SELF_REGISTRATION", True)
