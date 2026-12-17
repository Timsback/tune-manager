$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$src=Join-Path $root 'TuneManager.ps1'
$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($src,[ref]$null,[ref]$errors)
if ($errors) {throw ($errors | Out-String)}
foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)){
 if($fn.Name -in 'Get-Tunes','Load-Profiles','Expand-Profiles','Save-Profiles','ConvertTo-PortableEq','Export-TuneProfile','Read-TuneProfile','Import-TuneProfile'){Invoke-Expression $fn.Extent.Text}
}
$lines=Get-Content $src -Encoding UTF8
Invoke-Expression ($lines | Where-Object { $_.StartsWith('$rx = ') })
$box=Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$Lib="$box\lib";$EqStore="$box\store";$ProfF="$box\profiles.json"
$eqdir="$Lib\MW4\V1\eq"
[IO.Directory]::CreateDirectory($eqdir) | Out-Null
[IO.File]::WriteAllText("$Lib\MW4\V1\MW4_V1_16ch_TheaterClear-UltraLoGun_HRIR-KU100.txt",'')
$script:Profiles=@()
function Assert-True($ok,$msg){if(!$ok){throw $msg}}
try {
 $p=[pscustomobject]@{Phone='Casque test';Name='Écoute test';Game='MW4';Ver='V1';Gun='UltraLo';Family='TheaterClear';Hrir='KU100';Boost=0;EqName='test.txt';Out='Sortie privée'}
 $path="$box\test.tmprofile"
 [IO.File]::WriteAllLines("$eqdir\test.txt", [string[]]@('# test','Preamp: -2 dB','Filter 1: ON LSC Fc 105 Hz Gain -2.0 dB Q 0.71','Filter 2: OFF PK Fc 0 Hz Gain 0.0 dB Q 0.000'))
 Export-TuneProfile $p $path
 $raw=[IO.File]::ReadAllText($path)
 Assert-True ($raw -notmatch 'privée|test.txt|"Out"|PhoneFile') 'Local data'
 $pkg=Read-TuneProfile $path
 Import-TuneProfile $pkg
 Load-Profiles
 Assert-True ($script:Profiles.Count -eq 1 -and $script:Profiles[0].Name -eq $p.Name -and !$script:Profiles[0].Out) 'Import'
 $eq=$script:Profiles[0].EqName
 Assert-True ([IO.File]::ReadAllText("$eqdir\$eq") -eq $pkg.Eq -and [IO.File]::ReadAllText("$EqStore\MW4\V1\$eq") -eq $pkg.Eq) 'EQ'
 Import-TuneProfile (Read-TuneProfile $path)
 Load-Profiles
 Assert-True ($script:Profiles.Count -eq 2 -and $script:Profiles[1].Name -eq 'Écoute test (2)' -and $script:Profiles[1].EqName -ne $eq) 'Duplicate'
 foreach($bad in @(@{Eq='Include: bad.txt'},@{Eq='VSTPlugin: bad'},@{Eq='Eval: other = 1'},@{Game='..\x'},@{Boost=13},@{Ver='V2'},@{Format='wrong'},@{Phone="bad$([char]10)name"})){
    $obj=$raw|ConvertFrom-Json
    foreach($key in $bad.Keys){$obj.$key=$bad[$key]}
    [IO.File]::WriteAllText($path,($obj|ConvertTo-Json))
    $failed=$false
    try { Read-TuneProfile $path | Out-Null } catch { $failed=$true }
    Assert-True $failed "Invalid input accepted: $key"
 }
 'Profile tests OK'
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $first=($lines|Select-String '^\[xml\]\$xaml =').LineNumber-1
 $last=($lines|Select-String '^\$xaml.SelectNodes').LineNumber-1
 Invoke-Expression ($lines[$first..$last] -join [Environment]::NewLine)
 foreach($n in 'BtnImportProfile','BtnExportProfile','BtnNewProfile','ProfileScroll'){Assert-True ($null -ne $ui[$n]) $n}
 $first=($lines|Select-String '^\$ui.BtnImportProfile.Add_Click').LineNumber-1
 $last=($lines|Select-String '^\$ui.BtnGameSettings.Add_Click').LineNumber-2
 Invoke-Expression ($lines[$first..$last] -join [Environment]::NewLine)
 $ui.Page3.Visibility='Visible'
 $win.Content.Measure([Windows.Size]::new($win.Width,$win.Height))
 $win.Content.Arrange([Windows.Rect]::new(0,0,$win.Width,$win.Height))
 Assert-True ($ui.BtnImportProfile.ActualWidth -gt 0 -and $ui.BtnImportProfile.Parent.ActualWidth + 150 -lt $ui.Page3.ActualWidth) 'Profile toolbar'
 'WPF OK'
} finally {
 if((Split-Path $box) -eq $env:TEMP -and (Split-Path $box -Leaf) -match '^[a-f0-9-]{36}$'){Remove-Item -LiteralPath $box -Recurse -Force}
}
