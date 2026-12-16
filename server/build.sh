#!/bin/bash
set -e
cd "$(dirname "${BASH_SOURCE[0]}")"
go build -o Go-Local .

for tool in yt-dlp deno; do
    if ! bash update-tool.sh "$tool"; then
        echo "경고: $tool 업데이트 실패. 실행 시 기존 설치가 있으면 사용합니다." >&2
    fi
done
