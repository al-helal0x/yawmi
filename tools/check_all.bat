@echo off
rem Manager: one-command full check (no GitHub needed). Run from anywhere:  tools\check_all.bat
rem Steps: generators stable -> filename case -> web typecheck + tests -> mobile pub get + analyze + tests.
rem Details are in ..\_checks\ (created next to the project folder).
setlocal
set PYTHONUTF8=1
set PYTHONIOENCODING=utf-8
cd /d "%~dp0.."
set ROOT=%CD%
if not exist "%ROOT%\..\_checks" mkdir "%ROOT%\..\_checks"
set CK=%ROOT%\..\_checks
set FAILS=0

echo === 1/6 generators
python tools\check_generated.py > "%CK%\generated.txt" 2>&1
if errorlevel 1 (set /a FAILS+=1 & echo FAIL generated - see _checks\generated.txt) else (echo ok)

echo === 2/6 filename case
python .github\scripts\check_filename_case.py > "%CK%\case.txt" 2>&1
if errorlevel 1 (set /a FAILS+=1 & echo FAIL case - see _checks\case.txt) else (echo ok)

pushd web
echo === 3/6 web typecheck
call npm run typecheck > "%CK%\web_typecheck.txt" 2>&1
set RC=%errorlevel%
findstr /c:"error TS" "%CK%\web_typecheck.txt" > nul
if %errorlevel%==0 (set /a FAILS+=1 & echo FAIL typecheck - see _checks\web_typecheck.txt) else (echo ok - no TS errors [exit %RC%])

echo === 4/6 web tests
call npm test > "%CK%\web_test.txt" 2>&1
set RC=%errorlevel%
findstr /c:"Test Files" /c:"Tests " "%CK%\web_test.txt"
findstr /r /c:"Tests .* failed" /c:"Test Files .* failed" "%CK%\web_test.txt" > nul
if %errorlevel%==0 (set /a FAILS+=1 & echo FAIL web tests - see _checks\web_test.txt) else (findstr /c:"passed" "%CK%\web_test.txt" > nul & if errorlevel 1 (set /a FAILS+=1 & echo FAIL web tests: no result line - see _checks\web_test.txt) else (echo ok [npm exit %RC%]))
popd

pushd mobile
echo === 5/6 mobile analyze
call flutter pub get > "%CK%\pub_get.txt" 2>&1
call flutter analyze > "%CK%\analyze.txt" 2>&1
findstr /i /c:"error -" /c:"warning -" "%CK%\analyze.txt" > "%CK%\analyze_errors.txt"
for %%F in ("%CK%\analyze_errors.txt") do if %%~zF GTR 0 (set /a FAILS+=1 & echo FAIL analyze - see _checks\analyze_errors.txt) else (echo ok - no error or warning)

echo === 6/6 mobile tests
call flutter test > "%CK%\flutter_test.txt" 2>&1
findstr /c:"All tests passed" "%CK%\flutter_test.txt"
findstr /c:"All tests passed" "%CK%\flutter_test.txt" > nul
if errorlevel 1 (set /a FAILS+=1 & echo FAIL flutter tests - see _checks\flutter_test.txt)
popd

echo.
if %FAILS%==0 (echo ALL CHECKS PASSED) else (echo %FAILS% CHECK^(S^) FAILED - see %CK%)
endlocal & exit /b %FAILS%
