# Packages build/web/ into lost-bitcoin-godot.zip with index.html at root for vibegames.space
Add-Type -AssemblyName System.IO.Compression.FileSystem
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projRoot = Split-Path -Parent $scriptDir
$webDir = Join-Path $projRoot "build\web"
if (-not (Test-Path (Join-Path $webDir "index.html"))) {
    Write-Error "build/web/index.html nicht gefunden! Exportiere zuerst das Web-Preset aus Godot."
    exit 1
}
$zipPath = Join-Path $projRoot "lost-bitcoin-godot.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath }
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, "Create")
Get-ChildItem -Path $webDir -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($webDir.Length + 1).Replace("\", "/")
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
        $zip,
        $_.FullName,
        $rel,
        [System.IO.Compression.CompressionLevel]::Optimal
    ) | Out-Null
}
$zip.Dispose()
Write-Output "Created $zipPath ($([Math]::Round((Get-Item $zipPath).Length / 1024, 1)) KB)"
