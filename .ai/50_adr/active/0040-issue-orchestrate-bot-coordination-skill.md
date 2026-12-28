---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/182
related_jira:
last_harvested: 2026-12-28
---

# ADR: Orca bot이 이슈 작업을 워커에게 맡겨 조율하는 규칙을 `issue-orchestrate` 스킬과 SOUL.md 템플릿으로 두는 결정

- **상태**: 유효

## 결정

### 규칙을 두는 곳

- repo마다 만드는 Orca bot은 이슈 작업을 조율할 때 `issue-orchestrate` 스킬 하나를 따른다. 조율하는 bot만 쓰고 워커는 쓰지 않는다 (D6, D30).
- 항상 적용되는 규칙은 bot의 `SOUL.md`에, 이슈 작업 중에만 필요한 규칙은 스킬에 둔다. `MEMORY.md`에는 bot이 일하며 알게 된 사실만 둔다. `SOUL.md` 템플릿은 스킬의 `templates/`에서 관리한다 (D7, D8).
- 이슈 작업의 절차는 다시 쓰지 않고 issue-work, issue-audit, git-pr의 절 이름으로 가리킨다. 워커를 띄우고 답하는 명령은 Orca의 `orchestration` 스킬을 따른다. 그래서 이 스킬은 네 스킬이 있어야 쓸 수 있다.
- 판단이 필요한 규칙뿐이라 `scripts/`를 두지 않는다. `tests/`의 문서 구조 검사로 AC를 판정하고 bot의 실제 동작은 배포 후에 확인한다 (D28).

### 모델

