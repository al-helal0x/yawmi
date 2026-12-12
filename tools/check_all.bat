@echo off
rem Manager: one-command full check (no GitHub needed). Run from anywhere:  tools\check_all.bat
rem Steps: generators stable -> filename case -> web typecheck + tests -> mobile pub get + analyze + tests.
rem Results are summarised at the end; details are in ..\_checks\ (created next to the project folder).
setlocal
cd /d "%~dp0.."
set ROOT=%CD%
if not exist "%ROOT%\..\_checks" mkdir "%ROOT%\..\_checks"
set CK=%ROOT%\..\_checks
set FAILS=0

echo === 1/6 generators
python tools\check_generated.py > "%CK%\generated.txt" 2>&1
if errorlevel 1 (set /a FAILS+=1 & echo FAIL generated) else (echo ok)

echo === 2/6 filename case
python .github\scripts\check_filename_case.py > "%CK%\case.txt" 2>&1
if errorlevel 1 (set /a FAILS+=1 & echo FAIL case) else (echo ok)

echo === 3/6 web typecheck
pushd web
call npm run typecheck > "%CK%\web_typecheck.txt" 2>&1
if errorlevel 1 (set /a FAILS+=1 & echo FAIL typecheck) else (echo ok)

echo === 4/6 web tests
call npm test > "%CK%\web_test.txt" 2>&1
if errorlevel 1 (set /a FAILS+=1 & echo FAIL web tests) else (echo ok)
findstr /i "Test Files Tests" "%CK%\web_test.txt"
popd

echo === 5/6 mobile analyze
pushd mobile
call flutter pub get > "%CK%\pub_get.txt" 2>&1
call flutter analyze > "%CK%\analyze.txt" 2>&1
findstr /i /c:"error -" /c:"warning -" "%CK%\analyze.txt" > "%CK%\analyze_errors.txt"
for %%F in ("%CK%\analyze_errors.txt") do if %%~zF GTR 0 (set /a FAILS+=1 & echo FAIL analyze: see _checks\analyze_errors.txt) else (echo ok - no error or warning)

echo === 6/6 mobile tests
call flutter test > "%CK%\flutter_test.txt" 2>&1
findstr /i /c:"All tests passed" /c:"Some tests failed" "%CK%\flutter_test.txt"
findstr /i /c:"All tests passed" "%CK%\flutter_test.txt" > nul
if errorlevel 1 (set /a FAILS+=1 & echo FAIL flutter tests)
popd

echo.
if %FAILS%==0 (echo ALL CHECKS PASSED) else (echo %FAILS% CHECK^(S^) FAILED - see %CK%)
endlocal & exit /b %FAILS%
