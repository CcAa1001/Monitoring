@echo off
setlocal EnableExtensions DisableDelayedExpansion
pushd "%~dp0" || exit /b 1
set "RESULT=1"
set "NODEDIR="
set "RUNDIR="
set "DIST=node-v24.24.0-win-x64"
set "SHA=97cde0e6f2bfc44422cdb37ea507ca06f257b8bd70852ee532d44684e46561fc"
if not exist "deploy.cjs" goto missing
if not exist "build\web\main.dart.js" goto missing
if not exist "firebase.json" goto missing
if not exist "%SystemRoot%\System32\tar.exe" goto oldwindows
if exist "%DIST%.zip" goto verify
echo Mengunduh Node.js portabel dari nodejs.org ...
"%SystemRoot%\System32\curl.exe" -fSL --retry 2 -o "%DIST%.zip.part" "https://nodejs.org/dist/v24.24.0/%DIST%.zip"
if errorlevel 1 goto downloaderror
move /Y "%DIST%.zip.part" "%DIST%.zip" >nul || goto downloaderror
:verify
echo Memeriksa Node.js portabel ...
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; if ((Get-FileHash -Algorithm SHA256 -LiteralPath ($env:DIST+'.zip')).Hash -ne $env:SHA) {exit 1}"
if errorlevel 1 goto damaged
set "RUNDIR=%TEMP%\Monitoring-%RANDOM%-%RANDOM%"
mkdir "%RUNDIR%" || goto failed
"%SystemRoot%\System32\tar.exe" -xf "%DIST%.zip" -C "%RUNDIR%"
if errorlevel 1 goto failed
set "NODEDIR=%RUNDIR%\%DIST%"
set "PATH=%NODEDIR%;%PATH%"
if not exist "%NODEDIR%\node.exe" goto failed
if not exist "%NODEDIR%\npx.cmd" goto failed
if /I "%~1"=="--check" goto check
echo Monitoring 0.2.2 - Firebase Hosting
echo Masuk dengan akun Google yang memiliki izin untuk monitoring-app-web.
"%NODEDIR%\node.exe" deploy.cjs
set "RESULT=%ERRORLEVEL%"
goto finish
:check
"%NODEDIR%\node.exe" deploy.cjs --check
if errorlevel 1 goto failed
"%NODEDIR%\node.exe" -e "const r=require('node:child_process').spawnSync('npx',['--yes','firebase-tools@15.40.0','--version'],{shell:true,stdio:'inherit'});process.exit(r.status===0?0:1)"
set "RESULT=%ERRORLEVEL%"
goto finish
:missing
echo Ekstrak seluruh ZIP. Pastikan deploy.cjs dan folder build berada di samping berkas ini.
goto finish
:oldwindows
echo Gunakan Windows 10 atau 11 x64 dengan tar.exe dari Windows.
goto finish
:downloaderror
echo Unduhan gagal. Periksa koneksi lalu coba lagi.
goto finish
:damaged
echo Verifikasi gagal. Ekstrak kembali paket asli.
goto finish
:failed
echo Node.js portabel gagal disiapkan. Periksa ruang dan izin folder sementara.
:finish
if defined NODEDIR if exist "%NODEDIR%\node.exe" rmdir /s /q "%NODEDIR%"
if defined RUNDIR if exist "%RUNDIR%" rmdir "%RUNDIR%" 2>nul
if not "%RESULT%"=="0" echo Proses belum selesai. Periksa pesan di atas.
popd
if /I not "%~1"=="--check" pause
exit /b %RESULT%
