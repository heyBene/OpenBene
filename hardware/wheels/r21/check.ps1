$cli='D:/KiCad/bin/kicad-cli.exe'
$sch='kicad/Wheels_R21.kicad_sch'
& $cli sch erc -o reports/erc.txt $sch 2>$null
& $cli sch export netlist --format kicadxml -o reports/net.xml $sch 2>$null
& $cli pcb drc --refill-zones --save-board --schematic-parity --all-track-errors -o reports/drc.txt kicad/Wheels_R21.kicad_pcb 2>$null
Get-Content reports/drc.txt -Head 35
Get-Content reports/erc.txt -Tail 10
