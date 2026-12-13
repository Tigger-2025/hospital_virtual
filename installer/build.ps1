# Exporta el proyecto para Windows y compila el instalador.
#
# Uso (desde la carpeta del proyecto):
#   powershell -ExecutionPolicy Bypass -File installer\build.ps1
#   powershell -ExecutionPolicy Bypass -File installer\build.ps1 -Version 0.2.0
#
# Requiere Godot 4.8 con sus plantillas de exportación 4.8.stable e Inno Setup 6.3+.
# Si no se encuentran solos, usa -Godot / -Iscc o las variables GODOT_BIN / ISCC.
param(
    [string]$Version = "0.1.0",
    [string]$Godot = $env:GODOT_BIN,
    [string]$Iscc = $env:ISCC
)

$ErrorActionPreference = "Stop"

function Buscar-Programa([string]$Indicado, [string[]]$Candidatos, [string]$Ayuda) {
    if ($Indicado) { $Candidatos = @($Indicado) }
    foreach ($candidato in $Candidatos) {
        $comando = Get-Command $candidato -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($comando) { return $comando.Source }
    }
    throw $Ayuda
}

$raiz = Split-Path -Parent $PSScriptRoot
$salida = Join-Path $raiz "build"
$carpetaExport = Join-Path $salida "export"
$exe = Join-Path $carpetaExport "HospitalVirtual.exe"
$pck = Join-Path $carpetaExport "HospitalVirtual.pck"
$instalador = Join-Path $salida "instalador\HospitalVirtual_Setup_$Version.exe"

$Godot = Buscar-Programa $Godot @("godot_console", "godot") `
    "No se encontró Godot. Indica su ruta con -Godot o la variable GODOT_BIN."

$rutasIscc = @("ISCC")
foreach ($base in @(${env:ProgramFiles(x86)}, $env:ProgramFiles, "$env:LOCALAPPDATA\Programs")) {
    if ($base) { $rutasIscc += Join-Path $base "Inno Setup 6\ISCC.exe" }
}
$Iscc = Buscar-Programa $Iscc $rutasIscc `
    "No se encontró Inno Setup (ISCC.exe). Instálalo desde https://jrsoftware.org/isdl.php o indica su ruta con -Iscc."

New-Item -ItemType Directory -Force -Path $carpetaExport | Out-Null
# Evita que Godot importe lo que hay en build/.
New-Item -ItemType File -Force -Path (Join-Path $salida ".gdignore") | Out-Null

# Se borran las salidas anteriores para no empaquetar archivos viejos si algo falla.
foreach ($archivo in @($exe, $pck, $instalador)) {
    if (Test-Path $archivo) { Remove-Item $archivo -Force }
}

Write-Host "Exportando con Godot..."
# Out-Host obliga a esperar a que Godot termine.
& $Godot --headless --path $raiz --export-release "Windows Desktop" $exe | Out-Host
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $exe) -or -not (Test-Path $pck)) {
    throw "Falló la exportación. Revisa los mensajes de Godot; si faltan las plantillas, instálalas desde el editor (Editor > Administrar plantillas de exportación)."
}

Write-Host "Compilando el instalador..."
& $Iscc "/DVersion=$Version" (Join-Path $PSScriptRoot "hospital_virtual.iss") | Out-Host
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $instalador)) {
    throw "Falló la compilación del instalador."
}

Write-Host "Instalador listo: $instalador"
