#!/usr/bin/env bash
# agent-kit sync (사내 로컬 PC 전용)
# 사용: ./sync.sh            최신 main 반영
#       ./sync.sh <commitSha> 지정 SHA로 고정 반영
# 흐름: 외부 checkout -> vault/*.age 복호화 -> 검증 -> 사내 미러로 push -> PC 스킬 설치(update.sh all)
# 사내 미러 구조: INDEX.md sim-stack/(시뮬 스택 계층) common/(공통 지침, 변경 기록) projects/(과제 지식) skills/<net>/<name>/SKILL.md update.sh  (읽기 전용 미러)
# 에이전트 기록과 사내 스킬은 별도 site 저장소에 있다. 이 스크립트는 INDEX.md, sim-stack, common, projects, skills, update.sh, .gitattributes 만 바꾼다 (옛 plain/은 지운다)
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

# 2) 복호화 (raw/ 에 id.md 로 푼다. raw/ 는 미러에 올리지 않는다)
mkdir -p "$HOME/.agent-kit"
tmpDir="$(mktemp -d "$HOME/.agent-kit/tmp.XXXXXX")"
trap 'rm -rf "$tmpDir"' EXIT
rawDir="$tmpDir/raw"; outDir="$tmpDir/out"
mkdir -p "$rawDir" "$outDir/skills"
for encFile in vault/*.age; do
  [ -e "$encFile" ] || continue
  "$ageBin" -d -i "$keyFile" -o "$rawDir/$(basename "$encFile" .age).md" "$encFile" \
    || { echo "ERR: 복호화 실패: $encFile"; exit 1; }
done

# 3) 검증 + 산출물 생성
# 위치 규칙 (미러 루트 기준):
#   type skill                      -> skills/<net>/<name>/SKILL.md 하나만 (folder는 쓰지 않는다. 사본 없음)
#   folder가 sim-stack/, common/, projects/, skills/ 로 시작 -> <folder>/<name 또는 id>.md
#   folder가 그 밖의 값(옛 과제 폴더)                       -> projects/<folder>/<name 또는 id>.md
#   folder 없음: 변경 기록 journal -> common/changelog/<id>.md
#                net all            -> common/<name 또는 id>.md
#                net comsol, tcad   -> skills/<net>/<name 또는 id>.md
entryCount=0; skillCount=0
indexFile="$outDir/INDEX.md"
{
  echo "# agent-kit INDEX (자동 생성, 수정 금지)"
  echo "source: $headSha"
  echo
  echo "| id | type | net | title | tags | updated | path |"
  echo "|---|---|---|---|---|---|---|"
} > "$indexFile"

for mdFile in "$rawDir"/*.md; do
  entryId="$(basename "$mdFile" .md)"
  entryType="$(getField "$mdFile" type)"
  entryNet="$(getField "$mdFile" net)"
  entryTitle="$(getField "$mdFile" title)"
  case "$entryType" in skill|knowledge|journal) ;; *) echo "ERR: type 오류($entryType): $entryId"; exit 1;; esac
  case "$entryNet"  in comsol|tcad|all) ;;        *) echo "ERR: net 오류($entryNet): $entryId"; exit 1;; esac

  entryFolder="$(getField "$mdFile" folder)"
  fileStem="$(getField "$mdFile" name)"
  [[ "$fileStem" =~ ^[a-z0-9-]+$ ]] || fileStem="$entryId"
  if [ -n "$entryFolder" ]; then
    [[ "$entryFolder" =~ ^[a-z0-9-]+(/[a-z0-9-]+)*$ ]] || { echo "ERR: folder 오류($entryFolder): $entryId"; exit 1; }
    case "$entryFolder" in
      sim-stack|sim-stack/*|common|common/*|projects|projects/*|skills/*) ;;
      *) entryFolder="projects/$entryFolder";;
    esac
  elif [ "$entryType" = "journal" ] && [[ "$entryTitle" == "agent-kit 변경 기록"* ]]; then
    entryFolder="common/changelog"; fileStem="$entryId"
  elif [ "$entryNet" = "all" ]; then
    entryFolder="common"
  else
    entryFolder="skills/$entryNet"
  fi
  entryPath="$entryFolder/$fileStem.md"
  if [ "$entryType" = "skill" ]; then
    entryPath="skills/$entryNet/$(getField "$mdFile" name)/SKILL.md"
  fi
  [ -e "$outDir/$entryPath" ] && { echo "ERR: path 중복: $entryPath ($entryId)"; exit 1; }

  echo "| $entryId | $entryType | $entryNet | $entryTitle | $(getField "$mdFile" tags) | $(getField "$mdFile" updated) | $entryPath |" >> "$indexFile"
  entryCount=$((entryCount + 1))

  # 스킬: skills/<net>/<name>/SKILL.md (머리말 제거한 본문)
  if [ "$entryType" = "skill" ]; then
    skillName="$(getField "$mdFile" name)"
    [ -n "$skillName" ] || { echo "ERR: skill 항목에 name 없음: $entryId"; exit 1; }
    [ -e "$outDir/skills/$entryNet/$skillName" ] && { echo "ERR: skill 이름 중복: $skillName"; exit 1; }
    mkdir -p "$outDir/skills/$entryNet/$skillName"
    getBody "$mdFile" > "$outDir/skills/$entryNet/$skillName/SKILL.md"
    skillCount=$((skillCount + 1))
  fi

  if [ "$entryType" != "skill" ]; then
    mkdir -p "$outDir/$entryFolder"
    cp "$mdFile" "$outDir/$entryPath"
  fi
done
# 줄끝은 LF로 고정한다 (Windows checkout의 CRLF가 사내 미러로 가지 않게)
tr -d '\r' < "$repoDir/update.sh" > "$outDir/update.sh"
chmod +x "$outDir/update.sh"

# 4) 사내 저장소에 반영 후 push (INDEX.md, sim-stack, common, projects, skills, update.sh, .gitattributes 만 교체. 옛 plain/은 지운다)
cd "$internalDir"
if git ls-remote --exit-code --heads origin main >/dev/null 2>&1; then
  git checkout -q main 2>/dev/null || git checkout -q -b main origin/main
  git pull -q --rebase origin main
fi
rm -rf plain sim-stack common projects skills INDEX.md
cp -r "$outDir"/. .
printf '* text=auto eol=lf\n' > .gitattributes
for addPath in plain sim-stack common projects skills INDEX.md update.sh .gitattributes; do
  # 있거나(새로 씀) git에 남아 있으면(지울 것) add. 둘 다 아니면 건너뛴다
  if [ -e "$addPath" ] || [ -n "$(git ls-files -- "$addPath" | head -1)" ]; then git add -A -- "$addPath"; fi
done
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
