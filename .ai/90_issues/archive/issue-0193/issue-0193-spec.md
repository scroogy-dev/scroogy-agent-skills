# Issue #0193 스펙 ai-workspace: IntelliJ MCP용 IDE 도구 우선 규칙(ide-tools.md)을 제거하고, update가 이미 배포된 파일과 안내도 행을 지운다

## 목표 (Goal)

ai-workspace가 IntelliJ MCP용 IDE 도구 우선 규칙(`ide-tools.md`)을 더는 배포하지 않고, 이미 배포된 저장소에서도 update로 규칙이 사라진다.

---

## 요구사항 (Requirements)

<!-- 포함 R1~R4와 제외는 이슈 본문의 문장을 그대로 옮겼다. R5만 이슈 본문에 근거가 없다. R3의 함께 해소 표기는 이슈 본문 AC7의 원장 8건을 옮긴 것이다. 이슈 본문의 포함은 묶여 있지 않아 묶음 이름은 여기에서 정했다. -->

### 포함

#### 배포와 update

- R1: ai-workspace는 새로 설치하거나 update하는 dev 저장소에 `ide-tools.md`와 이를 가리키는 안내를 넣지 않는다.
- R2: ai-workspace update는 이미 배포된 `ide-tools.md`와 안내도 규칙 표의 해당 행을 지운다.
- R5: ai-workspace update는 안내도 규칙 표에서 지운 `ide-tools.md` 행의 원문을 완료 보고에 적는다. (이슈 본문 근거 없음: 2026-12-29 질문 단계에서 소유자가 결정)

#### 이 저장소의 문서

- R3: 이 저장소의 관련 ADR, 도구별 결정 목록, 원장 항목을 규칙 제거에 맞게 정리한다. (함께 해소: K-0028) (함께 해소: K-0038) (함께 해소: K-0039) (함께 해소: K-0040) (함께 해소: K-0041) (함께 해소: K-0042) (함께 해소: K-0043) (함께 해소: K-0044)
- R4: IDE 도구 규칙을 다시 도입할 조건을 ADR에 남긴다.

### 제외

- JetBrains IDE CLI용 규칙 작성: 보류(아직 출시 전이다. 재도입 조건을 채우면 새 이슈로 다룬다)
- 규칙이 배포된 다른 저장소의 파일을 직접 고치기: 대체(각 저장소에서 ai-workspace update를 실행한다)
- 창 없이 띄운 IntelliJ MCP 서버를 워크트리에서 쓰는 방법 검증: 불필요(규칙을 제거하므로 확인할 대상이 없다)

---

## 완료의 정의 (Definition of Done)

<!-- AC1~AC9는 이슈 본문의 번호와 문장 그대로다. AC10은 이슈 본문에 없어 spec이 직접 썼다(R5). -->

- [x] AC1: ai-workspace로 새로 설치한 dev 저장소에 `ide-tools.md` 파일이 없고, 안내도 규칙 표와 `context-loading.md`가 이 파일을 가리키지 않는다. (R1)
- [x] AC2: 안내도 규칙 표에 `ide-tools.md` 행이 없는 dev 저장소를 검사해도 누락으로 보고하지 않는다. (R1)
- [x] AC3: dev 템플릿 `testing-principles-local.md`의 로컬 서버 안내가 IntelliJ MCP와 `ide-tools.md`를 가리키지 않는다. (R1)
- [x] AC4: `ide-tools.md`가 배포된 dev 저장소에서 update를 실행하면 그 파일과 안내도 규칙 표의 해당 행이 지워지고, 표의 다른 행은 그대로 남는다. (R2)
- [x] AC5: `ide-tools.md` 파일과 안내도 규칙 표의 해당 행이 모두 없는 저장소에서 update를 실행해도 이 정리 단계가 오류 없이 끝나고 안내도 규칙 표를 바꾸지 않는다. (R2)
- [x] AC6: ADR 0029와 0030의 상태가 폐기이고 두 파일이 `superseded/`에 있다. (R3)
- [ ] AC7: 원장 K-0028, K-0038~K-0044가 종결되어 `active/`에 남아 있지 않다. (R3)
- [x] AC8: 도구별 결정 목록이 `40_domain/index.md`에 유효한 명세로 남아 있지 않다. (R3)
- [x] AC9: ADR에서 IDE 도구 규칙을 다시 도입할 조건을 확인할 수 있다. (R4)
- [x] AC10: ai-workspace update가 안내도 규칙 표에서 `ide-tools.md` 행을 지우면 완료 보고에 그 행의 원문이 적힌다. (R5)

