<#
sistema.ps1 - Maneja los servicios, cada uno como proyecto Docker independiente.

Uso (desde la raiz del repositorio):
  .\scripts\sistema.ps1 up                       # todo en esta computadora
  .\scripts\sistema.ps1 up pedidos               # solo pedidos
  .\scripts\sistema.ps1 up catalogo gateway      # varios
  .\scripts\sistema.ps1 stop recomendar          # apagar uno (los demas siguen)
  .\scripts\sistema.ps1 start recomendar         # volver a encenderlo
  .\scripts\sistema.ps1 ps | logs | down [servicio ...]
  .\scripts\sistema.ps1 down -v pedidos          # apagar y BORRAR su base

Dónde corre cada servicio (escribe en el .env):
  .\scripts\sistema.ps1 apuntar                          # muestra donde esta cada uno
  .\scripts\sistema.ps1 apuntar todos=local              # todo en esta computadora
  .\scripts\sistema.ps1 apuntar pedidos=192.168.1.20     # pedidos esta en otra PC
  .\scripts\sistema.ps1 apuntar asistente=local pedidos=192.168.1.20
  .\scripts\sistema.ps1 firewall [servicio ...]          # abre sus puertos (admin)

Despues de cambiar un destino, vuelve a correr "up gateway" (y "up" de quien lo llame).
Servicios: catalogo recomendar pedidos asistente gateway.
Lee el .env de la raiz. Equivalente en bash: scripts/sistema.sh
#>
$ErrorActionPreference = 'Stop'

$raiz = Split-Path -Parent $PSScriptRoot
$todos = @('catalogo', 'recomendar', 'pedidos', 'asistente', 'gateway')
$backend = @('catalogo', 'pedidos', 'recomendar', 'asistente')
$acciones = @('up', 'down', 'stop', 'start', 'restart', 'ps', 'logs', 'apuntar', 'firewall')
$puertos = @{ catalogo = 8001; pedidos = 8002; recomendar = 8003; asistente = 8004; gateway = 8080 }

if ($args.Count -lt 1 -or $acciones -notcontains $args[0]) {
    Write-Host "Uso: .\scripts\sistema.ps1 <$($acciones -join '|')> [servicio ...] [opciones]"
    Write-Host "Servicios: $($todos -join ' ')"
    exit 1
}

$accion = $args[0]
$envFile = Join-Path $raiz '.env'
if (-not (Test-Path $envFile)) {
    Write-Error "Falta $envFile. Crealo con: Copy-Item .env.example .env"
}

if ($accion -eq 'apuntar') {
    $texto = [System.IO.File]::ReadAllText($envFile, [System.Text.Encoding]::UTF8)
    foreach ($arg in ($args | Select-Object -Skip 1)) {
        if ($arg -notmatch '^(\w+)=(.+)$') { Write-Error "Usa servicio=ip o servicio=local (recibi: $arg)" }
        $nombre = $Matches[1]
        $destino = if ($Matches[2] -eq 'local') { 'host.docker.internal' } else { $Matches[2] }
        $lista = if ($nombre -eq 'todos') { $backend } elseif ($backend -contains $nombre) { @($nombre) } else {
            Write-Error "Servicio no valido: $nombre (usa: $($backend -join ' ') o todos)"
        }
        foreach ($s in $lista) {
            $var = "$($s.ToUpper())_HOST"
            $texto = [regex]::Replace($texto, "(?m)^$var=.*$", "$var=$destino")
        }
    }
    [System.IO.File]::WriteAllText($envFile, $texto, (New-Object System.Text.UTF8Encoding $false))
    Write-Host 'Donde esta cada servicio (segun .env):'
    foreach ($s in $backend) {
        $linea = (Select-String -Path $envFile -Pattern "^$($s.ToUpper())_HOST=(.*)$").Matches[0].Groups[1].Value
        Write-Host ("  {0,-11} {1}:{2}" -f $s, $linea, $puertos[$s])
    }
    Write-Host 'Vuelve a correr "up gateway" y "up" de quien llame al servicio que cambiaste.'
    exit 0
}

if ($accion -eq 'firewall') {
    $lista = @($args | Select-Object -Skip 1)
    if ($lista.Count -eq 0) { $lista = $todos }
    foreach ($s in $lista) {
        if (-not $puertos.ContainsKey($s)) { Write-Error "Servicio no valido: $s" }
        $regla = "paqueteria $s $($puertos[$s])"
        Remove-NetFirewallRule -DisplayName $regla -ErrorAction SilentlyContinue
        New-NetFirewallRule -DisplayName $regla -Direction Inbound -Protocol TCP `
            -LocalPort $puertos[$s] -Action Allow | Out-Null
        Write-Host "Puerto $($puertos[$s]) abierto para $s"
    }
    exit 0
}

$servicios = @()
$opciones = @()
foreach ($arg in ($args | Select-Object -Skip 1)) {
    if ($arg -like '-*') {
        $opciones += $arg
    } elseif ($todos -contains $arg) {
        $servicios += $arg
    } else {
        Write-Error "Servicio no valido: $arg (usa: $($todos -join ' '))"
    }
}
if ($servicios.Count -eq 0) { $servicios = $todos }

if ($accion -eq 'up') { $opciones = @('-d', '--build') + $opciones }
if ($accion -eq 'logs') { $opciones = @('--tail', '100') + $opciones }

foreach ($s in $servicios) {
    if ($s -eq 'gateway') {
        $archivo = Join-Path $raiz 'gateway\docker-compose.yml'
    } else {
        $archivo = Join-Path $raiz "services\$s\docker-compose.yml"
    }
    Write-Host "== $accion $s"
    docker compose -f $archivo --env-file $envFile $accion @opciones
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
