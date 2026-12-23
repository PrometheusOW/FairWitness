[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ViseRoot
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$log = Join-Path $ViseRoot 'vise.log'
$scriptPath = Join-Path $ViseRoot 'scripts\FairWitness.luau'
$built = Join-Path $root 'dist\scripts\FairWitness.luau'
$profileFile = Join-Path $ViseRoot 'profiles\natives.1.0.2.1.json'
if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) { throw "No FairWitness.luau under $ViseRoot\scripts." }
$hash = (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash
$match = if (Test-Path -LiteralPath $built -PathType Leaf) {
    $hash -eq (Get-FileHash -LiteralPath $built -Algorithm SHA256).Hash
} else { 'No local build to compare' }
$entries = @()
if (Test-Path -LiteralPath $log -PathType Leaf) {
    $entries = @(Get-Content -LiteralPath $log -Tail 16000 | Where-Object { $_ -match 'Fair ?Witness|vise_core bootstrap started' })
}
$state = 'No recent loading record'
$lastStatus = $null
$lastCall = $null
$lastScene = $null
$issues = [System.Collections.Generic.List[string]]::new()
foreach ($line in $entries) {
    if ($line -match 'Fair Witness (dry run|check|scene) /') { continue }
    if ($line -match 'vise_core bootstrap started|Fair Witness [0-9.]+ loaded /') {
        $lastStatus = $null
        $lastCall = $null
        $lastScene = $null
        $issues.Clear()
        if ($line -match 'loaded / standby') { $state = 'Loaded in standby' }
        elseif ($line -match 'loaded / single-player free roam') { $state = 'Started at launch. Awaiting a scene.' }
        else { $state = 'No recent loading record' }
    } elseif ($line -match 'Fair Witness: standby tick OK\. (.*)$') {
        $state = 'Standby confirmed. ' + $Matches[1]
    } elseif ($line -match 'Fair Witness: activated by (status|call) key') {
        $state = 'Activation requested. Awaiting a scene or pause reason.'
    } elseif ($line -match 'Fair Witness: scene ready / (.+)$') {
        $lastScene = $Matches[1]
        $state = 'Scene confirmed. ' + $lastScene
    } elseif ($line -match 'Fair Witness: (status|call) / (.+)$') {
        $command = $Matches[1]
        $reply = $Matches[2]
        if ($command -eq 'status') { $lastStatus = $reply } else { $lastCall = $reply }
        $state = "Last $command reply. $reply"
        if ($reply -match ' / (HUD fallback|log only)$') { $issues.Add($line) }
    } elseif ($line -match 'Fair Witness: scene data unavailable') {
        $state = 'Scene data unavailable. Tap the status key to retry.'
        $issues.Add($line)
    } elseif ($line -match 'Fair Witness paused|FairWitness.luau.*(failed|error|retired)') {
        $state = 'Check script errors in the log'
        $issues.Add($line)
    } elseif ($line -match 'Fair Witness.*(unavailable|skipped|still active)|\[(WARN|ERROR)\].*Fair ?Witness') {
        $issues.Add($line)
    }
}
$profile = Get-Content -LiteralPath $profileFile -Raw | ConvertFrom-Json
$nativeNames = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
foreach ($native in $profile.natives) { [void]$nativeNames.Add($native.name) }
$names = [regex]::Matches([System.IO.File]::ReadAllText($scriptPath),'"([A-Z]+::[A-Z_0-9]+)"')
$missing = @($names | ForEach-Object {$_.Groups[1].Value} | Where-Object {-not $nativeNames.Contains($_)})
[PSCustomObject]@{
    File = $scriptPath
    SHA256 = $hash
    MatchesWorkspace = $match
    NativeProfile = $profile.build
    NativeNames = "$($names.Count - $missing.Count)/$($names.Count)"
    MissingNames = $missing -join ', '
    LatestLogStatus = $state
    FirstScene = $lastScene
    LastStatusReply = $lastStatus
    Last911Reply = $lastCall
    DiagnosticLines = $issues.Count
} | Format-List
$issues | Select-Object -Last 8
