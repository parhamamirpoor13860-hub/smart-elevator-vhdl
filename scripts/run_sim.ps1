$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
$SimDir = Join-Path $Root "sim"
New-Item -ItemType Directory -Force -Path $SimDir | Out-Null

$Ghdl = Get-Command ghdl -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $Ghdl) {
    $Candidate = "C:\msys64\ucrt64\bin\ghdl.exe"
    if (Test-Path $Candidate) {
        $Ghdl = $Candidate
    } else {
        throw "GHDL not found in PATH or $Candidate"
    }
}

$Sources = @(
    "src/elevator_pkg.vhd",
    "src/clock_divider.vhd",
    "src/safety_controller.vhd",
    "src/request_manager.vhd",
    "src/scan_scheduler.vhd",
    "src/door_controller.vhd",
    "src/motion_controller.vhd",
    "src/stop_counter.vhd",
    "src/eta_calculator.vhd",
    "src/bin_to_bcd.vhd",
    "src/seven_seg_decoder.vhd",
    "src/display_controller.vhd",
    "src/elevator_top.vhd",
    "tb/tb_elevator_top.vhd"
)

Push-Location $Root
try {
    foreach ($f in $Sources) {
        Write-Host "Analyzing $f ..."
        & $Ghdl -a --std=08 --workdir=sim $f
        if ($LASTEXITCODE -ne 0) { throw "GHDL analyze failed on $f" }
    }

    Write-Host "Elaborating tb_elevator_top ..."
    & $Ghdl -e --std=08 --workdir=sim tb_elevator_top
    if ($LASTEXITCODE -ne 0) { throw "GHDL elaborate failed" }

    Write-Host "Running simulation ..."
    & $Ghdl -r --std=08 --workdir=sim tb_elevator_top --vcd=sim/sim.vcd 2>&1 | Tee-Object -FilePath "sim/sim.log"
    if ($LASTEXITCODE -ne 0) { throw "GHDL simulation failed with exit code $LASTEXITCODE" }
} finally {
    Pop-Location
}
