# Crea y carga todo el proyecto en orden: OLTP -> DW -> ETL -> esquema bi de la app.
# Lee las claves de 04-app/.env (ver 04-app/.env.example). Se ejecuta desde la raiz del repo:
#   powershell -ExecutionPolicy Bypass -File scripts/ejecutar_todo.ps1
#   powershell -ExecutionPolicy Bypass -File scripts/ejecutar_todo.ps1 -Etapas dw,app
# Etapas: oltp, dw, etl, app. Para el ETL hace falta Pentaho (kitchen.bat) y kettle.properties.
param(
    [string[]]$Etapas = @('oltp', 'dw', 'etl', 'app'),
    [string]$Kitchen = $env:KITCHEN,
    [string]$FuentesDir = '',
    [ValidateSet('FULL', 'INCREMENTAL')][string]$Modo = 'FULL'
)
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
$Etapas = $Etapas | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLower() }

# --- Configuracion desde 04-app/.env ---
$archivoEnv = Join-Path $raiz '04-app/.env'
if (-not (Test-Path $archivoEnv)) { throw "Falta 04-app/.env. Copia 04-app/.env.example y pon tus claves." }
$cfg = @{}
Get-Content $archivoEnv | Where-Object { $_ -match '^\s*[A-Z_]+=' } | ForEach-Object {
    $nombre, $valor = $_ -split '=', 2
    $cfg[$nombre.Trim()] = $valor.Trim()
}
foreach ($clave in 'PG_ADMIN_PASSWORD', 'DB_PASSWORD', 'ETL_PASSWORD') {
    if (-not $cfg[$clave] -or $cfg[$clave] -eq 'cambia_esto') { throw "Pon $clave en 04-app/.env." }
}
$pgHost = if ($cfg.DB_HOST) { $cfg.DB_HOST } else { 'localhost' }
$pgPort = if ($cfg.DB_PORT) { $cfg.DB_PORT } else { '5432' }
$admin = if ($cfg.PG_ADMIN_USER) { $cfg.PG_ADMIN_USER } else { 'postgres' }
$env:PGPASSWORD = $cfg.PG_ADMIN_PASSWORD
$env:PGCLIENTENCODING = 'UTF8'

function Invoke-Psql {
    param([string]$Base, [string]$Archivo, [string[]]$Extra = @())
    $relativo = $Archivo.Substring($raiz.Length + 1)
    Write-Host "  $relativo" -ForegroundColor DarkGray
    & psql -h $pgHost -p $pgPort -U $admin -d $Base -v ON_ERROR_STOP=1 -q @Extra -f $Archivo
    if ($LASTEXITCODE -ne 0) { throw "Fallo $relativo" }
}
function Invoke-Consulta {
    param([string]$Base, [string]$Sql)
    & psql -h $pgHost -p $pgPort -U $admin -d $Base -v ON_ERROR_STOP=1 -At -c $Sql
    if ($LASTEXITCODE -ne 0) { throw "Fallo: $Sql" }
}
function Get-Archivo([string]$Ruta) {
    $completo = Join-Path $raiz $Ruta
    if (-not (Test-Path $completo)) { throw "No existe $Ruta. ¿Ya se unio esa parte a main?" }
    return $completo
}
$reloj = [Diagnostics.Stopwatch]::StartNew()

# --- 1. OLTP del Parcial 1 (base wellhub) ---
if ($Etapas -contains 'oltp') {
    Write-Host '1. OLTP (wellhub)' -ForegroundColor Cyan
    $existe = Invoke-Consulta 'postgres' "SELECT 1 FROM pg_database WHERE datname = 'wellhub'"
    if ($existe -eq '1') {
        Write-Host '  La base wellhub ya existe: se deja como esta.' -ForegroundColor Yellow
    } else {
        # Historia 2024-2026 con volumen (generador), revision 3FN, calidad y rol de lectura del ETL
        Invoke-Consulta 'postgres' 'CREATE DATABASE wellhub' | Out-Null
        Invoke-Psql 'wellhub' (Get-Archivo '01-oltp/generador/01_carga_inicial.sql')
        Invoke-Psql 'wellhub' (Get-Archivo '01-oltp/sql/01_revision_3fn.sql')
        Invoke-Psql 'wellhub' (Get-Archivo '01-oltp/sql/03_calidad.sql')
        Invoke-Psql 'wellhub' (Get-Archivo '01-oltp/sql/04_roles_oltp.sql')
    }
}

