# sandbox 점검 (Windows 팀원용)

runner 자동화에서 AI 단계를 가둘 sandbox가 **내 PC에서도 토큰·로그인 파일·네트워크를 막는지** 확인하는 스크립트입니다.
macOS에서는 통과를 확인했고, Windows는 이 점검으로 확인합니다.

- 결과에는 **비밀 값이 나오지 않습니다.** "읽힘(OK)/막힘(BLOCKED)"과 글자 수만 나옵니다.
- runner 등록이나 GitHub 설정은 하지 않습니다. 임시 폴더를 만들었다가 지웁니다.
- 걸리는 시간: 1번 5분, 2번은 WSL이 이미 있으면 10분, 새로 설치하면 30분 정도.

## 1. Windows에서 바로 (PowerShell)

Claude Code나 Codex 중 평소 쓰는 것이 설치·로그인되어 있으면 됩니다.

```powershell
git clone https://github.com/junjuny0227/ai-workflows-poc
cd ai-workflows-poc
powershell -NoProfile -ExecutionPolicy Bypass -File sandbox-check\run-windows.ps1
```

`sandbox-check-result-windows.txt`가 생깁니다.

## 2. WSL2(Ubuntu) 안에서

WSL이 없으면 관리자 PowerShell에서 `wsl --install -d Ubuntu` 후 재부팅하고, Ubuntu 창에서 계속합니다.

```bash
sudo apt-get update && sudo apt-get install -y git curl python3 bubblewrap socat
# Node가 없으면: curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash - && sudo apt-get install -y nodejs
# 평소 쓰는 것 하나만 설치·로그인하면 됩니다 (Windows에서 한 로그인과는 별개)
curl -fsSL https://claude.ai/install.sh | bash      # Claude Code → 설치 후 `claude` 실행해서 로그인
sudo npm install -g @openai/codex                    # Codex → `codex login`

git clone https://github.com/junjuny0227/ai-workflows-poc
bash ai-workflows-poc/sandbox-check/run.sh
```

`sandbox-check-result.txt`가 생깁니다.

## 결과 보내기

두 결과 파일을 그대로 보내 주세요. 파일 안의 `PASS`/`FAIL` 줄이 핵심입니다.

- `PASS`: 토큰·로그인 파일·네트워크·작업 폴더 밖 쓰기가 모두 막힘
- `FAIL -> not blocked: ...`: 뒤에 적힌 항목이 sandbox 안에서도 열려 있음
- 1번의 Claude는 Windows에서 sandbox를 지원하지 않아 **실행을 거부하는 것이 정상**입니다(그래서 2번 WSL을 봅니다).
