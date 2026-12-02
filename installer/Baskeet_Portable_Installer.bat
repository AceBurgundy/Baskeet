@echo off
setlocal EnableExtensions

title Baskeet Portable Installer v1.0.0

set "APP_VERSION=v1.0.0"
set "ZIP_NAME=Baskeet_Portable_v1.0.0_win_x64.zip"
set "DOWNLOAD_URL=https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling/releases/download/%APP_VERSION%/%ZIP_NAME%"
set "TARGET_DIR="
set "NO_LAUNCH=0"

:parse_args
if "%~1"=="" goto after_args
if /I "%~1"=="--target" (
    set "TARGET_DIR=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--no-launch" (
    set "NO_LAUNCH=1"
    shift
    goto parse_args
)
shift
goto parse_args
:after_args

echo ============================================================
echo   Baskeet - Batch Video Trimming and Labelling (%APP_VERSION%)
echo   Portable Extractor ^& Launcher
echo ============================================================
echo.

if not defined TARGET_DIR (
    echo Choose destination folder in the popup dialog ^(or Cancel to extract into .\Baskeet_Portable^)...
    for /f "usebackq delims=" %%I in (`powershell -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.FolderBrowserDialog; $f.Description = 'Choose folder to extract Baskeet Portable'; if ($f.ShowDialog() -eq 'OK') { Write-Output $f.SelectedPath }"`) do (
        set "TARGET_DIR=%%I\Baskeet_Portable"
    )
)

if not defined TARGET_DIR (
    set "TARGET_DIR=%~dp0Baskeet_Portable"
)

echo Target Folder: "%TARGET_DIR%"
if not exist "%TARGET_DIR%" mkdir "%TARGET_DIR%"

set "LOCAL_ZIP=%~dp0%ZIP_NAME%"
set "LOCAL_ZIP_ALT=%~dp0output\%ZIP_NAME%"
set "TEMP_ZIP=%TEMP%\baskeet_portable_%RANDOM%.zip"
set "USE_ZIP="

if exist "%LOCAL_ZIP%" (
    echo Found local archive: "%LOCAL_ZIP%"
    set "USE_ZIP=%LOCAL_ZIP%"
) else if exist "%LOCAL_ZIP_ALT%" (
    echo Found local archive: "%LOCAL_ZIP_ALT%"
    set "USE_ZIP=%LOCAL_ZIP_ALT%"
) else (
    echo Downloading %ZIP_NAME% from GitHub Releases...
    curl.exe -L --fail --progress-bar "%DOWNLOAD_URL%" -o "%TEMP_ZIP%"
    if errorlevel 1 (
        echo.
        echo [ERROR] Failed to download portable archive from:
        echo   %DOWNLOAD_URL%
        if "%NO_LAUNCH%"=="0" pause
        exit /b 1
    )
    set "USE_ZIP=%TEMP_ZIP%"
)

echo Extracting portable files to "%TARGET_DIR%"...
"%SystemRoot%\System32\tar.exe" -xf "%USE_ZIP%" -C "%TARGET_DIR%"
if errorlevel 1 (
    echo [ERROR] Failed to extract archive.
    if exist "%TEMP_ZIP%" del /f /q "%TEMP_ZIP%"
    if "%NO_LAUNCH%"=="0" pause
    exit /b 1
)

if exist "%TEMP_ZIP%" del /f /q "%TEMP_ZIP%"

if not exist "%TARGET_DIR%\baskeet.exe" (
    echo [ERROR] baskeet.exe was not found after extraction.
    if "%NO_LAUNCH%"=="0" pause
    exit /b 1
)

> "%TARGET_DIR%\Launch_Baskeet.bat" (
    echo @echo off
    echo start "" "%%~dp0baskeet.exe"
)

echo.
echo [SUCCESS] Baskeet Portable is ready at:
echo   "%TARGET_DIR%\baskeet.exe"
echo.

if "%NO_LAUNCH%"=="0" (
    echo Launching Baskeet...
    start "" "%TARGET_DIR%\baskeet.exe"
)

endlocal
exit /b 0
