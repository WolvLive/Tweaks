#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows 10 PRO — RDP Client Acceleration Tweaks
.DESCRIPTION
    Configura o cliente RDP do Windows 10 para menor latência e maior fluidez
    ao conectar em VPS Windows Server 2016 e servidores Linux (via xRDP).
    Execute como Administrador.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "=== [03] Windows 10 PRO — RDP Client Acceleration Tweaks ===" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# 1. Configurações globais do cliente RDP (mstsc)
# ---------------------------------------------------------------------------
Write-Host "`n[+] Otimizando cliente RDP (mstsc)..."

$rdpClientBase = 'HKCU:\Software\Microsoft\Terminal Server Client'
New-Item -Path $rdpClientBase -Force | Out-Null

# Desabilita bitmap caching no disco (usa RAM — mais rápido)
Set-ItemProperty -Path $rdpClientBase -Name 'BitmapCachePath'         -Value "$env:TEMP\RDPCache" -Force
Set-ItemProperty -Path $rdpClientBase -Name 'BitmapCacheSize'         -Value 32                    -Force  # MB
Set-ItemProperty -Path $rdpClientBase -Name 'BitmapPersistCacheSize'  -Value 10                   -Force  # MB

# Habilita compressão de dados RDP client-side
Set-ItemProperty -Path $rdpClientBase -Name 'EnableCredSspSupport'    -Value 1 -Force
Set-ItemProperty -Path $rdpClientBase -Name 'AuthenticationLevelOverride' -Value 0 -Force -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 2. Perfil de experiência de rede padrão para conexões RDP
#    (gravado no arquivo .rdp padrão)
# ---------------------------------------------------------------------------
Write-Host "[+] Configurando perfil de rede para LAN (baixa latência)..."
$rdpDefault = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Accessories\Remote Desktop Connection.lnk"
# As configurações são gravadas em Default.rdp do usuário
$defaultRdp = "$env:USERPROFILE\Documents\Default.rdp"

# Principais configurações do Default.rdp:
#   screen mode id:i:2       — modo janela fullscreen
#   session bpp:i:32         — profundidade de cor 32-bit (melhor qualidade)
#   connection type:i:6      — perfil de rede LAN (mínima compressão, máxima qualidade)
#   networkautodetect:i:0    — desabilita detecção automática (usa perfil LAN fixo)
#   compression:i:1          — habilita compressão RDP
#   allow font smoothing:i:1 — habilita ClearType na sessão remota
#   disable menu anims:i:1   — desabilita animações de menu (reduz tráfego)
#   audiomode:i:2            — não redireciona áudio (menos tráfego)
#   redirectprinters:i:0     — não redireciona impressoras (menos overhead)
#   redirectclipboard:i:1    — habilita clipboard compartilhado
$rdpSettings = @"
screen mode id:i:2
use multimon:i:0
desktopwidth:i:1920
desktopheight:i:1080
session bpp:i:32
winposstr:s:0,1,0,0,800,600
compression:i:1
keyboardhook:i:2
audiocapturemode:i:0
videoplaybackmode:i:1
connection type:i:6
networkautodetect:i:0
bandwidthautodetect:i:1
displayconnectionbar:i:1
enableworkspacereconnect:i:0
disable wallpaper:i:0
allow font smoothing:i:1
allow desktop composition:i:1
disable full window drag:i:0
disable menu anims:i:1
disable themes:i:0
disable cursor setting:i:0
bitmapcachepersistenable:i:1
audiomode:i:2
redirectprinters:i:0
redirectcomports:i:0
redirectsmartcards:i:0
redirectclipboard:i:1
redirectposdevices:i:0
autoreconnection enabled:i:1
authentication level:i:2
prompt for credentials:i:0
negotiate security layer:i:1
remoteapplicationmode:i:0
alternate shell:s:
shell working directory:s:
gatewayhostname:s:
gatewayusagemethod:i:4
gatewaycredentialssource:i:4
gatewayprofileusagemethod:i:0
promptcredentialonce:i:0
gatewaybrokeringtype:i:0
use redirection server name:i:0
rdgiskdcproxy:i:0
kdcproxyname:s:
"@

