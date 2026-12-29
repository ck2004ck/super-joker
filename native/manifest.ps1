param([switch]$Initialize,[string]$Notes='',[string]$Folder='')
$ErrorActionPreference='Stop'
Set-Location -LiteralPath "$PSScriptRoot/.."
$keyfile='build/update-signing.dpapi'
$rsa=[Security.Cryptography.RSA]::Create(3072)
try {
    if($Initialize){
        if((Test-Path $keyfile) -or (Test-Path 'game/release_key.gd')){throw 'A signing identity already exists.'}
        $private=[Convert]::ToBase64String($rsa.ExportPkcs8PrivateKey())
        ConvertTo-SecureString $private -AsPlainText -Force | Export-Clixml -LiteralPath $keyfile
        $rsa.ExportSubjectPublicKeyInfoPem()
        return
    }
    $secret=Import-Clixml -LiteralPath $keyfile
    $raw=[Net.NetworkCredential]::new('',$secret).Password
    $used=0
    $rsa.ImportPkcs8PrivateKey([Convert]::FromBase64String($raw),[ref]$used)
    if(!(Get-Content 'game/release_key.gd' -Raw).Contains([Convert]::ToBase64String($rsa.ExportSubjectPublicKeyInfo()))){throw 'Unexpected key'}
    if((Get-Content game/project.godot -Raw) -notmatch '(?m)^config/version="(\d+\.\d+\.\d+)"'){throw 'Missing version'}
    $version=$Matches[1]
    if(!$Folder){$Folder="dist/v$version"}
    $items=@{}
    foreach($platform in @('Windows-x64.exe','Windows-x86.exe','macOS-Intel.zip','macOS-AppleSilicon.zip','macOS-universal.zip','Android-ARMv7.apk','Android-ARMv8.apk','Android.apk','iOS-unsigned.ipa')){
        $file=Get-Item -LiteralPath "$Folder/SuperJoker-v$version-$platform"
        $items[$platform]=@{size=$file.Length;sha256=(Get-FileHash -LiteralPath $file.FullName).Hash.ToLowerInvariant()}
    }
    $json=@{version=$version;files=$items;notes=$Notes} | ConvertTo-Json -Compress -Depth 5
    $data=[Text.Encoding]::UTF8.GetBytes($json)
    $sig=$rsa.SignData($data,[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)
    @{payload=[Convert]::ToBase64String($data);signature=[Convert]::ToBase64String($sig)} | ConvertTo-Json -Compress | Set-Content -LiteralPath "$Folder/update.json" -Encoding utf8NoBOM
} finally {$rsa.Dispose()}
