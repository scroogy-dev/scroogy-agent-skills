<!-- 결정 기록 형식. 칸을 적는 방법은 issue-orchestrate/SKILL.md "결정 기록" 참조 -->

| 번호 | 시점 | 결정 | 주체 | 모델 | effort | 근거 | 바뀐 결정 |
|------|------|------|------|------|--------|------|-----------|
| 1 | 2026-12-28 이슈 시작 | 계획·구현 감사(L3)와 단계별 승인으로 진행하고 두 감사는 직접 실행한다 | 소유자 | - | - | - | - |
| 2 | 2026-12-28 이슈 시작 | 계획 모델의 effort만 이번 이슈에서 xhigh로 올리고, 나머지 단계별 모델과 effort는 공통 모델 파일의 기본값을 쓴다 | 소유자 | - | - | - | - |
| 3 | 2026-12-28 순서 1 | 팀원의 승인이 필요한 저장소인지는 bot의 `SOUL.md`와 GitHub이 PR에 알려 주는 값을 함께 보고, 둘 다로 알 수 없으면 소유자에게 묻는다 | 소유자 | - | - | - | - |
| 4 | 2026-12-28 순서 1 | 정식 PR 전환은 리뷰를 받기 전에 완료 보고와 함께 묻고, 소유자가 그 건을 승인하면 bot이 한다 | 소유자 | - | - | - | - |
| 5 | 2026-12-28 순서 1 | 리뷰는 PR 감시와 기한으로 확인하고 소유자가 알려 줄 때도 확인하며, 감시를 걸 수 없으면 알리고 소유자가 알려 줄 때만 확인한다 | 소유자 | - | - | - | - |
| 6 | 2026-12-28 순서 1 | 요청된 Copilot 리뷰가 끝나지 않았으면 머지를 요청하지 않고, 요청된 적이 없으면 없다고 적고 요청하며, 고친 커밋의 재리뷰는 요구하지 않는다 | 소유자 | - | - | - | - |
| 7 | 2026-12-28 순서 1 | 테스트 통과는 최신 구현에서 워커가 실행한 전체 테스트의 통과와, 상태 체크가 있으면 그 모두의 통과로 본다 | 소유자 | - | - | - | - |
| 8 | 2026-12-28 요구사항 승인 | 요구사항 R1~R4와 제외 4개를 승인하고, 이슈 본문에 근거가 없는 R5~R8을 확정한다 | 소유자 | - | - | - | - |
| 9 | 2026-12-28 요구사항 승인 | AC1~AC6과 R5~R8에 더할 AC의 판정 수단을 모두 `새 테스트`로 한다 | 소유자 | - | - | - | - |
| 10 | 2026-12-28 요구사항 승인 | 원장 K-0109, K-0110, K-0113, K-0124는 이번 이슈에서 함께 해소하지 않는다 | 소유자 | - | - | - | - |
| 11 | 2026-12-28 요구사항 승인 | 계획 검증 모델은 공통 모델 파일의 기본값(Gemini Neon high)을 그대로 쓴다 | 소유자 | - | - | - | - |
| 12 | 2026-12-28 순서 2 | spec AC7~AC11 이슈 본문의 AC가 대응하지 않는 R5~R8의 AC 문장 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | issue-work `새 이슈 시작 시`의 `AC 없는 R` | - |
| 13 | 2026-12-28 순서 2 | spec D14 정식으로 내라는 말 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 14 | 2026-12-28 순서 2 | spec D15 바꾸지 않겠다고 할 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 15 | 2026-12-28 순서 2 | spec D16 감시를 거는 때와 끝내는 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 16 | 2026-12-28 순서 2 | spec D17 감시의 기한 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 17 | 2026-12-28 순서 2 | spec D18 PR 뒤의 워커 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 18 | 2026-12-28 순서 2 | spec D19 고친 커밋의 push | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 19 | 2026-12-28 순서 2 | spec D20 전체 테스트의 뜻 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 20 | 2026-12-28 순서 2 | spec D21 다시 받는 구현 감사의 범위 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 21 | 2026-12-28 순서 2 | spec D22 PR 뒤에 정한 것의 기록 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 22 | 2026-12-28 순서 2 | spec D23 정식 PR도 조건에 넣기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 23 | 2026-12-28 순서 2 | spec D24 GitHub이 알려 주는 값의 뜻 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 24 | 2026-12-28 순서 2 | spec D25 승인으로 세는 것 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 25 | 2026-12-28 순서 2 | spec D26 확인하지 못한 조건 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 26 | 2026-12-28 순서 2 | spec D27 Copilot 리뷰의 상태 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 27 | 2026-12-28 순서 2 | spec D28 머지로 보는 것 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 28 | 2026-12-28 순서 2 | plan 설계 결정: 새 절 `PR 뒤의 조율`로 모으고 순서표에 순서를 더하지 않기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 29 | 2026-12-28 순서 2 | plan 설계 결정: `Copilot 리뷰` 문구만 이름 금지의 예외로 두기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 30 | 2026-12-28 순서 2 | plan 설계 결정: 새 ADR 없이 ADR 0040에 일부 변경으로 적고 관련 ADR과 정책은 Task 6에서 고치기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 31 | 2026-12-28 순서 2 | plan 설계 결정: git-pr-feedback은 필수 skill로, orca-cli는 권장 skill로 두기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 32 | 2026-12-28 순서 2 | plan Task N: 원장 K-0110과 K-0113은 해소하지 않고 재검토 이력만 적기 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | 재량 | - |
| 33 | 2026-12-28 순서 4 | 계획 감사 1차의 F-1(높음)을 계획에 반영한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `--response`의 `등급별 기본 제시값` | - |
| 34 | 2026-12-28 순서 4 | 계획 감사 1차의 F-2, F-3, F-4(중간, 스펙 결속 없음)를 원장으로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `--response`의 `등급별 기본 제시값` | - |
| 35 | 2026-12-28 순서 4 | 계획 감사 1차의 F-5(낮음)를 원장으로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `--response`의 `등급별 기본 제시값` | - |
| 36 | 2026-12-28 순서 4 | spec D29 고친 뒤 테스트가 실패했을 때 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 37 | 2026-12-28 순서 4 | spec D30 답을 기다리는 동안 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 38 | 2026-12-28 계획 확정 | 계획 감사 1차의 F-2, F-3, F-4를 원장으로 넘기지 않고 계획에 반영한다 | 소유자 | - | - | - | 34 |
| 39 | 2026-12-28 계획 확정 | 계획 감사 1차의 F-5를 원장으로 넘기지 않고 계획에 반영한다 | 소유자 | - | - | - | 35 |
| 40 | 2026-12-28 계획 확정 | 네 건을 반영한 뒤 계획 감사를 한 번 더 받는다 | 소유자 | - | - | - | - |
| 41 | 2026-12-28 계획 확정 뒤의 반영 | spec D31 PR 코멘트가 아닌 것의 수정 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 42 | 2026-12-28 계획 확정 뒤의 반영 | spec D32 고칠 파일 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 43 | 2026-12-28 계획 확정 뒤의 반영 | spec D33 리뷰 조치의 벤더 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | xhigh | issue-work `작업 진행 중`의 변경 통제(구체화) | - |
| 44 | 2026-12-28 순서 4(2차) | 계획 감사 2차의 F-6(중간, 스펙 결속 없음)을 원장으로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `--response`의 `등급별 기본 제시값` | - |
| 45 | 2026-12-28 순서 4(2차) | 계획 감사 2차의 F-7(낮음)을 원장으로 이관한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `--response`의 `등급별 기본 제시값` | - |
| 46 | 2026-12-28 순서 4(2차) | 계획 감사 2차의 F-8(정보)을 보류한다 | AI | Anthropic, Claude Opus 5.6 (claude-opus-5-6) | high | issue-work `--response`의 `등급별 기본 제시값` | - |
| 47 | 2026-12-29 계획 확정(2차) | 계획 감사 2차의 F-6을 원장으로 넘기지 않고 계획에 반영한다 | 소유자 | - | - | - | 44 |
| 48 | 2026-12-29 계획 확정(2차) | 계획 감사 2차의 F-7을 원장으로 넘기지 않고 계획에 반영한다 | 소유자 | - | - | - | 45 |
| 49 | 2026-12-29 계획 확정(2차) | 계획 감사 2차의 F-8을 보류하지 않고 계획에 반영한다 | 소유자 | - | - | - | 46 |
| 50 | 2026-12-29 계획 확정(2차) | 세 건을 초안대로 반영한 커밋을 재감사 없이 확정한다. 반영한 결과가 초안과 다르면 멈추고 다시 묻는다 | 소유자 | - | - | - | - |
| 51 | 2026-12-29 계획 확정(2차) | 기존 검사의 기대값 변경 아홉 가지(E6을 뺀 E1~E10), plan의 `되돌리기 어려운 변경`, `SOUL.md` 템플릿과 필수 스킬의 구조 변경을 승인한다 | 소유자 | - | - | - | - |
| 52 | 2026-12-29 계획 확정(2차) | GitHub 이슈 본문에 AC7~AC11 다섯 줄을 더한다 | 소유자 | - | - | - | - |
| 53 | 2026-12-29 계획 확정(2차) | 구현은 Claude Opus 5.6 high, 구현 검증은 GPT 6.3 Astra high를 그대로 쓴다 | 소유자 | - | - | - | - |
| 54 | 2026-12-29 순서 6 Task 0 | 승인받은 push가 실패하면 고친 것을 로컬 브랜치에 남기고 더 고칠지 그만 고칠지 묻는다 | 소유자 | - | - | - | - |
| 55 | 2026-12-29 순서 6 Task 0 | 리뷰 조치 워커가 답을 받지 못하고 끝나면 고친 것을 로컬 브랜치에 남기고, 답을 받은 뒤 새 워커가 이어서 고친다 | 소유자 | - | - | - | - |
| 56 | 2026-12-29 순서 6 Task 0 | 머지를 요청한 뒤 다시 기다릴 것이 생기면 PR 감시를 다시 건다 | 소유자 | - | - | - | - |
| 57 | 2026-12-29 순서 6 Task 0 | 감시를 걸 수 없으면 리뷰뿐 아니라 기다리는 조건이 바뀐 것도 소유자에게 알려 달라고 한다 | 소유자 | - | - | - | - |
| 58 | 2026-12-29 순서 6 Task 0 | 팀원의 승인이 필요한지에 대한 답은 `SOUL.md`에 적지 않더라도 그 PR에서 계속 쓰고 다시 묻지 않는다 | 소유자 | - | - | - | - |
| 59 | 2026-12-29 순서 6 Task 0 | 54~58을 초안대로 반영한 커밋을 재감사 없이 확정한다 | 소유자 | - | - | - | - |