---

## 결정 사항 (Decisions)

<!-- D1·D2는 이슈 본문의 `정한 것`이다. D3~D10은 소유자가 정했다(결정 기록 3~8, 10, 11행). D11·D12의 방향(스크립트를 없애고 AI가 절차로 지운다)은 소유자가 정했고(결정 기록 68행) 문장은 계획을 쓴 AI가 적었다. D13은 소유자가 정했고(결정 기록 29행) 회차 4에서 조건을 뺐다. D9의 모의 실행은 소유자가 정했다(결정 기록 71행). -->

- D1 지금 삭제: 규칙을 그대로 두지 않고 지금 삭제하며, 필요해지면 다시 추가한다.
- D2 재도입 조건: JetBrains IDE CLI가 정식 출시되고, IDE 창 없이 워크트리에서 동작하는 것을 확인했을 때다.
- D3 도구별 결정 목록(사용자 결정): `ide-tools-decisions.md`를 삭제한다. 이 파일만 읽는 대조 스크립트, 도구 이름 목록 사본, 러너의 일치 검사도 지운다. 내용은 git 이력에 남는다.
- D4 사용자가 고친 행(사용자 결정): 설명을 고친 `ide-tools.md` 행도 update가 묻지 않고 지운다.
- D5 로컬 서버 절(사용자 결정): 템플릿에서 `Run Configuration 이름`을 지우고 `IDE 미연결 시 실행 명령`을 `실행 명령`으로 바꾼다. 이미 배포된 파일은 update가 고치지 않는다.
- D6 ADR(사용자 결정): 제거 결정과 재도입 조건은 새 ADR에 적는다. ADR 0029에서 계속 유효한 `testing-principles.md` 행 복구 결정은 ADR 0023으로 옮긴다.
- D7 원장의 종결 시점(사용자 결정): 원장 8건은 드래프트 PR을 만든 직후 같은 브랜치에서 `해소(PR #N)`으로 종결한다. AC7은 그때 확인하므로 구현 감사와 완료 확인에서는 미충족으로 남는다.
- D8 정리 대상(사용자 결정): update는 고른 프로파일과 관계없이 규칙 파일과 안내도 행을 지운다. 이 저장소의 사본도 이번 PR에서 정리한다.
- D9 판정 수단(사용자 결정): AC1 새 테스트, AC2 기존 판정(행을 뺀 dev 템플릿 안내도에 `check-context.sh` 실행), AC3 기존 판정(local 템플릿에서 `IntelliJ`·`ide-tools` 검색), AC4 새 테스트(파일 삭제, 행 찾기, 절차 문장)와 모의 실행(행을 지운 결과, 구현 감사 모델이 실행), AC5 새 테스트, AC6 기존 판정(`superseded/`의 두 파일과 폐기 상태 줄 검색), AC7 기존 판정(`70_ledger/active/`에서 8개 번호의 파일 수), AC8 기존 판정(`40_domain/index.md`에서 `ide-tools-decisions` 검색), AC9 기존 판정(`50_adr/active/`에서 재도입 조건 문구 검색), AC10 새 테스트
- D10 기존 검사의 완화(사용자 결정): 규칙 제거에 필요한 범위에서 커밋된 테스트와 기대 파일을 지우거나 기대값을 바꾼다. 대상은 plan `지우거나 바꾸는 기존 검사`의 목록이 전부이고, 목록에 없는 검사를 지우거나 바꾸려면 다시 승인받는다.
- D11 지우는 행의 범위: 안내도 `## 프로젝트 규칙` 섹션의 첫 표에서 `파일` 칸이 `.ai/10_rules/ide-tools.md`인 행이다. 같은 행이 여럿이면 모두 지운다. AC4, AC5, AC10의 `안내도 규칙 표`는 이 표를 가리킨다.
  - **정한 경계**
    - 코드 펜스와 HTML 주석 안의 예시는 표로 세지 않는다.
    - 열 수나 구분선 모양이 템플릿과 달라 표로 그려지지 않아도 지운다.
    - 그 밖의 줄과 규칙 표의 행인지 판단할 수 없는 줄은 바꾸지 않고 완료 보고에 적는다.
