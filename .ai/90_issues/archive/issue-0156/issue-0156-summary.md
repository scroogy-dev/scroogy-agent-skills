# Issue #156 실행요약 issue-work·issue-audit·git-pr·git-qa: AC에는 머지 전에 판정할 수 있는 결과만 쓰고 운영 배포 뒤의 확인은 배포 후 확인으로 넘겨 QA에서 본다

> 스펙: [issue-0156-spec.md](./issue-0156-spec.md) | 계획: [issue-0156-plan.md](./issue-0156-plan.md)

## 다음 작업

> ✅ 모든 작업이 완료되었습니다.

## 모델 기록

| 구분 | 모델 | effort |
|------|------|--------|
| 계획 모델 | Anthropic, Claude Opus 5.5 (claude-opus-5-5) | high |
| 계획 audit 모델 | Google, Gemini 4 Neon (-) | high |
| 구현 모델 | Anthropic, Claude Opus 5.5 (claude-opus-5-5) | high |
| 최종 audit 모델 | OpenAI, GPT-6.2 Sol (gpt-6.2-sol) | high |

- **계획 감사**: 수행 · 발견 13건 · 보정 11건

- **이슈 본문 갱신**: 대상 아님

- **배포 후 확인 후보**: 없음

---

## 루프 기록

| 회차 | 바뀐 것 | 다시 시작한 단계 | 계획 검증 커밋 | 구현 검증 커밋 | 검증 결과 | 결정 |
|------|---------|------------------|----------------|----------------|-----------|------|
| 1 | spec·plan·summary 작성 | - | 3c78b61 | 6a66a98 | 계획 1차·2차·3차·4차·5차; 최종 1차: 부분 충족(PARTIAL), 주의(WARN), 조건부 적합(CONDITIONAL), 테스트 계획 25/26줄 | 다음 회차 |
| 2 | D12; plan `설계 결정`(이슈 본문 조회 MCP 폴백, 기존 검사의 기대값 변경)·`테스트 계획`(AC2·AC4·AC7·AC9·AC11 줄), Task 8~11 추가 | 계획 검증 | 2194caa | d7d4cca | 계획 6차; 최종 2차: 충족(PASS), 주의(WARN), 조건부 적합(CONDITIONAL), 테스트 계획 26/26줄 | 다음 회차 |
| 3 | D12; plan `설계 결정`(구절 목록의 기준, git-qa 닫힌 목록)·`테스트 계획`(AC1~AC8·AC11 줄), Task 12~14 추가 | 계획 검증 | f130f07 | 03c313a | 계획 7차; 최종 3차: 충족(PASS), 통과(PASS), 적합(PASS), 테스트 계획 26/26줄 | 마무리 |

---

## 종류별 발견

| 종류 | 발견 | 회차 | 고친 Task |
|------|------|------|-----------|
| 러너 반례 부족 | F-3, F-4 | 1 | Task 8, Task 10 |
| 본문 섹션 생성 위치 누락 | F-2 | 1 | Task 9 |
| GitHub 조회 MCP 폴백 누락 | F-5 | 1 | Task 11 |
| 저장소 간 이슈 참조 | F-1 | 1 | 이관 K-0069 |
| AC 이동 뒤 R 연결 누락 | F-6 | 2 | Task 12 |
| 러너 반례 부족 | F-7, F-8 | 2 | Task 13, Task 14 |
| 러너 반례 부족 | F-9 | 3 | 이관 K-0071 |
| 본문 편집 뒤 중단 복구 누락 | F-10 | 3 | 이관 K-0072 |

---

## Task별 수행 결과

### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **수행 내용 요약**: 전제·모호점 2건을 사용자 답으로 해소했다. (1) git-pr·git-qa의 이슈 본문 조회 명령과 대상 저장소가 plan에 없어 `설계 결정`에 `이슈 본문 조회`를 더했다. (2) ADR 0033(`리스크·주의사항` 첫 두 줄 결정)의 일부 변경 기록이 Task N에 빠져 있어 더했다.
- **특이 사항**: (1)이 plan `설계 결정`을 바꿔 계획 감사 다시 받는 조건에 맞는다. 일반 Task(Task 1) 전에 계획 감사 4차를 받는다.

---

