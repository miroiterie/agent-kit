# agent-kit — Codex 작업 지침

이 파일은 바깥 Codex(GPT)용이다. 사내 에이전트는 이 파일을 따르지 않는다(사내는 sync.sh, update.sh만 쓴다).

## 0. 이 저장소

- 사내 에이전트(성능 낮은 모델)에게 보낼 지침 항목을 암호화해서 두는 public 저장소다. 쓰는 쪽은 바깥 Claude와 Codex 둘이다. 사람(wk)이 PR을 merge하면 사내로 넘어간다.
- 항목 1개 = `vault/<id>.age` 1개. 받는 사람은 `recipients` 파일의 공개키 2개(사내 키, 바깥 공용 키)다.
- public이다. 평문 지침, 키, 사내 경로·서버명, 작업 내용은 commit, 커밋 메시지, PR 제목·본문, 브랜치 이름 어디에도 넣지 않는다.
- 스크립트(seal.sh, open.sh, sync.sh, update.sh, codex-setup.sh, recipients, 이 파일)는 사람이 요청할 때만 고친다.

## 1. 읽기

1. 셋업(codex-setup.sh)이 모든 항목을 `$HOME/agent-kit-plain/<id>.md`로 풀어 둔다. 없으면 멈추고 사람에게 Secret `AGENT_KIT_EXT_KEY`와 셋업 스크립트를 확인해 달라고 한다.
2. `$HOME/agent-kit-plain/LOCKED`에 적힌 id는 아직 바깥 공용 키로 열 수 없는 항목이다(다른 Claude 프로젝트 것, 그쪽에서 다시 암호화해야 함). 읽거나 고칠 수 없다. 필요하면 사람에게 알린다.
3. 목록: `grep -H "^title: " $HOME/agent-kit-plain/*.md`
4. 항목끼리는 경로가 아니라 title로 가리킨다(예: "COMSOL physics 규칙" 6.1).
5. 사람의 요청이 어느 항목에 해당하는지 먼저 찾는다. 같은 내용이 이미 있으면 새 항목을 만들지 않고 그 항목을 고친다.

## 2. 항목 양식

```
---
id: <소문자·숫자 8자, openssl rand -hex 4. 새 항목만. 기존 id와 겹치지 않게>
type: skill | knowledge | journal
net: comsol | tcad | all
name: <skill은 필수(영문 kebab-case). folder 항목은 파일 이름>
folder: <선택. 소문자·숫자·하이픈과 / 만>
title: <한국어 제목>
tags: <쉼표로 구분>
updated: <YYYY-MM-DD>
by: <gpt 또는 claude+gpt>
---
(skill이면 여기부터 SKILL.md: name, description 머리말 + 본문)
(knowledge, journal이면 본문)
```

- 필드가 틀리거나 빠지면 사내 sync가 전체를 멈춘다. 특히 type, net, skill의 name.
- by: 새 항목은 `by: gpt`. by 줄이 없는(Claude가 쓴) 항목을 고치면 `by: claude+gpt`를 넣는다. 이미 있으면 그대로 둔다.
- 고치면 updated를 오늘 날짜로 바꾼다.

## 3. 본문 쓰는 기준 (사내 모델이 읽는다)

1. 단계 번호를 붙이고, 명령은 그대로 복사해 쓸 수 있게 적는다. 판단이 필요한 곳은 "사람에게 묻는다"로 끝낸다.
2. 물성 값, 치수, 툴 기능·키워드 이름을 지어내게 하지 않는다. 출처 확인 순서를 적는다.
3. 기록 양식은 필드마다 한 줄, 접두어 고정(grep용).
4. 사내 쓰기 위치·저장 규칙은 "agent-kit-site 운영 지침"을 title로 가리킨다.
5. 코드: Python 파일 하나, 위에서 아래로, 함수 최소, camelCase, 설치 없음.
6. 사람에게 확인용 시뮬레이션을 돌리라고 하지 않는다. 가설·손계산·질문으로 판단하게 한다.
7. 쉬운 한국어, 짧은 문장. 마크다운 표·코드 블록만 쓴다. "wk 작업 스타일" 항목을 따른다.
8. 기존 항목을 고칠 때는 요청받은 부분만 바꾼다. 문체·구조 정리만을 위한 수정은 하지 않는다.

## 4. 변경 기록 (항목을 바꾼 작업마다)

1. 내 변경 기록은 "agent-kit 변경 기록 (gpt)"(id 023f783c, logKey gpt)이다. 다른 변경 기록(main, cdc 등)은 고치지 않는다.
2. "이 파일은 고치지 않는다" 줄 아래, 기존 기록들 위에 코드 블록 하나를 추가한다. "(아직 기록 없음)" 줄이 있으면 지운다. no는 이 파일의 가장 큰 no + 1(처음이면 1).

```
no: <번호>
date: <YYYY-MM-DD>
net: <바뀐 항목들의 net. 둘 이상이면 all>
id: <바뀐 id, 쉼표로>
title: <바뀐 title, 쉼표로>
change: <무엇이 바뀌었는지, 장 번호 포함>
todo: <사내 에이전트가 할 일. 없으면 줄 생략>
```

3. 사내에는 최종 지침과 이 기록만 간다. 작업 과정, 시도, 대화 내용은 쓰지 않는다.

## 5. 암호화와 PR

1. 평문은 `$HOME/agent-kit-plain/`에서만 만들고 고친다. 저장소 안에 평문 .md를 만들지 않는다(seal.sh가 거부한다).
2. 바꾼 항목마다(변경 기록 포함) 암호화: `./seal.sh $HOME/agent-kit-plain/<id>.md [...]`
3. 확인: `git status --short`에 `vault/*.age` 말고 다른 파일이 없어야 한다.
4. 커밋 메시지는 `update` 한 단어로 고정한다.
5. PR 제목은 `update`. PR 본문은 아래 두 줄만 쓴다. 평문 내용, title, 요약을 넣지 않는다.

```
codex update
ids: <바꾼 id, 쉼표로> (new: <새 id, 없으면 none>)
```

6. 항목 삭제는 사람이 요청할 때만: `git rm vault/<id>.age`.

## 6. 작업 완료 답변 (사람이 merge 판단에 쓴다)

PR이 아니라 이 작업의 답변에만 평문으로 쓴다:

```
바꾼 항목: <title> (<id>, net, 새 항목/수정, by)
바꾼 내용: <장 번호별로 무엇을 왜>
변경 기록: gpt no <번호>
겹침: <Claude 쪽 최근 변경과 겹친 곳, 판단이 필요한 곳. 없으면 없음>
사내 할 일: <todo 요약. 없으면 없음>
```

## 7. 충돌

1. 암호문은 git이 merge하지 못한다. PR이 충돌하면 최신 main에서 새 작업으로 다시 한다: `./open.sh <키 파일> $HOME/agent-kit-plain`은 셋업에서만 돈다(키는 셋업 뒤 지워진다). 그래서 새 Codex 작업을 시작해 최신 main 기준으로 다시 풀고, 같은 변경을 다시 적용한다.
2. 작업 시작 기준 커밋은 `$HOME/agent-kit-plain/BASE`에 있다.
3. 같은 항목을 Claude가 먼저 고쳤으면 Claude 쪽 내용을 기준으로 두고 내 변경을 그 위에 다시 얹는다. 두 내용이 서로 다른 결론이면 고르지 말고 답변의 "겹침"에 적는다. 정리는 사람이 merge할 때 한다. 판단이 애매하면 Claude 쪽을 따른다.
