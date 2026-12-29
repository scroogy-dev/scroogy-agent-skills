<!-- 결정 기록 형식. 칸을 적는 방법은 issue-orchestrate/SKILL.md "결정 기록" 참조 -->

| 번호 | 시점 | 결정 | 주체 | 모델 | effort | 근거 | 바뀐 결정 |
|------|------|------|------|------|--------|------|-----------|
| 1 | 2026-12-29 이슈 시작 | 구현 감사(L2)와 단계별 승인으로 진행하고 계획 감사는 생략하며, 구현 감사는 직접 실행한다 | 소유자 | - | - | - | - |
| 2 | 2026-12-29 이슈 시작 | 단계별 모델과 effort는 공통 모델 파일의 기본값을 쓴다 | 소유자 | - | - | - | - |
| 3 | 2026-12-29 순서 1 | 도구별 결정 목록을 삭제하고, 이 파일만 읽는 대조 스크립트, 도구 이름 목록 사본, 러너의 일치 검사도 지운다 | 소유자 | - | - | - | - |
| 4 | 2026-12-29 순서 1 | 사용자가 설명을 고친 `ide-tools.md` 행도 update가 그대로 지우고, 지운 행의 원문을 완료 보고에 적는다 | 소유자 | - | - | - | - |
| 5 | 2026-12-29 순서 1 | 로컬 서버 절의 `Run Configuration 이름`을 템플릿에서 지우고 `IDE 미연결 시 실행 명령`을 `실행 명령`으로 바꾸며, 이미 배포된 파일은 고치지 않는다 | 소유자 | - | - | - | - |
| 6 | 2026-12-29 순서 1 | 제거 결정과 재도입 조건은 새 ADR에 적고, ADR 0029에서 계속 유효한 `testing-principles.md` 행 복구 결정은 ADR 0023으로 옮긴다 | 소유자 | - | - | - | - |
| 7 | 2026-12-29 순서 1 | 원장 8건은 드래프트 PR을 만든 직후 같은 브랜치에서 종결하고 AC7은 그때 확인한다 | 소유자 | - | - | - | - |
| 8 | 2026-12-29 순서 1 | update는 고른 프로파일과 관계없이 규칙 파일과 안내도 행을 지우고, 이 저장소의 사본도 이번 PR에서 정리한다 | 소유자 | - | - | - | - |
| 9 | 2026-12-29 요구사항 승인 | 요구사항 R1~R4와 제외 3개를 승인하고, 이슈 본문에 근거가 없는 R5를 확정한다 | 소유자 | - | - | - | - |
| 10 | 2026-12-29 요구사항 승인 | 판정 수단은 AC1, AC4, AC5와 R5에 더할 AC를 `새 테스트`로, AC2, AC3, AC6~AC9를 `기존 판정`으로 한다 | 소유자 | - | - | - | - |
| 11 | 2026-12-29 요구사항 승인 | 규칙 제거에 필요한 범위에서 기존 테스트와 기대 파일을 지우거나 기대값을 바꾸는 것을 승인한다 | 소유자 | - | - | - | - |
| 12 | 2026-12-29 요구사항 승인 | 원장 K-0017과 K-0112는 이번 이슈에서 함께 해소하지 않는다 | 소유자 | - | - | - | - |
| 13 | 2026-12-29 순서 1 | spec 요구사항: 포함의 묶음 이름 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 14 | 2026-12-29 순서 2 | spec D11 지우는 행의 범위 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 15 | 2026-12-29 순서 2 | spec D12 지울 수 없거나 지울 것이 없을 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 16 | 2026-12-29 순서 2 | plan 설계 결정: 행 삭제를 `sync-owned.sh`의 새 모드 `--drop-rule`에 두기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 17 | 2026-12-29 순서 2 | plan 설계 결정: 규칙 파일은 update-1에서 프로파일 분기 밖의 `rm -f`로 지우기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 18 | 2026-12-29 순서 2 | plan 설계 결정: 행 삭제를 update-4의 멱등 보강 검사보다 먼저 하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 19 | 2026-12-29 순서 2 | plan 설계 결정: 완료 보고에 헬퍼의 `삭제:` 행을 그대로 옮기기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 20 | 2026-12-29 순서 2 | plan 설계 결정: 되돌리기 어려운 변경을 git-pr 신호 4, `추가 조치 필요`로 판단하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 21 | 2026-12-29 순서 2 | plan 테스트 계획: AC7을 종결하고 확인하는 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 22 | 2026-12-29 순서 2 | plan 지우거나 바꾸는 기존 검사 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 23 | 2026-12-29 계획 확정 | 계획을 확정하고, 구현은 Claude Opus 5.6 high, 구현 검증은 GPT 6.3 Astra high를 그대로 쓴다 | 소유자 | - | - | - | - |
| 24 | 2026-12-29 계획 확정 | 기존 검사 33건의 삭제와 기대값 변경, plan의 `되돌리기 어려운 변경의 판단`을 승인한다 | 소유자 | - | - | - | - |
| 25 | 2026-12-29 계획 확정 | GitHub 이슈 본문에 AC10 한 줄을 더한다 | 소유자 | - | - | - | - |
| 26 | 2026-12-29 계획 확정 | AC7만 남고 나머지가 모두 통과하면 다시 묻지 않고 마무리, 작업 브랜치 push, 드래프트 PR 제출, 원장 8건의 종결과 push, PR 본문의 AC7 상태 수정까지 진행한다. 정식 PR 전환과 병합은 포함하지 않는다 | 소유자 | - | - | - | - |
| 27 | 2026-12-29 순서 6 Task 0 | plan Task 3: 대상 문서에 ADR 0028의 일부 변경을 더하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | ADR index의 `수명 주기` | - |
| 28 | 2026-12-29 반복 멈춤 | 구현 감사 1차의 발견 F-1, F-2, F-3, F-5를 고치고 회차 2로 가서 구현 감사를 전체로 다시 받는다 | 소유자 | - | - | - | - |
| 29 | 2026-12-29 반복 멈춤 | F-4는 안내도 행을 지우는 동작을 두고 AC5를 파일과 행이 모두 없는 저장소로 좁힌다. GitHub 이슈 본문의 AC5 한 줄도 같은 문장으로 고친다 | 소유자 | - | - | - | - |
| 30 | 2026-12-29 반복 멈춤 | F-6은 이번에 더한 `ret_fresh`만 고친다. K-0112 전체는 12행대로 함께 해소하지 않는다 | 소유자 | - | - | - | - |
| 31 | 2026-12-29 반복 멈춤 | 변경 전부터 있던 결함 2건을 원장에 올린다(K-0125, K-0126) | 소유자 | - | - | - | - |
| 32 | 2026-12-29 회차 2 계획 | spec D11 규칙 표의 조건 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | - |
| 33 | 2026-12-29 회차 2 계획 | spec D12 규칙 표가 아닌 첫 표 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | - |
| 34 | 2026-12-29 회차 2 계획 | spec D12 확인하지 못한 때와 규칙 파일을 지우지 못한 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | - |
| 35 | 2026-12-29 회차 2 계획 | plan `실패를 확인하는 방법`: 쓰기 직전 확인을 바이트 수로 하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 36 | 2026-12-29 회차 2 계획 | plan `실패를 확인하는 방법`: `.ai` 검색 권한과 끝 줄바꿈 조회를 대상에 더하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 37 | 2026-12-29 회차 2 계획 | plan `실패를 확인하는 방법`: 출력에 실패하면 되돌린 뒤 `실패:` 행을 표준 오류로 내기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 38 | 2026-12-29 회차 2 계획 | plan `실패를 확인하는 방법`: 규칙 파일 삭제를 `rm -f` 다음 줄의 종료 코드로 판정하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 39 | 2026-12-29 회차 2 계획 | plan 설계 결정: 헤더 상수를 `sync-owned.sh`에 사본으로 두고 러너가 견주기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 40 | 2026-12-29 회차 2 계획 | plan Task 4: 외부 명령을 하나씩 모두 실패시키는 검사 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 41 | 2026-12-29 회차 2 계획 | plan Task 4: `ret_fresh`의 검사와 수정을 한 커밋으로 만들기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 42 | 2026-12-29 회차 2 계획 | plan Task 4: 대상 파일에 ADR index를 더하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 43 | 2026-12-29 회차 2 계획 | plan Task 5: `행만 남은 저장소`를 처음부터 통과하는 검사로 두고 격추로 확인하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 44 | 2026-12-29 순서 6 Task 4 | plan `실패를 확인하는 방법`: 앞 검색의 결과를 임시 파일에 두기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 45 | 2026-12-29 순서 6 Task 5 | plan `발견마다 다시 생기는 것을 막는 검사`: F-5에 없는 파일을 실패로 처리하는 격추를 더하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 46 | 2026-12-29 반복 멈춤 | 구현 감사 2차의 발견 F-7~F-10은 정리 기능을 단순하게 바꿔 고친다. 배포한 모양의 표에서만 행을 지우고, 다른 모양이면 바꾸지 않은 채 직접 지울 행을 알린다. 회차 3으로 가서 구현 감사를 전체로 다시 받는다 | 소유자 | - | - | - | - |
| 47 | 2026-12-29 반복 멈춤 | AC4를 배포한 모양의 표일 때 행을 지우는 것으로 좁힌다. GitHub 이슈 본문의 AC4 한 줄도 같은 문장으로 고친다 | 소유자 | - | - | - | - |
| 48 | 2026-12-29 반복 멈춤 | 정리 기능을 단순하게 바꾸면서 커밋한 검사 24건을 바꾸는 것을 승인한다. 그 가운데 11건은 없어지는 코드를 보는 격추라 지운다 | 소유자 | - | - | - | - |
| 49 | 2026-12-29 반복 멈춤 | F-12는 고치고, F-11은 고치지 않고 K-0112에 더한다 | 소유자 | - | - | - | - |
| 50 | 2026-12-29 반복 멈춤 | `sync-owned.sh`의 기존 모드에 있던 한계를 고치지 않고 원장에 올린다(K-0127) | 소유자 | - | - | - | - |
| 51 | 2026-12-29 회차 3 계획 | 배포한 모양이 아니어서 지우지 않고 알릴 때는 `알림:` 행과 종료 코드 0으로 끝내고 완료 보고에 적는다. AC4와 AC5의 문장은 그대로 둔다 | 소유자 | - | - | - | - |
| 52 | 2026-12-29 회차 3 계획 | `명령 실패` 검사에서 실패시킬 명령을 `cat`, `cmp`, `cp`, `mktemp`, `rm` 다섯 개로 줄인다 | 소유자 | - | - | - | - |
| 53 | 2026-12-29 회차 3 계획 | spec D11 배포한 모양의 세 조건 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | 14, 32 |
| 54 | 2026-12-29 회차 3 계획 | spec D11 경로가 든 표 행 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 55 | 2026-12-29 회차 3 계획 | spec D12 보장하는 실패와 보장하지 않는 것 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | 15, 33, 34 |
| 56 | 2026-12-29 회차 3 계획 | spec D12 보장하지 않는 틈의 범위 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 57 | 2026-12-29 회차 3 계획 | spec D13 배포한 모양이면이라는 조건 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | - |
| 58 | 2026-12-29 회차 3 계획 | plan 설계 결정: 구간을 나누지 않고 사본 하나를 한 번 읽어 결과를 만들기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 59 | 2026-12-29 회차 3 계획 | plan 설계 결정: 헤더 상수를 안내도 템플릿과 견주기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | 39 |
| 60 | 2026-12-29 회차 3 계획 | plan `실패를 확인하는 방법`: `write_file`을 거치지 않고 비교 바로 다음에 쓰기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 61 | 2026-12-29 회차 3 계획 | plan `실패를 확인하는 방법`: 읽은 내용을 다시 쓴 파일과 안내도를 비교하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | 35 |
| 62 | 2026-12-29 회차 3 계획 | plan `실패를 확인하는 방법`: 출력에 실패하면 안내도가 방금 쓴 결과와 같을 때만 되돌리기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | 37 |
| 63 | 2026-12-29 회차 3 계획 | plan `실패를 확인하는 방법`: 조회 명령을 없애 끝 줄바꿈 조회와 앞 검색의 임시 파일을 두지 않기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | 36, 44 |
| 64 | 2026-12-29 회차 3 계획 | plan Task 6: 결과 만들기 실패 입력, `알림:` 보고 확인, 격추 5건을 더하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 65 | 2026-12-29 회차 3 계획 | plan Task 6: `처리 중 편집`을 시간 대신 명령 대역으로 만들기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 66 | 2026-12-29 회차 3 계획 | plan Task 7: 검사와 수정을 한 커밋으로 만들기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 67 | 2026-12-29 순서 6 Task 6 | 안내도의 한 줄에서 NUL 바이트 뒤에 나오는 경로는 보장하지 않는 것으로 spec D12에 적고 코드는 고치지 않는다 | 소유자 | - | - | - | - |
| 68 | 2026-12-29 반복 멈춤 | 구현 감사 3차의 발견 F-13~F-17은 안내도의 행을 지우는 스크립트를 없애 고친다. 명령 한 줄이 경로가 든 줄을 찾고, update를 실행하는 AI가 규칙 표의 행을 지운 뒤 원문과 남은 줄을 보고한다. 회차 4로 가서 구현 감사를 전체로 다시 받는다 | 소유자 | - | - | - | 46, 51, 52, 67 |
| 69 | 2026-12-29 반복 멈춤 | AC4를 배포한 모양이라는 조건이 없던 문장으로 되돌리고, GitHub 이슈 본문의 AC4 한 줄도 같은 문장으로 고친다 | 소유자 | - | - | - | 47 |
| 70 | 2026-12-29 반복 멈춤 | 행을 지우는 스크립트를 보던 커밋한 검사 29건의 삭제와 4건의 수정을 승인한다 | 소유자 | - | - | - | - |
| 71 | 2026-12-29 반복 멈춤 | 행을 지운 결과는 자동 테스트 대신 구현 감사 모델이 예시 안내도 4개로 절차를 실행해 판정한다 | 소유자 | - | - | - | 10 |
| 72 | 2026-12-29 회차 4 계획 | spec D11 지우는 행의 범위와 정한 경계 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | 53, 54 |
| 73 | 2026-12-29 회차 4 계획 | spec D12 지우는 방법, 실패, 보장하지 않는 것 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | 55, 56 |
| 74 | 2026-12-29 회차 4 계획 | spec D13 배포한 모양이면이라는 조건을 빼기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 `변경 통제` | 57 |
| 75 | 2026-12-29 회차 4 계획 | plan 설계 결정: 경로가 든 줄을 `grep` 한 줄로 찾기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | 16, 58, 59 |
| 76 | 2026-12-29 회차 4 계획 | plan 설계 결정: 완료 보고의 남은 줄은 update-4를 마친 뒤 다시 찾기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | 19 |
| 77 | 2026-12-29 회차 4 계획 | plan `실패를 확인하는 방법`: 확인할 실패를 셋으로 줄이기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | 60, 61, 62, 63 |
| 78 | 2026-12-29 회차 4 계획 | plan `지우거나 바꾸는 기존 검사`: 회차 3 목록은 이름만 남기기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 79 | 2026-12-29 회차 4 계획 | plan `테스트로 못 보는 항목`: 모의 실행을 감사의 맨 앞에 하고 예시마다의 정답은 fixture `README.md`에만 두기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 80 | 2026-12-29 회차 4 계획 | plan Task 8: 절차의 두 문장 다듬기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 81 | 2026-12-29 회차 4 계획 | plan Task 8: fixture `README.md`의 실행 방법 바꾸기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 82 | 2026-12-29 회차 4 계획 | plan Task 9: 없어진 동작을 적은 문장을 검색 명령 두 개로 찾기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 83 | 2026-12-29 반복 멈춤 | 구현 감사 4차의 발견을 원장에 남기고 마무리한다. F-18은 K-0128, F-19는 K-0129로 올리고, F-20은 K-0112에서 계속 수용하며 재검토 조건을 쓰는 경로가 바뀔 때로 좁힌다 | 소유자 | - | - | - | - |
| 84 | 2026-12-29 반복 멈춤 | 발견 세 건을 원장에 남긴 채로 마무리, 작업 브랜치 push, 드래프트 PR 제출, PR 직후 원장 8건 종결과 K-0112 갱신의 커밋과 push, PR 본문의 AC7 상태 수정까지 진행한다. 정식 PR 전환, 병합, 이슈 댓글은 포함하지 않는다 | 소유자 | - | - | - | 26 |
| 85 | 2026-12-29 순서 9 | 이슈 댓글을 등록하지 않고 초안만 남긴다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변` | - |
| 86 | 2026-12-29 순서 9 | 99_workspace의 파일을 지우지 않고 이 이슈 번호가 든 파일만 archive로 옮긴다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변` | - |
| 87 | 2026-12-29 순서 9 | 보류 항목인 JetBrains IDE CLI용 규칙 작성을 원장에 올리지 않고 완료 보고서에 올린다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변` | - |
| 88 | 2026-12-29 순서 9 | 앞선 이슈의 관례대로 구현 감사 리포트 네 회차와 댓글 초안을 커밋하고, 나머지 작업 파일은 커밋하지 않는다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | 재량 | - |
| 89 | 2026-12-29 순서 10 | PR 유형은 드래프트로 하고, 제출은 84행의 승인으로 진행한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변` | - |
| 90 | 2026-12-29 순서 10 | git-pr 문서 동기화 점검에서 새로 나온 권고는 반영하지 않고 완료 보고서에 올린다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변` | - |
| 91 | 2026-12-29 순서 10 | PR 메시지의 임시 파일은 지우지 않는다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변` | - |
