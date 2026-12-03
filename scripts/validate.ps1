param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference = 'Stop'
$projectDir = Split-Path $PSScriptRoot -Parent
$runners = @('essentials_runner', 'audio_runner', 'camera_runner', 'demo_fixes_runner', 'runner', 'interaction_runner', 'physics_dialogue_runner', 'modular_runner', 'touch_runner', 'assembly_runner', 'development_scene_browser_runner', 'grab_runner', 'drop_through_runner', 'interior_runner')
# Start-Process -Wait também aguarda corretamente o executável GUI no Windows.
$logDir = Join-Path $projectDir '.godot/validation'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
function Invoke-Check([string]$name, [string[]]$arguments) {
    $out = Join-Path $logDir ($name + '.out.txt')
    $err = Join-Path $logDir ($name + '.err.txt')
    $process = Start-Process -FilePath $Godot -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    # Interiores percorre a missão completa em tempo real.
    $timeoutMs = if ($name -eq 'interior_runner') { 90000 } else { 60000 }
    if (-not $process.WaitForExit($timeoutMs)) { Stop-Process -Id $process.Id; throw "Tempo excedido: $name" }
    Get-Content -LiteralPath $out | Select-String 'verificações|falhas'
    if ($process.ExitCode -ne 0 -or (Select-String -LiteralPath $err -Pattern '^SCRIPT ERROR:' -Quiet)) { throw "Falha: $name. Veja $err" }
    Write-Host "$name OK"
}
Invoke-Check 'import' @('--headless', '--editor', '--path', ('"' + $projectDir + '"'), '--import', '--quit')
foreach ($runner in $runners) { Invoke-Check $runner @('--headless', '--path', ('"' + $projectDir + '"'), ('res://tests/' + $runner + '.tscn')) }
foreach ($physicsHz in @(60, 120)) {
    foreach ($renderFps in @(30, 60, 144)) {
        Invoke-Check "platforms-$physicsHz-$renderFps" @('--headless', '--path', ('"' + $projectDir + '"'), '--max-fps', "$renderFps", 'res://tests/platform_rates_runner.tscn', '--', "$physicsHz")
    }
}
