---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/182
last_harvested: 2026-12-27
---

# 이슈 작업 조율(issue-orchestrate) 요건

## 요건

- 쓰는 쪽: repo마다 만든 Orca bot이 이슈 작업을 워커에게 맡겨 조율할 때만 따른다. 워커는 bot의 지시문과 issue-work를 따른다.
- 필수 의존: issue-work, issue-audit, git-pr과 Orca의 `orchestration` 스킬이 있어야 한다.
- 진행 순서: 열한 순서로 나누어 새 워커를 하나씩 띄우고 순서마다 끝났다고 보는 기준을 확인한다. 이슈 하나의 모든 워커는 같은 worktree에서 띄운다.
  - 생략: 계획 감사를 생략하면 순서 3·4를, 구현 감사를 생략하면 순서 7을 건너뛴다.
  - 즉시 수행(L0): 순서표를 쓰지 않는다. 새 Orca 작업공간에서 워커 하나로 진행하고 채팅에 보고하며 소유자가 요청할 때만 커밋한다.
- 모델: 소유자가 이 이슈에서 고른 값, `SOUL.md`의 `단계별 모델 예외`, 공통 모델 파일(`~/.config/issue-orchestrate/models.md`)의 순서로 모델과 effort를 따로 정한다.
  - 빈 값: 파일이 없거나 필요한 값이 비어 있으면 이슈를 시작할 때 소유자에게 묻고 저장한다.
  - 이번 이슈만의 값: 저장하지 않는다. 소유자가 기본값을 바꾸라고 할 때만 파일이나 예외를 고친다.
  - 이름: 스킬과 템플릿에는 모델, 벤더, effort 이름을 적지 않는다.
- 감사 워커: 감사 대상을 작성한 모든 워커와 다른 벤더의 새 워커로 띄운다. bot이 소유자를 대리하며 issue-work의 `감사 실행`은 `직접`으로 둔다. 벤더가 겹치면 띄우지 않고 묻는다.
- 멈추는 시점:
  - 고정 멈춤: 이슈 시작, 요구사항 승인, 계획 확정 셋이다. 모델의 재확인도 여기에 합친다.
  - 반복 멈춤: 2회차부터 회차를 시작하기 전마다, 계획 감사는 2차부터 다시 받기 전마다 멈춘다. 보고 항목은 다섯, 선택지는 `계속`, `원장으로 넘기고 마무리`, `중단` 셋이다.
  - 그 밖의 멈춤: issue-work 위임 경로의 중단 조건 넷, 변경 통제의 확장과 완화, 계획에서 승인받지 않은 되돌리기 어려운 변경, 같은 Task를 세 번째 워커도 끝내지 못한 때다.
- 대리 답변: 질의마다 답하는 쪽을 40행 표로 정하고 표에 없는 질의는 소유자에게 올린다. 소유자에게 묻는 동안 워커에게 기다리라고 알리고, 워커는 답이 없는 것을 승인으로 보지 않는다.
- 외부 쓰기: 소유자 승인 없이 하는 것은 커밋, 작업 브랜치 push, 드래프트 PR 제출 셋이다([승인 게이트 정책](../policies/local/external-action-approval-gate.md)). push하기 전에 커밋마다 바뀐 파일을 허용하는 다섯과 견준다.
- 끝내지 못한 워커: 같은 모델의 새 워커로 다시 띄우고 세 번째에도 끝내지 못하면 모델을 올릴지 묻는다. 다시 띄울 때의 명령은 이슈 디렉토리가 어디에 있는지로 정한다.
- 결정 기록: 이슈 디렉토리의 `issue-<번호>-decisions.md`에 bot이 한 행씩 적는다. 주체는 `소유자`와 `AI` 둘이며 `AI`인 행은 모델, effort, 근거(스킬 조항이나 `재량`)를 적는다. PR을 제출하기 전에 마지막으로 커밋한다.
- 보고: Task 완료와 회차 전환은 한 줄로 알린다. 드래프트 PR 뒤에 `.ai/99_workspace/issue-<번호>-completion-report.md`를 쓰고 결론과 소유자가 정할 것을 채팅에 올린다. 이 파일은 커밋하지 않는다.
- bot에 적용하기: `SOUL.md`를 백업한 뒤 템플릿으로 바꾸고 자리표시자 둘과 예외 칸을 채운다. `MEMORY.md`에서 조율 규칙과 단계별 모델을 적은 줄을 지운다.

## 알려진 한계

- push 전 확인이 줄 순서만 바꿔 옮긴 파일을 단순 이동으로 본다 ([K-0113](../../70_ledger/active/K-0113-orchestrate-push-check-r100-hides-content-change.md)).
- 완료 보고서의 통계가 무시 설정이 있는 서브모듈의 변경을 세지 않는다 ([K-0114](../../70_ledger/active/K-0114-orchestrate-change-stat-misses-ignored-submodule.md)).
- 마무리 워커가 커밋한 뒤 보고 없이 끝난 때의 명령이 없다 ([K-0115](../../70_ledger/active/K-0115-orchestrate-order9-committed-without-report.md)).
- 대리 답변 표의 한 행이 단계를 `구현`으로만 적는다 ([K-0110](../../70_ledger/active/K-0110-delegate-answer-table-stage-label-narrow.md)).

## 관련 결정

- [ADR 0040](../../50_adr/active/0040-issue-orchestrate-bot-coordination-skill.md), [ADR 0004](../../50_adr/active/0004-cross-model-audit-and-response-gate.md), [ADR 0011](../../50_adr/active/0011-git-pr-submission-and-approval-gate.md), [ADR 0037](../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md), [ADR 0038](../../50_adr/active/0038-issue-work-start-choice-and-self-verification.md)
- 워커가 실행하는 절차: [이슈 단위 작업 워크플로우 요건](./issue-workflow.md), [이슈 감사 요건](./issue-audit.md), [PR 제출 요건](./git-pr-submission.md)
- 절차 상세는 `issue-orchestrate/SKILL.md`가 SSoT다.

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #182](https://github.com/scroogy-dev/scroogy-agent-skills/issues/182)

</details>