### Task 1: 이슈 본문 템플릿의 판정 시점 기준과 배포 후 확인 섹션

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 1건
- **재시도**: 0회
- **테스트**: e8c4b10 · 실패 9건 (새 케이스 8건, 기대값을 고친 `이슈 본문 템플릿: 실제 템플릿 통과` 1건)
- **대응 발견**: -
- **수행 내용 요약**: 이슈 본문 템플릿 `## 완료의 정의` 안내에 판정 시점 기준 행(머지 전 판정, 스테이징은 요청 이슈만, 운영 의존 정의, 운영 설정·ACL 예)을 더하고, 바로 다음에 `## 배포 후 확인` 섹션(안내 주석과 번호 없는 예시 행)을 더했다. 머리 주석의 본문 섹션 목록도 고쳤다. 러너에 `판정 시점 기준`·`배포 후 확인 섹션` 검사와 변형 7개를 더하고 `check_body_template` 헤더 기대값을 고쳤다. 구현 커밋 0df5c43, `bash issue-work/tests/run-tests.sh` → `passed: 1229, failed: 0`, `bash issue-audit/tests/run-tests.sh` → `passed: 429, failed: 0`.
- **특이 사항**: 새 템플릿 구조에서 주석을 지운 본문(AC1 1행, `## 배포 후 확인`에 `- [ ]`·`- [x]` 행 2개)과 AC1만 있는 spec으로 `issue-audit/scripts/check-plan.sh --ac`를 실행해 출력 없음·종료 코드 0을 확인했다. 배포 후 확인 행은 AC로 읽히지 않는다.

---

### Task 2: `--create`와 3-2의 운영 의존 AC 보고

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 0da3161 · 실패 4건 (실제 SKILL.md 통과 케이스 2건, 항목이 없어 원본과 같아진 삭제 변형 사전 점검 2건)
- **대응 발견**: -
- **수행 내용 요약**: `issue-work/SKILL.md` `--create` 3단계 `요약 제시`에 `운영 의존 AC 점검` 하위 항목을, 3-2 `AC 옮기기`에 `운영 의존 AC` 하위 항목(하위 행 `섹션 편집`·`유일한 AC`)을 더했다. 두 자리 모두 D8의 운영 의존 AC 정의를 직접 적었다. 러너에 `운영 의존 AC 점검`·`운영 의존 AC 옮기기` 검사와 항목 삭제·다른 단계 이동·구절 삭제 변형을 더했다. 구현 커밋 70a2365, `bash issue-work/tests/run-tests.sh` → `passed: 1250, failed: 0`, `bash issue-audit/tests/run-tests.sh` → `passed: 429, failed: 0`.
- **특이 사항**: 없음

---

### Task 3: 계획 감사의 판정 시점 관점

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 2352bb8 · 실패 6건 (실제 SKILL.md 통과 케이스 1건, 항목이 없어 원본과 같아진 변형 사전 점검 5건)
- **대응 발견**: -
- **수행 내용 요약**: `issue-audit/SKILL.md` `--plan` 2단계 관점 2 `테스트 계획`의 `테스트와 AC` 다음에 `판정 시점` 하위 항목을 더했다. 운영 배포 뒤에만 판정되는 AC와 줄을 발견으로 적고, D8의 운영 의존 정의와 배포 후 확인으로 옮길 대상이라는 것, 관점 3의 완화로 두 번 세지 않는다는 것을 적었다. 러너에 `판정 시점 관점` 검사와 항목 삭제·문구 삭제·관점 3 이동·최종 감사 관점 이동 변형을 더했다. 구현 커밋 edef391, `bash issue-audit/tests/run-tests.sh` → `passed: 435, failed: 0`, `bash git-pr/tests/run-tests.sh`(issue-audit SKILL.md를 읽는다) → `passed: 219, failed: 0`.
- **특이 사항**: 없음

---

