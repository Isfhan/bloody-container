# Starts containers from the window with a volume and with a folder of this computer. The engine needs the image redis:alpine.
# -Folder is an empty folder of this computer, best with a space and letters such as ü in its name.
param([string]$Exe, [string]$Socket, [string]$Bctl, [string]$Out, [string]$Folder)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\window.ps1" -Exe $Exe -Socket $Socket -Bctl $Bctl
Add-Type 'using System; using System.Runtime.InteropServices; public class Dlg { [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t); [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr h, int id); [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, string l); [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l); }'
New-Item -ItemType Directory -Force $Out | Out-Null
function Assert-That($what, $ok) { if ($ok) { "ok   $what" } else { "FAIL $what"; Save-Shot "$Out\failed.png"; Stop-App; exit 1 } }
function Open-Form { Invoke-Press 'Images*'; Assert-That 'the image is there' (Wait-Text 'redis:alpine'); $row = Get-All 'redis:alpine' | Select-Object -First 1; $y = $row.Current.BoundingRectangle.Y
    $b = Get-All 'Run' | Where-Object { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Button' } | Sort-Object { [Math]::Abs($_.Current.BoundingRectangle.Y - $y) } | Select-Object -First 1
    $b.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); Assert-That 'the form is open' (Wait-Text 'Keep data in') }
Start-App
Assert-That 'the engine is on' (Wait-Text 'Engine on' 15000)
Open-Form
Set-Field 'Leave empty*' 'kept-one'; Set-Field 'A name, or a folder*' 'mydata'
Invoke-Last 'Run'; Assert-That 'half of it is refused, in words' (Wait-Text 'Say which folder in the container*')
Set-Field '/var/lib/mysql' '/data'
Assert-That 'the command is shown' (Wait-Text '*-v mydata:/data redis:alpine')
Save-Shot "$Out\run.png"
Invoke-Last 'Run'; Invoke-Press 'Containers*'; Assert-That 'it runs' (Wait-Text 'kept-one' 15000)
Invoke-Press 'Volumes*'; Assert-That 'the volume is there' (Wait-Text 'mydata')
Open-Form
Set-Field 'Leave empty*' 'kept-two'; Set-Field 'A name, or a folder*' $Folder; Set-Field '/var/lib/mysql' '/data'
Invoke-Last 'Run'; Invoke-Press 'Containers*'; Assert-That 'one with a folder runs' (Wait-Text 'kept-two' 15000)
Open-Form
Invoke-Press 'Choose folder'
$d = [IntPtr]::Zero; foreach ($i in 1..100) { $d = [Dlg]::FindWindow('#32770', 'Choose a folder for the container'); if ($d -ne [IntPtr]::Zero) { break }; Start-Sleep -Milliseconds 50 }
Assert-That 'the window for folders opens' ($d -ne [IntPtr]::Zero)
Start-Sleep 1; [void][Dlg]::PostMessage($d, 0x10, [IntPtr]::Zero, [IntPtr]::Zero)
Assert-That 'the form is still there after Cancel' (Wait-Text 'Keep data in')
Start-Sleep -Milliseconds 500; Assert-That 'and says nothing wrong' (-not (Get-All 'The window to choose*' | Select-Object -First 1))
# The same again, and now a folder is chosen. 1152 is the field of that window, 1 its button, in every language.
Invoke-Press 'Choose folder'
$d = [IntPtr]::Zero; foreach ($i in 1..100) { $d = [Dlg]::FindWindow('#32770', 'Choose a folder for the container'); if ($d -ne [IntPtr]::Zero) { break }; Start-Sleep -Milliseconds 50 }
Assert-That 'it opens a second time' ($d -ne [IntPtr]::Zero); Start-Sleep 1
[void][Dlg]::SendMessage([Dlg]::GetDlgItem($d, 1152), 0xC, [IntPtr]::Zero, $Folder); [void][Dlg]::PostMessage([Dlg]::GetDlgItem($d, 1), 0xF5, [IntPtr]::Zero, [IntPtr]::Zero); Start-Sleep 1
$f = Get-All 'A name, or a folder*' | Where-Object { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Edit' } | Select-Object -First 1
$said = $f.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value
Assert-That "the chosen folder is in the form: $said" ($said -eq $Folder)
Stop-App
'all passed'
