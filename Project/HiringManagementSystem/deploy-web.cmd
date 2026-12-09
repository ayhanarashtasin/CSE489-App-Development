@echo off
rem Publishes the public application form site to Vercel. See tool\deploy_web.ps1.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tool\deploy_web.ps1" %*
