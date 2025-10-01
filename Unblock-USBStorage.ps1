<#
.SYNOPSIS
    Removes Windows Group Policy settings that block USB removable storage devices.

.DESCRIPTION
    This script reverses the configuration applied by Block-USBStorage.ps1 by removing
    all registry settings that prevent access to USB removable storage devices.
    After running this script, USB storage devices will be accessible again.

.NOTES
    File Name      : Unblock-USBStorage.ps1
    Author         : IT Security Team
    Prerequisite   : PowerShell 5.1 or higher, Administrator privileges
    Version        : 1.0
    Date           : 2025-10-01

.EXAMPLE
    .\Unblock-USBStorage.ps1
    Executes the script to unblock USB removable storage devices.

.EXAMPLE
    .\Unblock-USBStorage.ps1 -Verbose
    Executes the script with verbose logging output.
#>

[CmdletBinding()]
param()

#Requires -RunAsAdministrator

# Script configuration
$ErrorActionPreference = "Stop"
$ScriptVersion = "1.0"
$LogFile = "$env:SystemRoot\Logs\Unblock-USBStorage.log"

# Ensure log directory exists
$LogDir = Split-Path -Path $LogFile -Parent
if (-not (Test-Path -Path $LogDir)) {
    New-Item -Path $LogDir -ItemType Directory -Force | Out-Null
}

#region Functions

function Write-Log {
    <#
    .SYNOPSIS
        Writes a message to both the console and log file.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        
        [Parameter(Mandatory = $false)]
        [ValidateSet('Info', 'Warning', 'Error', 'Success')]
        [string]$Level = 'Info'
    )
    
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $LogMessage = "[$Timestamp] [$Level] $Message"
    
    # Write to log file
    Add-Content -Path $LogFile -Value $LogMessage -ErrorAction SilentlyContinue
    
    # Write to console with appropriate color
    switch ($Level) {
        'Info'    { Write-Host $LogMessage -ForegroundColor Cyan }
        'Warning' { Write-Host $LogMessage -ForegroundColor Yellow }
        'Error'   { Write-Host $LogMessage -ForegroundColor Red }
        'Success' { Write-Host $LogMessage -ForegroundColor Green }
    }
}

function Remove-RegistryKeyIfExists {
    <#
    .SYNOPSIS
        Removes a registry key if it exists.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    
    try {
        if (Test-Path -Path $Path) {
            Remove-Item -Path $Path -Recurse -Force -ErrorAction Stop
            Write-Log "Removed registry key: $Path" -Level Success
            return $true
        } else {
            Write-Log "Registry key not found (already removed): $Path" -Level Info
            return $true
        }
    }
    catch {
        Write-Log "Failed to remove registry key: $Path - Error: $($_.Exception.Message)" -Level Error
        return $false
    }
}

function Remove-RegistryValueIfExists {
    <#
    .SYNOPSIS
        Removes a registry value if it exists.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        
        [Parameter(Mandatory = $true)]
        [string]$Name
    )
    
    try {
        if (Test-Path -Path $Path) {
            $Value = Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
            if ($Value) {
                Remove-ItemProperty -Path $Path -Name $Name -Force -ErrorAction Stop
                Write-Log "Removed registry value: $Path\$Name" -Level Success
                return $true
            } else {
                Write-Log "Registry value not found (already removed): $Path\$Name" -Level Info
                return $true
            }
        } else {
            Write-Log "Registry path not found: $Path" -Level Info
            return $true
        }
    }
    catch {
        Write-Log "Failed to remove registry value: $Path\$Name - Error: $($_.Exception.Message)" -Level Error
        return $false
    }
}

function Get-RemovableStorageClasses {
    <#
    .SYNOPSIS
        Returns the list of removable storage device class GUIDs that were blocked.
    #>
    return @(
        @{
            Name = "RemovableDisks"
            GUID = "{53f5630d-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "Removable Disk Drives (USB Flash Drives, External HDDs)"
        },
        @{
            Name = "CDandDVD"
            GUID = "{53f56308-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "CD and DVD Drives"
        },
        @{
            Name = "FloppyDrives"
            GUID = "{53f56311-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "Floppy Disk Drives"
        },
        @{
            Name = "TapeDrives"
            GUID = "{53f5630b-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "Tape Drives"
        },
        @{
            Name = "WPDDevices"
            GUID = "{6ac27878-a6fa-4155-ba85-f98f491d4f33}"
            Description = "Windows Portable Devices (Smartphones, Tablets, Cameras)"
        }
    )
}

