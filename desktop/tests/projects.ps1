# Stops, starts and reads a real project through the window. The engine needs one called "shop", with the parts web, db,
# setup (ends by itself, and prints "products added") and orders; web waits for db to be healthy and for setup to finish.
# It starts with all of it up, and leaves it so.
param([string]$Exe, [string]$Socket, [string]$Bctl, [string]$Out)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\window.ps1" -Exe $Exe -Socket $Socket -Bctl $Bctl
New-Item -ItemType Directory -Force $Out | Out-Null
function Assert-That($what, $ok) { if ($ok) { "ok   $what" } else { "FAIL $what"; Save-Shot "$Out\failed.png"; Stop-App; exit 1 } }
Start-App
Assert-That 'the side bar has the page' (Wait-Text 'Projects*')
Invoke-Press 'Projects*'
Assert-That 'the project is listed' (Wait-Text 'All 3 running, 1 finished')
Save-Shot "$Out\projects.png"
Invoke-Press 'shop*'
Assert-That 'its parts and one log are there' ((Wait-Text 'What they print') -and (Wait-Text 'looked for new orders*'))
Assert-That 'the log says it follows' (Wait-Text 'Following')
Start-Sleep 1; Save-Shot "$Out\project.png"
$t = [Diagnostics.Stopwatch]::StartNew()
Invoke-Press 'Stop'
Assert-That 'it says that it stops' (Wait-Text 'Stopping*' 2000)
Assert-That 'all of it stops' (Wait-Text 'Stopped, from*' 15000)
"     stopped after $([int]$t.Elapsed.TotalSeconds) s"
Assert-That 'the log has ended' (Wait-Text 'The log has ended')
Save-Shot "$Out\project-stopped.png"
$t.Restart()
Invoke-Press 'Start'
Assert-That 'it starts again, in order' (Wait-Text 'All 3 running*' 20000)
"     started after $([int]$t.Elapsed.TotalSeconds) s"
Assert-That 'the log goes on' (Wait-Text 'Following' 5000)
Save-Shot "$Out\project-started.png"
Set-Field 'Search*' 'setup'
Assert-That 'the name of a part finds its lines' ((Wait-Text '*that match*') -and (Wait-Text '12 products added') -and -not (Get-All 'looked for new orders*' | Select-Object -First 1))
Assert-That 'no trouble was shown' (-not (Get-One 'Dismiss'))
Stop-App
'all passed'
