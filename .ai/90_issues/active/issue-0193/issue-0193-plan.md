# Issue #0193 실행계획 ai-workspace: IntelliJ MCP용 IDE 도구 우선 규칙(ide-tools.md)을 제거하고, update가 이미 배포된 파일과 안내도 행을 지운다

> 스펙: [issue-0193-spec.md](./issue-0193-spec.md)

---

## 계획 종료 게이트 (고정)

<!--
이 블록은 모든 이슈 계획에 고정한다. 삭제하지 말 것.
plan 작성을 끝내기 직전에 수행하는 자기점검이며, 실행 Task가 아니라 "plan 작성 절차"라 Tasks 앞에 둔다.
문서를 쓴 주체와 읽는 주체가 다를 수 있다는 것만 전제한다 — 다른 모델이든, 세션 교체 후의 같은 모델이든 같다.
-->

> **점검 질문**: 이 spec/plan만 보고, 작성에 참여하지 않은 쪽이 구현에 필요한 내용을 스스로 알 수 있는가?

- [x] 점검 완료
- **점검 대상** (작성 중 머릿속에만 있었던 것):
  - 코드베이스 관례 — 이 repo에서만 통하는 패턴·명명·배치 규칙
  - 버전·환경 제약 — 특정 버전·플랫폼·도구에 묶인 조건
  - 검토 후 버린 대안과 그 이유
  - 사용자와의 합의로만 정해진 값
- **발견 시 조치**: 제품·도메인 내용은 spec `## 결정 사항`에, 설계 내용은 plan `## 설계 결정`에 적는다. 발견이 없으면 체크만 한다.

---

## 설계 결정

- **시스템 구성**: `sync-owned.sh`에 안내도 규칙 표의 행을 지우는 모드 하나를 더한다. 새 파일은 새 ADR뿐이고, 규칙 파일과 그 파일만 쓰던 도구를 지운다.
- **행 삭제를 두는 자리**: `ai-workspace/scripts/sync-owned.sh`의 새 모드 `--drop-rule <규칙 파일 경로> <.ai 디렉토리>`다.
  - 호출: `"$sync" --drop-rule '.ai/10_rules/ide-tools.md' '.ai'`. 인자가 셋이라 지금의 인자 수 검사를 그대로 쓴다. 경로가 `.ai/10_rules/<이름>.md` 형식이 아니면 사용 오류(종료 코드 2)다.
  - 다시 쓰는 코드: `target_problem`, `unsupported_form`, `split_md`, `write_file`, `MD_TRACK_AWK`를 그대로 쓴다. `MD_TRACK_AWK`는 `check-context.sh`와 사본이라 고치지 않는다.
  - 판정 순서: ① 안내도가 없으면 끝낸다. ② 읽을 수 없으면 실패다. ③ `|`로 시작하고 경로가 든 행이 없으면 끝낸다. ④ 지원하지 않는 형식, 닫히지 않은 펜스·주석, `## 프로젝트 규칙` 중복이면 실패다. ⑤ 첫 표에서 `파일` 칸이 같은 행을 지운다. ③이 ④보다 먼저여야 지울 것이 없는 저장소가 형식 때문에 실패하지 않는다(D12, AC5).
  - 칸 비교: 둘째 `|` 칸에서 백틱과 양끝 공백을 빼고 견준다. `check-context.sh`의 표준 행 검사와 같다.
  - 출력: 지운 행마다 `삭제: AI-CONTEXT.md 규칙 표 행 — <행 원문>`, 실패는 `실패: AI-CONTEXT.md 규칙 표 행 — <사유>`다. 줄 끝의 CR만 빼고 행을 그대로 적는다. 종료 코드는 지금 규칙(0·1·2)을 따른다.
- **규칙 파일 삭제를 두는 자리**: update-1 코드 블록의 `rm -f`다. 프로파일 분기 밖에 둔다(D8). 스킬로 옮긴 파일 5개와 사유가 달라 주석을 따로 단다.
- **update에서의 순서**: update-4의 `#### 멱등 보강 검사 (신규)` 앞에 `#### 폐기한 규칙 행 정리`를 두고 거기서 헬퍼를 부른다.
  - 검사보다 먼저인 이유: 지울 행 때문에 행 순서 어긋남이 보고되어 필요 없는 정렬 질의가 나오는 것을 막는다.
  - `#### 표준 구간 최신화`는 update-4의 마지막 소절로 남아야 한다. 러너의 `update-4 소절 위치`가 이를 본다.
- **완료 보고**: update-5 목록에 "지운 규칙 표 행의 원문" 항목을 더하고 `sync-owned.sh` 출력의 `삭제:` 행을 그대로 옮기게 한다(R5).
- **검사 표**: update-4 표에서 `ide-tools.md` 행 항목을 빼 15개 항목이 14개, 헬퍼 판정이 13종에서 12종이 된다. 이 수를 적은 곳은 `SKILL.md`, `check-context.sh` 머리 주석, `run-tests.sh`, 명세, update 흐름 색인이다. `네 행 검사`는 `세 행 검사`가 된다.
- **되돌리기 어려운 변경의 판단**: git-pr 신호 4(머지 뒤 저장소 밖에 사본이 남는 변경)에 해당하고 값은 `추가 조치 필요`다.
  - 이유: 설치한 스킬로 update한 저장소에서 `ide-tools.md`와 안내도 행이 지워진다. 이 PR을 되돌려도 그 저장소는 저절로 돌아오지 않는다.
  - 조치: 되돌린 스킬을 다시 설치하고 그 저장소에서 update를 실행하면 파일과 표준 행이 다시 들어간다. 사용자가 고친 행 설명은 완료 보고에 남은 원문이나 그 저장소의 git 이력에서 옮긴다.
  - 해당하지 않는 신호: 1(저장된 데이터)은 git으로 관리하는 문서라, 2(저장소 밖에 결과가 남는 동작)는 실행한 저장소 안의 파일만 바꿔서, 3(공개 계약)은 헬퍼에 모드를 더할 뿐 기존 인자와 출력 형식을 바꾸지 않아서 해당하지 않는다.
