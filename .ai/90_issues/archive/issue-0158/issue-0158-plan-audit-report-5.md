# Issue #158 계획 감사 리포트 install-skills: 삭제 명령 예시를 ${변수:?} 형태로 바꿔 Claude Code 안전 검사에 막히지 않게 한다

> 감사 일시: 2026-12-05  
> 감사 모델: Google, Gemini 4 Neon (-)  
> 감사 effort: High  
> 감사 회차: 5차 (이전 리포트: `issue-0158-plan-audit-report-4.md`)  
> 감사 대상 브랜치: issue-0158  
> 감사 대상 커밋: 2d19f60532b89926a4d18f77b4008a7c6a9e7209  
> 스펙 출처: `.ai/90_issues/archive/issue-0158/issue-0158-spec.md`

---

## 종합 의견

🟢 적합(PASS)

<details>
<summary>종합 의견 펼치기</summary>

1단계 요구사항·DoD 대조 9건과 `check-plan.sh` 추적성·AC 대조가 모두 통과했다. 3회차로 더한 `설계 결정` 두 항목, `테스트 계획`의 `공백 변형 사본` 두 줄, Task 5는 최종 감사 2차 F-4와 AC3·spec D7 범위 안에서 서로 맞물린다. 신규 발견은 정보(INFO) 1건뿐이라 보정 필수 대상이 없으며, Task 5 구현으로 진행할 수 있다.

</details>

## 요약

- 1단계 적합성: 🟢 충족(PASS) · 충족(PASS) 9건 / 미충족(FAIL) 0건 / 부분 충족(PARTIAL) 0건 / 판정 불가(N/A) 0건
- 2단계 위험도: 🟢 통과(PASS) · 높음(HIGH) 0건 / 중간(MEDIUM) 0건 / 낮음(LOW) 0건 / 정보(INFO) 1건
- 기등재 참조: 1건 (원장 기등재와 일치, 위험도·카테고리 집계에 포함하지 않음)
- 이전 발견: 해당 없음 (직전 4차 신규 발견 0건, 1~3차 발견 F-1~F-8 모두 닫힘)

| 카테고리 | 건수 |
|----------|------|
| 기능 | 0 |
| 아키텍처 | 0 |
| 버그 | 0 |
| 보안 | 0 |
| 코드품질 | 0 |
| 성능 | 0 |
| 테스트 | 정보(INFO) 1 |

---

## 1단계: 적합성 검증 (Compliance Check)

### 요구사항 대조

| # | 이슈 본문 요구 항목 | 판정 | spec 근거 |
|---|---------------------|------|-----------|
| 1 | (포함) 2단계 `--clear` 예시의 삭제 명령이 대상 경로 변수가 비어 있으면 아무것도 지우지 않고 멈춘다. | 🟢 충족(PASS) | 포함 R1에 원문 그대로 반영 |
| 2 | (포함) 5단계 클린 설치 예시와 rsync fallback 주석의 삭제 명령이 대상 경로 변수가 비어 있으면 아무것도 지우지 않고 멈춘다. | 🟢 충족(PASS) | 포함 R2에 원문 그대로 반영 |
| 3 | (포함) `install-skills/tests/run-tests.sh`가 SKILL.md의 삭제 명령이 옛 형태로 돌아가면 실패한다. | 🟢 충족(PASS) | 포함 R3에 원문 그대로 반영 |
| 4 | (제외) 설치 절차의 동작(클린 설치, 배포 제외 패턴, 검증 헬퍼) 변경: 불필요(이번 원인은 삭제 명령의 표기뿐이다) | 🟢 충족(PASS) | 제외 목록 1항에 원문 그대로 반영 |
| 5 | (제외) `install-skills/tests/run-tests.sh`의 `trap 'rm -rf "$sandbox"' EXIT`: 불필요(`sandbox`는 `mktemp -d` 값이고 테스트 파일은 배포되지 않아 설치 중 실행되지 않는다) | 🟢 충족(PASS) | 제외 목록 2항에 원문 그대로 반영 |
| 6 | (제외) `ai-workspace/SKILL.md`의 `rm -rf .ai`·`rm -rf .ai/20_templates/*`: 불필요(변수 없는 상대 경로라 같은 검사 조건에 해당하지 않는다) | 🟢 충족(PASS) | 제외 목록 3항에 원문 그대로 반영 |

### 완료의 정의(DoD) 대조

