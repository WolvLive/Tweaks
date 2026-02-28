# Tweaks — Performance Laboratory

> **Objetivo:** Maximizar performance, reduzir uso de recursos e acelerar RDP nos três ambientes abaixo.

---

## Ambientes

### 1. [Windows Server 2016 VPS](./windows-server-2016/)
Tweaks para VPS Windows Server 2016:
- Máxima performance de CPU/RAM/disco
- Redução máxima de uso de recursos (serviços desnecessários, visual, telemetria)
- Aceleração máxima de RDP (Remote Desktop Protocol)

### 2. [Windows 10 PRO — Dev / VSCode](./windows-10-pro/)
Tweaks para máquina Windows 10 PRO usada para desenvolvimento em VSCode e acesso remoto a VPS:
- Máxima performance voltada para desenvolvimento
- Redução máxima de uso de recursos em background
- Aceleração máxima do cliente RDP para conectar em VPS Windows e Linux

### 3. [Linux Debian](./linux-debian/)
Tweaks para servidor/desktop Debian:
- Máxima performance de kernel e sistema
- Redução máxima de uso de recursos
- Aceleração de I/O, rede e CPU

---

## Como usar

Cada diretório contém scripts independentes com comentários explicativos.
**Leia cada script antes de executar.**  
Faça backup ou snapshot antes de aplicar qualquer tweak em produção.

---

## Estrutura

```
Tweaks/
├── windows-server-2016/
│   ├── 01-performance.ps1          # Performance de CPU, RAM, disco
│   ├── 02-resource-reduction.ps1   # Desabilita serviços e visual desnecessários
│   └── 03-rdp-acceleration.ps1     # Otimizações de RDP server-side
├── windows-10-pro/
│   ├── 01-performance-dev.ps1      # Performance para desenvolvimento
│   ├── 02-resource-reduction.ps1   # Redução de recursos em background
│   └── 03-rdp-client.ps1           # Aceleração do cliente RDP
└── linux-debian/
    ├── 01-performance.sh            # Kernel, CPU governor, I/O scheduler
    └── 02-resource-reduction.sh     # Desabilita serviços desnecessários
```
