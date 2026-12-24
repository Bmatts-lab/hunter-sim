# Starts the finished game on a COPY of a save, starts a hunt with the keyboard, closes the window: does the world get written?
param([string]$Exe, [string]$Save, [int]$Play = 25)
Add-Type @"
using System; using System.Runtime.InteropServices;
public class W { [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint c, uint t);
public static void Key(IntPtr h, uint vk, bool ext) { long sc = MapVirtualKey(vk, 0); long l = 1 | (sc << 16) | (ext ? 1L << 24 : 0); PostMessage(h, 0x100, (IntPtr)vk, (IntPtr)l); System.Threading.Thread.Sleep(120); PostMessage(h, 0x101, (IntPtr)vk, (IntPtr)(l | 0xC0000000L)); } }
"@
$p = Start-Process -FilePath $Exe -ArgumentList "--", "save_dir=$Save" -PassThru -RedirectStandardOutput "$Save.log" -RedirectStandardError "$Save.err"
Start-Sleep 25; $p.Refresh(); $h = $p.MainWindowHandle; "window $h title $($p.MainWindowTitle)"
[W]::Key($h, 0x28, $true); Start-Sleep 1; [W]::Key($h, 0x0D, $false); Start-Sleep $Play
[void][W]::PostMessage($h, 0x10, [IntPtr]::Zero, [IntPtr]::Zero)
if (-not $p.WaitForExit(20000)) { "did not close by itself"; Stop-Process -Id $p.Id -Confirm:$false }
"exit $($p.ExitCode)"
