@echo off
setlocal
cd /d "%~dp0"

if not exist "android\key.properties" (
  echo [ERROR] android\key.properties not found.
  echo Create your release keystore first and copy android\key.properties.example to android\key.properties.
  exit /b 1
)

where flutter >nul 2>nul
if errorlevel 1 (
  echo [ERROR] Flutter is not available in PATH.
  exit /b 1
)

echo === Cleaning project ===
call flutter clean || exit /b 1
if exist .dart_tool rmdir /s /q .dart_tool
if exist build rmdir /s /q build

echo === Resolving dependencies ===
call flutter pub get || exit /b 1

echo === Building release Android App Bundle ===
call flutter build appbundle --release || exit /b 1

echo.
echo DONE.
echo AAB is in: build\app\outputs\bundle\release\app-release.aab
endlocal
