# Issue #161 계획 감사 리포트 git-pr·git-pr-feedback: 정규화하지 못한 원격 URL 원문을 출력하지 않고 git-pr도 push 전에 push URL을 대조한다

> 감사 일시: 2026-12-07  
> 감사 모델: Google, Gemini 4 Neon (gemini-4-neon-high)  
> 감사 effort: High  
> 감사 회차: 3차 (이전 리포트: `issue-0161-plan-audit-report-2.md`)  
> 감사 대상 브랜치: issue-0161  
> 감사 대상 커밋: db799f4ffc8a0c53e188f34f9d322d5154f36067  
> 스펙 출처: .ai/90_issues/archive/issue-0161/issue-0161-spec.md (대조 기준: https://github.com/scroogy-dev/scroogy-agent-skills/issues/161)

---

## 종합 의견

🟢 적합(PASS)

<details>
<summary>종합 의견 펼치기</summary>

회차 2에서 더한 spec D8·D9와 plan `설계 결정`(실패 전파 `&&` 체인·블록 실행 검사 방식)·`테스트 계획`(AC4·AC5 블록 실행 및 `&&` 조항 검사)·Task 5·6은 이슈 본문 범위와 AC에 정합하며 추적성(`--trace`)과 AC 대조(`--ac`) 위반도 0건이다. Task 0에서 반영된 spec D9와 Task 1·3·6 보강으로 K-0077·K-0078의 원인이 계획·구현 수준에서 해소되어 두 항목은 기등재 참조에 원장 갱신 권고로 남겼다. 신규 발견이 없으므로 summary에 3차 계획 감사 결과를 반영하고 Task 5·6 구현으로 진행할 수 있다.

</details>

## 요약

- 1단계 적합성: 🟢 충족(PASS) · 충족(PASS) 12건 / 미충족(FAIL) 0건 / 부분 충족(PARTIAL) 0건 / 판정 불가(N/A) 1건
- 2단계 위험도: 🟢 통과(PASS) · 높음(HIGH) 0건 / 중간(MEDIUM) 0건 / 낮음(LOW) 0건 / 정보(INFO) 0건
- 기등재 참조: 3건 (원장 기등재와 일치, 위험도·카테고리 집계에 포함하지 않음)
- 이전 발견: 닫힘 3건 / 잔여 1건 (완료 기준 닫힘 6건 / 잔여 1건 · 잔여: F-3 일부(K-0077 이관, spec D9·Task 3·6 반영))

| 카테고리 | 건수 |
|----------|------|
| 기능 | 0 |
| 아키텍처 | 0 |
| 버그 | 0 |
| 보안 | 0 |
| 코드품질 | 0 |
| 성능 | 0 |
| 테스트 | 0 |

---

## 1단계: 적합성 검증 (Compliance Check)

### 요구사항 대조

| # | 이슈 본문 요구 항목 | 판정 | spec 근거 |
|---|---------------------|------|-----------|
| 1 | [포함] `verify-submit.sh`·`verify-push.sh`는 정규화하지 못한 URL의 원문 대신 어느 URL이 정규화되지 않았는지와 기대 형식만 적는다. | 🟢 충족(PASS) | spec 포함 `R1`에 동일 문장으로 기재 (함께 해소: K-0033) |
| 2 | [포함] 두 헬퍼의 알 수 없는 인자 오류는 인자가 옵션 이름 형식일 때만 그 이름을 적는다. | 🟢 충족(PASS) | spec 포함 `R2`에 동일 문장으로 기재 (함께 해소: K-0033) |
| 3 | [포함] git-pr은 push URL이 정확히 1개이고 그 정규화 결과가 승인한 대상 저장소와 같을 때만 push한다. | 🟢 충족(PASS) | spec 포함 `R3`에 동일 문장으로 기재 (함께 해소: K-0012) |
| 4 | [제외] 원장 해소 기재 push의 `--force-with-lease`: 보류(원격 head 고정은 push 대상 검증과 다른 문제다. 이슈 완료 시 원장 등재 질의에서 다룬다) | 🟢 충족(PASS) | spec 제외 목록 1번 항목으로 유지 |
| 5 | [제외] 승인한 제목·본문 파일의 내용 재검증(K-0003): 보류(다른 승인 절차라 이 묶음과 원인이 다르다) | 🟢 충족(PASS) | spec 제외 목록 2번 항목으로 유지 |
| 6 | [제외] issue-work 원장 해소 기재의 PR 조회 head 저장소 대조(K-0013): 보류(issue-work 절차라 이 묶음과 원인이 다르다) | 🟢 충족(PASS) | spec 제외 목록 3번 항목으로 유지 |
| 7 | [제외] URL 정규화 함수의 규칙 변경: 불필요(정규화에 성공하면 이미 사용자 정보를 지운 표기만 낸다) | 🟢 충족(PASS) | spec 제외 목록 4번 항목으로 유지 |
| 8 | [검토 필요] git-pr의 push URL 대조를 `verify-submit.sh`의 새 모드로 둘지, 기존 원격 head 대조 모드(`--remote`)에 합칠지. | ⚪ 판정 불가(N/A) | 이슈 본문이 결정을 열어 둔 항목 (spec `D6`에서 2026-12-06 질문 단계 답으로 새 모드 확정) |

### 완료의 정의(DoD) 대조

| AC | 완료의 정의 항목 | 판정 | 근거 |
|----|------------------|------|------|
| AC1 | 자격 증명이 든 URL이 정규화에 실패해도 `verify-submit.sh`·`verify-push.sh`의 표준 출력과 표준 오류에 그 자격 증명이 나오지 않는다. | 🟢 충족(PASS) | `(R1)` 표기, `R1`이 spec 포함 목록에 존재 (`check-plan.sh --trace` 위반 0건) |
| AC2 | 정규화에 실패한 위반 행은 실패한 URL의 종류(fetch URL, push URL, `--normalize` 입력)와 기대 형식을 적는다. | 🟢 충족(PASS) | `(R1)` 표기, `R1`이 spec 포함 목록에 존재 (`check-plan.sh --trace` 위반 0건) |
| AC3 | 두 헬퍼에 자격 증명이 든 URL을 알 수 없는 인자로 주면 종료 코드 2로 끝나고 출력에 그 자격 증명이 나오지 않는다. | 🟢 충족(PASS) | `(R2)` 표기, `R2`가 spec 포함 목록에 존재 (`check-plan.sh --trace` 위반 0건) |
| AC4 | git-pr의 push 전 확인은 push URL이 2개 이상이거나 하나라도 승인한 대상 저장소와 다르면 push하지 않고 위반으로 끝난다. | 🟢 충족(PASS) | `(R3)` 표기, `R3`이 spec 포함 목록에 존재 (`check-plan.sh --trace` 위반 0건) |
| AC5 | push URL이 1개이고 승인한 대상 저장소와 같으면 git-pr의 push 전 확인이 통과하고 기존 push 흐름이 그대로 진행된다. | 🟢 충족(PASS) | `(R3)` 표기, `R3`이 spec 포함 목록에 존재 (`check-plan.sh --trace` 위반 0건) |

### 경계 검증

- **스펙 요구사항의 제외 목록 침범 여부**: 없음 (`--force-with-lease`, K-0003, K-0013, URL 정규화 함수 규칙 변경 모두 제외 유지).
- **스펙에 없는 추가 구현 여부**: 없음. 회차 2에서 더한 Task 5(`R3`)는 4단계 생성 전 확인 블록이 실패 시 push를 중단하도록 `&&` 체인으로 잇고 실행 검사로 검증하는 AC4·D4 충족 보정이며, Task 6(`R3`)은 spec D9(`git` 부재 종료 코드 2)의 회귀 테스트만 추가하고 헬퍼 코드를 바꾸지 않는다. spec D8·D9도 기존 요구사항·AC의 구체화 범위 안에 있으며 `## 변경 이력`에 분류와 계기가 적혀 있다.

### 도메인/계약 정합성

- `.ai/30_contract/github-integration.md` (19행): push 전 `git remote get-url --push --all`로 push URL 1개와 fetch·push URL 일치를 확인하고 표시할 때 userinfo를 제거한다는 계약과 일치한다.
- `.ai/40_domain/policies/local/external-action-approval-gate.md`: 승인 값 불변 보관·실행 직전 재대조·불일치 시 중단·자격증명 비노출 정책과 일치한다. Task 5의 `&&` 체인은 블록 단위 실행에서도 불일치 시 push 중단을 보장한다.
- `.ai/40_domain/specs/git-pr-submission.md`, `.ai/40_domain/specs/git-pr-feedback.md`: Task N 마무리에서 변경 사항 반영을 계획했다.
- `.ai/50_adr/active/0001-skill-deterministic-helper-test-convention.md`, `0002-skill-independence-intentional-duplication.md`, `0031-issue-work-loop-and-one-sentence-requirements.md`: 헬퍼 비공유(D2), `<skill>/tests/run-tests.sh` 배치, 테스트 먼저 구조 및 기존 기대값 유지(`want_kinds` 불변 + `&&` 단언 추가)와 일치한다.

---

## 2단계: 비판적 검증 (Critical Review)

<details>
<summary>검증 실행 기록 펼치기</summary>

- **벤더 교차 확인**: 계획 모델 `Anthropic, Claude Opus 5.5 (claude-opus-5-5)` / 감사 모델 `Google, Gemini 4 Neon (gemini-4-neon-high)` (벤더 상이 확인).
- **summary `이슈 본문 갱신` 줄**: `대상 아님` (이슈 본문 AC와 spec AC 완전 일치).
- **추적성 (`check-plan.sh --trace`)**: 종료 코드 0, 출력 0행 (위반 없음).
- **AC 대조 (`check-plan.sh --ac`)**: GitHub 이슈 #161 본문 조회 성공, 종료 코드 0, 출력 0행 (번호·문장·묶음 완전 일치).
- **발견 번호 계승 (`next-finding-number.sh`)**: `issue-0161-plan-audit-report*.md` 기준 다음 번호 `5` 확인 (신규 발견 0건으로 미사용).
- **이슈 본문 `## 배포 후 확인`**: `없음`. spec AC 5건과 `테스트 계획` 12개 줄 모두 로컬 임시 저장소·가짜 헬퍼 블록 실행·문서 구조 검사로 머지 전에 판정 가능.
- **회차 2 추가분 점검**:
  - `설계 결정`의 `&&` 체인(주석 뒤 연결 포함)과 `git push -u` 제거 시 체인 유지가 Bash 문법상 성립함을 확인.
  - Task 5의 4단계 조항 검사는 기존 5줄 종류·순서 기대값을 유지하고 `&&` 단언만 추가해 변경 통제 완화에 해당하지 않음을 확인.
  - Task 6의 빈 `PATH` + `"$BASH" "$SUBMIT"` 호출은 `verify-submit.sh`가 `command -v git` 직전까지 셸 내장 명령만 써서 성립하며, `command -v git` 삭제 시 종료 코드 1(`원격을 찾을 수 없습니다`)로 실패하는 재현 경로가 정확함을 확인.

</details>

### 발견 사항

신규 발견 없음

### 상세 분석

해당 없음

### 기등재 참조 항목

<details>
<summary>기등재 참조 표 펼치기</summary>

| 원장 항목 | 상태 | 대조한 발견 내용 | 재검토 조건 충족 | 처리 |
|-----------|------|------------------|------------------|------|
| K-0056 | 수용 | `.ai/10_rules/testing-principles-local.md`의 `## 테스트 층` 표와 `## 실행 셸`이 비어 있어 plan `테스트 계획`의 `단위` 층과 `bash` 실행 셸을 local 표에서 대조할 수 없음 | 미충족 (이번 이슈는 해당 파일을 고치지 않으며 Task마다 `단위` 층과 `bash` 러너 호출이 일관되게 명시됨) | 참조만 |
| K-0077 | 수용 | `verify-submit.sh` 원격 URL 대조 모드의 필수 인자·빈 값·`git` 확인이 계획에 명시되지 않음 (1차 F-3 원장 이관) | 해당 없음 (원인이 사라짐: Task 0에서 spec D9·plan Task 3 `테스트 먼저`·`구현`과 회차 2 Task 6에 `--remote` 누락·빈 값·`git` 부재 종료 코드 2와 회귀 테스트가 명시됨) | 원장 갱신 권고 (spec D9에 따라 git-pr 문서 동기화 점검의 원장 대조에서 종결 검토) |
| K-0078 | 수용 | Task 1 `verify-push.sh` 자격 증명 비노출 테스트에 `GIT_ALLOW_PROTOCOL=file` 네트워크 차단 전제가 명시되지 않음 (1차 F-4 원장 이관) | 해당 없음 (원인이 사라짐: Task 0에서 spec D9와 plan Task 1 `테스트 먼저`에 `GIT_ALLOW_PROTOCOL=file` 적용 조건이 명시됨) | 원장 갱신 권고 (spec D9에 따라 git-pr 문서 동기화 점검의 원장 대조에서 종결 검토) |

</details>

### 이전 발견 추적

<details>
<summary>이전 발견 추적 표 펼치기</summary>

| 이전 발견 | 완료 기준 항목 | 판정 (닫힘/잔여) | 근거 |
|-----------|----------------|------------------|------|
| F-1 | `issue-0161-plan.md` Task 4 `테스트 먼저`가 `git-pr/SKILL.md` 4단계 첫 bash 코드 블록의 `verify='...'` 줄을 포함한 실제 줄 구조와 일치한다 | 닫힘 | `issue-0161-plan.md` Task 4(182행)에 `verify='<skill 디렉토리>/scripts/verify-submit.sh'`를 첫 줄로 포함한 5줄 순서 유지 (Task 5에서도 기대값 유지) |
| F-1 | `issue-0161-plan.md` `테스트 계획` AC5 2번째 행도 같은 기준을 반영한다 | 닫힘 | `issue-0161-plan.md` `테스트 계획` AC5 조항 검사 행(72행)에 `verify=` 헬퍼 경로 설정을 포함한 5줄 순서와 그 밖의 명령 줄 0건, 줄 끝 `&&` 기준 반영 |
| F-2 | `issue-0161-plan.md`의 `설계 결정` 또는 Task 1·2·3 구현 항목에 `verify-push.sh`·`verify-submit.sh`의 `usage()` 줄 범위 고정 해소 지시가 포함된다 | 닫힘 | `설계 결정`(38행)과 Task 1(139행)·Task 2(156행) 구현 3번 항목에 `awk` 방식 `usage()` 출력 범위 유지 |
| F-2 | Task 1·3 중 해당 테스트 또는 통과 확인이 머리 주석 추가 후 `--help` 출력이 잘리지 않음을 확인할 수 있게 적힌다 | 닫힘 | Task 1(133행)·Task 2(151행)·Task 3(167행)에 `--help` 마지막 행(종료 코드 설명) 출력 검증 케이스 유지 |
| F-3 | `issue-0161-plan.md` `설계 결정`에 `--repo` 지정 시 `--remote` 필수(누락·빈 값 종료 코드 2)와 `git` 존재 확인이 명시된다 | 잔여 | spec D9(46행)·plan Task 3 구현 1번(170행)·Task 6(211행)에는 반영됐으나 `설계 결정` 본문에는 미기재 (원장 K-0077 이관 상태, spec D9에 따라 git-pr 원장 대조에서 종결 검토) |
| F-3 | Task 3 `테스트 먼저`에 `--repo` 단독 호출(`--remote` 누락) 사용오류(종료 코드 2) 케이스가 포함된다 | 닫힘 | Task 0 보강으로 `issue-0161-plan.md` Task 3 `테스트 먼저`(167행)에 `--repo`만 주고 `--remote`를 빠뜨린 사용오류(종료 코드 2) 및 빈 `--repo` 케이스가 추가됨 |
| F-4 | `issue-0161-plan.md` Task 1 `테스트 먼저`에 `GIT_ALLOW_PROTOCOL=file` 적용 조건이 명시된다 | 닫힘 | Task 0 보강으로 `issue-0161-plan.md` Task 1 `테스트 먼저`(134행)에 `GIT_ALLOW_PROTOCOL=file` 적용 조건이 추가됨 |

</details>
