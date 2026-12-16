# DppBot

디스코드 음악봇. C++ 클라이언트([dpp](https://github.com/brainboxdotcc/DPP))와 Go 서버 두 프로세스로 구성된다.

- **클라이언트** (`src/`): 디스코드 명령어 처리, 길드별 음성 연결/재생 큐 관리, 서버 API 호출
- **서버** (`server/`): YouTube 검색/다운로드, PCM 변환, MySQL에 곡 정보 저장, 추천 목록 제공

두 프로세스는 로컬 HTTP(`127.0.0.1:8080`)로만 통신하며, 클라이언트는 `dpp::cluster::request()`(비동기 HTTP)로 서버를 호출한다 — 셸을 거치는 프로세스 실행은 쓰지 않는다.

## 상태

클라이언트/서버 초기 구현 완료.

## 구조

- [`server/`](server/) — Go 서버. 실행/API 사용법은 [server/README.md](server/README.md) 참고
- `src/` — C++ 클라이언트 (dpp)

## 요구사항

- **클라이언트**: C++17, CMake 3.20+, [dpp](https://github.com/brainboxdotcc/DPP), OpenSSL
- **서버**: Go 1.24+, MySQL, YouTube Data API v3 키, `ffmpeg`, `curl`, `unzip`, `sha256sum`

## 설정

먼저 `config.example.json` → `config.json`(루트, `discord_token`), `server/config.example.json` → `server/config.json`을 복사해 실제 값으로 채운다.

**이 `config.json` 파일들은 `.gitignore`로 커밋에서 제외된다 — 절대 저장소에 올리지 않는다.**

## 빌드 + 실행 (한 번에)

```bash
./build-all.sh   # 클라이언트(vcpkg + CMake) + 서버(go build) 한 번에 빌드
./run-all.sh     # 서버를 백그라운드로 띄우고 클라이언트 실행, 종료 시 서버도 같이 정리
```

`./build-all.sh`와 `./server/build.sh`는 Linux x86_64와 aarch64에서 yt-dlp(EJS 포함)와 Deno의 최신 공식 릴리스를 확인한다. 변경된 파일은 SHA-256 검증과 실행 확인 후 `.dpp-tools/`에 설치한다. 업데이트에 실패하면 경고를 출력하고 기존 설치를 유지한다.

`./run-all.sh`는 `.dpp-tools/`를 먼저 찾고, 없는 도구는 기존 PATH에서 찾는다. 시스템과 pip 설치는 변경하지 않는다. 처음 설치할 때 업데이트가 실패하면 위 요구사항과 GitHub 연결을 확인한 후 다시 빌드한다.

### 따로 빌드하고 싶을 때

```bash
# 클라이언트만
cmake -B build-linux -DCMAKE_TOOLCHAIN_FILE=vcpkg/scripts/buildsystems/vcpkg.cmake
cmake --build build-linux
# 또는 ./auto-build.sh, ./build.sh, ./quick-build.sh, ./clean-build.sh

# 서버만
./server/build.sh
```

서버 API 사용법은 [server/README.md](server/README.md) 참고.

## 크래시 진단 (리눅스)

클라이언트가 세그폴트 등 치명적 시그널로 죽으면 스택 트레이스가 콘솔과 `crash-backtrace.log`에 남는다.
`./run-all.sh`로 실행했다면 종료 직후 함수 이름으로 풀어서 자동으로 출력해준다. 나중에 직접 볼 때는:

```bash
./symbolize-crash.sh crash-backtrace.log
```

## 문서

- [DESIGN.md](DESIGN.md) — 아키텍처, 명령어, API 계약, 데이터 모델
