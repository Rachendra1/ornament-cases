# Adds the printer, filament and process settings from your own Bambu project to the boat lid file.
# Reads -Project and -Lid, writes only -Out (must not exist yet). Changes one setting: layer height 0.16 -> 0.2.
param([Parameter(Mandatory)][string]$Project,[Parameter(Mandatory)][string]$Lid,[Parameter(Mandatory)][string]$Out)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path -LiteralPath $Out) { throw "Output already exists: $Out" }
$name='Metadata/project_settings.config'
$zip=[IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Project).ProviderPath)
try {
  $e=$zip.GetEntry($name); if (-not $e) { throw "No $name in project" }
  $r=New-Object IO.StreamReader($e.Open(),[Text.Encoding]::UTF8); $t=$r.ReadToEnd(); $r.Close()
} finally { $zip.Dispose() }
function Swap([string]$text,[string]$old,[string]$new) {
  $n=[regex]::Matches($text,[regex]::Escape($old)).Count
  if ($n -ne 1) { throw "Expected exactly one '$old', found $n. Nothing written." }
  $text.Replace($old,$new)
}
$t=Swap $t '"layer_height": "0.16"' '"layer_height": "0.2"'
$t=Swap $t 'independent_support_layer_height;skirt_loops' 'independent_support_layer_height;layer_height;skirt_loops'
$j=$t | ConvertFrom-Json
if ($j.printer_settings_id -ne 'Bambu Lab A1 0.4 nozzle') { throw "Unexpected printer: $($j.printer_settings_id)" }
if (-not $j.machine_start_gcode) { throw 'No printer start g-code in project. Nothing written.' }
Copy-Item -LiteralPath $Lid -Destination $Out
$OutFull=(Resolve-Path -LiteralPath $Out).ProviderPath
$zip=[IO.Compression.ZipFile]::Open($OutFull,[IO.Compression.ZipArchiveMode]::Update)
try {
  if ($zip.GetEntry($name)) { throw 'Lid file already has printer settings.' }
  $s=$zip.CreateEntry($name).Open(); $b=(New-Object Text.UTF8Encoding($false)).GetBytes($t); $s.Write($b,0,$b.Length); $s.Close()
} finally { $zip.Dispose() }
"Wrote $OutFull"
"layer_height=$($j.layer_height) printer=$($j.printer_settings_id) filaments=$($j.filament_type -join ',') start_gcode_chars=$("$($j.machine_start_gcode)".Length)"
(Get-FileHash -Algorithm SHA256 -LiteralPath $OutFull).Hash
