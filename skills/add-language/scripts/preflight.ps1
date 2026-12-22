<#
.SYNOPSIS
  Read-only preflight for adding a language: finds every place the code is still Hindi-specific
  (a language registry would not need them) and checks the shipped-language plumbing.
.DESCRIPTION
  Prints each hit as file:line so the agent can see exactly what must be generalized before language #3.
  Changes nothing. Exit 0 = nothing Hindi-specific left (generalization has landed); exit 1 = spots remain.
.EXAMPLE
  powershell -NoProfile -File preflight.ps1 -Root C:\Users\arcsini\symphony\whatdate-folder
#>
param([string]$Root = (Get-Location).Path)
Set-Location $Root
if (-not (Test-Path 'app\src\main\java\com\whatdate\ui\AppLanguages.kt')) { Write-Error "Not a WhatDate root: $Root"; exit 2 }
if (-not (Get-Command rg -ErrorAction SilentlyContinue)) { Write-Error 'ripgrep (rg) is required'; exit 2 }

$scopes = @('app/src/main', 'shared/src/commonMain', 'windowsApp/src/main')
# NOTE: patterns use \x22 for a double quote. PowerShell strips embedded quotes when passing arguments to rg,
# which silently turns "hi" into hi and matches 'hide', 'this' ... (found the hard way).
$checks = @(
    @{ Name = 'Boolean language switch in EngineLocale and callers (isHindi / hindi: Boolean)'; Pattern = 'isHindi\(|hindi: Boolean|hindi = ' },
    @{ Name = 'Hard-coded Hindi tag/locale lookups';                                          Pattern = 'forLanguageTag\(\x22hi\x22\)|startsWith\(\x22hi\x22\)|== \x22hi\x22|equals\(\x22hi\x22|language\.equals\(\x22hi\x22' },
    @{ Name = 'Hindi-only text objects (each needs a counterpart per new language)';          Pattern = '^\s*(internal |public )?object Hindi\w+' },
    @{ Name = 'Devanagari literals in Kotlin (translation tables; review, do not remove)';    Pattern = '[\u0900-\u097F]'; Summarize = $true }
)

function Invoke-Rg([string]$pattern) {
    $out = & rg -n --no-heading -g '*.kt' -g '!**/build/**' -e $pattern @scopes 2>&1
    # rg: 0 = matches, 1 = no matches, 2 = error. An error must never read as "none".
    if ($LASTEXITCODE -ge 2) { Write-Error "rg failed for pattern [$pattern]: $out"; exit 2 }
    if ($LASTEXITCODE -eq 1) { return @() }
    return @($out)
}

$total = 0
foreach ($c in $checks) {
    Write-Output ""
    Write-Output "== $($c.Name)"
    $hits = Invoke-Rg $c.Pattern
    if ($hits.Count -eq 0) { Write-Output '   none'; continue }
    if ($c.Summarize) {
        $hits | ForEach-Object { ($_ -split ':', 3)[0] } | Group-Object | Sort-Object Count -Descending |
            ForEach-Object { Write-Output ("   {0,5}  {1}" -f $_.Count, $_.Name) }
    } else {
        Write-Output "   ($($hits.Count) hit(s))"
        $hits | ForEach-Object { Write-Output "   $_" }
        $total += $hits.Count
    }
}

Write-Output ""
Write-Output "== Shipped-language plumbing"
$al = Get-Content 'app\src\main\java\com\whatdate\ui\AppLanguages.kt' -Raw -Encoding UTF8
$start = $al.IndexOf('val SHIPPED')
if ($start -lt 0) { Write-Error 'val SHIPPED not found in AppLanguages.kt'; exit 2 }
$end = $al.IndexOf('val PSEUDO', $start)
if ($end -lt 0) { $end = [Math]::Min($start + 600, $al.Length) }
$seg = $al.Substring($start, $end - $start)
$shipped = @([regex]::Matches($seg, 'Choice\("([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
Write-Output "   AppLanguages.SHIPPED tags: $($shipped -join ', ')"
foreach ($t in $shipped) {
    if ($t -eq 'en') { continue }
    $parts = $t -split '-'
    $q = if ($parts.Count -ge 2 -and $parts[1].Length -eq 2) { "$($parts[0])-r$($parts[1].ToUpper())" } else { $parts[0] }
    $dir = "app\src\main\res\values-$q"
    $okDir = Test-Path "$dir\strings.xml"
    $okWin = ("values-$q" -match '^values(-[a-z]{2,3}(-r[A-Z]{2})?)?$')
    Write-Output ("   {0,-8} {1,-34} strings.xml:{2}  windows-sync-qualifier:{3}" -f $t, $dir, $(if ($okDir) { 'yes' } else { 'MISSING' }), $(if ($okWin) { 'ok' } else { 'UNSUPPORTED (build fails)' }))
}
$frc = Get-Content 'app\src\main\java\com\whatdate\ui\FirstRunLanguageChoice.kt' -Raw -Encoding UTF8
foreach ($t in $shipped) {
    if ($t -eq 'en') { continue }
    $hasGreeting = $frc -match ('GREETING = mapOf\([^)]*\x22' + [regex]::Escape($t) + '\x22 to')
    Write-Output ("   {0,-8} FirstRunLanguageChoice.GREETING entry: {1}" -f $t, $(if ($hasGreeting) { 'yes' } else { 'MISSING (add a greeting; also extend TITLE and CONTINUE)' }))
}
$locks = Select-String -Path 'app\src\test\java\com\whatdate\locks\LanguageSupportWd515LocksTest.kt' -Pattern 'LAYOUT_MAX\s*=\s*(\d+)|TOAST_MAX\s*=\s*(\d+)' -Encoding UTF8
foreach ($l in $locks) { Write-Output "   ratchet: $($l.Line.Trim())" }

Write-Output ""
if ($total -eq 0) { Write-Output 'PREFLIGHT: no Hindi-specific code spots remain. You may add the language directly.'; exit 0 }
Write-Output "PREFLIGHT: $total Hindi-specific code spot(s) remain. Do the one-time generalization (SKILL.md, Step 0) BEFORE adding another language."
exit 1
