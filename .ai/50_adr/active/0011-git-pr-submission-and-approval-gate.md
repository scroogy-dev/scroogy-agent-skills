---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/58
related_jira:
last_harvested: 2026-12-27
---

# ADR: git-pr의 PR 제출 확장과 승인 게이트

## 결정

- git-pr은 메시지 작성에서 PR 제출까지 수행한다. 옵션이 없으면 PR 유형(정식/드래프트)을 반드시 확인하고, 최종 제목·본문·대상을 제시해 작성자 승인을 받은 뒤에만 해당 유형으로 생성한다.
- 승인 게이트는 유형·옵션과 무관하게 생략할 수 없다. 예외는 issue-work 위임 경로 PR(같은 저장소 이슈만 담고 모든 이슈가 위임이며 모든 AC 판정이 통과하고 판정이나 감사 뒤에 구현과 판정 기준이 바뀌지 않은 드래프트 PR)뿐이며, 시작할 때 받은 위임 승인이 제출 승인을 겸한다. 이때도 대상 저장소·SHA 불변 보관과 재대조는 그대로 한다 (#169, [ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)). 바뀌었거나 비교하지 못한 이슈가 하나라도 들어 있으면 승인을 받는다 (#183). Orca bot이 조율하는 이슈에서는 git-pr이 승인을 그대로 묻고, bot이 소유자가 `SOUL.md`와 `issue-orchestrate` 스킬로 미리 준 승인으로 답한다. 모든 AC가 `충족`이거나 소유자가 넘기기로 한 `이관`인 드래프트 PR만 답할 수 있다 (#182, [ADR 0040](./0040-issue-orchestrate-bot-coordination-skill.md)). 거절하면 제출 없이 최종 제목·본문 파일만 남아 기존 "텍스트만" 용도를 대체한다.
- `--draft`는 유형 확인 질의만 생략하고 드래프트로 확정한다. 이후 절차는 기본 동작과 같다.
- 생성 수단은 `gh pr create` 기본, GitHub MCP `create_pull_request` 폴백(`github.com` 한정). 베이스는 원격 기본 브랜치 자동 감지. `--repo`·`--head`는 생략하지 않는다.
- 승인 SHA를 불변 보관하고 생성 후 head SHA를 대조한다. push 전 저장소를 재확인하고, 저장소 판정은 원격 URL 정규화로 한다(`verify-submit.sh`).
- 포크 기반 제출은 비지원이며 조기 안내 후 종료한다.
- 문서 동기화 점검: 브랜치 diff에서 README·AI-CONTEXT·코드베이스 색인 drift를 감지해 갱신 권고만 남긴다(flag-only 기본, 승인형 tier 선택). 문서 자동 재생성은 하지 않는다 (#17).

## 근거

<details>
<summary>상세 펼치기</summary>

- 메시지 작성 후 사용자가 `gh pr create`로 제목·본문을 옮기는 수동 이관에서 누락·형식 훼손이 생겼다. 실제로는 AI가 스킬 밖에서 제출까지 이어가는 경우가 많았고 그 비공식 동작에는 승인 게이트가 없었다 (#58).
- 드래프트만 스킬 안에서 제출하면 정식 PR은 수동 이관으로 남아 균형이 맞지 않는다.
- 실제 제출은 외부 공개 행위이므로 기본 동작을 "제출까지"로 바꾸는 파괴적 변경의 안전장치로 유형 확인·승인 게이트를 필수화했다.
- 교차모델 audit 6회 발견 20건이 `--head` 고정, 셸 인자 전달 규칙, 원격 URL 정규화, 승인 SHA 대조, `refs/heads/` 완전 ref 조회, MCP host 한정 등을 추가했다. 권장 2건(`git push -u <URL>`의 upstream 오염, 작은따옴표 포함 값 인용 불가 전제)은 반례 실측으로 축소했다.
- PR은 브랜치 diff 전체를 쥔 시점이라 문서 영향 판단 근거가 가장 좋고, 통합 배포에서도 PR당 1회로 집계된다. 무거운 문서 스킬 diff가 PR을 오염시키므로 자동 재생성은 하지 않는다 (#17).

- 2026-12-14 #169에서 일부 변경: 승인 게이트에 issue-work 위임 경로 PR 예외를 두었다. 사용자가 이슈를 시작할 때 위임 경로를 승인하면 그 승인이 드래프트 PR 제출까지 이어진다. 정식 PR과 위임이 아닌 이슈가 섞인 PR은 지금처럼 승인을 받는다 ([ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)).
- 2026-12-23 #183에서 일부 변경: 위임 경로 PR 예외에 검증 뒤 바뀐 것이 없어야 한다는 조건을 더했다. 판정한 뒤에 구현을 고쳐도 지난 기록만으로 승인 없이 제출될 수 있었다. 짧은 SHA와 이름이 같은 태그나 브랜치가 있거나([K-0105](../../70_ledger/active/K-0105-short-sha-same-name-ref-hides-post-verify-change.md)) Git이 변경을 보지 않도록 표시한 파일로 판정이 통과했으면([K-0107](../../70_ledger/active/K-0107-index-flagged-file-change-invisible-to-verify-diff.md)) 이 조건이 변경을 놓쳐 승인 없이 제출될 수 있고, 이 한계는 수용했다.
- 2026-12-27 #182에서 일부 변경: 소유자를 대리해 승인 질의에 답하는 bot을 더했다. git-pr의 질의와 재대조는 그대로 두고 답하는 쪽만 정한다. 정식 PR, 강제 push, 재대조 실패는 소유자가 정한다.
</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- 메시지만 작성하는 별도 옵션(`--message-only`): 승인 거절 경로가 같은 역할을 해 두지 않았다.
- `--draft`와 대칭인 정식 확정 옵션: 두지 않았다.
- 드래프트 → 정식 전환 자동화, 포크 경로: 범위 밖.
- issue-work `--clear`가 문서 drift 신호를 넘기는 방식 (#17): diff에서 직접 재도출 가능해 중복이라 배제.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #17 git-pr 문서 동기화 점검 단계 추가](https://github.com/scroogy-dev/scroogy-agent-skills/issues/17)
- [Issue #58 git-pr PR 제출까지 확장 (유형 확인·승인 게이트 필수화)](https://github.com/scroogy-dev/scroogy-agent-skills/issues/58)
- 일부 변경: [Issue #169](https://github.com/scroogy-dev/scroogy-agent-skills/issues/169), [ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)
- 일부 변경: [Issue #183](https://github.com/scroogy-dev/scroogy-agent-skills/issues/183)

</details>
