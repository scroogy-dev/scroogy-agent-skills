# Issue #0191 스펙 issue-orchestrate: 드래프트 PR 뒤 리뷰 확인·조치·재테스트를 조율하고, 머지는 조건을 확인해 소유자에게 요청한다

## 목표 (Goal)

드래프트 PR을 낸 뒤에도 bot이 리뷰 확인, 조치, 재테스트를 조율하고, 머지 조건을 모두 채우면 머지하지 않고 소유자에게 머지를 요청한다.

---

## 요구사항 (Requirements)

<!-- R1~R4와 제외는 이슈 본문의 문장을 그대로 옮겼다. R5~R8은 이슈 본문 `검토 필요`의 세 항목에 소유자가 2026-12-28에 답한 내용 가운데 이슈 본문의 포함과 완료의 정의에 없는 결과다. -->

### 포함

#### 리뷰 확인과 조치

- R1: bot은 PR을 제출한 뒤 달린 리뷰를 확인하고 지적마다 조치 의견을 소유자에게 보고한다.
- R2: bot은 소유자가 고치기로 한 지적을 워커에게 맡기고 고친 뒤 테스트를 다시 실행하게 한다.
- R6: bot은 PR 감시를 걸어, 리뷰가 달리거나 정한 기한이 되면 소유자가 알리지 않아도 PR을 확인한다. (이슈 본문 근거 없음: 2026-12-28 소유자 답, 본문은 `검토 필요`로만 적음)
- R7: bot은 PR 감시를 걸 수 없으면 그 사실을 소유자에게 알리고, 소유자가 알려 줄 때 PR을 확인한다. (이슈 본문 근거 없음: 2026-12-28 소유자 답, 본문은 `검토 필요`로만 적음)

#### 머지 요청

- R3: bot은 머지 조건을 모두 채웠을 때만 근거와 PR 링크를 붙여 소유자에게 머지를 요청하고, 채우지 못했으면 부족한 조건을 알린다.
- R4: bot과 워커는 PR을 머지하거나 자동 머지를 예약하지 않는다.
- R8: bot은 요청된 Copilot 리뷰가 끝나지 않았으면 머지를 요청하지 않고 그 사실을 알리며, 요청된 적이 없으면 머지 요청에 Copilot 리뷰가 없다고 적는다. (이슈 본문 근거 없음: 2026-12-28 소유자 답, 본문은 `검토 필요`로만 적음)

#### 정식 PR 전환

- R5: bot은 완료 보고와 함께 드래프트 PR을 정식 PR로 바꿀지 소유자에게 묻고, 소유자가 그 건을 승인하면 정식 PR로 바꾼다. (이슈 본문 근거 없음: 2026-12-28 소유자 답, 본문은 `검토 필요`로만 적음)

### 제외

