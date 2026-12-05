# Issue #158 스펙 install-skills: 삭제 명령 예시를 ${변수:?} 형태로 바꿔 Claude Code 안전 검사에 막히지 않게 한다

## 목표 (Goal)

`/install-skills` 실행 중 기존 설치본 삭제 명령이 Claude Code 기본 안전 검사에 막히지 않는다.

---

## 요구사항 (Requirements)

### 포함

- R1: 2단계 `--clear` 예시의 삭제 명령이 대상 경로 변수가 비어 있으면 아무것도 지우지 않고 멈춘다.
- R2: 5단계 클린 설치 예시와 rsync fallback 주석의 삭제 명령이 대상 경로 변수가 비어 있으면 아무것도 지우지 않고 멈춘다.
- R3: `install-skills/tests/run-tests.sh`가 SKILL.md의 삭제 명령이 옛 형태로 돌아가면 실패한다.

### 제외

- 설치 절차의 동작(클린 설치, 배포 제외 패턴, 검증 헬퍼) 변경: 불필요(이번 원인은 삭제 명령의 표기뿐이다)
- `install-skills/tests/run-tests.sh`의 `trap 'rm -rf "$sandbox"' EXIT`: 불필요(`sandbox`는 `mktemp -d` 값이고 테스트 파일은 배포되지 않아 설치 중 실행되지 않는다)
- `ai-workspace/SKILL.md`의 `rm -rf .ai`·`rm -rf .ai/20_templates/*`: 불필요(변수 없는 상대 경로라 같은 검사 조건에 해당하지 않는다)

---

## 완료의 정의 (Definition of Done)

- [ ] AC1: `install-skills/SKILL.md`의 `rm -rf` 명령(주석 포함)은 삭제 대상 경로 안의 변수를 모두 `${변수:?}` 형태로 쓴다. (R1, R2)
- [ ] AC2: 2단계·5단계·fallback 주석의 삭제 명령을 경로 변수가 빈 값인 상태로 실행하면 파일을 하나도 지우지 않고 0이 아닌 종료 코드로 멈춘다. (R1, R2)
- [ ] AC3: `install-skills/tests/run-tests.sh`는 SKILL.md에 `${변수:?}` 형태가 아닌 변수를 쓴 `rm -rf` 명령이 있으면 실패하고, 고친 SKILL.md에서는 전체 통과한다. (R3)

---

## 결정 사항 (Decisions)

- D1 2단계 형태: 2단계 예시는 자리표시자 `<target-skills-dir>` 대신 5단계와 같은 `target` 변수를 써서 `"${target:?}"/*` 형태로 적는다.
- D2 5단계 형태: 5단계 예시는 `"${target:?}/${s:?}"` 형태로 적는다. 2026-12-05 실행에서 이 형태가 안전 검사를 통과했다.
- D3 fallback 주석: rsync fallback 주석의 `rm -rf "$target/$s/tests"`도 같은 형태로 고친다.
- D4 회귀 방지 방식: 기존 SKILL.md 스니펫 스모크 테스트(`run-tests.sh`)에 형태 검사와 빈 변수 실행 검사를 더한다.
- D5 안전 검사 통과 확인: 실제 안전 검사 통과는 머지 후 재설치로만 확인할 수 있어 AC가 아니라 이슈 본문 `## 배포 후 확인`에 둔다.
- D6 삭제 명령의 범위: R1·R2·AC2의 "삭제 명령"은 `rm -rf`와 `find … -delete`를 가리킨다. fallback 주석의 `find "$target/$s" -name '*.test.*' -delete`도 경로 변수가 비면 `/` 아래를 지우므로 `"${target:?}/${s:?}"` 형태로 고친다. 같은 주석의 `cp -r "$s" "$target/"`는 지우지 않는 명령이라 고치지 않는다. AC1·AC3는 문장대로 `rm -rf`만 가리키고, R3은 AC3으로 판정하므로 `rm -rf`만 본다. `find … -delete`의 형태 검사는 빈 변수 실행으로 AC2를 판정하기 위한 전제로 AC2에 둔다.
- D7 `rm -rf` 명령의 표기 범위: AC1·AC3의 `rm -rf` 명령은 `rm`과 `-rf` 사이의 공백이 여러 칸이거나 탭이어도 같은 명령으로 본다. `-fr`·`-r -f`·`-Rf` 같은 옵션 표기 변형은 대상이 아니다. AC3의 "고친 SKILL.md"는 `rm`과 `-rf` 사이 공백만 이 범위 안에서 다르게 쓴 SKILL.md를 모두 가리키며, 삭제 명령마다 표기가 달라도 같다.
- D8 삭제 명령의 경로 변수: AC2가 보는 경로 변수는 2단계 `rm -rf`가 `target`, 5단계 `rm -rf`와 fallback 주석의 `rm -rf`·`find … -delete`가 `target`·`s`다. 이 가운데 하나라도 빠지면(고정 문자열로 바뀌는 등) AC2를 충족하지 않은 것으로 본다.

---

## 변경 이력

| 시점 | 바뀐 것 | 분류 | 계기 |
|------|---------|------|------|
| 1회차 계획 감사 1차 (2026-12-05) | D6 | 구체화 (사용자 승인) | 계획 감사 F-1 |
| 1회차 계획 감사 2차 (2026-12-05) | D6 (R3 판정 범위 문구) | 구체화 (사용자 승인) | 계획 감사 F-4 |
| 2회차 계획 수립 (2026-12-05) | D7 | 구체화 | 최종 감사 1차 F-1 |
| 2회차 계획 수립 (2026-12-05) | D8 | 구체화 | 최종 감사 1차 F-3 |
| 4회차 계획 수립 (2026-12-05) | D7 (AC3 "고친 SKILL.md"의 범위 문구) | 구체화 | 최종 감사 3차 F-5 |
| 4회차 계획 수립 (2026-12-05) | 커밋한 테스트 `공백 변형 사본(두 칸)`·`공백 변형 사본(탭)` 2건을 `변형 입력` 검사 6건으로 대체 | 완화 (사용자 승인) | 최종 감사 3차 F-5 |

---

## 연관 문서

| 문서 | 역할 |
|------|------|
| `.ai/40_domain/specs/install-skills.md` | install-skills 대상 경로·`--clear`·배포 제외 요건. 13행이 `--clear`는 디렉토리 자체를 유지한다고 적는다 |
| `.ai/50_adr/active/0001-skill-deterministic-helper-test-convention.md` | 헬퍼 테스트를 `<skill>/tests/`에 두고 배포에서 제외하는 규칙 |
| `.ai/50_adr/active/0009-install-skills-self-install.md` | install-skills self-install과 홈 설치본 우선 실행 (배포 후 확인이 홈 설치본으로 판정되는 근거) |
| `install-skills/SKILL.md:81` | 확인한 사실: 2단계 예시가 `rm -rf <target-skills-dir>/*`다 |
| `install-skills/SKILL.md:93` | 확인한 사실: 5단계 예시가 `rm -rf "$target/$s"`다 |
| `install-skills/SKILL.md:96` | 확인한 사실: rsync fallback 주석이 `rm -rf "$target/$s/tests"`를 쓴다 |
| `install-skills/tests/run-tests.sh:104` | 확인한 사실: SKILL.md bash 블록을 표지 문자열로 추출해 실행하는 스니펫 스모크 테스트가 있다 |
| `.ai/60_codebase/install-skills/install-call-flow.md:19,22` | 확인한 사실: 호출 흐름 색인이 2단계 `rm -rf <target>/*`, 5단계 `rm -rf "$target/$s"`를 옛 형태로 적고 있다 |
