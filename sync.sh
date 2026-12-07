#!/usr/bin/env bash
# agent-kit sync (사내 로컬 PC 전용)
# 사용: ./sync.sh            최신 main 반영
#       ./sync.sh <commitSha> 지정 SHA로 고정 반영
# 흐름: 외부 checkout -> vault/*.age 복호화 -> 검증 -> 사내 미러로 push -> PC 스킬 설치(update.sh all)
# 사내 미러 구조: plain/(평문+INDEX) sim-stack/(시뮬 스택 계층 원본) skills/<net>/<name>/SKILL.md update.sh  (읽기 전용 미러)
# 에이전트 기록과 사내 스킬은 별도 site 저장소에 있다. 이 스크립트는 plain, sim-stack, skills, update.sh, .gitattributes 만 바꾼다
set -euo pipefail
umask 077

# ===== 설정 (필요 시 이 블록만 수정) =====
keyFile="$HOME/.agent-kit/key.txt"
ageBin="$HOME/bin/age"
internalDir="$HOME/agent-kit-internal"      # 사내 GitHub 미러 저장소 clone 위치
# =========================================

repoDir="$(cd "$(dirname "$0")" && pwd)"
targetSha="${1:-}"

[ -f "$keyFile" ] || { echo "ERR: 키 파일 없음: $keyFile"; exit 1; }
[ -x "$ageBin" ]  || { echo "ERR: age 실행 파일 없음: $ageBin"; exit 1; }
[ -d "$internalDir/.git" ] || { echo "ERR: 사내 저장소 clone 없음: $internalDir"; exit 1; }

# 머리말(첫 --- 블록)에서 필드 하나 읽기 / 머리말 제거한 본문 출력
getField() { awk -v k="$2" 'NR==1&&$0=="---"{f=1;next} f&&$0=="---"{exit} f&&index($0,k": ")==1{print substr($0,length(k)+3);exit}' "$1"; }
getBody()  { awk 'NR==1&&$0=="---"{f=1;next} f&&$0=="---"{f=0;b=1;next} b' "$1"; }

# 1) 외부 저장소 반영
cd "$repoDir"
git fetch -q origin
git checkout -q --detach "${targetSha:-origin/main}"
headSha="$(git rev-parse HEAD)"
if [ -n "$targetSha" ] && [[ "$headSha" != "$targetSha"* ]]; then
  echo "ERR: SHA 불일치 (요청 $targetSha / 실제 $headSha)"; exit 1
fi

