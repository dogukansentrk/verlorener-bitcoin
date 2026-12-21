# Launches 2 local Godot windows side-by-side to test Multiplayer immediately!
# Window 1: Host (klicke "Host starten") | Window 2: Client (klicke "Beitreten" mit ws://127.0.0.1:9080)
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projRoot = Split-Path -Parent $scriptDir
$appData1 = Join-Path $projRoot ".godot_user_host"
$appData2 = Join-Path $projRoot ".godot_user_client"
New-Item -ItemType Directory -Force -Path $appData1, $appData2 | Out-Null

Start-Process -FilePath "Godot_v4.7-stable_win64.exe" -ArgumentList "--path `"$projRoot`" --position 40,60 --resolution 900x600" -Environment @{ APPDATA = $appData1 }
Start-Sleep -Seconds 2
Start-Process -FilePath "Godot_v4.7-stable_win64.exe" -ArgumentList "--path `"$projRoot`" --position 960,60 --resolution 900x600" -Environment @{ APPDATA = $appData2 }
Write-Output "2 Multiplayer-Fenster gestartet!"
