# Builds the simulation: the Godot extension (../bin) and the headless lab (../bin/lab.exe).
# Needs Visual Studio with the C++ workload. The built files are committed, so opening the
# game in Godot does not need this.
param([switch]$LabOnly, [switch]$Asan)
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw "Visual Studio with C++ tools not found" }
$here = $PSScriptRoot; $out = Join-Path (Split-Path $here) "bin"; $obj = Join-Path $env:TEMP "terrains_obj"
New-Item -ItemType Directory -Force $out, $obj | Out-Null
$flags = "/nologo /std:c++20 /O2 /fp:precise /EHsc /MT /W3 /wd4244 /wd4267 /wd4996"
$cmds = @("call `"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul", "cl $flags `"$here\lab.cpp`" /Fo`"$obj\\`" /Fe`"$out\lab.exe`" /link /STACK:16000000")
if ($Asan) { $cmds = @($cmds[0], "cl /nologo /std:c++20 /O1 /Zi /fsanitize=address /D_ITERATOR_DEBUG_LEVEL=0 /EHsc /MT /wd4244 `"$here\lab.cpp`" /Fd`"$obj\asan.pdb`" /Fo`"$obj\asan_`" /Fe`"$out\lab_asan.exe`" /link /STACK:64000000") }
elseif (-not $LabOnly) { $cmds += "cl $flags /LD `"$here\godot_ext.cpp`" /Fo`"$obj\\`" /Fe`"$out\terrains.dll`" /link /STACK:16000000 /IMPLIB:`"$obj\terrains.lib`"" }
$bat = Join-Path $obj "build.bat"; ($cmds -join " || exit /b 1`r`n") | Out-File -Encoding ascii $bat
cmd /c $bat; exit $LASTEXITCODE
