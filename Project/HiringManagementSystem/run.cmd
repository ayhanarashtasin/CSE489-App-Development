@echo off
rem Runs the app on an attached Android phone or emulator. See tool\run_android.ps1.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tool\run_android.ps1" %*