- D12 지우는 방법과 실패: 경로가 든 줄은 `SKILL.md` update-4의 명령이 찾고, 행은 update를 실행하는 AI가 지운다.
  - **지울 것이 없을 때**: 이 경로가 든 줄이 없으면 아무것도 바꾸지 않는다. 찾기 명령의 종료 코드 1은 그런 줄이 없다는 뜻이며 오류로 보지 않는다. 안내도가 없으면 건너뛴다.
  - **실패할 때**: 찾지 못하거나 고치지 못하면 update를 계속하고 완료 보고에 적는다.
  - **규칙 파일을 지우지 못한 때**: 실패를 완료 보고에 적고 안내도 행은 그대로 정리한다. 다음 update가 파일 삭제를 다시 시도한다.
  - **보장하지 않는 것**: 아래는 결함으로 보지 않는다.
    - 처리하는 동안 다른 쪽이 저장한 편집
    - AI가 절차를 따르지 않은 결과. 자동 검사는 찾기 명령과 절차 문장까지 보고, 행을 지운 결과는 모의 실행으로 본다(D9).
- D13 규칙 파일 없이 행만 남은 저장소(사용자 결정): D11과 D12대로 행을 지우고 원문을 완료 보고에 적는다. AC5는 파일과 행이 모두 없는 저장소만 가리킨다.

<details>
<summary>버린 대안과 이유</summary>

| 결정 | 버린 대안 | 버린 이유 |
|------|-----------|-----------|
| D3 | 결정 목록을 이력 문서로 보존 | 읽는 규칙과 대조 도구가 없어지고, 내용은 git 이력에 남는다 |
| D4 | 고친 행은 보여 주고 확인한 뒤 삭제 | 가리키는 파일이 없어지므로 행을 남길 이유가 없다. 원문은 완료 보고에 남는다(R5) |
| D5 | `Run Configuration 이름`을 사람이 참고하는 항목으로 유지 | 읽는 곳이 `ide-tools.md`뿐이었다 |
| D11 | 안내도 전체에서 경로가 든 행을 모두 지움 | 사용자가 다른 표나 본문에 쓴 내용까지 지울 수 있다 |
| D11 | 표가 템플릿과 같은 모양일 때만 지우고 나머지는 줄 번호를 알림(회차 3) | 모양을 판정하는 코드에서 반례가 이어졌고(F-13, F-14), 사용자가 고친 표에는 행이 남는다 |
| D12 | 스크립트가 행을 지움(회차 1~3) | 표 해석과 드문 실패까지 약속하게 되어 구현 감사 세 번에서 모두 발견이 나왔다. update-4가 규칙 표에 빠진 행을 넣는 일도 AI가 한다 |
| D12 | 안내도나 경로가 든 줄이 없을 때도 실패로 보고 | AC5가 오류 없이 끝나기를 요구하고, 규칙이 없는 저장소가 대부분이다 |
| D12 | 규칙 파일을 지우지 못하면 안내도 행도 남김 | 행을 남겨도 파일 삭제에 도움이 되지 않는다. 다음 update의 파일 삭제는 행이 있는지 보지 않는다 |
| D13 | 파일이 없으면 행도 남김 | 없는 파일을 가리키는 행이 계속 남는다. update-1이 파일을 먼저 지우므로 행을 지울 때는 처음부터 없었는지 구분할 수도 없다 |

</details>

---

## 변경 이력

