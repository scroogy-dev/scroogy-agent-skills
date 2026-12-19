---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/169
related_jira:
last_harvested: 2026-12-20
---

# ADR: 위임 경로로 고른 이슈는 시작할 때 한 번 승인받아 드래프트 PR까지 사용자를 기다리지 않고 진행하는 결정

- **상태**: 유효

## 결정

### 경로 선택과 승인 (issue-work `## 위임 경로`)

- 위임 경로는 이슈를 시작할 때 한 번 승인받아 드래프트 PR까지 사용자를 기다리지 않고 진행하는 경로다. 위임 경로가 아닌 진행은 기존 경로라 부른다. 규칙은 issue-work `SKILL.md` `## 위임 경로` 한 곳에 두고 다른 절은 달라지는 자리에 그 절을 가리키는 문장만 둔다.
- 경로는 "새 이슈 시작 시" 1단계 전의 시작 선택에서 사용자가 정하며 AI가 스스로 고르지 않는다. 이슈의 라벨을 조회하지 않고, 위임 가능 기준 넷을 이슈 본문과 코드에서 다시 살펴 권장한다 (#178, [ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)).
- 라벨은 권장과 승인 범위를 바꾸지 않고 승인을 갈음하지 않는다 (D1, #178).
- 정한 경로는 3-2에서 summary를 만들 때 `진행 경로` 줄에 `위임`이나 `기존`으로 적는다 (D17).
- 위임 승인이 드래프트 PR 제출까지의 승인이다. 커밋과 작업 브랜치 push를 포함하고, 드래프트 PR을 만들 때까지 다시 묻지 않는다. 승인 질의 없이 제출하는 PR은 위임 경로 이슈의 드래프트 PR뿐이다 (D7, D11).

### 진행

- 생략 단계는 3-1 요구사항 승인, 5단계 계획 감사 질의(건너뜀으로 처리), 6단계 이슈 본문 갱신 질의(거절과 같게 본문 유지), 완료 확인의 결정 넷이 전부다. 건너뛴 단계는 summary `생략한 단계` 줄에 적는다 (D3, D4, D11, D12).
- 3-1 질문 단계, 계획 종료 게이트, Task 0은 그대로 한다. 사용자에게 물을 것이 나오면 중단 조건 첫째로 처리하고, 문서에 적기만 하면 되는 결정은 이어 간다 (D8).
- 생략 단계에 이름이 없는 질의는 되돌리기 쉬운 기본값으로 처리하고 `생략한 단계` 줄에 `<단계>(<처리 값>)`로 적는다. 함께 해소 후보는 포함하지 않고, 판정 수단은 권장대로 정하며, 보류 항목 원장 등재·원장 해소 기재·git-pr 문서 동기화 반영은 하지 않고 PR 본문의 건너뛴 목록에 적는다. git-pr은 드래프트로 정하고 임시 파일을 보존한다 (D11).
- 교차 감사는 받지 않고 사용자의 드래프트 PR 점검이 그 자리를 맡는다. 완료 확인에서 `결정`에 `마무리`를 적을 때 summary `최종 audit 모델` 행의 모델·effort 칸에 `생략`을 적고, 이 기록으로 이슈 완료 조건과 Task N의 교차 벤더 `[QD]` 두 줄을 채운다. 그 전에 위임 경로를 멈추면 비워 둔 채 기존 경로대로 교차 감사를 받고, Task N 전체 회귀가 실패해 멈추면 적어 둔 `생략`을 비운다 (D4).
- 모든 AC의 판정을 실행해 plan `테스트 계획`의 `확인` 칸에 `위임 실행 <짧은 SHA>`(그 줄이 통과한 커밋)를 적는다. 감사 회차 대신 이 값이 PR 완료의 정의 대조 근거다. 통과하지 못한 AC가 있으면 드래프트 PR을 만들지 않는다 (D13).
- 모든 일반 Task가 완료되고 `테스트 계획`의 모든 줄이 통과하면 `결정`은 `마무리`다. `[QD]`·`[ND]` 줄이 필요해지면 명령으로 판정할 수 없는 AC가 생긴 것이라 중단한다. Task N에 들어가기 전 판별은 하지 않고 Task N 전체 회귀가 모든 줄을 다시 실행한다 (D12).
- `--clear`에서 이슈 댓글을 등록하지 않고 초안 파일을 남긴다. 99_workspace는 지우지 않고 파일명에 이 이슈 번호가 든 파일(`issue-<번호>-*`, `pr-<앞자리 0 제거한 번호>-*`)만 archive로 옮긴다 (D5, D11).

### 중단

- 중단 조건은 결정 필요(이슈 본문에 없는 결정이나 요구사항), 판정 실패(AC 판정이 실패한 채 남음), 되돌리기 기준(저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경), 드래프트 PR 밖의 외부 쓰기 넷이 전부다. 멈추면 조건과 근거를 사유로 보고한다. `--create`의 위임 가능 기준([ADR 0036](./0036-issue-create-delegation-criteria-and-agent-ready-label.md))을 진행 중에 다시 보는 것이다 (D6).
- AC 판정이 실패하면 고친 뒤 다시 판정할 수 있고 재시도 횟수 기준은 두지 않는다. 실패가 남은 채 완료 확인에 이르거나 Task N 전체 회귀가 실패하면 판정 실패로 멈춘다 (D9).
- 변경 통제의 구체화는 질의 없이 반영해 spec `변경 이력`에 적고, 확장·완화는 결정 필요로 멈춘다 (D14).
- 멈춘 뒤에는 summary `진행 경로`를 `기존(위임 중단: <사유>)`로 바꾸고 기존 경로로 이어 간다. 이미 건너뛴 3-1 요구사항 승인과 6단계는 곧바로 다시 거치고, 이미 건너뛴 계획 감사 질의는 다시 묻지 않는다. 아직 이르지 않은 단계는 기존 순서대로 거친다 (D10). 구현 모델을 수동으로 바꾸려고 한 번 멈추는 것은 중단으로 보지 않는다 (#178).
- `--resume`은 `진행 경로`가 `위임`이면 상황을 보고한 뒤 묻지 않고 이어 간다 (D15).

### git-pr

- 위임 경로 PR은 PR이 다루는 이슈가 모두 같은 저장소 이슈(`#n`)이고, 이슈마다 summary `진행 경로`가 `위임`이며 plan `테스트 계획`의 줄이 하나 이상이고 모든 줄의 `확인` 칸이 `위임 실행 <짧은 SHA>`이고, spec 완료의 정의의 AC마다 그 AC의 줄이 하나 이상 있는 PR이다. spec을 찾지 못하거나 AC 행이 없으면 아니다 (D19).
- 판정은 1단계 전에 하고 이슈 목록을 처음 만들 때와 다시 만들 때마다 다시 한다. 아니게 되면 유형 확인과 승인을 받고, 한 번 아니라고 판정한 PR은 끝까지 승인을 받는다. 작성자가 정식 PR을 명시하면 위임 경로 PR이 아니다 (D19).
- 이슈 문서는 archive 다음 active에서 찾고, 판정할 때 이슈 목록을 만든 diff(`<베이스>...<소스 SHA>`)에 들어 있는 summary만 읽는다. 위임 경로 PR 판정과 위임 경로 이슈에 똑같이 적용한다 (D21).
- 위임 경로 PR은 유형 확인(드래프트), 미커밋 변경(제외하고 진행), 메시지 승인(제시 내용은 보고로 남김), 임시 파일 삭제(보존)를 묻지 않고, 문서 동기화 점검은 권고만 남기며 원장 해소 기재를 하지 않는다. 값을 정하지 못해 묻는 질의와 4단계 확인 실패·강제 push의 중단 뒤 별도 승인은 그대로다. 대상 저장소·SHA 불변 보관과 실행 직전 재대조도 그대로 한다 (D18).
- 위임 경로 이슈(같은 저장소 이슈이고 `진행 경로`가 `위임`)의 이슈 섹션에는 목적·범위 첫 줄의 위임 안내, 리뷰어 확인 요청의 구체화 결정, 완료의 정의 대조의 AC 판정 실행 기록 근거, 이번 PR에서 하지 않는 것의 건너뛴 원장 등재·원장 해소 기재·문서 동기화 반영을 적는다. 위임 경로 PR이 아니어도 같고, 승인·질의 생략은 위임 경로 PR에만 적용한다 (D20). 최종 감사 리포트가 있는 이슈에는 위임 안내와 실행 기록 근거를 쓰지 않고 리포트 판정을 쓴다 (#178).
- 건너뛴 원장 등재 대상의 중복 판정은 issue-work `## 이슈 완료 시` 3단계 규칙의 사본이다. 한쪽을 고치면 다른 쪽도 함께 고친다.

### 기존 ADR과의 관계

- [ADR 0004](./0004-cross-model-audit-and-response-gate.md)(교차 감사 기록이 완료 조건), [ADR 0011](./0011-git-pr-submission-and-approval-gate.md)(승인 게이트 생략 불가), [ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md)(완료 확인의 결정 주체), [ADR 0016](./0016-spec-requirements-layer-and-plan-audit.md)(요구사항 승인과 계획 감사 질의), [ADR 0018](./0018-ledger-proactive-review-and-resolve-timing.md)(원장 질의), [ADR 0026](./0026-acceptance-criteria-across-issue-spec-pr.md)(6단계 질의와 PR 대조 근거), [ADR 0035](./0035-ac-judgment-method-recommendation-and-user-decision.md)(판정 수단 결정)을 위임 경로 예외로 일부 변경했다. 각 ADR의 결정은 기존 경로에서 그대로 유효하다.

### 범위 밖

- 교차 감사를 다른 벤더 도구로 자동 호출하는 것과 위임 경로에서 그 조합을 고르는 것은 #171이 맡는다.
- 위임 가능 기준의 정의와 라벨 붙이기는 [ADR 0036](./0036-issue-create-delegation-criteria-and-agent-ready-label.md)(#168), 판정 수단 권장 기준은 [ADR 0035](./0035-ac-judgment-method-recommendation-and-user-decision.md)(#167)가 맡는다.
- 정식 PR 전환과 머지, 드래프트 PR 뒤의 리뷰 피드백 처리는 사용자가 지금 절차로 한다.

## 근거

<details>
<summary>상세 펼치기</summary>

- 위임할 수 있는 이슈도 기존 경로는 요구사항 승인, 계획 감사 질의, 이슈 본문 갱신 질의, 교차 감사, 완료 확인, 이슈 댓글, PR 승인에서 사용자를 기다린다. 사용자가 결과를 드래프트 PR 하나에서 한 번 점검하게 하면 기다리는 단계가 사라진다 (#169 배경).
- 라벨만으로 승인을 갈음하지 않는 이유(D1): 라벨을 붙일 권한이 있는 누구나 PR 제출을 승인한 셈이 된다.
- 요구사항 승인을 생략하는 이유(D3): 시작 선택에서 사용자가 이슈 본문의 범위로 위임을 승인했고, 사용자 결정이 필요한 항목이 열려 있지 않은 이슈다.
- 2026-12-20 #178에서 일부 변경: 라벨로 위임을 권장하던 규칙을 없애고 경로 선택을 3단계 전에서 1단계 전으로 옮겼다. 라벨은 등록한 시점의 판단이라 그 뒤에 바뀐 본문과 코드를 반영하지 못한다. 승인 범위, 생략 단계, 중단 조건, 위임 경로 PR의 판정 조건은 그대로다 ([ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)).
- 교차 감사를 생략하는 이유(D4): 다른 벤더 모델 실행은 사용자가 직접 해야 해 위임 경로를 멈추게 한다. 자동 호출은 #171이 다룬다. 대신 모든 AC 판정을 실행하고 통과한 커밋을 기록해, 리뷰어가 PR 첫 화면에서 감사를 생략한 이슈임과 판정 근거를 알게 한다.
- 이슈 댓글을 등록하지 않는 이유(D5): 외부 쓰기를 드래프트 PR 하나로 두기 위해서이고 작업 요약은 PR 본문에 들어간다.
- 이름 없는 질의의 기본값을 되돌리기 쉬운 쪽으로 둔 이유(D11): 묻지 않고 정한 값이 틀려도 드래프트 PR 점검에서 되돌릴 수 있어야 한다. 원장 질의를 하지 않는 대신 PR 본문의 건너뛴 목록에 적어 리뷰어가 볼 수 있게 했다.
- 중단 조건을 위임 가능 기준과 맞춘 이유(D6): 시작할 때 채운 기준이 진행 중에 깨지면 위임의 전제가 사라진다.
- git-pr이 판정 조건을 다시 보는 이유(D19): AC 판정이 실패한 채 git-pr을 따로 실행하거나, 계획에서 한 AC의 줄이 빠지거나, 위임이 아닌 이슈가 섞여도 승인 없이 제출되지 않게 하기 위해서다. 최종 감사 1차 F-1·F-2, 2차 F-9를 계기로 보강했다.
- 위임 기록의 유효 범위를 diff로 한정한 이유(D21): 위임 경로 PR을 만든 뒤에도 archive에 기록이 남아, 같은 이슈 번호를 단 후속 브랜치가 승인 없이 제출되지 않게 하기 위해서다(최종 감사 2차 F-10). 원래 위임 PR이 머지되기 전에 갈라진 브랜치가 기본 브랜치를 베이스로 두면 diff에 같은 summary가 들어가 지난 기록을 쓰는 한계는 원장 [K-0093](../../70_ledger/active/K-0093-git-pr-delegation-record-reused-by-pre-merge-branch.md)으로 수용했다(최종 감사 3차 F-12).
- 위임 경로 이슈 단위로 본문 규칙을 적용한 이유(D20): 위임이 아닌 이슈와 함께 올리거나 정식 PR을 명시해도 그 이슈는 교차 감사를 받지 않았으므로 리뷰어가 같은 안내를 받아야 한다(최종 감사 1차 F-3).
- 시험: #175에서 위임 경로를 즉석 표기로 한 번 시험했고(PR #176), `진행 경로`·`생략한 단계` 줄과 `위임 실행 <SHA>` 표기를 그대로 정식화했다. 구체화 결정을 리뷰어 확인 요청에 올리는 요구(AC13)도 이 시험에서 나왔다.
- 계획 감사는 Google 모델로 6회, 최종 감사는 OpenAI 모델로 3회 받았다. 최종 3차는 1단계 충족 34건, 2단계 중간(MEDIUM) 1건으로 조건부 적합이었다. 남은 발견은 원장으로 수용했다: `--clear` 뒤 세션이 끊기면 `--resume`이 위임 기록을 찾지 못함([K-0091](../../70_ledger/active/K-0091-issue-work-resume-delegation-after-clear.md)), 저장소·SHA 보관 문장 삭제를 러너가 잡지 못함([K-0092](../../70_ledger/active/K-0092-git-pr-delegation-timing-sha-sentence-no-kill-case.md)), 머지 전 분기 브랜치의 위임 기록 재사용([K-0093](../../70_ledger/active/K-0093-git-pr-delegation-record-reused-by-pre-merge-branch.md)). 승인한 파일의 내용 동일성은 기존 [K-0003](../../70_ledger/active/K-0003-approved-file-content-unverified.md)의 재검토로 계속 수용했다.

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- **기각**:
  - 라벨이 붙은 이슈를 승인 없이 위임 경로로 진행하기(D1): 라벨을 붙일 권한이 곧 PR 제출 승인이 된다.
  - AI가 라벨과 이슈 내용을 보고 경로를 고르기: 위임해도 되는지는 사용자가 아는 맥락에 달려 있다.
  - 위임 경로에서도 이슈 댓글을 등록하기(D5): 외부 쓰기가 둘로 늘고 내용이 PR 본문과 겹친다.
  - AC 판정 재시도 횟수로 중단하기(D9): 이슈마다 맞는 수치가 없어, 더 고치지 않기로 한 시점과 Task N 전체 회귀 실패를 멈추는 시점으로 정했다.
  - 위임 경로 PR 판정에 Task N 완료를 따로 요구하기: AC별 줄과 모든 줄의 통과로 판정이 닫혀 별도 조건이 필요 없다(최종 감사 1차 F-1 판정).
  - 위임을 승인한 작업 브랜치 이름을 summary에 적고 git-pr이 소스 브랜치와 대조하기(최종 감사 3차 F-12 권장 조치): 같은 이름을 다른 복제본에서 쓰거나 이름을 바꾸면 통과해 이 종류를 닫지 못하고, 예외 조건만 늘어난다. 원장 K-0093으로 수용했다.
- **대체로 넘김**: 교차 감사 자동 호출은 #171.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #169 issue-work·git-pr: agent-ready 라벨이 붙은 이슈는 시작할 때 한 번 승인받아 드래프트 PR까지 멈추지 않고 진행한다](https://github.com/scroogy-dev/scroogy-agent-skills/issues/169)
- 시험: [Issue #175](https://github.com/scroogy-dev/scroogy-agent-skills/issues/175), [PR #176](https://github.com/scroogy-dev/scroogy-agent-skills/pull/176)
- 일부 변경: [Issue #178](https://github.com/scroogy-dev/scroogy-agent-skills/issues/178), [ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)
- 규칙 본문: [`issue-work/SKILL.md`](../../../issue-work/SKILL.md) `## 위임 경로`, [`git-pr/SKILL.md`](../../../git-pr/SKILL.md) `## PR 제출`의 `위임 경로 PR`·`이슈 문서 찾기`·`위임 경로 이슈`, [`issue-work/templates/`](../../../issue-work/templates/)
- 검사: [`issue-work/tests/run-tests.sh`](../../../issue-work/tests/run-tests.sh) `위임 경로 권장:`·`위임 경로 기록:`·`위임 경로 승인 범위:`·`위임 경로 생략:`·`위임 경로 완료 조건:`·`위임 경로 AC 판정:`·`위임 경로 이슈 댓글:`·`위임 경로 중단:` 묶음, [`git-pr/tests/run-tests.sh`](../../../git-pr/tests/run-tests.sh) `위임 경로 제출:`·`위임 경로 대조 근거:`·`위임 경로 첫 화면:`·`위임 경로 건너뛴 목록:`·`위임 경로 구체화 확인:` 묶음
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md), [PR 제출 요건](../../40_domain/specs/git-pr-submission.md), 정책: [외부 공개 행위 승인 게이트 정책](../../40_domain/policies/local/external-action-approval-gate.md)
- 일부 변경한 결정: [ADR 0004](./0004-cross-model-audit-and-response-gate.md), [ADR 0011](./0011-git-pr-submission-and-approval-gate.md), [ADR 0016](./0016-spec-requirements-layer-and-plan-audit.md), [ADR 0018](./0018-ledger-proactive-review-and-resolve-timing.md), [ADR 0026](./0026-acceptance-criteria-across-issue-spec-pr.md), [ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md), [ADR 0035](./0035-ac-judgment-method-recommendation-and-user-decision.md)
- 관련 결정: [ADR 0036 이슈 등록 때 위임 가능 기준과 agent-ready 라벨](./0036-issue-create-delegation-criteria-and-agent-ready-label.md)

</details>
