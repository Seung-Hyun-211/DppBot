#!/bin/bash
# 서버 빌드에서 도구별로 호출한다. 검증이 끝난 파일만 교체한다.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
case "$(uname -m)" in
    x86_64) yt_asset=yt-dlp_linux; arch=x86_64 ;;
    aarch64) yt_asset=yt-dlp_linux_aarch64; arch=aarch64 ;;
    *) echo "지원하지 않는 CPU: $(uname -m)" >&2; exit 1 ;;
esac

tool=$1
case "$tool" in
    yt-dlp)
        base=https://github.com/yt-dlp/yt-dlp/releases/latest/download
        asset=$yt_asset
        sums=SHA2-256SUMS
        ;;
    deno)
        base=https://github.com/denoland/deno/releases/latest/download
        asset=deno-$arch-unknown-linux-gnu.zip
        sums=$asset.sha256sum
        ;;
    *) exit 1 ;;
esac

mkdir -p .dpp-tools
cd .dpp-tools
tmp=$(mktemp -d ./update.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
echo "[$tool] 최신 릴리스 확인"
curl -fsSL --connect-timeout 10 --max-time 30 "$base/$sums" -o "$tmp/sums"
sha=$(awk -v file="$asset" '$2 == file {print $1}' "$tmp/sums")
if [[ ! $sha =~ ^[a-fA-F0-9]{64}$ ]]; then
    echo "$asset 체크섬을 확인할 수 없습니다." >&2
    exit 1
fi
if [[ -x $tool && -f $tool.sha256 && $(<"$tool.sha256") == "$sha" ]] && "./$tool" --version; then
    exit 0
fi

curl -fsSL --connect-timeout 10 --max-time 300 "$base/$asset" -o "$tmp/$asset"
printf '%s  %s\n' "$sha" "$tmp/$asset" | sha256sum -c -
if [[ $tool == deno ]]; then
    unzip -q "$tmp/$asset" deno -d "$tmp"
else
    mv "$tmp/$asset" "$tmp/$tool"
fi
chmod +x "$tmp/$tool"
"$tmp/$tool" --version
mv -f "$tmp/$tool" "$tool"
printf '%s\n' "$sha" > "$tool.sha256"
