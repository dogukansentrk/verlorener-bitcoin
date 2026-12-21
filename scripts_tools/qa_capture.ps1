# Runs Godot 4.7 visual QA capture (5 live 3D screenshots) without touching the user's real save
param(
    [string]$OutDir = ""
)
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projRoot = Split-Path -Parent $scriptDir
if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Join-Path $projRoot "qa_shots"
}
$qaAppData = Join-Path $env:TEMP "godot_qa_appdata"
New-Item -ItemType Directory -Force -Path $qaAppData | Out-Null
$env:APPDATA = $qaAppData
& Godot_v4.7-stable_win64_console.exe --path $projRoot -- --capture-test "--out=$OutDir"