# 2) 복호화
mkdir -p "$HOME/.agent-kit"
tmpDir="$(mktemp -d "$HOME/.agent-kit/tmp.XXXXXX")"
trap 'rm -rf "$tmpDir"' EXIT
mkdir -p "$tmpDir/plain" "$tmpDir/skills" "$tmpDir/sim-stack"
for encFile in vault/*.age; do
  [ -e "$encFile" ] || continue
  "$ageBin" -d -i "$keyFile" -o "$tmpDir/plain/$(basename "$encFile" .age).md" "$encFile" \
    || { echo "ERR: 복호화 실패: $encFile"; exit 1; }
done

# 3) 검증 + 산출물 생성
entryCount=0; skillCount=0
indexFile="$tmpDir/plain/INDEX.md"
{
  echo "# agent-kit INDEX (자동 생성, 수정 금지)"
  echo "source: $headSha"
  echo
  echo "| id | type | net | title | tags | updated | path |"
  echo "|---|---|---|---|---|---|---|"
} > "$indexFile"

for mdFile in "$tmpDir"/plain/*.md; do
  [ "$mdFile" = "$indexFile" ] && continue
  entryId="$(basename "$mdFile" .md)"
  entryType="$(getField "$mdFile" type)"
  entryNet="$(getField "$mdFile" net)"
  entryTitle="$(getField "$mdFile" title)"
  case "$entryType" in skill|knowledge|journal) ;; *) echo "ERR: type 오류($entryType): $entryId"; exit 1;; esac
  case "$entryNet"  in comsol|tcad|all) ;;        *) echo "ERR: net 오류($entryNet): $entryId"; exit 1;; esac

  # 폴더: folder 필드가 있으면 plain/<folder>/<name 또는 id>.md 로 둔다 (없으면 plain/<id>.md 그대로)
  # folder가 sim-stack 으로 시작하면 plain/ 대신 미러 루트의 sim-stack/ 아래에 둔다 (INDEX path는 ../sim-stack/...)
  entryFolder="$(getField "$mdFile" folder)"
  entryPath="$entryId.md"
  if [ -n "$entryFolder" ]; then
    [[ "$entryFolder" =~ ^[a-z0-9-]+(/[a-z0-9-]+)*$ ]] || { echo "ERR: folder 오류($entryFolder): $entryId"; exit 1; }
    fileStem="$(getField "$mdFile" name)"; fileStem="${fileStem:-$entryId}"
    [[ "$fileStem" =~ ^[a-z0-9-]+$ ]] || { echo "ERR: name 오류($fileStem): $entryId"; exit 1; }
    entryPath="$entryFolder/$fileStem.md"
    case "$entryFolder" in sim-stack|sim-stack/*) entryPath="../$entryPath";; esac
    [ -e "$tmpDir/plain/$entryPath" ] && { echo "ERR: path 중복: $entryPath"; exit 1; }
  fi

  echo "| $entryId | $entryType | $entryNet | $entryTitle | $(getField "$mdFile" tags) | $(getField "$mdFile" updated) | $entryPath |" >> "$indexFile"
  entryCount=$((entryCount + 1))

  # 스킬: skills/<net>/<name>/SKILL.md (머리말 제거한 본문)
  if [ "$entryType" = "skill" ]; then
    skillName="$(getField "$mdFile" name)"
    [ -n "$skillName" ] || { echo "ERR: skill 항목에 name 없음: $entryId"; exit 1; }
    [ -e "$tmpDir/skills/$entryNet/$skillName" ] && { echo "ERR: skill 이름 중복: $skillName"; exit 1; }
    mkdir -p "$tmpDir/skills/$entryNet/$skillName"
    getBody "$mdFile" > "$tmpDir/skills/$entryNet/$skillName/SKILL.md"
    skillCount=$((skillCount + 1))
  fi

  if [ "$entryPath" != "$entryId.md" ]; then
    mkdir -p "$tmpDir/plain/$(dirname "$entryPath")"
    mv "$mdFile" "$tmpDir/plain/$entryPath"
  fi
done
# 줄끝은 LF로 고정한다 (Windows checkout의 CRLF가 사내 미러로 가지 않게)
tr -d '\r' < "$repoDir/update.sh" > "$tmpDir/update.sh"
chmod +x "$tmpDir/update.sh"

# 4) 사내 저장소에 반영 후 push (plain, sim-stack, skills, update.sh, .gitattributes 만 교체)
cd "$internalDir"
if git ls-remote --exit-code --heads origin main >/dev/null 2>&1; then
  git checkout -q main 2>/dev/null || git checkout -q -b main origin/main
  git pull -q --rebase origin main
fi
rm -rf plain skills sim-stack
cp -r "$tmpDir/plain" "$tmpDir/skills" "$tmpDir/sim-stack" "$tmpDir/update.sh" .
printf '* text=auto eol=lf\n' > .gitattributes
git add -A plain skills sim-stack update.sh .gitattributes
if git diff --cached --quiet; then
  echo "사내 저장소: 변경 없음"
else
  git commit -q -m "sync ${headSha:0:12}"
  git push -q origin HEAD:main
  echo "사내 저장소: push 완료"
fi

# 5) 로컬 PC 스킬 설치 (모든 net, site 스킬 포함)
bash "$internalDir/update.sh" all

echo "OK source=$headSha entries=$entryCount skills=$skillCount"
