# K-0114: 완료 보고서의 변경 통계가 무시 설정이 있는 서브모듈의 커밋 변경을 세지 않는다

- **유형**: known issue
- **등재일**: 2026-12-26
- **출처**: 이슈 #182 / audit 발견 F-11 (최종 감사 3차, GPT 6.3 Astra)
- **위험도**: 낮음(LOW)
- **수용 사유**: 서브모듈에 `ignore = all`을 둔 저장소에서만 드러나고, 완료 보고서의 파일 수와 줄 수가 작게 나올 뿐이다. push 전 확인은 `--ignore-submodules=dirty`를 써서 이 변경을 본다. 소유자가 고치지 않고 등재하기로 정했다.
- **재검토 조건**: `issue-orchestrate`의 `변경 통계` 명령이나 완료 보고서 템플릿의 같은 줄을 고칠 때, 또는 서브모듈을 쓰는 저장소의 bot에 이 스킬을 적용할 때
- **상태**: 수용

## 내용

`완료 보고서`의 변경 통계는 `git diff --shortstat '<베이스>...HEAD' -- . ':(exclude).ai'`로 센다. `.gitmodules`에 `ignore = all`이 있으면 서브모듈의 커밋 포인터가 바뀌어도 출력에서 빠진다. 서브모듈 버전만 올린 PR은 명령이 성공하고도 통계가 한 줄도 나오지 않는다.

## 재검토 이력

없음

<details>
<summary>근거·배경 펼치기</summary>

- **재현(감사 3차)**: 임시 저장소에서 `ignore = all`인 서브모듈의 커밋만 바꿨다. Git 2.98.0과 Apple Git 2.50.1 모두 종료 코드 0에 출력이 비었고, `--ignore-submodules=dirty`를 넣으면 `1 file changed`가 나왔다.
- **위험도 산출**: 영향 `기능 저하`, 발생확률 `특수 조건·엣지`.
- **고칠 자리**: `issue-orchestrate/SKILL.md` `변경 통계`, `templates/completion-report-template.md`의 `변경 통계` 주석, 러너의 명령 기대값과 실행 검사. 셋을 함께 고친다. 커밋한 테스트의 기대값이 바뀌므로 변경 통제의 완화로 승인받는다.

</details>
