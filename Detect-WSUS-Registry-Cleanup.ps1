<#
.SYNOPSIS
Detecta registros de WSUS en dispositivos Windows 10/11.

.DESCRIPTION
Busca valores típicos de WSUS en:
- HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate
- HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU
- HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate

Exit 0 = No hay rastros de WSUS
Exit 1 = Se detectaron rastros de WSUS y debe correr remediación
#>

$ErrorActionPreference = "SilentlyContinue"

$LogRoot = "$env:ProgramData\Microsoft\IntuneManagementExtension\Logs\WSUSCleanup"
$LogFile = Join-Path $LogRoot "Detect-WSUSRegistry.log"

if (-not (Test-Path $LogRoot)) {
    New-Item -Path $LogRoot -ItemType Directory -Force | Out-Null
}

function Write-Log {
    param(
        [string]$Message
    )

    $TimeStamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$TimeStamp - $Message" | Out-File -FilePath $LogFile -Append -Encoding UTF8
}

Write-Log "Starting WSUS registry detection."

# Validación simple para Windows Client
try {
    $OS = Get-CimInstance -ClassName Win32_OperatingSystem
    if ($OS.ProductType -ne 1) {
        Write-Log "Device is not a Windows client OS. ProductType: $($OS.ProductType)."
        Write-Output "Not a Windows client OS. No remediation required."
        exit 0
    }
}
catch {
    Write-Log "Could not validate OS type. Continuing detection. Error: $($_.Exception.Message)"
}

$RegistryItems = @(
    @{
        Path   = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
        Values = @(
            "WUServer",
            "WUStatusServer",
            "UpdateServiceUrlAlternate",
            "TargetGroup",
            "TargetGroupEnabled",
            "DoNotConnectToWindowsUpdateInternetLocations",
            "AcceptTrustedPublisherCerts"
        )
    },
    @{
        Path   = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
        Values = @(
            "UseWUServer"
        )
    },
    @{
        Path   = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate"
        Values = @(
            "SusClientId",
            "SusClientIdValidation",
            "PingID",
            "AccountDomainSid"
        )
    }
)

$DetectedItems = New-Object System.Collections.Generic.List[string]

foreach ($Item in $RegistryItems) {
    $Path = $Item.Path

    if (Test-Path $Path) {
        $Properties = Get-ItemProperty -Path $Path

        foreach ($ValueName in $Item.Values) {
            if ($Properties.PSObject.Properties.Name -contains $ValueName) {
                $ValueData = $Properties.PSObject.Properties[$ValueName].Value
                $DetectedItems.Add("$Path\$ValueName = $ValueData")
            }
        }
    }
}

if ($DetectedItems.Count -gt 0) {
    Write-Log "WSUS registry entries detected:"
    foreach ($DetectedItem in $DetectedItems) {
        Write-Log "Detected: $DetectedItem"
    }

    Write-Output "WSUS registry entries detected. Remediation required."
    exit 1
}
else {
    Write-Log "No WSUS registry entries detected."
    Write-Output "No WSUS registry entries detected."
    exit 0
}