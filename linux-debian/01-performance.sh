#!/usr/bin/env bash
# ==============================================================================
# Linux Debian — Performance Tweaks
# Maximiza performance de CPU, I/O, rede e kernel.
# Execute como root: sudo bash 01-performance.sh
# ==============================================================================

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERRO] Execute como root: sudo bash $0" >&2
    exit 1
fi

echo "=== [01] Linux Debian — Performance Tweaks ==="

# ------------------------------------------------------------------------------
# 1. CPU Governor — performance
# ------------------------------------------------------------------------------
echo ""
echo "[+] Configurando CPU governor para 'performance'..."
if command -v cpupower &>/dev/null; then
    cpupower frequency-set -g performance
elif [ -d /sys/devices/system/cpu ]; then
    for cpu in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor; do
        [ -f "$cpu" ] && echo performance > "$cpu" && echo "    $cpu -> performance"
    done
fi

# Persistir via /etc/rc.local ou systemd
if [ ! -f /etc/systemd/system/cpu-governor.service ]; then
cat > /etc/systemd/system/cpu-governor.service <<'EOF'
[Unit]
Description=Set CPU governor to performance
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/bin/bash -c 'for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo performance > "$f"; done'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now cpu-governor.service
echo "    Serviço cpu-governor criado e habilitado."
fi

# ------------------------------------------------------------------------------
# 2. I/O Scheduler — none/mq-deadline para SSD, bfq para HDD
# ------------------------------------------------------------------------------
echo ""
echo "[+] Configurando I/O scheduler..."
for disk in /sys/block/sd* /sys/block/nvme*; do
    [ -d "$disk" ] || continue
    dev=$(basename "$disk")
    rotational=$(cat "$disk/queue/rotational" 2>/dev/null || echo "1")
    sched_file="$disk/queue/scheduler"
    [ -f "$sched_file" ] || continue

    if [ "$rotational" = "0" ]; then
        # SSD/NVMe: none ou mq-deadline
        if grep -q '\[none\]' "$sched_file" 2>/dev/null; then
            echo "    $dev: scheduler já é 'none'"
        elif echo none > "$sched_file" 2>/dev/null; then
            echo "    $dev: scheduler -> none (SSD)"
        elif echo mq-deadline > "$sched_file" 2>/dev/null; then
            echo "    $dev: scheduler -> mq-deadline (SSD)"
        fi
    else
        # HDD: bfq
        if echo bfq > "$sched_file" 2>/dev/null; then
            echo "    $dev: scheduler -> bfq (HDD)"
        fi
    fi
done

# Regras udev para persistir schedulers
cat > /etc/udev/rules.d/60-io-scheduler.rules <<'EOF'
# SSD/NVMe: none scheduler
ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/scheduler}="none"
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"
# HDD: bfq scheduler
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
EOF
echo "    Regras udev para I/O scheduler criadas."

# ------------------------------------------------------------------------------
# 3. Parâmetros de kernel via sysctl
# ------------------------------------------------------------------------------
echo ""
echo "[+] Aplicando parâmetros de kernel (sysctl)..."

cat > /etc/sysctl.d/99-performance.conf <<'EOF'
# ==============================================================================
# Debian Performance Tweaks — sysctl
# ==============================================================================

# --- Memória e Swap ---
# Reduz agressividade de swap (0 = nunca usa swap se tiver RAM livre)
vm.swappiness = 5
# Reduz pressão de cache de dentries/inodes
vm.vfs_cache_pressure = 50
# vm.dirty_ratio e dirty_background_ratio: otimizados para SSD.
# Para sistemas com HDD, aumente para 20-40 e 10-20 respectivamente.
vm.dirty_ratio = 10
vm.dirty_background_ratio = 5
vm.dirty_writeback_centisecs = 3000
vm.dirty_expire_centisecs = 6000
# Mapa de memória máximo para compiladores/IDEs
vm.max_map_count = 262144

