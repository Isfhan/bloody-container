# Takes a picture of every page in both sets of colours, from a real engine. Nothing is made up and nothing is deleted.
# The engine needs a running container that is called what -Name says, with a shell in it.
# With -Project, the Projects page and the page of that project too.
param([string]$Exe, [string]$Socket, [string]$Bctl, [string]$Out, [string]$Name = 'shop-web', [string]$Image = 'alpine', [string]$Project = '')
. "$PSScriptRoot\window.ps1" -Exe $Exe -Socket $Socket -Bctl $Bctl
New-Item -ItemType Directory -Force $Out | Out-Null
Start-App; if (-not (Wait-Text "$Name*")) { "the list did not come"; Stop-App; return }
Start-Sleep 45   # so that the charts have something to show
foreach ($c in 'dark', 'light') {
    if (Get-One "Use $c colours") { Invoke-Press "Use $c colours" }
    Invoke-Press 'Containers*'; Start-Sleep 1; Save-Shot "$Out\containers-$c.png"
    Invoke-Press "$Name *"; Start-Sleep 2; Save-Shot "$Out\logs-$c.png"
    Invoke-Press 'Terminal'; Start-Sleep 2; Send-Text 'ls --color=always /'; Send-Key 13; Start-Sleep 1; Save-Shot "$Out\terminal-$c.png"
    Invoke-Press 'Stats'; Start-Sleep 1; Save-Shot "$Out\stats-$c.png"
    Invoke-Press 'Details'; Start-Sleep 1; Save-Shot "$Out\details-$c.png"
    Invoke-Press "Rename $Name"; Start-Sleep 1; Save-Shot "$Out\rename-$c.png"; Invoke-Press 'Cancel'
    if ($Project) { Invoke-Press 'Projects*'; Start-Sleep 1; Save-Shot "$Out\projects-$c.png"; Invoke-Press "$Project*"; Start-Sleep 2; Save-Shot "$Out\project-$c.png" }
    Invoke-Press 'Images*'; Start-Sleep 1; Save-Shot "$Out\images-$c.png"
    Invoke-Last 'Run'; Start-Sleep 1; Save-Shot "$Out\run-$c.png"; Invoke-Press 'Cancel'
    Invoke-Press 'Volumes*'; Start-Sleep 1; Save-Shot "$Out\volumes-$c.png"
    Invoke-Press 'Clean up*'; Start-Sleep 2; Save-Shot "$Out\cleanup-$c.png"
    Invoke-Press 'Delete stopped'; Start-Sleep 1; Save-Shot "$Out\cleanup-ask-$c.png"; Invoke-Press 'Cancel'
    Invoke-Press 'AI assistants*'; Start-Sleep 1; Save-Shot "$Out\assistants-$c.png"
    Invoke-Press 'Settings and health*'; Start-Sleep 1; Save-Shot "$Out\health-$c.png"
}
Stop-App
