<!-- 결정 기록 형식. 칸을 적는 방법은 issue-orchestrate/SKILL.md "결정 기록" 참조 -->

| 번호 | 시점 | 결정 | 주체 | 모델 | effort | 근거 | 바뀐 결정 |
|------|------|------|------|------|--------|------|-----------|
| 1 | 2026-12-27 이슈 시작 | 구현 감사(L2)와 단계별 승인으로 진행하고 계획 감사는 생략하며 감사는 직접 실행한다 | 소유자 | - | - | - | - |
| 2 | 2026-12-27 이슈 시작 | 단계별 모델과 effort는 공통 모델 파일의 기본값을 쓴다 | 소유자 | - | - | - | - |
| 3 | 2026-12-27 이슈 시작 | 모델을 쓸 수 있는지는 실제로 짧게 호출해 확인한다 | 소유자 | - | - | - | - |
| 4 | 2026-12-27 이슈 시작 | 추천할 모델은 대안 칸, 공통 모델 파일의 다른 단계에 적힌 모델, 소유자에게 묻기의 순서로 고른다 | 소유자 | - | - | - | - |
| 5 | 2026-12-27 이슈 시작 | 시작한 뒤 모델을 쓸 수 없게 된 경우도 이 이슈에서 다룬다 | 소유자 | - | - | - | - |
| 6 | 2026-12-27 순서 1 | 시작한 뒤의 확인은 워커가 시작하지 못했거나 완료 보고 없이 끝났을 때만 한다 | 소유자 | - | - | - | - |
| 7 | 2026-12-27 요구사항 승인 | 요구사항 R1~R4와 제외 3개를 완료 보고에 적은 해석 8개와 함께 승인한다 | 소유자 | - | - | - | - |
| 8 | 2026-12-27 요구사항 승인 | AC1~AC5와 R4의 AC의 판정 수단을 모두 `새 테스트`로 한다 | 소유자 | - | - | - | - |
| 9 | 2026-12-27 요구사항 승인 | 원장 K-0115와 K-0110은 이번 이슈에서 함께 해소하지 않는다 | 소유자 | - | - | - | - |
| 10 | 2026-12-27 요구사항 승인 | 계획 감사는 시작할 때 정한 대로 생략한다 | 소유자 | - | - | - | - |
| 11 | 2026-12-27 순서 2 | spec D10 호출하는 방법 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 12 | 2026-12-27 순서 2 | spec D11 시간 제한 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 13 | 2026-12-27 순서 2 | spec D12 결과를 가르는 기준 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 14 | 2026-12-27 순서 2 | spec D13 확인하는 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 15 | 2026-12-27 순서 2 | spec D14 고르는 차례 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 16 | 2026-12-27 순서 2 | spec D15 추천한 모델의 effort | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 17 | 2026-12-27 순서 2 | spec D16 `확인 필요`인 단계 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 18 | 2026-12-27 순서 2 | spec D17 이미 있는 대안 추천 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 19 | 2026-12-27 순서 2 | spec D18 추천할 모델이 없을 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 20 | 2026-12-27 순서 2 | spec D19 작성 단계에 고를 모델이 없을 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 21 | 2026-12-27 순서 2 | spec D20 구현 감사가 없는 방식의 구현 검증 모델 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 22 | 2026-12-27 순서 2 | spec D21 확인 결과마다의 처리 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 23 | 2026-12-27 순서 2 | spec D22 시작한 뒤의 추천 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 24 | 2026-12-27 순서 2 | plan 설계 결정: 새 ADR 없이 ADR 0040에 일부 변경으로 적기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | 재량 | - |
| 25 | 2026-12-27 계획 확정 | 커밋 16e912b의 계획을 spec D10~D22와 함께 확정한다 | 소유자 | - | - | - | - |
| 26 | 2026-12-27 계획 확정 | GitHub 이슈 본문의 완료의 정의에 AC6 한 줄을 더한다 | 소유자 | - | - | - | - |
| 27 | 2026-12-27 계획 확정 | 구현과 구현 검증 모델은 공통 모델 파일의 기본값(Claude Opus 5.6 high, GPT 6.3 Astra high)을 그대로 쓴다 | 소유자 | - | - | - | - |
| 28 | 2026-12-27 순서 6(Task 0) | 예외나 이번 이슈에서 고른 모델을 쓸 수 없으면 공통 모델 파일의 같은 단계 기본 모델을 가장 먼저 추천 후보로 본다 | 소유자 | - | - | - | - |
| 29 | 2026-12-27 순서 6(Task 0) | 완료 보고서의 중요 변경을 쓰는 모델은 감사가 끝난 뒤면 구현 모델과 벤더가 겹쳐도 추천한다 | 소유자 | - | - | - | - |
| 30 | 2026-12-27 순서 6(Task 2) | spec D25 추천의 빈틈 둘 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 31 | 2026-12-27 순서 6(Task 3) | spec D26 시작한 뒤의 추천에서 분명히 한 것 둘 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 32 | 2026-12-27 반복 멈춤(2회차 앞) | 다음 회차로 가서 고치고 구현 감사를 다시 받는다 | 소유자 | - | - | - | - |
| 33 | 2026-12-27 반복 멈춤(2회차 앞) | 최종 감사 1차의 F-1과 F-2를 반영한다 | 소유자 | - | - | - | - |
| 34 | 2026-12-27 반복 멈춤(2회차 앞) | 최종 감사 1차의 F-3은 낮음이지만 F-1과 함께 반영한다 | 소유자 | - | - | - | - |
| 35 | 2026-12-27 순서 8 | 최종 감사 1차의 F-4는 원장으로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`, issue-work `--response`의 등급별 기본 제시값 | - |
| 36 | 2026-12-27 순서 8 | 원장 K-0115는 계속 수용하고 재검토 이력만 적는다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `답하는 방법`(결정 9를 따름) | - |
| 37 | 2026-12-27 2회차의 계획 | spec D27 정해진 모델의 벤더가 겹칠 때 가운데 (소유자 결정)이 붙지 않은 세부 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 38 | 2026-12-27 2회차의 계획 | spec D28 `확인 필요`인 후보만 남았을 때 가운데 (소유자 결정)이 붙지 않은 세부 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 39 | 2026-12-27 2회차의 계획 | spec D29 순서 10과 11을 다시 띄울 때 가운데 (소유자 결정)이 붙지 않은 세부 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 40 | 2026-12-27 순서 8(2회차) | 최종 감사 2차의 F-5는 원장으로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`, issue-work `--response`의 등급별 기본 제시값 | - |
| 41 | 2026-12-27 순서 8(2회차) | 최종 감사 2차의 F-6은 K-0115를 계속 수용하고 재검토 조건을 구체화한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`, issue-work `--response`의 등급별 기본 제시값(결정 9를 따름) | - |
| 42 | 2026-12-27 순서 8(2회차) | 권장 기준 넷을 모두 채우면 완료 확인을 `마무리`로 정한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `마무리` 결정 | - |
| 43 | 2026-12-27 순서 8(2회차) | 배포 후 확인 후보 1건(재설치 뒤 단계별 모델의 상태 표시)을 이슈 본문 `배포 후 확인`에 더한다 | 소유자 | - | - | - | - |
| 44 | 2026-12-27 순서 9 | 이슈 댓글은 등록하지 않고 초안을 남긴다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `질의마다 답하는 쪽` | - |
| 45 | 2026-12-27 순서 9 | 임시 작업 폴더의 파일은 지우지 않고 이 이슈 번호가 든 파일만 archive로 옮긴다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `질의마다 답하는 쪽` | - |
| 46 | 2026-12-27 순서 10 | PR 유형은 드래프트로 한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `질의마다 답하는 쪽` | - |
| 47 | 2026-12-27 순서 10 | 모든 AC가 충족이면 커밋의 파일 목록을 확인한 뒤 작업 브랜치 push와 드래프트 PR 제출을 승인한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `질의마다 답하는 쪽`, `승인 없이 하는 외부 쓰기` | - |
| 48 | 2026-12-27 순서 10 | 문서 동기화 점검의 권고는 반영하지 않고 완료 보고서에 올린다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `질의마다 답하는 쪽` | - |
| 49 | 2026-12-27 순서 10 | PR을 만들며 생긴 임시 파일은 지우지 않고 보존한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | - | issue-orchestrate `대리 답변`의 `질의마다 답하는 쪽` | - |
