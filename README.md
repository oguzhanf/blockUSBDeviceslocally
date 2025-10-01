# USB Removable Storage Blocking Script

## Overview

This PowerShell script configures Windows local Group Policy to block USB removable storage devices on enterprise laptops. It is designed to be executed during the final stage of WIM (Windows Imaging Format) image deployment to enforce security policies that prevent unauthorized data transfer via USB storage devices.

## Purpose

The script modifies Windows registry settings to:
- **Block read access** to USB removable storage devices
- **Block write access** to USB removable storage devices  
- **Block execute access** to USB removable storage devices
- Apply policies to **all users** on the machine
- Prevent mounting and recognition of USB storage devices

## Features

- ✅ **Idempotent**: Safe to run multiple times without adverse effects
- ✅ **Comprehensive Logging**: Detailed logs for troubleshooting deployment issues
- ✅ **Error Handling**: Robust error handling with meaningful error messages
- ✅ **Verification**: Built-in configuration verification after application
- ✅ **Multiple Device Classes**: Blocks USB drives, external HDDs, portable devices, CD/DVD drives, and more
- ✅ **Enterprise Ready**: Compatible with Windows 10/11 enterprise environments

## Device Classes Blocked

The script blocks the following removable storage device classes:

| Device Class | Description |
|-------------|-------------|
| **Removable Disks** | USB flash drives, external hard drives |
| **CD and DVD Drives** | Optical disc drives |
| **Floppy Drives** | Legacy floppy disk drives |
| **Tape Drives** | Backup tape drives |
| **Windows Portable Devices** | Smartphones, tablets, digital cameras |

## Prerequisites

- **Operating System**: Windows 10 or Windows 11 (Enterprise/Pro editions recommended)
- **PowerShell Version**: PowerShell 5.1 or higher
- **Privileges**: Administrator/SYSTEM privileges required
- **Execution Policy**: Script must be allowed to run (see Execution Policy section below)

## Files Included

- `Block-USBStorage.ps1` - Main PowerShell script to block USB devices
- `Unblock-USBStorage.ps1` - Reversal script to unblock USB devices
- `README.md` - This documentation file

## Installation & Usage

### Standard Execution

1. **Open PowerShell as Administrator**
   ```powershell
   # Right-click PowerShell and select "Run as Administrator"
   ```

2. **Navigate to the script directory**
   ```powershell
   cd C:\Path\To\Script
   ```

3. **Execute the script**
   ```powershell
   .\Block-USBStorage.ps1
   ```

4. **With verbose logging** (optional)
   ```powershell
   .\Block-USBStorage.ps1 -Verbose
   ```

### WIM Image Deployment Integration

#### Method 1: DISM Apply-Unattend (Recommended)

1. **Create an unattend.xml file** with a FirstLogonCommands section:

```xml
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend">
    <settings pass="oobeSystem">
        <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
            <FirstLogonCommands>
                <SynchronousCommand wcm:action="add">
                    <Order>1</Order>
                    <CommandLine>powershell.exe -ExecutionPolicy Bypass -File C:\Windows\Setup\Scripts\Block-USBStorage.ps1</CommandLine>
                    <Description>Block USB Removable Storage</Description>
                </SynchronousCommand>
            </FirstLogonCommands>
        </component>
    </settings>
</unattend>
```

2. **Copy the script to the WIM image**:
   ```powershell
   # Mount the WIM image
   Mount-WindowsImage -ImagePath "C:\Images\install.wim" -Index 1 -Path "C:\Mount"
   
   # Create scripts directory
   New-Item -Path "C:\Mount\Windows\Setup\Scripts" -ItemType Directory -Force
   
   # Copy the script
   Copy-Item "Block-USBStorage.ps1" -Destination "C:\Mount\Windows\Setup\Scripts\"
   
   # Apply unattend.xml
   Use-WindowsUnattend -Path "C:\Mount" -UnattendPath "C:\Path\To\unattend.xml"
   
   # Dismount and save
   Dismount-WindowsImage -Path "C:\Mount" -Save
   ```

