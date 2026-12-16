#!/bin/bash
# 서버(Go)를 백그라운드로 띄운 뒤 클라이언트(C++)를 실행한다.
# 클라이언트가 종료되면(또는 Ctrl+C) 서버도 함께 정리한다.
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CLIENT_BIN="build-linux/dppTest"
SERVER_BIN="server/Go-Local"

echo "=== DppBot 실행 (서버 + 클라이언트) ==="
echo ""

if [ ! -f "$CLIENT_BIN" ] || [ ! -f "$SERVER_BIN" ]; then
    echo "오류: 빌드된 실행 파일이 없습니다. 먼저 ./build-all.sh 를 실행하세요."
    exit 1
fi
if [ ! -f "config.json" ]; then
    echo "오류: config.json 이 없습니다. config.example.json 을 참고해 만들어주세요."
    exit 1
fi
if [ ! -f "server/config.json" ]; then
    echo "오류: server/config.json 이 없습니다. server/config.example.json 을 참고해 만들어주세요."
    exit 1
fi

export PATH="$SCRIPT_DIR/.dpp-tools:$PATH"
for cmd in yt-dlp ffmpeg; do
    if ! command -v "$cmd" &> /dev/null; then
        echo "경고: '$cmd' 가 PATH에 없습니다. 다운로드/변환 기능이 실패할 수 있습니다."
    fi
done
if command -v yt-dlp &> /dev/null; then
    echo "yt-dlp 버전: $(yt-dlp --version)"
    if ! command -v deno &> /dev/null; then
        echo "참고: PATH에 Deno가 없습니다. 별도 JS 런타임 설정이 없으면 YouTube 포맷이 제한될 수 있습니다."
    fi
fi
echo ""

echo "[1/2] 서버 시작 중..."
"./$SERVER_BIN" > server.log 2>&1 &
SERVER_PID=$!

cleanup() {
    echo ""
    echo "종료 중... 서버(PID $SERVER_PID) 정리"
    kill "$SERVER_PID" 2>/dev/null
    wait "$SERVER_PID" 2>/dev/null
}
trap cleanup EXIT INT TERM

# 서버가 응답할 때까지 최대 15초 대기
READY=0
for i in $(seq 1 15); do
    if ! kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "오류: 서버가 시작되지 못했습니다. server.log 확인:"
        cat server.log
        exit 1
    fi
    if curl -s -o /dev/null "http://127.0.0.1:8080/getrandom?count=1"; then
        READY=1
        break
    fi
    sleep 1
done

if [ "$READY" -ne 1 ]; then
    echo "오류: 서버가 15초 안에 응답하지 않았습니다. server.log 확인:"
    cat server.log
    exit 1
fi
echo "✓ 서버 준비됨 (PID $SERVER_PID, 로그: server.log)"
echo ""

echo "[2/2] 클라이언트 시작"
echo ""

# 이번 실행의 크래시 백트레이스만 남도록 이전 로그는 옆으로 치워둔다.
if [ -f crash-backtrace.log ]; then
    mv -f crash-backtrace.log crash-backtrace.prev.log
fi

# 클라이언트가 시그널로 죽어도 뒤처리(백트레이스 출력)를 할 수 있도록 set -e를 잠깐 끈다.
set +e
LD_LIBRARY_PATH="$SCRIPT_DIR/vcpkg_installed/x64-linux/lib:$LD_LIBRARY_PATH" "$CLIENT_BIN"
CLIENT_EXIT=$?
set -e

# 128 이상이면 시그널로 종료된 것 (139 = SIGSEGV, 134 = SIGABRT)
if [ "$CLIENT_EXIT" -ge 128 ] && [ -s crash-backtrace.log ]; then
    echo ""
    echo "=== 클라이언트가 비정상 종료했습니다 (종료 코드 $CLIENT_EXIT). 크래시 백트레이스: ==="
    ./symbolize-crash.sh crash-backtrace.log || true
    echo "(원본: crash-backtrace.log)"
fi

exit "$CLIENT_EXIT"
