# K-0101: issue-work·git-pr·git-pr-feedback 러너가 물려받은 Git 환경 변수로 바깥 저장소의 Git 설정을 덮어쓴다

- **유형**: known issue
- **등재일**: 2026-12-22
- **출처**: 이슈 #171 / audit 발견 F-7 (최종 감사 2차, GPT-6.3)
- **위험도**: 중간(MEDIUM)
- **수용 사유**: issue-work 러너는 `GIT_COMMON_DIR`이나 `GIT_CONFIG`를 누군가 직접 설정한 셸에서 실행할 때만 나타난다. Git 훅이 넘기는 변수에는 이 둘이 없다. 이 저장소에는 훅도 러너를 부르는 CI도 없다. 같은 약점이 git-pr·git-pr-feedback 러너에 이슈 #171 전부터 있어, issue-work만 고치면 두 러너에 같은 문제가 남는다.
- **재검토 조건**: 세 러너 가운데 하나를 Git 훅·CI 등 Git 환경 변수가 설정되는 곳에서 부르게 될 때, 러너 실행 뒤 바깥 저장소의 작성자나 커밋 서명 설정이 바뀐 사례가 나올 때, 세 러너의 임시 저장소 준비 절이나 issue-work 러너 앞부분의 `unset` 목록을 고칠 때, 또는 K-0054를 고칠 때
- **상태**: 수용

## 내용

세 러너는 임시 저장소를 만든 뒤 `git config`로 테스트용 작성자와 `commit.gpgsign false`를 저장한다. 저장소를 지정하는 환경 변수가 넘어오면 이 값이 임시 저장소 대신 변수가 가리키는 바깥 설정에 기록되고, 실행 뒤에도 남아 원래 값을 잃는다.

- `issue-work/tests/run-tests.sh`: `ahx_new`의 `git config` 세 줄이다. 앞부분에서 `GIT_DIR`·`GIT_WORK_TREE`·`GIT_INDEX_FILE`은 비우지만 `GIT_COMMON_DIR`과 `GIT_CONFIG`는 비우지 않는다.
- `git-pr/tests/run-tests.sh`, `git-pr-feedback/tests/run-tests.sh`: 임시 저장소 `$TMP/work`의 준비 절이다. 저장소를 지정하는 환경 변수를 하나도 비우지 않아 `GIT_DIR`이 넘어올 때도 바깥 설정을 덮어쓴다.

## 재검토 이력

| 일자 | 계기 | 판단 | 결과 |
|------|------|------|------|
| 2026-12-23 | 이슈 #183이 issue-work와 git-pr 러너에 임시 저장소를 만드는 검사를 더함 | 계속 수용 | 임시 저장소에 작성자나 서브모듈 설정을 저장하는 새 검사는 `GIT_`으로 시작하는 환경 변수를 모두 비운 하위 셸에서 실행해 바깥 설정에 쓰지 않는다. 위에 적은 기존 준비 절과 issue-work 러너 앞부분의 `unset` 목록은 고치지 않았고 git-pr-feedback 러너는 바꾸지 않았다. 원인은 그대로라 수용을 유지하고 재검토 조건은 바꾸지 않는다 |

<details>
<summary>근거·배경 펼치기</summary>

- **재현(issue-work, 2026-12-22)**: 임시 저장소의 `.git`을 `GIT_COMMON_DIR`로 넘기고 `ahx_new`를 실행하니 바깥 `config`의 `user.name`·`user.email`·`commit.gpgsign`이 테스트 값으로 바뀌었다. 바깥 저장소의 HEAD와 브랜치는 그대로였다. 임시 파일을 `GIT_CONFIG`로 넘겨도 그 파일이 같은 값으로 바뀌었다.
- **재현(git-pr·git-pr-feedback, 2026-12-22)**: 두 러너의 준비 명령(`git init`과 `git config` 세 줄)만 임시 저장소에서 따로 실행했다. `GIT_DIR`과 `GIT_COMMON_DIR` 각각에서 바깥 `config`가 바뀌었다. 러너 전체는 이 조건으로 실행하지 않았다.
- **훅이 넘기는 변수(Git 2.50.1)**: `pre-commit` 훅은 본 저장소에서 `GIT_INDEX_FILE`·`GIT_PREFIX`를, 연결된 worktree에서 `GIT_DIR`까지 받았다. worktree의 훅에서 git-pr·git-pr-feedback 러너를 부르면 이 문제가 생길 수 있다.
- **생긴 시점**: issue-work의 `git config` 준비 코드는 이슈 #171 Task 6(`e7f1b06`)에서 생겼다. git-pr·git-pr-feedback의 준비 코드는 이슈 #171이 바꾸지 않았다.
- **영향**: 스펙·기능 달성 차단. 바깥 저장소의 작성자와 커밋 서명 설정을 잃는다.
- **발생확률**: 특수 조건·엣지. 위 환경 변수가 넘어올 때만 나타난다.
- **위험도 산출**: `classify-risk.sh --impact '스펙·기능 달성 차단' --likelihood '특수 조건·엣지'` → 중간(MEDIUM). 리포트 산출과 같다.
- **K-0054와의 차이**: K-0054는 git-review-quiz·git-review 러너가 바깥 인덱스에 쓰는 문제다. 이 항목은 다른 러너 셋이 바깥 설정에 쓰는 문제이고 원인은 같다.
- **고칠 때의 방향**: 첫 임시 저장소를 만들기 전에 `git rev-parse --local-env-vars`가 나열하는 변수를 모두 비운다. 이 변수를 비운 뒤 `ahx_new`를 실행하면 바깥 설정이 그대로이고 임시 저장소에만 값이 적히는 것을 확인했다. 바깥 설정의 내용이 그대로인지 보는 회귀 테스트를 함께 둔다. K-0054의 두 러너까지 한 이슈에서 고친다.
- **채택하지 않은 대안**: 이슈 #171 다음 회차에 issue-work 러너만 고치는 안. 다른 러너의 같은 문제가 남고 최종 감사를 전체로 다시 받아야 한다.

</details>
