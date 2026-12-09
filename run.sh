#!/bin/bash

function checkCommand() {
    command -v $1 >/dev/null 2>&1 || { echo >&2 "$1 is not installed, aborting."; exit 1; }
}

function build() {
    checkCommand "dotnet"
    dotnet build -c Debug
}

function buildIntegrationTestProjects() {
    checkCommand "dotnet"
    rm -rf test-pack || return $?

    dotnet pack -c Release -o test-pack src/Gauge.CSharp.Lib/Gauge.CSharp.Lib.csproj || return $?
    dotnet build -c Release -o ./_testdata/SampleDllReference/libs -p:GaugeCSharpLibVersion=$(version) ./_testdata/ReferenceDllProject/ReferenceDll.csproj || return $?
    dotnet build -c Release -p:GaugeCSharpLibVersion=$(version) ./_testdata/ReferenceProject/ReferenceProject.csproj || return $?
    dotnet publish -c Release -o ./_testdata/Sample/gauge_bin -p:GaugeCSharpLibVersion=$(version) ./_testdata/Sample/IntegrationTestSample.csproj || return $?
    dotnet publish -c Release -o ./_testdata/SampleDllReference/gauge_bin -p:GaugeCSharpLibVersion=$(version) ./_testdata/SampleDllReference/IntegrationTestSampleDllReference.csproj || return $?
    dotnet publish -c Release -o ./_testdata/SampleProjectReference/gauge_bin -p:GaugeCSharpLibVersion=$(version) ./_testdata/SampleProjectReference/IntegrationTestSampleProjectReference.csproj
}

function test() {
    checkCommand "dotnet"
    buildIntegrationTestProjects || exit $?

    dotnet test --no-build -c Debug test/Gauge.Dotnet.UnitTests/Gauge.Dotnet.UnitTests.csproj
    
    # Only the last command's exit code is honored unless we exit early
    testExit=$?
    if [ $testExit -gt 0 ]; then exit $testExit; fi

    dotnet test --no-build -c Debug test/Gauge.CSharp.Lib.UnitTests/Gauge.CSharp.Lib.UnitTests.csproj
    
    # Only the last command's exit code is honored unless we exit early
    testExit=$?
    if [ $testExit -gt 0 ]; then exit $testExit; fi
    
    dotnet test --no-build -c Debug integration-test/Gauge.Dotnet.IntegrationTests.csproj
}

function version() {
    checkCommand "jq"
    echo `cat src/dotnet.json | jq -r .version`
}

function package() {
    checkCommand "dotnet"
    checkCommand "zip"
    rm -rf deploy artifacts
    dotnet publish -c release -o ./deploy/bin/net10.0 src/Gauge.Dotnet/Gauge.Dotnet.csproj -f net10.0
    dotnet publish -c release -o ./deploy/bin/net11.0 src/Gauge.Dotnet/Gauge.Dotnet.csproj -f net11.0
    cp src/launcher.sh deploy
    cp src/launcher.cmd deploy
    cp src/dotnet.json deploy
    mkdir -p artifacts
    dotnet pack -c release -o artifacts src/Gauge.CSharp.Lib/Gauge.CSharp.Lib.csproj
    (export version=$(version) && cd deploy && zip -r ../artifacts/gauge-dotnet-$version.zip .)
}

function install() {
    package
    gauge install dotnet -f ./artifacts/gauge-dotnet-$(version).zip
}

function uninstall() {
    gauge uninstall dotnet -v $(version)
}

function forceinstall() {
    uninstall
    install
}

tasks=(build test package install uninstall forceinstall)
if [[ " ${tasks[@]} " =~ " $1 " ]]; then
    $1
    exit $?
fi

echo Options: [build \| test \| package \| install \| uninstall \| forceinstall]

