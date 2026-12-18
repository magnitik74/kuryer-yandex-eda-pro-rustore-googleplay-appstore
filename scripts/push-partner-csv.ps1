param(
    [string]$CsvPath = "",
    [string]$AdminToken = $env:EDA_ADMIN_TOKEN,
    [string]$BaseUrl = "https://eda.191.217.231.15.sslip.io"
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($CsvPath)) {
    $dlDir = Join-Path $env:USERPROFILE "Downloads"
    $latest = Get-ChildItem -Path $dlDir -Filter "leads_report_*.csv" -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if (-not $latest) {
        throw "No leads_report_*.csv found in $dlDir. Pass -CsvPath explicitly."
    }
    $CsvPath = $latest.FullName
}

if (-not (Test-Path $CsvPath)) {
    throw "CSV file not found: $CsvPath"
}

if ([string]::IsNullOrWhiteSpace($AdminToken)) {
    throw "Set EDA_ADMIN_TOKEN environment variable or pass -AdminToken <token>."
}

Write-Host "Uploading CSV: $CsvPath"
Write-Host "Target: $BaseUrl/v1/admin/import-csv"

$response = & curl.exe --noproxy "*" -sS --max-time 30 `
    -X POST "$BaseUrl/v1/admin/import-csv" `
    -H "X-Admin-Token: $AdminToken" `
    -H "Content-Type: text/csv; charset=utf-8" `
    --data-binary "@$CsvPath"

if ($LASTEXITCODE -ne 0) {
    throw "curl failed with exit code $LASTEXITCODE"
}

Write-Host "Response: $response"
