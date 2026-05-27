@echo off
setlocal

rem Run from the functions folder so npm finds package.json
pushd "%~dp0"

rem Write output to a log file
npm run send-local >> "%~dp0\reminder_sender.log" 2>&1

popd
endlocal
