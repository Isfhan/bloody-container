# What the window scripts share. Dot-source it. It starts the app on the engine you name, never the
# installed one, and drives it with UI Automation and posted messages, so your mouse and keyboard stay yours.
# Stop-App closes only the window that Start-App opened.
param([Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$Socket, [Parameter(Mandatory)][string]$Bctl)
$env:BLOODY_SOCKET = $Socket; $env:BLOODY_BCTL = $Bctl
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
if (-not ('Win.Do' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing @"
using System; using System.Runtime.InteropServices; using System.Drawing;
namespace Win { public class Do {
  public struct R { public int L, T, Right, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int t, uint f);
  [DllImport("user32.dll")] public static extern bool ScreenToClient(IntPtr h, ref System.Drawing.Point p);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  public static void Shot(IntPtr h, string p) { R r; GetWindowRect(h, out r); using (var b = new Bitmap(r.Right-r.L, r.B-r.T)) { using (var g = Graphics.FromImage(b)) { var d = g.GetHdc(); PrintWindow(h, d, 2); g.ReleaseHdc(d); } b.Save(p); } }
} }
"@ }
[void][Win.Do]::SetProcessDPIAware()
$all = [Windows.Automation.TreeScope]::Descendants; $any = [Windows.Automation.Condition]::TrueCondition
# It moves beyond the right edge of your screens, so it is not in your way and you are not in its way.
function Start-App { $before = [Win.Do]::GetForegroundWindow(); $script:p = Start-Process -FilePath $Exe -PassThru; while ($p.MainWindowHandle -eq 0) { Start-Sleep -Milliseconds 5; $p.Refresh() }; $script:h = $p.MainWindowHandle; $script:root = [Windows.Automation.AutomationElement]::FromHandle($h) ; [void][Win.Do]::SetWindowPos($h, [IntPtr]1, ([Windows.Forms.SystemInformation]::VirtualScreen.Right + 40), 40, 0, 0, 0x11); [void][Win.Do]::SetForegroundWindow($before) }
function Stop-App { if (-not $p.HasExited) { [void]$p.CloseMainWindow(); if (-not $p.WaitForExit(5000)) { "the window did not close"; $p.Kill() } } }
function Get-All($like) { $root.FindAll($all, $any) | Where-Object { $_.Current.Name -like $like } }
function Get-One($like) { Get-All $like | Where-Object { $_.Current.ControlType.ProgrammaticName -ne 'ControlType.Text' } | Select-Object -First 1 }
function Wait-Text($like, $ms = 5000) { $t = [Diagnostics.Stopwatch]::StartNew(); while ($t.ElapsedMilliseconds -lt $ms) { if (Get-All $like | Select-Object -First 1) { return $true }; Start-Sleep -Milliseconds 30 }; $false }
function Invoke-Press($like) { $e = Get-One $like; if (-not $e) { "nothing to press: $like"; return }; $o = $null; if ($e.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern, [ref]$o)) { $o.Invoke() } else { "cannot press: $like" } }
function Invoke-Last($name) { $e = Get-All $name | Where-Object { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Button' } | Select-Object -Last 1; if ($e) { $e.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() } else { "nothing to press: $name" } }
function Send-Text($text) { foreach ($c in $text.ToCharArray()) { [void][Win.Do]::PostMessage($h, 0x102, [IntPtr][int]$c, [IntPtr]1) }; Start-Sleep -Milliseconds 200 }
function Send-Key($vk) { [void][Win.Do]::PostMessage($h, 0x100, [IntPtr]$vk, [IntPtr]1); [void][Win.Do]::PostMessage($h, 0x101, [IntPtr]$vk, [IntPtr]0xC0000001L); Start-Sleep -Milliseconds 200 }
function Set-Field($label, $text) { $e = Get-All $label | Where-Object { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Edit' } | Select-Object -First 1; if (-not $e) { "no field: $label"; return }; Send-Click $e; Send-Text $text }
# A click posted to the window. SetFocus would bring the window to the front, and what you type would go to it.
function Send-Click($e) { $b = $e.Current.BoundingRectangle; $at = New-Object Drawing.Point ([int]($b.X + $b.Width / 2)), ([int]($b.Y + $b.Height / 2)); [void][Win.Do]::ScreenToClient($h, [ref]$at); $l = [IntPtr](($at.Y -shl 16) -bor $at.X); [void][Win.Do]::PostMessage($h, 0x200, [IntPtr]0, $l); [void][Win.Do]::PostMessage($h, 0x201, [IntPtr]1, $l); [void][Win.Do]::PostMessage($h, 0x202, [IntPtr]0, $l); Start-Sleep -Milliseconds 200 }
function Set-Size($w, $t) { [void][Win.Do]::SetWindowPos($h, [IntPtr]::Zero, 0, 0, $w, $t, 0x16); Start-Sleep -Milliseconds 400 }
# A window that was minimized has no picture. It comes back without becoming the active one (4 is SW_SHOWNOACTIVATE).
function Save-Shot($path) {
    $r = New-Object Win.Do+R; [void][Win.Do]::GetWindowRect($h, [ref]$r)
    if ($r.Right - $r.L -lt 300) { [void][Win.Do]::ShowWindow($h, 4); Start-Sleep -Milliseconds 700; [void][Win.Do]::GetWindowRect($h, [ref]$r) }
    if ($r.Right - $r.L -lt 300) { "no picture, the window is minimized: $path"; return }
    Start-Sleep -Milliseconds 300; [Win.Do]::Shot($h, $path)
}