### Task 4: 진행 중 운영 확인 규칙과 summary 후보 줄, plan 판정 환경

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 3건
- **보정 반영**: 1건
- **재시도**: 0회
- **테스트**: 2a12c14 · 실패 18건 (실제 SKILL.md·템플릿 통과 케이스 6건, 항목이 없어 원본과 같아진 변형 사전 점검 12건)
- **대응 발견**: -
- **수행 내용 요약**: `issue-work/SKILL.md` `### 구현`에 `운영 확인` 항목을, `### 완료 확인` 마지막(`기준에 못 미친 마무리` 다음)에 `배포 후 확인 후보` 항목(하위 `실행`·`기록`)을 더했다. summary 템플릿 `## 모델 기록`의 `이슈 본문 갱신` 다음에 `배포 후 확인 후보` 줄과 안내 주석을, plan 템플릿 `## 테스트 계획` 안내에 `판정 환경` 행을, workflow 템플릿 3·5단계에 한 문장씩 더했다. 러너에 검사 6종과 변형, `후보 줄 집계 제외` fixture를 더했다. 구현 커밋 c972039, `bash issue-work/tests/run-tests.sh` → `passed: 1308, failed: 0`, `bash issue-audit/tests/run-tests.sh`(issue-work 템플릿을 읽는다) → `passed: 435, failed: 0`.
- **특이 사항**: `후보 줄 집계 제외` fixture 케이스는 구현 전에도 통과했다. 집계 헬퍼가 원래 Task 블록만 세므로 이 케이스는 실패를 보이는 테스트가 아니라 회귀를 막는 고정용이다. `.ai/90_issues/active/issue-workflow.md`(템플릿 사본)는 `설계 결정`대로 고치지 않았다.

---

### Task 5: git-pr 리스크의 배포 후 확인 줄과 예시 AC 교체

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 1건
- **재시도**: 0회
- **테스트**: 947ee83 · 실패 17건 (실제 SKILL.md·템플릿 통과 케이스 3건, 기대값을 고친 `리스크 항목 문장` 실제 SKILL.md 통과 1건, 하위 행·구절·조회 행이 없어 원본과 같아진 변형 사전 점검 13건)
- **대응 발견**: -
- **수행 내용 요약**: `git-pr/SKILL.md` `- **리스크·주의사항**: ` 항목의 첫 하위 행을 첫 세 줄(`되돌리기`, `영향 범위`, `배포 후 확인`) 문장으로 고치고, `` `배포 후 확인` `` 하위 행(형식, `; ` 잇기, `없음`, 조회 실패)과 그 아래 `이슈 본문 조회` 행(하위 `저장소`·`호스트`·`인자`)을 더했다. PR 본문 템플릿 첫 이슈 섹션에 `- 배포 후 확인: 배포 뒤 1주 동안 캐시 불일치로 인한 초과 판매 0건`을 셋째 줄로 더하고, 대조 표 AC3을 D10의 AC로 바꿔 충족으로 두고 요약을 `충족 3/3`으로 고쳤다. 러너에 `RISK_WANT` 기대값 변경과 `배포 후 확인 줄`·`운영 의존 예시` 검사, 변형 케이스를 더했다. 구현 커밋 dee17bf, `bash git-pr/tests/run-tests.sh` → `passed: 236, failed: 0`, `bash git-review/tests/run-tests.sh`(git-pr 신호 목록 사본을 대조한다) → `passed: 250, failed: 0`, `bash code-map/tests/run-tests.sh`(git-pr SKILL.md·템플릿을 읽는다) → `passed: 185, failed: 0`.
- **특이 사항**: 3단계 승인 요약(`최종 PR 본문 — `)의 "되돌리기와 영향 범위는 이슈마다 첫 화면의 두 줄을 그대로 보여 줍니다" 문장은 plan 범위 밖이라 고치지 않았다.

---