- 머지 자동화: 불필요(머지는 소유자가 직접 한다)
- 브랜치 보호 규칙 설정: 대체(저장소 관리자가 GitHub 설정으로 강제하며, 이 스킬의 규칙은 bot이 따르는 지시다)
- 리뷰 코멘트를 분류하고 답하는 절차를 새로 쓰기: 대체(git-pr-feedback이 맡는다)
- 구현 감사가 끝난 뒤의 모델 추천과 PR을 이어받기 전의 확인: 대체(#190이 맡는다)

---

## 연관 문서

| 문서 | 역할 |
|------|------|
| [`issue-orchestrate/SKILL.md`](../../../../issue-orchestrate/SKILL.md) `진행 순서`, `고정 멈춤` | 확인한 사실: 마지막 순서 11은 완료 보고서의 중요 변경이다. `고정 멈춤`은 드래프트 PR을 제출한 뒤에는 멈추지 않고 보고하고 끝낸다고 적는다. |
| [`issue-orchestrate/SKILL.md`](../../../../issue-orchestrate/SKILL.md) `지시문` | 확인한 사실: `순서 10의 제출 대상`은 소유자가 정식으로 내라고 하면 드래프트로 낸 뒤 소유자가 직접 바꾸면 된다고 알리게 한다. |
| [`issue-orchestrate/SKILL.md`](../../../../issue-orchestrate/SKILL.md) `대리 답변` | 확인한 사실: 승인 없이 하는 외부 쓰기는 커밋, 작업 브랜치 push, 드래프트 PR 제출 셋이다. `push하기 전의 확인`이 허용하는 파일 다섯에 리뷰를 고치며 바꾼 파일은 따로 적혀 있지 않다. git-pr-feedback은 `관련 skill`에도 질의마다 답하는 표에도 없다. |
| [`issue-orchestrate/templates/SOUL.md`](../../../../issue-orchestrate/templates/SOUL.md) `금지 항목` | 확인한 사실: 머지와 정식 PR 전환을 소유자가 그 건을 승인하기 전에만 금지한다. 팀원의 승인이 필요한지를 적는 칸은 없다. |
| [`issue-orchestrate/tests/run-tests.sh`](../../../../issue-orchestrate/tests/run-tests.sh) | 확인한 사실: 800개가 모두 통과한다(`ed6459c`). `STOP_FIXED`, `SOUL_BANS`, `TARGET_RULE`이 위 세 문장과 목록을 그대로 견준다. PR 뒤의 리뷰, 머지 조건, 머지 요청을 보는 검사는 없다. |
| [`git-pr-feedback/SKILL.md`](../../../../git-pr-feedback/SKILL.md) | 확인한 사실: 리뷰 코멘트의 수집, 분류, 조치를 맡고 머지는 범위에서 뺀다. 미해결은 GitHub에서 resolve되지 않은 스레드다. 답글 게시, 스레드 resolve, push는 승인을 받아야 한다. |
| [`issue-work/SKILL.md`](../../../../issue-work/SKILL.md) `PR 뒤 피드백` | 확인한 사실: PR 뒤의 피드백은 git-pr-feedback으로 처리한다. 구현을 고쳤을 때 교차 감사를 다시 받을지는 사용자가 고르고, PR을 만든 뒤에는 이슈 문서를 고치지 않는다. |
| `gh pr view --json` | 확인한 사실: `reviewDecision`, `isDraft`, `mergeable`, `statusCheckRollup`, `reviewRequests`를 읽을 수 있다. 승인이 필요한 PR은 관리자가 아니어도 `reviewDecision`이 `REVIEW_REQUIRED`로 나온다(cli/cli). 브랜치 보호 규칙을 직접 읽는 API는 그 저장소에서 404를 준다. |
| GitHub GraphQL `reviews` | 확인한 사실: 리뷰마다 상태, 작성자와 그 종류(`Bot`인지), 리뷰한 커밋을 읽을 수 있다. |
| 이 저장소의 GitHub 설정 | 확인한 사실: main에 브랜치 보호 규칙과 ruleset이 없고 자동 머지가 꺼져 있다. PR의 `reviewDecision`은 비어 있고 상태 체크는 0개다. |
| PR #186, #188, #189, #192의 기록 | 확인한 사실: 드래프트로 낸 네 PR은 정식으로 바꾼 뒤 1초 안에 Copilot 리뷰가 요청됐고 드래프트인 동안에는 요청이 없었다. Copilot 리뷰는 요청 뒤 4~8분 안에 끝났고 모두 `COMMENTED` 상태다. |
| [PR #188의 리뷰 코멘트](https://github.com/scroogy-dev/scroogy-agent-skills/pull/188#discussion_r5064769235) | 확인한 사실: Copilot 리뷰가 끝나기 전에 머지되어 이 지적이 해결되지 않은 채 남았고, #190에서 고쳤다. |
| Orca 1.4.324 `orca automations watch-pr` | 확인한 사실: PR의 리뷰, 댓글, 충돌, CI 완료, 머지, 닫힘에 한 번 깨어나고, 아무 일이 없어도 기한(기본 2시간)에 깨어난다. 안내에는 다른 bot이나 앱의 이벤트로 깨어나지 않는다고 적혀 있다. Copilot 리뷰로 깨어나는지는 실제로 걸어 보지 않았다. |
| 이 컴퓨터의 Orca | 확인한 사실: bot에 감시용 GitHub 연결이 없고 Orca Cloud에 로그인되어 있지 않아 지금은 감시를 걸 수 없다(2026-12-28 조율자가 확인). R7의 경로가 실제로 쓰인다. |
| [이슈 작업 조율 요건](../../../40_domain/specs/issue-orchestrate.md) | 진행 순서, 멈추는 시점, 외부 쓰기, 보고의 명세 |
| [외부 공개 행위 승인 게이트 정책](../../../40_domain/policies/local/external-action-approval-gate.md) | 확인한 사실: bot이 하는 정식 PR은 소유자가 그 건을 승인한 뒤에만 하며 승인을 다음 건에 이어 쓰지 않는다. |
| [ADR 0040](../../../50_adr/active/0040-issue-orchestrate-bot-coordination-skill.md) | 확인한 사실: 정식 전환은 소유자가 직접 한다고 정했다(#190). R5와 어긋나며 소유자가 고치기로 정했다. Orca 명령을 스킬에 옮겨 적는 안은 기각했고, 규칙은 문서 구조 검사로 판정한다. |
| [ADR 0011](../../../50_adr/active/0011-git-pr-submission-and-approval-gate.md) | bot이 git-pr의 승인 질의에 답하는 범위 |
| [ADR 0012](../../../50_adr/active/0012-git-pr-feedback-separate-skill.md) | 리뷰 대응을 별도 스킬로 둔 결정과 승인 게이트 |
| [GitHub 연동 수단 계약](../../../30_contract/github-integration.md) | `gh` 기본, `--repo`와 `--hostname` 명시 |
| [조율 호출 흐름](../../../60_codebase/issue-orchestrate/orchestrate-call-flow.md) | 순서 10과 11, 보고의 흐름 |
| [리뷰 대응 호출 흐름](../../../60_codebase/git-pr-feedback/respond-call-flow.md) | git-pr-feedback의 수집, 승인, 조치 흐름 |
| #190 | 순서 9와 10의 모델과 제출할 PR의 조건을 정한 선행 이슈. PR #192로 머지됐다. |
