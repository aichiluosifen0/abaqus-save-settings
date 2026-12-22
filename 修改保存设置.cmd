@echo off
setlocal
set "script=%~dp0AbaqusSave.ps1"
if not exist "%script%" set "script=%LOCALAPPDATA%\AbaqusSave\AbaqusSave.ps1"
if not exist "%script%" (
  echo AbaqusSave.ps1 is missing. Extract both files into the same folder.
  pause
  exit /b 1
)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%script%" %*
if errorlevel 1 (
  echo Settings were not applied. Check the message above.
  pause
  exit /b 1
)
exit /b 0