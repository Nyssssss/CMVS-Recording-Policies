try { [Console]::Clear() } catch {}

if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    $hostExe = (Get-Process -Id $PID).Path
    if ($PSCommandPath) {
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$PSCommandPath`"")
        Start-Process -FilePath $hostExe -ArgumentList $argList -Wait -NoNewWindow | Out-Null
        exit
    }

    # When launched through irm | iex, download this CMVS script and
    # relaunch it in STA mode while reusing the current console window.
    $tempScript = Join-Path $env:TEMP 'CMVS_Tier_2.ps1'
    try {
        Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/Nyssssss/CMVS-Recording-Policies/main/t2.ps1' -OutFile $tempScript -UseBasicParsing
        Start-Process -FilePath $hostExe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$tempScript`"") -Wait -NoNewWindow | Out-Null
    } catch {
        Write-Warning "CMVS Tier 2 could not restart in STA mode. Run it from Windows PowerShell with STA enabled."
    }
    exit
}

$script:WinFormsLoaded = $false
function Initialize-WinForms {
    if (-not $script:WinFormsLoaded) {
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        [System.Windows.Forms.Application]::EnableVisualStyles()
        $script:WinFormsLoaded = $true
    }
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)
}

$script:LocTier2Version = '2.6.5'

function Open-LocalMachineRegistryKey {
    param([string]$SubKeyPath)

    try {
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
            [Microsoft.Win32.RegistryHive]::LocalMachine,
            [Microsoft.Win32.RegistryView]::Registry64
        )
        if ([string]::IsNullOrWhiteSpace($SubKeyPath)) { return $base }
        return $base.OpenSubKey($SubKeyPath)
    } catch {
        return $null
    }
}

function Add-RegistryKeyFingerprint {
    param(
        [Microsoft.Win32.RegistryKey]$Key,
        [string]$Prefix,
        [System.Collections.Generic.List[string]]$Parts
    )

    foreach ($name in $Key.GetValueNames()) {
        $raw = $Key.GetValue($name)
        if ($null -eq $raw) {
            $Parts.Add("$Prefix|$name=")
        } elseif ($raw -is [byte[]]) {
            $Parts.Add("$Prefix|$name=0x$([BitConverter]::ToString($raw).Replace('-', ''))")
        } else {
            $Parts.Add("$Prefix|$name=$raw")
        }
    }

    foreach ($subName in $Key.GetSubKeyNames()) {
        $subKey = $Key.OpenSubKey($subName)
        if ($subKey) {
            Add-RegistryKeyFingerprint -Key $subKey -Prefix "$Prefix\$subName" -Parts $Parts
            $subKey.Close()
        } else {
            $Parts.Add("$Prefix\$subName=<missing>")
        }
    }
}

# ===============================
# ASCII Banner (CMVS RECORDING POLICY T2)
# ===============================
Write-Host ""
Write-Host "  ==============================" -ForegroundColor Cyan
Write-Host "       CMVS RECORDING POLICY" -ForegroundColor Cyan
Write-Host "  ==============================" -ForegroundColor Cyan
Write-Host ""
Write-Host "CMVS Tier 2 v$($script:LocTier2Version)" -ForegroundColor White
Write-Host ""
Write-Host "========== CMVS CREDITS ==========" -ForegroundColor Cyan
Write-Host "Managed by: Nys" -ForegroundColor White