- **영향 모듈과 순서의 근거**: Task 1이 배포를 끊고 Task 2가 이미 배포된 것을 지운다. Task 2의 이 저장소 사본 정리는 새 모드를 써서 한다. Task 3의 문서는 앞의 두 Task가 정한 이름을 적는다.
- **관례**
  - 문자열 비교: 헬퍼와 러너는 `LC_ALL=C`로 실행한다. macOS `awk`의 `==`는 en_US.UTF-8에서 다른 한글을 같다고 본다.
  - bash 3.2: 명령 치환 안의 `case` 문은 `(패턴)` 형태로 쓴다. `pipefail` 아래에서 `grep -q`로 파이프를 받지 않는다.
  - 격추 사본: 규칙마다 그 코드를 지우거나 뒤집은 사본이 기대한 위반을 내는지 함께 본다. `sub_str`, `drop_line`, `prof_kill` 형태를 따른다.
  - `check-context.sh`의 `usage`는 3~28행을 그대로 출력한다. 머리 주석의 줄 수를 바꾸면 이 범위도 맞춘다.
- **#191과 겹치는 파일**: `.ai/AI-CONTEXT.md`와 ADR·도메인·코드맵의 `index.md`는 #191도 고친다. 이 이슈와 관계없는 줄, 정렬, 공백은 고치지 않는다.
  - 새 ADR 번호는 지금 기준 0042다. 쓰기 직전에 `active/`, `superseded/`, `scroogy-dev/issue-0191` 브랜치의 ADR 번호를 보고 겹치면 다음 번호를 쓴다.
- **고치지 않는 원장**: K-0017과 K-0112는 함께 해소하지 않는다(소유자 결정). 러너에 있던 `rm -rf` 줄과 K-0112가 적은 줄 번호는 그대로 둔다.

### 지우거나 바꾸는 기존 검사

소유자가 승인한 완화(D10)의 대상이다. 이 목록이 전부다. 건수는 변경 전 275건 기준이고, 지우는 것은 33건이다.