if (-not (Test-Path "$env:USERPROFILE\Documents")) {
    New-Item -Path "$env:USERPROFILE\Documents" -ItemType Directory -Force | Out-Null
}
Set-Content -Path $defaultRdp -Value $rdpSettings -Encoding ASCII
Write-Host "    Default.rdp criado/atualizado: $defaultRdp"

# ---------------------------------------------------------------------------
# 3. Desabilita algoritmo de Nagle para conexões RDP (reduz latência)
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando Nagle algorithm para RDP..."
$regTcp = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters'
Set-ItemProperty -Path $regTcp -Name 'TcpNoDelay'      -Value 1 -Force
Set-ItemProperty -Path $regTcp -Name 'TcpAckFrequency' -Value 1 -Force
Set-ItemProperty -Path $regTcp -Name 'TCPDelAckTicks'  -Value 0 -Force

# Por interface de rede (aplica para todas as interfaces ativas)
$interfaces = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' }
foreach ($iface in $interfaces) {
    $ifPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($iface.InterfaceGuid)"
    if (Test-Path $ifPath) {
        Set-ItemProperty -Path $ifPath -Name 'TcpNoDelay'      -Value 1 -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $ifPath -Name 'TcpAckFrequency' -Value 1 -Force -ErrorAction SilentlyContinue
    }
}

# ---------------------------------------------------------------------------
# 4. Configura QoS para priorizar tráfego RDP (porta 3389)
# ---------------------------------------------------------------------------
Write-Host "[+] Configurando QoS para priorizar tráfego RDP..."
$qosPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\QoS\RDP Priority'
New-Item -Path $qosPath -Force | Out-Null
Set-ItemProperty -Path $qosPath -Name 'Version'           -Value '1.0'   -Force
Set-ItemProperty -Path $qosPath -Name 'Application Name'  -Value 'mstsc.exe' -Force
Set-ItemProperty -Path $qosPath -Name 'Protocol'          -Value 'TCP'   -Force
Set-ItemProperty -Path $qosPath -Name 'Local Port'        -Value '*'     -Force
Set-ItemProperty -Path $qosPath -Name 'Local IP'          -Value '*'     -Force
Set-ItemProperty -Path $qosPath -Name 'Local IP Prefix'   -Value '*'     -Force
Set-ItemProperty -Path $qosPath -Name 'Remote Port'       -Value '3389'  -Force
Set-ItemProperty -Path $qosPath -Name 'Remote IP'         -Value '*'     -Force
Set-ItemProperty -Path $qosPath -Name 'Remote IP Prefix'  -Value '*'     -Force
Set-ItemProperty -Path $qosPath -Name 'DSCP Value'        -Value 46      -Force  # Expedited Forwarding
Set-ItemProperty -Path $qosPath -Name 'Throttle Rate'     -Value -1      -Force  # Sem limite

# ---------------------------------------------------------------------------
# 5. Aumenta prioridade de CPU para mstsc.exe
# ---------------------------------------------------------------------------
Write-Host "[+] Aumentando prioridade de CPU para mstsc.exe..."
$ifeoPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\mstsc.exe\PerfOptions'
New-Item -Path $ifeoPath -Force | Out-Null
Set-ItemProperty -Path $ifeoPath -Name 'CpuPriorityClass' -Value 3 -Force  # Above Normal
Set-ItemProperty -Path $ifeoPath -Name 'IoPriority'       -Value 3 -Force
Set-ItemProperty -Path $ifeoPath -Name 'PagePriority'     -Value 5 -Force

# ---------------------------------------------------------------------------
# 6. Dica: Criar atalhos .rdp otimizados para cada servidor
# ---------------------------------------------------------------------------
Write-Host "`n[INFO] Para criar um atalho .rdp otimizado para seu servidor:"
Write-Host "  1. Abra mstsc.exe"
Write-Host "  2. Configure o servidor e clique em 'Mostrar Opções'"
Write-Host "  3. Em 'Experiência', selecione 'LAN (10 Mbps ou superior)'"
Write-Host "  4. Salve como arquivo .rdp para reutilizar"
Write-Host "  5. O Default.rdp em ~/Documents já está pré-configurado para LAN."

Write-Host "`n[OK] RDP client acceleration tweaks aplicados. Reinicie para efeito completo." -ForegroundColor Green
