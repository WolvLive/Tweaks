#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows Server 2016 VPS — Performance Tweaks
.DESCRIPTION
    Maximiza performance de CPU, RAM, disco e rede.
    Execute como Administrador.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "=== [01] Windows Server 2016 — Performance Tweaks ===" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# 1. Plano de energia: Alto Desempenho
# ---------------------------------------------------------------------------
Write-Host "`n[+] Configurando plano de energia: Alto Desempenho..."
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c
# Desabilita hibernate e sleep
powercfg /hibernate off
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /change monitor-timeout-ac 0

# ---------------------------------------------------------------------------
# 2. Ajustes de desempenho visual (somente performance, sem efeitos)
# ---------------------------------------------------------------------------
Write-Host "[+] Ajustando configurações visuais para performance..."
$regPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'
Set-ItemProperty -Path $regPath -Name 'VisualFXSetting' -Value 2 -Force -ErrorAction SilentlyContinue
$regPath2 = 'HKCU:\Control Panel\Desktop'
Set-ItemProperty -Path $regPath2 -Name 'UserPreferencesMask' -Value ([byte[]](0x90,0x12,0x03,0x80,0x10,0x00,0x00,0x00)) -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 3. Prioridade de processos: Background services em baixa prioridade
# ---------------------------------------------------------------------------
Write-Host "[+] Ajustando prioridade de agendamento para foreground..."
$regSched = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
Set-ItemProperty -Path $regSched -Name 'Win32PrioritySeparation' -Value 38 -Force

# ---------------------------------------------------------------------------
# 4. Memória — desabilita paginação do kernel na RAM (se RAM suficiente)
# ---------------------------------------------------------------------------
Write-Host "[+] Ajustando uso de memória virtual..."
$regMem = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
# Mantém arquivo de paginação gerenciado pelo sistema (0 = gerenciado, melhor para VPS)
Set-ItemProperty -Path $regMem -Name 'ClearPageFileAtShutdown' -Value 0 -Force
# Desabilita compressão de memória (consome CPU em VPS)
Disable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 5. Rede — ajustes TCP/IP para baixa latência e alto throughput
# ---------------------------------------------------------------------------
Write-Host "[+] Otimizando pilha de rede TCP/IP..."
# Desabilita Nagle algorithm (reduz latência)
$regTcp = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters'
Set-ItemProperty -Path $regTcp -Name 'TcpNoDelay'         -Value 1 -Force
Set-ItemProperty -Path $regTcp -Name 'TcpAckFrequency'    -Value 1 -Force
Set-ItemProperty -Path $regTcp -Name 'TCPDelAckTicks'     -Value 0 -Force

# Habilita RSS (Receive Side Scaling) e autotuning
netsh int tcp set global autotuninglevel=normal  2>$null
netsh int tcp set global rss=enabled             2>$null
netsh int tcp set global chimney=disabled        2>$null   # chimney pode causar instabilidade em VMs
netsh int tcp set global ecncapability=enabled   2>$null
netsh int tcp set global timestamps=disabled     2>$null
netsh int tcp set global initialRto=2000         2>$null
netsh int tcp set global nonsackrttresiliency=disabled 2>$null

# ---------------------------------------------------------------------------
# 6. Disco — desabilita 8.3 names e last access timestamp (NTFS)
# ---------------------------------------------------------------------------
Write-Host "[+] Otimizando NTFS..."
fsutil behavior set disable8dot3 1       | Out-Null
fsutil behavior set disablelastaccess 1  | Out-Null
fsutil behavior set encryptpagingfile 0  | Out-Null

# ---------------------------------------------------------------------------
# 7. Processor scheduling — afins de VPS (sem NUMA complexo)
# ---------------------------------------------------------------------------
Write-Host "[+] Habilitando Large System Cache desabilitado (Server padrão é correto)..."
# Em Server 2016, LargeSystemCache = 1 favorece cache de arquivos (bom para file servers).
# Para aplicações (ex: app server, RDP), manter 0 (padrão) é melhor.
Set-ItemProperty -Path $regMem -Name 'LargeSystemCache' -Value 0 -Force

# ---------------------------------------------------------------------------
# 8. Desabilita Superfetch / SysMain (desnecessário em VPS SSD)
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando SysMain (Superfetch)..."
Stop-Service -Name SysMain -Force -ErrorAction SilentlyContinue
Set-Service  -Name SysMain -StartupType Disabled -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# 9. Desabilita Windows Search Indexing
# ---------------------------------------------------------------------------
Write-Host "[+] Desabilitando Windows Search Indexing..."
Stop-Service -Name WSearch -Force -ErrorAction SilentlyContinue
Set-Service  -Name WSearch -StartupType Disabled -ErrorAction SilentlyContinue

Write-Host "`n[OK] Performance tweaks aplicados. Reinicie o servidor para efeito completo." -ForegroundColor Green