### Task 6: git-qa 배포 후 확인 묶음

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 2건
- **보정 반영**: 1건
- **재시도**: 0회
- **테스트**: 323dbc3 · 실패 13건 (실제 SKILL.md·템플릿 통과 케이스 2건, 규칙·묶음이 없어 원본과 같아진 변형 사전 점검 11건)
- **대응 발견**: -
- **수행 내용 요약**: `git-qa/SKILL.md` 3단계에 `- **배포 후 확인**: ` 항목 행을, 4단계 `**자동 테스트 표시**` 블록 다음에 `**배포 후 확인 묶음**` 규칙(하위 `읽기`·`없을 때`·`조회 실패`, `읽기` 아래 `gh issue view --repo` 명령 블록과 `저장소`·`호스트`·`인자`)을 더했다. 체크리스트 템플릿 첫 이슈 블록(`Issue #5`)의 `#### 테스트 체크리스트` 다음에 `#### 배포 후 확인` 묶음과 예시 행을 더하고, 둘째 이슈 블록은 묶음 없이 두었다. 러너에 `배포 후 확인 묶음` 검사와 규칙 삭제·`## 결과 출력` 이동·구절 7개 삭제·3단계 행 삭제·템플릿 묶음 삭제·체크리스트 앞 이동 변형을 더했다. 구현 커밋 2accef7, `bash git-qa/tests/run-tests.sh` → `passed: 23, failed: 0`, `bash git-review/tests/run-tests.sh` → `passed: 250, failed: 0`.
- **특이 사항**: 새 규칙 블록은 `**자동 테스트 표시**` 블록 뒤에 두었다. 기존 `tc-moved` 변형은 `**자동 테스트 표시**`부터 `---`까지를 옮기므로 새 블록도 함께 옮겨지지만, 그 케이스의 판정(자동 테스트 표시 조항의 4단계 밖 이동)은 그대로다. 새 검사는 `**배포 후 확인 묶음**` 블록만 따로 뽑아 본다.

---

### Task 7: 완료 확인 문장의 "보이다" 표기 정리

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: - (문서만 고치는 Task, 테스트를 먼저 쓰지 않음)
- **대응 발견**: -
- **수행 내용 요약**: 구현 중 사용자 질문(2026-12-03)에서 나온 표기 정리를 Task로 더해 수행했다. `issue-work/SKILL.md` `### 완료 확인`의 "네 가지를 보인다"·"따로 보인다"를 "보여 준다"로, workflow 템플릿 `## 진행 루프` 그림과 5단계 행의 "줄 수를 보이고"를 "보여 주고"로 바꿨다. 러너가 검사하는 구절과 항목 이름 `보이는 값`은 그대로 두었다. 구현 커밋 af7b7de, `bash issue-work/tests/run-tests.sh` → `passed: 1308, failed: 0`, `bash issue-audit/tests/run-tests.sh` → `passed: 435, failed: 0`.
- **특이 사항**: plan `설계 결정` `시스템 구성`의 파일 목록은 두 파일을 이미 담고 있어 고치지 않았다(계획 감사 다시 받는 조건에 들지 않음). `.ai/90_issues/active/issue-workflow.md`(템플릿 사본)는 고치지 않았다.

---

### Task 8: 배포 후 확인 섹션 행 검사를 예시 행 글자 그대로로 좁힘

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 9091f26 · 실패 2건 (예시 행 내용 비움 격추, 예시 행 번호 붙임 격추)
- **대응 발견**: F-3
- **수행 내용 요약**: `check_deploy_section`이 섹션 안 체크 행(`- [ ] `·`- [x] `)을 모두 세고, 행마다 `- [ ] <확인할 결과 한 문장>`과 글자 그대로 같은지 보게 했다. 기존 판정(헤더 1개, 완료의 정의 다음 위치, AC 번호 행 0개, `없음` 구절)은 그대로 두었고 템플릿은 고치지 않았다. 러너에 예시 행 내용을 비운 변형과 `1. `을 붙인 변형, 각 `variant_differs` 사전 점검을 더했다. 구현 커밋 272e3a2, `bash issue-work/tests/run-tests.sh` → `passed: 1312, failed: 0`.
- **특이 사항**: 두 변형은 예시 행과 행 전체가 같은 줄만 바꾼다. 안내 주석 안의 같은 문자열을 바꾸지 않기 위해서다.

---

### Task 9: `## 완료의 정의`도 없는 이슈 본문의 배포 후 확인 섹션 위치

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 2ab414e · 실패 2건 (`운영 의존 AC 옮기기: 실제 SKILL.md 통과`, `완료 확인 후보 질의: 실제 SKILL.md 통과`)
- **대응 발견**: F-2
- **수행 내용 요약**: `issue-work/SKILL.md` 3-2 `운영 의존 AC`의 `섹션 편집` 행과 `### 완료 확인` `배포 후 확인 후보`의 `실행` 행에서 "`## 완료의 정의` 바로 다음에 만들고" 뒤에 "(`## 완료의 정의`도 없으면 본문 끝에 만든다)"를 더했다. 두 행의 나머지 문장은 바꾸지 않았다. 러너의 `OPS_MOVE`·`CAND_ASK`에 같은 구절을 더해 `drop_cases`가 삭제 변형을 만든다. 구현 커밋 57c8dd6, `bash issue-work/tests/run-tests.sh` → `passed: 1314, failed: 0`, `bash issue-audit/tests/run-tests.sh` → `passed: 435, failed: 0`.
- **특이 사항**: 테스트 커밋에서 새 구절의 삭제 변형 2건은 원본과 함께 위반이 나와 통과했다. 계획 감사 6차 F-11로 고친 `실패 확인`의 기대와 같다.

