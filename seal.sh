#!/usr/bin/env bash
# agent-kit seal (사외 작성자 전용)
# 사용: ./seal.sh <publicKey> <entry.md>
# 항목 머리말의 id로 vault/<id>.age 생성(같은 id면 덮어씀). 평문은 저장소에 남기지 않음
set -euo pipefail

publicKey="${1:?publicKey 필요}"
entryFile="${2:?entry.md 필요}"
repoDir="$(cd "$(dirname "$0")" && pwd)"

entryId="$(awk 'NR==1&&$0=="---"{f=1;next} f&&$0=="---"{exit} f&&index($0,"id: ")==1{print substr($0,5);exit}' "$entryFile")"
[[ "$entryId" =~ ^[a-z0-9]{6,}$ ]] || { echo "ERR: id 없음 또는 형식 오류(소문자+숫자 6자 이상)"; exit 1; }

case "$(realpath "$entryFile")" in
  "$repoDir"/*) echo "ERR: 평문 항목을 저장소 안에 두지 말 것"; exit 1;;
esac

mkdir -p "$repoDir/vault"
age -r "$publicKey" -o "$repoDir/vault/$entryId.age" "$entryFile"
echo "OK vault/$entryId.age"
