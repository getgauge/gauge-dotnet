param(
    [Parameter(Position = 0)]
    [string]$Task
)

$ErrorActionPreference = 'Stop'
$tasks = @('build', 'test', 'package')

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

function Invoke-Build {
    Invoke-CheckedCommand 'dotnet' @('build', '-c', 'Release')
}

function Invoke-Test {
    Invoke-CheckedCommand 'dotnet' @('test', '-c', 'Debug', 'Gauge.CSharp.Lib.UnitTests\Gauge.CSharp.Lib.UnitTests.csproj')
}

function Invoke-Package {
    $artifactsPath = Join-Path $PSScriptRoot 'artifacts'
    
    if (Test-Path -LiteralPath $artifactsPath) {
        Remove-Item -LiteralPath $artifactsPath -Recurse -Force
    }

    Invoke-CheckedCommand 'dotnet' @('pack', '-c', 'Release', '-o', '.\artifacts', '.\Gauge.CSharp.Lib\Gauge.CSharp.Lib.csproj')
}

try {
    if (-not $Task -or $Task -notin $tasks) {
        Write-Output 'Options: [build | test | package]'
        exit 0
    }

    Push-Location -LiteralPath $PSScriptRoot
    try {
        switch ($Task) {
            'build' { Invoke-Build }
            'test' { Invoke-Test }
            'package' { Invoke-Package }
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