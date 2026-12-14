---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/64
last_harvested: 2026-12-14
---

# GitHub 연동 수단 계약 (gh CLI·GitHub MCP)

## 계약

- 기본 수단은 `gh` CLI(GitHub 명령줄 도구)다. `gh`가 없거나 인증되지 않았으면 GitHub MCP(Model Context Protocol)로 폴백한다. MCP 도구 입력은 소유자/저장소만 받고 호스트를 받지 않으므로 폴백은 `github.com` 대상에 한정한다.
- 저장소는 `[호스트/]소유자/저장소`를 `gh pr` 계열과 `gh issue create`·`gh issue view`·`gh issue edit`에 `--repo`, `gh api` 계열에 `--hostname`으로 명시한다. 생략하면 `gh` 로컬 컨텍스트나 `GH_REPO`·`GH_HOST` 환경변수가 저장소를 고른다. `--repo`를 쓰면 PR 선택자 인자가 필수라 브랜치 이름을 지정한다.
- 긴 본문은 `--body-file`로 전달한다(PR 본문, 이슈 본문, 이슈 댓글, 퀴즈 댓글). 이슈 번호 인자는 앞자리 0을 제거한 값이다.
- PR 생성은 `gh pr create --repo --base --head --body-file`이며 `--repo`·`--head`를 생략하지 않는다. MCP `create_pull_request`는 `base`를 누락하면 보정해 넘긴다.
- 이슈 등록은 `gh issue create --repo --title --body-file`이다. MCP로 폴백하면 이슈 생성 도구에 `owner`·`repo`·제목·본문을 모두 승인값으로 넘긴다.
- 이슈 등록의 `agent-ready` 라벨 (#168): 라벨을 붙이기로 승인한 이슈는 `gh issue create`에 `--label 'agent-ready'`를 붙인다. 라벨 유무는 승인 전에 `gh label list --repo --search 'agent-ready' --json name`으로 조회하고 대소문자를 구분하지 않고 비교한다. 종료 코드가 0이 아니면 조회 실패다. 라벨이 없으면 승인받은 뒤 등록 전에 `gh label create --repo --description`으로 만들며 `--color`·`--force`를 쓰지 않는다. MCP에는 라벨 생성 도구가 없고 이슈 생성 도구는 라벨을 붙일 권한이 없으면 라벨을 뺀 채 이슈를 만들므로, MCP 폴백으로는 라벨 없는 이슈만 등록하고 `labels`를 넘기지 않는다.
- 위임 경로의 라벨 조회 (#169): issue-work "새 이슈 시작 시" 3단계 전에 `gh issue view '<이슈 번호>' --repo '<대상 저장소>' --json labels -q '.labels[].name'`으로 라벨을 읽고 대소문자를 구분하지 않고 `agent-ready`와 비교한다. 조회하지 못하면 권장 없이 그 사실을 알린다. `gh`가 없거나 인증되지 않았을 때만 `github.com` 대상에 한해 MCP 이슈 조회 도구로 폴백하고, `gh`가 인증된 상태에서 실패하면 폴백하지 않고 조회 실패로 다룬다.
- 이슈 본문 갱신은 실행 직전에 `gh issue view --repo --json body`로 본문을 다시 받아 기준 본문과 같을 때만 `gh issue edit --repo --body-file`을 실행한다. 조회가 실패하거나 본문이 다르면 실행하지 않는다.
- MCP `pull_request_review_write`의 `resolve_thread`는 활성 스키마가 `method`·`threadId` 외에 `owner`·`repo`·`pullNumber`를 필수로 요구한다. 실행 시점의 활성 스키마를 확인해 필수 입력 전부를 보관한 불변값으로 채운다.
- 리뷰·코멘트 수집은 `gh api --paginate`(reviews, issues comments)와 GraphQL(스레드 `databaseId`·resolve 상태)로 한다.
- push 전에 `git remote get-url --push --all`로 push URL 전체를 조회한다. push URL이 정확히 1개이고 fetch·push URL 모두 head 저장소와 일치할 때만 push한다. git-pr(`verify-submit.sh`)과 git-pr-feedback(`verify-push.sh`)이 모두 이 대조를 한다. 원격 URL은 정규화해 비교하고 표시할 때는 userinfo를 제거한다. 정규화하지 못한 URL은 원문을 출력하지 않고 종류(fetch URL, push URL, `--normalize` 입력)와 기대 형식만 적으며, 알 수 없는 인자는 옵션 이름 형식일 때만 이름을, 아니면 몇 번째 인자인지만 적는다 (#161).
- 브랜치 ref 조회는 `refs/heads/<브랜치>` 완전 ref로 한다(`ls-remote` 다중 매칭 방지).
- Git ref·SHA·ID·경로 등 동적 값은 작은따옴표 인용과 `'\''` 치환으로 셸에 전달한다.
- 슬래시 커맨드 스킬은 `~/.claude/skills/`에서 전역 인식되며 CLAUDE.md 등록이 필요 없다.

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #58 git-pr PR 제출까지 확장](https://github.com/scroogy-dev/scroogy-agent-skills/issues/58)
- [Issue #64 git-pr-feedback 스킬 신규 작성](https://github.com/scroogy-dev/scroogy-agent-skills/issues/64)
- [Issue #74 긴 산출물 파일 1회 생성](https://github.com/scroogy-dev/scroogy-agent-skills/issues/74)
- [Issue #92 git-review-quiz 스킬 신설](https://github.com/scroogy-dev/scroogy-agent-skills/issues/92)
- [Issue #130 이슈 등록 옵션(--create)과 완료의 정의 연결](https://github.com/scroogy-dev/scroogy-agent-skills/issues/130)
- [Issue #161 원격 URL 원문 비노출과 git-pr push URL 대조](https://github.com/scroogy-dev/scroogy-agent-skills/issues/161)
- [Issue #168 이슈 등록 때 위임 가능 기준 보고와 agent-ready 라벨](https://github.com/scroogy-dev/scroogy-agent-skills/issues/168)
- [Issue #169 agent-ready 이슈의 위임 승인과 드래프트 PR 제출](https://github.com/scroogy-dev/scroogy-agent-skills/issues/169)
- [PR #65 리뷰 코멘트 (push URL·userinfo·MCP 스키마·GH_REPO)](https://github.com/scroogy-dev/scroogy-agent-skills/pull/65)
- 구현 SSoT: `git-pr/SKILL.md`, `git-pr-feedback/SKILL.md`, `git-review-quiz/SKILL.md`, `issue-work/SKILL.md`, `issue-audit/SKILL.md`, `git-pr/scripts/verify-submit.sh`, `git-pr-feedback/scripts/verify-push.sh`

</details>
