---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/156
related_jira:
last_harvested: 2026-12-03
---

# ADR: AC에는 머지 전에 판정할 수 있는 결과만 쓰고 운영 배포 뒤의 확인은 이슈 본문 배포 후 확인으로 넘겨 QA에서 보는 결정

- **상태**: 유효

## 결정

### 판정 시점 기준 (이슈 본문 템플릿·plan 템플릿)

- AC에는 머지 전에 판정할 수 있는 결과만 쓴다. 머지 전은 로컬·테스트 환경에서 판정할 수 있다는 뜻이고, 스테이징은 사용자가 요청한 이슈에서만 판정 환경에 넣는다 (D1).
- 운영 의존 AC는 운영 환경에 배포되어야 볼 수 있거나 운영 데이터·운영 트래픽이 있어야 판정할 수 있는 결과를 가리키는 AC다. 이슈 본문 템플릿, `--create`, 3-2, 계획 감사가 같은 정의를 쓴다 (D8).
- 운영 설정·ACL은 머지 전에 판정할 수 있는 산출물(설정 변경안이 PR에 들어 있다, 권한 목록이 문서에 있다)로 AC에 쓴다 (D2).
- plan `테스트 계획`의 줄은 머지 전에 판정한다. 운영 환경에서 확인하는 줄은 두지 않고, 스테이징에서 확인하는 줄은 사용자가 요청한 이슈에서만 둔다.

### 이슈 본문 `## 배포 후 확인`

- 이슈 본문 템플릿에서 `## 완료의 정의` 바로 다음 섹션으로 둔다. 행은 AC 번호 없이 `- [ ] <확인할 결과 한 문장>`이고, 이슈 진행 중에는 판정하지 않는다. 항목이 없으면 섹션을 지우지 않고 `없음`을 적는다 (D3).
- 섹션에 행을 더할 때 섹션이 없으면 `## 완료의 정의` 바로 다음에 만들고, `## 완료의 정의`도 없으면 본문 끝에 만든다. 값이 `없음`이면 `없음`을 지우고 행으로 바꾼다 (D12).

### 운영 의존 AC가 들어오는 길 (issue-work·issue-audit)

- `--create` 요약 제시에서 초안의 운영 의존 AC를 보고하고, 배포 후 확인으로 옮길지는 사용자가 정한다.
- 이미 등록된 이슈는 3-2 AC 옮기기에서 보고하고, 배포 후 확인으로 옮기는 것을 변경 통제의 완화로 질의한다. 옮기면 이슈 본문의 AC와 `## 배포 후 확인`을 함께 고치고, 옮기는 AC는 `AC<n>: `와 `(R<n>)`을 떼고 문장만 옮긴다 (D4, D12).
- 옮긴 뒤 머지 전에 판정할 AC가 하나도 남지 않는 R이 있으면 이슈 본문을 고치기 전에 대신 쓸 AC를 먼저 제안한다. 대신 쓸 AC가 없으면 그 R을 제외로 옮기는 완화로 질의하고 3-1 승인 게이트를 다시 거친다 (D12).
- 계획 감사(`issue-audit --plan`) 관점 2 `테스트 계획`의 `판정 시점`에서 운영 배포 뒤에만 판정되는 AC와 줄을 발견으로 적는다. 같은 결함을 관점 3의 완화로 두 번 세지 않는다.

### 진행 중 운영 확인 (issue-work)

- 구현 중에 운영 환경에서 확인해야 할 결과가 보여도 사용자에게 운영 확인을 요청하지 않고 summary `배포 후 확인 후보` 줄 아래에 한 문장씩 적는다 (D5).
- 완료 확인에서 `마무리`로 정했을 때만, 기준에 못 미친 마무리의 결정을 받은 뒤에 표지 없는 후보를 이슈 본문에 더할지 한 번 묻는다. `다음 회차`로 정한 회차에는 묻지 않고 쌓아 둔다 (D11).
- 실행은 "새 이슈 시작 시" 6단계와 같은 파일·명령·승인 규칙(기준 본문 재조회, 실행 직전 `cmp -s` 비교, 편집 성공 시에만 기록)을 따른다 (D5).
- 후보 줄의 값은 질의 전에는 비워 두고, 질의 뒤에는 `갱신 · <n>건`, `거절 · <n>건`, `없음` 가운데 하나다. 물은 후보 행 끝에 ` · 갱신`이나 ` · 거절` 표지를 붙이고, 거절해도 후보 행은 지우지 않는다 (D9, D11).

