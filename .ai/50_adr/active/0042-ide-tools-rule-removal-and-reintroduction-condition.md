---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/193
related_jira:
last_harvested: 2026-12-29
---

# ADR: IDE 도구 우선 규칙을 제거하고 update가 이미 배포된 파일과 안내도 행을 지우며 재도입 조건을 두는 결정

- **상태**: 유효

## 결정

- IntelliJ MCP용 IDE 도구 우선 규칙(`10_rules/ide-tools.md`)을 지금 제거하고 배포하지 않는다 (#193). 규칙을 정한 ADR 0029와 0030은 폐기한다.
  - **배포**: dev 템플릿의 규칙 파일과 안내도 규칙 표의 행, shared `context-loading.md`의 안내 두 곳, 멱등 보강 검사의 `ide-tools.md` 행 항목을 뺀다.
  - **로컬 서버 절**: dev `testing-principles-local.md` 템플릿의 `## 로컬 서버` 절에는 `실행 명령`만 둔다. 이미 배포된 파일은 사용자 관리 파일이라 update가 고치지 않는다.
  - **이 저장소 전용 도구**: 도구별 결정 목록, 목록 대조 스크립트, 도구 이름 목록 사본, 러너의 일치 검사를 지운다. 내용은 git 이력에 남는다.
- **재도입 조건**: JetBrains IDE CLI가 정식 출시되고, IDE 창 없이 워크트리에서 동작하는 것을 확인했을 때 IDE 도구 규칙을 다시 도입한다. 조건을 채우면 새 이슈로 다룬다.
- ai-workspace update는 이미 배포된 규칙 파일과 안내도 행을 지운다.
  - **프로파일**: 고른 프로파일과 관계없이 지운다.
  - **규칙 파일**: update-1이 `rm -f`로 지운다. 지우지 못하면 실패를 완료 보고에 적고 update를 계속한다. 안내도 행은 그대로 지우고, 다음 update가 파일 삭제를 다시 시도한다.
  - **안내도 행의 범위**: `## 프로젝트 규칙` 섹션의 첫 표가 규칙 표일 때, 그 표에서 `파일` 칸이 `.ai/10_rules/ide-tools.md`인 행이다. 같은 행이 여럿이면 모두 지운다. 코드 펜스와 HTML 주석 안의 행, 둘째 표의 행, 다른 칸에만 경로가 있는 행은 지우지 않는다.
  - **행만 남은 저장소**: 규칙 파일 없이 안내도 행만 있어도 그 행을 지우고 원문을 완료 보고에 적는다.
  - **규칙 표의 조건**: 첫 행이 헤더이고 바로 다음 행이 구분선이다. 헤더의 앞 세 칸은 차례로 `파일`, `설명`, `사용 시점`이고 뒤의 사용자 확장 열은 허용한다. `파일`, `설명` 두 칸만 있는 구버전 헤더도 규칙 표로 본다.
  - **사용자가 고친 행**: 설명을 고친 행도 묻지 않고 지우고, 지운 행의 원문을 완료 보고에 적는다.
  - **지울 것이 없을 때**: 아무것도 출력하지 않고 성공으로 끝난다. 안내도, 규칙 섹션, 규칙 표가 없을 때와 첫 표가 규칙 표가 아닐 때도 같다.
  - **지울 수 없을 때**: 경로가 든 표 행이 있는데 안내도의 구간 경계를 정할 수 없으면 파일을 바꾸지 않고 실패를 완료 보고에 적는다. 조회, 쓰기, 원문 출력 가운데 하나라도 실패하면 안내도를 원래 내용으로 두고 실패를 완료 보고에 적는다.
  - **헬퍼**: 행 삭제는 `sync-owned.sh --drop-rule`이 맡고, update-4의 멱등 보강 검사보다 먼저 실행한다.
- ADR 0029에서 계속 유효한 `testing-principles.md` 행 복구 결정은 [ADR 0023](./0023-testing-principles-pair-and-consumer-skill-references.md)으로 옮긴다. 헬퍼의 역할과 규칙 표 보존의 예외는 [ADR 0028](./0028-ai-workspace-owned-sections-and-profile-row.md)에 적는다.

## 근거

<details>
<summary>상세 펼치기</summary>

- **전제가 맞지 않음**: IntelliJ MCP는 IntelliJ가 켜져 있고 대상 프로젝트가 열려 있을 때를 전제로 한다. IntelliJ에서 프로젝트를 직접 열고 에이전트와 일할 때만 유용하고, Orca처럼 여러 워크트리에서 병렬로 작업할 때는 쓰기 어렵다.
- **사용 실적**: 규칙을 도입할 때(#136) Claude Code 세션 로그 662개에서 IntelliJ MCP 호출이 0건이었다. 2026-12-29에 다시 확인했을 때도 남아 있는 Claude Code 로그에서 호출을 찾지 못했고, Claude Code와 Codex 설정에 IntelliJ MCP가 등록되어 있지 않았다.
- **유지 비용**: 에이전트가 코드 작업마다 쓰지 못할 100줄짜리 규칙을 읽는다. IntelliJ를 업데이트하면 도구 101개의 결정 목록을 다시 대조해야 하고, 관련 원장이 8건 남아 있었다.
- **재도입 조건을 IDE CLI로 둔 이유**: JetBrains가 IDE 창 없이 쓰는 IDE CLI를 예고했다. 창 없이 워크트리에서 동작하면 위의 전제 문제가 사라진다. 명령 체계가 달라 규칙을 새로 써야 할 가능성이 크다.
- **update가 행까지 지우는 이유**: update는 안내도에 이미 있는 행을 사용자 행으로 보존한다. 템플릿에서만 빼면 배포된 저장소에 없는 파일을 가리키는 행이 남는다.
- **고친 행도 지우는 이유**: 가리키는 파일이 없어지므로 행을 남길 이유가 없다. 원문은 완료 보고에 남는다.
- **지우는 범위를 첫 표로 한정한 이유**: 안내도 전체에서 지우면 사용자가 다른 표나 본문에 쓴 내용까지 지울 수 있다. `파일` 칸을 견주는 방법은 update의 행 누락 검사와 같다. 행 누락 검사는 코드 펜스와 HTML 주석을 가리지 않아, 실제 표보다 앞에 예시 표가 있으면 두 쪽이 서로 다른 표를 첫 표로 본다(원장 K-0126).
- **헤더와 구분선을 확인하는 이유**: 열 순서가 다른 표에서는 첫 칸이 `파일`이라는 보장이 없어 다른 규칙의 행을 지울 수 있다. 규칙 표가 아닌 첫 표에 경로가 있어도 실패로 보고하지 않는다. 그 행이 규칙 행인지 알 수 없고, 헤더 이름이 다른 것은 멱등 보강 검사가 이미 보고한다.
- **명령의 실패를 확인하는 이유**: 조회가 실패한 것을 지울 것이 없는 것으로 보면 행을 남긴 채 성공으로 끝나거나 안내도 본문을 잃는다.
- **쓰기 직전에 바이트 수를 견주는 이유**: 결과와 지운 행의 바이트 수를 더해 원본과 같은지 보면, 구간이 빠진 것과 끝 줄바꿈이 바뀐 것을 모두 찾는다. 행 수로는 끝 줄바꿈이 바뀐 것을 찾지 못한다.
- **검사보다 먼저 지우는 이유**: 지울 행 때문에 행 순서 어긋남이 보고되어 필요 없는 정렬 질의가 나오는 것을 막는다.
- **되돌릴 때**: 이 변경을 되돌려도 이미 update한 저장소는 저절로 돌아오지 않는다. 되돌린 스킬을 다시 설치하고 그 저장소에서 update를 실행하면 파일과 표준 행이 다시 들어간다. 사용자가 고친 설명은 완료 보고의 원문이나 그 저장소의 git 이력에서 옮긴다.
- **원인이 사라진 원장 항목**: K-0028, K-0038, K-0039, K-0040, K-0041, K-0042, K-0043, K-0044. 모두 이 규칙이나 그 안내도 행이 원인이다.

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- 규칙을 그대로 두는 안: 쓰지 못할 규칙을 읽는 비용과 결정 목록의 유지 비용이 남아 배제.
- 결정 목록을 이력 문서로 보존하는 안: 읽는 규칙과 대조 도구가 없어지고 내용은 git 이력에 남아 불필요.
- 사용자가 고친 행은 보여 주고 확인한 뒤 지우는 안: 가리키는 파일이 없어 행을 남길 이유가 없어 배제.
- `Run Configuration 이름`을 사람이 참고하는 항목으로 두는 안: 읽는 곳이 `ide-tools.md`뿐이어서 불필요.
- 창 없이 띄운 IntelliJ MCP 서버를 워크트리에서 쓰는 방법을 검증하는 안: 규칙을 제거하므로 확인할 대상이 없어 불필요.
- JetBrains IDE CLI용 규칙을 지금 쓰는 안: 아직 출시 전이라 보류.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #193](https://github.com/scroogy-dev/scroogy-agent-skills/issues/193)
- 폐기한 결정: [ADR 0029 IDE 도구 우선 규칙 배포](../superseded/0029-ide-tools-rule-dev-profile-distribution.md), [ADR 0030 실행 표와 도구별 결정 목록](../superseded/0030-ide-tools-execution-table-and-tool-decisions.md)
- 관련 결정: [ADR 0023 테스트 실행 원칙 쌍](./0023-testing-principles-pair-and-consumer-skill-references.md), [ADR 0028 소유 구간과 profile 행](./0028-ai-workspace-owned-sections-and-profile-row.md)
- 절차와 헬퍼: [`ai-workspace/SKILL.md`](../../../ai-workspace/SKILL.md) update-1·update-4·update-5, [`sync-owned.sh`](../../../ai-workspace/scripts/sync-owned.sh)
- 검사: [`ai-workspace/tests/run-tests.sh`](../../../ai-workspace/tests/run-tests.sh) `init 설치: ide-tools 미배포`·`폐기한 규칙 정리` 묶음
- 외부 문서: [IntelliJ IDEA MCP 서버](https://www.jetbrains.com/help/idea/mcp-server.html), [JetBrains의 IDE CLI 예고 글](https://blog.jetbrains.com/blog/2026/12/15/redefining-the-ide-intelligence-delivered-everywhere/)(원문을 열지 못해 검색 요약으로만 확인)

</details>
