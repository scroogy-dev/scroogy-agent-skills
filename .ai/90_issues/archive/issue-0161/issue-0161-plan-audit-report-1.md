# Issue #161 계획 감사 리포트 git-pr·git-pr-feedback: 정규화하지 못한 원격 URL 원문을 출력하지 않고 git-pr도 push 전에 push URL을 대조한다

> 감사 일시: 2026-12-06  
> 감사 모델: Google, Gemini 4 Neon (gemini-4-neon-high)  
> 감사 effort: High  
> 감사 회차: 1차 (이전 리포트: 없음)  
> 감사 대상 브랜치: issue-0161  
> 감사 대상 커밋: 9211d7d3e610ca6d38fa018cd3a4d6aee66669c7  
> 스펙 출처: .ai/90_issues/archive/issue-0161/issue-0161-spec.md (대조 기준: https://github.com/scroogy-dev/scroogy-agent-skills/issues/161)

---

## 종합 의견

🟡 조건부 적합(CONDITIONAL)

<details>
<summary>종합 의견 펼치기</summary>

이슈 #161의 범위·AC·결정 사항은 spec·plan에 빠짐없이 옮겨졌고 추적성(`--trace`)과 AC 대조(`--ac`) 위반도 0건이다. 다만 Task 4 코드 블록 줄 수 기준의 불일치(F-1)와 두 헬퍼 `usage()` 고정 줄 범위 잘림(F-2)은 구현·테스트 단계에서 바로 걸리는 중간(MEDIUM) 결함이다. `--response` 게이트에서 F-1·F-2의 plan 보정 여부와 F-3·F-4의 이관·반영을 결정한 뒤 구현으로 넘어간다.

</details>

## 요약

- 1단계 적합성: 🟢 충족(PASS) · 충족(PASS) 12건 / 미충족(FAIL) 0건 / 부분 충족(PARTIAL) 0건 / 판정 불가(N/A) 1건
- 2단계 위험도: 🟡 주의(WARN) · 높음(HIGH) 0건 / 중간(MEDIUM) 2건 / 낮음(LOW) 2건 / 정보(INFO) 0건
- 기등재 참조: 1건 (원장 기등재와 일치, 위험도·카테고리 집계에 포함하지 않음)
- 이전 발견: 해당 없음

| 카테고리 | 건수 |
|----------|------|
| 기능 | 0 |
| 아키텍처 | 0 |
| 버그 | 중간(MEDIUM) 1 · 낮음(LOW) 1 |
| 보안 | 0 |
| 코드품질 | 0 |
| 성능 | 0 |
| 테스트 | 중간(MEDIUM) 1 · 낮음(LOW) 1 |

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

- **스펙 요구사항의 제외 목록 침범 여부**: 없음 (`--force-with-lease`, K-0003, K-0013, `normalize()` 함수 변경 모두 제외 유지).
- **스펙에 없는 추가 구현 여부**: 없음 (일반 Task 1~4는 모두 `R1`~`R3`에 결속되며, `D7`의 fetch URL 함께 대조와 `설계 결정`의 3단계 "일치" 시 새 모드 실행은 기존 `git-pr` 4단계 절차와 `github-integration.md` 계약을 유지하는 범위다).

### 도메인/계약 정합성

- `.ai/30_contract/github-integration.md` (19행): push 전 `git remote get-url --push --all`로 push URL 1개와 fetch·push URL 일치를 확인하고 표시할 때 userinfo를 제거한다는 계약과 일치한다.
- `.ai/40_domain/policies/local/external-action-approval-gate.md`: 승인 값 불변 보관·실행 직전 재대조·자격증명 비노출 정책과 일치한다.
- `.ai/40_domain/specs/git-pr-submission.md`, `.ai/40_domain/specs/git-pr-feedback.md`: Task N 마무리에서 변경 사항 반영을 계획했다.
- `.ai/50_adr/active/0001-skill-deterministic-helper-test-convention.md`, `0002-skill-independence-intentional-duplication.md`: 헬퍼 비공유(D2)와 `<skill>/tests/run-tests.sh` 배치 규칙과 일치한다.

---

## 2단계: 비판적 검증 (Critical Review)

<details>
<summary>검증 실행 기록 펼치기</summary>

- **벤더 교차 확인**: 계획 모델 `Anthropic, Claude Opus 5.5 (claude-opus-5-5)` / 감사 모델 `Google, Gemini 4 Neon (gemini-4-neon-high)` (벤더 상이 확인).
- **summary `이슈 본문 갱신` 줄**: 비어 있음 (6단계 전 정상 상태).
- **추적성 (`check-plan.sh --trace`)**: 종료 코드 0, 출력 0행 (위반 없음).
- **AC 대조 (`check-plan.sh --ac`)**: GitHub 이슈 #161 본문 조회 성공, 종료 코드 0, 출력 0행 (번호·문장·묶음 완전 일치).

</details>

### 발견 사항

| # | 위험도 | 영향 | 발생확률 | 카테고리 | 계보 | 설명 | 관련 파일 |
|---|--------|------|----------|----------|------|------|-----------|
| F-1 | 🟡 중간(MEDIUM) | 기능 저하 | 통상 사용 | 테스트 | 신규 | Task 4 조항 검사의 코드 블록 줄 수 기준이 `verify=` 경로 설정 줄을 누락함 | `.ai/90_issues/archive/issue-0161/issue-0161-plan.md`, `git-pr/SKILL.md` |
| F-2 | 🟡 중간(MEDIUM) | 기능 저하 | 통상 사용 | 버그 | 신규 | 두 헬퍼 `usage()`가 `sed -n '3,26p'`로 고정돼 머리 주석 추가 시 사용법이 잘림 | `.ai/90_issues/archive/issue-0161/issue-0161-plan.md`, `git-pr/scripts/verify-submit.sh`, `git-pr-feedback/scripts/verify-push.sh` |
| F-3 | 🟢 낮음(LOW) | 기능 저하 | 특수 조건·엣지 | 버그 | 신규 | `verify-submit.sh` 새 모드의 `--remote` 누락·빈 값 처리와 `command -v git` 확인 위치 미명시 | `.ai/90_issues/archive/issue-0161/issue-0161-plan.md`, `git-pr/scripts/verify-submit.sh` |
| F-4 | 🟢 낮음(LOW) | 기능 저하 | 특수 조건·엣지 | 테스트 | 신규 | Task 1 `verify-push.sh` URL 자격 증명 테스트에 `GIT_ALLOW_PROTOCOL=file` 전제 미기재 | `.ai/90_issues/archive/issue-0161/issue-0161-plan.md`, `git-pr-feedback/tests/run-tests.sh` |

### 상세 분석

#### F-1: Task 4 조항 검사의 코드 블록 줄 수 기준이 `verify=` 경로 설정 줄을 누락함

- **위험도**: 🟡 중간(MEDIUM)
- **영향 축**: 기능 저하
- **발생확률 축**: 통상 사용
- **카테고리**: 테스트
- **관점**: 모호성
- **계보**: 신규
- **권장 조치**: Task 4 `테스트 먼저`와 `테스트 계획` AC5 행에 `verify='<skill 디렉토리>/scripts/verify-submit.sh'` 줄의 처리 기준을 명시한다(첫 줄로 포함해 5줄 순서와 실행 가능 경로를 함께 검사하거나, `verify=` 경로 설정 줄과 나머지 4개 명령 줄을 분리해 검사).
- **완료 기준**:
  - `issue-0161-plan.md` Task 4 `테스트 먼저`가 `git-pr/SKILL.md` 4단계 첫 bash 코드 블록의 `verify='...'` 줄을 포함한 실제 줄 구조와 일치한다.
  - `issue-0161-plan.md` `테스트 계획` AC5 2번째 행도 같은 기준을 반영한다.

<details>
<summary>근거·상세 설명 펼치기</summary>

- **설명**: `git-pr/SKILL.md` `### 4. PR 생성` 아래 첫 bash 코드 블록(111~125행)은 주석과 빈 줄을 제외하면 `verify='<skill 디렉토리>/scripts/verify-submit.sh'`(113행)까지 **5줄**이다. 그러나 `issue-0161-plan.md` Task 4 `테스트 먼저`(171행)는 "명령 줄(주석·빈 줄 제외)이 새 모드 호출 → `"$verify" --branch` → `git push -u` → `"$verify" --remote … --branch` 순서로 정확히 이 4줄인지"라고 적었다.
- **영향**: 구현자가 Task 4 문구 그대로 주석·빈 줄만 제외해 4줄을 검사하면 정상 `SKILL.md`에서도 테스트가 실패한다. 반대로 구현자가 임의로 `verify=` 줄을 필터에서 빼거나 코드 블록에서 삭제하면 기존 `check_link_rule`과 어긋나고 헬퍼 경로 설정 회귀를 놓친다.

</details>

#### F-2: 두 헬퍼 `usage()`가 `sed -n '3,26p'`로 고정돼 머리 주석 추가 시 사용법이 잘림

- **위험도**: 🟡 중간(MEDIUM)
- **영향 축**: 기능 저하
- **발생확률 축**: 통상 사용
- **카테고리**: 버그
- **관점**: 모호성
- **계보**: 신규
- **권장 조치**: Task 1·2·3 또는 `설계 결정`에 두 헬퍼의 `usage()`를 고정 줄 범위(`sed -n '3,26p'`) 대신 머리 주석 끝(첫 비주석 행 직전)까지 출력하도록 고치는 항목을 추가한다(예: `check-plan.sh` 57행의 `awk 'NR > 2 { if (!/^#/) exit; sub(/^# ?/, ""); print }' "$0"` 방식).
- **완료 기준**:
  - `issue-0161-plan.md`의 `설계 결정` 또는 Task 1·2·3 구현 항목에 `verify-push.sh`·`verify-submit.sh`의 `usage()` 줄 범위 고정 해소 지시가 포함된다.
  - Task 1·3 중 해당 테스트 또는 통과 확인이 머리 주석 추가 후 `--help` 출력이 잘리지 않음을 확인할 수 있게 적힌다.

<details>
<summary>근거·상세 설명 펼치기</summary>

- **설명**: `git-pr-feedback/scripts/verify-push.sh` 30행과 `git-pr/scripts/verify-submit.sh` 32행은 모두 `usage() { sed -n '3,26p' "$0" | sed 's/^# \{0,1\}//'; }`로 출력 범위를 26행에 고정했다. 현재 `verify-submit.sh`는 25행이 마지막 머리 주석이고 `verify-push.sh`는 23행이 마지막 머리 주석(25행 `set -o pipefail`이 이미 섞임)이다.
- **영향**: Task 1(130행)·Task 2(145행)·Task 3(160행)이 지시한 대로 원문 비출력 규칙과 새 모드 설명·사용법·종료 코드를 머리 주석에 더하면, 27행 이후로 밀린 새 모드 사용법과 종료 코드 설명이 `--help` 및 사용오류 안내(`usage >&2`)에서 잘린다.

</details>

#### F-3: `verify-submit.sh` 새 모드의 `--remote` 누락·빈 값 처리와 `command -v git` 확인 위치 미명시

- **위험도**: 🟢 낮음(LOW)
- **영향 축**: 기능 저하
- **발생확률 축**: 특수 조건·엣지
- **카테고리**: 버그
- **관점**: 모호성
- **계보**: 신규
- **권장 조치**: `설계 결정`의 `시스템 구성`과 Task 3에 `--repo` 지정 시 `--remote` 누락·빈 값(`--remote ''`, `--repo ''`)을 사용오류(종료 코드 2)로 판정하고, 모드 판정에 빈 문자열 비교 대신 옵션 지정 플래그를 쓰며, 새 모드 진입 전 `command -v git`을 확인한다는 조건과 `--remote` 누락 테스트 케이스를 더한다.
- **완료 기준**:
  - `issue-0161-plan.md` `설계 결정`에 `--repo` 지정 시 `--remote` 필수(누락·빈 값 종료 코드 2)와 `git` 존재 확인이 명시된다.
  - Task 3 `테스트 먼저`에 `--repo` 단독 호출(`--remote` 누락) 사용오류(종료 코드 2) 케이스가 포함된다.

<details>
<summary>근거·상세 설명 펼치기</summary>

- **설명**: `issue-0161-plan.md` `설계 결정`(31행)과 Task 3 `테스트 먼저`(156행)는 `--repo`와 `--branch`·`--expect`·`--normalize` 혼용만 종료 코드 2로 명시했다. `verify-submit.sh` 현재 구조(83~99행)에서 새 모드를 94행 앞에 넣을 때 `--remote` 필수 검사와 `command -v git` 확인(99행)이 빠지면, `--remote` 누락이나 `git` 부재가 사용오류(종료 코드 2) 대신 `원격을 찾을 수 없습니다` 위반(종료 코드 1)으로 떨어지며, `[ -n "$repo" ]`로만 모드를 가르면 `--normalize <URL> --repo ''` 혼용이 종료 코드 0으로 통과한다.
- **영향**: 정상 호출(`--remote <원격> --repo <저장소>`)에는 영향이 없으나, 잘못된 호출이나 빈 인자 전달 시 종료 코드 2 계약이 깨진다.

</details>

#### F-4: Task 1 `verify-push.sh` URL 자격 증명 테스트에 `GIT_ALLOW_PROTOCOL=file` 전제 미기재

- **위험도**: 🟢 낮음(LOW)
- **영향 축**: 기능 저하
- **발생확률 축**: 특수 조건·엣지
- **카테고리**: 테스트
- **관점**: 모호성
- **계보**: 신규
- **권장 조치**: Task 1 `테스트 먼저`에 `verify-push.sh`의 fetch·push URL 자격 증명 비노출 케이스를 기존 URL 형태 원격 섹션과 같이 `GIT_ALLOW_PROTOCOL=file`로 실행해 `git ls-remote`의 외부 네트워크 접속을 막는다는 전제를 적는다.
- **완료 기준**:
  - `issue-0161-plan.md` Task 1 `테스트 먼저`에 `GIT_ALLOW_PROTOCOL=file` 적용 조건이 명시된다.

<details>
<summary>근거·상세 설명 펼치기</summary>

- **설명**: `git-pr-feedback/scripts/verify-push.sh`는 fetch URL이 비어 있지 않으면 1·2번 검사 위반 뒤에도 3번 검사(`git ls-remote "$remote" "refs/heads/$branch"`, 161행)를 이어서 실행한다. `git-pr-feedback/tests/run-tests.sh` 기존 URL 원격 테스트(96~120행)는 `https://` 요청이 네트워크를 타지 않게 `GIT_ALLOW_PROTOCOL=file`을 붙인다. 그러나 Task 1(126행)은 호스트가 있는 `https://user:<토큰>@github.com/owner` URL을 쓰면서 이 환경 제약(`GIT_ALLOW_PROTOCOL=file`)을 적지 않았다.
- **영향**: 구현자가 기존 섹션의 `GIT_ALLOW_PROTOCOL=file`을 옮겨 적지 않으면 테스트 실행 시 실제 `github.com`으로 테스트용 자격 증명 문자열이 담긴 `git ls-remote` 요청을 보내거나 오프라인·샌드박스 환경에서 지연이 발생한다.

</details>

### 기등재 참조 항목

<details>
<summary>기등재 참조 표 펼치기</summary>

| 원장 항목 | 상태 | 대조한 발견 내용 | 재검토 조건 충족 | 처리 |
|-----------|------|------------------|------------------|------|
| K-0056 | 수용 | `.ai/10_rules/testing-principles-local.md`의 `## 테스트 층` 표와 `## 실행 셸`이 비어 있어 plan `테스트 계획`의 `단위` 층과 `bash` 실행 셸을 local 표에서 대조할 수 없음 | 미충족 (이번 이슈는 해당 파일을 고치지 않으며 Task마다 `단위` 층과 `bash` 러너 호출이 일관되게 명시됨) | 참조만 |

</details>

### 이전 발견 추적

해당 없음
