# Adds new phrases to the Spanish phrase bank, skips duplicates,
# and rebuilds the backup document (phrase-bank.md).
#
# Usage (from the SUDDY-youtube folder):
#   powershell -NoProfile -ExecutionPolicy Bypass -File spanish\tools\Add-Phrases.ps1 -NewFile spanish\inbox\new.json
#   powershell -NoProfile -ExecutionPolicy Bypass -File spanish\tools\Add-Phrases.ps1 -RebuildOnly
#
# new.json is a JSON array of objects with these fields:
#   es, en, example, country (array: general|CO|VE|AR|PY), category,
#   type (phrase|fix|swap), optional: youSaid, note, added (YYYY-MM-DD)
#
# This file is ASCII only on purpose: Windows PowerShell 5.1 misreads
# UTF-8 scripts without a BOM, so emoji are built from code points.

param(
    [string]$NewFile,
    [string]$BankDir = (Split-Path -Parent $PSScriptRoot),
    [switch]$RebuildOnly,
    [string]$Title = 'Spanish Phrase Bank'
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$utf8 = New-Object System.Text.UTF8Encoding $false
$bankPath = Join-Path $BankDir 'phrases.json'
$mdPath = Join-Path $BankDir 'phrase-bank.md'
$today = Get-Date -Format 'yyyy-MM-dd'

function Read-JsonArray([string]$path) {
    $list = New-Object System.Collections.ArrayList
    if (-not (Test-Path $path)) { return ,$list }
    $text = [System.IO.File]::ReadAllText((Resolve-Path $path), [System.Text.Encoding]::UTF8)
    if ($text.Trim().Length -eq 0) { return ,$list }
    $parsed = ConvertFrom-Json $text
    foreach ($item in $parsed) { [void]$list.Add($item) }
    return ,$list
}

# Lowercase, strip accents, punctuation and extra spaces, so
# "No pasa nada!" and "no pasa nada" count as the same phrase.
function Get-PhraseKey([string]$s) {
    $d = $s.ToLowerInvariant().Normalize([System.Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $d.ToCharArray()) {
        $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
        if ($cat -eq 'NonSpacingMark') { continue }
        if ([char]::IsLetterOrDigit($ch)) { [void]$sb.Append($ch) } else { [void]$sb.Append(' ') }
    }
    return (($sb.ToString() -replace '\s+', ' ').Trim())
}

function Get-Flag([string]$code) {
    switch ($code) {
        'general' { return [char]::ConvertFromUtf32(0x1F30E) }
        default {
            if ($code -match '^[A-Z]{2}$') {
                return [char]::ConvertFromUtf32(0x1F1E6 + [int][char]$code[0] - 65) +
                       [char]::ConvertFromUtf32(0x1F1E6 + [int][char]$code[1] - 65)
            }
            return $code
        }
    }
}

$countryNames = @{ general = 'General'; CO = 'Colombia'; VE = 'Venezuela'; AR = 'Argentina'; PY = 'Paraguay'; IT = 'Italy'; BR = 'Brazil'; FJ = 'Fiji' }
$knownCategories = @('Cafe', 'Restaurant', 'Gym', 'Meeting someone new', 'Directions', 'Going out / friends',
                     'Work', 'Shopping', 'Travel', 'Food & cooking', 'Basics', 'Everyday sayings')

$bank = Read-JsonArray $bankPath
$byKey = @{}
$maxId = 0
foreach ($p in $bank) {
    $byKey[(Get-PhraseKey $p.es)] = $p
    $n = [int]($p.id -replace '\D', '')
    if ($n -gt $maxId) { $maxId = $n }
}

$added = New-Object System.Collections.ArrayList
$skipped = New-Object System.Collections.ArrayList
$repeats = New-Object System.Collections.ArrayList
$warnings = New-Object System.Collections.ArrayList

if (-not $RebuildOnly) {
    if (-not $NewFile) { throw 'Give -NewFile path\to\new.json, or -RebuildOnly.' }
    $incoming = Read-JsonArray $NewFile
    foreach ($item in $incoming) {
        foreach ($f in 'es', 'en', 'example', 'country', 'category', 'type') {
            if (-not $item.$f) { throw "A phrase is missing '$f': $($item | ConvertTo-Json -Compress)" }
        }
        $item.country = @($item.country)
        $key = Get-PhraseKey $item.es
        if ($key.Length -eq 0) { continue }

        if ($byKey.ContainsKey($key)) {
            $existing = $byKey[$key]
            if ($item.type -eq 'fix' -or $item.type -eq 'swap') {
                # Same mistake again: count it instead of adding a duplicate.
                $times = 1
                if ($existing.PSObject.Properties['times']) { $times = [int]$existing.times }
                $existing | Add-Member -NotePropertyName times -NotePropertyValue ($times + 1) -Force
                $existing | Add-Member -NotePropertyName lastSeen -NotePropertyValue $today -Force
                if ($item.youSaid) { $existing | Add-Member -NotePropertyName youSaid -NotePropertyValue $item.youSaid -Force }
                [void]$repeats.Add($existing)
            } else {
                [void]$skipped.Add($item.es)
            }
            continue
        }

        if ($knownCategories -notcontains (($item.category -replace [char]0x00E9, 'e'))) {
            [void]$warnings.Add("New category '$($item.category)' on '$($item.es)'")
        }
        foreach ($c in $item.country) {
            if (-not $countryNames.ContainsKey($c)) { [void]$warnings.Add("Unusual country code '$c' on '$($item.es)'") }
        }

        $maxId++
        $item | Add-Member -NotePropertyName id -NotePropertyValue ('p{0:D4}' -f $maxId) -Force
        if (-not $item.PSObject.Properties['added'] -or -not $item.added) {
            $item | Add-Member -NotePropertyName added -NotePropertyValue $today -Force
        }
        [void]$bank.Add($item)
        [void]$added.Add($item)
        $byKey[$key] = $item
    }

    # Save the bank: one phrase per line, id first.
    $order = @('id', 'es', 'say', 'en', 'example', 'country', 'category', 'type', 'youSaid', 'note', 'times', 'lastSeen', 'added')
    $lines = foreach ($p in $bank) {
        $o = [ordered]@{}
        foreach ($k in $order) { if ($p.PSObject.Properties[$k] -and $null -ne $p.$k -and $p.$k -ne '') { $o[$k] = $p.$k } }
        $o['country'] = @($p.country)
        (New-Object PSObject -Property $o) | ConvertTo-Json -Compress -Depth 5
    }
    $json = "[`n" + ($lines -join ",`n") + "`n]`n"
    $tmp = "$bankPath.tmp"
    [System.IO.File]::WriteAllText($tmp, $json, $utf8)
    Move-Item -Force $tmp $bankPath
}

# ---------- Rebuild the backup document ----------
$em = [char]0x2014
$md = New-Object System.Text.StringBuilder
[void]$md.AppendLine("# $Title")
[void]$md.AppendLine()
$fixCount = @($bank | Where-Object { $_.type -ne 'phrase' }).Count
[void]$md.AppendLine("Backup copy. $($bank.Count) phrases ($fixCount from my own mistakes). Last updated $today.")
[void]$md.AppendLine('Generated from phrases.json by tools/Add-Phrases.ps1. Do not edit by hand; edit phrases.json and rebuild.')
[void]$md.AppendLine()

$groups = $bank | Group-Object category | Sort-Object Name
foreach ($g in $groups) {
    [void]$md.AppendLine("## $($g.Name) ($($g.Count))")
    [void]$md.AppendLine()
    $sorted = $g.Group | Sort-Object @{ Expression = 'added'; Descending = $true }, @{ Expression = 'id'; Descending = $true }
    foreach ($p in $sorted) {
        $flags = (@($p.country) | ForEach-Object { Get-Flag $_ }) -join ' '
        $tag = ''
        if ($p.type -eq 'fix') { $tag = ' [my mistake]' }
        if ($p.type -eq 'swap') { $tag = ' [instead of Spain/Mexico slang]' }
        if ($p.type -eq 'bonus') { $tag = ' [bonus]' }
        [void]$md.AppendLine("- **$($p.es)** $em $($p.en) $flags$tag")
        if ($p.say) { [void]$md.AppendLine("  - Say it: $($p.say)") }
        [void]$md.AppendLine("  - _$($p.example)_")
        if ($p.youSaid) { [void]$md.AppendLine("  - I said: ~~$($p.youSaid)~~") }
        if ($p.note) { [void]$md.AppendLine("  - $($p.note)") }
        $meta = "Added $($p.added)"
        if ($p.times -gt 1) { $meta += " $em made this mistake $($p.times) times (last $($p.lastSeen))" }
        [void]$md.AppendLine("  - $meta")
    }
    [void]$md.AppendLine()
}
[System.IO.File]::WriteAllText($mdPath, $md.ToString(), $utf8)

# ---------- Report ----------
Write-Output "BANK TOTAL: $($bank.Count)"
Write-Output "ADDED: $($added.Count)"
foreach ($a in $added) { Write-Output "  + [$($a.id)] $($a.category) | $($a.es)" }
Write-Output "SKIPPED (already in bank): $($skipped.Count)"
foreach ($s in $skipped) { Write-Output "  = $s" }
Write-Output "REPEATED MISTAKES: $($repeats.Count)"
foreach ($r in $repeats) { Write-Output "  ! [$($r.id)] $($r.es) (now $($r.times) times)" }
foreach ($w in $warnings) { Write-Output "WARNING: $w" }
