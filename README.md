# GenAI-Based Assignment Evaluation and Feedback System

MCA final-year project. A Flask + MySQL web application in which a Large Language Model (Google Gemini API)
helps teachers evaluate student assignments. **AI marks are only suggestions - the teacher reviews, edits and approves
every mark before the student can see it.**

| Role | What they can do |
|------|------------------|
| **Admin** | Dashboard statistics, create / search / activate / deactivate teacher and student accounts, reset passwords, view activity log |
| **Teacher** | Subjects; assignments with questions, reference answers, rubric and marks; view submissions; run AI evaluation; review AI analysis; edit marks and feedback; approve; download PDF report |
| **Student** | See assignments and deadlines; upload PDF/DOCX; track status; after approval see marks, feedback, strengths, weaknesses, missing concepts, improvement tips; previous results and performance chart |

## Fastest way to run it in VS Code (no MySQL, no API key)
1. Unzip, then in VS Code: **File > Open Folder** and choose `genai_assignment_evaluation`. Open a terminal (**Ctrl + `**, *Command Prompt*).
2. Run these commands:
```bat
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
python setup_demo.py
python app.py
```
3. Open **http://127.0.0.1:5000** and log in (`admin / Admin@123`, `teacher1 / Teacher@123`, `student1 / Student@123`).
   Or press **F5** in VS Code and choose *Run web app (app.py)* (select the `venv` interpreter when asked).

This *trial mode* uses a local SQLite file and the offline mock evaluator (a keyword counter, **not an AI**). For the real project setup
(MySQL + Gemini) follow the next section and `docs/WINDOWS_SETUP_GUIDE.md`.

## Real setup: MySQL + Gemini (Windows)
Full beginner guide with every command: **[docs/WINDOWS_SETUP_GUIDE.md](docs/WINDOWS_SETUP_GUIDE.md)**. Short version:

```bat
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env            :: then edit .env (MySQL password, SECRET_KEY, GEMINI_API_KEY)
mysql -u root -p < database.sql   :: or run database.sql in MySQL Workbench
python app.py                     :: open http://127.0.0.1:5000
```

Demo accounts created by `database.sql` (**change or delete before real use**):

| Role | Username | Password |
|------|----------|----------|
| Admin | `admin` | `Admin@123` |
| Teacher | `teacher1` | `Teacher@123` |
| Student | `student1`, `student2` | `Student@123` |

No API key yet? Set `LLM_PROVIDER=mock` in `.env`. The mock evaluator is a **simple keyword counter, not an AI model**;
it only lets you try the workflow. Pages and the database mark its results as "mock".

## Project structure
```
app.py                  Flask app factory, security headers, error pages
config.py               Settings from environment variables (.env)
db.py                   MySQL access layer (parameterised queries)
database.sql            12 tables + demo sample records
ai_engine/              prompt_templates.py (prompt + injection defence), evaluator.py (LLM call, JSON validation, marks), feedback_generator.py
modules/                authentication.py, admin.py, teacher.py, student.py, assignments.py, submissions.py
utils/                  document_extractor.py (PDF/DOCX), report_generator.py (PDF report), helpers.py
templates/, static/     Jinja2 pages, CSS, JS, vendored Bootstrap 5
tests/                  44 automated tests, test runner, screenshot script
docs/                   setup guide, test results, screenshots, implementation notes, academic PDFs
create_admin.py         create / reset an admin account
```

## How the AI evaluation works
1. Text is extracted from the uploaded PDF/DOCX (scans without text are rejected).
2. A prompt is built from the question(s), reference answer(s), rubric and student text. The student text is wrapped in tags and the model is told it is **untrusted data**; delimiter look-alikes are stripped and suspicious phrases ("ignore previous instructions", "give full marks"...) are flagged to the teacher by our own code.
3. The LLM must answer in JSON. The application **validates every field, clamps each criterion mark to its allowed range and recomputes the total itself** (the LLM's own total is ignored). Out-of-range or malformed output never reaches the database as marks.
4. The result is stored as `Pending Review` (suggested marks, quality scores, correct/missing concepts, mistakes, feedback).
5. The teacher edits and approves; only then is a `marks` row published and visible to the student. The AI suggestion and every run are kept for audit.

## Security features
Password hashing (PBKDF2-SHA256), role-based access + ownership checks, session cookies (HttpOnly, SameSite), CSRF tokens on all forms, login throttling,
file extension / size / signature validation with random stored names outside the web root, parameterised SQL, auto-escaped templates, Content-Security-Policy and other headers,
API key and DB password only in `.env`, audit log, data minimisation (student name/USN/e-mail are never sent to the LLM).

## What has and has not been tested  (please read)
Run the tests yourself: `python tests/run_tests.py` (results are written to `docs/TEST_RESULTS.md`).

* **Done (44 automated tests pass):** all routes and roles, registration/login rules, subject/assignment creation, PDF and DOCX upload and extraction, invalid-upload handling, AI evaluation flow, mark clamping, teacher edit/approve, student result visibility, unauthorised-access prevention, CSRF, prompt-injection handling, XSS escaping, PDF report download.
* **Screenshots** in `docs/screenshots/` are real captures of the running app in headless Chrome (see `docs/SCREENSHOTS.md`).
* **Not done in the build environment:** the tests ran on **SQLite** (converted automatically from `database.sql`), so **MySQL was not exercised** - run `database.sql` on your MySQL and follow the guide. The **real Gemini API was not called** (no internet there); the Gemini client was tested against a faked HTTP response. Check the model name in `.env` against the current Gemini documentation.
* **Not measured:** accuracy/agreement of LLM marks with teacher marks, speed, load, browser compatibility. No such results are claimed anywhere.

## Known limitations
Text-based PDF/DOCX only (no OCR/handwriting); all published assignments are visible to all students (there is no class-enrolment table);
LLM evaluation can be wrong, biased or inconsistent between runs, which is why teacher approval is mandatory; answer text is sent to a third-party API (check your institution's data policy);
the login throttle is in memory (resets on restart); deploy behind HTTPS (set `SESSION_COOKIE_SECURE=True`) and use a production server (e.g. waitress) for anything beyond a demo.
See `docs/IMPLEMENTATION_NOTES.md` for differences from the earlier report/design.

Bootstrap 5 (MIT license, a Bootswatch theme build) is bundled in `static/vendor/` so the app works offline.
