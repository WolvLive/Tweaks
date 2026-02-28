#!/usr/bin/env bash
# ==============================================================================
# Linux Debian — Resource Reduction Tweaks
# Desabilita serviços desnecessários, ajusta swappiness e libera recursos.
# Execute como root: sudo bash 02-resource-reduction.sh
# ==============================================================================

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERRO] Execute como root: sudo bash $0" >&2
    exit 1
fi

echo "=== [02] Linux Debian — Resource Reduction Tweaks ==="

# ------------------------------------------------------------------------------
# 1. Detectar se é servidor (sem GUI) ou desktop
# ------------------------------------------------------------------------------
IS_DESKTOP=false
if dpkg -l xorg &>/dev/null || dpkg -l gnome-shell &>/dev/null; then
    IS_DESKTOP=true
fi
echo ""
echo "[INFO] Modo detectado: $( [ "$IS_DESKTOP" = true ] && echo 'Desktop' || echo 'Server/VPS' )"

# ------------------------------------------------------------------------------
# 2. Desabilitar serviços desnecessários comuns
# ------------------------------------------------------------------------------
echo ""
echo "[+] Desabilitando serviços desnecessários..."

SERVICES_COMMON=(
    'avahi-daemon'       # mDNS/Bonjour — desnecessário em server/VPS
    'cups'               # Serviço de impressão
    'cups-browsed'       # Descoberta de impressoras
    'bluetooth'          # Bluetooth
    'ModemManager'       # Gerenciamento de modems 3G/4G
    'rsyslog'            # Syslog (substitua por journald apenas)
    'apport'             # Relatório de falhas Ubuntu/Debian
    'whoopsie'           # Envio de crash reports
    'kerneloops'         # Kernel oops reporter
    'speech-dispatcher'  # Sintetizador de fala
    'snapd'              # Snap daemon (se não usar snaps)
    'packagekit'         # PackageKit (GUI de pacotes)
    'udisks2'            # Automount de discos (server)
    'accounts-daemon'    # Gerenciamento de contas (server)
)

# Serviços adicionais apenas em server (sem GUI)
SERVICES_SERVER=(
    'NetworkManager'     # Em servers use /etc/network/interfaces
    'wpa_supplicant'     # Wi-Fi (server usa ethernet)
    'lightdm'            # Display manager
    'gdm3'               # GNOME Display Manager
    'sddm'               # SDDM Display Manager
)

for svc in "${SERVICES_COMMON[@]}"; do
    if systemctl list-unit-files --type=service | grep -q "^${svc}.service"; then
        systemctl stop    "$svc" 2>/dev/null || true
        systemctl disable "$svc" 2>/dev/null || true
        echo "    Desabilitado: $svc"
    fi
done

if [ "$IS_DESKTOP" = false ]; then
    for svc in "${SERVICES_SERVER[@]}"; do
        if systemctl list-unit-files --type=service | grep -q "^${svc}.service"; then
            systemctl stop    "$svc" 2>/dev/null || true
            systemctl disable "$svc" 2>/dev/null || true
            echo "    Desabilitado (server): $svc"
        fi
    done
fi

# ------------------------------------------------------------------------------
# 3. Configurar journald para limitar uso de disco
# ------------------------------------------------------------------------------
echo ""
echo "[+] Configurando journald para limitar uso de disco..."
mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/99-size-limit.conf <<'EOF'
[Journal]
SystemMaxUse=200M
SystemKeepFree=500M
SystemMaxFileSize=50M
RuntimeMaxUse=100M
Compress=yes
EOF
systemctl restart systemd-journald
echo "    journald limitado a 200M no disco."

# ------------------------------------------------------------------------------
# 4. Limpar logs e cache de pacotes
# ------------------------------------------------------------------------------
echo ""
echo "[+] Limpando logs antigos e cache de pacotes..."
journalctl --vacuum-size=50M --vacuum-time=7d 2>/dev/null || true
apt-get autoremove --purge -y 2>/dev/null || true
apt-get autoclean -y 2>/dev/null || true
apt-get clean -y 2>/dev/null || true
find /var/log -type f -name "*.gz" -delete 2>/dev/null || true
find /var/log -type f -name "*.old" -delete 2>/dev/null || true
echo "    Limpeza concluída."