function Unblock-RemovableStorage {
    <#
    .SYNOPSIS
        Removes Group Policy registry settings that block removable storage devices.
    #>
    [CmdletBinding()]
    param()
    
    $Success = $true
    $BasePath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices"
    
    # Get all removable storage device classes
    $DeviceClasses = Get-RemovableStorageClasses
    
    Write-Log "Starting USB removable storage unblocking process..." -Level Info
    Write-Log "Total device classes to process: $($DeviceClasses.Count)" -Level Info
    
    # Remove individual device class restrictions
    foreach ($DeviceClass in $DeviceClasses) {
        Write-Log "Processing: $($DeviceClass.Description)" -Level Info
        
        $DevicePath = "$BasePath\$($DeviceClass.GUID)"
        
        # Remove Deny_Read
        $ReadPath = "$DevicePath\Deny_Read"
        if (-not (Remove-RegistryKeyIfExists -Path $ReadPath)) {
            $Success = $false
        }
        
        # Remove Deny_Write
        $WritePath = "$DevicePath\Deny_Write"
        if (-not (Remove-RegistryKeyIfExists -Path $WritePath)) {
            $Success = $false
        }
        
        # Remove Deny_Execute
        $ExecutePath = "$DevicePath\Deny_Execute"
        if (-not (Remove-RegistryKeyIfExists -Path $ExecutePath)) {
            $Success = $false
        }
        
        # Remove the device class key itself if it's empty
        if (Test-Path -Path $DevicePath) {
            $SubKeys = Get-ChildItem -Path $DevicePath -ErrorAction SilentlyContinue
            if ($null -eq $SubKeys -or $SubKeys.Count -eq 0) {
                if (-not (Remove-RegistryKeyIfExists -Path $DevicePath)) {
                    $Success = $false
                }
            }
        }
    }
    
    # Remove the global Deny_All value if it exists
    if (-not (Remove-RegistryValueIfExists -Path $BasePath -Name "Deny_All")) {
        $Success = $false
    }
    
    # Remove the entire RemovableStorageDevices key if it's empty
    if (Test-Path -Path $BasePath) {
        $SubKeys = Get-ChildItem -Path $BasePath -ErrorAction SilentlyContinue
        $Values = Get-ItemProperty -Path $BasePath -ErrorAction SilentlyContinue
        
        # Check if there are no subkeys and no values (except PS* properties)
        $HasContent = $false
        if ($SubKeys -and $SubKeys.Count -gt 0) {
            $HasContent = $true
        }
        if ($Values) {
            foreach ($Property in $Values.PSObject.Properties) {
                if ($Property.Name -notlike "PS*") {
                    $HasContent = $true
                    break
                }
            }
        }
        
        if (-not $HasContent) {
            Write-Log "RemovableStorageDevices key is empty, removing it..." -Level Info
            if (-not (Remove-RegistryKeyIfExists -Path $BasePath)) {
                $Success = $false
            }
        } else {
            Write-Log "RemovableStorageDevices key still contains other policies, keeping it" -Level Info
        }
    }
    
    return $Success
}

function Update-GroupPolicy {
    <#
    .SYNOPSIS
        Forces a Group Policy update to apply changes immediately.
    #>
    [CmdletBinding()]
    param()
    
    try {
        Write-Log "Forcing Group Policy update..." -Level Info
        $Process = Start-Process -FilePath "gpupdate.exe" -ArgumentList "/force" -Wait -PassThru -NoNewWindow
        
        if ($Process.ExitCode -eq 0) {
            Write-Log "Group Policy updated successfully" -Level Success
            return $true
        } else {
            Write-Log "Group Policy update returned exit code: $($Process.ExitCode)" -Level Warning
            return $false
        }
    }
    catch {
        Write-Log "Failed to update Group Policy: $($_.Exception.Message)" -Level Warning
        return $false
    }
}

