#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/cache
sources=(Sources/*.swift)
compile() { xcrun swiftc -target arm64-apple-macosx14.0 -module-cache-path .build/modules "$@"; }
if [[ ${1:-} == test ]]; then
    files=()
    for file in "${sources[@]}"; do
        if [[ $file != Sources/main.swift ]]; then files+=("$file"); fi
    done
    compile "${files[@]}" Tests/main.swift -o .build/tests
    .build/tests
    exit
fi
fetch() {
    local file=".build/cache/$1" digest="$2" url="$3"
    if [[ ! -f "$file" ]]; then
        curl -q -fsSL --proto '=https' --retry 3 --retry-all-errors "$url" -o "$file.tmp"
        echo "$digest  $file.tmp" | shasum -a 256 -c -
        mv "$file.tmp" "$file"
    fi
    echo "$digest  $file" | shasum -a 256 -c -
}
fetch yt-dlp 1f5896e8d8f6a29c97ce1b9831923284cbe852d086a52b9d7286065e5bbed619 https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp_macos
fetch deno.zip ca251cc3a3e5372d6e3e45fe897f618b85b810996d23397d5c07c2581e7d0b85 https://github.com/denoland/deno/releases/download/v2.9.10/deno-aarch64-apple-darwin.zip
fetch media.zip cf1d84e0f29bae63be7df6aa3868b4b043cc7a03dc87cc8bad16a8def8cd1d25 https://github.com/motrixapp/ffmpeg-static/releases/download/v9.0.2-motrix.8/ffmpeg-9.0.2-motrix.8-darwin-arm64.zip
app=.build/HUAN.app
res="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$res/Tools"
cp Resources/Info.plist "$app/Contents/"
cp Resources/App.icns "$res/"
ditto Resources/Notices "$res/Notices"
cp .build/cache/yt-dlp "$res/Tools/"
unzip -p .build/cache/deno.zip deno > "$res/Tools/deno"
for tool in ffmpeg ffprobe; do unzip -p .build/cache/media.zip "$tool" > "$res/Tools/$tool"; done
chmod 755 "$res/Tools/"*
compile "${sources[@]}" -o "$app/Contents/MacOS/HUAN"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ ${1:-} == dmg ]]; then
    stage=$(mktemp -d .build/image.XXXXXX)
    ditto "$app" "$stage/HUAN.app"
    ln -s /Applications "$stage/Applications"
    cp Resources/使用说明.txt "$stage/"
    hdiutil create -ov -srcfolder "$stage" -volname HUAN -format UDZO .build/HUAN.dmg
    hdiutil verify .build/HUAN.dmg
fi