### PR과 QA (git-pr·git-qa)

- git-pr은 첫 화면 5항목을 그대로 두고 `리스크·주의사항` 목록의 `되돌리기`·`영향 범위` 다음 셋째 줄에 `배포 후 확인:`을 둔다. 여럿이면 `; `로 이어 한 줄에 적고, 항목이 없으면 `배포 후 확인: 없음`, 이슈 본문을 읽지 못하면 `배포 후 확인: 조회 실패 (이슈 본문을 직접 확인)`을 적는다 (D6). 다른 위험은 넷째 줄부터 적는다.
- git-qa는 이슈별 `#### 테스트 체크리스트` 다음 `#### 배포 후 확인` 묶음에 이슈 본문 항목을 옮긴다. 섹션이 없거나 `없음`이면 묶음을 두지 않고, 이슈 본문을 읽지 못하면 `- [ ] 이슈 본문 조회 실패: 이슈 본문의 배포 후 확인을 직접 확인` 한 행을 둔다 (D3, D7).
- 두 스킬은 이슈마다 `gh issue view '<이슈 번호>' --repo '<저장소>' --json body -q .body`로 본문을 임시 파일에 받아 읽고, 종료 코드가 0이 아니면 조회 실패로 처리한다. `gh`가 없거나 인증되지 않았으면 대상 저장소가 `github.com`일 때만 GitHub MCP로 읽고, 인증된 `gh`의 명령이 실패하면 폴백하지 않는다([GitHub 연동 계약](../../30_contract/github-integration.md)).
- PR 본문 템플릿 예시의 운영 데이터가 필요한 AC는 머지 전에 판정할 수 있는 AC로 바꾸고, 원래 운영 결과는 같은 이슈의 `배포 후 확인:` 줄로 옮긴다 (D10).

## 근거

<details>
<summary>상세 펼치기</summary>

