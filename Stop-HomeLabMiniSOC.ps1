# Oprește containerele n8n și Wazuh și procesul Suricata.
# Nu șterge containerele sau volumele Docker.

$ErrorActionPreference = 'Continue'

Write-Host 'Oprire Home Lab Mini-SOC...'

# Oprește n8n fără să șteargă containerul sau volumul cu datele workflow-urilor.
$wsl = Get-Command 'wsl.exe' -ErrorAction SilentlyContinue
if ($wsl) {
    & $wsl.Source --exec bash -lc 'cd "$HOME/n8n-soar" && docker-compose stop'
    if ($LASTEXITCODE -eq 0) {
        Write-Host 'Containerul n8n a fost oprit; datele workflow-urilor au fost păstrate.'
    } else {
        Write-Warning 'Nu am putut opri n8n. Verifică dacă Docker Desktop este pornit.'
    }
}

# Oprește serviciile definite de Compose din folderul WSL.
if ($wsl) {
    & $wsl.Source --exec bash -lc 'cd "$HOME/wazuh-docker/single-node" && docker-compose stop'
    if ($LASTEXITCODE -eq 0) {
        Write-Host 'Containerele Wazuh au fost oprite.'
    } else {
        Write-Warning 'Nu am putut opri containerele Wazuh. Verifică dacă Docker Desktop este pornit.'
    }
} else {
    Write-Warning 'wsl.exe nu a fost găsit; nu am putut opri containerele Wazuh.'
}

# Suricata rulează cu drepturi de administrator, deci oprirea ei cere UAC.
$suricataProcesses = Get-Process -Name 'suricata' -ErrorAction SilentlyContinue
if ($suricataProcesses) {
    $stopCommand = "Get-Process -Name 'suricata' -ErrorAction SilentlyContinue | Stop-Process -Force"
    $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($stopCommand))
    $windowsPowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

    Write-Host 'Windows va cere confirmarea administratorului (UAC) pentru oprirea Suricata.'
    try {
        Start-Process -FilePath $windowsPowerShell -Verb RunAs -WindowStyle Hidden -Wait -ArgumentList @(
            '-NoProfile',
            '-ExecutionPolicy', 'Bypass',
            '-EncodedCommand', $encodedCommand
        )
        Write-Host 'Cererea de oprire pentru Suricata a fost trimisă.'
    } catch {
        Write-Warning 'Nu am putut opri Suricata. Confirmă UAC și încearcă din nou.'
    }
} else {
    Write-Host 'Suricata nu rulează.'
}

Write-Host 'Oprirea s-a terminat. Docker Desktop și serviciul agentului Wazuh rămân pornite.'
