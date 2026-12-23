# Opt-in user-scope Claude Code preferences.
# Args: workflows memory recap suggestions idlecompact style survey codemode adaptive skills builtins judge writingguard lengthguard bypass advisor chat coding writing
# Extra word: replace (with rule items only) overwrites a rule file you edited.
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Names)
$ErrorActionPreference = 'Stop'

$list = 'workflows memory recap suggestions idlecompact style survey codemode adaptive skills builtins judge writingguard lengthguard bypass advisor chat coding writing'
$spec = @{
    workflows   = @('disableWorkflows', $true)
    memory      = @('autoMemoryEnabled', $false)
    recap       = @('awaySummaryEnabled', $false)
    suggestions = @('promptSuggestionEnabled', $false)
    idlecompact = @('idleCompaction', $false)
    style       = @('outputStyle', 'starter:ultra-concise')
    survey      = @('env.CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY', '1')
    codemode    = @('env.CLAUDE_CODE_EXPERIMENTAL_CODE_MODE', '1')
    adaptive    = @('env.CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING', '1')
    judge       = @('env.STARTER_JUDGE', '1')
    writingguard = @('env.STARTER_WRITING_GUARD', '1')
    lengthguard = @('env.STARTER_LENGTH_GUARD', '1')
}
$rules = @('advisor', 'chat', 'coding', 'writing')
if (-not $Names) { Write-Output "usage: setup.ps1 $list"; exit 2 }
foreach ($n in $Names) {
    if (-not $spec.ContainsKey($n) -and $rules -notcontains $n -and $n -ne 'bypass' -and $n -ne 'skills' -and $n -ne 'builtins' -and $n -ne 'replace') { Write-Output "unknown name: $n ($list)"; exit 2 }
}
$hasSettings = [bool]($Names | Where-Object { $spec.ContainsKey($_) -or $_ -eq 'bypass' -or $_ -eq 'skills' -or $_ -eq 'builtins' })
$hasRules = [bool]($Names | Where-Object { $rules -contains $_ })
$replace = $Names -contains 'replace'
if ($replace -and -not $hasRules) { Write-Output 'usage: setup.ps1 replace RULE... (advisor chat coding writing)'; exit 2 }

$dir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$file = Join-Path $dir 'settings.json'
$src = Join-Path $PSScriptRoot '..\assets\rules'
$utf8 = New-Object Text.UTF8Encoding $false

$existed = $false
$cfg = [pscustomobject]@{}
if ($hasSettings) {
    $existed = Test-Path -LiteralPath $file
    if ($existed) {
        $text = [IO.File]::ReadAllText($file)
        if ($text.Trim()) {
            try { $cfg = $text | ConvertFrom-Json } catch { $cfg = $null }
            # Windows PowerShell 5.1 answers -is [pscustomobject] true for any value, so test the type name.
            if ($null -eq $cfg -or $cfg.GetType().Name -ne 'PSCustomObject') { Write-Output "invalid JSON object: $file"; exit 1 }
        }
    } else {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Write-Output "created $file"
    }
}

# Latin-1 maps every byte to one char and back, so dropping CR changes nothing else.
$latin1 = [Text.Encoding]::GetEncoding(28591)
function Read-NoCR([string]$path) { $latin1.GetString([IO.File]::ReadAllBytes($path)).Replace("`r", '') }

# Test-Shipped PATH FILE: PATH, CR removed, is a version of rule FILE listed in
# shipped.sha256. No sha256 or no list answers no, so the file is kept.
function Test-Shipped([string]$path, [string]$file) {
    try {
        $sum = [Security.Cryptography.SHA256]::Create().ComputeHash($latin1.GetBytes((Read-NoCR $path)))
        $hex = [BitConverter]::ToString($sum).Replace('-', '').ToLowerInvariant()
        return (Read-NoCR (Join-Path $src 'shipped.sha256')).Split("`n") -ccontains "$hex  $file"
    } catch { return $false }
}

# Install-Rule NAME: copy asset to $dir\rules as LF. A file that differs is
# replaced only when it is a shipped version or the run says replace.
function Install-Rule([string]$name) {
    $f = "starter-$name.md"
    $s = Join-Path $src $f
    $t = Join-Path $dir "rules\$f"
    if (-not (Test-Path -LiteralPath $s)) { Write-Output "missing asset: $s"; exit 1 }
    New-Item -ItemType Directory -Force -Path (Join-Path $dir 'rules') | Out-Null
    $text = Read-NoCR $s
    if (Test-Path -LiteralPath $t) {
        # A rule file that cannot be read is not equal and not shipped, so it is kept.
        try { $cur = Read-NoCR $t } catch { $cur = $null }
        if ([string]::Equals($cur, $text, [StringComparison]::Ordinal)) { Write-Output "already rule $t"; return }
        if (-not $replace -and -not (Test-Shipped $t $f)) { Write-Output "kept edited rule $t"; return }
    }
    [IO.File]::WriteAllBytes($t, $latin1.GetBytes($text))
    Write-Output "written rule $t"
}

