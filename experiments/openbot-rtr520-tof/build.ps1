param([string]$ArduinoCli = 'arduino-cli')
$ErrorActionPreference = 'Stop'
$driverCommit = 'a93a9d6796f2a74835a4088f225daec343153c62'
$cacheDir = Join-Path $PSScriptRoot '.cache'
$libraryDir = Join-Path $cacheDir "VL53L8CX-$driverCommit"
New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null
if (-not (Test-Path -LiteralPath (Join-Path $libraryDir 'library.properties'))) {
    $archivePath = Join-Path $cacheDir 'st-driver.zip'
    Invoke-WebRequest -Uri "https://codeload.github.com/stm32duino/VL53L8CX/zip/$driverCommit" -OutFile $archivePath
    Expand-Archive -LiteralPath $archivePath -DestinationPath $cacheDir -Force
}
& $ArduinoCli compile --fqbn esp32:esp32:esp32 --library $libraryDir --output-dir (Join-Path $PSScriptRoot 'build') (Join-Path $PSScriptRoot 'tof_diagnostic')
if ($LASTEXITCODE -ne 0) { throw 'Firmware compilation failed' }