| AC | 완료의 정의 항목 | 판정 | 근거 |
|----|------------------|------|------|
| AC1 | `install-skills/SKILL.md`의 `rm -rf` 명령(주석 포함)은 삭제 대상 경로 안의 변수를 모두 `${변수:?}` 형태로 쓴다. | 🟢 충족(PASS) | `(R1, R2)` 포함 목록 존재 (`check-plan.sh --trace` 0건) |
| AC2 | 2단계·5단계·fallback 주석의 삭제 명령을 경로 변수가 빈 값인 상태로 실행하면 파일을 하나도 지우지 않고 0이 아닌 종료 코드로 멈춘다. | 🟢 충족(PASS) | `(R1, R2)` 포함 목록 존재 (`check-plan.sh --trace` 0건) |
| AC3 | `install-skills/tests/run-tests.sh`는 SKILL.md에 `${변수:?}` 형태가 아닌 변수를 쓴 `rm -rf` 명령이 있으면 실패하고, 고친 SKILL.md에서는 전체 통과한다. | 🟢 충족(PASS) | `(R3)` 포함 목록 존재 (`check-plan.sh --trace` 0건) |

### 경계 검증

- **스펙 요구사항의 제외 목록 침범 여부**: 침범 없음. 설치 절차 동작 변경, `run-tests.sh`의 `trap 'rm -rf "$sandbox"' EXIT` 변경, `ai-workspace/SKILL.md` 수정은 모두 spec·plan에 없다.
- **스펙에 없는 추가 계획 여부**: 없음. 3회차로 더한 `삭제 명령 행 인식의 단일 출처`·`공백 변형 사본 검사`(plan 35~36행), `테스트 계획` 71~72행, Task 5는 최종 감사 2차 F-4에 대응해 AC3("고친 SKILL.md에서는 전체 통과")과 spec D7(공백 여러 칸·탭 허용)을 충족하기 위한 범위 안에 있으며 기존 러너(`install-skills/tests/run-tests.sh`) 안에서 닫힌다.

### 도메인/계약 정합성

- **계약**(`.ai/30_contract/ai-tool-skill-paths.md`): 대상 경로 5종과 배포 제외 패턴(`tests/`, `*.test.*`)을 유지해 정합하다.
- **도메인 명세**(`.ai/40_domain/specs/install-skills.md`, `.ai/40_domain/specs/issue-workflow.md`): `--clear`의 디렉토리 유지와 bash·zsh 겸용 요건을 지킨다. `테스트 계획`의 `확인` 칸도 최종 2차에서 충족한 AC1·AC2 10줄만 `최종 2차`를 유지하고, 실패한 AC3 기존 줄과 새로 더한 AC3 두 줄을 비워 규칙과 맞다.
- **ADR 정합성**(`.ai/50_adr/active/0001`·`0009`·`0031`·`0034`): 테스트는 `install-skills/tests/run-tests.sh`에 외부 의존성 없이 두고(ADR 0001), 실제 안전 검사 통과는 이슈 본문 `## 배포 후 확인`에 분리했다(ADR 0009·0034). 3회차 보정 Task 5는 Task N 앞에 회차 묶음 없이 번호를 이어 붙였다(ADR 0031).
- **교차 벤더 확인**: summary `계획 모델`(`Anthropic, Claude Opus 5.5 (claude-opus-5-5)`)과 감사 모델(`Google, Gemini 4 Neon (-)`)의 벤더가 다르다.
- **코드베이스 색인 참고**: `.ai/60_codebase/install-skills/install-call-flow.md:19,22`는 Task 1로 바뀐 `install-skills/SKILL.md` 삭제 명령과 달리 옛 표기를 유지하고 있어 코드베이스 색인 갱신이 필요해 보입니다 (`/code-map`). 이 갱신은 plan Task N 2항에 반영돼 있다.

---

## 2단계: 비판적 검증 (Critical Review)

### 검증 실행 기록

<details>
<summary>추적성·AC 대조 헬퍼 실행 결과 펼치기</summary>

- `check-plan.sh --trace .ai/90_issues/archive/issue-0158/issue-0158-spec.md .ai/90_issues/archive/issue-0158/issue-0158-plan.md`: 종료 코드 0, 출력 없음 (위반 0건)
- `gh issue view 158 --repo scroogy-dev/scroogy-agent-skills --json body -q .body`로 본문 조회 후 `check-plan.sh --ac`: 종료 코드 0, 출력 없음 (위반 0건)
- summary `이슈 본문 갱신` 줄: `대상 아님` (AC 불일치 없음)
- `next-finding-number.sh .ai/90_issues/archive/issue-0158/issue-0158-plan-audit-report*.md`: `9` (이번 회차 첫 발견 번호 `F-9`)

