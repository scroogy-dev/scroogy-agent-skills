---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/168
related_jira:
last_harvested: 2026-12-20
---

# ADR: 이슈를 등록할 때 위임 가능 기준을 보고하고 사용자가 정하면 `agent-ready` 라벨을 붙이는 결정

- **상태**: 유효

## 결정

### 위임 가능 기준과 권장 (issue-work `--create` 요약 제시)

- 라벨 이름은 `agent-ready`다 (D1).
- 요약 제시는 위임 가능 기준 넷마다 충족 여부를 보고하고, 넷을 모두 채운 이슈에 라벨을 권장한다. 작업량은 기준이 아니며 수치 기준을 두지 않는다 (D2).
  - 열린 결정 없음: 이슈 본문 `검토 필요`가 `없음`이다.
  - 명령으로 판정: 모든 AC가 결정적 판정(테스트나 명령)으로 판정된다. 결정적 판정의 뜻은 [ADR 0035](./0035-ac-judgment-method-recommendation-and-user-decision.md)와 같다.
  - 되돌리기: 원복이 어려운 변경의 신호 가운데 저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경에 해당하지 않는다. 설치·배포된 산출물 신호만 해당하는 이슈는 기준을 채운 것으로 본다.
  - 외부 쓰기는 드래프트 PR 하나: 운영 환경 호출이나 이슈 본문 수정이 필요하지 않다.
- 기준은 권장의 근거이고 라벨을 붙일지는 승인에서 사용자가 정한다. 권장과 다르게 붙이거나 붙이지 않을 수 있고, 기준에 못 미친 이슈에도 붙일 수 있다. 완료 확인의 권장과 결정 방식과 같다 (D3).
- 되돌리기 기준은 git-pr `리스크·주의사항`의 신호 목록 1~3번만 같은 글자로 옮기고 원본을 고치면 함께 고친다는 문구를 붙인다. 넷째 신호(설치·배포된 산출물)는 옮기지 않는다. issue-work 러너가 사본과 git-pr 원본 1~3번이 같은 글자인지 검사한다 (D5, [ADR 0033](./0033-pr-merge-risk-lines-and-run-evidence.md)).

### 승인과 라벨 생성 (issue-work `--create` 승인)

- 승인 대상은 제목, 초안 파일, 대상 저장소, 라벨 여부다.
- 승인을 묻기 전에 `gh label list --repo --search 'agent-ready'`로 라벨 유무를 조회한다. 대소문자를 구분하지 않고 같은 이름이 있으면 라벨이 있는 것으로 본다. 이미 있는 라벨은 만들지 않고 설명과 색을 바꾸지 않는다 (D11).
- 라벨이 없고 라벨을 붙이기로 정하면 라벨 생성도 승인 대상에 넣는다. 승인 없이 라벨을 만들지 않는다. 승인 답에서 라벨을 붙이기로 바꿨는데 라벨이 없으면 라벨 생성을 넣어 승인을 다시 묻는다 (D4, D12).
- 조회가 실패하면(종료 코드가 0이 아니면) 그 사실을 알리고, 라벨을 붙이기로 정한 이슈는 등록하지 않는다. 붙이지 않기로 정한 이슈의 등록은 막지 않는다 (D10).
- `gh`를 쓸 수 없으면 라벨 유무를 조회하지 않는다. 라벨을 붙이기로 정했으면 라벨 유무와 관계없이 MCP로 등록하지 않고, 그 사실을 알린 뒤 라벨 없이 등록할지 다시 승인받는다. 승인한 값을 AI가 스스로 바꾸지 않는다 (D6).

### 등록 (issue-work `--create` 등록)

