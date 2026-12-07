# K-0078: verify-push.sh 자격 증명 비노출 테스트에 네트워크 차단 전제가 명시되지 않았다

- **유형**: known issue
- **등재일**: 2026-12-06
- **출처**: 이슈 #161 계획 감사 발견 F-4
- **위험도**: 낮음(LOW)
- **수용 사유**: 이슈 #161 Task 1이 fetch·push URL 케이스를 기존 임시 저장소 준비를 재사용하거나 같은 방식으로 만들라고 적었고, 기존 URL 원격 섹션은 이미 `GIT_ALLOW_PROTOCOL=file`을 붙인다. 테스트에 쓰는 자격 증명은 실제 값이 아닌 고유 문자열이다.
- **재검토 조건**: `git-pr-feedback/tests/run-tests.sh`가 `verify-push.sh`를 `https` 원격으로 부르면서 `GIT_ALLOW_PROTOCOL=file`을 붙이지 않은 케이스가 확인될 때, 또는 러너 실행이 외부 네트워크 접속으로 지연·실패한 사례가 나올 때
- **상태**: 해소(PR #165)

## 내용

`git-pr-feedback/scripts/verify-push.sh`는 fetch URL이 비어 있지 않으면 1·2번 검사 위반 뒤에도 3번 검사에서 `git ls-remote`를 실행한다. 이슈 #161 Task 1은 `https://user:<토큰>@github.com/owner` 형태의 정규화 실패 URL로 테스트하라고 적었지만 `GIT_ALLOW_PROTOCOL=file` 전제를 적지 않았다. 이 전제가 빠지면 테스트가 실제 `github.com`으로 요청을 보내 오프라인·샌드박스 환경에서 지연되거나 실패한다.

## 재검토 이력

- 2026-12-07 이슈 #161 계획 감사 3차 기등재 참조: Task 0에서 spec D9로 정하고 Task 1이 `verify-push.sh` fetch·push URL 케이스에 `GIT_ALLOW_PROTOCOL=file`을 붙여 원인이 사라졌다. 해소는 PR 번호를 알 때 git-pr 원장 대조로 적는다.

<details>
<summary>근거·배경 펼치기</summary>

- **영향**: 기능 저하. 러너가 네트워크에 의존하게 된다.
- **발생확률**: 특수 조건·엣지. 기존 섹션을 따르지 않고 새로 준비 코드를 쓸 때만 생긴다.
- **범위**: git-pr `verify-submit.sh`의 새 모드는 1·2번 검사만 하고 `ls-remote`를 부르지 않아 해당하지 않는다.
- **채택하지 않은 대안**: 계획 단계에서 Task 1 `테스트 먼저`에 전제를 한 줄 더하는 보정. 등급 기본값(이관)대로 사용자가 이관으로 정했다.

</details>
