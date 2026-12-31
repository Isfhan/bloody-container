# How fast the app starts and what it costs while it does nothing: three starts, then ten idle seconds.
param([string]$Exe, [string]$Socket, [string]$Bctl, [string]$Row)
. "$PSScriptRoot\window.ps1" -Exe $Exe -Socket $Socket -Bctl $Bctl
foreach ($i in 1..3) {
    $t = [Diagnostics.Stopwatch]::StartNew(); Start-App; $w = $t.ElapsedMilliseconds; $ok = Wait-Text $Row; $l = $t.ElapsedMilliseconds
    "start ${i}: window after $w ms, list after $l ms (found: $ok)"
    if ($i -lt 3) { Stop-App }
}
Start-Sleep 5; $p.Refresh(); $c = $p.TotalProcessorTime.TotalMilliseconds; Start-Sleep 10; $p.Refresh()
"idle 10 s: $([math]::Round($p.TotalProcessorTime.TotalMilliseconds - $c, 1)) ms of CPU; private $([int]($p.PrivateMemorySize64/1MB)) MB, working set $([int]($p.WorkingSet64/1MB)) MB; $($p.Threads.Count) threads"