# A core:guidelines block in CLAUDE.md (left by the retired core / core-claude
# setups) holds the same guidance. While one of those plugins is still enabled it
# owns the block, so rule items are skipped; otherwise the block is cut out
# and the rule files replace it. No backup file is written.
$skipRules = $false
$claudeMd = Join-Path $dir 'CLAUDE.md'
if ($hasRules -and (Test-Path -LiteralPath $claudeMd) -and (Select-String -LiteralPath $claudeMd -SimpleMatch 'BEGIN core:guidelines' -Quiet)) {
    $coreOn = $false
    if (Test-Path -LiteralPath $file) {
        try { $ep = ([IO.File]::ReadAllText($file) | ConvertFrom-Json).enabledPlugins } catch { $ep = $null }
        if ($ep) { foreach ($p in $ep.PSObject.Properties) { if ($p.Value -eq $true -and @('core', 'core-claude') -contains ($p.Name -split '@')[0]) { $coreOn = $true } } }
    }
    if ($coreOn) {
        Write-Output 'skipped rules: CLAUDE.md has core:guidelines and core or core-claude is still enabled'
        $skipRules = $true
    } else {
        $text = [IO.File]::ReadAllText($claudeMd) -replace "`r`n", "`n"
        $text = [regex]::Replace($text, '(?s)<!-- BEGIN core:guidelines -->.*?<!-- END core:guidelines -->\n?', '')
        [IO.File]::WriteAllText($claudeMd, $text, $utf8)
        Write-Output "removed core:guidelines block from $claudeMd"
    }
}

$hooks = Join-Path $PSScriptRoot '..\..\..\hooks'
# The shipped "memory" rules deny writes into Claude's memory folders; they belong
# to the memory item, so a fresh overlay disables them unless memory is off.
function Write-Overlay([bool]$memOff) {
    $o = Join-Path $dir 'judge-rules.json'
    if (Test-Path -LiteralPath $o) { Write-Output "already overlay $o"; return }
    $d = if ($memOff) { '[]' } else { '["memory"]' }
    $doc = '{"_comment": "Local overlay for the starter judge. The complete ruleset ships with the plugin (hooks/judge-rules.json); this file only customizes it. rules: local additions, evaluated first. only: keep just these shipped ids or _category values. disable: drop these (\"memory\" stays here until /starter:setup memory turns auto memory off). override: rule id -> partial rule, shallow-merged in place.", "rules": [], "only": [], "disable": ' + $d + ', "override": {}}'
    [IO.File]::WriteAllText($o, $doc + "`n", $utf8)
    Write-Output "written overlay $o"
}
function Enable-MemoryRules {
    $o = Join-Path $dir 'judge-rules.json'
    if (-not (Test-Path -LiteralPath $o)) { return }
    $ov = [IO.File]::ReadAllText($o) | ConvertFrom-Json
    if (-not $ov.disable -or @($ov.disable) -notcontains 'memory') { return }
    $ov.disable = @(@($ov.disable) | Where-Object { $_ -ne 'memory' })
    [IO.File]::WriteAllText($o, (($ov | ConvertTo-Json -Depth 100) -replace "`r`n", "`n") + "`n", $utf8)
    Write-Output "judge memory rules on in $o"
}

