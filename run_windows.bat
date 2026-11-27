@echo off
REM Starts the application (run setup steps from README.md first).
cd /d "%~dp0"
if not exist venv\Scripts\activate.bat (
  echo Virtual environment not found. Follow the setup steps in README.md first.
  pause
  exit /b 1
)
call venv\Scripts\activate.bat
python app.py
pause
