@echo off
rem One-time: applies database migrations to the hosted Supabase project in .env.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tool\setup_backend.ps1" %*
