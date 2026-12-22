@echo off
where gradle >nul 2>nul
if errorlevel 1 (
    echo Gradle 8.7 is required on PATH. Install Gradle and JDK 17 first.
    exit /b 1
)
call gradle %*
exit /b %ERRORLEVEL%