- 운영 배포 뒤에만 볼 수 있는 결과가 AC에 들어오면 이슈가 머지 전에 끝나지 못하거나, PR 완료의 정의 대조에 `미검증`으로 남는다. 이슈 진행 중에 운영 확인을 요청하는 흐름도 생긴다 (#156 배경).
- 운영 의존 결과를 버리지 않고 이슈 본문에 남겨, 배포 뒤의 확인 주체인 QA 체크리스트가 읽게 했다. git-qa가 이슈 본문을 읽는 규칙이 없어 이 결정으로 더했다.
- `## 배포 후 확인`을 지우지 않고 `없음`을 적는 이유(D3): 이슈 본문 템플릿의 공통 규칙(내용이 없어도 섹션을 지우지 않는다)과 맞춘다 (2026-12-01 `--create` 검토 필요 답).
- 이슈 본문을 읽지 못하면 `없음`을 적지 않는 이유(D6, D7): 항목이 있는 이슈를 없는 것으로 보이게 한다 (계획 감사 1차 F-5).
- 후보 질의를 `마무리`일 때만 하는 이유(D11): 완료 확인마다 물으면 `다음 회차`로 가는 회차에도 같은 후보를 다시 묻는다 (계획 감사 1차 F-1).
- MCP 폴백을 `gh` 없음·미인증으로 한정하는 이유: MCP 도구가 호스트를 받지 않아 다른 호스트의 같은 `소유자/저장소`를 읽을 수 있다 (최종 감사 1차 F-5).
- 계획 감사는 Google 모델로 7회 받았다. 최종 감사는 OpenAI 모델로 3회 받았고 3차에서 적합(PASS)이었다. 같은 번호의 다른 저장소 이슈를 `#n`으로만 남기는 한계(최종 1차 F-1)는 원장 [K-0069](../../70_ledger/archive/K-0069-pr-issue-list-cross-repo-reference.md)로, 어미 앞에서 끊은 검사 구절(최종 3차 F-9)은 [K-0071](../../70_ledger/active/K-0071-runner-phrase-prefix-allows-weakened-ending.md)로, 본문 편집 직후 중단되면 재개할 때 같은 행을 다시 더할 수 있는 한계(최종 3차 F-10)는 [K-0072](../../70_ledger/active/K-0072-issue-body-edit-interrupted-before-record.md)로 수용했다.
- 기존 ADR과의 관계: [ADR 0026](./0026-acceptance-criteria-across-issue-spec-pr.md)의 이슈 본문 템플릿 구성에 `## 배포 후 확인`을, [ADR 0033](./0033-pr-merge-risk-lines-and-run-evidence.md)의 `리스크·주의사항` 첫 두 줄에 셋째 줄을 더해 두 ADR을 일부 변경했다. 첫 화면 5항목, 변경 통제 분류, 승인 게이트는 그대로다.

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- **기각**:
  - 항목이 없으면 `## 배포 후 확인` 섹션을 두지 않기(D3): 이슈 본문 템플릿의 공통 규칙과 어긋난다.
  - PR 첫 화면 여섯째 항목 `배포 후 확인`(D6): ADR 0026의 첫 화면 5항목과 기존 구조 검사를 함께 바꿔야 하고, ADR 0033이 같은 이유로 여섯째 항목을 버렸다.
  - 구현 중 그 자리에서 사용자에게 운영 확인을 질의(D5): 진행 흐름이 끊기고 이슈 본문 갱신 질의가 여러 번 생긴다.
  - 완료 확인마다 후보를 질의(D11): `다음 회차`로 가는 회차에도 같은 후보를 다시 묻는다.
  - 이슈 본문을 읽지 못하면 `없음`(D6, D7): 배포 후 확인 항목이 있는 이슈를 없는 것으로 보이게 한다.
- **범위 밖**:
  - 배포 후 확인 결과의 추적과 기본 스테이징 판정 환경 요구, 공통 테스트 규칙과 최종 감사 관점의 변경은 이 결정에 넣지 않았다.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #156 issue-work·issue-audit·git-pr·git-qa: AC에는 머지 전에 판정할 수 있는 결과만 쓰고 운영 배포 뒤의 확인은 배포 후 확인으로 넘겨 QA에서 본다](https://github.com/scroogy-dev/scroogy-agent-skills/issues/156)
- 규칙 본문: [`issue-work/SKILL.md`](../../../issue-work/SKILL.md), [`issue-work/templates/issue-body-template.md`](../../../issue-work/templates/issue-body-template.md), [`issue-work/templates/issue-plan-template.md`](../../../issue-work/templates/issue-plan-template.md), [`issue-work/templates/issue-summary-template.md`](../../../issue-work/templates/issue-summary-template.md), [`issue-work/templates/issue-workflow-template.md`](../../../issue-work/templates/issue-workflow-template.md), [`issue-audit/SKILL.md`](../../../issue-audit/SKILL.md), [`git-pr/SKILL.md`](../../../git-pr/SKILL.md), [`git-pr/templates/pr-body-template.md`](../../../git-pr/templates/pr-body-template.md), [`git-qa/SKILL.md`](../../../git-qa/SKILL.md), [`git-qa/templates/qa-checklist-template.md`](../../../git-qa/templates/qa-checklist-template.md)
- 검사: [`issue-work/tests/run-tests.sh`](../../../issue-work/tests/run-tests.sh), [`issue-audit/tests/run-tests.sh`](../../../issue-audit/tests/run-tests.sh), [`git-pr/tests/run-tests.sh`](../../../git-pr/tests/run-tests.sh), [`git-qa/tests/run-tests.sh`](../../../git-qa/tests/run-tests.sh)
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md), [이슈 감사 요건](../../40_domain/specs/issue-audit.md), [PR 제출(git-pr) 요건](../../40_domain/specs/git-pr-submission.md)
- 정책·계약: [외부 공개 행위 승인 게이트](../../40_domain/policies/local/external-action-approval-gate.md), [GitHub 연동 계약](../../30_contract/github-integration.md)
- 관련 결정: [ADR 0003 검증 레벨](./0003-verification-levels-and-determinization.md), [ADR 0023 테스트 실행 원칙 파일 쌍](./0023-testing-principles-pair-and-consumer-skill-references.md), [ADR 0026 완료의 정의를 이슈·spec·PR로 잇기](./0026-acceptance-criteria-across-issue-spec-pr.md), [ADR 0031 진행 루프](./0031-issue-work-loop-and-one-sentence-requirements.md), [ADR 0033 PR 머지 위험 두 줄](./0033-pr-merge-risk-lines-and-run-evidence.md)

</details>
