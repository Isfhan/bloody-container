# Makes life hard for the app in its real window and checks what it does. Fill the store with crowd.sh first.
# It runs an engine of its own on that store, and ends and restarts that one only.
param([string]$Exe, [string]$Socket, [string]$Bctl, [string]$Store, [string]$Out, [string]$Distro = 'bloody-ubuntu')
if ($Socket -eq '/run/bloody.sock' -or -not $Store) { throw 'name a socket and a store made for this' }
. "$PSScriptRoot\window.ps1" -Exe $Exe -Socket $Socket -Bctl $Bctl
New-Item -ItemType Directory -Force $Out | Out-Null
$script:good = 0; $script:bad = 0
function Test-That($what, $ok) { if ($ok) { $script:good++; "ok    $what" } else { $script:bad++; "WRONG $what" } }
function Use-Linux { wsl.exe -d $Distro -u root --exec env "BLOODY_ROOT=$Store" @args 2>$null }
function Start-Engine { Start-Process wsl.exe -WindowStyle Hidden -ArgumentList "-d $Distro -u root --exec env BLOODY_ROOT=$Store sh -c `"echo `$`$ > $Store/hard.pid; exec $Bctl daemon -H $Socket`"" }
function Stop-Engine { Use-Linux sh -c 'kill $(cat "$BLOODY_ROOT/hard.pid")' }
function Cpu { $p.Refresh(); $p.TotalProcessorTime.TotalMilliseconds }
function Find-Only($text) { [void](Wait-Text 'Filter by name*'); Start-Sleep -Milliseconds 300; Send-Key 27; Set-Field 'Filter by name*' $text }

Start-Engine; Start-Sleep 2
Start-App
Test-That 'hundreds of containers are listed' (Wait-Text 'many-300 *' 15000)
$c = Cpu; Start-Sleep 5; "      idle with the crowd: $([int]((Cpu) - $c)) ms of CPU in 5 s, private $([int]($p.PrivateMemorySize64/1MB)) MB"
Save-Shot "$Out\crowd.png"

foreach ($z in @(300, 200), @(760, 460), @(1000, 600), @(2560, 1400)) { Set-Size $z[0] $z[1]; Save-Shot "$Out\list-$($z[0]).png" }
$r = New-Object Win.Do+R; Set-Size 300 200; [void][Win.Do]::GetWindowRect($h, [ref]$r); Test-That 'the window stays large enough for its buttons' (($r.Right - $r.L) -ge 760)
Find-Only 'very-long'; Invoke-Press 'a-very-long*'; Start-Sleep 1; Save-Shot "$Out\long-name-small.png"
Set-Size 1196 739; Invoke-Press 'Details'; [void](Wait-Text 'Environment'); Save-Shot "$Out\long-name.png"
Invoke-Press 'Rename a-very*'; Start-Sleep 1; Save-Shot "$Out\long-name-question.png"; Invoke-Press 'Cancel'
Invoke-Press 'Back to all containers'

Find-Only 'odd-log'; Invoke-Press 'odd-log *'
Test-That 'colour codes are left out of a log' (Wait-Text 'red tab*')
Test-That 'text cannot turn the reading direction' ([bool](Get-All '*right to left' | Where-Object { $_.Current.Name -notmatch [char]0x202e }))
Test-That 'a line drawn over itself shows its last form' (Wait-Text '100%')
Save-Shot "$Out\odd-log.png"; Invoke-Press 'Back to all containers'

Find-Only 'long-log'; $t = [Diagnostics.Stopwatch]::StartNew(); Invoke-Press 'long-log *'
Test-That 'a log of 100,000 lines opens at its end' (Wait-Text 'line number 100000'); "      after $($t.ElapsedMilliseconds) ms"
Send-Key 0x21; Test-That 'Page Up goes up and stops following' (Wait-Text 'Go to newest')
Invoke-Press 'Go to newest'; Test-That 'and Go to newest comes back' (Wait-Text 'Following'); Invoke-Press 'Back to all containers'

Find-Only 'flood'; Invoke-Press 'flood *'; Start-Sleep 3; $c = Cpu; Start-Sleep 5; "      a log of 2,000 lines a second: $([int]((Cpu) - $c)) ms of CPU in 5 s"
Invoke-Press 'Terminal'; Start-Sleep 2; Send-Text 'seq 1 30000; echo the-end-$((40+2))'; Send-Key 13; Start-Sleep 3
Save-Shot "$Out\full-terminal.png"; "      private with a full terminal: $($p.Refresh(); [int]($p.PrivateMemorySize64/1MB)) MB"; Invoke-Press 'Back to all containers'

Find-Only 'many-1'; foreach ($i in 1..6) { Invoke-Press 'Start many-1' }; Start-Sleep 2
Test-That 'six quick clicks are one start and no trouble' (-not (Get-All 'Could not*' | Select-Object -First 1))

Use-Linux $Bctl run -d --name goner alpine sleep 1000 | Out-Null; Find-Only 'goner'; [void](Wait-Text 'goner *'); Invoke-Press 'goner *'
Test-That 'the page of a new container opens' (Wait-Text 'Delete' 5000); Use-Linux $Bctl rm -f goner | Out-Null
Test-That 'a container deleted elsewhere closes its page' (Wait-Text 'Filter by name*')
Start-Sleep 1; Test-That 'without an error' (-not (Get-All 'Could not*' | Select-Object -First 1)); Send-Key 27

Invoke-Press 'Images*'; Start-Sleep 1; Invoke-Press 'Run'; Start-Sleep 1; Set-Field 'Leave empty*' 'from-the-form'; Set-Field '8080:80' '8101:80'; Invoke-Press 'Always'; Start-Sleep -Milliseconds 300
Invoke-Last 'Run'; Test-That 'a port in use gives the form back with the reason' ((Wait-Text '*8101*use*' 8000) -and (Get-One 'Cancel')); Save-Shot "$Out\port-in-use.png"
$left = Use-Linux $Bctl ps -a | Select-String 'from-the-form'; Test-That 'and leaves no container behind' (-not $left)
Invoke-Press 'Cancel'

Invoke-Press 'Containers*'; Start-Sleep 1; Find-Only 'odd-log'; Invoke-Press 'odd-log *'; Start-Sleep 1; Stop-Engine
Test-That 'when the engine dies the page says so' (Wait-Text 'The engine is not reachable*' 8000); Save-Shot "$Out\engine-gone.png"
Invoke-Press 'Clean up*'; Start-Sleep 1; Start-Engine
Test-That 'when it is back, so is the app' (Wait-Text 'Engine running' 12000)
Test-That 'and Clean up measures without being asked again' (Wait-Text 'Delete stopped' 15000)
Test-That 'no stale error is left' (-not (Get-All 'Could not*' | Select-Object -First 1))
Test-That 'the app is still the same process' (-not $p.HasExited)
Stop-App; Stop-Engine
"$good right, $bad wrong"
