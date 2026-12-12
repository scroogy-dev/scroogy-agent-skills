---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/112
related_jira:
last_harvested: 2026-10-14
---

# ADR: 테스트 관점 구분과 Task 단위 테스트 배치

## 결정

- 테스트를 두 관점으로 나눈다. 계획 관점은 plan `테스트 계획`이 맡아 AC마다 어느 층의 어느 테스트가 보는지 적고, 단위 테스트를 먼저 고른다. 판정 수단을 `기존 판정`으로 정한 AC는 그 판정 한 줄만 적고 단위 먼저를 적용하지 않는다 (#167, [ADR 0035](./0035-ac-judgment-method-recommendation-and-user-decision.md)). 구현 관점 테스트(단위·회귀)는 그 기능을 만드는 plan Task가 맡는다. spec 완료의 정의는 관찰할 수 있는 결과만 적는다 (#145).
- 테스트 케이스가 아닌 결정적 명령도 `테스트 계획`의 테스트 표에 `[D]`로 적는다. 명령으로 판정하지 못하는 것만 `테스트로 못 보는 항목` 표에 적는다 (#145).
- 구현 테스트는 각 Task의 `테스트 먼저` 필드에 두고 테스트 작성 → 실패 확인 → 테스트 커밋 → 구현 → 통과 확인 → 구현 커밋 순서로 진행한다. 동작을 바꾸지 않는 Task는 이유를 한 줄 적고 구현 → 통과 확인 두 단계로 진행한다 (#145).
  - 별도 테스트 Task는 fixture 일괄 갱신처럼 테스트 자체가 작업 대상일 때만 둔다.
  - 전체 회귀는 Task N(마무리)이 맡는다 (#145).
- 테스트가 변경을 본다는 것은 구현 전의 실패로 확인한다. 실패 확인은 테스트 커밋이 구현 커밋보다 앞에 있는 순서와 summary Task 블록의 `테스트` 필드(테스트 커밋, 실패한 테스트 수)로 남긴다. 통과 건수의 하한을 세는 검사는 두지 않는다 (#145). 판정 수단을 `기존 판정`으로 정한 AC의 Task는 테스트 커밋 없이 그 판정이 변경 전에 실패한 명령과 결과를 `테스트` 필드에 남겨 실패 확인을 채운다 (#167).
- issue-audit 최종 감사 2단계 관점 5 "누락된 검증"은 기능을 바꾸는 구현 Task마다 테스트 커밋의 순서와 summary `테스트` 기록이 있는지, 적은 테스트가 Task의 변경을 덮는지로 판정한다 (#145). 덮는다는 것은 변경을 되돌리면 실패하는 케이스가 있다는 뜻이다. 전체 테스트 통과만 적은 Task는 그 Task의 테스트가 없는 것으로 본다. 카테고리 표의 "테스트" 정의 문구는 바꾸지 않는다. spec에 판정 수단 결정이 있으면 AC마다 그 결정으로 보고, `기존 판정` AC에는 테스트 커밋 대신 변경 전 실패 기록을 보며 결정보다 테스트가 적다는 것을 발견으로 적지 않는다 (#167).
- 최종 감사 1단계 DoD 대조는 `테스트 계획`이 AC마다 가리키는 테스트와 `[D]` 명령을 구현 후 트리에서 실제로 실행해 판정 근거로 삼는다. 구현 전 실행으로 가짜 `[D]`를 거르는 계획 감사 절차는 두지 않고 Task의 실패 확인이 대신한다 (#145).
- 검증 레벨·완료 기준 접기 형식·결정화 판단은 ADR 0003이 정한다. 이 ADR은 테스트를 어느 문서·Task에 두는지와 감사가 그 배치를 어떻게 판정하는지만 정한다.

## 근거

<details>
<summary>상세 펼치기</summary>

- issue-work는 완료 기준을 결정적 검증으로 내리라고만 하고 구현의 일부인 테스트 작성은 지시하지 않았다. 이 repo에서 새 헬퍼에 테스트가 따라붙은 것은 `architecture.md` 결정화 체크리스트와 ADR 0001 때문이라, 다른 repo에서 issue-work를 쓰면 작동하지 않는다.
- 계획 단계에서는 구현 내부(함수 경계·모듈 구조·구현 중 드러나는 엣지케이스)를 알 수 없다. 계획 단계에 쓸 수 있는 것은 spec이 정한 외부 경계의 입력과 기대 출력뿐이고, DoD `[D]`가 이미 그 역할을 한다. `--plan` 관점 2가 구현 전에 실패를 확인하는 것은 인수 테스트의 미통과 상태 확인과 같다.
- 별도 테스트 Task 방식(#94·#102)은 앞 Task의 완료 기준이 뒤 Task에 의존해 "각 작업은 독립적으로 검증 가능해야 한다"는 plan 원칙과 어긋났다. 구현 Task를 체크한 시점에 그 구현이 검증되지 않은 상태로 남고, 구현 중 발견한 엣지케이스가 테스트로 남지 않았다. Task별 배치(#66·#108)는 이 문제가 없었다.
- 최종 감사의 관점 5와 "테스트" 카테고리에는 판단 기준이 없었고, 스펙에 결속되지 않은 발견은 1단계 판정을 낮추지 못한다. plan의 Task별 테스트 `[D]`를 기준으로 삼으면 감사인이 plan과 테스트 파일만 읽고 판정할 수 있다.
- 최종 감사에는 DoD `[D]` 실행 지시가 없어 체크박스나 summary 기록만 보고 충족으로 판정할 여지가 있었다. 이슈 본문은 이 지시를 둘지 검토로 남겼고, #112 요구사항 승인에서 포함으로 확정했다.
- 카테고리 표는 git-review 원본의 사본이라([ADR 0002](./0002-skill-independence-intentional-duplication.md)·[ADR 0014](./0014-inverted-pyramid-and-verdict-derivation.md)) 정의 문구를 바꾸면 양쪽 동기화 의무가 생긴다. 판단 기준은 issue-audit 절차 쪽에만 둔다.
- ADR 0003은 레벨 체계와 결정화 판단을 정한 결정이고 테스트의 관점 구분·배치는 다루지 않았다. 0003의 결정이 바뀌지 않아 보강·대체 대신 별도 ADR로 남겼다.
- 2026-11-25 #145에서 일부 변경: 계획 관점의 자리를 spec 완료의 정의 `[D]`에서 plan `테스트 계획`으로 옮기고, Task의 테스트를 테스트 먼저 순서로 바꿨다. 러너 1회 실행으로 통과·격추 케이스 행을 세던 `[D]`는 구현 전 실패 확인이 대신한다. 두 관점의 구분, Task별 배치, 별도 테스트 Task의 기준, 변경을 덮는지의 뜻은 그대로다 ([ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md)).
- 2026-12-12 #167에서 일부 변경: 판정 수단 결정을 들여 `기존 판정` AC에 단위 먼저와 테스트 커밋을 요구하지 않게 하고, 실패 확인은 변경 전 실패 기록으로 채우게 했다. 관점 5는 그 결정을 기준으로 본다. 명령 한 줄로 판정되는 변경에도 새 테스트와 감사의 테스트 부족 지적이 붙어 회차가 늘었기 때문이다. 두 관점의 구분과 `새 테스트` AC의 테스트 먼저 순서는 그대로다 ([ADR 0035](./0035-ac-judgment-method-recommendation-and-user-decision.md)).

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- 테스트 작성 Task를 고정 블록으로 추가: Task 독립 검증 원칙과 어긋나고 테스트가 구현을 사후 추인하는 형태가 되어 기각.
- DoD 전체를 테스트 파일로 결정화: 경계가 구현 중 정해지는 작업에서는 계획 단계에 쓸 수 없어, 경계가 spec에 고정된 경우의 러너 호출 허용으로 좁혔다.
- 카테고리 표 "테스트" 정의에 기준 추가: git-review 동기화 의무가 생겨 기각.
- ADR 0003 보강: 레벨·형식 결정과 배치 결정이 섞이고 대안 비교를 남길 자리가 없어 배제.
- 가짜 `[D]` 사전 판별 헬퍼 결정화(K-0009)와 ai-workspace dev 프로파일의 테스트 작성 가이드: 이슈 #112 범위에서 제외(보류).

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #112 issue-work·issue-audit: 구현 테스트를 Task별 작업 내용·완료 기준에 두는 배치 규칙 도입과 계획·구현 테스트 관점 분리](https://github.com/scroogy-dev/scroogy-agent-skills/issues/112)
- 관련 결정: [ADR 0001 헬퍼 테스트 배치](./0001-skill-deterministic-helper-test-convention.md), [ADR 0003 검증 레벨과 결정화 판단](./0003-verification-levels-and-determinization.md), [ADR 0016 요구사항 층과 계획 감사](./0016-spec-requirements-layer-and-plan-audit.md)
- 일부 변경: [Issue #145](https://github.com/scroogy-dev/scroogy-agent-skills/issues/145), [ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md), [Issue #167](https://github.com/scroogy-dev/scroogy-agent-skills/issues/167), [ADR 0035](./0035-ac-judgment-method-recommendation-and-user-decision.md)

</details>