---

### Task 10: git-qa 조회 명령 줄의 `--repo` 인자 검사

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 5915733 · 실패 1건 (조회 명령 줄의 --repo 인자 삭제 격추)
- **대응 발견**: F-4
- **수행 내용 요약**: `deploy_scan`이 규칙 블록 안 코드 블록의 행(펜스 제외)에 `C` 표지를 붙이고, `check_deploy_skill`이 그 가운데 `gh issue view` 줄이 정확히 1개이며 그 줄에 `--repo '<저장소>'`가 있는지 보게 했다. 기존 `DEPLOY_PHRASES` 판정은 그대로 두었고 SKILL.md는 고치지 않았다. 러너에 명령 줄에서 ` --repo '<저장소>'`만 지운 변형과 `dq` 격추 케이스를 더했다. 구현 커밋 98f42dd, `bash git-qa/tests/run-tests.sh` → `passed: 24, failed: 0`.
- **특이 사항**: 지운 변형에도 규칙 문단의 "`--repo`에는" 구절이 남아 있어, 기존 `--repo` 구절 검사만으로는 통과했다.

---

### Task 11: 배포 후 확인 본문 조회의 GitHub MCP 폴백

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: f65cb41 · 실패 5건 (git-pr 실제 SKILL.md 리스크 항목 통과 1건, git-qa 실제 SKILL.md 통과 1건, 새 구절 삭제 변형 3건)
- **대응 발견**: F-5
- **수행 내용 요약**: `git-pr/SKILL.md` 리스크 항목의 `이슈 본문 조회` 아래 `인자` 다음과 `git-qa/SKILL.md` `**배포 후 확인 묶음**`의 `읽기` 아래 `인자` 다음에 같은 문장의 `MCP 폴백` 하위 행을 더했다. `gh`가 없거나 인증되지 않았을 때만 `github.com` 대상에서 GitHub MCP로 읽고, 다른 호스트이거나 MCP로도 못 읽으면 조회 실패, 인증된 `gh`가 실패하면 폴백하지 않는다. 러너는 git-pr `RISK_WANT`에 같은 행을 더하고(2026-12-03 승인한 완화), git-qa `DEPLOY_PHRASES`에 구절 3개를 더했다. 구현 커밋 4f95208, `bash git-pr/tests/run-tests.sh` → `passed: 236, failed: 0`, `bash git-qa/tests/run-tests.sh` → `passed: 27, failed: 0`, `bash git-review/tests/run-tests.sh` → `passed: 250, failed: 0`, `bash code-map/tests/run-tests.sh` → `passed: 185, failed: 0`.
- **특이 사항**: plan `실패 확인`이 `리스크 항목 문장: 실제 SKILL.md 통과`로 적은 git-pr 케이스의 실제 이름은 `머지 위험: 실제 SKILL.md 리스크 항목 통과`다(같은 `check_risk_item` 판정). git-qa 조건 구절(발동·금지 조건)의 검사는 원장 K-0070으로 넘겼다.

---

### Task 12: 운영 의존 AC를 함께 옮길 때의 대체 AC 조건

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 89d8b77 · 실패 1건 (`운영 의존 AC 옮기기: 실제 SKILL.md 통과`)
- **대응 발견**: F-6
- **수행 내용 요약**: `issue-work/SKILL.md` 3-2 `운영 의존 AC`의 `유일한 AC` 하위 행을 `남는 AC` 행으로 바꿨다. 옮기면 머지 전에 판정할 AC가 하나도 남지 않는 R이 있으면 이슈 본문을 고치기 전에 대체 AC를 먼저 제안하고, 함께 옮기는 AC가 여럿이어도 옮긴 뒤에 남는 AC로 판정한다. 다른 행은 바꾸지 않았다. 러너 `OPS_MOVE`에 구절 3개를 더해 `drop_cases`가 삭제 변형을 만든다. 구현 커밋 efdff65, `bash issue-work/tests/run-tests.sh` → `passed: 1317, failed: 0`, `bash issue-audit/tests/run-tests.sh` → `passed: 435, failed: 0`.
- **특이 사항**: 테스트 커밋에서 새 구절의 삭제 변형 3건은 원본과 함께 위반이 나와 통과했다(plan `실패 확인`의 예상과 같음).

