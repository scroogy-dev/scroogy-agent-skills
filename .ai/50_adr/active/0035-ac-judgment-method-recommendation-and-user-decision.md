---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/167
related_jira:
last_harvested: 2026-12-14
---

# ADR: AC 판정 수단은 AI가 권장하고 사용자가 정해 테스트 계획과 감사 기준을 그 결정에 한정하는 결정

- **상태**: 유효

## 결정

### 판정 수단 권장과 결정 (issue-work 3-1·3-2)

- 판정 수단의 값은 `기존 판정`과 `새 테스트` 둘이 전부다. 명령으로 판정하지 못하는 AC는 판정 수단을 정하지 않고 `테스트로 못 보는 항목`의 지금 규칙을 따른다 (D9).
- 권장 기준은 하나다. 이미 있는 결정적 판정(기존 테스트나 명령)이 변경 전에 실패하고 변경 뒤에 통과하면 `기존 판정`으로 그 판정 한 줄을, 그렇지 않으면 `새 테스트`를 권장한다. 작업 종류(버전 올림 등)를 열거하지 않고, `테스트를 먼저 쓰지 않는 Task`의 예외 목록 넷과 그 검사는 그대로 둔다 (D1, D4).
- 판정 수단은 AI가 권장하고 사용자가 정한다. 결정 시점은 3-1 요구사항 승인 요청이며 새 게이트를 두지 않는다. 승인 요청에 목표·포함·제외와 함께 AC마다 권장과 이유 한 줄을 보여 주고, 사용자가 따로 정하지 않고 승인하면 권장대로 정한 것으로 본다 (D2, D3, D12). issue-work 위임 경로는 3-1 승인을 받지 않으므로 권장대로 정한다 (#169, [ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)).
- 권장 단위는 이슈 본문의 AC가 있으면 AC, 이슈 본문의 AC가 대응하지 않는 R은 R이다. 3-2에서 그 R에 쓴 AC는 R의 판정 수단을 이어받는다 (D7).
- 3-2는 결정을 spec `결정 사항`에 `- D<n> 판정 수단(사용자 결정): AC<n> 기존 판정(<명령이나 테스트>), AC<m> 새 테스트` 한 행으로 적는다. 권장대로 승인한 AC까지 모두 적는다 (D10, D11).
- 6단계에서 AC 번호가 겹쳐 spec이 직접 쓴 AC에 다음 번호를 주면, 이 행의 AC 번호도 따라 바꾸고 판정 수단 값은 바꾸지 않는다.

### 테스트 계획과 구현 (issue-work·plan 템플릿)

- plan `테스트 계획`의 줄은 판정 수단 결정에 한정한다. `기존 판정`으로 정한 AC는 그 판정 한 줄만 적고, AC가 요구하지 않는 결과를 보는 줄은 적지 않는다. `새 테스트`로 정한 AC는 지금의 층 규칙을 따르고 줄 수에 수치 상한을 두지 않는다 (D14).
- `기존 판정` 줄의 `단위로 못 보는 이유` 칸은 층과 관계없이 `기존 판정`이다. `층` 칸은 기존 테스트면 그 테스트의 층, 테스트 케이스가 아닌 명령이면 `-`다 (D14).
- `기존 판정`으로 정한 AC의 Task는 새 테스트를 쓰지 않는다. 구현 전에 그 판정이 실패하는 것을 보면 테스트 먼저의 실패 확인을 마친 것으로 보고, 테스트 커밋 대신 summary Task 블록 `테스트`에 변경 전 실패를 본 명령과 결과를 적는다. plan Task의 `테스트 먼저` 필드에는 `기존 판정(<명령이나 테스트>)`을 적는다 (D8).
- 구현 전에 그 판정이 실패하지 않으면 실패 확인으로 보지 않고 사용자에게 알려 판정 수단을 다시 정한다. 계획 감사를 다시 받을지는 "새 이슈 시작 시" 5단계의 다시 받는 조건을 따른다 (D13).
- 판정 수단은 AC 단위로 적용한다. 한 Task에 두 값의 AC가 함께 있으면 `새 테스트` AC는 테스트 먼저 순서대로 테스트 커밋을 만든다 (D18).

### AC 범위 (이슈 본문 템플릿·`--create`)

- 이슈 본문 템플릿은 AC가 포함 항목의 결과만 판정하고, 모든 이슈에 공통인 결과(전체 회귀, 색인·문서 갱신 등)는 마무리 Task가 맡는다고 안내한다.
- `--create` 요약 제시는 `AC 대응 점검`과 같은 대응 기준으로 포함 항목에 대응하지 않는 AC를 보고한다. 보고할 AC가 없으면 `없음`이며, 뺄지는 사용자가 정한다 (D5).

### 감사 기준 (issue-audit)

- 사용자가 정한 판정 수단은 감사의 기준이다. 감사는 그 결정보다 테스트가 적다는 것을 발견으로 적지 않는다 (D6).
- 최종 감사는 2단계 관점 5에서 AC마다 그 AC의 결정으로 본다. `기존 판정` AC의 Task에는 테스트 커밋을 요구하지 않고 summary `테스트`의 변경 전 실패 기록을 본다 (D15, D18).
- 계획 감사는 관점 2에서 결정대로 적은 줄을 기준으로 보고, `기존 판정` AC의 줄에서 `층` 항목(단위 먼저, `단위로 못 보는 이유` 칸, 테스트 층 표 대조)을 보지 않는다. 줄이 결정과 다르면 발견이고, 결정보다 많은 줄은 관점 5가 본다 (D15).
- 계획 감사 관점 5(과잉 설계)는 판정 수단 결정이나 AC가 요구하지 않는 `테스트 계획` 줄과 이슈 본문의 포함 항목에 대응하지 않는 AC를 본다. 관점 3이 확장으로 적은 결함은 다시 세지 않는다 (D16).
- `판정 수단(사용자 결정)` 행이 없는 spec과 그 행에 없는 AC는 지금 기준대로 본다 (D17).

## 근거

<details>
<summary>상세 펼치기</summary>

- 런타임 버전 올림처럼 버전 출력 명령 한 줄로 판정되는 변경에도 새 테스트와 여러 층의 테스트 계획 줄이 붙고, 감사가 테스트 부족을 지적해 회차가 늘었다 (#167 배경).
- 작업 종류를 예외 목록으로 늘리지 않고 판정 수단 기준 하나로 가르는 이유(D4): 종류는 끝없이 늘고, 같은 종류여도 기존 판정이 변경 전에 실패하는지는 이슈마다 다르다.
- 판정 수단을 사용자가 정하게 한 이유(D2): AI가 혼자 줄이면 감사가 그 선택을 근거 없는 축소로 본다. 결정으로 남겨야 감사가 기준으로 삼을 수 있다.
- 권장대로 승인한 AC까지 적는 이유(D10): 적히지 않은 AC가 결정이 없는 것인지 권장대로 정한 것인지 감사가 가릴 수 없다.
- 변경 전 실패를 summary `테스트`에 적는 이유(D8): 최종 감사는 실패를 다시 실행하지 않아, 테스트 커밋이 없는 Task는 이 기록이 실패 확인의 유일한 근거다.
- 6단계에서 결정 행의 AC 번호도 고치는 규칙은 최종 감사 1차 F-1로 더했다. 번호만 바꾸면 승인한 판정 수단이 이전 번호를 차지한 이슈 본문 AC로 넘어간다.
- 혼합 Task에서 `새 테스트` AC의 테스트 먼저 순서를 절차 가이드에 적은 것은 최종 감사 1차 F-3으로 더했다.
- 계획 감사는 Google 모델로 3회 받았고 3차에서 적합(PASS)이었다. 최종 감사는 OpenAI 모델로 2회 받았고 2차에서 적합(PASS)이었다. 3-1에서 승인한 본문 밖 R의 AC가 관점 5에서 과잉 설계로 보고될 수 있는 경계(최종 1차 F-2)는 원장 [K-0084](../../70_ledger/active/K-0084-plan-audit-view5-flags-approved-extra-r-ac.md)로, 러너가 기존 테스트 층 규칙 문구를 검사하지 않는 점(최종 2차 F-4)은 [K-0085](../../70_ledger/active/K-0085-issue-work-runner-misses-existing-test-layer-rule.md)로 수용했다.
- 기존 ADR과의 관계: [ADR 0016](./0016-spec-requirements-layer-and-plan-audit.md)의 승인 요청 제시 항목, [ADR 0019](./0019-test-perspectives-and-task-level-placement.md)의 단위 먼저·실패 확인 기록·관점 5 기준, [ADR 0026](./0026-acceptance-criteria-across-issue-spec-pr.md)의 이슈 본문 템플릿 안내와 `--create` 요약 제시 점검, [ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md)의 테스트 계획·테스트 먼저 순서·계획 감사 관점 2를 일부 변경했다.

- 2026-12-14 #169에서 일부 변경: 위임 경로는 판정 수단을 권장대로 정해 `판정 수단(사용자 결정)` 행에 적는다. 나머지 결정은 그대로다 ([ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)).
</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- **기각**:
  - 테스트를 먼저 쓰지 않는 Task의 예외 목록에 작업 종류를 더하기(D4): 목록이 계속 늘고 같은 종류 안의 차이를 가르지 못한다.
  - AC가 없는 이슈는 3-2에서 AC를 쓴 뒤 AC마다 권장(D7): plan을 쓰기 전에 한 번 더 물어야 해서 질의 지점이 늘어난다.
  - `테스트` 필드에 `기존 판정` 표지만 적기(D8): 최종 감사가 실패 확인을 판정할 근거가 없다.
  - 명령으로 판정할 수 있는 AC도 사람 확인(`[ND]`)으로 정할 수 있게 하기(D9): 이슈 본문에 없는 결과이고 계획 감사 관점 2의 `[ND]` 강등 점검과 부딪힌다.
  - 권장과 다르게 정한 AC만 적기(D10), AC마다 결정 행을 하나씩 두기(D11): 앞은 감사가 결정 유무를 가리지 못하고, 뒤는 결정 행이 AC 수만큼 늘어 다른 결정이 묻힌다.
  - `테스트 계획` 줄 수에 상한 수치를 두기(D14): [ADR 0003](./0003-verification-levels-and-determinization.md)이 임계 수치를 두지 않기로 했다.
  - 판정 수단을 정하는 새 승인 게이트: 지연을 줄이려는 목적과 어긋난다.
- **범위 밖**:
  - 감사 발견의 스펙 결속 표기와 원장 이관 기본값, 위임 가능 점검·위임 경로·교차 감사 자동 호출, 진행 루프 고정 단계 줄이기는 따로 다룬다.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #167 issue-work·issue-audit: AC 판정 수단을 기준으로 권장하고 사용자가 정하게 해 테스트 계획과 감사 지적이 필요 이상으로 늘지 않게 한다](https://github.com/scroogy-dev/scroogy-agent-skills/issues/167)
- 규칙 본문: [`issue-work/SKILL.md`](../../../issue-work/SKILL.md), [`issue-work/templates/issue-body-template.md`](../../../issue-work/templates/issue-body-template.md), [`issue-work/templates/issue-spec-template.md`](../../../issue-work/templates/issue-spec-template.md), [`issue-work/templates/issue-plan-template.md`](../../../issue-work/templates/issue-plan-template.md), [`issue-work/templates/issue-summary-template.md`](../../../issue-work/templates/issue-summary-template.md), [`issue-work/templates/issue-workflow-template.md`](../../../issue-work/templates/issue-workflow-template.md), [`issue-audit/SKILL.md`](../../../issue-audit/SKILL.md)
- 검사: [`issue-work/tests/run-tests.sh`](../../../issue-work/tests/run-tests.sh), [`issue-audit/tests/run-tests.sh`](../../../issue-audit/tests/run-tests.sh)
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md), [이슈 감사 요건](../../40_domain/specs/issue-audit.md)
- 관련 결정: [ADR 0003 검증 레벨](./0003-verification-levels-and-determinization.md), [ADR 0016 요구사항 층과 계획 감사](./0016-spec-requirements-layer-and-plan-audit.md), [ADR 0019 테스트 관점과 Task별 배치](./0019-test-perspectives-and-task-level-placement.md), [ADR 0026 완료의 정의를 이슈·spec·PR로 잇기](./0026-acceptance-criteria-across-issue-spec-pr.md), [ADR 0031 진행 루프](./0031-issue-work-loop-and-one-sentence-requirements.md)
- 일부 변경: [Issue #169](https://github.com/scroogy-dev/scroogy-agent-skills/issues/169), [ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)

</details>
