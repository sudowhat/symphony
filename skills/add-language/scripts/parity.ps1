<#
.SYNOPSIS
  Fast (seconds, no Gradle) resource parity check for one shipped language against English.
.DESCRIPTION
  Compares app/src/main/res/values/strings.xml with values-<Qualifier>/strings.xml and reports:
    MISSING   translatable key in English but not in the language
    EXTRA     key in the language but not in English (or marked translatable="false")
    BLANK     empty translation
    FORMAT    printf specifiers differ from English (positional %1$s etc.)
    PLURAL    plurals missing / missing the 'other' quantity
    ARRAY     string-array missing or different item count
    SAME      identical to English (warning only: brand words, symbols and unit strings are legitimately equal)
  Exit code 0 = no MISSING/EXTRA/BLANK/FORMAT/PLURAL/ARRAY problems; 1 = at least one. SAME never fails.
  This is a pre-check. The authoritative gate is the Gradle test for the language (see SKILL.md step 9).
.PARAMETER Qualifier
  Android folder qualifier without 'values-', e.g. hi, pt-rBR, es.
.PARAMETER Root
  Project root (default: the whatdate-folder this script is run from).
.EXAMPLE
  powershell -NoProfile -File parity.ps1 -Qualifier hi -Root C:\Users\arcsini\symphony\whatdate-folder
#>
param(
    [Parameter(Mandatory = $true)][string]$Qualifier,
    [string]$Root = (Get-Location).Path
)

$res = Join-Path $Root 'app\src\main\res'
$baseFile = Join-Path $res 'values\strings.xml'
$langFile = Join-Path $res ("values-$Qualifier\strings.xml")
if (-not (Test-Path -LiteralPath $baseFile)) { Write-Error "Not found: $baseFile (wrong -Root?)"; exit 2 }
if (-not (Test-Path -LiteralPath $langFile)) { Write-Error "Not found: $langFile (create the folder and file first)"; exit 2 }

function Read-Xml([string]$path) {
    $x = New-Object System.Xml.XmlDocument
    $x.PreserveWhitespace = $true
    $x.Load($path)
    # The leading comma stops PowerShell unrolling the element's children into the pipeline (XmlNode is IEnumerable).
    return ,$x.DocumentElement
}
function Direct([System.Xml.XmlElement]$root, [string]$tag) {
    # LocalName, not Name: PowerShell's XML adapter resolves $_.Name to the name="..." ATTRIBUTE (case-insensitive).
    @($root.ChildNodes | Where-Object { $_.NodeType -eq 'Element' -and $_.LocalName -eq $tag })
}
function Specs([string]$text) {
    @([regex]::Matches($text, '%(?:(\d+)\$)?[a-zA-Z%]') | ForEach-Object { $_.Value } | Where-Object { $_ -ne '%%' } | Sort-Object)
}

$base = Read-Xml $baseFile
$lang = Read-Xml $langFile
$problems = New-Object System.Collections.Generic.List[string]
$same = New-Object System.Collections.Generic.List[string]

# <string>
$baseAll = Direct $base 'string'
$nonTranslatable = @($baseAll | Where-Object { $_.GetAttribute('translatable') -eq 'false' } | ForEach-Object { $_.GetAttribute('name') })
$baseStr = @{}
foreach ($e in $baseAll) { if ($e.GetAttribute('translatable') -ne 'false') { $baseStr[$e.GetAttribute('name')] = $e.InnerText } }
$langStr = @{}
foreach ($e in (Direct $lang 'string')) { $langStr[$e.GetAttribute('name')] = $e.InnerText }

# A reader that finds nothing must never look like a pass.
if ($baseStr.Count -eq 0) { Write-Error "Read 0 translatable strings from $baseFile - the checker itself is broken, do not trust a pass."; exit 2 }
if ($langStr.Count -eq 0) { Write-Error "Read 0 strings from $langFile - empty or unreadable language file."; exit 2 }

