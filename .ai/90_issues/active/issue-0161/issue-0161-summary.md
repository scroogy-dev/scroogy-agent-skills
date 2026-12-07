# Issue #161 실행요약 git-pr·git-pr-feedback: 정규화하지 못한 원격 URL 원문을 출력하지 않고 git-pr도 push 전에 push URL을 대조한다

> 스펙: [issue-0161-spec.md](./issue-0161-spec.md) | 계획: [issue-0161-plan.md](./issue-0161-plan.md)

## 다음 작업

> ▶️ 다음 작업: Task N(마무리). 전체 회귀 → 색인 → 충족 AC 체크 → repo 고유 마무리 → `--clear` → PR

## 모델 기록

| 구분 | 모델 | effort |
|------|------|--------|
| 계획 모델 | Anthropic, Claude Opus 5.5 (claude-opus-5-5) | high |
| 계획 audit 모델 | Google, Gemini 4 Neon (gemini-4-neon-high) | High |
| 구현 모델 | Anthropic, Claude Opus 5.5 (claude-opus-5-5) | high |
| 최종 audit 모델 | OpenAI, GPT-6.2 Astra (gpt-6.2-astra) | high |

- **계획 감사**: 수행 · 발견 4건 · 보정 2건

- **이슈 본문 갱신**: 대상 아님

- **배포 후 확인 후보**: 없음

---

## 루프 기록

| 회차 | 바뀐 것 | 다시 시작한 단계 | 계획 검증 커밋 | 구현 검증 커밋 | 검증 결과 | 결정 |
|------|---------|------------------|----------------|----------------|-----------|------|
| 1 | spec·plan·summary 작성, 설계 결정(`usage()` 출력 범위)·테스트 계획 AC5·Task 1~4 (계획 감사 1차 보정 F-1·F-2, F-3·F-4는 K-0077·K-0078 이관) | - | 3d31dbf | 7daf1ca | 계획 1차: 1단계 충족(PASS), 2단계 주의(WARN), 조건부 적합(CONDITIONAL) · 계획 2차: 1단계 충족(PASS), 2단계 통과(PASS), 적합(PASS) · 최종 1차: 1단계 미충족(FAIL), 2단계 주의(WARN), 부적합(FAIL), 8/10 | 다음 회차 |
| 2 | 설계 결정(push 전 확인 블록의 실패 전파, 블록 실행 검사 방식)·테스트 계획 AC4·AC5·Task 5~6 (최종 1차 F-1·F-2 반영) | 계획 검증 | db799f4 | cd372a4 | 계획 3차: 1단계 충족(PASS), 2단계 통과(PASS), 적합(PASS) · 최종 2차: 1단계 충족(PASS), 2단계 통과(PASS), 적합(PASS), 12/12 | 마무리 |

---

## 종류별 발견

| 종류 | 발견 | 회차 | 고친 Task |
|------|------|------|-----------|
| 검사 실패 미전파 | F-1 | 1 | Task 5 |
| 회귀 테스트 누락 | F-2 | 1 | Task 6 |
| 테스트 경로 치환 | F-3 | 2 | 이관 K-0079 |

---

## Task별 수행 결과

### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **수행 내용 요약**: 전제·모호점 2건을 질의해 spec 결정 사항에 반영했다. D8 원문 제거 범위(SHA 형식 오류 행·원격 조회 실패 행은 그대로 둠), D9 K-0077·K-0078 처리(함께 해소로 넣지 않고 구현으로 원인을 함께 막으며 종결은 git-pr 원장 대조에서 정함). D9에 맞춰 plan Task 1 `테스트 먼저`에 `GIT_ALLOW_PROTOCOL=file`, Task 3 `테스트 먼저`·구현에 필수 인자·빈 `--repo` 사용오류 케이스를 더했다
- **특이 사항**: 바뀐 것은 spec `결정 사항`·`변경 이력`과 plan Task 1·3 본문뿐이다. AC·요구사항, `설계 결정`, `테스트 계획`은 바뀌지 않아 계획 감사를 다시 받지 않는다

---

### Task 1: verify-push.sh의 URL·인자 원문 출력 제거

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: c8f8841 · 실패 7건
- **대응 발견**: -
- **수행 내용 요약**: 정규화 실패 위반 행 3곳(`--normalize` 입력·fetch URL·push URL)을 종류와 기대 형식만 적게 바꾸고, 알 수 없는 인자는 옵션 이름 형식일 때만 이름을, 아니면 몇 번째 인자인지만 적게 했다. `usage()`는 셋째 행부터 첫 비주석 행 직전까지 출력한다. 구현 커밋 d4dfede, `bash git-pr-feedback/tests/run-tests.sh` 56 통과·0 실패
- **특이 사항**: fetch·push URL 케이스에 `GIT_ALLOW_PROTOCOL=file`을 붙였다(spec D9, K-0078 원인). 옵션 이름 형식이 아닌 `--token=<값>` 인자도 위치만 적는 케이스를 더했다

---

### Task 2: verify-submit.sh의 URL·인자 원문 출력 제거

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: dad8039 · 실패 4건
- **대응 발견**: -
- **수행 내용 요약**: `--normalize` 정규화 실패 위반 행을 종류와 기대 형식만 적게 바꾸고, 알 수 없는 인자 오류와 `usage()` 출력 범위를 Task 1과 같은 방식으로 바꿨다. 구현 커밋 b497ef8, `bash git-pr/tests/run-tests.sh` 242 통과·0 실패
- **특이 사항**: `--help` 케이스 2건은 테스트 커밋 시점에도 통과했다. 기존 고정 범위(`3,26p`)가 마침 머리 주석 끝과 맞았기 때문이며, Task 3에서 머리 주석이 늘 때 잘리지 않는지 보는 회귀 방지용으로 둔다

