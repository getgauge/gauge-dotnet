@echo off

FOR /F "delims=" %%i IN ('dotnet --version') DO set DOTNET_VER=%%i
if "10." == "%DOTNET_VER:~0,3%" goto :net10
if "11." == "%DOTNET_VER:~0,3%" goto :net11

echo "Unsupported .NET version"
goto :eof

:net10
    dotnet bin\net10.0\Gauge.Dotnet.dll %*
    if %errorlevel% neq 0 exit /b %errorlevel%
    goto :eof

:net11
    dotnet bin\net11.0\Gauge.Dotnet.dll %*
    if %errorlevel% neq 0 exit /b %errorlevel%
    goto :eof
