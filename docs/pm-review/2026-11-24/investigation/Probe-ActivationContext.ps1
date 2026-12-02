param([string[]]$Paths)
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class AX {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  public struct ACTCTX { public int cbSize; public uint dwFlags; public string lpSource; public ushort wProcessorArchitecture; public ushort wLangId; public string lpAssemblyDirectory; public IntPtr lpResourceName; public string lpApplicationName; public IntPtr hModule; }
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern IntPtr CreateActCtxW(ref ACTCTX a);
  [DllImport("kernel32.dll")] public static extern void ReleaseActCtx(IntPtr h);
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool QueryActCtxSettingsW(uint f, IntPtr h, string ns, string name, StringBuilder buf, IntPtr cch, out IntPtr written);
  public static string Probe(string path, uint flags, string dir) {
    var a = new ACTCTX(); a.cbSize = Marshal.SizeOf(typeof(ACTCTX)); a.dwFlags = flags; a.lpSource = path; a.lpResourceName = (IntPtr)1; a.lpAssemblyDirectory = dir;
    IntPtr h = CreateActCtxW(ref a);
    if (h == (IntPtr)(-1)) return "CreateActCtx FAIL err=" + Marshal.GetLastWin32Error();
    var sb = new StringBuilder(256); IntPtr w;
    bool ok = QueryActCtxSettingsW(0, h, "http://schemas.microsoft.com/SMI/2016/WindowsSettings", "dpiAwareness", sb, (IntPtr)256, out w);
    string r = ok ? ("dpiAwareness=" + sb) : ("Query FAIL err=" + Marshal.GetLastWin32Error());
    ReleaseActCtx(h); return r;
  }
}
'@
foreach ($p in $Paths) {
  $d = Split-Path $p
  "{0}`n  RESOURCE_NAME_VALID          : {1}`n  +ASSEMBLY_DIRECTORY_VALID    : {2}" -f $p, [AX]::Probe($p, 0x8, $null), [AX]::Probe($p, 0x8 -bor 0x4, $d)
}
