# Windows Server 2016 VPS — Tweaks

Conjunto de scripts PowerShell para maximizar performance, reduzir uso de recursos e acelerar RDP em VPS Windows Server 2016.

## Scripts

| Script | Descrição |
|--------|-----------|
| `01-performance.ps1` | Ajusta plano de energia, CPU, RAM, disco e rede para máxima performance |
| `02-resource-reduction.ps1` | Desabilita serviços, features e telemetria desnecessários para VPS |
| `03-rdp-acceleration.ps1` | Otimiza o servidor RDP para menor latência e maior fluidez |

## Como executar

Execute como **Administrador** no PowerShell:

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope Process
.\01-performance.ps1
.\02-resource-reduction.ps1
.\03-rdp-acceleration.ps1
```

> **Atenção:** Faça um snapshot da VPS antes de executar os scripts.
