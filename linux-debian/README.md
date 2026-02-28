# Linux Debian — Tweaks

Scripts Bash para máxima performance, redução de uso de recursos e otimização de kernel/rede no Debian.

## Scripts

| Script | Descrição |
|--------|-----------|
| `01-performance.sh` | Governor de CPU, scheduler de I/O, parâmetros de kernel e rede |
| `02-resource-reduction.sh` | Desabilita serviços desnecessários, ajusta swappiness e limpa caches |

## Como executar

Execute como **root**:

```bash
chmod +x *.sh
./01-performance.sh
./02-resource-reduction.sh
```

> **Atenção:** Teste em ambiente de homologação antes de aplicar em produção.