foreach ($k in ($baseStr.Keys | Sort-Object)) {
    if (-not $langStr.ContainsKey($k)) { $problems.Add("MISSING  string  $k"); continue }
    $t = $langStr[$k]
    if ([string]::IsNullOrWhiteSpace($t)) { $problems.Add("BLANK    string  $k"); continue }
    if (((Specs $baseStr[$k]) -join ',') -ne ((Specs $t) -join ',')) {
        $problems.Add("FORMAT   string  $k  en=[$((Specs $baseStr[$k]) -join ' ')]  $Qualifier=[$((Specs $t) -join ' ')]")
    }
    if ($t -ceq $baseStr[$k]) { $same.Add($k) }
}
foreach ($k in ($langStr.Keys | Sort-Object)) {
    if (-not $baseStr.ContainsKey($k)) {
        $why = if ($nonTranslatable -contains $k) { 'marked translatable="false" in English' } else { 'not in English' }
        $problems.Add("EXTRA    string  $k  ($why)")
    }
}

# <plurals>
function PluralMap([System.Xml.XmlElement]$r) {
    $m = @{}
    foreach ($p in (Direct $r 'plurals')) {
        $q = @{}
        foreach ($i in (Direct $p 'item')) { $q[$i.GetAttribute('quantity')] = $i.InnerText }
        $m[$p.GetAttribute('name')] = $q
    }
    return $m
}
$bp = PluralMap $base; $lp = PluralMap $lang
foreach ($k in ($bp.Keys | Sort-Object)) {
    if (-not $lp.ContainsKey($k)) { $problems.Add("PLURAL   missing plurals  $k"); continue }
    if (-not $lp[$k].ContainsKey('other')) { $problems.Add("PLURAL   $k has no 'other' quantity") }
    foreach ($q in $lp[$k].Keys) {
        if ([string]::IsNullOrWhiteSpace($lp[$k][$q])) { $problems.Add("BLANK    plurals $k[$q]"); continue }
        # A language's 'one' can cover 21, 31... (Russian), so it may carry the count English leaves out of 'one'.
        $allowed = @(@($bp[$k][$q], $bp[$k]['other']) | Where-Object { $null -ne $_ } | ForEach-Object { (Specs $_) -join ',' })
        if ($allowed -notcontains ((Specs $lp[$k][$q]) -join ',')) { $problems.Add("FORMAT   plurals $k[$q]") }
    }
}
foreach ($k in ($lp.Keys | Sort-Object)) { if (-not $bp.ContainsKey($k)) { $problems.Add("EXTRA    plurals  $k") } }

# <string-array>
function ArrayMap([System.Xml.XmlElement]$r) {
    $m = @{}
    foreach ($a in (Direct $r 'string-array')) { $m[$a.GetAttribute('name')] = @(Direct $a 'item' | ForEach-Object { $_.InnerText }) }
    return $m
}
$ba = ArrayMap $base; $la = ArrayMap $lang
foreach ($k in ($ba.Keys | Sort-Object)) {
    if (-not $la.ContainsKey($k)) { $problems.Add("ARRAY    missing string-array  $k"); continue }
    if ($la[$k].Count -ne $ba[$k].Count) { $problems.Add("ARRAY    $k has $($la[$k].Count) items, English has $($ba[$k].Count)") }
    if (@($la[$k] | Where-Object { [string]::IsNullOrWhiteSpace($_) }).Count -gt 0) { $problems.Add("BLANK    string-array $k has a blank item") }
}

Write-Output "values-$Qualifier vs values: $($baseStr.Count) strings, $($bp.Count) plurals, $($ba.Count) arrays in English; $($langStr.Count) strings, $($lp.Count) plurals, $($la.Count) arrays in $Qualifier"
if ($problems.Count -eq 0) { Write-Output 'PARITY OK' } else { $problems | ForEach-Object { Write-Output $_ }; Write-Output "PARITY FAILED: $($problems.Count) problem(s)" }
Write-Output "SAME-as-English (warning, review for untranslated text): $($same.Count)"
if ($same.Count -gt 0) { Write-Output ('  ' + (($same | Sort-Object | Select-Object -First 25) -join ', ') + $(if ($same.Count -gt 25) { ' ...' } else { '' })) }
if ($problems.Count -eq 0) { exit 0 } else { exit 1 }
