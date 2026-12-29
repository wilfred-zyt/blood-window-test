# Opens probe.exe, types, adds names, scrolls and presses the link, with a picture after each step.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class W {
  [StructLayout(LayoutKind.Sequential)] public struct P { public int X, Y; }
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Rt, B; }
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref P p);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, int d, UIntPtr e);
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
}
'@
$p = Start-Process .\out\probe.exe -PassThru -RedirectStandardOutput out\stdout.txt -RedirectStandardError out\stderr.txt
$h = [IntPtr]::Zero
foreach ($i in 1..40) { Start-Sleep -Milliseconds 250; $p.Refresh(); if ($p.HasExited) { break }; if ($p.MainWindowHandle -ne 0) { $h = $p.MainWindowHandle; break } }
function Shot($n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $m = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($m); $g.CopyFromScreen(0, 0, 0, 0, $m.Size); $g.Dispose()
  $m.Save("$PWD\out\$n.png"); $m.Dispose()
}
if ($h -eq [IntPtr]::Zero) { Shot 'no-window'; Get-Content out\stderr.txt; throw "no window (exited: $($p.HasExited), code: $($p.ExitCode))" }
Start-Sleep 2
$o = New-Object W+P; [void][W]::ClientToScreen($h, [ref]$o)
$r = New-Object W+R; [void][W]::GetClientRect($h, [ref]$r)
$k = [W]::GetDpiForWindow($h) / 96.0
"window '$($p.MainWindowTitle)' client $($r.Rt)x$($r.B) at $($o.X),$($o.Y) scale $k"
[void][W]::SetForegroundWindow($h)
function Go($x, $y) { [void][W]::SetCursorPos([int]($o.X + $x * $k), [int]($o.Y + $y * $k)); Start-Sleep -Milliseconds 60 }
function Click($x, $y) { Go $x $y; [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40; [W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 120 }
Shot '1-open'
foreach ($n in 'First name', 'Second name', 'a3', 'a4', 'a5', 'a6', 'a7', 'a8', 'a9', 'a10', 'a11', 'a12', 'a13', 'a14', 'a15') {
  Click 80 66; [System.Windows.Forms.SendKeys]::SendWait($n); Start-Sleep -Milliseconds 120
  if ($n -eq 'First name') { Shot '2-typed' }
  Click 479 61
}
Shot '3-added'
Go 200 200
foreach ($i in 1..8) { [W]::mouse_event(0x0800, 0, 0, -120, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60 }
Start-Sleep 1; Shot '4-scrolled'
$before = @(Get-Process msedge, chrome, firefox -ErrorAction SilentlyContinue).Count
Click 80 358; Start-Sleep 6; Shot '5-link'
$after = @(Get-Process msedge, chrome, firefox -ErrorAction SilentlyContinue)
"browser processes before $before, after $($after.Count); titles: $(($after | Where-Object MainWindowTitle | ForEach-Object MainWindowTitle) -join ' | ')"
$p.Refresh(); "still running: $(-not $p.HasExited)"
if (-not $p.HasExited) { [void]$p.CloseMainWindow(); [void]$p.WaitForExit(5000); "closed: $($p.HasExited) code $($p.ExitCode)" }
'--- stderr'; Get-Content out\stderr.txt
