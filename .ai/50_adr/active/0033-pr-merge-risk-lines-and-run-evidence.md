---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/152
related_jira:
last_harvested: 2026-11-30
---

# ADR: PR 본문에 되돌리기·영향 범위를 적어 리뷰에서 대조하고, AC 없는 PR에는 실행 증거를 적는 결정

- **상태**: 유효

## 결정

### 두 줄의 자리와 형식 (git-pr)

- git-pr은 이슈마다 첫 화면 `리스크·주의사항` 목록의 첫 두 줄로 `되돌리기`, `영향 범위`를 이 순서로 항상 둔다. 첫 화면 5항목과 접기 안 헤더 5개는 그대로다 (D8). #156에서 셋째 줄 `배포 후 확인`이 더해져 첫 세 줄이 되었다([ADR 0034](./0034-ac-judgment-timing-and-post-deploy-check.md)).
- `되돌리기`는 머지 뒤 원복만 다룬다. 실행 중의 되돌림(롤백·재시도·보상 처리)은 테크 관점 `실패 경로`가 맡는다 (D7).
- 원복이 어려운 변경은 revert 커밋을 머지해도 변경 전 상태로 돌아가지 않는 것이 남는 변경이다. 신호는 넷이다 (D1, D2).
  1. 저장된 데이터의 구조·내용을 바꾸는 변경
  2. 실행하면 저장소 밖에 결과가 남는 동작을 더하거나 바꾸는 변경
  3. 다른 쪽이 이미 의존하는 공개 계약의 변경
  4. 머지 뒤 저장소 밖에 사본이 남는 변경
- 값은 `revert로 원복`·`추가 조치 필요`·`원복 불가` 셋이다. 신호가 없으면 `revert로 원복`이고, 신호가 있으면 해당 신호를 모두 적는다. 조치를 적을 수 없는 신호가 하나라도 있으면 `원복 불가`, 모든 신호에 조치를 적을 수 있으면 `추가 조치 필요`다 (D3, D13).
- 줄 형식은 `되돌리기: 추가 조치 필요 (신호: <신호>, 조치: <조치>)`, `되돌리기: 원복 불가 (신호: <신호>, 조치 없음: <이유>)`, `영향 범위: <바뀐 것> (읽는 쪽: <읽거나 호출하는 쪽>)`이다. 영향 범위는 읽는 쪽 한 단계까지 적는다 (D4, D12).
- SKILL.md 신호 목록에는 일반 예시만 두고 이 repo 고유 예시(설치된 스킬 사본, `.ai` 산출물 형식 호환)를 적지 않는다 (D10).
- 3단계 승인 요약은 이슈마다 첫 화면의 두 줄을 그대로 보여 준다. [ADR 0011](./0011-git-pr-submission-and-approval-gate.md)의 승인 게이트와 [ADR 0026](./0026-acceptance-criteria-across-issue-spec-pr.md)의 첫 화면 결정에 항목을 더하는 것이라 두 ADR은 고치지 않는다.

### 신호 목록의 원본과 사본

