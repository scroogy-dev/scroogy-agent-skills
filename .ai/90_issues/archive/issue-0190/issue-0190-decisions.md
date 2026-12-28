<!-- 결정 기록 형식. 칸을 적는 방법은 issue-orchestrate/SKILL.md "결정 기록" 참조 -->

| 번호 | 시점 | 결정 | 주체 | 모델 | effort | 근거 | 바뀐 결정 |
|------|------|------|------|------|--------|------|-----------|
| 1 | 2026-12-28 이슈 시작 | 구현 감사(L2)와 단계별 승인으로 진행하고 계획 감사는 생략하며 감사는 직접 실행한다 | 소유자 | - | - | - | - |
| 2 | 2026-12-28 이슈 시작 | 단계별 모델과 effort는 공통 모델 파일의 기본값을 쓴다 | 소유자 | - | - | - | - |
| 3 | 2026-12-28 요구사항 승인 | 요구사항 R1~R3과 제외 3개를 승인한다 | 소유자 | - | - | - | - |
| 4 | 2026-12-28 요구사항 승인 | AC1~AC6의 판정 수단을 모두 `새 테스트`로 한다 | 소유자 | - | - | - | - |
| 5 | 2026-12-28 요구사항 승인 | 원장 K-0116과 K-0110은 이번 이슈에서 함께 해소하지 않는다 | 소유자 | - | - | - | - |
| 6 | 2026-12-28 순서 2 | spec D7 구현 감사가 끝난 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 7 | 2026-12-28 순서 2 | spec D8 순서 9와 10에 추천할 모델이 없을 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 8 | 2026-12-28 순서 2 | spec D9 순서 9를 맡은 모델의 기록 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 9 | 2026-12-28 순서 2 | spec D10 견주는 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 10 | 2026-12-28 순서 2 | spec D11 견줄 대상 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 11 | 2026-12-28 순서 2 | spec D12 바꾸도록 추천하는 쪽 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 12 | 2026-12-28 순서 2 | spec D13 추천할 후보 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 13 | 2026-12-28 순서 2 | spec D14 승인한 값 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 14 | 2026-12-28 순서 2 | spec D15 견주는 차례 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 15 | 2026-12-28 순서 2 | plan 설계 결정: 지금 있는 문장은 바꾸지 않고 새 항목으로 더하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 16 | 2026-12-28 순서 2 | plan 설계 결정: 새 ADR 없이 ADR 0040에 일부 변경으로 적기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 17 | 2026-12-28 순서 2 | plan Task N: 원장 K-0117의 종결은 PR 번호가 나온 뒤에 하기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 18 | 2026-12-28 계획 확정 | 커밋 93ddc1b의 계획을 spec D7~D15와 함께 확정한다 | 소유자 | - | - | - | - |
| 19 | 2026-12-28 계획 확정 | 구현과 구현 검증 모델은 공통 모델 파일의 기본값(Claude Opus 5.6 high, GPT 6.3 Astra high)을 그대로 쓴다 | 소유자 | - | - | - | - |
| 20 | 2026-12-28 순서 6(Task 0) | spec D16 구현 감사를 생략한 이슈 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 21 | 2026-12-28 순서 6(Task 0) | spec D17 구현으로 돌아가는 길 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 22 | 2026-12-28 순서 6(Task 0) | spec D18 순서 9의 기록을 지시하는 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 23 | 2026-12-28 순서 6(Task 0) | plan 설계 결정: 지금 있는 조항과 만나는 곳 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 24 | 2026-12-28 반복 멈춤 | 구현 감사 1차의 F-1과 F-2를 반영하고, 그 검사(FOUND_BASE, FOUND_DRAFT, FOUND_NAMES, BACK_NAMES)의 기대값 변경을 승인한다 | 소유자 | - | - | - | - |
| 25 | 2026-12-28 반복 멈춤 | 구현 감사 1차의 F-3을 원장으로 넘기지 않고 F-1과 함께 고친다 | 소유자 | - | - | - | - |
| 26 | 2026-12-28 반복 멈춤 | 다음 회차로 가서 고친 뒤 구현 감사를 다시 받는다 | 소유자 | - | - | - | - |
| 27 | 2026-12-28 순서 8 | 구현 감사 1차의 F-4와 F-5를 원장 K-0121, K-0122로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-work `--response`의 `등급별 기본 제시값` | - |
| 28 | 2026-12-28 2회차 계획 | spec D19 베이스 브랜치가 다를 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 29 | 2026-12-28 2회차 계획 | spec D20 드래프트 여부만 다를 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 30 | 2026-12-28 2회차 계획 | spec D21 승인한 값을 알 수 없을 때 묻는 것 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 31 | 2026-12-28 2회차 계획 | spec D22 순서 8을 다시 맡길 때의 벤더 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 32 | 2026-12-28 2회차 계획 | plan 설계 결정: 2회차에 고치는 문장 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 33 | 2026-12-28 반복 멈춤 | 구현 감사 2차의 F-6을 반영하고, 그 검사(BACK_EIGHT와 사본 셋)의 기대값 변경을 승인한다 | 소유자 | - | - | - | - |
| 34 | 2026-12-28 반복 멈춤 | 구현 감사 2차의 F-7과 F-8을 순서 10은 드래프트로만 제출하고 승인한 베이스 브랜치를 전달하는 규칙으로 함께 고친다 | 소유자 | - | - | - | - |
| 35 | 2026-12-28 반복 멈춤 | 변경 전부터 있던 결함 가운데 승인 SHA가 없는 문제는 원장 K-0123으로 올리고, 정식 PR이 순서 10을 끝내지 못하는 문제는 F-7과 함께 사라지므로 올리지 않는다 | 소유자 | - | - | - | - |
| 36 | 2026-12-28 반복 멈춤 | 3회차로 가서 고친 뒤 구현 감사를 다시 받는다 | 소유자 | - | - | - | - |
| 37 | 2026-12-28 3회차 계획 | 제출 승인을 물었을 때 정식으로 내라고 답하면 드래프트 제출의 승인으로 보고 다시 묻지 않는다 | 소유자 | - | - | - | - |
| 38 | 2026-12-28 3회차 계획 | spec D20 드래프트 여부만 다를 때(찾은 PR이 정식인 때로 바꿈) | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | 29 |
| 39 | 2026-12-28 3회차 계획 | spec D22 순서 8을 다시 맡길 때의 벤더(후보가 없을 때와 바꾸지 않겠다고 할 때를 나눔) | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | 31 |
| 40 | 2026-12-28 3회차 계획 | spec D23 순서 10의 PR 유형 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 41 | 2026-12-28 3회차 계획 | spec D24 순서 10의 베이스 브랜치 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 42 | 2026-12-28 3회차 계획 | plan 설계 결정: 답한 뒤의 길을 닫는 방법 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 43 | 2026-12-28 3회차 계획 | plan 설계 결정: 3회차에 고치는 문장 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | 32 |
| 44 | 2026-12-28 순서 8 | 구현 감사 3차의 F-9를 원장 K-0124로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-work `--response`의 `등급별 기본 제시값` | - |
| 45 | 2026-12-28 순서 8 | 완료 확인의 권장 기준 넷을 모두 채워 `마무리`로 정한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `마무리` 결정 | - |
| 46 | 2026-12-28 순서 9 | 이슈 댓글을 등록하지 않고 초안을 남긴다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `질의마다 답하는 쪽` | - |
| 47 | 2026-12-28 순서 9 | 작업공간 임시 파일은 지우지 않고 이 이슈 번호가 든 파일만 archive로 옮긴다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `질의마다 답하는 쪽` | - |
| 48 | 2026-12-28 순서 10 | PR 유형은 드래프트, 베이스 브랜치는 main으로 한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `질의마다 답하는 쪽` | - |
| 49 | 2026-12-28 순서 10 | 모든 AC가 충족이면 파일 목록을 확인한 뒤 push와 드래프트 PR 제출을 승인한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `승인 없이 하는 외부 쓰기` | - |
| 50 | 2026-12-28 순서 10 | git-pr의 문서 동기화 권고는 반영하지 않고 완료 보고서에 올리며, 임시 파일은 보존한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `질의마다 답하는 쪽` | - |
