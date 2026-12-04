# agent-kit — Codex 작업 지침

이 파일은 바깥 Codex(GPT)용이다. 사내 에이전트는 이 파일을 따르지 않는다(사내는 sync.sh, update.sh만 쓴다).

## 0. 이 저장소와 역할

- 사내 에이전트(성능 낮은 모델)에게 보낼 지침 항목을 암호화해서 두는 public 저장소다.
- 항목(`vault/<id>.age`)은 바깥 Claude만 쓴다. Codex는 항목을 고치지 않는다.
- Codex는 제안(`proposals/<id>.age`)만 PR로 올린다. 사람(wk)이 merge하면 Claude가 제안을 읽고 항목에 반영한 뒤 그 제안 파일을 지운다. 사내 sync는 proposals/를 읽지 않는다.
- 받는 사람은 `recipients` 파일의 공개키 2개(사내 키, 바깥 공용 키)다.
- public이다. 평문, 키, 사내 경로·서버명, 작업 내용은 commit, 커밋 메시지, PR 제목·본문, 브랜치 이름 어디에도 넣지 않는다.
- 스크립트(seal.sh, open.sh, sync.sh, update.sh, codex-setup.sh, recipients, 이 파일)와 vault/는 사람이 요청해도 고치지 않는다. 필요하면 제안으로 쓴다.

## 1. 읽기

1. 셋업(codex-setup.sh)이 항목을 `$HOME/agent-kit-plain/<id>.md`로, 아직 반영 안 된 제안을 `$HOME/agent-kit-plain/proposals/<id>.md`로 풀어 둔다. 없으면 멈추고 사람에게 Secret `AGENT_KIT_EXT_KEY`와 셋업 스크립트를 확인해 달라고 한다.
2. `$HOME/agent-kit-plain/LOCKED`에 적힌 id는 바깥 공용 키로 열 수 없는 항목이다. 읽을 수 없다.
3. 목록: `grep -H "^title: " $HOME/agent-kit-plain/*.md`
4. 항목끼리는 경로가 아니라 title로 가리킨다(예: "COMSOL physics 규칙" 6.1).
5. 사람의 요청이 어느 항목에 해당하는지 먼저 찾는다. 같은 대상의 제안이 proposals/에 이미 있으면 사람에게 알린다.

## 2. 제안 양식

평문 파일은 `$HOME/agent-kit-plain/new/<id>.md`에 만든다(저장소 밖).

```
---
id: <소문자·숫자 8자, openssl rand -hex 4. 항목·제안 id와 겹치지 않게>
target: <고칠 항목 id. 새 항목이면 new>
title: <고칠 항목 title. 새 항목이면 새 title>
net: <comsol | tcad | all. 새 항목이면 필수>
date: <YYYY-MM-DD>
---
## 요청
<사람이 한 요청 한 줄>

## 제안
<고칠 곳마다: 장 번호, 지금 문장(그대로 인용), 바꿀 문장(전문). 새 항목이면 항목 전체 초안>

## 근거
<왜 바꾸는지, 출처>

## 질문
<Claude나 사람이 정해야 할 것. 없으면 없음>
```

- 한 제안 = 한 대상 항목. 여러 항목이면 제안을 나눈다.
- 바꿀 문장은 그대로 붙여 넣을 수 있게 전문으로 쓴다. "~하게 고친다" 같은 지시만 쓰지 않는다.

## 3. 내용 기준 (사내 모델이 읽는다)

1. 단계 번호를 붙이고, 명령은 그대로 복사해 쓸 수 있게 적는다. 판단이 필요한 곳은 "사람에게 묻는다"로 끝낸다.
2. 물성 값, 치수, 툴 기능·키워드 이름을 지어내지 않는다. 출처를 적는다.
3. 기록 양식은 필드마다 한 줄, 접두어 고정(grep용).
4. 코드: Python 파일 하나, 위에서 아래로, 함수 최소, camelCase, 설치 없음.
5. 사람에게 확인용 시뮬레이션을 돌리라고 하지 않는다. 가설·손계산·질문으로 판단하게 한다.
6. 쉬운 한국어, 짧은 문장. "wk 작업 스타일" 항목을 따른다.
7. 요청받은 부분만 제안한다. 문체·구조 정리만을 위한 제안은 하지 않는다.

## 4. 암호화와 PR

git 규칙 전체(브랜치, 충돌, 하지 않는 명령)는 항목 "git 작업 스킬" 8장, 6장, 9장에 있다. 아래가 그 요약이다. 다르면 항목을 따른다.

1. 암호화: `./seal.sh --proposal $HOME/agent-kit-plain/new/<id>.md [...]`
2. 확인: `git status --short`에 `proposals/*.age` 말고 다른 파일이 없어야 한다.
3. 커밋 메시지는 `proposal` 한 단어.
4. PR 제목은 `proposal`. PR 본문은 아래 한 줄만 쓴다. 평문 내용, title, 요약을 넣지 않는다.

```
proposals: <제안 id, 쉼표로>
```

## 5. 작업 완료 답변 (사람이 merge 판단에 쓴다)

PR이 아니라 이 작업의 답변에만 평문으로 쓴다:

```
제안: <제안 id> → <대상 title> (<대상 id 또는 new>, net)
바꿀 내용: <장 번호별 한 줄 요약>
질문: <정할 것. 없으면 없음>
```
