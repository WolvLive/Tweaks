#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows 10 PRO — Resource Reduction Tweaks
.DESCRIPTION
    Desabilita bloatware, telemetria, serviços e animações desnecessários
    para liberar CPU e RAM para desenvolvimento.
    Execute como Administrador.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "=== [02] Windows 10 PRO — Resource Reduction Tweaks ===" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# 1. Serviços desnecessários para estação de desenvolvimento
# ---------------------------------------------------------------------------
$servicesToDisable = @(
    'DiagTrack',              # Connected User Experiences and Telemetry
    'dmwappushservice',       # WAP Push
    'MapsBroker',             # Downloaded Maps Manager
    'lfsvc',                  # Geolocation
    'XblAuthManager',         # Xbox Live Auth
    'XblGameSave',            # Xbox Live Game Save
    'XboxNetApiSvc',          # Xbox Live Networking
    'XboxGipSvc',             # Xbox Accessory Management
    'wisvc',                  # Windows Insider
    'WalletService',          # Wallet
    'RetailDemo',             # Retail Demo
    'PhoneSvc',               # Phone Service
    'TapiSrv',                # Telephony
    'fax',                    # Fax
    'icssvc',                 # Windows Mobile Hotspot
    'WMPNetworkSvc',          # WMP Network Sharing
    'SCardSvr',               # Smart Card
    'ScDeviceEnum',           # Smart Card Device Enumeration
    'SCPolicySvc',            # Smart Card Removal Policy
    'DoSvc',                  # Delivery Optimization
    'edgeupdate',             # Microsoft Edge Update
    'edgeupdatem',            # Microsoft Edge Update metered
    'MicrosoftEdgeElevationService',
    'WSearch',                # Windows Search (indexing) — descomente se usar busca
    'Spooler'                 # Print Spooler — descomente se não usar impressora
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
$regTel = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
New-Item -Path $regTel -Force | Out-Null
Set-ItemProperty -Path $regTel -Name 'AllowTelemetry' -Value 0 -Force

$regCEIP = 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows'
New-Item -Path $regCEIP -Force | Out-Null
Set-ItemProperty -Path $regCEIP -Name 'CEIPEnable' -Value 0 -Force

# Desabilita tarefas de diagnóstico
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

# ---------------------------------------------------------------------------
# 3. Desabilita Cortana e Bing Search
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando Cortana e Bing Search..."
$regSearch = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
New-Item -Path $regSearch -Force | Out-Null
Set-ItemProperty -Path $regSearch -Name 'AllowCortana'          -Value 0 -Force
Set-ItemProperty -Path $regSearch -Name 'DisableWebSearch'      -Value 1 -Force
Set-ItemProperty -Path $regSearch -Name 'ConnectedSearchUseWeb' -Value 0 -Force

# ---------------------------------------------------------------------------
# 4. Desabilita animações e efeitos visuais desnecessários
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando animações e efeitos visuais..."
$regDesk = 'HKCU:\Control Panel\Desktop'
Set-ItemProperty -Path $regDesk -Name 'MenuShowDelay'   -Value '0' -Force
Set-ItemProperty -Path $regDesk -Name 'DragFullWindows' -Value '0' -Force

# Configuração visual para "melhor desempenho"
$regVis = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'
New-Item -Path $regVis -Force | Out-Null
Set-ItemProperty -Path $regVis -Name 'VisualFXSetting' -Value 2 -Force

# ---------------------------------------------------------------------------
# 5. Desabilita notificações e Action Center
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando notificações desnecessárias..."
$regNotif = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'
New-Item -Path $regNotif -Force | Out-Null
Set-ItemProperty -Path $regNotif -Name 'DisableNotificationCenter' -Value 1 -Force

# ---------------------------------------------------------------------------
# 6. Desabilita apps em background
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando apps em background..."
$regBgApps = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'
Set-ItemProperty -Path $regBgApps -Name 'GlobalUserDisabled' -Value 1 -Force -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 7. Remove aplicativos bloatware pré-instalados (UWP)
# ---------------------------------------------------------------------------
Write-Host "[+] Removendo apps bloatware UWP..."
$bloatware = @(
    'Microsoft.3DBuilder',
    'Microsoft.BingFinance',
    'Microsoft.BingNews',
    'Microsoft.BingSports',
    'Microsoft.BingWeather',
    'Microsoft.GetHelp',
    'Microsoft.Getstarted',
    'Microsoft.MicrosoftOfficeHub',
    'Microsoft.MicrosoftSolitaireCollection',
    'Microsoft.MixedReality.Portal',
    'Microsoft.People',
    'Microsoft.SkypeApp',
    'Microsoft.Todos',
    'Microsoft.WindowsFeedbackHub',
    'Microsoft.WindowsMaps',
    'Microsoft.Xbox.TCUI',
    'Microsoft.XboxApp',
    'Microsoft.XboxGameOverlay',
    'Microsoft.XboxGamingOverlay',
    'Microsoft.XboxIdentityProvider',
    'Microsoft.XboxSpeechToTextOverlay',
    'Microsoft.YourPhone',
    'Microsoft.ZuneMusic',
    'Microsoft.ZuneVideo'
)
foreach ($app in $bloatware) {
    Get-AppxPackage -Name $app -AllUsers | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
    Write-Host "    Removido (se presente): $app"
}

# ---------------------------------------------------------------------------
# 8. Desabilita Windows Error Reporting
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando Windows Error Reporting..."
$regWER = 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting'
Set-ItemProperty -Path $regWER -Name 'Disabled' -Value 1 -Force

Write-Host "`n[OK] Resource reduction tweaks aplicados. Reinicie para efeito completo." -ForegroundColor Green
