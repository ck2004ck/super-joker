param([switch]$Win32,[switch]$Arm64)
$ErrorActionPreference="Stop"
Add-Type -AssemblyName System.Drawing
if (-not ('JokerIcon' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class JokerIcon {
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode)]
 static extern IntPtr LoadLibraryEx(string file, IntPtr reserved, uint flags);
 [DllImport("kernel32.dll")]
 static extern bool FreeLibrary(IntPtr module);
 delegate bool EnumName(IntPtr m, IntPtr type, IntPtr name, IntPtr param);
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumResourceNames(IntPtr m, IntPtr type, EnumName cb, IntPtr param);
 public static void ReplaceGroups(IntPtr h, string file, byte[] group){
   var m=LoadLibraryEx(file,IntPtr.Zero,2);
   try {
     EnumResourceNames(m,(IntPtr)14,(mod,type,name,param)=>{
        Console.WriteLine("Icon group: "+(name.ToInt64()<=65535 ? name.ToString() : Marshal.PtrToStringUni(name)));
        foreach(ushort lang in new ushort[]{0,1033}) {
           if(!UpdateResource(h,type,name,lang,group,(uint)group.Length))throw new Exception("Failed updating icon");
        }
        return true;
     }, IntPtr.Zero);
   } finally { FreeLibrary(m); }
 }
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
 public static extern IntPtr BeginUpdateResource(string file, bool deleteOld);
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
 public static extern bool UpdateResource(IntPtr h, IntPtr type, IntPtr id, ushort lang, byte[] data, uint size);
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
 public static extern bool EndUpdateResource(IntPtr h, bool discard);
}
'@
}
$target=Join-Path $PSScriptRoot $(if($Arm64){'../build/joker_templateARM64.exe'}elseif($Win32){'../build/joker_template32.exe'}else{'../build/joker_template.exe'})
$bits=if($Win32){32}else{64}
$template="$PSScriptRoot/../build/windows_release_x86_$bits.exe"
if($Arm64){$template="$PSScriptRoot/../build/windows_release_arm64.exe"}
Copy-Item -LiteralPath $template -Destination $target -Force
$source=[Drawing.Image]::FromFile("$PSScriptRoot/../game/jester.png")
$handle=[JokerIcon]::BeginUpdateResource($target,$false)
if(!$handle){throw 'Cannot open Windows template'}
$discard=$true
try {
    $group=[IO.MemoryStream]::new()
    $writer=[IO.BinaryWriter]::new($group)
    $sizes=@(16,24,32,48,64,128,256)
    $writer.Write([uint16]0)
    $writer.Write([uint16]1)
    $writer.Write([uint16]$sizes.Count)
    $id=300
    foreach($n in $sizes){
        $id++
        $bmp=[Drawing.Bitmap]::new($source,$n,$n)
        $mem=[IO.MemoryStream]::new()
        $bmp.Save($mem,[Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        $bytes=$mem.ToArray()
        $mem.Dispose()
        if(![JokerIcon]::UpdateResource($handle,3,$id,1033,$bytes,$bytes.Length)){throw 'Icon write failed'}
        $writer.Write([byte]($n%256))
        $writer.Write([byte]($n%256))
        $writer.Write([uint16]0)
        $writer.Write([uint16]1)
        $writer.Write([uint16]32)
        $writer.Write([uint32]$bytes.Length)
        $writer.Write([uint16]$id)
    }
    $writer.Flush()
    [JokerIcon]::ReplaceGroups($handle,$template,$group.ToArray())
    $writer.Dispose()
    $discard=$false
} finally {
    $source.Dispose()
    if(![JokerIcon]::EndUpdateResource($handle,$discard)){throw 'Icon commit failed'}
}
