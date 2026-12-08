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

# 속도: Windows(Git Bash)에서는 프로세스 하나 띄우는 데 0.5초 이상 걸린다.
# 그래서 항목마다 도는 부분은 bash 내장 기능(mapfile, printf, 변수 치환)만 쓴다. 외부 명령은 항목 수와 상관없이 몇 번만 부른다.
# 복호화 결과는 캐시($HOME/.agent-kit/cache/<id>.md)에 두고 .age가 바뀐 것만 다시 푼다.

# 1) 외부 저장소 반영
cd "$repoDir"
git fetch -q origin
git checkout -q --detach "${targetSha:-origin/main}"
headSha="$(git rev-parse HEAD)"
if [ -n "$targetSha" ] && [[ "$headSha" != "$targetSha"* ]]; then
  echo "ERR: SHA 불일치 (요청 $targetSha / 실제 $headSha)"; exit 1
fi

# 2) 복호화 (캐시: .age가 캐시보다 새로우면 다시 푼다)
mkdir -p "$HOME/.agent-kit"
tmpDir="$(mktemp -d "$HOME/.agent-kit/tmp.XXXXXX")"
trap 'rm -rf "$tmpDir"' EXIT
cacheDir="$HOME/.agent-kit/cache"; outDir="$tmpDir/out"
mkdir -p "$cacheDir" "$outDir/skills"
declare -A liveIds=()
idList=(); decrypted=0
for encFile in vault/*.age; do
  [ -e "$encFile" ] || continue
  entryId="${encFile##*/}"; entryId="${entryId%.age}"
  cacheFile="$cacheDir/$entryId.md"
  if [ ! -f "$cacheFile" ] || [ "$encFile" -nt "$cacheFile" ]; then
    "$ageBin" -d -i "$keyFile" -o "$cacheFile" "$encFile" \
      || { rm -f "$cacheFile"; echo "ERR: 복호화 실패: $encFile"; exit 1; }
    decrypted=$((decrypted + 1))
  fi
  liveIds[$entryId]=1; idList+=("$entryId")
done
staleFiles=()
for cacheFile in "$cacheDir"/*.md; do
  [ -e "$cacheFile" ] || continue
  entryId="${cacheFile##*/}"; entryId="${entryId%.md}"
  [ -n "${liveIds[$entryId]-}" ] || staleFiles+=("$cacheFile")
