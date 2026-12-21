$ErrorActionPreference = 'Stop'
$goFiles = Get-ChildItem -Path . -Recurse -File -Filter '*.go' |
    Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } |
    ForEach-Object { $_.FullName }

if ($goFiles.Count -eq 0) {
    Write-Host 'No Go files found.'
    exit 0
}

$unformatted = gofmt -l $goFiles
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

if ($unformatted) {
    Write-Error "These files need gofmt:`n$($unformatted -join "`n")"
    exit 1
}

Write-Host 'All Go files are formatted.'
