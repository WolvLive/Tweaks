# Windows 10 PRO — Dev / VSCode Tweaks

Scripts PowerShell para máxima performance de desenvolvimento em VSCode, redução de recursos em background e aceleração do cliente RDP para acessar VPS Windows e Linux.

## Scripts

| Script | Descrição |
|--------|-----------|
| `01-performance-dev.ps1` | Performance voltada para desenvolvimento: plano de energia, prioridade de processos, SSD |
| `02-resource-reduction.ps1` | Desabilita bloatware, telemetria, serviços e animações desnecessários |
| `03-rdp-client.ps1` | Configura o cliente RDP do Windows 10 para menor latência e maior qualidade de conexão |

## Como executar

Execute como **Administrador** no PowerShell:

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope Process
.\01-performance-dev.ps1
.\02-resource-reduction.ps1
.\03-rdp-client.ps1
```

> **Atenção:** Faça backup do sistema antes de aplicar os tweaks.
