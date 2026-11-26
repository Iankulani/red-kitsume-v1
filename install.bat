@echo off
REM ============================================================================
REM RED-KITSUME-V1 - Windows Installation Script
REM ============================================================================
setlocal EnableDelayedExpansion
cd /d "%~dp0"

echo.
echo ============================================================================
echo   RED-KITSUME-V1 - Windows Installation
echo   Advanced Cyber Security Threat Detection Tool
echo ============================================================================
echo.

REM ---- Check Python ----
echo [*] Checking for Python 3.9+...
python --version >nul 2>&1
if errorlevel 1 (
    echo [X] Python not found on PATH.
    echo     Install Python 3.9+ from https://www.python.org/downloads/
    echo     Make sure to check "Add Python to PATH" during install.
    pause
    exit /b 1
)

for /f "tokens=2" %%v in ('python --version 2^>^&1') do set PYVER=%%v
echo [OK] Python %PYVER% detected.

REM ---- Check pip ----
echo [*] Checking pip...
python -m pip --version >nul 2>&1
if errorlevel 1 (
    echo [X] pip not available.
    pause
    exit /b 1
)
echo [OK] pip available.

REM ---- Create virtual environment ----
echo [*] Creating virtual environment...
if not exist ".venv" (
    python -m venv .venv
    if errorlevel 1 (
        echo [X] Failed to create virtual environment.
        pause
        exit /b 1
    )
    echo [OK] Virtual environment created at .venv\
) else (
    echo [!] Virtual environment already exists - reusing.
)

REM ---- Activate venv ----
call .venv\Scripts\activate.bat
if errorlevel 1 (
    echo [X] Failed to activate virtual environment.
    pause
    exit /b 1
)

REM ---- Upgrade pip ----
echo [*] Upgrading pip, setuptools, wheel...
python -m pip install --quiet --upgrade pip setuptools wheel
echo [OK] pip upgraded.

REM ---- Install Python dependencies ----
echo [*] Installing Python dependencies...
if not exist "requirements.txt" (
    echo [X] requirements.txt not found.
    pause
    exit /b 1
)
python -m pip install -r requirements.txt
if errorlevel 1 (
    echo [X] Failed to install Python dependencies.
    echo     Try running: python -m pip install --upgrade pip
    pause
    exit /b 1
)
echo [OK] Python dependencies installed.

REM ---- Create config directories ----
echo [*] Setting up configuration directories...
if not exist ".red_kitsume" mkdir ".red_kitsume"
if not exist "red_kitsume_reports" mkdir "red_kitsume_reports"
if not exist "red_kitsume_reports\scans" mkdir "red_kitsume_reports\scans"
if not exist "red_kitsume_reports\blocked" mkdir "red_kitsume_reports\blocked"
if not exist "red_kitsume_reports\graphics" mkdir "red_kitsume_reports\graphics"
if not exist "red_kitsume_reports\alerts" mkdir "red_kitsume_reports\alerts"
if not exist "red_kitsume_temp" mkdir "red_kitsume_temp"

if not exist ".red_kitsume\config.json" (
    if exist "config.example.json" (
        copy /Y "config.example.json" ".red_kitsume\config.json" >nul
        echo [OK] Config created from config.example.json
    ) else (
        (
            echo {
            echo     "discord": { "enabled": false, "token": "", "channel_id": "", "admin_role": "Admin" },
            echo     "telegram": { "enabled": false, "token": "", "chat_id": "" },
            echo     "slack": { "enabled": false, "bot_token": "", "app_token": "", "channel_id": "" },
            echo     "google_chat": { "enabled": false, "credentials": "", "space_id": "" },
            echo     "web": { "enabled": true, "host": "0.0.0.0", "port": 8080, "secret_key": "" },
            echo     "detection": { "auto_block_threshold": 5, "scan_timeout": 30, "monitoring_duration": 60, "threat_sensitivity": "medium", "enable_real_time_monitoring": true, "enable_packet_capture": false },
            echo     "reports": { "format": "both", "generate_graphics": true, "auto_generate": true },
            echo     "notifications": { "critical": true, "high": true, "medium": false }
            echo }
        ) > ".red_kitsume\config.json"
        echo [OK] Default config created.
    )
    echo [!] Edit .red_kitsume\config.json to add your bot tokens.
) else (
    echo [!] Config already exists - leaving untouched.
)

REM ---- Verify dependencies ----
echo.
echo [*] Verifying dependencies...
python requirements-check.py
if errorlevel 1 (
    echo [!] Some dependencies may be missing. See warnings above.
)

REM ---- Run tests ----
echo.
echo [*] Running command test suite...
python test-commands.py
if errorlevel 1 (
    echo [!] Some tests failed. See warnings above.
)

REM ---- Summary ----
echo.
echo ============================================================================
echo   Installation Complete!
echo ============================================================================
echo.
echo Next steps:
echo   1. Activate venv:  .venv\Scripts\activate.bat
echo   2. Edit config:    notepad .red_kitsume\config.json
echo   3. Run CLI:        python red_kitsume.py --help
echo   4. Run web:        python red_kitsume.py web --port 8080
echo.
echo NOTE: Packet capture (scapy) on Windows requires Npcap:
echo       https://npcap.com/#download
echo       Install with "WinPcap API-compatible Mode".
echo.

pause
endlocal
