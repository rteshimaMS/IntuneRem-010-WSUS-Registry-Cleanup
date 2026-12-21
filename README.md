# Windows Update - limpiar restos de WSUS

Par de scripts para **Microsoft Intune → Devices → Scripts and remediations**.

| Archivo | Rol |
|---|---|
| `Detect-WSUS-Registry-Cleanup.ps1` | Detection script |
| `Remediate-WSUS-Registry-Cleanup.ps1` | Remediation script |

## Qué detecta
En clientes Windows (ProductType 1) busca valores de WSUS: `WUServer`, `WUStatusServer`, `UseWUServer`, `TargetGroup`, `SusClientId`, etc. Si encuentra alguno → `exit 1`. Deja log en `%ProgramData%\Microsoft\IntuneManagementExtension\Logs\WSUSCleanup`.

## Qué remedia
Borra solo esos valores (no toda la configuración de Windows Update), reinicia `wuauserv`, `bits` y `UsoSvc`, y verifica que no queden restos.

## Códigos de salida
- **Detección:** `exit 0` = cumple (no se ejecuta la remediación) · `exit 1` = no cumple (Intune ejecuta la remediación).
- **Remediación:** `exit 0` = remediado · otro código = falló.

## Configuración recomendada en Intune
- Contexto: SYSTEM · PowerShell 64 bits: Sí
- Enforce script signature check: No (o Sí, si firmás los scripts)

## Valores a completar antes de desplegar
No hace falta completar ningún valor.

> Los valores sensibles o propios de un entorno se reemplazaron por `<COMPLETAR: ...>`.

## Observaciones de la revisión
- Si una GPO sigue aplicando WSUS, los valores vuelven y la remediación se repite en cada ciclo: primero hay que quitar la GPO.
- El archivo original tenía doble extensión (`.ps1.ps1`); acá se corrigió.

## Probar antes de desplegar
Probalo en un grupo piloto de dispositivos. Para ejecutarlo manualmente como SYSTEM: `psexec -s -i powershell.exe`.

---
Validado automáticamente: la remediación corrige la misma condición que marca la detección (revisión del código, no del nombre).