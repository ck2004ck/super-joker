param([switch]$Initialize,[string]$Notes='',[string]$Folder='',[switch]$Draft)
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
    $items=[hashtable]::new([StringComparer]::Ordinal)
    $platforms=@('windows-x64.exe','windows-x86.exe','windows-arm64.exe','android-arm64.apk','android-arm32.apk','android-x86.apk','android-x64.apk','android-universal.apk','ios-unsigned.ipa','macos-arm64.dmg','macos-x64.dmg','macos-universal.dmg','linux-x86.tar.gz')
    foreach($arch in @('x64','arm64')){
        foreach($ext in @('AppImage','deb','rpm','tar.gz')){$platforms+="linux-$arch.$ext"}
    }
    if($version -eq '1.0.7'){$platforms+=@('Windows-x64.exe','Windows-x86.exe','macOS-Intel.zip','macOS-AppleSilicon.zip','macOS-universal.zip')}
    if($Draft){
        $release=& ./build/gh/bin/gh.exe release view "v$version" --json isDraft,assets | ConvertFrom-Json
        if(!$release.isDraft){throw 'Expected draft'}
    }
    foreach($platform in $platforms){
        $prefix=if($platform -cmatch '^(Windows|macOS)-'){'v'}else{''}
        $name="SuperJoker-$prefix$version-$platform"
        if($Draft){
            $asset=@($release.assets | Where-Object name -CEQ $name)
            if($asset.Count -ne 1 -or $asset[0].digest -cnotmatch '^sha256:[a-f0-9]{64}$' -or $asset[0].size -le 0){throw "Missing digest: $name"}
            $items[$platform]=@{name=$name;size=$asset[0].size;sha256=$asset[0].digest.Substring(7)}
            if($asset[0].apiUrl -cmatch '^https://api\.github\.com/repos/ck2004ck/super-joker/releases/assets/([1-9][0-9]{0,17})$'){
                $items[$platform].github_id=$Matches[1]
            }
        }else{
            $file=Get-Item -LiteralPath "$Folder/$name"
            $items[$platform]=@{name=$name;size=$file.Length;sha256=(Get-FileHash -LiteralPath $file.FullName).Hash.ToLowerInvariant()}
        }
    }
    if($version -eq '1.0.7'){
        $items['Android-ARMv7.apk']=$items['android-arm32.apk']
        $items['Android-ARMv8.apk']=$items['android-arm64.apk']
        $items['Android.apk']=$items['android-universal.apk']
        $items['iOS-unsigned.ipa']=$items['ios-unsigned.ipa'].Clone()
    }
    $json=@{version=$version;files=$items;notes=$Notes} | ConvertTo-Json -Compress -Depth 5
    $data=[Text.Encoding]::UTF8.GetBytes($json)
    $sig=$rsa.SignData($data,[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)
    @{payload=[Convert]::ToBase64String($data);signature=[Convert]::ToBase64String($sig)} | ConvertTo-Json -Compress | Set-Content -LiteralPath "$Folder/update.json" -Encoding utf8NoBOM
} finally {$rsa.Dispose()}