- 단계별(계획, 계획 검증, 구현, 구현 검증) 기본 모델은 같은 컴퓨터의 모든 bot이 읽는 `~/.config/issue-orchestrate/models.md` 하나에 둔다. 다른 모델을 쓰는 bot만 `SOUL.md`의 `단계별 모델 예외`에 다른 값을 적는다 (D1, D9, D10).
- 워커의 모델과 effort는 소유자가 이 이슈에서 고른 값, `SOUL.md` 예외, 공통 모델 파일의 순서로 칸마다 따로 정한다 (D32).
- 스킬과 템플릿에는 모델, 벤더, effort 이름을 적지 않고 추천 기준만 적는다 (D13, [ADR 0005](./0005-model-separation-gates.md)).
- bot이 스스로 모델을 바꾸지 않는다. 같은 Task를 세 번째 워커도 끝내지 못하면 모델을 올릴지 소유자에게 묻는다 (D23, D40).
- 이슈를 시작할 때 단계별 모델을 실제로 짧게 호출해 쓸 수 있는지 확인하고 상태를 함께 보여 준다. 쓸 수 없거나 감사 벤더가 겹치는 단계에는 벤더 규칙을 지키는 쓸 수 있는 모델을 추천하고, 없으면 대안을 안내한다 (일부 변경: #187).
- 시작한 뒤에는 워커가 시작하지 못했거나 완료 보고 없이 끝났을 때만 모델을 확인한다. 쓸 수 없으면 같은 모델로 다시 띄우지 않고 멈춰 추천하고 묻는다 (일부 변경: #187).
- 구현 감사의 검토가 `마무리`로 끝난 뒤의 마무리와 PR 제출은 구현 검증 모델과 벤더가 겹치는 모델도 추천한다. 그 모델은 summary의 `구현 모델` 행에 적지 않게 한다 (일부 변경: #190).
- 마무리에서 구현으로 돌아가면 다음 구현 워커를 띄우기 전에 벤더를 다시 견주고, 겹치면 구현 모델을 바꾸도록 추천하고 묻는다. 벤더가 겹친 채로는 구현 감사의 검토(순서 8)도 다시 맡기지 않는다. 소유자가 바꾸지 않겠다고 하면 `계속`과 `중단` 가운데 다시 묻는다 (일부 변경: #190).

### 워커와 감사

- 이슈 하나에 worktree 하나를 쓰고, 열한 순서로 나눈 일마다 새 워커를 하나씩 띄운다. 끝난 워커에 다음 일을 이어 보내지 않는다 (D37).
- 계획 감사와 구현 감사는 감사 대상을 작성한 모든 워커와 다른 벤더의 새 워커로 띄운다. bot이 소유자를 대리한 직접 실행으로 보고, issue-work의 `감사 실행`은 `직접`으로 둔다. 자동 호출([ADR 0039](./0039-issue-work-audit-auto-call.md))은 쓰지 않는다 (D2, D15, D39).
- bot은 리포트 머리말의 감사 모델과 effort를 확인해 검토 워커에게 기록하게 한다. 워커가 지시 없이 스스로 채우지 않는다 (D43).

### 멈춤과 대리 답변

- 고정 멈춤은 이슈 시작, 요구사항 승인, 계획 확정 셋이다. 2회차부터 회차마다, 계획 감사는 2차부터 다시 받기 전마다 멈춘다 (D19, D50).
- issue-work와 git-pr이 사용자에게 묻는 질의마다 bot이 답할지 소유자에게 올릴지를 표 하나로 정한다. 표에 없는 질의는 소유자에게 올린다. bot은 문서에 답이 있거나 되돌리기 쉬운 쪽을 고르는 질의에만 답한다 (D41, D49).
- 소유자에게 묻는 동안 bot은 워커에게 기다리라고 알린다. 워커는 답을 받지 못했거나 스스로 정하라는 자동 안내를 받아도 승인으로 보지 않는다 (D60).

### 외부 쓰기

- bot이 소유자 승인 없이 하는 외부 쓰기는 커밋, 작업 브랜치 push, 드래프트 PR 제출 셋이다. 소유자가 `SOUL.md`와 스킬로 미리 준 승인으로 본다 (D18).
- 드래프트 PR은 모든 AC가 `충족`이거나 소유자가 넘기기로 한 `이관`일 때만 낸다. 그 밖의 상태가 있으면 소유자에게 올린다 (D3).
- PR은 드래프트로만 제출하고 정식 전환은 소유자가 직접 한다. 소유자가 정했거나 이미 승인한 베이스 브랜치는 지시문에 적고, 워커가 다른 값을 제시하면 승인하지 않는다 (일부 변경: #190).
- PR 제출 워커를 다시 띄우기 전에 찾은 PR은 베이스 브랜치와 드래프트 여부가 모두 승인한 값과 같을 때만 이어받는다. 다르거나 승인한 값을 알 수 없으면 소유자에게 묻는다 (일부 변경: #190).
- push하기 전에 커밋마다 바뀐 파일을 확인하고, 허용하는 다섯 밖의 파일이 있거나 명령이 실패하면 push하지 않고 묻는다 (D53).

### 기록과 보고

- 결정은 이슈 디렉토리의 `issue-<번호>-decisions.md`에 한 행씩 적고 주체를 `소유자`와 `AI`로 구분한다. bot이 기록하고 issue-work의 템플릿은 바꾸지 않는다 (D24, D27).
- 드래프트 PR 뒤에 완료 보고서를 쓰고, 중요 변경은 구현에 참여하지 않은 새 워커가 쓴다 (D4).

### 기존 ADR과의 관계

- 일부 변경한 ADR은 아래 셋이다. 적지 않은 결정은 그대로 유효하다.
  - [ADR 0002](./0002-skill-independence-intentional-duplication.md): 다른 스킬의 절차를 조율하는 스킬은 그 스킬을 필수 의존으로 둔다.
  - [ADR 0004](./0004-cross-model-audit-and-response-gate.md): bot이 소유자를 대리해 감사 워커를 띄우고 감사 모델의 기록을 지시한다.
  - [ADR 0011](./0011-git-pr-submission-and-approval-gate.md): git-pr의 제출 승인 질의에 bot이 소유자가 미리 준 승인으로 답할 수 있다.
- 위임 경로([ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md))는 바꾸지 않는다. bot은 `시작 승인 후 위임`을 추천하지 않는다. 위임이 생략하는 단계에 bot의 고정 멈춤이 들어 있기 때문이다 (D35).

### 알려진 한계

아래 다섯은 고치지 않고 수용했다.

- 이전 이슈 파일을 옮기며 줄 순서를 바꾼 커밋은 push 전 확인이 단순 이동으로 볼 수 있다 ([K-0113](../../70_ledger/active/K-0113-orchestrate-push-check-r100-hides-content-change.md)).
- 무시 설정이 있는 서브모듈의 커밋 변경은 완료 보고서의 통계에서 빠진다 ([K-0114](../../70_ledger/active/K-0114-orchestrate-change-stat-misses-ignored-submodule.md)).
- 마무리 워커가 커밋한 뒤 완료 보고 없이 끝나면 다시 띄울 명령이 정해져 있지 않다 ([K-0115](../../70_ledger/active/K-0115-orchestrate-order9-committed-without-report.md)).
- 순서 3에서 계획 감사를 포기하면 계획 확정 때 이슈 본문 갱신 여부와 초안이 없다 ([K-0116](../../70_ledger/active/K-0116-orchestrate-late-plan-audit-skip-leaves-no-body-draft.md)).
- 제출을 승인하기 전에 순서 10의 워커가 끝나면 이어받을 PR의 head와 견줄 승인 SHA가 없다 ([K-0123](../../70_ledger/active/K-0123-orchestrate-order10-no-approved-sha-after-early-exit.md)).

## 근거

<details>
<summary>상세 펼치기</summary>

- bot마다 조율 규칙과 단계별 모델을 `MEMORY.md`에 따로 적어 값이 서로 달랐다. bot 셋의 계획 모델 버전과 모델 ID 표기가 어긋난 것을 확인했다.
- `MEMORY.md`는 bot이 스스로 고치는 곳이라 규칙과 모델을 두면 소유자가 모르게 바뀔 수 있다.
- 공통 모델 파일은 어느 도구의 관리 폴더도 아닌 곳에 두었다. 스킬 폴더는 재설치하면 지워지고, `~/.orca/`와 도구별 폴더는 그 도구가 정리 방식을 바꿀 수 있다.
- 감사를 자동 호출하지 않는 이유는 셋이다. 모델이 repo의 호출 명령에 고정되고, 감사를 받을 구현 AI가 감사를 시작하며, 고칠 발견이 있으면 묻지 않고 다음 회차로 가 반복 멈춤과 맞지 않는다.
- 마무리와 PR 제출을 다른 워커로 나눈 것은 그 사이에 bot이 결정 기록을 커밋해야 하기 때문이다. PR을 만든 뒤에는 이슈 문서를 고치지 않는다.
- 기다리라고 알리는 규칙(D60)은 실제 사고에서 나왔다. 이 이슈의 1차 구현 감사 검토에서 조율자가 알리지 않고 멈추자 Orca가 워커에게 스스로 정하라고 안내했고, 워커가 승인 전에 다음 회차를 진행했다.
- 드래프트 PR을 미리 승인하는 이유는 [ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)과 같다. 되돌리기 쉬운 결과 하나에서 소유자가 점검하게 한다.
- 2026-12-27 #187에서 일부 변경: 모델을 쓸 수 있는지의 확인과 추천을 더했다. 공통 모델 파일에 적힌 도구가 없는 컴퓨터에서는 감사 워커를 띄울 때에야 문제가 드러났기 때문이다. 설치 여부나 모델 목록은 실제 호출이 되는지 알려 주지 않아 짧게 호출해 본다. 로그인과 사용 한도는 때마다 달라 결과를 파일에 저장하지 않는다. 소유자가 모델을 고르고 bot이 스스로 바꾸지 않는다는 결정과 `scripts/`를 두지 않는 결정은 그대로다.
- 2026-12-28 #190에서 일부 변경: 벤더를 견주는 때와 제출할 PR의 조건을 고쳤다. 소유자가 모델을 고르고 bot이 스스로 바꾸지 않는다는 결정은 그대로다.
  - 벤더 예외: 끝난 구현 감사의 벤더까지 막아, 쓸 수 있는 모델이 있어도 감사가 없는 방식을 안내했다. 순서 8의 검토는 다음 회차의 구현과 감사로 이어질 수 있으므로 예외를 순서 9와 10에만 둔다.
  - 다시 견주기: 예외로 고른 모델이 구현 모델로 남으면 다음 구현 감사와 벤더가 겹칠 수 있다.
  - 드래프트로만 제출: 순서 10은 드래프트 PR이 있어야 끝난다. 정식으로 승인하는 길을 두면 그 PR로는 순서 10을 끝낼 수 없다.
  - 찾은 PR의 대조: 다른 베이스 브랜치로 연 PR을 이번 제출로 잘못 이어받을 수 있었다.

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- 단계별 모델을 bot마다 `SOUL.md`에 모두 적기: 기본 모델을 바꿀 때 bot마다 고쳐야 한다.
- 공통 모델 파일을 `~/.orca/`나 `~/.agents/`에 두기: 다른 도구가 그 폴더를 함께 관리한다.
- issue-work의 질의를 모두 소유자에게 올리기: 멈추는 횟수가 늘어 bot에게 맡기는 뜻이 없다.
- 감사 리포트 검토를 감사 워커가 이어서 하기: 감사한 쪽이 고치면 독립성이 없어진다.
- 모델을 고르는 순서를 헬퍼로 만들기: 입력이 소유자의 답과 표라 bot이 읽어 고르면 된다.
- Orca 명령을 스킬에 옮겨 적기: Orca를 업데이트하면 어긋난다.
- **보류**: issue-work 템플릿에 결정 기록 넣기, issue-work·issue-audit의 감사 실행 주체 문구 변경, 감사 자동 호출을 워커에게 넘기는 조정, install-skills의 bot 폴더 배포. 이 스킬로 이슈를 진행해 본 뒤 정한다.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #182](https://github.com/scroogy-dev/scroogy-agent-skills/issues/182)
- 일부 변경: [Issue #187](https://github.com/scroogy-dev/scroogy-agent-skills/issues/187), [Issue #190](https://github.com/scroogy-dev/scroogy-agent-skills/issues/190)
- 규칙 본문: [`issue-orchestrate/SKILL.md`](../../../issue-orchestrate/SKILL.md)
- 템플릿: [`SOUL.md`](../../../issue-orchestrate/templates/SOUL.md), [`models.md`](../../../issue-orchestrate/templates/models.md), [`decisions-template.md`](../../../issue-orchestrate/templates/decisions-template.md), [`completion-report-template.md`](../../../issue-orchestrate/templates/completion-report-template.md)
- 검사: [`issue-orchestrate/tests/run-tests.sh`](../../../issue-orchestrate/tests/run-tests.sh)
- 명세: [이슈 작업 조율 요건](../../40_domain/specs/issue-orchestrate.md)
- 정책: [외부 공개 행위 승인 게이트 정책](../../40_domain/policies/local/external-action-approval-gate.md)

</details>
