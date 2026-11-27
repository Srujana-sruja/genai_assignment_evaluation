"""Create (or reset the password of) an admin account in MySQL.

Usage:   python create_admin.py
You will be asked for a username, e-mail and password (the password is not shown).
"""
import getpass
import sys

from werkzeug.security import generate_password_hash

from config import Config
from db import DBError, connect
from utils.helpers import EMAIL_RE, USERNAME_RE, password_problem


def main():
    username = input("Admin username: ").strip()
    email = input("Admin e-mail: ").strip().lower()
    password = getpass.getpass("Password (min 8 chars, letters + digits): ")
    if not USERNAME_RE.match(username) or not EMAIL_RE.match(email):
        sys.exit("Invalid username or e-mail.")
    problem = password_problem(password)
    if problem:
        sys.exit(problem)
    cfg = {k: getattr(Config, k) for k in dir(Config) if k.isupper()}
    try:
        db = connect(cfg)
        row = db.query("SELECT user_id FROM users WHERE username = %s", (username,), one=True)
        h = generate_password_hash(password, method="pbkdf2:sha256")
        if row:
            db.execute("UPDATE users SET password_hash = %s, role = 'admin', is_active = 1 WHERE user_id = %s", (h, row["user_id"]))
            print("Existing user updated: now an active admin with the new password.")
        else:
            db.execute("INSERT INTO users (username, email, password_hash, role, is_active) VALUES (%s,%s,%s,'admin',1)", (username, email, h))
            print("Admin account created.")
        db.commit()
        db.close()
    except DBError as exc:
        sys.exit(f"Database error: {exc}")


if __name__ == "__main__":
    main()
