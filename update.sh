#!/usr/bin/env bash
# agent-kit update (COMSOL망·TCAD망 에이전트용, 사내 저장소 안에서 실행)
# 사용: ./update.sh comsol   또는   ./update.sh tcad
# 동작: 사내 저장소 pull -> skills/<net>/, skills/all/ 을 에이전트 스킬 폴더에 설치
set -euo pipefail

# ===== 설정 =====
skillDir="$HOME/.config/opencode/skills"
# ================

netName="${1:-}"
case "$netName" in comsol|tcad) ;; *) echo "사용: ./update.sh comsol|tcad"; exit 1;; esac

repoDir="$(cd "$(dirname "$0")" && pwd)"
git -C "$repoDir" pull -q --rebase --autostash origin main

skillCount=0
mkdir -p "$skillDir"
for skillPath in "$repoDir/skills/$netName"/*/ "$repoDir/skills/all"/*/; do
  [ -d "$skillPath" ] || continue
  mkdir -p "$skillDir/$(basename "$skillPath")"
  cp "$skillPath/SKILL.md" "$skillDir/$(basename "$skillPath")/SKILL.md"
  skillCount=$((skillCount + 1))
done
echo "OK $(git -C "$repoDir" log -1 --format=%s) net=$netName skills=$skillCount"
