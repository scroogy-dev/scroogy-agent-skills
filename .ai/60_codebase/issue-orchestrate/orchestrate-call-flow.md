---
last_synced: 2026-12-31
source_hash: f655b65
status: current
---

# issue-orchestrate 조율 호출 흐름

## What

Orca bot이 이슈 하나를 시작 선택부터 드래프트 PR과 완료 보고까지 워커에게 나누어 맡긴다. 완료 보고 뒤에는 리뷰 확인과 조치, 머지 조건 확인을 조율하고 소유자에게 머지를 요청한다. bot은 워커를 띄우고 답하고 보고하며, 문서와 코드는 워커가 issue-work·issue-audit·git-pr·git-pr-feedback으로 쓴다. 헬퍼 스크립트는 없다. bot이 직접 쓰는 파일은 공통 모델 파일, 결정 기록, 완료 보고서, bot의 `SOUL.md`다. `SOUL.md`의 `팀원의 승인` 칸은 소유자가 적으라고 할 때만 적고, `단계별 모델 예외`는 소유자가 기본값을 바꾸라고 할 때만 고친다.

## How

```
issue-orchestrate/SKILL.md (조율하는 bot만 사용)
├── 이슈 시작 (고정 멈춤)
│   ├── ~/.config/issue-orchestrate/models.md   # 이슈마다 다시 읽음. 없거나 필요한 값이 비면 소유자에게 묻고 저장(templates/models.md)
│   ├── bot의 SOUL.md `단계별 모델 예외`          # 공통 모델 파일보다 우선, 칸마다 따로
│   ├── 쓸 수 있는지 확인                         # 네 단계의 모델을 빈 임시 디렉토리에서 짧게 호출. 모델마다 2분, 상태는 쓸 수 있음·쓸 수 없음·`확인 필요`
│   ├── 쓸 수 없는 모델의 추천                    # 쓸 수 없거나 감사 벤더가 겹치는 단계에 추천. 추천할 모델이 없으면 대안 셋을 안내. 순서 9와 10은 구현 검증 모델과 벤더를 견주지 않고 추천
│   └── 시작 선택                                # 단계별 모델과 상태, 진행 방식 추천. 선택 전에는 워커를 띄우지 않음
├── 순서 1  /issue-work <번호>                    # 요구사항까지의 spec → 결정 기록 파일 생성(templates/decisions-template.md) → 요구사항 승인 (고정 멈춤)
├── 순서 2  /issue-work --resume <번호>           # spec 나머지, plan, summary
├── 순서 3  /issue-audit --plan <번호>            # 작성 워커와 다른 벤더의 새 워커, 리포트만 씀
├── 순서 4  /issue-work --resume <번호>           # 계획 감사 검토와 반영 → 계획 확정 (고정 멈춤: 확정·한 번 더 감사·중단)
├── 순서 5  /issue-work --resume <번호>           # 승인받은 이슈 본문 갱신이 있을 때만
├── 순서 6  /issue-work --resume <번호>           # Task마다 새 워커, 끝나면 한 줄 알림
├── 순서 7  /issue-audit <번호>                   # 구현에 참여한 모든 워커와 다른 벤더
├── 순서 8  /issue-work --resume <번호>           # 구현 감사 검토와 완료 확인. `다음 회차`면 반복 멈춤 뒤 계획 워커 → 순서 6
├── 순서 9  /issue-work --resume <번호>           # Task N의 전체 회귀부터 --clear까지, 커밋 → bot이 결정 기록 마지막 커밋
│   ├── 새 모델이 맡으면                          # summary `구현 모델` 행을 고치지 말라고 지시
│   └── 구현으로 돌아가면                         # 반복 멈춤에서 벤더를 다시 견줌. 겹치면 바꿀 구현 모델을 추천하고 질의. 답을 받기 전에는 다음 구현 워커를, 겹친 채로는 순서 8을 띄우지 않음
├── 순서 10 /git-pr --draft                       # 드래프트로만 제출. 정한 베이스 브랜치를 지시문에 적음. 제출 승인 질의에 답하기 전에 push 전 확인
│   └── git log --name-status --remerge-diff     # 커밋마다 바뀐 파일을 허용하는 다섯과 견줌. 그 밖의 파일이나 명령 실패면 소유자에게 올림
├── 순서 11 (시작 명령 없음)                      # 구현 검증 모델의 새 워커가 diff를 읽어 중요 변경을 보고
├── 보고
│   ├── git diff --shortstat                     # .ai 아래를 뺀 변경 통계
│   └── .ai/99_workspace/issue-<번호>-completion-report.md   # templates/completion-report-template.md, 커밋하지 않음. PR 뒤에 정한 것도 이어 적음
└── PR 뒤의 조율                                  # 소유자가 머지할 때까지. 다른 스킬의 절차와 다르면 이 절을 따름
    ├── 정식 PR 전환                              # 완료 보고와 함께 질의. 승인받은 건만 PR을 다시 읽고 최신 커밋이 알린 것과 같을 때 bot이 바꿈
    ├── PR 감시 (orca-cli 스킬)                   # 전환의 답을 받은 뒤, 워커 없이 기다릴 때마다 기한과 함께 한 번 깨어나는 예약을 검
    │   ├── 감시에 넣는 지시문                    # 스킬이 정한 것만 넣음. 깨어나면 `PR을 확인할 때`를 1부터
    │   ├── 신호                                  # 이미 끝난 상태 체크, 이미 있는 충돌, 읽지 못했거나 정해지지 않은 것은 뺌
    │   └── 걸 수 없을 때                         # 이유를 알리고 소유자가 알려 줄 때 확인
    ├── PR을 확인할 때                            # PR을 새로 읽고 아래 순서로. 워커가 실행 중이면 끝난 뒤에
    │   ├── 1 머지됐거나 닫혔으면                 # 알리고 끝냄
    │   ├── 2 보고하지 않은 리뷰나 댓글이 있으면  # 리뷰 확인 워커 → 지적마다 의견과 고칠 파일을 보고하고 질의
    │   ├── 3 받지 못한 답이나 맡기지 않은 일이 있으면   # 답을 기다리거나 맡긴 뒤 1부터. 머지 조건을 확인하지 않음
    │   └── 4 머지 조건                           # 일곱을 최신 커밋 기준으로 확인하고 PR을 한 번 더 읽음
    ├── 리뷰 확인  /git-pr-feedback <PR 번호>     # 의견까지만. 고치거나 게시하지 않음
    ├── 리뷰 조치  /git-pr-feedback <PR 번호>     # 소유자가 정한 것만. PR 코멘트가 아닌 것(감사 발견, 충돌, 테스트 실패, 소유자가 직접 말한 것)은 시작 명령 없이
    │   ├── 고친 커밋에서 전체 테스트             # 실패하면 push하지 않고 로컬 브랜치에 남긴 뒤 질의
    │   ├── push 전 확인                          # 띄울 때의 최신 커밋 뒤만. 정한 고칠 파일과 그 조치가 고친 원장 파일 둘만 허용
    │   └── 답글 게시와 resolve                   # 소유자가 그 건을 승인한 뒤에만
    ├── 다시 받는 구현 감사  /issue-audit <번호>  # 구현을 고쳐 push했으면 받을지 질의
    │   └── 최신 커밋에 맞추기                    # 띄우기 바로 앞에 작업 브랜치를 PR의 최신 커밋에 fast-forward로만 맞춤. 맞출 수 없으면 로컬의 것을 둔 채 띄우지 않고 질의
    └── 머지 요청                                 # 모두 채웠을 때만 PR 링크, 조건마다의 결과, Copilot 리뷰의 상태를 붙여 요청하고 멈춤. 머지와 자동 머지 예약은 하지 않음

모든 순서에 적용
├── 대리 답변 표                                  # 46행. bot이 답하거나 소유자에게 올림, 표에 없으면 올림
├── 소유자에게 묻는 동안                          # orchestration 스킬의 명령으로 워커에게 기다리라고 알림
├── 끝내지 못한 워커                              # 세 번째면 모델을 올릴지 질의
│   ├── 모델 확인이 먼저                          # 시작하지 못했거나 완료 보고 없이 끝난 때만. 쓸 수 없으면 다시 띄우지 않고 멈춰 추천하고 질의
│   └── 다시 띄울 때의 명령                       # 이슈 디렉토리의 위치로 정함. 순서 11은 처음과 같은 읽기 전용 지시
│       └── 순서 10                               # 이미 연 PR을 먼저 조회. 하나면 베이스 브랜치와 드래프트 여부를 승인한 값과 견줌. 둘 다 같을 때만 이어받고 아니면 질의
└── 그 밖의 멈춤                                  # 중단 조건 넷, 확장·완화, 되돌리기 어려운 변경, 쓸 수 없는 모델

즉시 수행(L0)                                     # 위 순서를 쓰지 않음
└── 새 Orca 작업공간의 워커 하나 → /issue-work <번호> → 채팅 보고 # 커밋과 정리는 소유자가 요청할 때만
```

