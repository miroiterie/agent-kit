#!/usr/bin/env bash
# agent-kit seal (사외 작성자 전용: Claude, Codex)
# 사용: ./seal.sh <entry.md> [<entry.md> ...]             항목 -> vault/<id>.age (Claude만)
#       ./seal.sh --proposal <file.md> [<file.md> ...]   GPT 제안 -> proposals/<id>.age (사내 sync는 읽지 않음)
# 받는 사람 = recipients 파일의 공개키 전부(사내 키 + 사외 공용 키)
# 머리말의 id로 파일 생성(같은 id면 덮어씀). 평문은 저장소에 남기지 않음
set -euo pipefail

repoDir="$(cd "$(dirname "$0")" && pwd)"
recipientsFile="$repoDir/recipients"

outName="vault"
if [ "${1:-}" = "--proposal" ]; then outName="proposals"; shift; fi
[ $# -ge 1 ] || { echo "사용: ./seal.sh [--proposal] <file.md> [<file.md> ...]"; exit 1; }
case "$1" in age1*) echo "ERR: 사용법이 바뀜. 공개키 없이 ./seal.sh <entry.md> (키는 recipients 파일)"; exit 1;; esac
[ "$(grep -c '^age1' "$recipientsFile")" -eq 2 ] || { echo "ERR: recipients에 공개키 2개가 아님"; exit 1; }

for entryFile in "$@"; do
  entryId="$(awk 'NR==1&&$0=="---"{f=1;next} f&&$0=="---"{exit} f&&index($0,"id: ")==1{print substr($0,5);exit}' "$entryFile")"
  [[ "$entryId" =~ ^[a-z0-9]{6,}$ ]] || { echo "ERR: id 없음 또는 형식 오류(소문자+숫자 6자 이상): $entryFile"; exit 1; }
  case "$(realpath "$entryFile")" in
    "$repoDir"/*) echo "ERR: 평문 항목을 저장소 안에 두지 말 것: $entryFile"; exit 1;;
  esac
  mkdir -p "$repoDir/$outName"
  age -R "$recipientsFile" -o "$repoDir/$outName/$entryId.age" "$entryFile"
  echo "OK $outName/$entryId.age"
done
