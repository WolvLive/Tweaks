#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows 10 PRO — Dev Performance Tweaks (VSCode focused)
.DESCRIPTION
    Maximiza performance para desenvolvimento com VSCode:
    plano de energia, prioridade de processos, SSD e rede.
    Execute como Administrador.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "=== [01] Windows 10 PRO — Dev Performance Tweaks ===" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# 1. Plano de energia: Alto Desempenho
# ---------------------------------------------------------------------------
Write-Host "`n[+] Configurando plano de energia: Alto Desempenho..."
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c
powercfg /hibernate off
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /change monitor-timeout-ac 0

# ---------------------------------------------------------------------------
# 2. Prioridade de agendamento para processos foreground (dev tools)
# ---------------------------------------------------------------------------
Write-Host "[+] Ajustando prioridade de agendamento (foreground boost)..."
$regSched = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
# 26 = foreground boost máximo (bom para dev interativo)
Set-ItemProperty -Path $regSched -Name 'Win32PrioritySeparation' -Value 26 -Force

# ---------------------------------------------------------------------------
# 3. Alta prioridade para VSCode e Node.js
# ---------------------------------------------------------------------------
Write-Host "[+] Configurando prioridade de CPU para VSCode e ferramentas de dev..."
$devProcesses = @('Code.exe', 'node.exe', 'git.exe', 'pwsh.exe', 'powershell.exe', 'WindowsTerminal.exe')
$regIfeoBase = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
foreach ($proc in $devProcesses) {
    $path = "$regIfeoBase\$proc\PerfOptions"
    New-Item -Path $path -Force | Out-Null
    Set-ItemProperty -Path $path -Name 'CpuPriorityClass'    -Value 3 -Force  # 3 = Above Normal
    Set-ItemProperty -Path $path -Name 'IoPriority'          -Value 3 -Force  # 3 = Normal (alto)
    Set-ItemProperty -Path $path -Name 'PagePriority'        -Value 5 -Force  # 5 = Normal
}
Write-Host "    Processos configurados: $($devProcesses -join ', ')"

# ---------------------------------------------------------------------------
# 4. Otimizações de RAM e paginação
# ---------------------------------------------------------------------------
Write-Host "[+] Otimizando uso de RAM..."
$regMem = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
Set-ItemProperty -Path $regMem -Name 'ClearPageFileAtShutdown' -Value 0 -Force
Set-ItemProperty -Path $regMem -Name 'LargeSystemCache'        -Value 0 -Force  # 0 = favorece apps
# Habilita compressão de memória (bom para máquinas com RAM limitada)
Enable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 5. Rede — baixa latência para dev (API calls, docker, etc.)
# ---------------------------------------------------------------------------
Write-Host "[+] Otimizando pilha TCP/IP para baixa latência..."
$regTcp = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters'
Set-ItemProperty -Path $regTcp -Name 'TcpNoDelay'      -Value 1 -Force
Set-ItemProperty -Path $regTcp -Name 'TcpAckFrequency' -Value 1 -Force
Set-ItemProperty -Path $regTcp -Name 'TCPDelAckTicks'  -Value 0 -Force

netsh int tcp set global autotuninglevel=normal  2>$null
netsh int tcp set global rss=enabled             2>$null
netsh int tcp set global ecncapability=enabled   2>$null

# ---------------------------------------------------------------------------
# 6. Otimizações de disco NTFS (SSD)
# ---------------------------------------------------------------------------
Write-Host "[+] Otimizando NTFS para SSD..."
fsutil behavior set disable8dot3 1       | Out-Null
fsutil behavior set disablelastaccess 1  | Out-Null
fsutil behavior set encryptpagingfile 0  | Out-Null

# Desabilita desfragmentação automática em SSDs (Windows já gerencia TRIM)
$defragTask = '\Microsoft\Windows\Defrag\ScheduledDefrag'
schtasks /Change /TN $defragTask /Disable 2>$null | Out-Null
Write-Host "    Desfragmentação automática desabilitada (SSD — use TRIM)."

# ---------------------------------------------------------------------------
# 7. Desabilita SysMain/Superfetch (desnecessário em SSD)
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando SysMain (Superfetch) — desnecessário em SSD..."
Stop-Service -Name SysMain -Force -ErrorAction SilentlyContinue
Set-Service  -Name SysMain -StartupType Disabled -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 8. GameDVR / GameBar desabilitado (consome recursos)
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando Game DVR e Game Bar..."
$regGameDVR = 'HKCU:\System\GameConfigStore'
New-Item -Path $regGameDVR -Force | Out-Null
Set-ItemProperty -Path $regGameDVR -Name 'GameDVR_Enabled' -Value 0 -Force

$regGameBar = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'
New-Item -Path $regGameBar -Force | Out-Null
Set-ItemProperty -Path $regGameBar -Name 'AllowGameDVR' -Value 0 -Force

# ---------------------------------------------------------------------------
# 9. Ajuste de timer — usa platform clock tick para melhor resolução em VMs
#    Nota: useplatformtick desabilita HPET e usa TSC/platform clock, o que
#    melhora resolução de timer em ambientes virtualizados mas pode aumentar
#    levemente o uso de CPU. Avalie o trade-off em seu hardware.
# ---------------------------------------------------------------------------
Write-Host "[+] Configurando timer de alta resolução..."
# bcdedit permite configurar timer mínimo via useplatformtick
bcdedit /set useplatformtick yes 2>$null | Out-Null
bcdedit /deletevalue useplatformclock   2>$null | Out-Null

Write-Host "`n[OK] Dev performance tweaks aplicados. Reinicie para efeito completo." -ForegroundColor Green