| 시점 | 바뀐 것 | 분류 | 계기 |
|------|---------|------|------|
| 회차 2 (2026-12-29) | AC5: 대상을 `ide-tools.md`가 없는 저장소에서 파일과 안내도 행이 모두 없는 저장소로 좁힘. GitHub 이슈 본문의 AC5도 같은 문장으로 고침 | 완화(소유자 승인, 결정 기록 29행) | 최종 1차 F-4 |
| 회차 2 (2026-12-29) | D13 신설: 행만 남은 저장소의 처리 | 소유자 결정(결정 기록 29행) | 최종 1차 F-4 |
| 회차 2 (2026-12-29) | D11: 헤더와 구분선을 확인한 규칙 표에서만 지운다는 조건을 더하고, 행 누락 검사와 범위가 같다는 틀린 문장을 바로잡음 | 구체화 | 최종 1차 F-1, 원장 K-0126 |
| 회차 2 (2026-12-29) | D12: 규칙 표가 아닌 첫 표, 확인하지 못한 때, 규칙 파일을 지우지 못한 때를 더함 | 구체화 | 최종 1차 F-1, F-2, F-3, F-5 |
| 회차 3 (2026-12-29) | AC4: 배포한 모양의 표에서만 행을 지우고, 아니면 직접 지울 행을 알리는 것으로 좁힘. GitHub 이슈 본문의 AC4도 같은 문장으로 고침 | 완화(소유자 승인, 결정 기록 46, 47행) | 최종 2차 F-7, F-9, F-10 |
| 회차 3 (2026-12-29) | D11: 규칙 표를 해석하던 조건을 배포한 모양의 세 조건으로 바꾸고 정한 경계를 적음 | 완화(방향은 소유자 승인, 결정 기록 46행) | 최종 2차 F-7 |
| 회차 3 (2026-12-29) | D12: 보장하는 실패를 다섯으로 줄이고 보장하지 않는 것을 적음 | 완화(방향은 소유자 승인, 결정 기록 46행) | 최종 2차 F-8, F-9 |
| 회차 3 (2026-12-29) | D12: 배포한 모양이 아니면 `알림:` 행과 종료 코드 0으로 알림 | 소유자 결정(회차 3 계획의 질문) | 새 D12와 AC5의 어긋남 |
| 회차 3 (2026-12-29) | D13: `배포한 모양이면`이라는 조건을 더함 | 완화(방향은 소유자 승인, 결정 기록 46행) | AC4의 변경 |
| 회차 3 (2026-12-29) | D12: `보장하지 않는 것`에 한 줄에서 NUL 바이트 뒤에 나오는 경로를 더함 | 완화(소유자 승인, Task 6의 질문) | Task 6에서 찾은 D12와 plan 처리 순서의 어긋남 |
| 회차 4 (2026-12-29) | AC4: 표의 모양을 따지던 조건과 알림을 빼고 이슈를 등록할 때의 문장으로 되돌림. GitHub 이슈 본문의 AC4도 같은 문장으로 고침 | 확장(소유자 승인, 결정 기록 69행) | 최종 3차 F-13~F-15 |
| 회차 4 (2026-12-29) | D9: 행을 지운 결과의 판정을 구현 감사 모델의 모의 실행으로 바꿈 | 완화(소유자 승인, 결정 기록 71행) | D12의 변경 |
| 회차 4 (2026-12-29) | D11: 표의 모양을 판정하던 조건을 없애고, 펜스와 주석 안의 예시는 표로 세지 않게 함 | 완화(방향은 소유자 승인, 결정 기록 68행) | 최종 3차 F-13, F-14 |
| 회차 4 (2026-12-29) | D12: 행을 지우는 스크립트와 실패마다의 약속을 없애고, AI가 지우는 방법과 보장하지 않는 것을 적음 | 완화(방향은 소유자 승인, 결정 기록 68행) | 최종 3차 F-15, F-16 |
| 회차 4 (2026-12-29) | D13: 표의 모양을 따지던 조건을 뺌 | 확장(방향은 소유자 승인, 결정 기록 68행) | D11의 변경 |

---

## 연관 문서