# --- 2. Data warehouse (base wellhub_dw): modelo, roles, indices y particionado ---
if ($Etapas -contains 'dw') {
    Write-Host '2. Data warehouse (wellhub_dw)' -ForegroundColor Cyan
    Invoke-Psql 'postgres' (Get-Archivo '02-dw/sql/01_crear_base_y_esquemas.sql')
    foreach ($nombre in '02_dim_tiempo', '03_dimensiones', '04_hechos', '05_miembros_desconocidos') {
        Invoke-Psql 'wellhub_dw' (Get-Archivo "02-dw/sql/$nombre.sql")
    }
    Invoke-Psql 'wellhub_dw' (Get-Archivo '02-dw/sql/06_roles_y_permisos.sql') @(
        '-v', "etl_password=$($cfg.ETL_PASSWORD)", '-v', "app_password=$($cfg.DB_PASSWORD)")
    # La extraccion de Pentaho abre hasta 24 conexiones a la vez (03-etl/README.md); el rol trae limite 10
    Invoke-Consulta 'wellhub_dw' 'ALTER ROLE etl_pentaho CONNECTION LIMIT 30' | Out-Null
    # La carga de check-ins usa una tabla temporal (03-etl/sql/06_hechos.sql) y 06_roles quita TEMPORARY a PUBLIC
    Invoke-Consulta 'wellhub_dw' 'GRANT TEMPORARY ON DATABASE wellhub_dw TO rol_etl_escritura_dw' | Out-Null
    Invoke-Psql 'wellhub_dw' (Get-Archivo '02-dw/sql/07_indices.sql')
    Invoke-Psql 'wellhub_dw' (Get-Archivo '02-dw/sql/09_particionado.sql')
}

# --- 3. ETL: staging y control en wellhub_dw, luego el job de Pentaho ---
if ($Etapas -contains 'etl') {
    Write-Host '3. ETL' -ForegroundColor Cyan
    foreach ($nombre in '01_staging', '02_control_etl', '04_limpiar', '05_dimensiones', '06_hechos', '07_procesar_corrida') {
        Invoke-Psql 'wellhub_dw' (Get-Archivo "03-etl/sql/$nombre.sql")
    }
    if (-not $Kitchen -or -not (Test-Path $Kitchen)) {
        throw 'No encuentro kitchen.bat. Pasa -Kitchen C:\ruta\data-integration\Kitchen.bat o define la variable KITCHEN.'
    }
    if (-not $FuentesDir) { $FuentesDir = Join-Path $raiz '01-oltp/fuentes-externas' }
    $job = Get-Archivo '03-etl/pentaho/job_principal.kjb'
    Write-Host "  Kitchen job_principal.kjb (MODO=$Modo)" -ForegroundColor DarkGray
    # La base del OLTP se llama wellhub: el job trae WellHub por defecto y PostgreSQL distingue mayusculas.
    # Cada /param va entre comillas: sin ellas, cmd parte el argumento en el signo = y Kitchen lo ignora.
    $argumentos = @("/file:$job", "/param:MODO=$Modo", "/param:FUENTES_DIR=$FuentesDir", '/param:DB_OLTP=wellhub', '/level:Basic') |
        ForEach-Object { '"' + $_ + '"' }
    & cmd.exe /c "`"$Kitchen`" $($argumentos -join ' ')"
    if ($LASTEXITCODE -ne 0) { throw "El job de Pentaho termino con codigo $LASTEXITCODE." }
    # Kitchen puede terminar en 0 aunque una transformacion falle: se confirma que haya hechos cargados
    $cargados = Invoke-Consulta 'wellhub_dw' 'SELECT COUNT(*) FROM dw.fact_checkin'
    if ([int64]$cargados -eq 0) { throw 'El job termino pero dw.fact_checkin quedo vacia. Revisa el log de Kitchen.' }
    Invoke-Psql 'wellhub_dw' (Get-Archivo '03-etl/sql/03_validaciones.sql')
}

# --- 4. Esquema bi de la app y refresco de las vistas materializadas ---
if ($Etapas -contains 'app') {
    Write-Host '4. Esquema bi (app)' -ForegroundColor Cyan
    Get-ChildItem (Join-Path $raiz '04-app/sql') -Filter '*.sql' | Sort-Object Name | ForEach-Object {
        Invoke-Psql 'wellhub_dw' $_.FullName
    }
    Invoke-Consulta 'wellhub_dw' 'SELECT bi.refrescar_vistas()' | Out-Null
    Write-Host '  Vistas materializadas refrescadas.' -ForegroundColor DarkGray
}

Write-Host ''
Write-Host 'Filas en los hechos:' -ForegroundColor Cyan
Invoke-Consulta 'wellhub_dw' @"
SELECT 'fact_checkin', COUNT(*) FROM dw.fact_checkin
UNION ALL SELECT 'fact_cobro', COUNT(*) FROM dw.fact_cobro
UNION ALL SELECT 'fact_reserva', COUNT(*) FROM dw.fact_reserva
"@ | ForEach-Object { Write-Host "  $($_ -replace '\|', ': ')" }
Write-Host ("Listo en {0:N0} s." -f $reloj.Elapsed.TotalSeconds) -ForegroundColor Green
