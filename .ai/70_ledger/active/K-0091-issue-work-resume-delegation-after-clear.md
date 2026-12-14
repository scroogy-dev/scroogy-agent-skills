# K-0091: issue-work `--clear` 뒤 PR 생성 전에 세션이 끊기면 `--resume`이 위임 경로 기록을 찾지 못한다

- **유형**: known issue
- **등재일**: 2026-12-13
- **출처**: 이슈 #169 / audit 발견 F-4 (최종 1차)
- **위험도**: 낮음(LOW)
- **수용 사유**: git-pr은 이슈 문서를 archive에서 먼저 찾으므로 git-pr을 다시 실행하면 summary `진행 경로`가 `위임`인 이슈의 드래프트 PR 제출이 승인 질의 없이 이어진다. 기존 경로에도 `--clear`와 PR 생성 사이에 같은 공백이 있어 위임 경로가 만든 회귀가 아니다. `--resume`이 archive를 읽게 바꾸면 archive는 명시 요청 때만 읽는다는 적재 규칙과 부딪힌다.
- **재검토 조건**: issue-work `--resume`의 읽기 대상이나 `--clear`의 archive 이관 시점을 바꿀 때, 또는 `--clear` 뒤 세션이 끊겨 PR을 만들지 못한 채 위임 경로 이슈가 남은 사례가 나올 때
- **상태**: 수용

## 내용

issue-work `--clear`는 summary Task N 블록에 `PR 대기`를 적고 이슈 디렉토리를 archive로 옮긴 뒤 git-pr로 넘어간다. `--resume`은 `.ai/90_issues/active/`와 `.ai/99_workspace/`만 읽으므로, 그 사이에 세션이 끊기면 위임 경로와 PR 대기 상태를 읽지 못하고 진행 중인 이슈가 없다고 본다.

## 재검토 이력

없음

<details>
<summary>근거·배경 펼치기</summary>

- **영향**: 기능 저하. 승인을 다시 묻지 않으므로 AC3에 어긋나지 않고, git-pr 재실행으로 제출이 이어진다. 감사는 스펙·기능 달성 차단으로 보았으나 `--response`에서 영향 축을 재판정했다.
- **발생확률**: 특수 조건·엣지. `--clear`와 git-pr은 Task N 안에서 연달아 실행된다.
- **검토한 대안**: active가 비어 있으면 archive에서 Task N `PR 대기` 이슈를 찾는 안. archive 적재 규칙의 예외가 생기고, 이미 제출한 PR과 중단한 위임을 가리는 조건이 따로 필요하다.

</details>
