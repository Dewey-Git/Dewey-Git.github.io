@echo off
setlocal
REM ============================================================
REM  Dewey business card - publish workflow (hardened)
REM
REM  0. Preflight : local-only toolchain + master keys must exist
REM  1. Encrypt   : every data/*.json EXCEPT keys.json and quiz.json
REM                 (quiz.json is the QUIZ BANK, built by build-quiz.js;
REM                  it is NOT a private channel. Encrypting it here used
REM                  to create a stray private/channels/quiz.enc.js and a
REM                  bogus DEK in data/keys.json.)
REM  2. Gate      : self-checks BEFORE commit; ABORT on any failure
REM                 - build-quiz.js --dry  : quiz rules (no files written)
REM                 - verify.js <channel> : each channel still decrypts
REM                 - package.js --no-zip : leak scan + reference case +
REM                                         data/ exclusion (writes dist/,
REM                                         which is gitignored)
REM  3. Commit    : git add -A (data/, tools/, README are gitignored)
REM  4. Sync      : pull --rebase + push
REM
REM  Usage:  publish.bat               (auto timestamp message)
REM          publish.bat "your message"
REM ============================================================
cd /d D:\DeweyProject\ID_Card

REM --- 0. preflight -------------------------------------------------
if not exist "tools\lib.js" (
  echo [ABORT] tools\lib.js not found.
  echo         The Node toolchain is local-only and NOT tracked by git.
  echo         Restore tools/ from your private backup before publishing.
  goto :fail
)
if not exist "data\keys.json" (
  echo [ABORT] data\keys.json not found. Cannot encrypt or self-check.
  goto :fail
)

REM --- 1. encrypt channels only ------------------------------------
set "ENCRYPTED=0"
for %%f in (data\*.json) do (
  if /I not "%%~nf"=="keys" if /I not "%%~nf"=="quiz" (
    echo [encrypt] %%~nf
    node tools/rotate.js %%~nf
    if errorlevel 1 goto :fail
    set "ENCRYPTED=1"
  )
)
if "%ENCRYPTED%"=="0" (
  echo [ABORT] no channel plaintext found in data\*.json
  goto :fail
)

REM --- 2. pre-publish gate ------------------------------------------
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

REM --- 3. commit ----------------------------------------------------
git add -A
git diff --cached --quiet
if errorlevel 1 (
    if "%~1"=="" (
        git commit -m "update %date% %time%"
    ) else (
        git commit -m "%~1"
    )
) else (
    echo Nothing to commit.
)

REM --- 4. sync ------------------------------------------------------
git pull --rebase origin main
if errorlevel 1 goto :fail
git push origin main
if errorlevel 1 goto :fail
echo.
echo Publish finished.
pause
goto :eof

:fail
echo.
echo [ABORTED] Nothing was committed or pushed. Fix the error above and retry.
pause
exit /b 1
