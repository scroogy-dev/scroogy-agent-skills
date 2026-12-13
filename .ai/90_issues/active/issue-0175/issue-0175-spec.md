# Issue #175 스펙 issue-audit: 발견 번호 헬퍼가 UTF-8 같은 단어 안의 F-<숫자>를 발견 번호로 읽지 않는다

## 목표 (Goal)

issue-audit 발견 번호 헬퍼가 `UTF-8` 같은 단어 안의 `F-<숫자>`를 발견 번호로 읽지 않아, 로케일·인코딩 이름이 든 리포트에서도 다음 발견 번호가 건너뛰지 않는다.

---

## 요구사항 (Requirements)

### 포함

- R1: 발견 번호 헬퍼는 앞 글자가 영숫자·`_`·`-`인 `F-<숫자>`를 발견 번호로 읽지 않는다. (함께 해소: K-0049)
- R2: 발견 번호 헬퍼는 표 칸·백틱 안·줄 첫머리의 `F-<숫자>`를 지금처럼 발견 번호로 읽는다.

### 제외

- 숫자 뒤쪽 경계(`F-12abc`): 불필요(리포트에 나온 사례가 없다)
- 번호 계승 규칙과 issue-audit `SKILL.md` 절차 변경: 불필요(헬퍼의 번호 추출만 고친다)

---

## 완료의 정의 (Definition of Done)

- [ ] AC1: 앞 글자가 영숫자·`_`·`-`인 `F-<숫자>`(`UTF-8`, `en_US.UTF-8`, `X_F-3`, `X-F-3`)만 있는 리포트에서 헬퍼는 `1`을 출력한다. (R1)
- [ ] AC2: 이슈 #147 계획 감사 1차 리포트(발견 F-1~F-4, 본문에 `UTF-8` 포함)에서 헬퍼는 `5`를 출력한다. (R1)
- [ ] AC3: 표 칸·백틱 안·줄 첫머리의 `F-<숫자>`가 `UTF-8`과 함께 있는 리포트에서 헬퍼는 그 발견 번호 가운데 최대값 + 1을 출력한다. (R2)

---

## 결정 사항 (Decisions)

- D1 앞 글자 판정 대상: 앞 글자 판정 대상은 영숫자·`_`·`-`이고, 원장 K-0049의 고칠 방향을 따른다.
- D2 머리 주석: 헬퍼 머리 주석의 매칭 설명(템플릿 자리표시자 줄)을 새 규칙에 맞춘다.
- D3 판정 수단(사용자 결정): AC1 새 테스트, AC2 기존 판정(`issue-audit/scripts/next-finding-number.sh .ai/90_issues/archive/issue-0147/issue-0147-plan-audit-report-1.md`의 출력이 `5`), AC3 새 테스트. 위임 경로 승인(2026-12-13)으로 권장대로 정한 것으로 본다.
- D4 진행 경로(사용자 결정): 위임 경로로 진행한다(2026-12-13 승인). #169를 스킬로 옮기기 전의 시험이며, 진행 규칙은 #169 3-1 질문 단계의 답(Q1·Q3·Q4·Q5)을 따른다.

---

## 연관 문서

| 문서 | 역할 |
|------|------|
| `.ai/70_ledger/active/K-0049-next-finding-number-matches-utf8.md` | 원장 항목. 재현 명령과 고칠 방향 |
| `issue-audit/scripts/next-finding-number.sh` 46행 | 확인한 사실: `grep -ohE 'F-[0-9]+'`로 앞 경계 없이 번호를 뽑는다 |
| `.ai/90_issues/archive/issue-0147/issue-0147-plan-audit-report-1.md` | 확인한 사실: 2026-12-13 실행 결과 `9`. 발견 F-1~F-4 외에 `UTF-8`에서 `F-8`이 28회 잡힌다 |
| `issue-audit/tests/run-tests.sh` `next-finding-number` 구역 | 확인한 사실: 번호 계승 케이스와 템플릿 자리표시자 케이스가 있고 앞 경계 케이스는 없다. 2026-12-13 기준 러너 455건 통과 |
| `.ai/40_domain/specs/issue-audit.md` | 발견 번호 계승 명세 |
| `.ai/50_adr/active/0001-skill-deterministic-helper-test-convention.md` | 헬퍼 테스트는 `<skill>/tests/`에 둔다 |
