# Issue #161 스펙 git-pr·git-pr-feedback: 정규화하지 못한 원격 URL 원문을 출력하지 않고 git-pr도 push 전에 push URL을 대조한다

## 목표 (Goal)

git-pr·git-pr-feedback의 push 전 가드가 자격 증명이 든 URL 원문을 출력하지 않고, git-pr도 push URL을 승인한 대상 저장소와 대조한 뒤에만 push한다.

---

## 요구사항 (Requirements)

### 포함

- R1: `verify-submit.sh`·`verify-push.sh`는 정규화하지 못한 URL의 원문 대신 어느 URL이 정규화되지 않았는지와 기대 형식만 적는다. (함께 해소: K-0033)
- R2: 두 헬퍼의 알 수 없는 인자 오류는 인자가 옵션 이름 형식일 때만 그 이름을 적는다. (함께 해소: K-0033)
- R3: git-pr은 push URL이 정확히 1개이고 그 정규화 결과가 승인한 대상 저장소와 같을 때만 push한다. (함께 해소: K-0012)

### 제외

- 원장 해소 기재 push의 `--force-with-lease`: 보류(원격 head 고정은 push 대상 검증과 다른 문제다. 이슈 완료 시 원장 등재 질의에서 다룬다)
- 승인한 제목·본문 파일의 내용 재검증(K-0003): 보류(다른 승인 절차라 이 묶음과 원인이 다르다)
- issue-work 원장 해소 기재의 PR 조회 head 저장소 대조(K-0013): 보류(issue-work 절차라 이 묶음과 원인이 다르다)
- URL 정규화 함수의 규칙 변경: 불필요(정규화에 성공하면 이미 사용자 정보를 지운 표기만 낸다)

---

## 완료의 정의 (Definition of Done)

- [ ] AC1: 자격 증명이 든 URL이 정규화에 실패해도 `verify-submit.sh`·`verify-push.sh`의 표준 출력과 표준 오류에 그 자격 증명이 나오지 않는다. (R1)
- [ ] AC2: 정규화에 실패한 위반 행은 실패한 URL의 종류(fetch URL, push URL, `--normalize` 입력)와 기대 형식을 적는다. (R1)
- [ ] AC3: 두 헬퍼에 자격 증명이 든 URL을 알 수 없는 인자로 주면 종료 코드 2로 끝나고 출력에 그 자격 증명이 나오지 않는다. (R2)
- [ ] AC4: git-pr의 push 전 확인은 push URL이 2개 이상이거나 하나라도 승인한 대상 저장소와 다르면 push하지 않고 위반으로 끝난다. (R3)
- [ ] AC5: push URL이 1개이고 승인한 대상 저장소와 같으면 git-pr의 push 전 확인이 통과하고 기존 push 흐름이 그대로 진행된다. (R3)

---

## 결정 사항 (Decisions)

- D1 push URL 대조 규칙: 계약 `github-integration.md`와 git-pr-feedback `verify-push.sh`가 이미 지키는 규칙(push URL이 정확히 1개, 정규화 결과가 대상 저장소와 일치)을 그대로 따른다.
- D2 헬퍼 비공유: 헬퍼는 공유하지 않고 각 스킬에 둔다(스킬 독립성). URL 정규화 함수와 그 사본(`git-review/scripts/resolve-target.sh` 포함)은 바꾸지 않는다.
- D3 출력 형식: 위반 행과 인자 오류의 형식은 `git-review/scripts/resolve-target.sh`가 이슈 #142에서 고친 방식(틀린 입력의 종류와 기대 형식만 적음)을 따른다. 기대 형식은 `https://호스트/소유자/저장소, ssh://…, git@호스트:소유자/저장소`이고, 옵션 이름 형식은 `--` 뒤에 영소문자와 `-`만 오는 인자(`^--[a-z][a-z-]*$`)다. 그 밖의 알 수 없는 인자는 몇 번째 인자인지만 적는다.
- D4 적용 경로: push URL 대조는 git-pr이 push하는 두 경로(PR 생성 전 push, 원장 해소 기재 push)에 모두 적용한다.
- D5 함께 해소: 함께 해소할 원장 항목은 K-0033·K-0012이다. K-0012의 `--force-with-lease` 부분은 제외의 보류로 넘긴다.
- D6 대조 위치: git-pr의 push URL 대조는 `verify-submit.sh`의 새 모드로 두고 push 전에 실행한다. 기존 `--remote` 원격 head 대조 모드에 합치지 않는다 (2026-12-06 질문 단계 답).
- D7 fetch URL 함께 대조: 새 모드는 fetch URL과 push URL을 모두 승인한 대상 저장소와 대조하고, git-pr 4단계와 원장 해소 기재 push의 `--normalize "$(git remote get-url …)"` 확인을 대신한다. `--normalize` 모드는 1단계의 같은 저장소 판정에서 계속 쓴다 (2026-12-06 질문 단계 답).
- D8 원문 제거 범위: D3의 "위반 행과 인자 오류"는 정규화 실패 위반 행과 알 수 없는 인자 오류만 가리킨다. SHA 형식 오류 행(`--expect`·`--head-oid`·`--approved-sha` 값)과 원격 조회 실패 행(`--remote` 값)은 그대로 둔다. 두 값은 SKILL.md가 승인한 SHA와 원격 이름으로 채우는 자리이고 호출 명령줄에 이미 있어 새로 드러내는 정보가 없다 (2026-12-07 Task 0 답).
- D9 원장 K-0077·K-0078: 함께 해소로 넣지 않는다. 새 모드는 `verify-push.sh`처럼 필수 인자(빈 값 포함)와 `git` 부재를 종료 코드 2로 거르고 `verify-push.sh` 테스트는 `GIT_ALLOW_PROTOCOL=file`을 붙여 두 항목의 원인이 함께 막히지만, 종결 여부는 git-pr 문서 동기화 점검의 원장 대조에서 정한다 (2026-12-07 Task 0 답).

