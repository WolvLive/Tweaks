#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows Server 2016 VPS — RDP Server Acceleration Tweaks
.DESCRIPTION
    Otimiza o servidor RDP (Remote Desktop Services) para menor latência,
    maior fluidez e menor consumo de banda.
    Execute como Administrador.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "=== [03] Windows Server 2016 — RDP Server Acceleration Tweaks ===" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# 1. Configurações do servidor RDP (Terminal Services)
# ---------------------------------------------------------------------------
$rdpPath  = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
$winstPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'

Write-Host "`n[+] Configurando servidor RDP..."

# Habilita RDP (garantia)
Set-ItemProperty -Path $rdpPath -Name 'fDenyTSConnections' -Value 0 -Force

# ---------------------------------------------------------------------------
# 2. Codec e qualidade de vídeo RDP
# ---------------------------------------------------------------------------
Write-Host "[+] Otimizando codec e qualidade de vídeo RDP..."

# Habilita compressão RDP
Set-ItemProperty -Path $winstPath -Name 'fEnableCompressionOverRDP' -Value 1 -Force -ErrorAction SilentlyContinue

# Habilita RemoteFX / AVC444 se disponível (melhora qualidade visual com menos banda)
$regRFX = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
New-Item -Path $regRFX -Force | Out-Null
Set-ItemProperty -Path $regRFX -Name 'AVC444ModePreferred'         -Value 1  -Force
Set-ItemProperty -Path $regRFX -Name 'AVCHardwareEncodePreferred'   -Value 1  -Force
Set-ItemProperty -Path $regRFX -Name 'fEnableRemoteFXAdvancedRemoteApp' -Value 1 -Force -ErrorAction SilentlyContinue

# Qualidade de compressão de imagem (0 = sem perda, 2 = máxima compressão)
Set-ItemProperty -Path $regRFX -Name 'ImageQuality' -Value 2 -Force -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 3. Taxa de frames RDP
# ---------------------------------------------------------------------------
Write-Host "[+] Aumentando taxa de frames RDP (60 fps)..."
Set-ItemProperty -Path $regRFX -Name 'MaxFrameRate' -Value 60 -Force -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 4. Largura de banda e latência
# ---------------------------------------------------------------------------
Write-Host "[+] Otimizando uso de largura de banda RDP..."

# Detecção automática de largura de banda (desabilita para forçar configuração fixa)
Set-ItemProperty -Path $winstPath -Name 'fDisableAutoDetect' -Value 0 -Force -ErrorAction SilentlyContinue

# Perfil de experiência de rede: LAN (para VPS em datacenter com latência baixa)
# 1 = Modem, 2 = Low Broadband, 3 = Satellite, 4 = High Broadband, 5 = WAN, 6 = LAN
Set-ItemProperty -Path $regRFX -Name 'NetworkAutoDetect' -Value 0 -Force -ErrorAction SilentlyContinue
Set-ItemProperty -Path $regRFX -Name 'ConnectionType'    -Value 6 -Force -ErrorAction SilentlyContinue

# Desabilita features que consomem banda desnecessariamente
Set-ItemProperty -Path $regRFX -Name 'fDisableCpm'       -Value 1 -Force -ErrorAction SilentlyContinue  # Client printer mapping (printer redirection)
Set-ItemProperty -Path $regRFX -Name 'fDisableCdm'       -Value 1 -Force -ErrorAction SilentlyContinue  # Drive redirection
Set-ItemProperty -Path $regRFX -Name 'fDisableLPT'       -Value 1 -Force -ErrorAction SilentlyContinue  # LPT port redirection
Set-ItemProperty -Path $regRFX -Name 'fDisableCcm'       -Value 1 -Force -ErrorAction SilentlyContinue  # COM port redirection
Set-ItemProperty -Path $regRFX -Name 'fDisablePNPRedir'  -Value 1 -Force -ErrorAction SilentlyContinue  # PnP redirection

# ---------------------------------------------------------------------------
# 5. Porta RDP e Keep-Alive
# ---------------------------------------------------------------------------
Write-Host "[+] Configurando Keep-Alive RDP..."
Set-ItemProperty -Path $rdpPath  -Name 'KeepAliveEnable'   -Value 1  -Force
Set-ItemProperty -Path $rdpPath  -Name 'KeepAliveInterval' -Value 1  -Force  # minutos

# ---------------------------------------------------------------------------
# 6. Desabilita NLA obrigatório via policy (opcional — ative se necessário)
# ---------------------------------------------------------------------------
# NLA melhora segurança mas pode adicionar latência em redes lentas.
# Descomente as linhas abaixo para desabilitar NLA:
# Set-ItemProperty -Path $winstPath -Name 'UserAuthentication' -Value 0 -Force
# Set-ItemProperty -Path $regRFX    -Name 'UserAuthentication' -Value 0 -Force

# ---------------------------------------------------------------------------
# 7. Firewall — garante porta RDP aberta
# ---------------------------------------------------------------------------
Write-Host "[+] Verificando regra de firewall RDP..."
$fwRule = Get-NetFirewallRule -DisplayName 'Remote Desktop - User Mode (TCP-In)' -ErrorAction SilentlyContinue
if ($fwRule) {
    Enable-NetFirewallRule -DisplayName 'Remote Desktop - User Mode (TCP-In)'
    Write-Host "    Regra de firewall RDP habilitada."
} else {
    New-NetFirewallRule -DisplayName 'RDP-In' -Direction Inbound -Protocol TCP -LocalPort 3389 -Action Allow | Out-Null
    Write-Host "    Regra de firewall RDP criada."
}

# ---------------------------------------------------------------------------
# 8. Aumenta número máximo de conexões RDP simultâneas
# ---------------------------------------------------------------------------
Write-Host "[+] Configurando limite de sessões RDP..."
Set-ItemProperty -Path $winstPath -Name 'MaxInstanceCount' -Value 999999 -Force -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 9. Desabilita Desktop Composition no RDP para reduzir uso de GPU/VRAM
#    (comente se quiser interface Aero)
# ---------------------------------------------------------------------------
Write-Host "[+] Configurando composição de desktop para sessões RDP..."
Set-ItemProperty -Path $regRFX -Name 'fEnableDesktopComposition' -Value 0 -Force -ErrorAction SilentlyContinue

Write-Host "`n[OK] RDP server acceleration tweaks aplicados. Reinicie o servidor para efeito completo." -ForegroundColor Green