---

### Task 13: git-qa 배포 후 확인 묶음 규칙을 닫힌 목록으로 검사

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 5bd0232 · 실패 4건 (조회 명령 줄 주석 처리, `--json body -q .body` 삭제, MCP 폴백 발동 조건 삭제, 금지 조건 삭제 격추)
- **대응 발견**: F-7, F-8
- **수행 내용 요약**: `git-qa/tests/run-tests.sh` `check_deploy_skill`의 `DEPLOY_PHRASES` 구절 판정을 닫힌 목록 판정으로 바꿨다. 기대 행 목록 `DEPLOY_WANT`는 지금 `git-qa/SKILL.md` `**배포 후 확인 묶음**` 블록(`deploy_scan`의 `B` 행) 그대로이고, 블록의 행이 개수·순서·글자 모두 같아야 한다. 헤더 개수, 3단계 항목 행, 코드 블록의 `gh issue view` 줄 검사는 그대로 두었고 `DEPLOY_PHRASES`는 삭제 변형을 만드는 데 계속 쓴다. SKILL.md는 고치지 않았다. 구현 커밋 da9e56a, `bash git-qa/tests/run-tests.sh` → `passed: 31, failed: 0`, `bash git-review/tests/run-tests.sh` → `passed: 250, failed: 0`.
- **특이 사항**: 블록 끝 빈 줄은 명령 치환이 양쪽 모두에서 떼므로 대조에 들지 않는다. `git-review` 러너는 주석에서만 git-qa를 언급하며 git-qa 파일을 읽지 않는다(확인용으로 실행).

---

### Task 14: 이슈 #156 조항 검사의 조건 구절 보강

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 1d99519 · 실패 28건 (조건 구절 삭제 격추, issue-work 26건·issue-audit 2건)
- **대응 발견**: F-7, F-8 (같은 종류의 근본 수정)
- **수행 내용 요약**: plan에 적은 조건 구절 28개를 `_COND` 배열 9개(issue-work `DT_PHRASES_COND`·`DEPLOY_SEC_COND`·`OPS_CREATE_COND`·`OPS_MOVE_COND`·`OPS_IMPL_COND`·`CAND_ASK_COND`·`CAND_NOTE_COND`·`JUDGE_ENV_COND`, issue-audit `TV_PHRASES_COND`)로 원래 목록 옆에 두고, 구절마다 그 구절만 지운 변형의 격추 케이스와 `variant_differs`·`changed` 사전 점검을 더했다. 검사 함수 9개가 짝이 되는 `_COND` 배열도 읽게 했고, `check_cand_line`은 `## 모델 기록` 범위에서 조건 구절을 찾는다. 기존 목록과 판정, SKILL.md·템플릿은 그대로다. 구현 커밋 775f10b, `bash issue-work/tests/run-tests.sh` → `passed: 1369, failed: 0`, `bash issue-audit/tests/run-tests.sh` → `passed: 437, failed: 0`.
- **특이 사항**: issue-work SKILL.md에 여러 번 나오는 구절 3개("이슈 본문에 `## 배포 후 확인`이 없으면"·"값이 `없음`이면" 2회, "사용자가 승인할 때만" 3회)는 새 헬퍼 `drop_in_item`으로 검사하는 항목 블록 안에서만 지웠다. 나머지 구절은 대상 파일에 한 번씩만 있어 파일에서 지웠다.

---

### Task N (고정): 마무리

- **결과**: 완료
- **수행 내용 요약**: PR 대기(git-pr로 생성)
- **특이 사항**: 전체 회귀(러너 15개) 통과, 코드맵 색인 갱신, AC1~AC11 체크, ADR 0034 신설과 ADR 0026·0033 일부 변경, 명세 3종·승인 게이트 정책·AI-CONTEXT 갱신. K-0070은 PR 생성 뒤 git-pr 원장 해소 기재로 종결한다.
