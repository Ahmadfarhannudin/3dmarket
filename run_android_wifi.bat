@echo off
setlocal
set "DEVICE=192.168.101.4:35861"

echo Starting ADB server...
adb start-server || goto :adb_error

echo Connecting to %DEVICE%...
adb connect %DEVICE% || goto :connect_error

for /f "delims=" %%S in ('adb -s %DEVICE% get-state 2^>nul') do set "STATE=%%S"
if /I not "%STATE%"=="device" goto :device_error

echo Device ready: %DEVICE%
flutter run -d %DEVICE%
exit /b %errorlevel%

:adb_error
echo ADB server failed to start.
exit /b 1

:connect_error
echo Could not connect to %DEVICE%.
echo Check Wireless debugging and same Wi-Fi network.
exit /b 1

:device_error
echo Device %DEVICE% is not ready. Current state: %STATE%
echo Check Wireless debugging and IP/port, then retry.
exit /b 1