$changed = $false
foreach ($n in $Names) {
    if ($n -eq 'bypass' -or $n -eq 'replace') { continue }
    if ($n -eq 'builtins') {
        # Built-in plugins that give a session nothing: telemetry, plugin-authoring.
        $ep = $cfg.PSObject.Properties['enabledPlugins']
        if (-not $ep -or $null -eq $ep.Value -or $ep.Value.GetType().Name -ne 'PSCustomObject') { $cfg | Add-Member -NotePropertyName enabledPlugins -NotePropertyValue ([pscustomobject]@{}) -Force }
        foreach ($b in @('cc-plugin-telemetry@builtin', 'cc-plugin-plugin-authoring@builtin')) {
            $cur = $cfg.enabledPlugins.PSObject.Properties[$b]
            if ($cur) { Write-Output "already enabledPlugins.$b=$($cur.Value | ConvertTo-Json -Compress)"; continue }
            $cfg.enabledPlugins | Add-Member -NotePropertyName $b -NotePropertyValue $false
            $changed = $true
            Write-Output "written enabledPlugins.$b=false"
        }
        continue
    }
    if ($n -eq 'skills') {
        # Bundled skills most sessions never call leave the per-session listing;
        # their /commands stay. Names already overridden keep their value.
        $so = $cfg.PSObject.Properties['skillOverrides']
        if (-not $so -or $null -eq $so.Value -or $so.Value.GetType().Name -ne 'PSCustomObject') { $cfg | Add-Member -NotePropertyName skillOverrides -NotePropertyValue ([pscustomobject]@{}) -Force }
        foreach ($s in @('dataviz', 'schedule', 'loop', 'keybindings-help', 'fewer-permission-prompts', 'claude-approvals', 'plugin-authoring', 'init', 'security-review', 'anthropic-skills:built-in-browser', 'anthropic-skills:chrome-browser', 'anthropic-skills:computer-use', 'anthropic-skills:deep-research', 'anthropic-skills:docs', 'anthropic-skills:docx', 'anthropic-skills:google-workspace', 'anthropic-skills:import-memory', 'anthropic-skills:morning', 'anthropic-skills:pdf', 'anthropic-skills:pptx', 'anthropic-skills:skill-creator', 'anthropic-skills:xlsx')) {
            $cur = $cfg.skillOverrides.PSObject.Properties[$s]
            if ($cur) { Write-Output "already skillOverrides.$s=$($cur.Value | ConvertTo-Json -Compress)"; continue }
            $cfg.skillOverrides | Add-Member -NotePropertyName $s -NotePropertyValue 'user-invocable-only'
            $changed = $true
            Write-Output "written skillOverrides.$s=""user-invocable-only"""
        }
        continue
    }
    if ($n -eq 'judge') {
        $am = $cfg.PSObject.Properties['autoMemoryEnabled']
        Write-Overlay (($Names -contains 'memory') -or ($am -and $am.Value -eq $false))
    }
    if ($n -eq 'memory') { Enable-MemoryRules }
    if ($rules -contains $n) {
        if (-not $skipRules) { Install-Rule $n }
        continue
    }
    $key, $val = $spec[$n]
    $shown = "$key=$($val | ConvertTo-Json -Compress)"
    # Dotted key names a nested key; missing or non-object parents become objects.
    $parts = $key -split '\.'
    $obj = $cfg
    for ($i = 0; $i -lt $parts.Count - 1; $i++) {
        $p = $obj.PSObject.Properties[$parts[$i]]
        if (-not $p -or $null -eq $p.Value -or $p.Value.GetType().Name -ne 'PSCustomObject') {
            $obj | Add-Member -NotePropertyName $parts[$i] -NotePropertyValue ([pscustomobject]@{}) -Force
        }
        $obj = $obj.PSObject.Properties[$parts[$i]].Value
    }
    $leaf = $parts[-1]
    $cur = $obj.PSObject.Properties[$leaf]
    if ($cur -and $cur.Value -is $val.GetType() -and $cur.Value -ceq $val) { Write-Output "already $shown"; continue }
    $obj | Add-Member -NotePropertyName $leaf -NotePropertyValue $val -Force
    $changed = $true
    Write-Output "written $shown"
}

# bypass last, so a judge item in the same run counts: only on top of a live
# judge (env.STARTER_JUDGE = "1" and a real deny from the hook on the probe).
if ($Names -contains 'bypass') {
    $envObj = $cfg.PSObject.Properties['env']
    $judgeOn = $envObj -and $envObj.Value.PSObject.Properties['STARTER_JUDGE'] -and $envObj.Value.STARTER_JUDGE -eq '1'
    $mode = $cfg.PSObject.Properties['permissions']
    if (-not $judgeOn) { Write-Output 'refused bypass: judge is not on (select judge too)' }
    elseif (-not (Get-Command bash -ErrorAction SilentlyContinue) -or -not (Get-Command jq -ErrorAction SilentlyContinue)) { Write-Output 'refused bypass: the judge needs bash and jq' }
    else {
        $env:STARTER_JUDGE = '1'
        Get-Content -Raw -LiteralPath (Join-Path $hooks 'probe-payload.json') | bash (Join-Path $hooks 'judge-hook.sh') *> $null
        $rc = $LASTEXITCODE
        $global:LASTEXITCODE = 0  # the probe exits 2 by design; do not leak it as this script's status
        Remove-Item Env:STARTER_JUDGE
        if ($rc -ne 2) { Write-Output "refused bypass: judge probe did not deny (exit $rc)" }
        elseif ($mode -and $mode.Value.PSObject.Properties['defaultMode'] -and $mode.Value.defaultMode -ceq 'bypassPermissions') { Write-Output 'already permissions.defaultMode="bypassPermissions"' }
        else {
            if (-not $mode -or $null -eq $mode.Value -or $mode.Value.GetType().Name -ne 'PSCustomObject') { $cfg | Add-Member -NotePropertyName permissions -NotePropertyValue ([pscustomobject]@{}) -Force }
            $cfg.permissions | Add-Member -NotePropertyName defaultMode -NotePropertyValue 'bypassPermissions' -Force
            $changed = $true
            Write-Output 'written permissions.defaultMode="bypassPermissions"'
        }
    }
}

if ($hasSettings -and ($changed -or -not $existed)) {
    $json = ($cfg | ConvertTo-Json -Depth 100) -replace "`r`n", "`n"
    [IO.File]::WriteAllText("$file.tmp", $json + "`n", $utf8)
    Move-Item -LiteralPath "$file.tmp" -Destination $file -Force
}
