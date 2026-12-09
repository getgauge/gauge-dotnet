#!/bin/sh

command -v $dotnet >/dev/null 2>&1 || { echo >&2 "dotnet is not installed, aborting."; exit 1; }

case "$(dotnet --version)" in
  10.*) dotnet bin/net10.0/Gauge.Dotnet.dll $@ ;;
  11.*) dotnet bin/net11.0/Gauge.Dotnet.dll $@ ;;
  *) echo "Unsupported .NET version"; exit 1 ;;
esac