### 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant OW as 소유자
    participant BO as issue-orchestrate/SKILL.md (bot)
    participant WK as 계획·구현 워커
    participant AU as 감사 워커
    participant GH as GitHub

    BO->>BO: 공통 모델 파일과 SOUL.md 예외 읽기
    BO->>BO: 단계별 모델을 짧게 호출해 상태 확인
    BO->>OW: 단계별 모델과 상태, 진행 방식 추천
    OW-->>BO: 시작 선택
    BO->>WK: 순서 1 요구사항까지의 spec
    WK-->>BO: 승인받을 내용
    BO->>OW: 요구사항 승인
    OW-->>BO: 승인
    BO->>WK: 순서 2 spec 나머지, plan, summary
    WK-->>BO: 커밋
    BO->>AU: 순서 3 계획 감사
    AU-->>BO: 계획 감사 리포트
    BO->>WK: 순서 4 검토와 반영
    WK-->>BO: 고친 계획
    BO->>OW: 계획 확정
    OW-->>BO: 확정
    loop Task마다
        BO->>WK: 순서 6 Task 하나
        opt 표에서 소유자에게 올리는 질의
            WK->>BO: 질문
            BO->>WK: 기다리라는 알림
            BO->>OW: 질문
            OW-->>BO: 답
            BO-->>WK: 소유자의 답
        end
        WK-->>BO: 커밋
    end
    BO->>AU: 순서 7 구현 감사
    AU-->>BO: 구현 감사 리포트
    BO->>WK: 순서 8 검토와 완료 확인
    WK-->>BO: 결정(마무리나 다음 회차)
    Note over BO,OW: 다음 회차면 반복 멈춤에서 소유자가 정한 뒤 계획 워커와 순서 6으로 돌아감
    BO->>WK: 순서 9 전체 회귀부터 --clear까지
    WK-->>BO: 커밋
    Note over BO,OW: 회귀 실패나 감사 뒤 변경이면 반복 멈춤에서 벤더를 다시 견주고, 겹치면 바꿀 구현 모델을 함께 물음
    BO->>BO: 결정 기록 마지막 커밋
    BO->>WK: 순서 10 드래프트 PR
    WK->>BO: 제출 승인 질의
    BO->>BO: 커밋마다 바뀐 파일 확인
    BO-->>WK: 승인
    WK->>GH: 작업 브랜치 push, 드래프트 PR 생성
    WK-->>BO: PR
    BO->>AU: 순서 11 중요 변경 (구현 검증 모델의 새 워커)
    AU-->>BO: 이전 동작과 이후 동작
    BO->>OW: 완료 보고, 정식 PR로 바꿀지 질문
    OW-->>BO: 답
    opt 소유자가 전환을 승인함
        BO->>GH: PR 재조회, 정식 PR로 전환
    end
    BO-)BO: PR 감시 걸기 (리뷰나 기한에 한 번 깨어남)
    loop 머지를 요청할 때까지
        BO->>GH: PR 새로 읽기
        GH-->>BO: 리뷰, 상태 체크, 충돌, 승인
        opt 보고하지 않은 리뷰나 댓글이 있음
            BO->>WK: 리뷰 확인
            WK-->>BO: 지적마다의 의견과 고칠 파일
            BO->>OW: 지적마다 어떻게 할지 질문
            OW-->>BO: 정한 것
            BO->>WK: 리뷰 조치
            WK->>WK: 수정, 커밋, 전체 테스트
            WK->>BO: push 승인 질의
            BO->>BO: 고칠 파일과 원장 파일뿐인지 확인
            BO-->>WK: 승인
            WK->>GH: 작업 브랜치 push
            WK-->>BO: 커밋과 테스트 결과
        end
        opt 구현을 고쳐 push했고 소유자가 구현 감사를 다시 받기로 함
            BO->>BO: 작업 브랜치를 PR의 최신 커밋에 fast-forward로 맞춤
            BO->>AU: 구현 감사
            AU-->>BO: 새 리포트
            BO->>OW: 항목마다 어떻게 할지 질문
        end
        alt 머지 조건 일곱을 모두 채움
            BO->>OW: 머지 요청
        else 부족한 조건이 있음
            BO->>OW: 부족한 조건
            BO-)BO: PR 감시 다시 걸기
        end
    end
    Note over OW,GH: 머지는 소유자가 직접 한다
