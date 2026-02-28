#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows Server 2016 VPS — Resource Reduction Tweaks
.DESCRIPTION
    Desabilita serviços, features e telemetria desnecessários para VPS.
    Execute como Administrador.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "=== [02] Windows Server 2016 — Resource Reduction Tweaks ===" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# 1. Serviços desnecessários em VPS Server 2016
# ---------------------------------------------------------------------------
$servicesToDisable = @(
    'DiagTrack',           # Connected User Experiences and Telemetry
    'dmwappushservice',    # WAP Push Message Routing
    'WMPNetworkSvc',       # Windows Media Player Network Sharing
    'Fax',                 # Fax
    'MapsBroker',          # Downloaded Maps Manager
    'lfsvc',               # Geolocation Service
    'SharedAccess',        # Internet Connection Sharing
    'RetailDemo',          # Retail Demo Service
    'XblAuthManager',      # Xbox Live Auth Manager
    'XblGameSave',         # Xbox Live Game Save
    'XboxNetApiSvc',       # Xbox Live Networking Service
    'wisvc',               # Windows Insider Service
    'WerSvc',              # Windows Error Reporting Service
    'Themes',              # Themes (sem interface gráfica em Server)
    'TabletInputService',  # Touch Keyboard and Handwriting
    'PrintNotify',         # Printer Extensions and Notifications
    'SCardSvr',            # Smart Card
    'ScDeviceEnum',        # Smart Card Device Enumeration Service
    'SCPolicySvc',         # Smart Card Removal Policy
    'wlidsvc',             # Microsoft Account Sign-in Assistant
    'NgcSvc',              # Microsoft Passport
    'NgcCtnrSvc',          # Microsoft Passport Container
    'CDPSvc',              # Connected Devices Platform Service
    'CDPUserSvc',          # Connected Devices Platform User Service
    'PimIndexMaintenanceSvc', # Contact Data
    'OneSyncSvc',          # Sync Host
    'UnistoreSvc',         # User Data Storage
    'UserDataSvc',         # User Data Access
    'WpnService',          # Windows Push Notifications System Service
    'WpnUserService',      # Windows Push Notifications User Service
    'DoSvc',               # Delivery Optimization
    'edgeupdate',          # Microsoft Edge Update Service
    'edgeupdatem',         # Microsoft Edge Update Service (metered)
    'MicrosoftEdgeElevationService'
)

Write-Host "`n[+] Desabilitando serviços desnecessários..."
foreach ($svc in $servicesToDisable) {
    $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
    if ($s) {
        Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue
        Set-Service  -Name $svc -StartupType Disabled -ErrorAction SilentlyContinue
        Write-Host "    Desabilitado: $svc"
    }
}

# ---------------------------------------------------------------------------
# 2. Desabilita telemetria e diagnóstico
# ---------------------------------------------------------------------------
Write-Host "`n[+] Desabilitando telemetria..."

# Telemetria: nível 0 = Security (mínimo, disponível em Server)
$regTel = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
New-Item -Path $regTel -Force | Out-Null
Set-ItemProperty -Path $regTel -Name 'AllowTelemetry' -Value 0 -Force

# Desabilita Customer Experience Improvement Program (CEIP)
$regCEIP = 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows'
New-Item -Path $regCEIP -Force | Out-Null
Set-ItemProperty -Path $regCEIP -Name 'CEIPEnable' -Value 0 -Force

# Desabilita agendamentos de telemetria
$diagTasks = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
    '\Microsoft\Windows\Autochk\Proxy',
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
    '\Microsoft\Windows\Feedback\Siuf\DmClient',
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
)
foreach ($task in $diagTasks) {
    schtasks /Change /TN $task /Disable 2>$null | Out-Null
}
Write-Host "    Tarefas de telemetria desabilitadas."

# ---------------------------------------------------------------------------
# 3. Desabilita Windows Update automático (em VPS, controlar manualmente)
# ---------------------------------------------------------------------------
Write-Host "`n[+] Configurando Windows Update para controle manual..."
$regWU = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
New-Item -Path $regWU -Force | Out-Null
Set-ItemProperty -Path $regWU -Name 'NoAutoUpdate'      -Value 1  -Force
Set-ItemProperty -Path $regWU -Name 'AUOptions'         -Value 2  -Force   # Notify before download
Set-ItemProperty -Path $regWU -Name 'ScheduledInstallDay' -Value 0 -Force

# ---------------------------------------------------------------------------
# 4. Desabilita Cortana e Bing Search
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando Cortana e Bing Search..."
$regSearch = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
New-Item -Path $regSearch -Force | Out-Null
Set-ItemProperty -Path $regSearch -Name 'AllowCortana'              -Value 0 -Force
Set-ItemProperty -Path $regSearch -Name 'DisableWebSearch'          -Value 1 -Force
Set-ItemProperty -Path $regSearch -Name 'ConnectedSearchUseWeb'     -Value 0 -Force

# ---------------------------------------------------------------------------
# 5. Desabilita animações e efeitos visuais
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando animações e efeitos visuais..."
$regDesk = 'HKCU:\Control Panel\Desktop'
Set-ItemProperty -Path $regDesk -Name 'MenuShowDelay'  -Value '0'    -Force
Set-ItemProperty -Path $regDesk -Name 'DragFullWindows' -Value '0'   -Force

$regDWM = 'HKCU:\Software\Microsoft\Windows\DWM'
Set-ItemProperty -Path $regDWM -Name 'EnableAeroPeek'  -Value 0 -Force -ErrorAction SilentlyContinue
Set-ItemProperty -Path $regDWM -Name 'AlwaysHibernateThumbnails' -Value 0 -Force -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 6. Desabilita relatórios de erro do Windows
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando Windows Error Reporting..."
$regWER = 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting'
Set-ItemProperty -Path $regWER -Name 'Disabled' -Value 1 -Force

# ---------------------------------------------------------------------------
# 7. Desabilita IPv6 (se não utilizado na VPS)
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando IPv6 (se não necessário)..."
# Comenta: descomente a linha abaixo se sua VPS não usa IPv6
# Disable-NetAdapterBinding -Name '*' -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue

Write-Host "`n[OK] Resource reduction tweaks aplicados. Reinicie para efeito completo." -ForegroundColor Green