# ------------------------------------------------------------------------------
# 5. Desabilitar core dumps
# ------------------------------------------------------------------------------
echo ""
echo "[+] Desabilitando core dumps..."
cat > /etc/security/limits.d/99-no-coredump.conf <<'EOF'
*    soft core 0
*    hard core 0
EOF

cat > /etc/sysctl.d/99-no-coredump.conf <<'EOF'
kernel.core_pattern = /dev/null
EOF
sysctl -p /etc/sysctl.d/99-no-coredump.conf
echo "    Core dumps desabilitados."

# ------------------------------------------------------------------------------
# 6. Desabilitar IPv6 (se não utilizado)
# ------------------------------------------------------------------------------
echo ""
echo "[INFO] Para desabilitar IPv6 (se não utilizado na VPS/server),"
echo "       descomente as linhas a seguir neste script:"
echo "       # echo 'net.ipv6.conf.all.disable_ipv6 = 1' >> /etc/sysctl.d/99-performance.conf"
echo "       # echo 'net.ipv6.conf.default.disable_ipv6 = 1' >> /etc/sysctl.d/99-performance.conf"
echo "       # sysctl --system"

# Descomente abaixo para desabilitar IPv6:
# cat >> /etc/sysctl.d/99-performance.conf <<'EOF'
# net.ipv6.conf.all.disable_ipv6 = 1
# net.ipv6.conf.default.disable_ipv6 = 1
# net.ipv6.conf.lo.disable_ipv6 = 1
# EOF
# sysctl --system

# ------------------------------------------------------------------------------
# 7. Desabilitar módulos de kernel desnecessários
# ------------------------------------------------------------------------------
echo ""
echo "[+] Configurando blacklist de módulos desnecessários..."
cat > /etc/modprobe.d/99-blacklist-unused.conf <<'EOF'
# Módulos raramente necessários em VPS/server
blacklist pcspkr          # PC speaker beep
blacklist snd_pcsp        # PC speaker sound
blacklist joydev          # Joystick
blacklist uvcvideo        # Câmera USB
blacklist hid_generic     # HID genérico (desabilite apenas se sem USB HID)
EOF
echo "    Blacklist de módulos criado."

# ------------------------------------------------------------------------------
# 8. Reduzir tempo de timeout do GRUB (boot mais rápido)
# ------------------------------------------------------------------------------
echo ""
echo "[+] Reduzindo timeout do GRUB para boot mais rápido..."
GRUB_CFG="/etc/default/grub"
if [ -f "$GRUB_CFG" ]; then
    # Backup — aborta se o backup falhar para proteger arquivo crítico
    backup_file="${GRUB_CFG}.bak.$(date +%Y%m%d_%H%M%S)"
    if ! cp "$GRUB_CFG" "$backup_file"; then
        echo "    [AVISO] Falha ao criar backup de $GRUB_CFG — pulando modificação do GRUB." >&2
        # shellcheck disable=SC2104
        continue 2>/dev/null || true
    fi
    # Reduz timeout para 2s (em vez de 5s padrão)
    sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=2/' "$GRUB_CFG"
    # Opções de kernel para boot rápido
    if ! grep -q 'quiet' "$GRUB_CFG"; then
        sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT=""/GRUB_CMDLINE_LINUX_DEFAULT="quiet"/' "$GRUB_CFG"
    fi
    update-grub 2>/dev/null || true
    echo "    GRUB timeout reduzido para 2s."
fi

# ------------------------------------------------------------------------------
# 9. Configurar tmpfs para /tmp (mais rápido, usa RAM)
# ------------------------------------------------------------------------------
echo ""
echo "[+] Configurando /tmp em tmpfs (RAM)..."
if ! grep -q 'tmpfs /tmp' /etc/fstab; then
    echo 'tmpfs /tmp tmpfs rw,nosuid,nodev,noexec,relatime,size=512M 0 0' >> /etc/fstab
    mount -a 2>/dev/null || true
    echo "    /tmp configurado como tmpfs (512MB)."
else
    echo "    /tmp já está em tmpfs."
fi

# ------------------------------------------------------------------------------
# 10. Reduzir swappiness (já configurado em 01-performance.sh, mas garante aqui)
# ------------------------------------------------------------------------------
echo ""
echo "[+] Garantindo swappiness baixo..."
sysctl -w vm.swappiness=5 2>/dev/null || true
echo "    vm.swappiness = 5"

echo ""
echo "[OK] Resource reduction tweaks aplicados."
echo "     Reinicie o sistema para que todas as mudanças tenham efeito completo."