---

### Task 3: verify-submit.sh에 원격 URL 대조 모드 추가

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 6605d40 · 실패 8건
- **대응 발견**: -
- **수행 내용 요약**: `verify-submit.sh --remote <원격> --repo <호스트/소유자/저장소>` 모드를 더했다. fetch URL 정규화 결과 일치, push URL 정확히 1개와 각 정규화 결과 일치를 보고 위반을 1행씩 출력한다. 머리 주석의 설명·사용법·옵션·종료 코드를 새 모드에 맞췄다. 구현 커밋 0a08b1f, `bash git-pr/tests/run-tests.sh` 257 통과·0 실패
- **특이 사항**: spec D9대로 `--remote` 누락·빈 값, 빈 `--repo`, `git` 부재를 종료 코드 2로 거른다. 함께 쓸 수 없는 옵션은 값 유무가 아니라 옵션을 줬는지로 판정해 `--repo ''`나 `--branch ''`로 우회하지 못하게 했다(K-0077 원인). 사용오류 케이스 6건은 테스트 커밋 시점에 `--repo`가 알 수 없는 옵션이라 종료 코드 2로 통과했고, 구현 뒤 각 케이스가 의도한 사유 행으로 끝나는 것을 따로 확인했다. 새 모드는 원격에 접속하지 않아 네트워크 차단 전제가 필요 없다

---

### Task 4: git-pr 4단계 push 전 확인을 새 모드로 바꾸기

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 794921e · 실패 3건
- **대응 발견**: -
- **수행 내용 요약**: `git-pr/SKILL.md` 4단계의 대상 저장소 재확인 문단에 push URL을 대조하는 이유와 `--repo`에 넘기는 값을 적고, 생성 전 확인 코드 블록의 `--normalize "$(git remote get-url …)"` 줄을 새 모드 호출로 바꿨다. 헬퍼 설명 줄의 종료 코드, push를 승인받지 않은 경우의 문장, 원장 해소 기재 5번 항목도 새 모드에 맞췄다. 구현 커밋 4fabe0c, `bash git-pr/tests/run-tests.sh` 260 통과·0 실패
- **특이 사항**: git-pr SKILL.md를 읽는 다른 러너(code-map, git-review)도 통과를 확인했다. 1단계 같은 저장소 판정의 `--normalize`는 spec D7대로 그대로 두었다

---

### Task 5: git-pr 4단계 push 전 확인 블록이 실패에서 멈추게 하기

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: 7cb34a5 · 실패 4건
- **대응 발견**: 최종 1차 F-1
- **수행 내용 요약**: `git-pr/SKILL.md` 4단계 생성 전 확인 블록의 네 명령(원격 URL 대조 → 로컬 head → `git push -u` → 원격 head)을 줄 끝 `&&`로 이은 한 체인으로 바꾸고, 헬퍼 설명 문단에 체인으로 잇는 이유와 `set -e`를 쓰지 않는 이유를, push를 승인받지 않은 경우의 문장에 `git push -u` 줄만 빼고 같은 체인으로 잇는다는 내용을 적었다. 러너에 4단계 블록을 가짜 헬퍼·가짜 `git`으로 실제 실행하는 검사 5건과 줄 끝 `&&` 단언을 더했다. 구현 커밋 6b7bad0, `bash git-pr/tests/run-tests.sh` 266 통과·0 실패
- **특이 사항**: 테스트 커밋 시점의 실패 4건은 계획한 원격 URL 실패·로컬 head 실패·줄 끝 `&&` 단언 3건에, push 줄을 뺀 블록의 원격 URL 실패 케이스 1건이 더해진 것이다(줄마다 독립이라 원격 head 대조가 실행됨). 4단계 조항 검사의 명령 줄 종류·순서 기대값은 바꾸지 않았다. git-pr SKILL.md를 읽는 `code-map`(185 통과)·`git-review`(250 통과) 러너도 0 실패

---

### Task 6: 원격 URL 대조 모드의 git 부재 회귀 테스트 추가

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5.5 (claude-opus-5-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: b5fd356 · 실패 0건
- **대응 발견**: 최종 1차 F-2
- **수행 내용 요약**: `git-pr/tests/run-tests.sh` 원격 URL 대조 섹션에 빈 디렉토리만 든 `PATH`로 `"$BASH" "$SUBMIT" --remote same --repo "$TARGET"`을 실행해 종료 코드 2와 표준 오류의 `error: git 을 찾을 수 없습니다` 행을 보는 케이스를 더했다. 헬퍼는 바꾸지 않았다. `bash git-pr/tests/run-tests.sh` 267 통과·0 실패
- **특이 사항**: 헬퍼에 검사가 이미 있어 새 케이스는 처음부터 통과했다. 작업 트리에서 `verify-submit.sh` 126행의 `command -v git` 줄을 잠시 지우면 새 케이스가 종료 코드 1로 실패하는 것을 확인했고(`원격을 찾을 수 없습니다` 위반은 표준 출력이라 표준 오류는 빈 값), 헬퍼를 되돌린 뒤 테스트만 커밋했다

---

### Task N (고정): 마무리

- **결과**:
- **수행 내용 요약**:
- **특이 사항**:
