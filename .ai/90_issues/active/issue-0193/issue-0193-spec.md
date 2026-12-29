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
| [`check-ide-tool-list.sh`](../../../../ai-workspace/tests/check-ide-tool-list.sh) | 확인한 사실: 도구 이름 목록 사본을 결정 목록과 대조하는 저장소 전용 스크립트다. 결정 목록이 없으면 쓸 곳이 없다. |
| [ADR 0029](../../../50_adr/active/0029-ide-tools-rule-dev-profile-distribution.md) | 폐기 대상. 확인한 사실: 규칙 섹션이나 표를 복구한 실행에서 `testing-principles.md` 행도 함께 넣는 결정이 여기에만 있고, 규칙을 지운 뒤에도 유효하다. |
| [ADR 0030](../../../50_adr/active/0030-ide-tools-execution-table-and-tool-decisions.md) | 폐기 대상. 실행 표와 도구별 결정 목록을 정했다. |
| [ADR 0023](../../../50_adr/active/0023-testing-principles-pair-and-consumer-skill-references.md) | 확인한 사실: `context-loading.md` 테스트 절의 `ide-tools.md` 참조와 local 템플릿의 `## 로컬 서버` 절을 적고 있어 함께 고쳐야 한다. |
| [ADR index `## 수명 주기`](../../../50_adr/index.md) | 확인한 사실: 폐기한 ADR은 상태를 `폐기(이슈 #N)`로 바꿔 `superseded/`로 옮기고 들어오는 링크를 고친다. `superseded/`의 ADR은 이력을 확인할 때만 읽는다. 지금까지 옮긴 ADR은 없다. |
| [ADR 0008](../../../50_adr/active/0008-writing-principles-ssot-distribution.md), [ADR 0028](../../../50_adr/active/0028-ai-workspace-owned-sections-and-profile-row.md) | 버전 고정 파일의 배포와 update가 바꾸는 소유 구간의 경계 |
| [도구별 결정 목록](../../../40_domain/specs/ide-tools-decisions.md) | 정리 대상. 확인한 사실: IntelliJ 2026.3의 MCP 도구 101개를 기준으로 쓴 목록이다. |
| [작업공간과 안내도 요건](../../../40_domain/specs/ai-workspace.md) | 확인한 사실: 버전 고정 파일, `context-loading.md` 라우팅, 멱등 보강 검사 설명에서 `ide-tools.md`를 적고 있다. |
| [init 흐름](../../../60_codebase/ai-workspace/init-call-flow.md), [update 흐름](../../../60_codebase/ai-workspace/update-call-flow.md) | `ide-tools.md`의 복사와 행 검사를 적은 색인 |
| [원장 index `## 수명 주기`](../../../70_ledger/index.md) | 확인한 사실: `해소(PR #N)`은 PR 번호를 알기 전에는 확정하지 않는다. 그래서 원장 8건의 종결은 PR을 만든 뒤에 한다. |
| [K-0028](../../../70_ledger/active/K-0028-consumer-skill-ide-tools-reference-deferred.md), [K-0038](../../../70_ledger/active/K-0038-debug-breakpoint-precheck-race.md), [K-0039](../../../70_ledger/active/K-0039-ide-tool-list-direct-fetch-deferred.md), [K-0040](../../../70_ledger/active/K-0040-ide-tool-missing-notice-deferred.md), [K-0041](../../../70_ledger/active/K-0041-ide-inspection-kts-tools-deferred.md), [K-0042](../../../70_ledger/active/K-0042-ide-jvm-memory-tools-deferred.md), [K-0043](../../../70_ledger/active/K-0043-ide-debug-attach-process-deferred.md), [K-0044](../../../70_ledger/active/K-0044-deployed-ide-tools-row-description-stale.md) | 이 이슈에서 해소하는 원장 항목. 모두 `ide-tools.md`나 그 안내도 행이 원인이다. |
| #136, #144 | 규칙을 도입한 이슈와 실행 표·결정 목록을 더한 이슈 |
| [IntelliJ IDEA MCP 서버 공식 문서](https://www.jetbrains.com/help/idea/mcp-server.html), [JetBrains의 IDE CLI 예고 글](https://blog.jetbrains.com/blog/2026/12/15/redefining-the-ide-intelligence-delivered-everywhere/) | 이슈 본문이 든 외부 문서. 예고 글은 이슈를 쓸 때 원문을 열지 못해 검색 요약으로만 확인했다. |
