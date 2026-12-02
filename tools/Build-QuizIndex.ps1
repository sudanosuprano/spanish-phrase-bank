# Rebuilds quizzes/index.json (newest first) so the website's Quizzes tab can list them.
# Usage (from SUDDY-youtube): powershell -NoProfile -ExecutionPolicy Bypass -File spanish\tools\Build-QuizIndex.ps1
# ASCII only on purpose (Windows PowerShell 5.1).

param([string]$BankDir = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding $false
$dir = Join-Path $BankDir 'quizzes'
$items = foreach ($f in (Get-ChildItem $dir -Filter '*.md' | Where-Object { $_.BaseName -match '^\d{4}-\d{2}-\d{2}' } | Sort-Object Name -Descending)) {
    $text = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8)
    $lines = $text -split "`r?`n"
    $title = ($lines | Where-Object { $_ -match '^#\s' } | Select-Object -First 1) -replace '^#\s+', ''
    # First non-heading, non-empty line = the one-line summary (markdown stripped)
    $sum = ($lines | Where-Object { $_.Trim() -and $_ -notmatch '^#' } | Select-Object -First 1)
    $sum = ($sum -replace '\*\*|__|~~|`', '' -replace '\[([^\]]+)\]\([^)]+\)', '$1').Trim()
    if ($sum.Length -gt 220) { $sum = $sum.Substring(0, 217) + '...' }
    [ordered]@{ file = $f.Name; date = $f.BaseName.Substring(0, 10); title = $title; summary = $sum }
}
$json = '[' + ((@($items) | ForEach-Object { (New-Object PSObject -Property $_) | ConvertTo-Json -Compress }) -join ",`n") + "]`n"
[IO.File]::WriteAllText((Join-Path $dir 'index.json'), $json, $utf8)
Write-Output "Quiz index: $(@($items).Count) quizzes"
