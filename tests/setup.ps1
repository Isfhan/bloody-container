# Tries "Bloody Container Setup" the way people use it. It installs, uninstalls and removes WSL, so it runs only on
# a throwaway Windows such as GitHub's. Usage: tests/setup.ps1 -Setup FILE -Case life|nowsl|restart|window
param([Parameter(Mandatory)][string]$Setup, [Parameter(Mandatory)][ValidateSet('life', 'nowsl', 'restart', 'window')][string]$Case)
if (-not $env:GITHUB_ACTIONS) { 'This changes Windows itself, so it runs only on GitHub.'; exit 2 }
$env:WSL_UTF8 = '1'
$app = "$env:LOCALAPPDATA\Programs\Bloody Container"
$disk = "$env:LOCALAPPDATA\Bloody Container\linux\ext4.vhdx"
$wsl = "$env:SystemRoot\System32\wsl.exe"
$menu = "$([Environment]::GetFolderPath('Programs'))\Bloody Container.lnk"
$once = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
$log = "$PWD\setup-$Case.log"
$script:right = 0; $script:wrong = 0

function Test-That($what, $ok) { if ($ok) { $script:right++; "ok    $what" } else { $script:wrong++; "WRONG $what" } }
function Invoke-Setup {
    $t = [Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process $Setup "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG=`"$log`"" -PassThru -Wait
    Write-Host "      Setup ended with $($p.ExitCode) after $([int]$t.Elapsed.TotalSeconds) s"
    $p.ExitCode
}
# The uninstaller goes on as a copy of itself, so its end is when its file has gone.
function Remove-App([string]$more = '') {
    Start-Process "$app\unins000.exe" "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART $more" -Wait
    for ($i = 0; $i -lt 60 -and (Test-Path "$app\unins000.exe"); $i++) { Start-Sleep -Milliseconds 500 }
}
function Get-UserPath { [string][Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment').GetValue('Path', '', 'DoNotExpandEnvironmentNames') }
function Test-Linux { ((cmd /c "$wsl --list --quiet 2>&1" | Out-String) -split '\s+') -contains 'bloody-ubuntu' }
function Invoke-Bctl { (cmd /c "`"$app\bctl.exe`" $args 2>&1" | Out-String).Trim() }
function Get-Web { try { (Invoke-WebRequest -UseBasicParsing http://localhost:8090 -TimeoutSec 10).StatusCode } catch { 0 } }

if ($Case -eq 'life') {
    $path = (Get-UserPath).TrimEnd(';')
    Test-That 'a first install' ((Invoke-Setup) -eq 0)
    Test-That 'the app, the command and the Start menu entry are there' ((Test-Path "$app\Bloody Container.exe") -and (Test-Path "$app\bctl.exe") -and (Test-Path $menu))
    Test-That 'the command is on the PATH, and what was there still is' ((Get-UserPath).Contains($app) -and (Get-UserPath).StartsWith($path))
    Test-That 'a container runs' ((Invoke-Bctl run --rm alpine echo hello) -match '(?m)^hello')
    [void](Invoke-Bctl run -d --name web -p 8090:80 nginx); Start-Sleep 2
    Test-That 'its web page opens in Windows' ((Get-Web) -eq 200)
    Test-That 'Setup again, as for an update' ((Invoke-Setup) -eq 0)
    Test-That 'the container never stopped' ((Get-Web) -eq 200 -and (Invoke-Bctl ps) -match 'Up .*web')
    Test-That 'the PATH has it once' (([regex]::Matches((Get-UserPath), [regex]::Escape($app))).Count -eq 1)
    Remove-App
    Test-That 'uninstalled: the app has gone, the PATH is as before' (-not (Test-Path "$app\Bloody Container.exe") -and -not (Test-Path $menu) -and (Get-UserPath).TrimEnd(';') -eq $path)
    Test-That 'the containers were kept' (Test-Linux)
    Test-That 'installed once more' ((Invoke-Setup) -eq 0)
    Test-That 'the container is back' ((Invoke-Bctl ps -a) -match 'web')
    Remove-App '/containers=delete'
    Test-That 'uninstalled with everything' (-not (Test-Linux) -and -not (Test-Path $disk))
}

if ($Case -eq 'nowsl') {
    & $wsl --uninstall | Out-Null
    cmd /c "$wsl --version >nul 2>&1"
    Test-That 'WSL is not here' ($LASTEXITCODE -ne 0)
    Test-That 'Setup adds WSL and ends well' ((Invoke-Setup) -eq 0)
    Test-That 'a container runs' ((Invoke-Bctl run --rm alpine echo hello) -match '(?m)^hello')
}

if ($Case -eq 'restart') {
    dism.exe /online /disable-feature /featurename:VirtualMachinePlatform /norestart /quiet
    "      dism ended with $LASTEXITCODE"
    Test-That 'Setup asks for a restart' ((Invoke-Setup) -eq 8)
    Test-That 'and goes on after it' ((Get-ItemProperty $once -ErrorAction SilentlyContinue).'Bloody Container Setup' -like '*/restarted=1')
    Test-That 'nothing is half installed' (-not (Test-Path "$app\Bloody Container.exe"))
}

if ($Case -eq 'window') {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
    [void](New-Item -ItemType Directory -Force shots)
    $any = [Windows.Automation.Condition]::TrueCondition
    function Save-Screen($name) {
        $size = [Windows.Forms.Screen]::PrimaryScreen.Bounds.Size
        $picture = New-Object Drawing.Bitmap $size.Width, $size.Height
        [Drawing.Graphics]::FromImage($picture).CopyFromScreen(0, 0, 0, 0, $size)
        $picture.Save("$PWD\shots\$name.png")
    }
    function Get-Button($like) {
        foreach ($w in [Windows.Automation.AutomationElement]::RootElement.FindAll('Children', $any)) {
            if ($w.Current.Name -notlike '*Bloody Container*') { continue }
            foreach ($e in $w.FindAll('Descendants', $any)) { if ($e.Current.Name -like $like -and $e.Current.IsEnabled -and $e.Current.ControlType.ProgrammaticName -eq 'ControlType.Button') { return $e } }
        }
    }
    function Wait-Button($like, $seconds) { for ($i = 0; $i -lt $seconds * 2; $i++) { $b = Get-Button $like; if ($b) { return $b }; Start-Sleep -Milliseconds 500 } }
    # A console or a welcome window that opens by itself would frighten people, and closing it could end the engine.
    function Get-Strangers { [Windows.Automation.AutomationElement]::RootElement.FindAll('Children', $any) | ForEach-Object { $_.Current.Name } | Where-Object { $_ -match 'wsl|Subsystem for Linux|bctl' } }
    function Invoke-Button($b) { if ($b) { $b.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() } }
    Start-Process $Setup "/LOG=`"$log`""
    $b = Wait-Button 'Next*' 30; Test-That 'the first page' ($null -ne $b); Save-Screen '1-welcome'; Invoke-Button $b
    $b = Wait-Button 'Install*' 10; Test-That 'the page before it starts' ($null -ne $b); Save-Screen '2-ready'; Invoke-Button $b
    Start-Sleep 3; Save-Screen '3-working'; Start-Sleep 9; Save-Screen '4-working'
    $b = Wait-Button 'Finish*' 120; Test-That 'the last page' ($null -ne $b); Save-Screen '5-finished'
    $s = Get-Strangers; Test-That "no other window opened $s" (-not $s); Invoke-Button $b
    for ($i = 0; $i -lt 40 -and -not ($a = Get-Process 'Bloody Container' -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    Test-That 'and it opens the app' ($null -ne $a)
    Test-That 'whose engine answers' ($null -ne (Wait-Button 'Stop the engine' 30)); Start-Sleep 2; Save-Screen '6-app'
    $s = Get-Strangers; Test-That "the engine has no window $s" (-not $s)
    $a | Stop-Process
}

"$right right, $wrong wrong"
if ($wrong) { Get-Content $log -ErrorAction SilentlyContinue | Where-Object { $_ -notlike '*bytes done.' } | Select-Object -Last 60; exit 1 }
exit 0
