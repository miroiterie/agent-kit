#!/usr/bin/env bash
# agent-kit open (사외 전용: Claude, Codex). 사내는 sync.sh를 쓴다
# 사용: ./open.sh <keyFile> <outDir>
# vault/*.age를 <outDir>/<id>.md로 푼다. 이 키로 못 여는 항목 id는 <outDir>/LOCKED에 적는다
# GPT 제안 proposals/*.age는 <outDir>/proposals/<id>.md로 푼다
# <outDir>는 저장소 밖이어야 한다. 실행할 때마다 <outDir>를 비우고 다시 푼다
set -euo pipefail
umask 077

keyFile="${1:?keyFile 필요}"
outDir="${2:?outDir 필요}"
repoDir="$(cd "$(dirname "$0")" && pwd)"

case "$(realpath -m "$outDir")" in
  "$repoDir"|"$repoDir"/*) echo "ERR: outDir는 저장소 밖이어야 함"; exit 1;;
esac

rm -rf "$outDir"
mkdir -p "$outDir"
openCount=0; lockCount=0
for encFile in "$repoDir"/vault/*.age; do
  entryId="$(basename "$encFile" .age)"
  if age -d -i "$keyFile" -o "$outDir/$entryId.md" "$encFile" 2>/dev/null; then
    openCount=$((openCount + 1))
  else
    rm -f "$outDir/$entryId.md"
    echo "$entryId" >> "$outDir/LOCKED"
    lockCount=$((lockCount + 1))
  fi
done
propCount=0
for encFile in "$repoDir"/proposals/*.age; do
  [ -e "$encFile" ] || continue
  mkdir -p "$outDir/proposals"
  age -d -i "$keyFile" -o "$outDir/proposals/$(basename "$encFile" .age).md" "$encFile"
  propCount=$((propCount + 1))
done
git -C "$repoDir" rev-parse HEAD > "$outDir/BASE"
echo "OK opened=$openCount locked=$lockCount proposals=$propCount base=$(cut -c1-7 "$outDir/BASE")"
