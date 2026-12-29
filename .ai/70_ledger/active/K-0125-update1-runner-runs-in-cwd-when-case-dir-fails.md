# K-0125: ai-workspace 러너가 검사용 하위 디렉토리를 만들지 못하면 현재 디렉토리에서 update-1을 실행한다

- **유형**: known issue
- **등재일**: 2026-12-29
- **출처**: 이슈 #193 (최종 감사 1차, 변경 전부터 있던 결함)
- **위험도**: 중간(MEDIUM)
- **수용 사유**: 상위 임시 디렉토리는 만들어졌는데 그 아래의 하위 디렉토리만 만들지 못할 때 생긴다. 러너가 도는 동안 디스크가 차는 것처럼 드문 상황이고, 바뀌는 파일은 git으로 관리해 되돌릴 수 있다. 이슈 #193이 바꾸지 않은 함수라 소유자가 고치지 않고 등재하기로 정했다.
- **재검토 조건**: `ai-workspace/tests/run-tests.sh`의 `run_update1`, `update1_violations`, `testing_update1_violations`를 고칠 때, K-0112를 고칠 때, 또는 러너를 실행한 뒤 작업 사본의 `.ai/`가 바뀐 사례가 나올 때
- **상태**: 수용

## 내용

`update1_violations`와 `testing_update1_violations`는 하위 `mktemp -d`의 결과를 확인하지 않고 `run_update1`에 넘긴다. 값이 비면 `cd ""`가 성공해 러너를 부른 디렉토리에서 update-1 코드 블록이 실행된다. 그 위치가 작업 사본이면 `.ai/10_rules/`의 공통 규칙 파일을 덮어쓰거나 지울 수 있다.

## 재검토 이력

없음

<details>
<summary>근거·배경 펼치기</summary>

- **위치**: `ai-workspace/tests/run-tests.sh` 170~172행(`run_update1`), 177·180·183행(`update1_violations`), 227·231·236행(`testing_update1_violations`). 줄 번호는 `efaecd4` 기준이고, 세 함수는 `ed6459c`와 같다.
- **확인 방법**: 저장소 밖 임시 디렉토리에서 실제 명령 대신 `pwd`를 넣고 빈 경로를 넘겨, 호출한 위치가 출력되는 것을 봤다. 러너 전체를 이 조건으로 실행하지는 않았다.
- **위험도 산출**: `classify-risk.sh --impact '스펙·기능 달성 차단' --likelihood '특수 조건·엣지'` → 중간(MEDIUM)
- **비슷한 항목**: [K-0112](K-0112-runners-delete-root-path-when-mktemp-fails.md)는 상위 임시 디렉토리를 만들지 못할 때 최상위 바로 아래의 경로를 지우는 문제다. 러너 첫머리에서 상위 디렉토리만 확인하면 이 항목은 남는다.
- **고칠 때의 방향**: `run_update1`이 받은 경로가 비었거나 디렉토리가 아니면 실행하지 않고 실패를 돌려주게 한다. 두 위반 함수는 하위 디렉토리를 만들지 못하면 위반을 출력하고 끝낸다. 같은 러너의 init 검사(287행)가 이미 이 형태다.

</details>
