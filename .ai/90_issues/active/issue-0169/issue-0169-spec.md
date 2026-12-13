# Issue #169 스펙 issue-work·git-pr: agent-ready 라벨이 붙은 이슈는 시작할 때 한 번 승인받아 드래프트 PR까지 멈추지 않고 진행한다

## 목표 (Goal)

`agent-ready` 라벨이 붙은 이슈는 시작할 때 한 번 승인받으면 사용자를 기다리는 단계 없이 드래프트 PR까지 진행되고, 사용자는 드래프트 PR에서 한 번 점검한다.

---

## 요구사항 (Requirements)

### 포함

#### 경로 선택과 승인

- R1: "새 이슈 시작 시"는 이슈의 `agent-ready` 라벨을 읽어 위임 경로를 권장하고 경로는 사용자가 정한다.
- R2: 정한 경로는 summary에 남아 세션이 바뀌어도 같은 경로로 이어진다.
- R3: 사용자가 위임 경로를 승인하면 그 승인이 드래프트 PR 제출까지의 승인이 되어 다시 묻지 않는다.

#### 위임 경로의 진행

- R4: 위임 경로는 사용자 질의 단계를 건너뛰고 건너뛴 단계를 summary에 생략으로 기록한다.
- R5: 위임 경로는 교차 감사를 받지 않고 그 생략 기록으로 이슈 완료 조건을 채운다.
- R6: 위임 경로는 모든 AC의 판정을 실행해 결과를 기록하고 모두 통과한 뒤에 드래프트 PR을 만든다.
- R7: 위임 경로는 이슈 댓글 요약을 등록하지 않고 초안 파일만 archive에 남긴다.

#### 중단

- R8: 위임 경로는 중단 조건 가운데 하나가 생기면 멈추고 사유를 보고한 뒤 기존 경로로 이어 간다.

#### PR

- R9: git-pr은 위임 경로 이슈의 드래프트 PR을 메시지 승인 질의 없이 제출하고 그 밖의 PR은 지금처럼 승인을 받는다.
- R10: git-pr은 위임 경로 이슈의 완료의 정의 대조 근거로 AC 판정 실행 결과를 쓴다.
- R11: 위임 경로 이슈의 PR 본문은 교차 감사를 생략한 위임 이슈임을 첫 화면에 적는다.
- R12: 위임 경로 이슈의 PR 본문은 묻지 않고 건너뛴 원장 등재·원장 해소 기재·문서 동기화 반영의 대상 목록을 적는다. (이슈 본문 근거 없음: 2026-12-13 대화에서 결정)

### 제외

#### 대체

- 교차 감사를 다른 벤더 도구로 자동 호출하기: 대체(#171이 다룬다. 위임 경로에서 자동 호출을 고르는 조합도 #171이 맡는다)
- 위임 가능 기준의 정의와 라벨 붙이기: 대체(#168이 다룬다)
- 판정 수단 권장 기준: 대체(#167이 다룬다)

#### 불필요

- 정식 PR 전환과 머지: 불필요(사용자가 드래프트 PR을 점검한 뒤 직접 한다)
- AI가 스스로 위임 경로를 고르기: 불필요(경로는 사용자가 정한다)
- 드래프트 PR 뒤의 리뷰 피드백 자동 처리: 불필요(지금의 git-pr-feedback 절차를 그대로 쓴다)

---

## 연관 문서

| 문서 | 역할 |
|------|------|
| `git-pr/SKILL.md` 승인 게이트 | 확인한 사실: 승인 게이트는 유형·옵션과 무관하게 생략할 수 없고 `--draft`로 실행해도 승인 없이 제출하지 않는다 |
| `git-pr/SKILL.md` `완료의 정의 대조` | 확인한 사실: 대조 근거는 최종 감사 리포트 하나이고 리포트가 없으면 AC 상태는 `미검증`이다 |
| `issue-work/SKILL.md` `## 이슈 완료 시` 1단계 | 확인한 사실: 최종 audit 모델이 summary에 기록된 경우에만 완료로 본다 |
| `issue-work/templates/issue-plan-template.md` Task N 완료 기준 | 확인한 사실: 구현 모델과 최종 audit 모델의 벤더가 다른지 보는 `[QD]` 두 줄이 있다 |
| `issue-work/SKILL.md` `--resume` | 확인한 사실: 재개할 때 진행 여부를 사용자에게 확인한다 |
| `issue-work/SKILL.md` `--clear` 3단계 | 확인한 사실: 이슈 댓글은 승인 시에만 등록하고 거절하면 초안 파일이 남는다 |
| 대상 저장소 라벨 목록(`gh label list`) | 확인한 사실: 2026-12-13 기준 `agent-ready` 라벨이 없고 라벨이 붙은 이슈도 없다 |
| `issue-work/tests/run-tests.sh`, `git-pr/tests/run-tests.sh` | 두 스킬의 SKILL.md 조항 구조 검사. 위임 경로 조항의 판정 위치 |
| `.ai/40_domain/specs/issue-workflow.md` | 진행 루프·게이트 요약 명세. 마무리에서 갱신 대상 |
| `.ai/40_domain/specs/git-pr-submission.md` | git-pr 제출 절차·완료의 정의 대조 근거 명세. 마무리에서 갱신 대상 |
| `.ai/40_domain/policies/local/external-action-approval-gate.md` | 외부 쓰기 승인 게이트 정책. 위임 경로 예외가 생긴다 |
| `.ai/50_adr/active/0004-cross-model-audit-and-response-gate.md` | 교차 감사 기록이 완료 조건. 위임 경로 예외가 생긴다 |
| `.ai/50_adr/active/0011-git-pr-submission-and-approval-gate.md` | 승인 게이트 생략 불가. 위임 경로 예외가 생긴다 |
| `.ai/50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md` | 진행 루프. 위임 경로 예외가 생긴다 |
| `.ai/50_adr/active/0036-issue-create-delegation-criteria-and-agent-ready-label.md` | 위임 가능 기준 넷과 `agent-ready` 라벨(#168). 중단 조건이 이 기준을 다시 본다 |
| `.ai/50_adr/active/0035-ac-judgment-method-recommendation-and-user-decision.md` | AC 판정 수단 권장과 3-1 승인에서의 결정(#167) |