<details>
<summary>버린 대안과 이유</summary>

| 결정 | 버린 대안 | 버린 이유 |
|------|-----------|-----------|
| D6 | 기존 `--remote` 모드에 push URL 대조를 합친다 | `--remote`는 git-pr 4단계에서 `git push` 뒤에 원격 head를 보는 모드라, 합치면 push URL 대조가 push 뒤로 밀려 승인하지 않은 저장소로의 push를 막지 못한다 |
| D7 | 새 모드는 push URL만 보고 fetch URL은 `--normalize` 출력을 눈으로 비교한다 | 계약이 fetch·push URL 모두 일치를 요구하고, 한 번의 종료 코드 판정이 `verify-push.sh` 1·2번 검사와 같은 구조가 된다 |

</details>

---

## 변경 이력

| 시점 | 바뀐 것 | 분류 | 계기 |
|------|---------|------|------|
| 2026-12-07 | D8·D9 추가 | 구체화 (AC·요구사항 변경 없음) | Task 0 구현 시작 게이트 질의 답 |

---

## 연관 문서

| 문서 | 역할 |
|------|------|
| `.ai/70_ledger/active/K-0033-git-pr-helpers-error-url-raw.md` | 함께 해소 대상. 정규화 실패 URL·인자 원문 출력 위치와 고칠 방향 |
| `.ai/70_ledger/active/K-0012-git-pr-push-url-unverified.md` | 함께 해소 대상. git-pr이 fetch URL만 대조하는 결함(`--force-with-lease` 부분은 제외의 보류) |
| `.ai/30_contract/github-integration.md` | 확인한 사실: push 전에 `git remote get-url --push --all`로 push URL이 정확히 1개이고 fetch·push URL 모두 대상 저장소와 일치할 때만 push하고, 표시할 때는 userinfo를 제거한다(19행) |
| `.ai/40_domain/specs/git-pr-submission.md` | git-pr 제출 절차 명세. push 전 대조 절차가 바뀌면 함께 갱신할 대상 |
| `.ai/40_domain/specs/git-pr-feedback.md` | git-pr-feedback push 방어 명세 |
| `.ai/40_domain/policies/local/external-action-approval-gate.md` | push 승인 게이트, 승인 값 재대조, 자격증명 처리 정책 |
| `.ai/50_adr/active/0001-skill-deterministic-helper-test-convention.md` | 헬퍼 테스트를 `<skill>/tests/`에 두는 규칙 |
| `.ai/60_codebase/git-pr/submit-call-flow.md`, `.ai/60_codebase/git-pr-feedback/respond-call-flow.md` | 두 스킬의 호출 흐름 색인. 헬퍼 모드가 늘면 갱신할 대상 |
| `git-pr/SKILL.md` 4단계 | 확인한 사실: push 전 대상 저장소 재확인이 `"$verify" --normalize "$(git remote get-url '<승인한 원격>')"`로 fetch URL만 정규화하고, `--remote` 모드는 `git push` 뒤에 원격 head를 대조한다. 원장 해소 기재 push도 같은 절차를 따른다 |
| `git-pr/scripts/verify-submit.sh` | 확인한 사실: 정규화 실패 위반 행(88행)과 알 수 없는 인자 오류(79행)가 입력 원문을 적는다 |
| `git-pr-feedback/scripts/verify-push.sh` | 확인한 사실: push URL이 정확히 1개이고 정규화 결과가 head 저장소와 같은지 이미 대조한다(137~156행). 정규화 실패 위반 행(93·131·149행)과 알 수 없는 인자 오류(84행)가 입력 원문을 적는다 |
| `git-review/scripts/resolve-target.sh` | 확인한 사실: 이슈 #142에서 고친 형식. 사유에 입력 원문을 넣지 않고 어느 입력이 틀렸는지와 기대 형식만 적으며, 알 수 없는 인자는 `^--[a-z][a-z-]*$` 형식일 때만 이름을 적는다(79·80·87행) |
