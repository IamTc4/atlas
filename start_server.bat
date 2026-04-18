@echo off
:: ============================================================
:: start_server.bat — One-click server startup for Swasthya Saathi
:: Run this on YOUR PC to expose the backend to the internet via ngrok
:: ============================================================

title Swasthya Saathi Server

echo.
echo  ============================================
echo   SWASTHYA SAATHI — Starting Server
echo  ============================================
echo.

:: Step 1: Check Python
python --version >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Python not found. Install from https://python.org
    pause
    exit /b
)

:: Step 2: Check ngrok
ngrok version >nul 2>&1
if errorlevel 1 (
    echo [WARN] ngrok not found.
    echo Download from https://ngrok.com/download
    echo After download, run: ngrok config add-authtoken YOUR_TOKEN
    echo.
)

:: Step 3: Change to backend directory
cd /d "%~dp0swasthya-saathi-backend"

:: Step 4: Install dependencies
if "%1"=="--force" (
    echo [1/4] Force checking dependencies...
    python -m pip install -r requirements.txt -q
    python -m pip install bcrypt sentry-sdk[fastapi] twilio python-dotenv -q
    echo locked > deps.install.lock
) else if not exist deps.install.lock (
    echo [1/4] Checking dependencies... This may take 3-4 mins for torch.
    python -m pip install -r requirements.txt -q
    python -m pip install bcrypt sentry-sdk[fastapi] twilio python-dotenv -q
    echo locked > deps.install.lock
) else (
    echo [1/4] Skipping dependency check. Use .\start_server.bat --force to update.
)

:: Step 6: Start backend in background
echo [3/4] Starting FastAPI backend on port 8000...
start "Swasthya Saathi Backend" cmd /k "python -m uvicorn main:app --host 0.0.0.0 --port 8000 --workers 2 --reload"

:: Wait for backend to be ready
timeout /t 4 /nobreak >nul

:: Step 7: Start ngrok to expose port 8000
echo [4/4] Starting ngrok tunnel...
echo.
echo  Your public URL will appear below.
echo  Copy the https:// URL and paste it in .env as NGROK_URL=
echo  Also share this URL with your friend (voice agent server).
echo.

:: Try to find static domain in .env
set NGROK_DOMAIN=
for /f "tokens=2 delims==" %%a in ('findstr /C:"NGROK_DOMAIN=" .env') do set NGROK_DOMAIN=%%a

if "%NGROK_DOMAIN%"=="" (
    start "ngrok Tunnel" cmd /k "ngrok http 8000 --log=stdout"
) else (
    echo [INFO] Using static domain: %NGROK_DOMAIN%
    start "ngrok Tunnel" cmd /k "ngrok http --url=%NGROK_DOMAIN% 8000 --log=stdout"
)

:: Detect LAN IP
for /f "tokens=2 delims=:" %%i in ('ipconfig ^| findstr /i "IPv4" ^| findstr /v "169.254"') do (
    set LAN_IP=%%i
    goto :foundip
)
:foundip
set LAN_IP=%LAN_IP: =%

:: Wait and then open browser
timeout /t 3 /nobreak >nul
start http://localhost:8000/dashboard
start http://localhost:8000/docs

echo.
echo  ============================================
echo   BACKEND RUNNING
echo   Local:      http://localhost:8000
echo   LAN (Share): http://%LAN_IP%:8000
echo   Dashboard:   http://localhost:8000/dashboard
echo   API docs:    http://localhost:8000/docs
echo.
echo   TELL YOUR FRIEND to open:
echo   http://%LAN_IP%:8000/dashboard
echo.
echo   Flutter app IP (swasthya_api_service.dart):
echo   static const String _serverIp = '%LAN_IP%';
echo  ============================================
echo.
echo  Press Ctrl+C in each window to stop.
echo.
pause