| 문서 | 역할 |
|------|------|
| [`ai-workspace/SKILL.md`](../../../../ai-workspace/SKILL.md) update-1 | 확인한 사실: dev 프로파일이면 `ide-tools.md`를 항상 덮어쓴다. 스킬로 옮긴 규칙 파일 5개는 프로파일과 관계없이 `rm -f`로 지운다. |
| [`ai-workspace/SKILL.md`](../../../../ai-workspace/SKILL.md) update-4 | 확인한 사실: `ide-tools.md` 행을 넣는 자리는 행 검사, SSoT 선언 조치, 건물 저장소 선언 조치, 규칙 섹션·표 복구 네 곳이다. 뒤의 세 곳은 고른 프로파일이 doc이어도 안내도가 dev로 선언했으면 이 행을 넣는다. 이미 있는 행은 사용자 행으로 보존한다. |
| [`check-context.sh`](../../../../ai-workspace/scripts/check-context.sh) | 확인한 사실: dev로 선언한 안내도에 `ide-tools.md` 행이 없으면 누락으로 보고하고 종료 코드 1을 낸다. dev 템플릿에서 이 행만 뺀 사본으로 2026-12-29에 실행해 확인했다. |
| [`context-loading.md` 템플릿](../../../../ai-workspace/templates/shared/.ai/10_rules/context-loading.md) | 확인한 사실: 코드 수정 절과 테스트 절 두 곳에서 `ide-tools.md`를 가리킨다. dev와 doc이 함께 쓰는 파일이고 update가 늘 덮어쓴다. |
| [`testing-principles-local.md` 템플릿](../../../../ai-workspace/templates/dev/.ai/10_rules/testing-principles-local.md) | 확인한 사실: `## 로컬 서버` 절의 `Run Configuration 이름`을 읽는 곳은 `ide-tools.md`뿐이다. update는 이 파일이 없을 때만 복사한다. 이 저장소의 사본에는 `## 로컬 서버` 절이 없다. |
| 이 컴퓨터에 배포된 저장소 | 확인한 사실: `ide-tools.md`가 배포된 저장소는 이 저장소를 포함해 5곳이다(2026-12-29, worktree 제외). 안내도 행은 3곳이 #136 문구, 2곳이 #144 문구 그대로이고 사용자가 고친 행은 없다. |
| [`ai-workspace/tests/run-tests.sh`](../../../../ai-workspace/tests/run-tests.sh) | 확인한 사실: 변경 전 275건이 모두 통과한다(`ed6459c`). `ide-tools.md`의 복사, 행 누락 보고, `context-loading.md` 라우팅, 결정 목록과의 일치를 요구하는 검사와 기대 파일이 있어 규칙을 지우면 함께 바뀐다. |
| `ai-workspace/tests/check-ide-tool-list.sh`(Task 1에서 삭제) | 확인한 사실: 도구 이름 목록 사본을 결정 목록과 대조하는 저장소 전용 스크립트다. 결정 목록이 없으면 쓸 곳이 없다. |
| [ADR 0029](../../../50_adr/superseded/0029-ide-tools-rule-dev-profile-distribution.md) | 폐기 대상. 확인한 사실: 규칙 섹션이나 표를 복구한 실행에서 `testing-principles.md` 행도 함께 넣는 결정이 여기에만 있고, 규칙을 지운 뒤에도 유효하다. |
| [ADR 0030](../../../50_adr/superseded/0030-ide-tools-execution-table-and-tool-decisions.md) | 폐기 대상. 실행 표와 도구별 결정 목록을 정했다. |
| [ADR 0023](../../../50_adr/active/0023-testing-principles-pair-and-consumer-skill-references.md) | 확인한 사실: `context-loading.md` 테스트 절의 `ide-tools.md` 참조와 local 템플릿의 `## 로컬 서버` 절을 적고 있어 함께 고쳐야 한다. |
| [ADR index `## 수명 주기`](../../../50_adr/index.md) | 확인한 사실: 폐기한 ADR은 상태를 `폐기(이슈 #N)`로 바꿔 `superseded/`로 옮기고 들어오는 링크를 고친다. `superseded/`의 ADR은 이력을 확인할 때만 읽는다. 지금까지 옮긴 ADR은 없다. |
| [ADR 0008](../../../50_adr/active/0008-writing-principles-ssot-distribution.md), [ADR 0028](../../../50_adr/active/0028-ai-workspace-owned-sections-and-profile-row.md) | 버전 고정 파일의 배포와 update가 바꾸는 소유 구간의 경계 |
| 도구별 결정 목록 `.ai/40_domain/specs/ide-tools-decisions.md`(Task 3에서 삭제) | 정리 대상. 확인한 사실: IntelliJ 2026.3의 MCP 도구 101개를 기준으로 쓴 목록이다. |
| [작업공간과 안내도 요건](../../../40_domain/specs/ai-workspace.md) | 확인한 사실: 버전 고정 파일, `context-loading.md` 라우팅, 멱등 보강 검사 설명에서 `ide-tools.md`를 적고 있다. |
| [init 흐름](../../../60_codebase/ai-workspace/init-call-flow.md), [update 흐름](../../../60_codebase/ai-workspace/update-call-flow.md) | `ide-tools.md`의 복사와 행 검사를 적은 색인 |
| [원장 index `## 수명 주기`](../../../70_ledger/index.md) | 확인한 사실: `해소(PR #N)`은 PR 번호를 알기 전에는 확정하지 않는다. 그래서 원장 8건의 종결은 PR을 만든 뒤에 한다. |
| [K-0028](../../../70_ledger/active/K-0028-consumer-skill-ide-tools-reference-deferred.md), [K-0038](../../../70_ledger/active/K-0038-debug-breakpoint-precheck-race.md), [K-0039](../../../70_ledger/active/K-0039-ide-tool-list-direct-fetch-deferred.md), [K-0040](../../../70_ledger/active/K-0040-ide-tool-missing-notice-deferred.md), [K-0041](../../../70_ledger/active/K-0041-ide-inspection-kts-tools-deferred.md), [K-0042](../../../70_ledger/active/K-0042-ide-jvm-memory-tools-deferred.md), [K-0043](../../../70_ledger/active/K-0043-ide-debug-attach-process-deferred.md), [K-0044](../../../70_ledger/active/K-0044-deployed-ide-tools-row-description-stale.md) | 이 이슈에서 해소하는 원장 항목. 모두 `ide-tools.md`나 그 안내도 행이 원인이다. |
| [K-0112](../../../70_ledger/active/K-0112-runners-delete-root-path-when-mktemp-fails.md), [K-0125](../../../70_ledger/active/K-0125-update1-runner-runs-in-cwd-when-case-dir-fails.md), [K-0126](../../../70_ledger/active/K-0126-check-context-reads-fenced-example-table.md) | 감사 1차에서 다시 나왔거나 새로 등재한 항목. 이번에 고치지 않는다. K-0112의 같은 문제 가운데 이번에 더한 `ret_fresh`만 고친다. K-0126은 D11과 어긋나는 문장만, K-0112는 지운 검사의 줄 번호만 맞춘다(Task 6, Task 9). |
| [K-0127](../../../70_ledger/active/K-0127-sync-owned-overwrites-concurrent-edit-and-duplicates-section.md) | `sync-owned.sh`의 기존 모드에 있는 한계. 이번에 고치지 않고, 없어진 행 삭제 모드를 적은 문장만 맞춘다(Task 9). |
| [`architecture.md` `## 디자인 원칙`](../../../10_rules/architecture.md) | 확인한 사실: 결정적인 로직은 스크립트로 옮기되, 조건 분기가 과하게 늘어나면 스크립트를 만들지 않고 판단을 `SKILL.md`에 남기는 예외가 있다. D12가 이 예외를 따른다. |
| #136, #144 | 규칙을 도입한 이슈와 실행 표·결정 목록을 더한 이슈 |
| [IntelliJ IDEA MCP 서버 공식 문서](https://www.jetbrains.com/help/idea/mcp-server.html), [JetBrains의 IDE CLI 예고 글](https://blog.jetbrains.com/blog/2026/12/15/redefining-the-ide-intelligence-delivered-everywhere/) | 이슈 본문이 든 외부 문서. 예고 글은 이슈를 쓸 때 원문을 열지 못해 검색 요약으로만 확인했다. |
