#!/usr/bin/env bash
# Codex cloud 환경 셋업 (사외 전용. 사내 에이전트는 쓰지 않는다)
# Codex 환경 설정의 Setup script 칸에 한 줄: bash codex-setup.sh
# 필요: Codex 환경 Secret AGENT_KIT_EXT_KEY = 사외 공용 age 개인키 (AGE-SECRET-KEY-1... 한 줄)
# 결과: $HOME/agent-kit-plain/<id>.md (평문), LOCKED (못 연 id), BASE (기준 커밋)
set -euo pipefail
umask 077

if ! command -v age >/dev/null; then
  sudoCmd=""; [ "$(id -u)" -eq 0 ] || sudoCmd="sudo"
  $sudoCmd apt-get update -qq && $sudoCmd apt-get install -y -qq age || true
fi
if ! command -v age >/dev/null; then
  mkdir -p "$HOME/bin"
  curl -fsSL https://github.com/FiloSottile/age/releases/download/v1.2.1/age-v1.2.1-linux-amd64.tar.gz | tar -xz -C "$HOME/bin" --strip-components=1 age/age age/age-keygen
  export PATH="$HOME/bin:$PATH"
  echo 'export PATH="$HOME/bin:$PATH"' >> "$HOME/.bashrc"
fi

[ -n "${AGENT_KIT_EXT_KEY:-}" ] || { echo "ERR: Secret AGENT_KIT_EXT_KEY 없음"; exit 1; }
keyFile="$(mktemp)"
printf '%s\n' "$AGENT_KIT_EXT_KEY" > "$keyFile"
./open.sh "$keyFile" "$HOME/agent-kit-plain"
rm -f "$keyFile"
