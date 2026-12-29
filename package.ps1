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
$exe="$out/SuperJoker-v$version-Windows-x64.exe"
$apk="$out/SuperJoker-v$version-Android.apk"
if((Test-Path -LiteralPath $exe) -or (Test-Path -LiteralPath $apk)){throw "v$version already exists. Bump config/version and Android version/code first."}
New-Item -ItemType Directory -Path $out -Force | Out-Null
$binDir="$Sdk/build-tools/34.0.0"
$platformJar="$Sdk/platforms/android-34/android.jar"
foreach($folder in @('dist','build/java','build/dex')){
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
}
& $Godot --headless --path game --script ../tests/icon.gd
Assert-BuildExit
& "$PSScriptRoot/native/icon.ps1"
& $Godot --headless --path game --import
Assert-BuildExit
& $Godot --headless --path game --export-release Windows
Assert-BuildExit
& $Godot --headless --path game --export-release Android
Assert-BuildExit
javac --release 8 -encoding UTF-8 -cp $platformJar -d build/java native/Link.java
Assert-BuildExit
& "$binDir/d8.bat" --lib $platformJar --min-api 21 --output build/java build/java/net/nightdeal/Link.class
Assert-BuildExit
Copy-Item -LiteralPath build/java/classes.dex -Destination build/dex/classes2.dex -Force
Push-Location build/dex
try {
    & "$binDir/aapt.exe" add ../game.apk classes2.dex
    Assert-BuildExit
} finally { Pop-Location }
& "$binDir/zipalign.exe" -p -f 4 build/game.apk build/aligned.apk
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
    & "$binDir/apksigner.bat" sign --v4-signing-enabled false --ks $keystore --ks-pass env:SUPERHOLDEM_STORE --out "build/SuperJoker.apk" build/aligned.apk
    Assert-BuildExit
    & "$binDir/apksigner.bat" verify --verbose "build/SuperJoker.apk"
    Assert-BuildExit
} finally { Remove-Item Env:SUPERHOLDEM_STORE }
Copy-Item -LiteralPath 'build/SuperJoker.exe' -Destination $exe
Copy-Item -LiteralPath 'build/SuperJoker.apk' -Destination $apk
Copy-Item -LiteralPath 'dist/Godot-COPYRIGHT.txt','dist/Godot-LICENSE.txt','docs/guide.md' -Destination $out
Write-Output "Packages: $out"
