# Issue #158 계획 감사 리포트 install-skills: 삭제 명령 예시를 ${변수:?} 형태로 바꿔 Claude Code 안전 검사에 막히지 않게 한다

> 감사 일시: 2026-12-05  
> 감사 모델: Google, Gemini 4 Neon (-)  
> 감사 effort: High  
> 감사 회차: 4차 (이전 리포트: `issue-0158-plan-audit-report-3.md`)  
> 감사 대상 브랜치: issue-0158  
> 감사 대상 커밋: 374d3f69c7e322e269e44d5108416c974aa91bc4  
> 스펙 출처: `.ai/90_issues/archive/issue-0158/issue-0158-spec.md`

---

## 종합 의견

🟢 적합(PASS)

<details>
<summary>종합 의견 펼치기</summary>

1단계 요구사항·DoD 대조 9건과 `check-plan.sh` 추적성·AC 대조가 모두 통과했고, 3차 계획 감사의 발견 3건(F-6, F-7, F-8)도 완료 기준 항목 단위로 모두 닫혔다. 새로 더한 구문 위반 사본 검사(형태 검사 집계·빈 변수 실행 함수 분리, 리디렉션 사본 검증)는 AC2 안전 전제 범위 안에 있으며 설계 결정, 테스트 계획, Task 3 서술이 서로 맞물린다. 신규 발견은 0건이며 계획 검증을 마치고 Task 2 구현으로 진행할 수 있다.

</details>

## 요약

- 1단계 적합성: 🟢 충족(PASS) · 충족(PASS) 9건 / 미충족(FAIL) 0건 / 부분 충족(PARTIAL) 0건 / 판정 불가(N/A) 0건
- 2단계 위험도: 🟢 통과(PASS) · 높음(HIGH) 0건 / 중간(MEDIUM) 0건 / 낮음(LOW) 0건 / 정보(INFO) 0건
- 기등재 참조: 1건 (원장 기등재와 일치, 위험도·카테고리 집계에 포함하지 않음)
- 이전 발견: 닫힘 3건 / 잔여 0건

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
- **스펙에 없는 추가 계획 여부**: 없음. 새로 더한 `구문 위반 사본 검사`(plan 35·65·66·157~158행)는 최종 감사 1차 F-2 보안 발견을 막는 AC2 `eval` 안전 전제(`ok` 외 판정의 위반 집계와 실행 차단)를 검증하며, 기존 러너(`install-skills/tests/run-tests.sh`) 안에서 닫힌다.

### 도메인/계약 정합성

- **계약**(`.ai/30_contract/ai-tool-skill-paths.md`): 대상 경로 5종과 배포 제외 패턴(`tests/`, `*.test.*`)을 바꾸지 않아 정합하다.
- **도메인 명세**(`.ai/40_domain/specs/install-skills.md`, `.ai/40_domain/specs/issue-workflow.md`): `--clear`의 디렉토리 유지와 bash·zsh 겸용 요건을 지킨다. `테스트 계획`의 `확인` 칸도 최종 1차에서 통과한 5줄만 유지하고 재검증 대상과 신규 줄을 비워 규칙과 맞다.
- **ADR 정합성**(`.ai/50_adr/active/0001`·`0009`·`0031`·`0034`): 테스트는 `install-skills/tests/run-tests.sh`에 외부 의존성 없이 두고(ADR 0001), 실제 안전 검사 통과는 이슈 본문 `## 배포 후 확인`에 분리했다(ADR 0009·0034). 2회차 보정 Task 2~4는 Task N 앞에 회차 묶음 없이 번호를 이어 붙였다(ADR 0031).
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
- `next-finding-number.sh .ai/90_issues/archive/issue-0158/issue-0158-plan-audit-report*.md`: `9` (신규 발견 없음)

</details>

### 발견 사항

발견 없음 (0건).

### 상세 분석

해당 없음.

### 기등재 참조 항목

<details>
<summary>기등재 참조 표 펼치기</summary>

| 원장 항목 | 상태 | 대조한 발견 내용 | 재검토 조건 충족 | 처리 |
|-----------|------|------------------|------------------|------|
| [K-0056](../70_ledger/active/K-0056-testing-principles-local-layer-table-empty.md) | 수용 | `.ai/10_rules/testing-principles-local.md`의 `## 테스트 층` 표와 `## 실행 셸`이 비어 있어 plan `테스트 계획`의 `단위` 층과 `bash` 러너를 로컬 표와 대조할 수 없음 | 미충족 (plan에 러너 호출과 `bash` 실행 셸이 명시되어 층·셸 선택이 갈린 사례가 없고 해당 파일을 고치지 않음) | 참조만 |

</details>

### 이전 발견 추적

<details>
<summary>이전 발견 추적 표 펼치기</summary>

| 이전 발견 | 완료 기준 항목 | 판정 (닫힘/잔여) | 근거 |
|-----------|----------------|------------------|------|
| F-6 | Task 3의 `대상 요구사항`이 Task 3이 참조하는 `테스트 계획` 63행의 AC(`AC2 → R1, R2`)와 일치한다 | 닫힘 | `issue-0158-plan.md:155`의 Task 3 `대상 요구사항`을 `R1, R2`로 고쳐, 참조하는 `테스트 계획` 64~66행(`AC2`, spec `(R1, R2)`)과 일치시켰다 |
| F-7 | `install-skills/tests/run-tests.sh`에서 형태 검사 집계 조건(`$3 != "ok"`)을 `$3 == "bad"`로 되돌리면 실패하는 케이스가 `테스트 계획`과 Task 3에 명시된다 | 닫힘 | `issue-0158-plan.md:35,65,157-158`에 형태 검사 집계를 구간 목록 파일 함수로 분리하고 2단계 `rm -rf` 끝에 ` > should-not-create`를 붙인 사본으로 `rm -rf 위반 1건`을 판정하는 검사(`형태 검사 집계: 구문 위반 사본 → rm -rf 위반 1건`)를 명시했다 |
| F-7 | `syntax` 판정 구간이 `빈 변수 실행`에서 `eval`되지 않고 실패로 집계되는 것을 확인하는 케이스가 `테스트 계획`과 Task 3에 명시된다 | 닫힘 | `issue-0158-plan.md:35,66,157-158`에 빈 변수 실행을 구간 목록 파일 함수로 분리하고 같은 사본으로 `실패 1건, should-not-create 생성 0개`를 판정하는 검사(`빈 변수 실행: 구문 위반 사본 → 실패 1건, should-not-create 생성 0개`)를 명시했다 |
| F-8 | Task 4 `실패 확인`의 빈 구현 함수 인자 설명이 `설계 결정` 33행("구간 목록 파일을 받는 함수") 및 `구현` 1항과 일치한다(정보 등급으로 보정 필수 대상 아님) | 닫힘 | `issue-0158-plan.md:173`을 "비교 함수를 구간 목록 파일을 받되 항상 일치로 답하는 빈 구현으로 두고"로 고쳐 `설계 결정` 33행·`구현` 1항과 일치시켰다 |

</details>