#### Method 2: Task Sequence (MDT/SCCM)

1. **Add a "Run PowerShell Script" step** in your task sequence
2. **Configure the step**:
   - **Script Name**: Block-USBStorage.ps1
   - **PowerShell execution policy**: Bypass
   - **Run this step as**: SYSTEM account
   - **Success codes**: 0

#### Method 3: Startup Script via Group Policy (Post-Deployment)

1. **Copy script to SYSVOL**:
   ```powershell
   Copy-Item "Block-USBStorage.ps1" -Destination "\\domain.com\SYSVOL\domain.com\scripts\"
   ```

2. **Configure via Group Policy**:
   - Open Group Policy Management
   - Navigate to: Computer Configuration → Policies → Windows Settings → Scripts → Startup
   - Add the script path
   - Apply to appropriate OUs

#### Method 4: Manual Integration into WIM

```powershell
# Mount the WIM
Mount-WindowsImage -ImagePath "C:\Images\install.wim" -Index 1 -Path "C:\Mount"

# Create setup scripts directory
New-Item -Path "C:\Mount\Windows\Setup\Scripts" -ItemType Directory -Force

# Copy the blocking script
Copy-Item "Block-USBStorage.ps1" -Destination "C:\Mount\Windows\Setup\Scripts\"

# Create a SetupComplete.cmd file to run the script
$SetupCompleteContent = @"
@echo off
powershell.exe -ExecutionPolicy Bypass -File "%WINDIR%\Setup\Scripts\Block-USBStorage.ps1"
"@

Set-Content -Path "C:\Mount\Windows\Setup\Scripts\SetupComplete.cmd" -Value $SetupCompleteContent

# Dismount and commit changes
Dismount-WindowsImage -Path "C:\Mount" -Save
```

## Execution Policy

If you encounter execution policy errors, use one of these methods:

### Temporary Bypass (Single Execution)
```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Block-USBStorage.ps1
```

### Permanent Change (Not Recommended for Production)
```powershell
Set-ExecutionPolicy RemoteSigned -Scope LocalMachine -Force
```

### Sign the Script (Recommended for Enterprise)
Use your organization's code signing certificate to sign the script.

## Verification

### Verify Policy is Applied

1. **Check Registry Settings**:
   ```powershell
   # Check if USB blocking is enabled
   Get-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices\{53f5630d-b6bf-11d0-94f2-00a0c91efb8b}\Deny_Read" -Name "Deny_Read"
   ```

2. **Review Log File**:
   ```powershell
   Get-Content "C:\Windows\Logs\Block-USBStorage.log"
   ```

3. **Test with USB Device**:
   - Insert a USB flash drive
   - The device should not be accessible in File Explorer
   - You may see an "Access Denied" message

4. **Check Group Policy Result**:
   ```powershell
   gpresult /h C:\GPReport.html
   # Open GPReport.html and search for "RemovableStorageDevices"
   ```

### Expected Behavior After Script Execution

- ✅ USB flash drives will not mount or appear in File Explorer
- ✅ External USB hard drives will be blocked
- ✅ Smartphones/tablets connected via USB will not be accessible for file transfer
- ✅ CD/DVD drives will be blocked (if configured)
- ⚠️ USB keyboards, mice, and other HID devices will continue to work normally
- ⚠️ Network drives and internal storage will not be affected

## Log Files

The script creates a detailed log file at:
```
C:\Windows\Logs\Block-USBStorage.log
```

The log includes:
- Timestamp for each operation
- Registry paths modified
- Success/failure status
- Error messages and stack traces
- Verification results

## Troubleshooting

### Issue: Script fails with "Access Denied"
**Solution**: Ensure you're running PowerShell as Administrator

