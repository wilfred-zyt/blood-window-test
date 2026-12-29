# Builds the same window with Blood's own packages as folders of this workspace, at the release tag.
$ErrorActionPreference = 'Stop'
$here = $PWD.Path
git clone -q --depth 1 --branch v0.0.26 https://github.com/anomalyco/blood C:\bsrc
New-Item -ItemType Directory -Force C:\ws\app, C:\ws\pkg | Out-Null
foreach ($p in 'abi', 'color', 'gpu', 'motion', 'ui') { Copy-Item "C:\bsrc\pkg\$p" C:\ws\pkg -Recurse }
foreach ($p in 'ui\examples', 'ui\desktop', 'ui\android', 'ui\terminal', 'ui\web', 'abi\export_tests') { Remove-Item "C:\ws\pkg\$p" -Recurse -Force }
Get-ChildItem C:\ws\pkg -Recurse -Filter *_tests.blood | Remove-Item
Copy-Item main.blood C:\ws\app
(Get-Content package.blood -Raw) -replace ', source: \.Blood', '' -replace ', allow_callbacks: \[[^\]]*\]', '' | Set-Content C:\ws\app\package.blood -NoNewline
Set-Content C:\ws\workspace.blood 'Workspace { members: ["app", "pkg/**"] }'
Set-Location C:\ws
blood build probe.main -o "$here\out\probe.exe"
exit $LASTEXITCODE