function Test-UnblockConfiguration {
    <#
    .SYNOPSIS
        Verifies that USB blocking configuration has been removed.
    #>
    [CmdletBinding()]
    param()
    
    Write-Log "Verifying USB blocking removal..." -Level Info
    
    $AllRemoved = $true
    $BasePath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices"
    $DeviceClasses = Get-RemovableStorageClasses
    
    foreach ($DeviceClass in $DeviceClasses) {
        $DevicePath = "$BasePath\$($DeviceClass.GUID)"
        
        # Check if Deny_Read still exists
        if (Test-Path "$DevicePath\Deny_Read") {
            $ReadValue = Get-ItemProperty -Path "$DevicePath\Deny_Read" -Name "Deny_Read" -ErrorAction SilentlyContinue
            if ($ReadValue.Deny_Read -eq 1) {
                Write-Log "Warning: Deny_Read still exists for $($DeviceClass.Name)" -Level Warning
                $AllRemoved = $false
            }
        }
        
        # Check if Deny_Write still exists
        if (Test-Path "$DevicePath\Deny_Write") {
            $WriteValue = Get-ItemProperty -Path "$DevicePath\Deny_Write" -Name "Deny_Write" -ErrorAction SilentlyContinue
            if ($WriteValue.Deny_Write -eq 1) {
                Write-Log "Warning: Deny_Write still exists for $($DeviceClass.Name)" -Level Warning
                $AllRemoved = $false
            }
        }
        
        # Check if Deny_Execute still exists
        if (Test-Path "$DevicePath\Deny_Execute") {
            $ExecuteValue = Get-ItemProperty -Path "$DevicePath\Deny_Execute" -Name "Deny_Execute" -ErrorAction SilentlyContinue
            if ($ExecuteValue.Deny_Execute -eq 1) {
                Write-Log "Warning: Deny_Execute still exists for $($DeviceClass.Name)" -Level Warning
                $AllRemoved = $false
            }
        }
    }
    
    if ($AllRemoved) {
        Write-Log "Verification: All USB blocking policies have been removed" -Level Success
    } else {
        Write-Log "Verification: Some USB blocking policies still remain" -Level Warning
    }
    
    return $AllRemoved
}

#endregion

#region Main Script Execution

try {
    Write-Log "========================================" -Level Info
    Write-Log "USB Removable Storage Unblocking Script v$ScriptVersion" -Level Info
    Write-Log "========================================" -Level Info
    Write-Log "Execution started by: $env:USERNAME" -Level Info
    Write-Log "Computer name: $env:COMPUTERNAME" -Level Info
    Write-Log "OS Version: $([System.Environment]::OSVersion.VersionString)" -Level Info
    Write-Log "PowerShell Version: $($PSVersionTable.PSVersion.ToString())" -Level Info
    Write-Log "========================================" -Level Info
    
    # Check if running as Administrator
    $CurrentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $IsAdmin = $CurrentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    
    if (-not $IsAdmin) {
        Write-Log "ERROR: This script must be run as Administrator!" -Level Error
        exit 1
    }
    
    # Remove USB blocking configuration
    $UnblockResult = Unblock-RemovableStorage
    
    if (-not $UnblockResult) {
        Write-Log "USB unblocking process completed with some errors. Check log for details." -Level Warning
    }
    
    # Update Group Policy
    Update-GroupPolicy | Out-Null
    
    # Verify configuration removal
    $VerifyResult = Test-UnblockConfiguration
    
    if ($VerifyResult) {
        Write-Log "========================================" -Level Success
        Write-Log "USB removable storage has been successfully unblocked!" -Level Success
        Write-Log "All users on this machine can now access USB removable storage devices." -Level Success
        Write-Log "NOTE: A system restart is recommended to ensure all changes take effect." -Level Warning
        Write-Log "Log file location: $LogFile" -Level Info
        Write-Log "========================================" -Level Success
        exit 0
    } else {
        Write-Log "========================================" -Level Warning
        Write-Log "Unblocking completed but some policies may still remain!" -Level Warning
        Write-Log "Please review the log file: $LogFile" -Level Warning
        Write-Log "A system restart may help clear remaining policies." -Level Warning
        Write-Log "========================================" -Level Warning
        exit 1
    }
}
catch {
    Write-Log "========================================" -Level Error
    Write-Log "CRITICAL ERROR: $($_.Exception.Message)" -Level Error
    Write-Log "Stack Trace: $($_.ScriptStackTrace)" -Level Error
    Write-Log "========================================" -Level Error
    exit 1
}

#endregion

