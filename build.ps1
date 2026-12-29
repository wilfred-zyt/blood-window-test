# Builds a Blood program on Windows. It installs nothing except Blood itself, unpacked in its own folder.
#   -Do check   says what is on this PC and what is missing. Changes nothing.
#   -Do build   gets Blood 0.0.26 if it isn't there, runs the tests and builds the program.
param(
  [ValidateSet('check', 'build')] [string]$Do = 'check',
  [Parameter(Mandatory)] [string]$App,
  [Parameter(Mandatory)] [string]$Entry,
  [Parameter(Mandatory)] [string]$Out
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$blood = Join-Path $env:LOCALAPPDATA 'Blood\0.0.26'
$sha = '99ce754484151e748bb0a02d67c5e2889c25ba56f1b1a805a28bc4d96d3f3cbb'

function Vs {
  $w = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
  if (Test-Path $w) { & $w -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath }
}
function Clang {
  $found = @("$env:ProgramFiles\LLVM\bin\clang.exe")
  $c = Get-Command clang.exe -ErrorAction SilentlyContinue; if ($c) { $found += $c.Source }
  foreach ($f in $found) { if (Test-Path $f) { return $f } }
}
function Where-Is($n) { $c = Get-Command $n -ErrorAction SilentlyContinue | Select-Object -First 1; if ($c) { $c.Source } else { 'missing' } }

$vs = Vs; $clang = Clang
$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1

if ($Do -eq 'check') {
  "Windows:            $((Get-CimInstance Win32_OperatingSystem).Caption) $([Environment]::OSVersion.Version)"
  "Processor:          $((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)"
  "Graphics:           $((Get-CimInstance Win32_VideoController | ForEach-Object { "$($_.Name) (driver $($_.DriverVersion))" }) -join '; ')"
  "Free on C:          $([math]::Round((Get-PSDrive C).Free / 1GB)) GB"
  "C++ build tools:    $(if ($vs) { $vs } else { 'missing' })"
  "Windows SDK:        $(if ($sdk) { $sdk.Name } else { 'missing' })"
  "LLVM (clang):       $(if ($clang) { "$clang, $((& $clang --version | Select-Object -First 1))" } else { 'missing' })"
  "Blood 0.0.26:       $(if (Get-ChildItem $blood -Recurse -Filter blood.exe -ErrorAction SilentlyContinue) { $blood } else { 'missing' })"
  foreach ($n in 'git', 'claude', 'py', 'python', 'yt-dlp', 'ffmpeg') { "$("${n}:".PadRight(20))$(Where-Is $n)" }
  return
}

if (-not $vs -or -not $sdk) { throw "Microsoft's C++ build tools or the Windows SDK are missing" }
if (-not $clang) { throw 'LLVM is missing' }
$exe = Get-ChildItem $blood -Recurse -Filter blood.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $exe) {
  $zip = Join-Path $env:TEMP 'blood-0.0.26.zip'
  Invoke-WebRequest -UseBasicParsing -OutFile $zip 'https://github.com/anomalyco/blood/releases/download/v0.0.26/blood-0.0.26-windows-x86_64.zip'
  if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $sha) { Remove-Item $zip; throw 'The Blood download does not match its checksum, so it was not unpacked' }
  New-Item -ItemType Directory -Force $blood | Out-Null
  & "$env:SystemRoot\System32\tar.exe" -xf $zip -C $blood
  Remove-Item $zip
  $exe = Get-ChildItem $blood -Recurse -Filter blood.exe | Select-Object -First 1
}
Import-Module (Join-Path $vs 'Common7\Tools\Microsoft.VisualStudio.DevShell.dll')
Enter-VsDevShell -VsInstallPath $vs -SkipAutomaticLocation -DevCmdArguments '-arch=amd64 -host_arch=amd64' | Out-Null
$env:PATH = "$(Split-Path $clang);$($exe.DirectoryName);$env:PATH"
$Out = [IO.Path]::GetFullPath([IO.Path]::Combine((Get-Location).Path, $Out))
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
Push-Location $App
# Blood and clang write notes to stderr, which Windows PowerShell would take for failures.
$ErrorActionPreference = 'Continue'
try {
  & $exe.FullName --version
  '--- tests'
  & $exe.FullName test
  "tests ended with code $LASTEXITCODE"
  '--- build'
  & $exe.FullName build $Entry -o $Out
  if ($LASTEXITCODE -ne 0) { throw "the build failed (code $LASTEXITCODE)" }
} finally { Pop-Location }
Get-Item $Out | Format-List FullName, Length