done
[ ${#staleFiles[@]} -eq 0 ] || rm -f "${staleFiles[@]}"

# 3) 검증 + 산출물 생성
# 위치 규칙 (미러 루트 기준):
#   type skill                      -> skills/<net>/<name>/SKILL.md 하나만 (folder는 쓰지 않는다. 사본 없음)
#   folder가 sim-stack/, common/, projects/, skills/ 로 시작 -> <folder>/<name 또는 id>.md
#   folder가 그 밖의 값(옛 과제 폴더)                       -> projects/<folder>/<name 또는 id>.md
#   folder 없음: 변경 기록 journal -> common/changelog/<id>.md
#                net all            -> common/<name 또는 id>.md
#                net comsol, tcad   -> skills/<net>/<name 또는 id>.md
# 3-1) 머리말 읽기와 경로 정하기 (쓰기는 3-3에서 한 번에)
entryCount=0; skillCount=0
indexLines=("# agent-kit INDEX (자동 생성, 수정 금지)" "source: $headSha" "" "| id | type | net | title | tags | updated | path |" "|---|---|---|---|---|---|---|")
declare -A usedPath=() needDir=()
outPaths=(); outTypes=(); outBodyStart=()
for entryId in "${idList[@]}"; do
  mapfile -t lines < "$cacheDir/$entryId.md"
  # 머리말(첫 --- 블록)에서 필드를 읽는다. 같은 키가 둘이면 앞의 것을 쓴다
  entryType=""; entryNet=""; entryTitle=""; entryFolder=""; entryName=""; entryTags=""; entryUpdated=""; bodyStart=-1
  if [ "${lines[0]-}" = "---" ]; then
    for ((i = 1; i < ${#lines[@]}; i++)); do
      line="${lines[i]}"
      if [ "$line" = "---" ]; then bodyStart=$((i + 1)); break; fi
      case "$line" in
        "type: "*)    [ -n "$entryType" ]    || entryType="${line#type: }";;
        "net: "*)     [ -n "$entryNet" ]     || entryNet="${line#net: }";;
        "title: "*)   [ -n "$entryTitle" ]   || entryTitle="${line#title: }";;
        "folder: "*)  [ -n "$entryFolder" ]  || entryFolder="${line#folder: }";;
        "name: "*)    [ -n "$entryName" ]    || entryName="${line#name: }";;
        "tags: "*)    [ -n "$entryTags" ]    || entryTags="${line#tags: }";;
        "updated: "*) [ -n "$entryUpdated" ] || entryUpdated="${line#updated: }";;
      esac
    done
  fi
  case "$entryType" in skill|knowledge|journal) ;; *) echo "ERR: type 오류($entryType): $entryId"; exit 1;; esac
  case "$entryNet"  in comsol|tcad|all) ;;        *) echo "ERR: net 오류($entryNet): $entryId"; exit 1;; esac

  fileStem="$entryName"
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
    entryPath="skills/$entryNet/$entryName/SKILL.md"
  fi
  [ -z "${usedPath[$entryPath]-}" ] || { echo "ERR: path 중복: $entryPath ($entryId)"; exit 1; }
  usedPath[$entryPath]=1

  indexLines+=("| $entryId | $entryType | $entryNet | $entryTitle | $entryTags | $entryUpdated | $entryPath |")
  entryCount=$((entryCount + 1))

  if [ "$entryType" = "skill" ]; then
    [ -n "$entryName" ] || { echo "ERR: skill 항목에 name 없음: $entryId"; exit 1; }
    needDir["$outDir/skills/$entryNet/$entryName"]=1
    skillCount=$((skillCount + 1))
  else
    needDir["$outDir/$entryFolder"]=1
  fi
  outPaths+=("$entryPath"); outTypes+=("$entryType"); outBodyStart+=("$bodyStart")
done

# 3-2) 폴더는 한 번에 만든다
[ ${#needDir[@]} -eq 0 ] || mkdir -p "${!needDir[@]}"

# 3-3) 쓰기 (bash 내장만. 스킬은 머리말을 뺀 본문, 나머지는 바이트 그대로)
printf '%s\n' "${indexLines[@]}" > "$outDir/INDEX.md"
for ((n = 0; n < ${#idList[@]}; n++)); do
  srcFile="$cacheDir/${idList[n]}.md"
  if [ "${outTypes[n]}" = "skill" ]; then
    mapfile -t lines < "$srcFile"
    bodyStart="${outBodyStart[n]}"
    if [ "$bodyStart" -ge 0 ] && [ "$bodyStart" -lt ${#lines[@]} ]; then
      printf '%s\n' "${lines[@]:bodyStart}" > "$outDir/${outPaths[n]}"
    else
      : > "$outDir/${outPaths[n]}"
    fi
  else
    mapfile rawLines < "$srcFile"
    printf '%s' "${rawLines[@]}" > "$outDir/${outPaths[n]}"
  fi
done
# 줄끝은 LF로 고정한다 (Windows checkout의 CRLF가 사내 미러로 가지 않게)
mapfile -t updLines < "$repoDir/update.sh"
printf '%s\n' "${updLines[@]%$'\r'}" > "$outDir/update.sh"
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
addPaths=(); gonePaths=()
for addPath in plain sim-stack common projects skills INDEX.md update.sh .gitattributes; do
  if [ -e "$addPath" ]; then addPaths+=("$addPath"); else gonePaths+=("$addPath"); fi
done
git add -A -- "${addPaths[@]}"
# 없어진 경로(옛 plain/ 등)는 git에 남아 있으면 지운 것으로 올린다. 없으면 아무 일도 하지 않는다
[ ${#gonePaths[@]} -eq 0 ] || git rm -r -q --cached --ignore-unmatch -- "${gonePaths[@]}" >/dev/null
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