- 신호 목록의 원본은 git-pr SKILL.md `리스크·주의사항` 항목이고, git-review SKILL.md `PR 본문 대조`에 사본을 둔다. git-review가 git-pr 설치 여부에 기대지 않기 때문이다. 두 목록 바로 다음에 원본·사본 관계와 "한쪽을 고치면 다른 쪽도 함께 고친다"는 행을 두고, git-review 러너가 두 목록이 글자 그대로 같은지 검사한다 ([ADR 0002](./0002-skill-independence-intentional-duplication.md)).
- issue-work SKILL.md `--create` 요약 제시의 `위임 가능 점검` `되돌리기` 기준에 신호 1~3번의 사본을 둔다. 넷째 신호는 옮기지 않는다. 사본 바로 다음에 git-pr이 원본이며 원본을 고치면 함께 고친다는 문구를 두고, issue-work 러너가 사본과 원본 1~3번이 같은 글자인지 검사한다 (#168, [ADR 0036](./0036-issue-create-delegation-criteria-and-agent-ready-label.md)).

### git-review 대조

- PR 모드에서 4단계가 `리스크·주의사항`의 두 줄을 뽑고, `PR 본문 대조`가 `리뷰어 확인 요청`, `되돌리기`, `영향 범위`, `완료의 정의 대조` 순서로 적는다. 새 두 부분은 `PR 본문 값`·`대조 결과`·`근거` 세 줄이고, 결과 값은 기존 `일치(MATCH)`·`불일치(MISMATCH)`·`확인 불가(N/A)`다 (D5, D18).
- 되돌리기는 diff에서 신호를 찾아 견준다. 신호가 있는데 `revert로 원복`이거나, 신호가 없는데 다른 값이거나, 적은 신호와 찾은 신호가 다르면 불일치다. `추가 조치 필요`와 `원복 불가` 가운데 무엇을 골랐는지는 대조하지 않는다 (D14).
- 영향 범위는 바뀐 것과 읽는 쪽 한 단계 가운데 PR 본문에 빠진 것이 있으면 불일치다. PR 본문이 더 넓게 적은 것은 불일치로 보지 않는다 (D6, D15).
- 두 줄이 PR 본문에 없으면 그 부분에, 네 부분이 모두 없거나 브랜치 모드면 섹션에 `해당 없음`을 적는다 (D18).
- 두 줄의 불일치는 리뷰 포인트로 올리지 않고 건수·상태·판정 산출에 넣지 않는다. 완료의 정의 대조의 원인 리뷰 포인트 규칙도 적용하지 않는다. diff의 결함 자체는 비즈니스·테크 리뷰의 기존 기준으로 다룬다 (D16, [ADR 0014](./0014-inverted-pyramid-and-verdict-derivation.md)).

### AC 없는 PR의 실행 증거 (git-pr)

- 대조 목록이 비어 첫 화면 `완료의 정의 대조`가 `없음`인 PR은 요약 줄을 `없음` 그대로 두고, 접기 안 `완료의 정의 대조 표` 자리에 `| 명령 | 결과 | 실행 커밋 |` 표를 둔다 (D17).
- git-pr은 테스트를 실행하지 않고 대화와 작업 기록에 이미 있는 실행 결과만 옮긴다 (D9).
- 실행 커밋이 2단계에서 고정한 기준 SHA와 다르면 버리지 않고 `(기준 SHA와 다름)`을 붙인다. 실행 커밋을 확인할 수 없는 기록도 옮기고 `미확인`을 적으며 SHA를 추정하지 않는다. 옮길 기록이 없으면 `실행 기록 없음` 한 줄을 둔다 (D11, D17).

## 근거

<details>
<summary>상세 펼치기</summary>

- PR 첫 화면은 목적·확인 요청·리스크·완료 정도를 보여 주었지만, 머지한 뒤 되돌릴 수 있는지와 어디까지 영향을 주는지는 리뷰어가 diff를 읽어야 알 수 있었다. git-review도 PR 본문의 리스크 서술을 diff와 견주지 않았다 (#152 배경).
- 두 줄을 `리스크·주의사항` 안에 둔 이유(D8, 2026-11-30 질문 단계 답): 머지 위험은 리스크·주의사항과 성격이 같고, 여섯째 항목으로 두면 ADR 0026의 첫 화면 구성과 기존 구조 검사를 함께 바꿔야 한다.
- git-pr이 테스트를 실행하지 않는 이유(D9, 2026-11-30 질문 단계 답): git-pr은 작성·제출 스킬이라 실행 승인과 시간이 늘고, `testing-principles-local.md` 층 표가 빈 repo에서는 실행할 러너를 정할 수 없다.
- 기준 SHA와 다른 기록과 실행 커밋을 확인할 수 없는 기록을 버리지 않는 이유(D11, D17): 문서만 고친 마지막 커밋 하나나 커밋 전에 테스트를 돌리는 흐름만으로 증거가 사라진다. 표시가 있으면 리뷰어가 차이를 보고 판단한다 (계획 감사 1차 F-1).
- 불일치를 산출에 넣지 않는 이유(D16): 두 줄은 작성자의 서술이라 불일치가 곧 결함은 아니다. 산출에 넣으면 서술 차이가 판정을 바꾼다. 결함은 기존 리뷰 기준이 다룬다.
- 영향 범위 대조를 빠진 것으로만 판정하는 이유(D15): 넓게 적은 것은 위험을 가리지 않는다.
- 문서 조항은 러너가 닫힌 목록(SKILL.md 행 전체를 기대 행 배열과 diff)과 배열에 기대지 않는 의미 앵커(값 3종, 신호 4개, 사본 일치, 템플릿 형식)로 함께 검사한다. 문장이 결정과 같은 뜻인지는 교차 감사가 본다.
- 2026-12-03 #156에서 일부 변경: `리스크·주의사항` 첫 두 줄 다음 셋째 줄에 `배포 후 확인`을 두어 이슈 본문 `## 배포 후 확인` 항목을 옮기고, 다른 위험은 넷째 줄부터 적게 했다. 여섯째 항목을 두지 않은 이유는 이 ADR의 D8과 같다. 3단계 승인 요약은 두 줄 그대로이고, git-review 대조는 `되돌리기:`·`영향 범위:` 줄을 이름으로 찾으므로 바뀌지 않는다. 상세는 [ADR 0034](./0034-ac-judgment-timing-and-post-deploy-check.md).
- 2026-12-13 #168에서 일부 변경: issue-work `--create`가 위임 가능 기준의 `되돌리기`를 판정하려고 신호 1~3번을 쓰게 되어, 신호 목록의 사본이 git-review와 issue-work 두 곳이 되었다. issue-work는 git-pr 설치 여부에 기대지 않고 설치본은 다른 스킬 파일을 읽지 못하므로 사본을 둔다([ADR 0002](./0002-skill-independence-intentional-duplication.md)). 쓰지 않는 넷째 신호는 동기화할 곳만 늘려 옮기지 않았다. 상세는 [ADR 0036](./0036-issue-create-delegation-criteria-and-agent-ready-label.md).
- 계획 감사는 Google 모델로 2회 받았다. 발견 7건 가운데 4건을 보정했고, 다중 이슈 PR의 기록 형식(F-4)과 불일치·확인 불가 동시 성립(F-7)은 원장 [K-0063](../../70_ledger/active/K-0063-review-merge-risk-multi-issue-format-absent.md)·[K-0064](../../70_ledger/active/K-0064-review-mismatch-na-precedence-absent.md)로 수용했다. 2차에서 적합(PASS)이었다.

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- **기각**:
  - 첫 화면 여섯째 항목으로 따로 두기(D8): 첫 화면 5항목 구조와 ADR 0026, 기존 구조 검사를 함께 바꿔야 한다.
  - 층 표의 러너를 git-pr이 기준 SHA에서 실행하기(D9): 실행 승인과 시간이 늘고 층 표가 빈 repo에서는 러너를 정할 수 없다.
  - 스킬 문서 repo의 예시를 SKILL.md에 덧붙이기(D10): SKILL.md는 다른 repo에도 설치되고, 적으면 이 repo의 스킬 변경 PR이 대부분 `추가 조치 필요`라는 해석이 고정된다.
  - 기준 SHA와 같은 실행 기록만 인정하기(D11), 실행 커밋을 확인할 수 없는 기록 버리기(D17): 증거 대부분이 사라진다.
  - 신호마다 값을 따로 적기(D13): 한 줄 값으로 머지 위험을 한눈에 보이게 하는 목적과 맞지 않는다.
  - PR 본문이 더 넓게 적은 것도 불일치로 보기(D15): 넓게 적은 것은 위험을 가리지 않는다.
  - 첫 화면 요약 줄에 실행 기록 건수 적기(D17): git-review의 완료의 정의 요약 줄 대조 규칙까지 바꿔야 한다.
  - git-pr이 감사 리포트의 `감사 대상 커밋`과 기준 SHA를 견주기: issue-work `### 마무리`의 들어가기 전 판별이 마지막 감사 뒤 변경을 본다. #183에서 이 비교를 넣었다. 마무리에 들어간 뒤나 리뷰를 반영한 뒤의 변경은 들어가기 전 판별이 보지 못하기 때문이다 ([ADR 0026](./0026-acceptance-criteria-across-issue-spec-pr.md)).
- **보류**:
  - git-qa가 `원복 불가`를 배포 전 확인 항목으로 받기, git-review-context 산출물에 두 줄 넣기, 머지 위험 등급 헬퍼, issue-work spec·plan에 원복이 어려운 결정 표시: 두 줄을 써 본 뒤 정한다.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #152 git-pr·git-review: PR 본문에 되돌리기·영향 범위를 적어 리뷰에서 대조하고, 완료의 정의(AC)가 없는 PR에는 실행 증거를 적는다](https://github.com/scroogy-dev/scroogy-agent-skills/issues/152)
- 규칙 본문: [`git-pr/SKILL.md`](../../../git-pr/SKILL.md), [`git-pr/templates/pr-body-template.md`](../../../git-pr/templates/pr-body-template.md), [`git-review/SKILL.md`](../../../git-review/SKILL.md), [`git-review/templates/review-result-template.md`](../../../git-review/templates/review-result-template.md)
- 검사: [`git-pr/tests/run-tests.sh`](../../../git-pr/tests/run-tests.sh), [`git-review/tests/run-tests.sh`](../../../git-review/tests/run-tests.sh)
- 명세: [PR 제출(git-pr) 요건](../../40_domain/specs/git-pr-submission.md), [리뷰(git-review) 결과 산출 요건](../../40_domain/specs/git-review-output.md)
- 일부 변경: [Issue #156](https://github.com/scroogy-dev/scroogy-agent-skills/issues/156), [ADR 0034](./0034-ac-judgment-timing-and-post-deploy-check.md), [Issue #168](https://github.com/scroogy-dev/scroogy-agent-skills/issues/168), [ADR 0036](./0036-issue-create-delegation-criteria-and-agent-ready-label.md)
- 관련 결정: [ADR 0002 스킬 독립성과 의도적 복제](./0002-skill-independence-intentional-duplication.md), [ADR 0011 git-pr 제출과 승인 게이트](./0011-git-pr-submission-and-approval-gate.md), [ADR 0014 역피라미드와 판정 산출](./0014-inverted-pyramid-and-verdict-derivation.md), [ADR 0026 완료의 정의를 이슈·spec·PR로 잇기](./0026-acceptance-criteria-across-issue-spec-pr.md)

</details>