- 라벨 생성을 승인했으면 등록 명령 전에 `gh label create 'agent-ready' --repo --description '에이전트가 끝까지 처리할 수 있는 이슈'`로 만든다. 색은 지정하지 않고 `--force`를 쓰지 않는다 (D8, D11).
- 라벨 생성이 실패하면 이슈를 등록하지 않고 오류를 보고하며 초안 파일은 남긴다 (D7).
- 라벨을 붙이기로 정한 이슈는 `--label 'agent-ready'`를 붙여, 붙이지 않기로 정한 이슈는 `--label` 없이 등록한다. 두 명령은 코드 블록을 나눠 두어 승인 하나에 등록 명령 하나만 실행되게 한다.
- MCP 폴백으로는 라벨을 붙이지 않기로 정한 이슈만 등록하고 이슈 생성 도구에 라벨을 넘기지 않는다. 폴백은 지금처럼 `github.com` 대상에 한정한다.

### 범위 밖

- 라벨은 이슈를 시작할 때의 진행 경로를 바꾸지 않는다. 위임할지는 시작 선택에서 라벨을 조회하지 않고 이슈 본문과 코드로 판단하며 사용자가 정한다 (#178, [ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)).
- 등록한 뒤 범위가 바뀐 이슈의 라벨을 다시 판정하지 않는다 (#178).
- 이미 등록된 이슈에 라벨을 붙이는 것과 `agent-ready` 밖의 라벨은 다루지 않는다.

## 근거

<details>
<summary>상세 펼치기</summary>

- 이슈를 등록할 때 에이전트가 끝까지 처리할 수 있는 이슈인지 표시해 두면, 위임할 이슈를 고를 때 본문을 다시 읽지 않아도 된다 (#168 배경).
- 기준에 작업량을 넣지 않은 이유(D2): 작업량이 커도 결정이 열려 있지 않고 명령으로 판정되면 끝까지 처리할 수 있다. 수치 기준은 이슈마다 맞지 않는다.
- 결정을 사용자에게 둔 이유(D3): 기준은 문서에서 읽을 수 있는 신호일 뿐이고, 위임해도 되는지는 사용자가 아는 맥락(우선순위, 검토할 시간)에 달려 있다.
- 신호 셋만 옮긴 이유(D5): 쓰지 않는 넷째 신호까지 옮기면 동기화할 곳만 늘어난다. 번호만 가리키면 설치본은 다른 스킬 파일을 읽지 못해 스킬 단독 실행([ADR 0002](./0002-skill-independence-intentional-duplication.md))에 어긋난다. 이로써 신호 목록의 사본은 git-review와 issue-work 두 곳이 되었고 [ADR 0033](./0033-pr-merge-risk-lines-and-run-evidence.md)을 같은 날 일부 변경했다.
- MCP 폴백에서 라벨을 붙이지 않는 이유(D6): MCP에는 라벨을 만드는 도구가 없고, MCP 이슈 생성 도구는 라벨을 붙일 권한이 없으면 라벨을 뺀 채 이슈를 만든 뒤에 오류를 돌려준다. 권한을 미리 확인할 도구도 마땅치 않다. 최종 감사 1차 F-2를 계기로 사용자 승인을 받아 "권한을 확인하면 붙인다"에서 바꿨다.
- 라벨 생성 실패 때 다시 묻지 않는 이유(D7): 기존 등록 실패 규칙(다시 시도하지 않고 오류 보고)과 같은 방식으로 두는 편이 단순하다.
- 이미 있는 라벨을 덮어쓰지 않는 이유(D11): `gh label create --force`는 이미 있는 라벨의 설명과 색을 덮어쓴다. GitHub 라벨 이름은 대소문자를 구분하지 않아 `Agent-Ready`가 있는 저장소에서 `agent-ready`를 만들면 실패한다.
- 등록 명령 코드 블록을 나눈 이유: 두 명령이 한 블록에 있으면 블록을 그대로 실행할 때 승인 하나에 이슈가 둘 등록된다 (최종 감사 1차 F-1).
- 계획 감사는 Google 모델로 3회, 최종 감사는 OpenAI 모델로 2회 받았다. 최종 2차에서 적합(PASS)이었다. 남은 낮음(LOW) 발견은 원장으로 수용했다: 금지 문구 0건 검사의 격추 케이스 없음([K-0086](../../70_ledger/active/K-0086-issue-work-label-forbidden-phrase-no-kill-case.md)), 승인 단계 MCP 폴백 문장의 호스트 조건 누락([K-0087](../../70_ledger/active/K-0087-issue-work-create-mcp-label-fallback-host-unstated.md)), 블록 합치기 변형의 범위([K-0088](../../70_ledger/active/K-0088-issue-work-merged-register-variant-range-unbounded.md)), 승인 뒤 라벨 유무 재확인 없음([K-0089](../../70_ledger/active/K-0089-issue-work-create-label-state-not-rechecked.md)), 라벨 생성 검사의 조회 실패 조건·명령 행 개수 미고정([K-0090](../../70_ledger/active/K-0090-issue-work-label-create-check-not-pinned.md)).
- 2026-12-20 #178에서 일부 변경: 범위 밖의 첫 항목을 고쳤다. 종전에는 라벨을 읽어 진행 경로를 바꾸는 일을 위임 경로 이슈(#169)에 맡겼는데, #178이 시작할 때의 라벨 조회를 없앴다. 위임 가능 기준 넷과 등록 때의 라벨 절차는 그대로이고, 라벨 기능을 없앨지는 원장 [K-0097](../../70_ledger/active/K-0097-issue-work-create-agent-ready-label-unused.md)에서 다룬다 ([ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)).

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- **기각**:
  - 신호 넷을 모두 옮기기(D5): 쓰지 않는 넷째 신호까지 동기화해야 한다.
  - 사본 없이 git-pr 목록의 번호만 가리키기(D5): 설치본이 다른 스킬 파일을 읽지 못해 단독 실행에 어긋난다.
  - MCP 폴백에서 라벨 없이 등록하고 알리기(D6): 승인한 값과 다른 결과가 등록된다.
  - MCP로 저장소 권한을 확인한 뒤 라벨을 붙여 등록하기(D6): 권한을 직접 조회하는 도구가 마땅치 않아 간접 신호에 기대야 한다.
  - MCP로 등록한 뒤 라벨 불일치 오류를 보고하기(D6): 라벨 없는 이슈가 만들어지는 것을 막지 못한다.
  - 라벨 생성이 실패하면 라벨 없이 등록할지 다시 묻기(D7): 기존 등록 실패 규칙과 방식이 달라진다.
  - 라벨 색도 고정하기(D8): 색은 GitHub에서 바꾸기 쉬워 고정할 실익이 적다.
  - `gh label create --force`로 만들기(D11): 이미 있는 라벨의 설명과 색을 덮어쓴다.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #168 이슈를 등록할 때 위임 가능 기준의 충족 여부를 보고하고 사용자가 정하면 agent-ready 라벨을 붙인다](https://github.com/scroogy-dev/scroogy-agent-skills/issues/168)
- 규칙 본문: [`issue-work/SKILL.md`](../../../issue-work/SKILL.md) `### --create` 3·4·5단계
- 검사: [`issue-work/tests/run-tests.sh`](../../../issue-work/tests/run-tests.sh) `위임 가능 점검:`·`위임 기준 신호 사본:`·`라벨 결정:`·`라벨 등록:`·`라벨 생성:` 묶음
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md), 계약: [GitHub 연동 수단 계약](../../30_contract/github-integration.md), 정책: [외부 공개 행위 승인 게이트 정책](../../40_domain/policies/local/external-action-approval-gate.md)
- 관련 결정: [ADR 0002 스킬 독립성과 의도적 복제](./0002-skill-independence-intentional-duplication.md), [ADR 0026 완료의 정의를 이슈·spec·PR로 잇기](./0026-acceptance-criteria-across-issue-spec-pr.md), [ADR 0033 되돌리기·영향 범위와 실행 증거](./0033-pr-merge-risk-lines-and-run-evidence.md), [ADR 0035 AC 판정 수단 권장과 사용자 결정](./0035-ac-judgment-method-recommendation-and-user-decision.md)
- 일부 변경: [Issue #178](https://github.com/scroogy-dev/scroogy-agent-skills/issues/178), [ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)

</details>