```

생략한 호출은 위 트리에서 확인한다.

## Why

- 근거는 [ADR 0040](../../50_adr/active/0040-issue-orchestrate-bot-coordination-skill.md), 명세는 [이슈 작업 조율 요건](../../40_domain/specs/issue-orchestrate.md)에 있다.
- 소유자를 대리한 감사 실행은 [ADR 0004](../../50_adr/active/0004-cross-model-audit-and-response-gate.md), 미리 준 승인으로 내는 드래프트 PR은 [ADR 0011](../../50_adr/active/0011-git-pr-submission-and-approval-gate.md)과 [승인 게이트 정책](../../40_domain/policies/local/external-action-approval-gate.md)에 있다. PR 뒤에 고친 커밋의 push에 bot이 답하는 근거는 [ADR 0012](../../50_adr/active/0012-git-pr-feedback-separate-skill.md)와 같은 정책에 있다.
- 워커가 실행하는 절차는 [진행 루프 흐름](../issue-work/loop-call-flow.md), [--clear 흐름](../issue-work/clear-call-flow.md), [최종 감사 흐름](../issue-audit/final-audit-call-flow.md), [계획 감사 흐름](../issue-audit/plan-audit-call-flow.md), [PR 제출 흐름](../git-pr/submit-call-flow.md), [리뷰 대응 흐름](../git-pr-feedback/respond-call-flow.md)에서 본다.
- 알려진 한계는 원장 [K-0110](../../70_ledger/active/K-0110-delegate-answer-table-stage-label-narrow.md), [K-0113](../../70_ledger/active/K-0113-orchestrate-push-check-r100-hides-content-change.md), [K-0114](../../70_ledger/active/K-0114-orchestrate-change-stat-misses-ignored-submodule.md), [K-0115](../../70_ledger/active/K-0115-orchestrate-order9-committed-without-report.md), [K-0116](../../70_ledger/active/K-0116-orchestrate-late-plan-audit-skip-leaves-no-body-draft.md), [K-0123](../../70_ledger/active/K-0123-orchestrate-order10-no-approved-sha-after-early-exit.md), [K-0130](../../70_ledger/active/K-0130-orchestrate-owner-closed-worker-restarted-before-pr.md)에 있다.
