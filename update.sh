#!/usr/bin/env bash
# agent-kit update (COMSOL망·TCAD망 에이전트용, 미러 저장소 안에서 실행)
# 사용: ./update.sh comsol | tcad | all
# 동작: 미러 pull -> site 저장소 fetch -> 미러 스킬 설치 -> site 스킬 설치 (origin/main = merge된 것만)
# site 스킬 규칙: 이름은 site- 로 시작, 미러 스킬과 이름이 겹치면 설치하지 않음
set -euo pipefail

# ===== 설정 =====
skillDir="$HOME/.config/opencode/skills"
siteFile="$HOME/.agent-kit/siteDir"   # site 저장소 clone 경로 한 줄. 없으면 site 단계는 건너뜀
# ================

netName="${1:-}"
case "$netName" in comsol|tcad|all) ;; *) echo "사용: ./update.sh comsol|tcad|all"; exit 1;; esac
if [ "$netName" = "all" ]; then netList="comsol tcad all"; else netList="$netName all"; fi

repoDir="$(cd "$(dirname "$0")" && pwd)"
git -C "$repoDir" pull -q --rebase --autostash origin main

# 1) 미러 스킬
mkdir -p "$skillDir"
outerNames=" "
for skillPath in "$repoDir"/skills/*/*/; do
  [ -d "$skillPath" ] && outerNames="$outerNames$(basename "$skillPath") "
done
skillCount=0
for netDir in $netList; do
  for skillPath in "$repoDir/skills/$netDir"/*/; do
    [ -d "$skillPath" ] || continue
    skillName="$(basename "$skillPath")"
    mkdir -p "$skillDir/$skillName"
    cp "$skillPath/SKILL.md" "$skillDir/$skillName/SKILL.md"
    skillCount=$((skillCount + 1))
  done
done

# 2) site 스킬 (origin/main에서만 꺼냄. 작업 브랜치와 작업 폴더는 건드리지 않음)
siteCount=0; skipCount=0; siteInfo="site=없음"
if [ -f "$siteFile" ]; then
  siteDir="$(head -n 1 "$siteFile")"
  if [ -d "$siteDir/.git" ]; then
    git -C "$siteDir" fetch -q origin main
    siteInfo="site=$(git -C "$siteDir" rev-parse --short origin/main)"
    tmpDir="$(mktemp -d)"
    trap 'rm -rf "$tmpDir"' EXIT
    if git -C "$siteDir" cat-file -e origin/main:skills 2>/dev/null; then
      git -C "$siteDir" archive origin/main skills | tar -x -C "$tmpDir"
    fi
    for netDir in $netList; do
      for skillPath in "$tmpDir/skills/$netDir"/*/; do
        [ -d "$skillPath" ] || continue
        skillName="$(basename "$skillPath")"
        case "$skillName" in
          site-*) ;;
          *) echo "SKIP 이름이 site-로 시작하지 않음: $netDir/$skillName"; skipCount=$((skipCount + 1)); continue;;
        esac
        case "$outerNames" in
          *" $skillName "*) echo "SKIP 미러 스킬과 이름 겹침: $netDir/$skillName"; skipCount=$((skipCount + 1)); continue;;
        esac
        [ -f "$skillPath/SKILL.md" ] || { echo "SKIP SKILL.md 없음: $netDir/$skillName"; skipCount=$((skipCount + 1)); continue; }
        rm -rf "$skillDir/$skillName"
        cp -r "${skillPath%/}" "$skillDir/$skillName"
        siteCount=$((siteCount + 1))
      done
    done
  else
    echo "WARN siteDir에 git 저장소 없음: $siteDir"
  fi
fi

echo "OK $(git -C "$repoDir" log -1 --format=%s) net=$netName skills=$skillCount siteSkills=$siteCount skipped=$skipCount $siteInfo"
