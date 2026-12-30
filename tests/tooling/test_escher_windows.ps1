param([Parameter(Mandatory=$true)][string]$RuntimePath,
      [Parameter(Mandatory=$true)][string]$EvidencePath,
      [switch]$Graphical,
      [switch]$InclinedRoute,
      [switch]$ScenarioPlatform)
$ErrorActionPreference = 'Stop'
$stage = Join-Path $env:TEMP ('QBERTESCHE portable test ' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
New-Item -ItemType Directory -Path $EvidencePath -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $RuntimePath 'QBERTESCHE.exe') -Destination $stage
Copy-Item -LiteralPath (Join-Path $RuntimePath 'QBERTESCHE.pck') -Destination $stage
$mode = if ($Graphical) {'graphical'} else {'headless'}
$arguments = @('--audio-driver','Dummy','--log-file',('"'+(Join-Path $stage 'engine.log')+'"'))
if (-not $Graphical) {$arguments += @('--headless','--quit-after','60')}
$start = New-Object System.Diagnostics.ProcessStartInfo
$start.FileName = Join-Path $stage 'QBERTESCHE.exe'
$start.Arguments = $arguments -join ' '
$start.WorkingDirectory = $stage
$start.UseShellExecute = $false
$start.EnvironmentVariables['APPDATA'] = Join-Path $stage 'data'
$start.EnvironmentVariables['LOCALAPPDATA'] = Join-Path $stage 'local'
$process = [System.Diagnostics.Process]::Start($start)
$keys = @()
$captures = @()
try {
    if ($Graphical) {
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class QbertescheWindow {
 [DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
 [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
 [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr handle, IntPtr insertAfter, int x, int y, int cx, int cy, uint flags);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr handle);
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr handle, out Rect rect);
 [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr handle, ref Point point);
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr handle, uint msg, IntPtr wParam, IntPtr lParam);
 [StructLayout(LayoutKind.Sequential)] public struct Rect { public int left,top,right,bottom; }
 [StructLayout(LayoutKind.Sequential)] public struct Point { public int x,y; }
}
'@
        [QbertescheWindow]::SetProcessDPIAware() | Out-Null
        Start-Sleep -Milliseconds 1600
        $process.Refresh()
        $handle = $process.MainWindowHandle
        if ($handle -eq [IntPtr]::Zero) {throw 'No game window handle.'}
        [QbertescheWindow]::SetForegroundWindow($handle) | Out-Null
        Start-Sleep -Milliseconds 300
        $routeKeys = if ($ScenarioPlatform) {@('{ENTER}','{TAB}','{TAB}','{TAB}','{ENTER}','{ENTER}','{RIGHT}','{DOWN}','{DOWN}','{DOWN}','p','{F11}','{F11}')} elseif ($InclinedRoute) {@('{ENTER}','{ENTER}','{RIGHT}','{DOWN}','{DOWN}','{DOWN}','p','{F11}','{F11}')} else {@('{ENTER}','{ENTER}','{RIGHT}','{LEFT}','p','{F11}','{F11}')}
        foreach ($key in $routeKeys) {
            if ([QbertescheWindow]::GetForegroundWindow() -ne $handle) {throw 'Game is not foreground; no input sent.'}
            if ($key -eq 'p') {
                # P is a physical-key action: inject a real P scan code, not Unicode text.
                [QbertescheWindow]::keybd_event(0x50,0x19,0,[UIntPtr]::Zero)
                Start-Sleep -Milliseconds 40
                [QbertescheWindow]::keybd_event(0x50,0x19,2,[UIntPtr]::Zero)
            } else {
                [System.Windows.Forms.SendKeys]::SendWait($key)
            }
            $keys += $key
            Start-Sleep -Milliseconds 450
        }
        [QbertescheWindow]::SetWindowPos($handle,[IntPtr]::Zero,40,40,1280,760,0x0040) | Out-Null
        Start-Sleep -Milliseconds 500
        if ([QbertescheWindow]::GetForegroundWindow() -ne $handle) {throw 'Game is not foreground; capture cancelled.'}
        $rect = New-Object QbertescheWindow+Rect
        [QbertescheWindow]::GetClientRect($handle,[ref]$rect) | Out-Null
        $point = New-Object QbertescheWindow+Point
        [QbertescheWindow]::ClientToScreen($handle,[ref]$point) | Out-Null
        $bitmap = New-Object System.Drawing.Bitmap ($rect.right-$rect.left),($rect.bottom-$rect.top)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        $graphics.CopyFromScreen($point.x,$point.y,0,0,$bitmap.Size)
        $bitmap.Save((Join-Path $EvidencePath 'windows_release_gameplay.png'),[System.Drawing.Imaging.ImageFormat]::Png)
        $graphics.Dispose()
        $bitmap.Dispose()
        $captures += 'windows_release_gameplay.png'
        [QbertescheWindow]::PostMessage($handle,0x0010,[IntPtr]::Zero,[IntPtr]::Zero) | Out-Null
    }
    if (-not $process.WaitForExit(30000)) {throw 'Windows smoke exceeded 30 seconds.'}
    if ($process.ExitCode -ne 0) {throw "Windows executable exited with $($process.ExitCode)."}
    $log = Get-Content -Raw -LiteralPath (Join-Path $stage 'engine.log')
    if ($log -match 'SCRIPT ERROR:|(?m)^ERROR:|Parse Error:') {throw 'Windows engine log reports an error.'}
    Copy-Item -LiteralPath (Join-Path $stage 'engine.log') -Destination (Join-Path $EvidencePath ('windows-'+$mode+'-engine.log'))
    $data = @{os=[System.Environment]::OSVersion.VersionString; mode=$mode; exit_code=$process.ExitCode; runtime_path=$stage; injected_keys=$keys; captures=$captures; manual_acceptance='NOT PERFORMED; automated launch, keys and capture only'}
    $data | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $EvidencePath ('windows-'+$mode+'-report.json')) -Encoding UTF8
    Write-Output "Windows $mode executable smoke passed. Stage: $stage"
} finally {
    if (-not $process.HasExited) {$process.Kill()}
}
