#!/usr/bin/env bash
# agent-kit sync (사내망 전용)
# 사용: ./sync.sh            최신 main 반영
#       ./sync.sh <commitSha> 메일로 받은 SHA로 고정 반영
# 동작: checkout -> vault/*.age 복호화 -> INDEX.md 생성 -> skill 설치 -> 교체
# 실패하면 기존 plain 폴더는 건드리지 않음
set -euo pipefail
umask 077

# ===== 설정 (필요 시 이 블록만 수정) =====
keyFile="$HOME/.agent-kit/key.txt"
ageBin="$HOME/bin/age"
plainDir="$HOME/agent-kit-plain"
localDir="$HOME/agent-kit-local"
skillDir="$HOME/.config/opencode/skills"
# =========================================

repoDir="$(cd "$(dirname "$0")" && pwd)"
targetSha="${1:-}"

[ -f "$keyFile" ] || { echo "ERR: 키 파일 없음: $keyFile"; exit 1; }
[ -x "$ageBin" ]  || { echo "ERR: age 실행 파일 없음: $ageBin"; exit 1; }

# 1) 코드 반영
cd "$repoDir"
git fetch -q origin
if [ -n "$targetSha" ]; then
  git checkout -q --detach "$targetSha"
else
  git checkout -q --detach origin/main
fi
headSha="$(git rev-parse HEAD)"
if [ -n "$targetSha" ] && [[ "$headSha" != "$targetSha"* ]]; then
  echo "ERR: SHA 불일치 (요청 $targetSha / 실제 $headSha)"; exit 1
fi

# 2) 임시 폴더에 복호화
tmpDir="$(mktemp -d "$HOME/.agent-kit/tmp.XXXXXX")"
trap 'rm -rf "$tmpDir"' EXIT
entryCount=0
for encFile in vault/*.age; do
  [ -e "$encFile" ] || continue
  entryId="$(basename "$encFile" .age)"
  "$ageBin" -d -i "$keyFile" -o "$tmpDir/$entryId.md" "$encFile" \
    || { echo "ERR: 복호화 실패: $encFile"; exit 1; }
  entryCount=$((entryCount + 1))
done

# 머리말(첫 --- 블록)에서 필드 하나 읽기
getField() { awk -v k="$2" 'NR==1&&$0=="---"{f=1;next} f&&$0=="---"{exit} f&&index($0,k": ")==1{print substr($0,length(k)+3);exit}' "$1"; }

# 3) INDEX.md 생성
{
  echo "# agent-kit INDEX"
  echo "commit: $headSha"
  echo "entries: $entryCount"
  echo
  echo "| id | type | title | tags | updated |"
  echo "|---|---|---|---|---|"
  for mdFile in "$tmpDir"/*.md; do
    [ -e "$mdFile" ] || continue
    [ "$(basename "$mdFile")" = "INDEX.md" ] && continue
    echo "| $(basename "$mdFile" .md) | $(getField "$mdFile" type) | $(getField "$mdFile" title) | $(getField "$mdFile" tags) | $(getField "$mdFile" updated) |"
  done
} > "$tmpDir/INDEX.md"

# 4) type: skill 항목 설치 (머리말 제거한 본문 = SKILL.md)
skillCount=0
for mdFile in "$tmpDir"/*.md; do
  [ "$(basename "$mdFile")" = "INDEX.md" ] && continue
  [ "$(getField "$mdFile" type)" = "skill" ] || continue
  skillName="$(getField "$mdFile" name)"
  [ -n "$skillName" ] || { echo "ERR: skill 항목에 name 없음: $mdFile"; exit 1; }
  mkdir -p "$skillDir/$skillName"
  awk 'NR==1&&$0=="---"{f=1;next} f&&$0=="---"{f=0;b=1;next} b' "$mdFile" > "$skillDir/$skillName/SKILL.md"
  skillCount=$((skillCount + 1))
done

# 5) plain 폴더 교체 (local 폴더는 절대 건드리지 않음)
mkdir -p "$localDir"
rm -rf "$plainDir"
mv "$tmpDir" "$plainDir"
trap - EXIT

echo "OK commit=$headSha entries=$entryCount skills=$skillCount"
echo "plain: $plainDir"
echo "local: $localDir"
