<#
Installs Bloody Container for the current user. Run it in the unpacked download:
    powershell -ExecutionPolicy Bypass -File install.ps1
It asks before each thing it does, and touches no WSL distribution but the one named here.
To undo: delete the folder and the Start menu entry it names, and take the folder out of your PATH.
-AppOnly leaves WSL alone.
#>
param([string]$Distro = 'bloody-ubuntu', [switch]$AppOnly, [switch]$Yes)
$ErrorActionPreference = 'Stop'
function Ask($what) { if ($Yes) { return $true }; (Read-Host "$what [y/N]") -match '^(y|yes)$' }
$wsl = "$env:SystemRoot\System32\wsl.exe"
$env:WSL_UTF8 = '1'

if (-not $AppOnly) {
    $have = @(& $wsl --list --quiet) | ForEach-Object { $_.Trim() }
    if ($have -notcontains $Distro) {
        Write-Host "Containers need Linux, which on Windows runs in WSL. There is no distribution called $Distro yet."
        if (-not (Ask "Create it now, with Ubuntu 24.04? Your other distributions are left alone.")) { Write-Host 'Nothing changed.'; exit 1 }
        & $wsl --install -d Ubuntu-24.04 --name $Distro --no-launch
        if ($LASTEXITCODE -ne 0) { Write-Host 'WSL could not do that. If it is not set up yet, run "wsl --install" as administrator, restart, and run this again.'; exit 1 }
    }
    if (-not (Ask "Put the engine in $Distro, as /usr/local/bin/bctl?")) { Write-Host 'The engine was not installed.'; exit 1 }
    # The folder is given to WSL as its working directory, so that no path has to be translated.
    & $wsl -d $Distro --cd $PSScriptRoot -u root --exec install -m 755 bctl-linux /usr/local/bin/bctl
    if ($LASTEXITCODE -ne 0) { Write-Host 'The engine could not be copied.'; exit 1 }
    & $wsl -d $Distro -u root --exec sh -c 'command -v iptables >/dev/null || { apt-get update && apt-get install -y iptables; }'
    if ($LASTEXITCODE -ne 0) { Write-Host "Containers need iptables for their network. Install it in $Distro." }
}

$to = "$env:LOCALAPPDATA\Programs\Bloody Container"
if (Ask "Put the app and the bctl command in $to, with a Start menu entry, and add that folder to your PATH?") {
    New-Item -ItemType Directory -Force $to | Out-Null
    Copy-Item "$PSScriptRoot\Bloody Container.exe", "$PSScriptRoot\bctl.exe" $to -Force
    $s = (New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Programs'))\Bloody Container.lnk")
    $s.TargetPath = "$to\Bloody Container.exe"
    $s.Save()
    # Read and written as it is stored, so that names like %USERPROFILE% in it stay names.
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    $path = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    if (($path -split ';') -notcontains $to) { $key.SetValue('Path', (($path.TrimEnd(';'), $to | Where-Object { $_ }) -join ';'), 'ExpandString') }
    $key.Close()
    # Tells running programs that the environment changed; setting and clearing a name does it.
    [Environment]::SetEnvironmentVariable('BLOODY_INSTALL', '1', 'User'); [Environment]::SetEnvironmentVariable('BLOODY_INSTALL', $null, 'User')
    if ($Distro -ne 'bloody-ubuntu') { [Environment]::SetEnvironmentVariable('BLOODY_DISTRO', $Distro, 'User') }
    Write-Host 'Done. Open a new terminal and try: bctl run --rm alpine echo hello'
}
