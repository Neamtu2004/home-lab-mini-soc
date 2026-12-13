# Lansator pentru stack-urile Wazuh și n8n din WSL și Suricata pe Windows.
# Nu modifică fișierele de configurare existente.

$ErrorActionPreference = 'Stop'

$dockerDesktopExe = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'
$suricataExe = 'C:\Program Files\Suricata\suricata.exe'
$suricataConfig = 'C:\Program Files\Suricata\suricata.yaml'
$suricataInterface = '\Device\NPF_{9AB70E14-F592-4309-9FBD-A75137A7DF1B}'

Write-Host 'Pornesc Home Lab Mini-SOC...' -ForegroundColor Cyan

if (-not (Test-Path -LiteralPath $suricataExe)) {
    throw "Nu găsesc Suricata aici: $suricataExe"
}
if (-not (Test-Path -LiteralPath $suricataConfig)) {
    throw "Nu găsesc configurația Suricata aici: $suricataConfig"
}

$wsl = Get-Command 'wsl.exe' -ErrorAction SilentlyContinue
if (-not $wsl) {
    throw 'wsl.exe nu este disponibil. Verifică dacă WSL este instalat și activ.'
}

# Deschide Docker Desktop dacă nu rulează deja.
$dockerDesktopProcess = Get-Process -Name 'Docker Desktop' -ErrorAction SilentlyContinue
if (-not $dockerDesktopProcess) {
    if (-not (Test-Path -LiteralPath $dockerDesktopExe)) {
        throw "Nu găsesc Docker Desktop aici: $dockerDesktopExe"
    }
    Write-Host 'Deschid Docker Desktop...'
    Start-Process -FilePath $dockerDesktopExe
}

# Așteaptă ca Docker Engine să fie pregătit în WSL.
Write-Host 'Aștept ca Docker Engine să fie gata (maxim 3 minute)...'
$dockerReady = $false
for ($attempt = 1; $attempt -le 36; $attempt++) {
    & $wsl.Source --exec bash -lc 'docker info >/dev/null 2>&1'
    if ($LASTEXITCODE -eq 0) {
        $dockerReady = $true
        break
    }
    Start-Sleep -Seconds 5
}
if (-not $dockerReady) {
    throw 'Docker Engine nu a devenit disponibil în 3 minute. Deschide Docker Desktop, verifică integrarea WSL și încearcă din nou.'
}

# Pornește containerele Wazuh din folderul WSL folosit deja de utilizator.
Write-Host 'Pornesc containerele Wazuh...'
& $wsl.Source --exec bash -lc 'cd "$HOME/wazuh-docker/single-node" && docker-compose up -d'
if ($LASTEXITCODE -ne 0) {
    throw 'Comanda docker-compose up -d a eșuat în WSL. Suricata nu a fost pornită.'
}

# Pornește n8n după Wazuh, deoarece proiectul n8n folosește rețeaua single-node_default.
Write-Host 'Pornesc n8n SOAR...'
& $wsl.Source --exec bash -lc 'cd "$HOME/n8n-soar" && docker-compose up -d'
if ($LASTEXITCODE -ne 0) {
    throw 'Pornirea n8n a eșuat. Wazuh rămâne pornit; Suricata nu a fost pornită.'
}
Write-Host 'Containerul n8n a fost pornit.' -ForegroundColor Green

# Evită să pornească încă o instanță dacă Suricata rulează deja.
if (Get-Process -Name 'suricata' -ErrorAction SilentlyContinue) {
    Write-Host 'Suricata rulează deja; nu pornesc o a doua instanță.' -ForegroundColor Yellow
    exit 0
}

# Suricata capturează interfața Wi-Fi Windows și are nevoie de permisiuni ridicate.
# Pornim un PowerShell elevat, ascuns, și păstrăm mesajele de pornire într-un log.
$backgroundLogDir = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path -LiteralPath $backgroundLogDir)) {
    New-Item -ItemType Directory -Path $backgroundLogDir | Out-Null
}
$backgroundLog = Join-Path $backgroundLogDir ('suricata-background-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
$suricataCommand = "& '$suricataExe' -c '$suricataConfig' -i '$suricataInterface' -v *> '$backgroundLog'"
$encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($suricataCommand))
$windowsPowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

Write-Host 'Pornește Suricata. Windows va cere confirmarea administratorului (UAC).'
$backgroundProcess = Start-Process -FilePath $windowsPowerShell -Verb RunAs -WindowStyle Hidden -PassThru -ArgumentList @(
    '-NoProfile',
    '-ExecutionPolicy', 'Bypass',
    '-EncodedCommand', $encodedCommand
)

Start-Sleep -Seconds 10
$backgroundProcess.Refresh()
if ($backgroundProcess.HasExited) {
    throw "Suricata s-a oprit în timpul pornirii. Verifică logul: $backgroundLog"
}

Write-Host "Suricata rulează în fundal. Mesajele de pornire sunt în: $backgroundLog" -ForegroundColor Green
Write-Host 'Wazuh și n8n au fost pornite. Nu este necesar să ții deschisă fereastra lansatorului.' -ForegroundColor Green
