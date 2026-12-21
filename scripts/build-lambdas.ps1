$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$distPath = Join-Path $repoRoot 'dist'
$stagingRoot = Join-Path $distPath '.staging'
$targets = @{
    webhook = 'cmd/webhook'
    metrics = 'cmd/metrics'
    'database-bootstrap' = 'cmd/database-bootstrap'
}

New-Item -ItemType Directory -Force -Path $distPath, $stagingRoot | Out-Null
$originalGoOs = $env:GOOS
$originalGoArch = $env:GOARCH
$originalCgoEnabled = $env:CGO_ENABLED

try {
    $env:GOOS = 'linux'
    $env:GOARCH = 'arm64'
    $env:CGO_ENABLED = '0'

    foreach ($target in $targets.GetEnumerator()) {
        $targetStage = Join-Path $stagingRoot $target.Key
        New-Item -ItemType Directory -Force -Path $targetStage | Out-Null
        $bootstrapPath = Join-Path $targetStage 'bootstrap'
        $zipPath = Join-Path $distPath "$($target.Key).zip"

        go build -tags lambda.norpc -o $bootstrapPath "./$($target.Value)"
        if ($LASTEXITCODE -ne 0) {
            throw "Go build failed for $($target.Key)."
        }

        if (Test-Path -LiteralPath $zipPath) {
            Remove-Item -LiteralPath $zipPath -Force
        }
        Push-Location $targetStage
        try {
            Compress-Archive -Path 'bootstrap' -DestinationPath $zipPath -Force
        }
        finally {
            Pop-Location
        }
        Write-Host "Built $zipPath"
    }
}
finally {
    $env:GOOS = $originalGoOs
    $env:GOARCH = $originalGoArch
    $env:CGO_ENABLED = $originalCgoEnabled
}