### Issue: Script execution is blocked
**Solution**: Run with `-ExecutionPolicy Bypass` parameter or sign the script

### Issue: USB devices still accessible after running script
**Solution**: 
1. Check the log file for errors
2. Restart the computer to ensure policies are applied
3. Run `gpupdate /force` manually
4. Verify registry keys are set correctly

### Issue: Script fails during WIM deployment
**Solution**:
1. Ensure the script path is correct in SetupComplete.cmd or unattend.xml
2. Check that the script has proper line endings (CRLF for Windows)
3. Review Windows Setup logs at `C:\Windows\Panther\setupact.log`

## Reverting/Unblocking USB Devices

If you need to reverse the USB blocking policy, use the included **Unblock-USBStorage.ps1** script.

### Using the Unblock Script (Recommended)

```powershell
# Run as Administrator
.\Unblock-USBStorage.ps1
```

The unblock script will:
- ✅ Remove all USB blocking registry settings
- ✅ Clean up all device class restrictions (Deny_Read, Deny_Write, Deny_Execute)
- ✅ Force Group Policy update
- ✅ Verify that all policies have been removed
- ✅ Create a detailed log at `C:\Windows\Logs\Unblock-USBStorage.log`

**Note**: A system restart is recommended after unblocking to ensure all changes take full effect.

### Quick Manual Unblock (Alternative)

```powershell
# Run as Administrator
$BasePath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices"

# Remove the entire RemovableStorageDevices policy key
if (Test-Path $BasePath) {
    Remove-Item -Path $BasePath -Recurse -Force
    Write-Host "USB blocking policies removed successfully" -ForegroundColor Green

    # Force Group Policy update
    gpupdate /force

    Write-Host "Please restart the computer for changes to take full effect" -ForegroundColor Yellow
} else {
    Write-Host "No USB blocking policies found" -ForegroundColor Yellow
}
```

### Manual Registry Removal

1. Open Registry Editor (`regedit.exe`) as Administrator
2. Navigate to: `HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows`
3. Delete the `RemovableStorageDevices` key
4. Run `gpupdate /force`
5. Restart the computer

## Security Considerations

- 🔒 This script enforces a **machine-wide policy** that applies to all users, including administrators
- 🔒 Users cannot bypass this restriction without administrator access to modify registry
- 🔒 The policy persists across reboots and user sessions
- ⚠️ Administrators can still modify the registry to disable the policy
- ⚠️ This does not prevent data exfiltration via network, Bluetooth, or other means
- ⚠️ Consider implementing additional DLP (Data Loss Prevention) solutions for comprehensive protection

## Compliance & Auditing

This script helps meet compliance requirements for:
- **NIST 800-171**: Media Protection (3.8.7, 3.8.8)
- **PCI DSS**: Requirement 9 (Physical Access Controls)
- **HIPAA**: Physical Safeguards (164.310)
- **ISO 27001**: A.8.3.1 (Management of removable media)

For audit purposes, the log file provides evidence of policy enforcement.

## Support & Maintenance

### Version History
- **v1.0** (2025-10-01): Initial release

### Known Limitations
- Does not block USB devices that were already connected before the policy was applied (requires reboot)
- Does not affect BitLocker-encrypted USB drives that were authorized before policy application
- Network-based storage and cloud storage are not affected by this policy

## Additional Resources

- [Microsoft Documentation: Control USB Devices](https://learn.microsoft.com/en-us/windows/client-management/control-device-installation-using-group-policy)
- [Windows Registry Reference](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry)
- [Group Policy Settings Reference](https://learn.microsoft.com/en-us/windows/client-management/group-policies-for-enterprise-and-education-editions)

## License

This script is provided as-is for enterprise deployment purposes. Modify and distribute according to your organization's policies.

---

**⚠️ Important**: Always test this script in a non-production environment before deploying to production systems. Ensure you have a documented process to reverse the policy if needed.

