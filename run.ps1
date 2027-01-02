param(
    [Parameter(Position = 0)]
    [string]$Task
)

$ErrorActionPreference = 'Stop'
$tasks = @('build', 'test', 'package', 'install', 'uninstall', 'forceinstall')

function Assert-CommandAvailable {
    param([string]$Name)

    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "$Name is not installed, aborting."
    }
}

function Invoke-CheckedCommand {
    param(
        [string]$Name,
        [string[]]$Arguments
    )

    Assert-CommandAvailable $Name
    & $Name @Arguments
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        $exception = [System.Exception]::new("$Name failed with exit code $exitCode.")
        $exception.Data['ExitCode'] = $exitCode
        throw $exception
    }
}

function Get-RunnerVersion {
    $manifestPath = Join-Path $PSScriptRoot 'src\dotnet.json'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if (-not $manifest.version) {
        throw "The version field is missing from $manifestPath."
    }
    return $manifest.version
}

function Invoke-Build {
    Invoke-CheckedCommand 'dotnet' @('build', '-c', 'Release')
}

function Invoke-Test {
    $testProjects = @(
        'test\Gauge.Dotnet.UnitTests.csproj',
        'integration-test\Gauge.Dotnet.IntegrationTests.csproj'
    )

    foreach ($project in $testProjects) {
        Invoke-CheckedCommand 'dotnet' @('test', '--no-build', '-c', 'Release', $project)
    }
}

function Invoke-Package {
    $deployPath = Join-Path $PSScriptRoot 'deploy'
    $artifactsPath = Join-Path $PSScriptRoot 'artifacts'
    $version = Get-RunnerVersion
    
    foreach ($path in @($deployPath, $artifactsPath)) {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Recurse -Force
        }
    }

    Invoke-CheckedCommand 'dotnet' @('publish', '-c', 'Release', '-o', '.\deploy\bin\net8.0', 'src\Gauge.Dotnet.csproj', '-f', 'net9.0')
    Invoke-CheckedCommand 'dotnet' @('publish', '-c', 'Release', '-o', '.\deploy\bin\net9.0', 'src\Gauge.Dotnet.csproj', '-f', 'net9.0')
    Invoke-CheckedCommand 'dotnet' @('publish', '-c', 'Release', '-o', '.\deploy\bin\net10.0', 'src\Gauge.Dotnet.csproj', '-f', 'net10.0')

    Copy-Item -LiteralPath 'src\launcher.sh' -Destination $deployPath
    Copy-Item -LiteralPath 'src\launcher.cmd' -Destination $deployPath
    Copy-Item -LiteralPath 'src\dotnet.json' -Destination $deployPath

    New-Item -ItemType Directory -Path $artifactsPath | Out-Null

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archivePath = Join-Path $artifactsPath "gauge-dotnet-$version.zip"
    [System.IO.Compression.ZipFile]::CreateFromDirectory($deployPath, $archivePath)
}

function Invoke-Install {
    Invoke-Package
    $version = Get-RunnerVersion
    Invoke-CheckedCommand 'gauge' @('install', 'dotnet', '-f', ".\artifacts\gauge-dotnet-$version.zip")
}

function Invoke-Uninstall {
    $version = Get-RunnerVersion
    Invoke-CheckedCommand 'gauge' @('uninstall', 'dotnet', '-v', $version)
}

try {
    if (-not $Task -or $Task -notin $tasks) {
        Write-Output 'Options: [build | test | package | install | uninstall | forceinstall]'
        exit 0
    }

    Push-Location -LiteralPath $PSScriptRoot
    try {
        switch ($Task) {
            'build' { Invoke-Build }
            'test' { Invoke-Test }
            'package' { Invoke-Package }
            'install' { Invoke-Install }
            'uninstall' { Invoke-Uninstall }
            'forceinstall' {
                Invoke-Uninstall
                Invoke-Install
            }
        }
    }
    finally {
        Pop-Location
    }
}
catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    if ($_.Exception.Data.Contains('ExitCode')) {
        exit [int]$_.Exception.Data['ExitCode']
    }
    exit 1
}