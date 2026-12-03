@echo off
setlocal
REM ============================================================
REM  Sync local changes to GitHub (Dewey-Git.github.io)
REM  Flow: optional self-check -> add -> commit -> pull --rebase -> push
REM
REM  Unlike publish.bat, this does NOT re-encrypt anything.
REM  The self-check runs only when the local toolchain + keys exist;
REM  on a fresh clone (no tools/) it is skipped with a warning so a
REM  plain push is still possible.
REM
REM  Usage:  sync.bat                 (auto timestamp message)
REM          sync.bat "your message"
REM ============================================================
cd /d D:\DeweyProject\ID_Card

REM --- optional pre-publish gate ------------------------------------
if not exist "tools\lib.js" goto :nocheck
if not exist "data\keys.json" goto :nocheck

echo [check] quiz rules - dry, no files written
node tools/build-quiz.js --dry >nul
if errorlevel 1 goto :fail

for %%f in (data\*.json) do (
  if /I not "%%~nf"=="keys" if /I not "%%~nf"=="quiz" (
    echo [check] decrypt %%~nf
    node tools/verify.js %%~nf >nul
    if errorlevel 1 goto :fail
  )
)

echo [check] leak scan + reference case + data/ exclusion
node tools/package.js --no-zip >nul
if errorlevel 1 goto :fail
echo [check] all passed
goto :checked

:nocheck
echo [warn] tools/ or data/keys.json missing - local self-check skipped.
echo [warn] Only a plain push will be performed.

:checked
git add -A
git diff --cached --quiet
if errorlevel 1 (
    if "%~1"=="" (
        git commit -m "update %date% %time%"
    ) else (
        git commit -m "%~1"
    )
)

git pull --rebase origin main
if errorlevel 1 goto :fail
git push origin main
if errorlevel 1 goto :fail
echo.
echo Sync finished.
pause
goto :eof

:fail
echo.
echo [ABORTED] Nothing was pushed. Fix the error above and retry.
pause
exit /b 1