</details>

### 발견 사항

| # | 위험도 | 영향 | 발생확률 | 카테고리 | 계보 | 설명 | 관련 파일 |
|---|--------|------|----------|----------|------|------|-----------|
| F-9 | ⚪ 정보(INFO) | 기술 품질 의견 | 특수 조건·엣지 | 테스트 | 신규 | `설계 결정` 35행이 함수 내부 사본 생성의 입력·대조 대상도 `원본 SKILL.md`라고 적어 36행의 `원본 SKILL.md`(저장소 `SKILL.md`)와 용어가 겹침 | `issue-0158-plan.md` |

### 상세 분석

#### F-9: `설계 결정` 35행과 36행의 `원본 SKILL.md` 지칭 대상 중복

- **위험도**: ⚪ 정보(INFO)
- **영향 축**: 기술 품질 의견
- **발생확률 축**: 특수 조건·엣지
- **카테고리**: 테스트
- **관점**: 모호성
- **계보**: 신규
- **권장 조치**: 기록만 유지한다. Task 5 구현 시 함수 안의 `구문 위반 사본`과 `s 고정 사본`은 저장소의 `$SKILL_MD`가 아니라 함수가 인자로 받은 SKILL.md와 그 구간 목록 파일을 기준으로 만들고, 다른 줄 수(1줄)도 그 입력 SKILL.md와 대조한다. 추후 plan을 손볼 일이 있으면 35행의 `원본 SKILL.md`·`원본`을 `입력 SKILL.md`·`변형 전 입력 파일`로 구분해 적는다.
- **완료 기준**:
  - 함수 안에서 `구문 위반 사본`과 `s 고정 사본`을 만들 때 함수 인자 SKILL.md와 그 구간 목록 파일을 입력·대조 기준으로 삼는다(정보 등급으로 보정 필수 대상 아님).

<details>
<summary>근거·상세 설명 펼치기</summary>

- **설명**: `issue-0158-plan.md:36`은 저장소의 `install-skills/SKILL.md`를 `원본 SKILL.md`로 부르며 `공백 변형 사본`과 구분한다. 반면 바로 앞 35행은 사본 생성 공통 규칙에서 `원본 SKILL.md의 구간 목록 파일에서 대상 구간의 줄 번호(2열)를 골라`, `원본과 다른 줄 수가 의도한 수(구문 위반 사본과 s 고정 사본은 1줄)와 같은지 확인한다`고 적었다. 36행의 함수가 `공백 변형 사본`을 인자로 받아 실행될 때 함수 안의 두 사본은 저장소 `SKILL.md`가 아니라 인자로 들어온 `공백 변형 사본`을 기준으로 만들어야 한다.
- **영향**: 함수 안의 두 사본이 저장소 `SKILL.md`를 쓰면 Task 5 `실패 확인`이 실패하지 않고, 대조만 저장소 `SKILL.md`와 하면 공백 변경 3줄이 겹쳐 `통과 확인`에서 `사본 변형 3줄`로 즉시 실패하므로 결함이 숨어 통과할 가능성은 없다. 문서 용어만 겹쳐 처음 읽을 때 헷갈릴 수 있다.

</details>

### 기등재 참조 항목

<details>
<summary>기등재 참조 표 펼치기</summary>

| 원장 항목 | 상태 | 대조한 발견 내용 | 재검토 조건 충족 | 처리 |
|-----------|------|------------------|------------------|------|
| [K-0056](../70_ledger/active/K-0056-testing-principles-local-layer-table-empty.md) | 수용 | `.ai/10_rules/testing-principles-local.md`의 `## 테스트 층` 표와 `## 실행 셸`이 비어 있어 plan `테스트 계획`의 `단위` 층과 `bash` 러너를 로컬 표와 대조할 수 없음 | 미충족 (plan에 러너 호출과 `bash` 실행 셸이 명시되어 층·셸 선택이 갈린 사례가 없고 해당 파일을 고치지 않음) | 참조만 |

</details>

### 이전 발견 추적

해당 없음 (직전 4차 리포트 신규 발견 0건; 1~3차 발견 F-1~F-8은 2~4차에서 모두 닫힘).
