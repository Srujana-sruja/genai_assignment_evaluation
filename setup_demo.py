"""One-command TRIAL MODE (no MySQL, no API key needed).

    python setup_demo.py            create demo_db.sqlite3 from database.sql (+ a .env if you have none)
    python setup_demo.py --reset    delete and recreate the demo database

This is only for trying the application quickly. The real project database is MySQL:
see docs/WINDOWS_SETUP_GUIDE.md. The trial mode uses the offline MOCK evaluator
(a keyword counter, NOT an AI model) unless you put a Gemini key in .env and set LLM_PROVIDER=gemini.
"""
import os
import secrets
import sys

ROOT = os.path.abspath(os.path.dirname(__file__))
sys.path.insert(0, ROOT)
from utils.sqlite_demo import build_demo_db  # noqa: E402

DB = os.path.join(ROOT, "demo_db.sqlite3")
ENV = os.path.join(ROOT, ".env")


def main():
    if os.path.exists(DB) and "--reset" not in sys.argv:
        print("demo_db.sqlite3 already exists (your data is kept). Use:  python setup_demo.py --reset  to start over.")
    else:
        build_demo_db(os.path.join(ROOT, "database.sql"), DB)
        print("Created demo_db.sqlite3 with the 12 tables and the demo records.")
    if not os.path.exists(ENV):
        with open(ENV, "w", encoding="utf-8") as fh:
            fh.write("# Trial-mode settings created by setup_demo.py\n"
                     f"SECRET_KEY={secrets.token_hex(32)}\nFLASK_DEBUG=False\nDB_BACKEND=sqlite\nLLM_PROVIDER=mock\n"
                     "# For the real Gemini AI: set LLM_PROVIDER=gemini and add GEMINI_API_KEY=your_key\nGEMINI_API_KEY=\n")
        print("Created .env for trial mode (SQLite + mock evaluator).")
    else:
        print(".env already exists and was not changed. For trial mode it needs:  DB_BACKEND=sqlite")
    print("\nNext:  python app.py   then open http://127.0.0.1:5000")
    print("Logins: admin / Admin@123   teacher1 / Teacher@123   student1 or student2 / Student@123")


if __name__ == "__main__":
    main()