# --- Rede ---
# Buffers TCP maiores para maior throughput
net.core.rmem_max = 134217728
net.core.wmem_max = 134217728
net.core.rmem_default = 16777216
net.core.wmem_default = 16777216
net.ipv4.tcp_rmem = 4096 87380 134217728
net.ipv4.tcp_wmem = 4096 65536 134217728
# TCP Fast Open
net.ipv4.tcp_fastopen = 3
# Congestion control BBR (melhor throughput e latência)
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
# Keep-alive TCP
net.ipv4.tcp_keepalive_time = 60
net.ipv4.tcp_keepalive_intvl = 10
net.ipv4.tcp_keepalive_probes = 6
# Reduz TIME_WAIT
net.ipv4.tcp_fin_timeout = 15
net.ipv4.tcp_tw_reuse = 1
# Backlog maior para servidores
net.core.somaxconn = 65535
net.core.netdev_max_backlog = 65536
net.ipv4.tcp_max_syn_backlog = 65536
# Timestamps e SACK
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_sack = 1
# IP forward (desabilite se não for roteador/VPN)
net.ipv4.ip_forward = 0

# --- Kernel ---
# Maior limite de arquivos abertos
fs.file-max = 2097152
# Limite de inotify (bom para VSCode remote e watchers)
fs.inotify.max_user_watches = 524288
fs.inotify.max_user_instances = 512
# Reduz latência de agendamento de kernel
kernel.sched_migration_cost_ns = 5000000
kernel.sched_autogroup_enabled = 1
EOF

sysctl --system
echo "    Parâmetros sysctl aplicados."

# ------------------------------------------------------------------------------
# 4. Habilitar módulo BBR (TCP congestion control)
# ------------------------------------------------------------------------------
echo ""
echo "[+] Habilitando TCP BBR..."
modprobe tcp_bbr 2>/dev/null || true
if ! grep -q 'tcp_bbr' /etc/modules-load.d/*.conf 2>/dev/null; then
    echo 'tcp_bbr' > /etc/modules-load.d/bbr.conf
    echo "    Módulo BBR adicionado ao boot."
fi

# ------------------------------------------------------------------------------
# 5. Limites de arquivos (ulimits) para o sistema
# ------------------------------------------------------------------------------
echo ""
echo "[+] Configurando limites de sistema (ulimits)..."
cat > /etc/security/limits.d/99-performance.conf <<'EOF'
# Aumenta limites de arquivos abertos e processos para todos os usuários
*    soft nofile 1048576
*    hard nofile 1048576
*    soft nproc  65536
*    hard nproc  65536
root soft nofile 1048576
root hard nofile 1048576
EOF
echo "    Limites configurados em /etc/security/limits.d/99-performance.conf"

# ------------------------------------------------------------------------------
# 6. Transparent Huge Pages — madvise (equilíbrio entre performance e latência)
# ------------------------------------------------------------------------------
echo ""
echo "[+] Configurando Transparent Huge Pages (THP)..."
if [ -f /sys/kernel/mm/transparent_hugepage/enabled ]; then
    echo madvise > /sys/kernel/mm/transparent_hugepage/enabled
    echo "    THP -> madvise"
fi

cat > /etc/systemd/system/thp-madvise.service <<'EOF'
[Unit]
Description=Set Transparent Huge Pages to madvise
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/bin/bash -c 'echo madvise > /sys/kernel/mm/transparent_hugepage/enabled'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now thp-madvise.service

# ------------------------------------------------------------------------------
# 7. IRQ Balancing — instalar e habilitar se multi-core
# ------------------------------------------------------------------------------
echo ""
echo "[+] Verificando IRQ balancing..."
if command -v irqbalance &>/dev/null; then
    systemctl enable --now irqbalance
    echo "    irqbalance habilitado."
else
    echo "    irqbalance não instalado. Para instalar: apt-get install -y irqbalance"
fi

echo ""
echo "[OK] Performance tweaks aplicados." 
echo "     Algumas mudanças requerem reinicialização para efeito completo."
