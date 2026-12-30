param([string]$Sdk=$env:ANDROID_HOME,[string]$Godot="$PSScriptRoot/build/tools/Godot_v4.4.1-stable_win64_console.exe")
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $PSScriptRoot
function Assert-BuildExit {
    if($LASTEXITCODE -ne 0){ throw "Build failed with exit code $LASTEXITCODE" }
}
if(!$Sdk){ throw "Specify -Sdk or ANDROID_HOME." }
$settings=Get-Content -LiteralPath game/project.godot -Raw -Encoding utf8
if($settings -notmatch '(?m)^config/version="(\d+\.\d+\.\d+)"'){throw 'Invalid project version'}
$version=$Matches[1]
$out=Join-Path $PSScriptRoot "dist/v$version"
$base="$out/SuperJoker-$version"
$exe="$base-windows-x64.exe"
$win32="$base-windows-x86.exe"
$winArm="$base-windows-arm64.exe"
$abis=@('ARMv7','ARMv8','X86','X64','')
function ApkPath($abi) {
    $arch=@{'ARMv7'='arm32';'ARMv8'='arm64';'X86'='x86';'X64'='x64';''='universal'}[$abi]
    "$base-android-$arch.apk"
}
foreach($file in (@($exe,$win32,$winArm)+@($abis | ForEach-Object { ApkPath $_ }))){
    if(Test-Path -LiteralPath $file){throw "$file already exists. Bump the version first."}
}
New-Item -ItemType Directory -Path $out -Force | Out-Null
$binDir="$Sdk/build-tools/34.0.0"
$platformJar="$Sdk/platforms/android-34/android.jar"
foreach($folder in @('dist','build/java','build/dex')){
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
}
& $Godot --headless --path game --script ../tests/icon.gd
Assert-BuildExit
& "$PSScriptRoot/native/icon.ps1"
& "$PSScriptRoot/native/icon.ps1" -Win32
& "$PSScriptRoot/native/icon.ps1" -Arm64
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo /optimize+ /platform:anycpu /target:winexe /out:game\installer.sjbin native\Installer.cs
Assert-BuildExit
& $Godot --headless --path game --import
Assert-BuildExit
& $Godot --headless --path game --export-release Windows
Assert-BuildExit
& $Godot --headless --path game --export-release Windows32
Assert-BuildExit
& $Godot --headless --path game --export-release WindowsARM64
Assert-BuildExit
$qrJar='build/core-3.5.3.jar'
if(!(Test-Path -LiteralPath $qrJar)){
    Invoke-WebRequest -UseBasicParsing -Uri 'https://repo.maven.apache.org/maven2/com/google/zxing/core/3.5.3/core-3.5.3.jar' -OutFile $qrJar
}
if((Get-FileHash -LiteralPath $qrJar -Algorithm SHA256).Hash -ne '8D8064C1636FDAEF7189DD9055C7D59950A8940A12F2293956446EC3C109FD82'){throw 'ZXing checksum mismatch'}
New-Item -ItemType Directory -Path build/dex/assets -Force | Out-Null
Copy-Item -LiteralPath native/ZXing-NOTICE.txt -Destination build/dex/assets/ZXing-NOTICE.txt -Force
javac --release 8 -encoding UTF-8 -cp "$platformJar;$qrJar" -d build/java native/Link.java
Assert-BuildExit
$classes=@(Get-ChildItem build/java/net/nightdeal -Filter 'Link*.class' | ForEach-Object { "build/java/net/nightdeal/"+$_.Name })
& "$binDir/d8.bat" --lib $platformJar --min-api 21 --output build/java @classes $qrJar
Assert-BuildExit
Copy-Item -LiteralPath build/java/classes.dex -Destination build/dex/classes2.dex -Force
foreach($abi in $abis){
    & $Godot --headless --path game --export-release "Android$abi"
    Assert-BuildExit
    Push-Location build/dex
    try {
        & "$binDir/aapt.exe" add "../game$abi.apk" classes2.dex assets/ZXing-NOTICE.txt
        Assert-BuildExit
    } finally { Pop-Location }
    & "$binDir/zipalign.exe" -p -f 4 "build/game$abi.apk" build/aligned.apk
    Assert-BuildExit
    $credentialFile='build/signing.xml'
    $keystore='build/superholdem.p12'
    if(!(Test-Path -LiteralPath $credentialFile)){
        if(Test-Path -LiteralPath $keystore){throw 'Keep existing signing key. Restore signing.xml first.'}
        $pass=[Guid]::NewGuid().ToString('N')+[Guid]::NewGuid().ToString('N')
        [PSCredential]::new('superholdem',(ConvertTo-SecureString $pass -AsPlainText -Force)) | Export-Clixml -LiteralPath $credentialFile
    }
    $env:SUPERHOLDEM_STORE=(Import-Clixml -LiteralPath $credentialFile).GetNetworkCredential().Password
    try {
        if(!(Test-Path -LiteralPath $keystore)){
            keytool -genkeypair -alias superholdem -keystore $keystore -storetype PKCS12 -keyalg RSA -keysize 3072 -validity 10000 -dname 'CN=SuperHoldem' -storepass:env SUPERHOLDEM_STORE
            Assert-BuildExit
        }
        & "$binDir/apksigner.bat" sign --v4-signing-enabled false --ks $keystore --ks-pass env:SUPERHOLDEM_STORE --out "build/SuperJoker$abi.apk" build/aligned.apk
        Assert-BuildExit
        & "$binDir/apksigner.bat" verify --verbose "build/SuperJoker$abi.apk"
        Assert-BuildExit
    } finally { Remove-Item Env:SUPERHOLDEM_STORE }
}
Copy-Item -LiteralPath 'build/SuperJoker.exe' -Destination $exe
Copy-Item -LiteralPath 'build/SuperJoker32.exe' -Destination $win32
foreach($abi in $abis){Copy-Item -LiteralPath "build/SuperJoker$abi.apk" -Destination (ApkPath $abi)}
Copy-Item -LiteralPath 'build/SuperJokerARM64.exe' -Destination $winArm
if ($version -eq '1.0.7') {
    Copy-Item -LiteralPath $exe -Destination "$out/SuperJoker-v$version-Windows-x64.exe"
    Copy-Item -LiteralPath $win32 -Destination "$out/SuperJoker-v$version-Windows-x86.exe"
}
Copy-Item -LiteralPath 'dist/Godot-COPYRIGHT.txt','dist/Godot-LICENSE.txt','docs/guide.md' -Destination $out
Write-Output "Packages: $out"