| 대상 | 처리 | 내용 | Task |
|------|------|------|------|
| `run-tests.sh` `update-1 IDE 도구 우선 규칙 복사` 절 | 삭제 4건 | dev 신규·구버전 덮어쓰기·doc 미복사 통과 1건, 격추 3건 | 1 |
| `run-tests.sh` `ide-tools 결정 목록` 절 | 삭제 20건 | 결정 목록 일치 1건과 격추 10건, 도구 목록 대조 9건 | 1 |
| `run-tests.sh` `항목별 누락 검사` | 삭제 4건 | `ide-tools 행 누락(dev 선언)`, `경로가 확장 열에만 있음`, `doc 선언이면 무보고`, `비표준 선언이면 무보고`. `testing-principles` 행의 같은 검사 4건은 남는다 | 1 |
| `run-tests.sh` `항목별 누락 검사` | 기대값 변경 2건 | `2열 구버전 표에서도 … 행 누락`(PR #137 반례)과 `2열 표 헤더 이름이 다르면 행 검사 건너뜀`이 보는 행을 `ide-tools.md`에서 `testing-principles.md`로 바꾼다 | 1 |
| `run-tests.sh` `프로젝트 규칙 표 상태 3분기` | 삭제 1건 | `legacy-two-col`의 `ide-tools.md 행 누락 보고`. 나머지 세 행은 남는다 | 1 |
| `run-tests.sh` `검사 표 행 수` | 기대값 변경 1건 | 15행을 14행으로, 문구의 13종을 12종으로 바꾼다 | 1 |
| `run-tests.sh` `context-loading 제약 문장` | 기대값 변경 1건 | 통과 검사의 테스트 절 항목을 3개에서 2개로 바꾸고 `IDE 도구 라우팅` 조건을 뺀다 | 1 |
| `run-tests.sh` `context-loading 제약 문장` | 삭제 4건 | `ide-tools 라우팅` 격추 4건(코드 절 삭제, 테스트 절 삭제, 다른 절로 이동, 다른 절에 중복) | 1 |
| `fixtures/update4-idempotent/`의 기대 파일 7개 | 기대값 변경 | `legacy-two-col`, `missing-rows`, `no-rules-section`, `no-rules-section-mismatch`, `no-rules-table`, `no-rules-table-mismatch`, `unsorted-rows`의 `.expected.md`에서 `ide-tools.md` 행을 뺀다 | 1 |
| `fixtures/update4-idempotent/unsorted-rows.input.md`, `README.md` | 입력과 설명 변경 | 입력에서 `ide-tools.md` 행을 빼고, README의 표준 행 수(4→3, 2→1)와 항목 수(6→5)를 고친다 | 1 |
| `ai-workspace/tests/check-ide-tool-list.sh`, `fixtures/ide-tool-list/` | 파일 삭제 | 결정 목록만 읽는 대조 스크립트와 도구 이름 목록 사본 | 1 |

지운 검사에만 쓰던 러너의 함수와 변수(`ide_update1_violations`, `IDE_*`, `dv_*`, `m_ide*`, `ctx_ide_items`, `ctx_drop_ide_in`, `ctx_move_ide` 등)와 주석도 함께 지운다.

---

## 테스트 계획

> **검증 레벨**: 낮을수록 좋다(자동 검증에 가까움). 기본은 L1이다.
>
> - `[D]`  L1 결정적: 명령이 합/불을 판정하며 사람 판단이 없다
> - `[QD]` L2 준결정적: 다른 AI나 기준 체크리스트가 채점한다
> - `[ND]` L3 비결정적: 사람이 직접 읽고 판단한다
>
> **문서를 대상으로 검증할 때는 문구가 아니라 행 구조를 셉니다**. 같은 문구가 주석·안내문에도 등장하므로
> `grep -c '<문구>'`는 실제 구조가 없어도 통과합니다. 헤더는 `^## `, Task는 `^### Task `,
> 필드는 `^- \*\*…\*\*:`로 앵커를 고정하고, 명령은 작업 디렉토리에 의존하지 않게 repo 루트 기준 경로로 적습니다.
> **검증 명령 보정은 반례 격추가 아니라 불변식 전수 명세로 합니다**. 지적된 변형 하나만 막으면 이웃 변형이
> 다음 감사에서 재발하므로, 기대 구조를 열거하고 "그 외 0건"까지 판정에 넣습니다.

| AC | 레벨 | 층 | 테스트 | 단위로 못 보는 이유 | 확인 |
|----|------|----|--------|---------------------|------|
| AC1 | [D] | 단위 | `ai-workspace/tests/run-tests.sh`: `init 설치: ide-tools 미배포` 묶음. init-1 코드 블록을 임시 저장소에서 dev로 실행해 파일, 규칙 표 행, `context-loading.md`의 언급이 없는지 보고, 템플릿 사본에 셋을 하나씩 되돌린 격추를 둔다 | - | 최종 1차 |
| AC2 | [D] | - | 아래 AC2 명령: `ide-tools.md` 행이 없는 dev 템플릿 안내도에 `check-context.sh`를 실행하면 종료 코드 0 | 기존 판정 | 최종 1차 |
| AC3 | [D] | - | 아래 AC3 명령: local 템플릿에서 `IntelliJ`나 `ide-tools`가 든 줄 0 | 기존 판정 | 최종 1차 |
| AC4 | [D] | 단위 | `ai-workspace/tests/run-tests.sh`: `폐기한 규칙 정리: 배포된 저장소` 묶음. `SKILL.md`의 update-1 코드 블록과 update-4 호출을 이어 실행해 파일이 없고 안내도가 그 행만 빠진 기대 파일과 바이트까지 같은지 본다 | - |  |
| AC4 | [D] | 단위 | 같은 러너: `폐기한 규칙 정리: 보존` 묶음. 다른 행, 사용자 행, 확장 열, 표 밖의 내용, 권한, 심볼릭 링크가 남고 두 번째 실행이 무출력·무변경인지 본다 | - |  |
| AC5 | [D] | 단위 | 같은 러너: `폐기한 규칙 정리: 지울 것 없음` 묶음. 규칙이 없는 dev·doc 저장소, 안내도·섹션·표가 없는 저장소에서 종료 코드 0, 무출력, 무변경인지 본다 | - |  |
| AC6 | [D] | - | 아래 AC6 명령: `superseded/`의 두 ADR에 폐기 상태 줄이 있어 2 | 기존 판정 | 최종 1차 |
| AC7 | [D] | - | 아래 AC7 명령: `70_ledger/active/`에 남은 8개 번호의 파일 0. 드래프트 PR을 만들고 원장을 종결한 뒤 실행한다 | 기존 판정 |  |
| AC8 | [D] | - | 아래 AC8 명령: `40_domain/index.md`에서 `ide-tools-decisions`가 든 줄 0 | 기존 판정 | 최종 1차 |
| AC9 | [D] | - | 아래 AC9 명령: 유효한 ADR에 두 조건을 담은 재도입 조건 줄이 1 | 기존 판정 | 최종 1차 |
| AC10 | [D] | 단위 | `ai-workspace/tests/run-tests.sh`: `폐기한 규칙 정리: 지운 행의 원문` 묶음. 헬퍼의 `삭제:` 행이 표준 행과 사용자가 고친 행의 원문과 같은지, update-5가 그 행을 보고하게 하는지 본다 | - |  |

<details>
<summary>기존 판정의 명령 — repo 루트에서 bash로 실행, 변경 전 값은 2026-12-29에 확인</summary>

```bash
# AC2: 변경 전 1, 변경 뒤 0
f="$(mktemp)"
sed 's/^> last updated: YYYY-MM-DD$/> last updated: 2026-12-29/' ai-workspace/templates/dev/.ai/AI-CONTEXT.md | grep -vF '`.ai/10_rules/ide-tools.md`' > "$f"
ai-workspace/scripts/check-context.sh "$f"; echo "$?"; rm -f "$f"

# AC3: 변경 전 1, 변경 뒤 0
grep -cE 'IntelliJ|ide-tools' ai-workspace/templates/dev/.ai/10_rules/testing-principles-local.md

# AC6: 변경 전 0, 변경 뒤 2
find .ai/50_adr/superseded \( -name '0029-*.md' -o -name '0030-*.md' \) -exec grep -hxF -e '- **상태**: 폐기(이슈 #193)' {} + | grep -c .

# AC7: 변경 전 8, 종결 뒤 0
find .ai/70_ledger/active \( -name 'K-0028-*' -o -name 'K-003[89]-*' -o -name 'K-004[0-4]-*' \) | grep -c .

# AC8: 변경 전 1, 변경 뒤 0
grep -c 'ide-tools-decisions' .ai/40_domain/index.md

# AC9: 변경 전 0, 변경 뒤 1
grep -rhF '재도입 조건' .ai/50_adr/active | grep -F 'JetBrains IDE CLI' | grep -F '정식 출시' | grep -F 'IDE 창 없이' | grep -cF '워크트리'
```

- AC10의 한계: 완료 보고는 AI가 쓴다. 테스트는 보고에 옮길 원문이 헬퍼 출력에 그대로 나오는지와 `SKILL.md`가 옮기게 하는지까지 본다.

</details>

### AC7을 종결하고 확인하는 때

원장 상태 `해소(PR #N)`에는 PR 번호가 필요해 드래프트 PR 뒤에만 종결할 수 있다(D7). 일반 Task는 원장 8건을 종결하지 않는다.

| 때 | 하는 쪽 | 하는 일 | AC7의 상태 |
|----|---------|---------|------------|
| 구현 감사 | 감사 모델 | AC7 명령을 실행한다 | 8이 나와 미충족. 계획한 결과다 |
| 완료 확인 | 구현 AI | AC7만 남고 나머지가 모두 통과했으면 소유자에게 다시 묻지 않고 `마무리`를 적는다(아래 `미리 받은 승인`). 다른 AC나 발견이 하나라도 남았으면 소유자에게 묻는다 | 미충족. `확인` 칸을 비워 둔다 |
| Task N 전체 회귀와 AC 체크 | 구현 AI | AC7 명령은 실행하지 않고 뺀 사실을 summary에 적는다. AC7은 체크하지 않는다 | 미충족 |
| Task N `PR`의 제출 | PR을 맡은 워커 | `미리 받은 승인`으로 작업 브랜치를 push하고 드래프트 PR을 제출한다. PR 본문의 완료의 정의 대조에 AC7을 감사 판정 그대로 옮기고, PR 직후 종결한다고 적는다 | 미충족 |
| 드래프트 PR 직후 | PR을 맡은 워커 | git-pr 4단계 `원장 해소 기재`로 8건을 종결해 같은 브랜치에 커밋하고 push한다. AC7 명령과 원장 링크 검사를 실행하고, 통과하면 PR 본문의 AC7 상태를 고친 뒤 결과를 보고한다 | 0이면 충족 |

- **미리 받은 승인**(소유자 결정, 결정 기록 26행)
  - 조건: AC7만 남고 나머지가 모두 통과했을 때만 쓴다. 다른 AC나 발견이 하나라도 남으면 쓰지 않고 묻는다.
  - 승인한 것: 마무리, 작업 브랜치 push, 드래프트 PR 제출, 원장 8건의 종결과 push, PR 본문의 AC7 상태 수정이다. 이 다섯은 다시 묻지 않는다.
  - 들지 않는 것: 정식 PR 전환, 병합, 이슈 댓글이다.

- PR을 만든 뒤에는 이슈 문서를 고치지 않으므로 spec의 AC7 체크와 위 표의 `확인` 칸은 빈 채로 남는다. 결과는 종결 커밋과 완료 보고에 남는다.

---

## Tasks

> AI가 순서대로 실행할 작업 단위를 정의합니다.
> **작성 원칙**: 구현자에게 이 문서 외 컨텍스트가 없다고 가정하고 씁니다. 각 작업은 독립적으로 검증 가능해야 합니다.
> Task는 진행만 판정하고 spec에 없는 결과를 더하지 않는다는 원칙을 따릅니다. 결과 판정은 spec 완료의 정의와 `## 테스트 계획`이 맡습니다.
> 첫 고정 Task(Task 0 구현 시작 게이트)와 마지막 고정 Task(Task N 마무리)는 삭제하지 말고 그대로 둡니다.
> 뒤 회차에 더한 Task는 Task N 앞에 다음 번호로 이어 붙이고, 회차별 묶음 제목을 두지 않습니다.
>
> **대상 요구사항 필드**: 일반 Task에는 `- **대상 요구사항**: R<n>` 필드를 `목표` 다음 행에 두어
> 이 Task가 spec의 어느 요구사항을 구현하는지 밝힙니다. 여러 개면 `R<n>, R<m>`로 나열합니다.
> 고정 Task(Task 0·Task N)는 특정 요구사항에 속하지 않으므로 이 필드를 두지 않습니다.
>
> **테스트 먼저**: 기능을 바꾸는 Task는 테스트 작성 → 실패 확인 → 구현 → 통과 확인 순서로 진행합니다.
> 실패 확인 뒤의 테스트 커밋과 구현 커밋을 나눕니다. 실패 확인은 커밋 순서와 summary Task 블록의 `테스트` 필드로 남깁니다.
> 감사 발견을 고치는 Task는 재현 테스트를 먼저 씁니다.
>
> **기존 판정**: `기존 판정`으로 정한 AC의 Task는 새 테스트를 쓰지 않고 `테스트 먼저` 필드에 `기존 판정(<명령이나 테스트>)`을 적습니다.
> 구현 전에 그 판정이 실패하는 것을 보는 것이 실패 확인이며 테스트 커밋은 만들지 않습니다.
> 같은 Task에 `새 테스트`로 정한 AC가 함께 있으면 그 AC는 테스트 먼저 순서대로 테스트 커밋을 만듭니다.
>
> **테스트를 먼저 쓰지 않는 Task**: 동작을 바꾸지 않는 Task가 대상이며 `테스트 먼저` 필드에 먼저 쓰지 않는 이유를 한 줄 적습니다.
>
> - 문서만 고치는 Task
> - 자동 테스트가 보지 못하는 화면 배치
> - 버릴 코드를 쓰는 스파이크
> - 기존 테스트가 그대로 통과해야 하는 리팩터링
>
> 이런 Task는 구현 → 통과 확인 두 단계로 진행합니다.
> 이때 통과 확인은 기존 테스트 전체 통과입니다. 러너도 결정적 명령도 없는 repo만 통과 확인을 건너뜁니다.
>
> **테스트 배치**: 테스트는 그 기능을 만드는 Task 안에 둡니다.
> 별도 테스트 Task는 fixture 일괄 갱신처럼 테스트 자체가 작업 대상일 때만 둡니다.
> 전체 회귀는 Task N이 맡습니다.

### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)

<!--
이 블록은 모든 이슈 계획의 첫 Task로 고정한다. 삭제하지 말 것.
계획 종료 게이트가 "쓰는 쪽"의 자기점검이라면, 이 게이트는 "읽는 쪽"이 착수 전에 거는 확인이다.
spec을 쓴 주체와 구현하는 주체가 같아도 수행한다 — 세션이 바뀌면 전제는 똑같이 유실된다.
-->

- [x] 완료
- **목표**: 구현에 필요하지만 문서만으로는 알 수 없는 전제·모호점을 코드 작성 전에 걷어낸다.
- **작업 내용**:
  1. spec/plan을 읽고, 구현에 필요하지만 문서만으로는 알 수 없는 전제·모호점을 나열한다.
  2. 항목이 있으면 **코드를 쓰기 전에 사용자에게 질의**하고, 답변을 spec `## 결정 사항`이나 plan `## 설계 결정`에 적은 뒤 구현을 시작한다. 계획 감사를 받기로 한 이슈에서 AC·요구사항, `설계 결정`, `테스트 계획`이 바뀌었으면 구현 전에 계획 감사를 다시 받는다.
  3. 항목이 없으면 summary Task 0의 `수행 내용 요약`에 `전제 누락 없음` 한 줄을 기록하고 진행한다.
- **완료 기준**:
  - [ND] 나열한 항목이 전부 spec `## 결정 사항`이나 plan `## 설계 결정`에 반영되어 미해소 0건이거나, summary Task 0에 `전제 누락 없음`이 기록된다  (검증: 사람 리뷰)  ← 강등 사유: 전제·모호점을 빠짐없이 나열했는지는 의미 판단이라 명령으로 환원 불가

---

### Task 1: 새로 설치하거나 update하는 저장소에 규칙을 넣지 않기

- [x] 완료
- **목표**: 템플릿, 검사, 절차에서 `ide-tools.md`를 빼 새 배포를 끊는다.
- **대상 요구사항**: R1
- **테스트 먼저**:
  - `ai-workspace/tests/run-tests.sh`: `init 설치: ide-tools 미배포` 묶음(AC1). 옛 `update-1 IDE 도구 우선 규칙 복사` 절 자리에 둔다.
    - `### init-1단계`의 첫 bash 코드 블록에서 `SKILL_DIR=`·`PROFILE=` 자리표시자 두 줄을 빼고, 두 값을 환경 변수로 넘겨 임시 저장소에서 실행한다.
    - 보는 것: `.ai/10_rules/ide-tools.md`가 없다. 안내도 `## 프로젝트 규칙`과 `context-loading.md`에 `ide-tools`가 없다. 블록이 실제로 실행됐는지 `architecture.md`로 먼저 본다.
    - 격추: 템플릿 사본에 파일, 규칙 표 행, `context-loading.md` 항목을 하나씩 되돌리면 각각의 위반이 나온다.
    - 주의: 이 블록은 `rm -rf .ai`를 실행한다. 임시 디렉토리가 비어 있지 않은 값이고 실제로 있는지 확인한 뒤에만 `cd`해서 실행한다. 값이 비면 bash의 `cd ''`가 성공해 저장소의 `.ai/`를 지운다.
  - AC2, AC3: 기존 판정(`테스트 계획`의 AC2·AC3 명령)
  - **실패 확인**: `ai-workspace/tests/run-tests.sh`에서 AC1 통과 검사가 실패하는 것과 AC2 명령 1, AC3 명령 1을 보고 테스트 커밋을 만든다.
- **구현**:
  1. `ai-workspace/templates/dev/.ai/10_rules/ide-tools.md`를 지우고 `templates/dev/.ai/AI-CONTEXT.md` 규칙 표에서 그 행을 뺀다.
  2. `templates/shared/.ai/10_rules/context-loading.md`의 코드 절 2번과 테스트 절 셋째 항목을 빼고 코드 절 번호를 다시 맞춘다. 이 저장소의 사본 `.ai/10_rules/context-loading.md`도 같은 내용으로 맞춘다.
  3. `templates/dev/.ai/10_rules/testing-principles-local.md`의 `## 로컬 서버` 절을 D5대로 고친다. 항목은 `- **실행 명령**:` 하나이고, 주석은 띄우는 명령을 적고 비밀값은 변수명·파일 경로로만 적으라는 안내와 예시 한 줄이다. 절 제목과 자리는 그대로 둔다(러너의 감사 호출 절 검사가 본다).
  4. `ai-workspace/scripts/check-context.sh`에서 dev 선언의 검사 행에서 `ide-tools.md`를 빼고 주석의 이름과 항목 수를 고친다.
  5. `ai-workspace/SKILL.md`에서 init의 dev 전용 목록과 복사 정책, update-1의 복사 줄과 주석, update-4 검사 표의 `ide-tools.md` 행 항목, 선언·건물 repo·규칙 섹션 행의 `ide-tools.md` 언급, 항목 수와 `네 행 검사`를 고친다. `testing-principles.md` 행을 함께 넣는 조치는 남긴다.
  6. `지우거나 바꾸는 기존 검사`의 Task 1 항목을 그대로 적용한다.
  - **통과 확인**: `ai-workspace/tests/run-tests.sh` 0 실패, AC2 명령 0, AC3 명령 0을 보고 구현 커밋을 만든다.
- **대상 파일**: `ai-workspace/SKILL.md`, `ai-workspace/scripts/check-context.sh`, `ai-workspace/templates/dev/.ai/AI-CONTEXT.md`, `ai-workspace/templates/dev/.ai/10_rules/ide-tools.md`(삭제), `ai-workspace/templates/dev/.ai/10_rules/testing-principles-local.md`, `ai-workspace/templates/shared/.ai/10_rules/context-loading.md`, `.ai/10_rules/context-loading.md`, `ai-workspace/tests/run-tests.sh`, `ai-workspace/tests/check-ide-tool-list.sh`(삭제), `ai-workspace/tests/fixtures/ide-tool-list/`(삭제), `ai-workspace/tests/fixtures/update4-idempotent/`의 9개 파일

---

### Task 2: update가 이미 배포된 파일과 안내도 행을 지우고 원문을 보고하기

- [x] 완료
- **목표**: 규칙이 배포된 저장소에서 update 한 번으로 파일과 행이 사라지고, 다른 내용은 남는다.
- **대상 요구사항**: R2, R5
- **테스트 먼저**: `ai-workspace/tests/run-tests.sh`의 새 절 `폐기한 규칙 정리`. 입력은 dev 템플릿 안내도에 `ide-tools.md` 행과 사용자 행을 넣어 만든다. 호출 명령은 `SKILL.md`에서 꺼내 실행한다.
  - `배포된 저장소`(AC4): #136 문구, #144 문구, 사용자가 고친 설명의 행 각각에서 파일과 행이 지워지고 나머지가 바이트까지 같다. dev와 doc 프로파일에서 모두 본다(D8).
  - `보존`(AC4): 확장 열 표, 2열 구버전 표, 행 순서가 어긋난 표, 같은 행이 둘인 표에서 그 행만 빠진다. 코드 펜스·HTML 주석·둘째 표·다른 섹션의 행과 설명 칸에만 경로가 있는 행은 남는다(D11). 파일 권한과 심볼릭 링크가 남는다.
  - `다시 실행`(AC4): 같은 저장소에서 두 번째 실행이 종료 코드 0, 무출력이고 파일이 그대로다.
  - `지울 것 없음`(AC5): 규칙이 없는 dev·doc 저장소, 안내도가 없는 저장소, 규칙 섹션이나 표가 없는 안내도, 지원하지 않는 형식이 있지만 행이 없는 안내도에서 종료 코드 0, 무출력, 무변경이다.
  - `지운 행의 원문`(AC10): `삭제:` 행이 입력의 행과 글자까지 같다. 둘을 지우면 두 줄이 나온다. update-5가 `삭제:` 행을 보고하게 한다.
  - `실패`(D12): 행이 있고 지원하지 않는 형식, 닫히지 않은 펜스·주석, 같은 제목 둘 가운데 하나면 종료 코드 1, `실패:` 행, 무변경이다. 경로 인자가 형식에 맞지 않으면 종료 코드 2다.
  - `절차`: `rm -f` 줄이 프로파일 분기 밖에 있고, 헬퍼 호출이 `#### 멱등 보강 검사 (신규)` 앞에 있다.
  - 격추: `rm -f` 줄 삭제, dev 분기 안으로 이동, 호출 삭제, 호출을 검사 뒤로 이동, update-5 항목 삭제, 헬퍼의 첫 표 제한·펜스와 주석 제외·칸 비교·지울 행이 없을 때 먼저 끝내기를 각각 없앤 사본이 기대한 위반을 낸다.
  - **실패 확인**: `ai-workspace/tests/run-tests.sh`에서 위 통과 검사가 실패하는 것을 보고 테스트 커밋을 만든다. 지울 것이 없는 저장소의 검사도 모드가 없어 종료 코드 2로 실패한다.
- **구현**:
  1. `ai-workspace/scripts/sync-owned.sh`에 `설계 결정`의 `--drop-rule` 모드를 더하고 머리 주석의 사용법, 모드 설명, 출력 목록을 고친다.
  2. `ai-workspace/SKILL.md` update-1 코드 블록에 `rm -f .ai/10_rules/ide-tools.md`를, update-4에 `#### 폐기한 규칙 행 정리`를, update-5에 지운 행의 원문 항목을 더한다. 새 소절에는 호출, 지우는 범위, 사용자가 고친 행도 지운다는 것, 종료 코드 1일 때 `실패:` 행을 update-5 보고에 싣는다는 것을 적는다.
  3. 이 저장소의 사본을 정리한다. `.ai/10_rules/ide-tools.md`를 지우고 `ai-workspace/scripts/sync-owned.sh --drop-rule '.ai/10_rules/ide-tools.md' '.ai'`로 `.ai/AI-CONTEXT.md`의 행을 지운다. 같은 파일 디렉토리 트리의 `ai-workspace/tests/` 설명에서 IDE 도구 목록 대조 부분을 빼고, `ai-workspace/scripts/` 설명은 바뀐 역할만 고친다.
  - **통과 확인**: `ai-workspace/tests/run-tests.sh` 0 실패를 보고 구현 커밋을 만든다.
- **대상 파일**: `ai-workspace/scripts/sync-owned.sh`, `ai-workspace/SKILL.md`, `ai-workspace/tests/run-tests.sh`, `.ai/10_rules/ide-tools.md`(삭제), `.ai/AI-CONTEXT.md`

---

### Task 3: ADR, 결정 목록, 명세를 규칙 제거에 맞추기

- [x] 완료
- **목표**: 유효한 문서에서 폐기한 규칙을 빼고, 제거 이유와 재도입 조건을 ADR에서 찾을 수 있게 한다.
- **대상 요구사항**: R3, R4
- **테스트 먼저**: 기존 판정(`테스트 계획`의 AC6·AC8·AC9 명령). 구현 전에 AC6 0, AC8 1, AC9 0을 본다.
- **구현**:
  1. 새 ADR `.ai/50_adr/active/0042-ide-tools-rule-removal-and-reintroduction-condition.md`를 쓴다. 결정에는 제거한 것, update가 지우는 범위(D4, D8, D11, D12), 재도입 조건을 적는다. 재도입 조건은 한 줄로 `재도입 조건: JetBrains IDE CLI가 정식 출시되고, IDE 창 없이 워크트리에서 동작하는 것을 확인했을 때`를 담는다. 제거 이유는 이슈 본문의 배경에서 옮긴다. 원장 번호는 링크 없이 적어 종결 때 고칠 링크를 늘리지 않는다.
  2. ADR 0029와 0030의 상태 줄을 `- **상태**: 폐기(이슈 #193)`으로 바꾸고 근거에 날짜와 사유를 적은 뒤 `git mv`로 `superseded/`에 옮긴다. 옮긴 파일 안에서 `active/`에 남은 ADR 링크를 `../active/`로 고치고, 지운 규칙 파일과 결정 목록의 링크는 경로 글자로 바꾼다. 두 ADR끼리의 링크는 그대로 둔다.
  3. ADR 0023에 규칙 섹션·표를 복구한 실행에서 `testing-principles.md` 행도 함께 넣는 결정(원장 K-0018)을 옮긴다. context-loading 테스트 절과 로컬 서버 절의 설명을 고치고 근거에 2026-12-29 일부 변경(#193)을 적는다.
     - ADR 0028도 일부 변경으로 고친다. `sync-owned.sh`의 역할·호출 위치·출력에 `--drop-rule`과 `삭제:` 행을 더하고, `## 프로젝트 규칙`의 사용자 작성분 보존에 폐기한 규칙 행은 예외라고 적는다. 근거에 같은 날짜와 이슈 번호를 적는다. ADR index `## 수명 주기`가 결정 항목의 일부 변경을 같은 ADR에 적게 한다.
  4. `.ai/50_adr/index.md`에서 새 ADR 행을 더하고, 0029·0030 행을 `superseded/` 행 아래로 옮기고, 0023·0028 행의 설명을 고친다.
  5. `.ai/40_domain/specs/ide-tools-decisions.md`를 지우고 `.ai/40_domain/index.md`에서 그 행을 뺀다.
  6. 들어오는 링크를 고친다. `.ai/40_domain/specs/ai-workspace.md`(본문의 `ide-tools.md` 설명과 검사 수, update가 지우는 것도 함께), `.ai/60_codebase/index.md`, `.ai/60_codebase/ai-workspace/init-call-flow.md`, `.ai/60_codebase/ai-workspace/update-call-flow.md`, `.ai/70_ledger/active/K-0028-consumer-skill-ide-tools-reference-deferred.md`다. 원장은 링크만 고치고 상태를 바꾸지 않는다.
  7. ADR index `## 수명 주기`대로 두 ADR의 파일명으로 `.ai/`(`.ai/90_issues/archive/` 제외)를 검색해 옛 경로 링크가 0건인지 확인한다. 이 저장소의 첫 `superseded/` 이동이다. 링크를 빠뜨린 것이 드러나면 K-0017의 재검토 조건에 해당한다고 보고한다.
  - **통과 확인**: AC6 명령 2, AC8 명령 0, AC9 명령 1과 `ai-workspace/tests/run-tests.sh` 0 실패, `git-pr/scripts/check-ledger-links.sh .ai` 무출력을 보고 커밋한다.
- **대상 파일**: `.ai/50_adr/active/0042-ide-tools-rule-removal-and-reintroduction-condition.md`(신설), `.ai/50_adr/superseded/0029-ide-tools-rule-dev-profile-distribution.md`와 `.ai/50_adr/superseded/0030-ide-tools-execution-table-and-tool-decisions.md`(이동), `.ai/50_adr/active/0023-testing-principles-pair-and-consumer-skill-references.md`, `.ai/50_adr/active/0028-ai-workspace-owned-sections-and-profile-row.md`, `.ai/50_adr/index.md`, `.ai/40_domain/specs/ide-tools-decisions.md`(삭제), `.ai/40_domain/index.md`, `.ai/40_domain/specs/ai-workspace.md`, 위 6의 색인 3개와 원장 1개

---

### Task N (고정): 마무리

<!--
이 블록은 모든 이슈 계획의 마지막 Task로 고정한다. 삭제하지 말 것.
완료 확인에서 사용자가 `마무리`로 정한 뒤에만 들어간다. 교차 감사는 이 Task 앞의 구현 검증 단계에서 받는다.
들어가기 직전에 구현 검증의 판별을 다시 해서, 마지막 교차 감사 뒤에 바뀐 것이 있으면 들어가지 않고 계획 수립으로 돌아간다.
이 Task에서 구현을 고치면 계획 수립으로 돌아간다.
색인과 repo 고유 마무리에는 고칠 문서의 경로를 적는다. 구현 검증을 다시 받을지 정할 때 여기에 적은 문서의 변경은 세지 않는다.
경로는 디렉토리 단위로 적어도 된다. 파일 이름을 직접 적은 문서는 일반 Task가 고친다고 적었어도 세지 않는다. 디렉토리로 적으면 그 아래 문서도 세지 않되, 구현·테스트 파일과 일반 Task가 고친다고 적은 문서는 센다. 이 이슈의 spec·plan은 이름으로 적든 디렉토리로 적든 마무리 문서로 보지 않는다.
AC가 직접 가리키는 산출물은 여기로 미루지 않고 일반 Task에 둔다.
`--clear`가 archive 이관 직전에 이 체크박스를 체크하고 PR은 그 뒤에 만든다. PR을 만든 뒤에는 이슈 문서를 고치지 않는다.
-->

- [ ] 완료
- **목표**: 구현을 따라 적는 문서와 이슈 기록을 정리하고 PR을 만든다.
- **작업 내용**:
  1. **전체 회귀**: repo 전체 테스트와 `테스트 계획`의 `[D]` 줄을 모두 실행해 통과를 확인한다. `확인` 칸에 `이관`을 적은 줄은 실행하지 않는다. AC7 줄은 드래프트 PR 뒤에만 통과하므로 여기서 실행하지 않고 6번에서 실행한다(D7). 감사를 생략한 위임 경로는 실행하기 전에 이 이슈의 미커밋 변경을 커밋하고, 통과하면 모든 줄의 `위임 실행` SHA를 실행한 커밋으로 고친다(issue-work `## 위임 경로`의 `판정 뒤 변경`).
  2. **색인**: 구현을 따라 적는 색인(코드맵 등)을 갱신한다. `.ai/60_codebase/index.md`, `.ai/60_codebase/ai-workspace/init-call-flow.md`, `.ai/60_codebase/ai-workspace/update-call-flow.md`(복사하고 검사하는 파일, 폐기한 규칙 행 정리, 검사 12종, 완료 보고)
  3. **충족 AC 체크**: 마지막 교차 감사 리포트가 충족으로 판정한 AC를 spec 완료의 정의에서 체크한다. 위임 경로는 `테스트 계획`의 그 AC 줄이 모두 `위임 실행`인 AC를 체크한다. 최종 감사를 자동 호출한 위임 이슈는 마지막 교차 감사 리포트가 충족으로 판정한 AC를 체크한다. 구현 감사를 생략한 이슈는 issue-work `자체 검증으로 마치기`의 `충족 기준`을 채운 AC를 체크한다.
  4. **repo 고유 마무리**: `.ai/AI-CONTEXT.md`의 `last updated`를 고친다. 스킬 목록 설명과 `README.md`는 바뀌지 않는다.
     - 원장 8건: 이 단계와 `--clear`에서 종결하지 않고 `active/`에 둔다. 종결은 아래 6번에서 한다.
  5. **--clear**: issue-work `--clear`로 이슈 기록을 정리한다. 이슈 댓글 등록은 사용자 승인을 받는다. 위임 경로는 이슈 댓글을 등록하지 않는다.
  6. **PR**: git-pr로 만든다. 제출은 사용자 승인을 받고(이 이슈는 `AC7을 종결하고 확인하는 때`의 `미리 받은 승인` 조건을 채우면 드래프트 PR의 push와 제출을 다시 묻지 않는다), PR 뒤의 리뷰 피드백은 git-pr-feedback으로 처리한다. 위임 경로는 `--clear` 뒤 Task N에서 바꾼 파일을 커밋한 다음 git-pr을 부른다. 위임 경로의 드래프트 PR은 승인 질의 없이 제출한다.
     - 원장 종결(AC7): 드래프트 PR을 만든 직후 PR을 맡은 워커가 git-pr 4단계 `원장 해소 기재`로 K-0028, K-0038~K-0044를 `해소(PR #N)`으로 바꿔 `archive/`로 옮기고, `.ai/70_ledger/index.md`와 들어오는 링크를 고쳐 같은 브랜치에 커밋하고 push한다. 종결과 push는 소유자가 이미 승인했다(D7, `미리 받은 승인`).
     - AC7 확인: AC7 명령이 0이고 `git-pr/scripts/check-ledger-links.sh .ai`가 무출력인지 실행한다. 통과하면 PR 본문의 AC7 상태를 충족으로 고치고, 결과를 완료 보고에 적는다. 본문 수정은 `미리 받은 승인`에 든다.
- **완료 기준**:
  - [D] repo 전체 테스트와 `테스트 계획`의 `[D]` 줄(`확인` 칸에 `이관`을 적은 줄과 AC7 줄 제외)이 전부 통과  (검증: 해당 러너·명령 재실행)
  - [D] 드래프트 PR 뒤에 AC7 명령이 0이고 원장 링크 검사가 무출력  (검증: 6번에서 실행)
  <!-- 아래 5개 항목은 순서가 아니라 의존 관계다: 선행 조건(Task 집합 일치 → 결과 확정 → 수행 모델 채움)이 서지 않으면 교차 벤더 비교가 공집합이 되어 통과처럼 보인다. -->
  - [D] summary의 Task 헤더 집합이 plan과 일치한다. 블록 전체 누락·Task N 누락·빈 summary·두 경로 오기를 차단하며, 아래 두 게이트의 선행 조건이라 블록 자체가 없으면 그 두 게이트는 검사 대상이 사라져 그대로 통과한다
    <details>
    <summary>검증 명령 — repo 루트에서 실행, 출력 0건이면 통과</summary>

    ```bash
    P=.ai/90_issues/active/issue-0193/issue-0193-plan.md
    S=.ai/90_issues/active/issue-0193/issue-0193-summary.md
    { grep -qE '^### Task ' "$P" && grep -qE '^### Task ' "$S" \
      && diff <(grep -E '^### Task ' "$P") <(grep -E '^### Task ' "$S") \
      || echo '위반: 입력 접근 실패 또는 Task 집합 불일치'; }
    ```

    - 설계 주의: 프로세스 치환 안의 `grep` 실패는 `diff` 종료 상태로 전파되지 않아 두 경로가 모두 잘못되면 빈 입력끼리 비교해 통과한다. 선행 `grep -q`로 두 파일의 Task 헤더 실재를 먼저 확인하고 실패를 stdout 위반 행으로 환원한다.
    - 의존 근거: 아래 두 게이트는 `^### Task ` 블록 안의 행만 훑는 awk라 블록 유무 자체를 판정할 수 없다. 그 판정은 이 게이트에만 있다.
    </details>
  - [D] 마무리 전에 Task 0 및 모든 일반 실행 Task의 summary `결과`가 완료·부분 완료·스킵 중 하나로 확정된다. Task N 제외 블록마다 유효 `결과` 행 정확히 1개, 무효·중복 0건이며, 아래 `수행 모델` 게이트의 선행 조건이라 비워 두면 그 게이트의 검사 대상이 공집합이 되어 통과처럼 보인다
    <details>
    <summary>검증 명령 — repo 루트에서 실행, 출력 0이면 통과</summary>

    ```bash
    S=.ai/90_issues/active/issue-0193/issue-0193-summary.md
    awk '
      /^### Task / { if (o && !n && v != 1) b++; o = 1; v = 0; n = ($0 ~ /^### Task N/) }
      o && /^- \*\*결과\*\*:/ {
        if ($0 ~ /^- \*\*결과\*\*: (완료|부분 완료|스킵)[[:space:]]*$/) v++
        else if (!n) b++
      }
      END { if (o && !n && v != 1) b++; print b+0 }
    ' "$S"
    ```

    - 설계 주의: 총개수 비교는 한 블록의 미확정을 다른 블록의 중복 행으로 상쇄해도 통과하므로 블록 단위로 센다.
    - 의존 근거: 아래 게이트의 "`수행 모델` 값 필수" 조건은 `결과`가 완료·부분 완료인 블록에서만 발동하도록 걸려 있다.
    </details>
  - [D] 완료·부분 완료 Task의 `수행 모델`이 비어 있지 않고 `-`도 아닌 행 정확히 1개(`-`는 미착수·스킵 전용)이며, 아래 교차 벤더 조건의 선행 조건이라 전부 `-`로 남기면 그 조건이 공집합이 되어 우회가 된다
    <details>
    <summary>검증 명령 — repo 루트에서 실행, 출력 0이면 통과</summary>

    ```bash
    S=.ai/90_issues/active/issue-0193/issue-0193-summary.md
    awk '
      /^### Task / { if (o && !n && d && (t != 1 || m != 1)) b++; o = 1; d = 0; t = 0; m = 0; n = ($0 ~ /^### Task N/) }
      o && /^- \*\*결과\*\*: (완료|부분 완료)[[:space:]]*$/ { d = 1 }
      o && /^- \*\*수행 모델\*\*:/ { t++; if ($0 ~ /^- \*\*수행 모델\*\*: [^-[:space:]]/) m++ }
      END { if (o && !n && d && (t != 1 || m != 1)) b++; print b+0 }
    ' "$S"
    ```

    - 설계 주의: 리터럴 `-`만 거부하면 빈 값·행 누락·중복이 통과하므로 "없음"의 세 형태와 중복을 전부 실패로 센다.
    - 의존 근거: 아래 교차 벤더 조건은 비어 있지 않은 `수행 모델` 값에서만 벤더를 뽑아 대조한다.
    </details>
  - [QD] summary `모델 기록` 표의 `구현 모델`·`최종 audit 모델` 두 행이 "벤더, 모델명 (모델 ID)" 형식으로 채워지고 서로 다른 벤더  (검증: 두 행의 벤더를 대조해 채점)  ← 강등 사유: 벤더 토큰 추출이 자유 문자열 의미 대조라 명령으로 환원하면 표기 변형에 취약하다
  - [QD] 구현에 여러 벤더가 관여했으면 최종 audit 모델의 벤더가 Task 0 및 일반 실행 Task의 비어 있지 않은 모든 `수행 모델` 값에 나열된 벤더 전부와도 상이  (검증: `수행 모델` 행을 전수 추출해 audit 벤더와 대조 채점)  ← 강등 사유: 위와 같음. 표의 대표값 비교만으로는 audit 벤더의 구현 참여를 놓치고, 한 Task를 여러 모델이 수행했으면 그 값에 나열된 벤더를 모두 비교 대상에 넣는다
  - 위임 경로는 summary `최종 audit 모델` 행의 `생략` 기록으로 위 두 `[QD]` 줄을 채운 것으로 본다(issue-work `## 위임 경로`의 `교차 감사 생략`). 최종 감사를 자동 호출한 위임 이슈는 `최종 audit 모델` 행에 옮긴 감사 모델로 위 두 `[QD]` 줄을 채점한다.
  - 구현 감사를 생략한 이슈도 summary `최종 audit 모델` 행의 `생략` 기록으로 위 두 `[QD]` 줄을 채운 것으로 본다(issue-work `## 진행 방식`의 `자체 검증으로 마치기`).
