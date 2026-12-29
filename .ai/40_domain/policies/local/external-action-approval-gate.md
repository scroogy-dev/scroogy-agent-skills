---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/58
last_harvested: 2026-12-29
---

# 외부 공개 행위 승인 게이트 정책

## 정책

- 외부 공개 행위는 실행 전에 최종 내용을 그대로 제시하고 사용자 승인을 받는다. 승인 게이트는 옵션·유형과 무관하게 생략할 수 없다.
- 질의를 생략하는 예외는 issue-work 위임 경로 하나다. 사용자가 이슈를 시작하기 전의 시작 선택에서 위임을 고르면 그 승인이 드래프트 PR 제출까지의 승인이 되어, 커밋·작업 브랜치 push와 위임 경로 PR(같은 저장소 이슈만 담고 모든 이슈가 위임이며 모든 AC 판정이 통과하고 그 뒤에 구현과 판정 기준이 바뀌지 않은 드래프트 PR)의 제출은 다시 묻지 않는다. 라벨은 권장과 승인 범위를 바꾸지 않고 승인을 갈음하지 않는다. 위임 경로는 이슈 댓글 등록과 이슈 본문 갱신을 하지 않고, 드래프트 PR 밖의 외부 쓰기가 필요해지면 멈춘다. 승인 질의 없이 제출해도 대상 저장소·SHA 불변 보관과 실행 직전 재대조는 그대로 하며, 강제 push가 필요하거나 재대조가 실패하면 중단하고 별도 승인을 받는다. 감사를 자동 호출한 위임 이슈도 같은 예외를 쓰며, 최종 감사 리포트가 1단계 충족과 2단계 통과나 주의일 때만 위임 경로 PR로 센다 (#171). 판정이나 감사 뒤에 바뀌었거나 비교하지 못한 이슈, 감사를 생략한 위임인데 최종 감사 리포트가 있는 이슈가 하나라도 든 PR은 승인을 받는다 (#183).
- Orca bot이 `issue-orchestrate` 스킬로 조율하는 이슈는 소유자가 bot의 `SOUL.md`와 스킬로 미리 준 승인으로 커밋, 작업 브랜치 push, 드래프트 PR 제출을 한다. 승인 게이트를 생략하지 않고 git-pr과 git-pr-feedback의 질의에 bot이 답한다. PR 제출에는 모든 AC가 `충족`이거나 소유자가 넘기기로 한 `이관`일 때만 답하고, push하기 전에 커밋마다 바뀐 파일을 확인한다. 정식 PR 전환, 강제 push, 이슈 본문 수정, 이슈·PR 댓글, 라벨 변경은 소유자가 그 건을 승인한 뒤에만 하며 승인을 다음 건에 이어 쓰지 않는다 (#182, #191).
  - 정식 PR 전환: PR은 드래프트로만 제출한다. 정식으로 바꿀지는 완료 보고와 함께 묻고, 소유자가 그 건을 승인했을 때만 bot이 바꾼다. 바꾸기 직전에 PR을 다시 읽고, 읽지 못했거나 최신 커밋이 소유자에게 알린 것과 다르면 바꾸지 않고 다시 묻는다 (#191).
  - PR 뒤에 고친 커밋의 push: 고친 커밋에서 전체 테스트가 통과했고, 바뀐 파일이 소유자가 그 조치에 정한 고칠 파일과 그 조치가 고친 원장 파일뿐일 때만 bot이 미리 받은 승인으로 답한다. 그 밖이면 push하지 않고 소유자에게 묻는다. push가 거부돼도 다시 시도하지 않고 묻는다 (#191).
  - PR 감시: Orca 안의 예약이고 GitHub에 쓰지 않으므로 외부 공개 행위로 세지 않는다. 걸거나 지울 때 묻지 않는다 (#191).
  - 답글 게시와 스레드 resolve: 소유자가 그 건을 승인한 뒤에만 한다 (#191).
  - 머지와 자동 머지 예약: 소유자가 승인해도 bot과 워커가 하지 않으며 머지는 소유자가 직접 한다. 작업 브랜치의 커밋을 베이스 브랜치에 push하는 것도 머지로 본다 (#191).
- 이슈 등록 승인과 시작 선택은 다른 외부 공개 행위를 승인하지 않는다. 즉시 수행을 골랐다는 이유로 커밋·push·PR 제출을 하지 않고, 자체 검증으로 마친 이슈의 PR도 제출 승인을 받는다 (#178).
- 감사 자동 호출의 선택이 승인하는 것은 감사 호출과 정해진 범위의 로컬 커밋, 기본값이 있는 발견의 자동 결정이다. 기존 경로에서는 push·PR 제출·이슈 댓글을 승인하지 않으며, 마무리 앞에서 멈춰 사용자가 정한다. 사용자의 변경은 이미 스테이징했어도 커밋하지 않는다 (#171).
- 작업 도중 모델이 바뀌어도 이미 받은 승인의 범위를 넓히지 않는다. 기존 승인이 유효하면 같은 내용을 다시 묻지 않는다. 승인받은 행동을 새 환경에서 할 수 없으면 다른 방법으로 바꾸지 않고 사용자의 선택을 받는다. 즉시 수행의 작업 문서가 없다는 사실을 위임 승인으로 보지 않는다 (#179).
- 대상: PR 생성(git-pr), 리뷰 답글 게시·스레드 resolve·push(git-pr-feedback), 이슈 등록(issue-work `--create`, 대상 저장소의 라벨 생성 포함), 이슈 본문 갱신(issue-work "새 이슈 시작 시" 6단계, 변경 통제의 범위 확장과 재승인받은 완화, 완료 확인의 배포 후 확인 후보 추가), 이슈 댓글 등록(issue-work `--clear`), 퀴즈 댓글 게시(git-review-quiz `--comment`).
- 승인 대상이 긴 산출물이면 파일 경로와 요약 제시가 "제시"에 해당한다 ([ADR 0013](../../../50_adr/active/0013-long-output-single-file-generation.md)).
- 승인한 값(제목·본문 파일, 대상 저장소, 소스 브랜치, SHA)은 불변 보관하고 실행 직전에 재대조한다. 승인 후 원격 상태가 달라졌으면 실행하지 않고 중단해 다시 승인받는다.
- 저장소는 현재 브랜치의 upstream 원격 URL에서 독립적으로 확정하고, `gh pr` 계열에는 `--repo`, `gh api` 계열에는 `--hostname`을 명시한다. 원격이 없거나 복수면 사용자에게 질의한다.
- 셸 명령에 보간하는 동적 값(원격 이름·브랜치·SHA·ID·경로)은 작은따옴표로 감싸고 값 속 작은따옴표는 `'\''`로 치환한다.
- 승인 화면에 제시하는 원격 URL은 userinfo(자격증명 부분)를 제거한 형태로 표시한다.
- 로컬 변경(원장 파일 생성 등)은 외부 공개 행위가 아니다. 그 커밋·push만 게이트 대상이다.
- 사용자 선택 없는 자동 일괄 조치(자동 답글·자동 수정·자동 resolve·자동 보정)는 하지 않는다. 사용자가 이슈마다 고른 감사 자동 호출은 등급별 기본값이 있는 발견만 자동으로 결정하고, 기본값이 없는 발견은 사용자가 정한다 (#171).

<details>
<summary>근거 펼치기</summary>

- 제출·게시는 되돌리기 어려운 공개 행위다. 기본 동작을 "제출까지"로 확장한 파괴적 변경의 안전장치가 승인 게이트다 (#58).
- `--repo`를 생략하면 로컬 `gh` 컨텍스트나 `GH_REPO` 환경변수가 저장소를 고르고, `--head`를 생략하면 실행 시점 현재 브랜치가 쓰여 승인받은 대상과 어긋난다 (#58, PR #65).
- `gh api`의 기본 호스트는 github.com이라 GitHub Enterprise에서 호스트를 생략하면 같은 소유자/저장소·번호의 무관한 PR을 읽는다 (#92).
- 유효한 Git ref는 작은따옴표와 셸 메타문자를 포함할 수 있어 단순 치환은 인용을 깨고 브랜치명 내용을 실행한다 (PR #65).
- `git remote get-url`은 사용자명·토큰이 든 HTTPS URL을 반환할 수 있어 그대로 출력하면 대화·로그에 자격증명이 샌다 (PR #65).
- 수집·승인 사이에 리뷰어가 남긴 새 피드백을 보지 못한 채 resolve로 닫는 것을 막기 위해 실행 직전 스냅샷 대조를 둔다 (PR #65).
- 이슈 등록과 이슈 본문 갱신도 되돌리기 어려운 공개 행위라 대상에 넣었다 (#130).
- 이슈 등록 때 대상 저장소에 `agent-ready` 라벨을 만드는 것도 저장소 밖에 결과가 남는 쓰기라, 등록 승인 대상에 라벨 생성을 함께 넣고 승인 없이 만들지 않는다. 승인 답에서 라벨을 붙이기로 바꿨는데 라벨이 없으면 다시 승인받는다 (#168).
- 이슈 본문 갱신(`gh issue edit --body-file`)은 본문 전체를 바꾼다. 그래서 "실행 직전 재대조"를 기준 본문 비교로 적용한다. 초안 직전에 받은 기준 본문과 실행 직전에 다시 받은 본문이 다르면 실행하지 않고 다시 묻는다 (#130).
- 재승인받아 AC를 고치거나 빼는 완화도 이슈 본문을 같은 명령으로 바꾸므로 대상에 적었다 (#145).
- 위임 경로 예외: 사용자가 이슈를 시작할 때 위임 경로로 정하면, 결과를 드래프트 PR 하나에서 한 번 점검하게 해 사용자를 기다리는 단계를 없앤다. 라벨만으로 승인을 갈음하면 라벨을 붙일 권한이 있는 누구나 PR 제출을 승인한 셈이 되므로 시작할 때 사용자 승인을 받는다. 외부 쓰기를 드래프트 PR 하나로 두려고 이슈 댓글과 이슈 본문 갱신을 하지 않는다. 정식 PR과 위임이 아닌 이슈가 섞인 PR은 승인을 받는다. 원래 위임 PR이 머지되기 전에 갈라진 브랜치가 지난 위임 기록으로 승인 없이 제출되는 한계는 원장 [K-0093](../../../70_ledger/active/K-0093-git-pr-delegation-record-reused-by-pre-merge-branch.md)으로 수용했고, #183 뒤에는 세지 않는 변경만 더한 브랜치에서만 남는다 (#169, [ADR 0037](../../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md)). 위임을 라벨로 권장하던 규칙은 #178에서 없앴다 ([ADR 0038](../../../50_adr/active/0038-issue-work-start-choice-and-self-verification.md)).
- 검증 뒤 변경을 조건에 넣은 이유: 위임 승인은 판정이 통과한 구현을 제출하는 승인이다. 판정한 뒤에 바뀐 구현은 그 승인이 다루지 않는다. 짧은 SHA와 이름이 같은 태그나 브랜치가 있거나([K-0105](../../../70_ledger/active/K-0105-short-sha-same-name-ref-hides-post-verify-change.md)) Git이 변경을 보지 않도록 표시한 파일로 판정이 통과했으면([K-0107](../../../70_ledger/active/K-0107-index-flagged-file-change-invisible-to-verify-diff.md)) 이 조건이 변경을 놓쳐 승인 없이 제출될 수 있다. 두 한계는 수용했다 (#183).
- 감사 자동 호출이 로컬 커밋까지만 승인하는 이유: 감사는 커밋한 대상을 봐야 하지만 결과를 밖에 공개할 필요는 없다. 다른 벤더 도구에 저장소 내용이 전달되는 것은 사용자가 호출 명령을 적고 이슈마다 고르는 것으로 정한다 (#171, [ADR 0039](../../../50_adr/active/0039-issue-work-audit-auto-call.md)).
- bot의 미리 준 승인을 셋으로 한정한 이유: 드래프트 PR까지는 되돌리기 쉽고 소유자가 결과를 한 번에 점검할 수 있다. bot마다 `SOUL.md`에 금지 항목을 두어 그 밖의 쓰기는 건마다 승인받고, 머지와 자동 머지 예약은 승인해도 하지 않는다 (#191). 줄 순서만 바꿔 옮긴 이전 이슈 파일은 push 전 확인이 단순 이동으로 볼 수 있다([K-0113](../../../70_ledger/active/K-0113-orchestrate-push-check-r100-hides-content-change.md), 수용) (#182, [ADR 0040](../../../50_adr/active/0040-issue-orchestrate-bot-coordination-skill.md)).
- 완료 확인에서 배포 후 확인 후보를 이슈 본문 `## 배포 후 확인`에 더하는 것도 같은 명령으로 본문을 바꾸므로 6단계와 같은 승인·기준 본문 비교를 적용한다. 3-2에서 운영 의존 AC를 배포 후 확인으로 옮기는 것은 재승인받은 완화에 들어간다 (#156).
- 모델이 바뀌어도 승인 범위를 그대로 두는 이유: 승인은 사용자가 정한 행동에 준 것이다. 도구나 권한이 달라졌다고 AI가 다른 외부 쓰기로 바꾸면 승인받지 않은 행동이 된다 (#179, [ADR 0041](../../../50_adr/active/0041-issue-work-reevaluation-and-handoff.md)).

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #58 git-pr PR 제출까지 확장](https://github.com/scroogy-dev/scroogy-agent-skills/issues/58)
- [Issue #64 git-pr-feedback 스킬 신규 작성](https://github.com/scroogy-dev/scroogy-agent-skills/issues/64)
- [Issue #74 긴 산출물 중복 생성 제거](https://github.com/scroogy-dev/scroogy-agent-skills/issues/74)
- [Issue #92 git-review-quiz 스킬 신설](https://github.com/scroogy-dev/scroogy-agent-skills/issues/92)
- [Issue #130 이슈 등록 옵션(--create)과 이슈 본문 템플릿, 완료의 정의를 이슈·spec·PR로 잇기](https://github.com/scroogy-dev/scroogy-agent-skills/issues/130)
- [Issue #145 한 문장 요구사항과 계획·검증·구현 루프](https://github.com/scroogy-dev/scroogy-agent-skills/issues/145)
- [Issue #156 AC 판정 시점과 배포 후 확인](https://github.com/scroogy-dev/scroogy-agent-skills/issues/156)
- [Issue #168 이슈 등록 때 위임 가능 기준 보고와 agent-ready 라벨](https://github.com/scroogy-dev/scroogy-agent-skills/issues/168)
- [Issue #169 agent-ready 이슈의 위임 승인과 드래프트 PR 제출](https://github.com/scroogy-dev/scroogy-agent-skills/issues/169)
- [Issue #171 다른 벤더 감사 자동 호출과 위임 경로](https://github.com/scroogy-dev/scroogy-agent-skills/issues/171)
- [Issue #178 진행 방식 추천과 사용자 선택 뒤 시작](https://github.com/scroogy-dev/scroogy-agent-skills/issues/178)
- [Issue #179 작업 도중의 진행 방식 재평가와 모델 인계](https://github.com/scroogy-dev/scroogy-agent-skills/issues/179)
- [Issue #182 Orca bot의 이슈 작업 조율 스킬](https://github.com/scroogy-dev/scroogy-agent-skills/issues/182)
- [Issue #183 검증 뒤 바뀐 구현을 충족이나 완료로 적지 않기](https://github.com/scroogy-dev/scroogy-agent-skills/issues/183)
- [Issue #191 드래프트 PR 뒤의 리뷰 조율과 머지 요청](https://github.com/scroogy-dev/scroogy-agent-skills/issues/191)
- [PR #65 리뷰 코멘트](https://github.com/scroogy-dev/scroogy-agent-skills/pull/65)

</details>
