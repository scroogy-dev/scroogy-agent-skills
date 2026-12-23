---
last_synced: 2026-12-23
source_hash: 1b631c3
status: current
---

# issue-work --clear 호출 흐름

## What

진행 중인 이슈를 마무리해 archive로 이관하고 작업공간을 비운다. 이슈 댓글 요약 등록까지 한 번에 수행한다. 마무리(Task N)에서 PR을 만들기 직전에 작업 브랜치에서 실행해 이관을 같은 PR에 포함한다. 중단·종료는 그렇게 정한 때에 실행한다. 마무리의 순서는 [진행 루프 흐름](loop-call-flow.md)에 있다.

## How

```
issue-work/SKILL.md `### --clear`   # 번호를 받으면 그 이슈만, 번호 없고 같은 대화의 마지막 이슈가 즉시 수행이면 대상 이슈 질의. active/ 이슈가 여럿이면 1~4단계는 이슈별 반복, 5단계 1회, 6단계는 이관한 디렉토리별
├── 1. 완료 확인              # 미완료가 있으면 목록을 보여 주고 계속 진행 질의(중단·종료)
│   ├── scripts/check-clear.sh --completion <plan>   # 계획 종료 게이트 `점검 완료` + Task 0·일반 Task 체크박스, 미완료 1행씩·exit 1. Task N의 미체크는 세지 않고 체크박스의 실재·유일성만 봄
│   ├── 루프 기록의 결정      # summary `루프 기록` 마지막 행의 `결정`이 `마무리`가 아니면 미완료 항목 (헬퍼는 plan만 읽어 직접 확인)
│   ├── 최종 audit 모델 기록  # summary `모델 기록` 표 `최종 audit 모델` 행 (effort는 `-`여도 됨). 위임 경로와 구현 감사를 생략한 이슈는 `생략` 기록으로 채움. 최종 감사를 자동 호출한 이슈는 위임 경로여도 구현 AI가 옮긴 감사 모델 기록으로 채움. 위임 경로가 아니고 구현 감사를 생략한 이슈는 남은 AC도 보고, `독립 검증`의 구현 값이 `미정`이면 미완료
│   └── 검증 뒤 변경          # `재개와 정리`의 `정리`가 경로마다 기준 커밋과 처리를 정함. 비교와 세지 않는 변경 다섯은 진행 루프의 구현 검증 판별을 그대로 씀. `## 이슈 완료 시` 1단계도 같은 기준(위임 이슈는 판별해 보여 주기만)
│       ├── 교차 감사 이슈    # `구현 검증 커밋`의 가장 최근 값과 작업 트리. 바뀐 파일이나 비교하지 못한 이유(값 없음·`(미커밋 포함)`·커밋 없음·명령 실패)를 미완료 항목으로, 기록은 비우지 않고 구현 검증을 다시 받으라고 알림
│       ├── 자체 검증 이슈    # 위임 경로가 아니고 구현 감사를 생략한 이슈. 자체 검증 커밋과 작업 트리. 바뀐 파일을 미완료 항목으로(커밋을 찾지 못해도 미완료), 기록은 비우지 않고 다시 검증하라고 알림
│       ├── 감사를 생략한 위임 이슈   # `결정`이 `마무리`일 때만 `## 위임 경로`의 `판정 뒤 변경`. 줄마다 `위임 실행` 커밋과 비교 → 바뀌었거나 커밋이 없으면(git cat-file -e) 이 이슈의 미커밋 변경을 커밋하고 모든 [D] 줄을 한 번 다시 실행 → 통과하면 SHA를 고치고 계속
│       │   └── 멈춤          # 실패는 판정 실패, 명령 실패·두 번째 변경(summary Task N `판정 다시 실행 <짧은 SHA>`가 이미 있음)·출처를 모르는 미커밋 변경은 결정 필요. archive로 옮기지 않고 AC 체크와 `생략`을 지움
│       └── 감사를 받은 위임 이슈     # `결정`이 `마무리`일 때만 `진입 판별`을 다시. 바뀐 파일을 미완료 항목으로 보이고 계속할지 묻지 않음. 커밋 대상 파일이면 다음 회차, 모두 대상 밖이거나 비교하지 못하면 결정 필요. archive로 옮기지 않고 AC 체크를 지움
├── 2. summary 갱신           # 다음 작업을 `✅ 모든 작업이 완료되었습니다.` 또는 종료 사유로
├── 3. 이슈 댓글              # .ai/99_workspace/issue-<번호>-comment.md 1회 작성(요약 본문 + 결정·리스크·액션 승격 + Task 상세 접기)
│   └── 승인 시 gh issue comment '<앞자리 0 제거한 번호>' --body-file <파일>   # 거절·gh 없으면 건너뜀, 초안은 5단계 정리 대상. 위임 경로는 묻지 않고 등록하지 않으며 초안을 남김
├── 4. archive 이관           # active/issue-<번호>/ → archive/ 디렉토리 단위 (git 이동)
│   ├── Task N 기록           # 1단계 두 검사가 통과하고 미완료가 없는 실행만, 이관 직전에 plan Task N 체크, summary Task N `결과: 완료`·`PR 대기(git-pr로 생성)`. 미완료를 안고 진행한 실행은 체크하지 않음
│   ├── 원장 해소 기재        # spec `(함께 해소: K-<번호>)` 항목: PR 있으면 해소(PR #N) → 70_ledger archive/ → index, 없으면 미확정·git-pr 생성 후로
│   │   ├── git config branch.<작업 브랜치>.remote   # 원격 URL을 [호스트/]소유자/저장소로 읽어 대상 저장소 확정
│   │   ├── gh pr list --repo '<대상 저장소>' --head '<작업 브랜치>' --state open --json number   # 대상 저장소 확정·조회 실패나 PR 2개 이상이면 PR 없음 경로
│   │   └── 들어오는 링크 갱신   # 옮긴 항목을 가리키는 .ai/ 링크(같은 디렉토리 원장 링크 포함, 90_issues/archive/ 제외)를 새 경로로, 깊이는 링크가 있는 문서 기준
│   │       └── scripts/check-ledger-links.sh '.ai'   # 끊긴 원장 링크 `<파일>:<줄>: <대상>` 1행씩·exit 1, 이동과 무관한 기존 끊김은 목록으로 알리고 질의
│   ├── 위임 경로             # 원장 해소 기재와 보류 항목 질의를 하지 않고 git-pr PR 본문의 건너뛴 목록으로
│   └── 보류 항목 원장 등재 질의   # spec 제외 `보류` 항목을 보여 주고 승인분만 70_ledger/active/K-<번호> 신설 → index (출처 `이슈 #N`, 수용 사유·재검토 조건 필수). 같은 대상의 항목이 이미 있는 보류 항목만 건너뜀, PR 번호 불필요
├── 5. 99_workspace 정리      # 보존 파일은 archive/issue-<번호>/ 로 이동 제안, .gitkeep·notes/ 는 보존, 나머지 삭제 확인. 위임 경로는 지우지 않고 이 이슈 번호 파일(`issue-<번호>-*`, `pr-<앞자리 0 제거한 번호>-*`)만 archive로, 그 밖은 그 자리에
└── 6. 경로 참조 갱신·검증    # 함께 옮긴 파일은 ./ 링크, ../ 깊이 재계산, 99_workspace 참조 제거 또는 병기 문구
    └── scripts/check-clear.sh --refs <archive 디렉토리>   # 잔존 참조 1행씩·exit 1, 오탐(옵션 설명 서술)은 AI 판정
```

### 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant SK as issue-work/SKILL.md
    participant CC as check-clear.sh
    participant GH as gh
    participant GIT as git
    participant CL as check-ledger-links.sh

    loop active/ 이슈 디렉토리마다 (1~4단계)
        SK->>CC: --completion plan 파일
        alt 미완료 있음
            CC-->>SK: exit 1, 미완료 항목 1행씩
        else 모두 완료 (Task N의 미체크는 세지 않음)
            CC-->>SK: exit 0
        end
        Note over SK: 루프 기록 마지막 행의 결정이 마무리인지, 최종 audit 모델 기록이 있는지 확인 (구현 감사를 생략한 이슈는 남은 AC도)
        SK->>GIT: diff --name-only --no-renames --ignore-submodules=none (검증 커밋), ls-files --others --exclude-standard
        GIT-->>SK: 검증 뒤에 바뀐 파일 (비교하지 못하면 바뀐 것으로 봄)
        opt 감사를 생략한 위임이고 세지 않는 변경 밖의 변경이 있거나 기준 커밋이 없음
            Note over SK: 이 이슈의 변경을 커밋하고 모든 [D] 줄을 한 번 다시 실행, 통과하면 위임 실행 SHA를 고침, 실패하거나 이미 다시 실행했으면 멈춤
        end
        opt 감사를 받은 위임이고 바뀌었거나 비교하지 못함
            Note over SK: 진입 판별대로 다음 회차로 가거나 결정 필요로 멈춤, 이관하지 않음
        end
        opt 미완료 항목 있음
            Note over SK: 목록을 보여 주고 계속 진행 여부 질의
        end
        Note over SK: 2. summary 다음 작업을 완료 문구 또는 종료 사유로 갱신
        Note over SK: 3. 댓글 초안을 99_workspace 파일에 1회 작성, 경로·요약·승격 목록만 제시
        alt 승인
            SK->>GH: issue comment 앞자리 0 제거한 이슈 번호 --body-file 댓글 파일
        else 거절 또는 gh 없음
            Note over SK: 건너뜀 (초안은 5단계 정리 대상)
        else 위임 경로
            Note over SK: 묻지 않고 등록하지 않음, 초안을 남김
        end
        opt 두 검사 통과, 미완료 없음
            Note over SK: plan Task N 체크, summary Task N에 완료와 PR 대기 기록
        end
        Note over SK: 4. 이슈 디렉토리를 active/에서 archive/로 이동
        opt 기존 경로이고 spec에 함께 해소 항목 있음
            SK->>GIT: config branch.(작업 브랜치).remote
            GIT-->>SK: 작업 브랜치의 원격
            Note over SK: 원격 URL에서 대상 저장소 확정
            SK->>GH: pr list --repo 대상 저장소 --head 작업 브랜치 --state open --json number
            GH-->>SK: 열린 PR 번호 목록
            alt PR 1개
                Note over SK: 해소(PR 번호) 기재, 70_ledger archive/로 이동, index 갱신
                Note over SK: 들어오는 링크 갱신
                SK->>CL: .ai
                alt 끊긴 원장 링크 있음
                    CL-->>SK: exit 1, 파일·줄·대상 1행씩
                else 0건
                    CL-->>SK: exit 0
                end
            else PR 없음·확정 실패·조회 실패·2개 이상
                Note over SK: 미확정, active/에 두고 git-pr 생성 후 처리로 안내
            end
        end
        opt 기존 경로이고 spec 제외에 보류 항목 있음
            Note over SK: 원장 등재 질의, 승인분만 active/에 K 항목 신설·index 갱신
        end
    end
    alt 위임 경로
        Note over SK: 5. 지우지 않고 이 이슈 번호가 든 파일만 archive로
    else 기존 경로
        Note over SK: 5. 99_workspace 정리 1회 (.gitkeep·notes/ 보존, 보존 파일은 archive로)
    end
    loop 이관한 이슈 디렉토리마다
        Note over SK: 6. 경로 참조 갱신
        SK->>CC: --refs archive 이슈 디렉토리
        alt 잔존 참조 있음
            CC-->>SK: exit 1, 잔존 행 (진탐·오탐은 AI 판정)
        else 0건
            CC-->>SK: exit 0
        end
    end
```

## Why

- 머지 전에 실행하는 이유는 `### --clear` 시점 항목에 있다. 머지 후 이관은 `main` 직접 푸시가 된다.
- Task N의 미체크를 미완료로 세지 않고 이관 직전에 체크하는 이유, 루프 기록의 `결정`을 함께 보는 이유는 [ADR 0031](../../50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md).
- 댓글 초안을 파일에 1회만 쓰고 대화에 전문을 출력하지 않는 이유는 3단계 본문에 있다(승인 대상은 파일, 같은 텍스트를 다시 만들면 응답만 늦어진다).
- 원장 [K-0004](../../70_ledger/active/K-0004-clear-preserve-destination-mismatch.md): 5단계 보존 목적지가 파일명의 이슈 번호를 대조하지 않는다(수용).
- 원장 [K-0013](../../70_ledger/active/K-0013-issue-work-pr-lookup-fork-same-branch.md): 4단계 원장 해소 기재의 PR 유무 조회가 head 저장소를 대조하지 않아 같은 브랜치명의 포크 PR을 고를 수 있다(수용).
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md)(게이트 요약 표 `--clear` 행). PR을 만들기 직전이라는 시점·archive 이관·경로 참조 갱신·stale 0건 검사는 [ADR 0015](../../50_adr/active/0015-issue-clear-timing-and-archive-rules.md). 원장 해소 기재 시점(PR 번호를 알 때만 확정)과 보류 항목 등재 계기는 [ADR 0018](../../50_adr/active/0018-ledger-proactive-review-and-resolve-timing.md). 원장 항목을 옮긴 뒤 들어오는 링크 갱신과 끊긴 원장 링크 검사 헬퍼는 [ADR 0021](../../50_adr/active/0021-ledger-archive-move-link-update.md).
- 댓글 파일 1회 생성과 5단계 잔존 파일 회수(정리 시점 B)는 [ADR 0013](../../50_adr/active/0013-long-output-single-file-generation.md). 이슈 댓글 등록의 승인은 [외부 공개 행위 승인 게이트](../../40_domain/policies/local/external-action-approval-gate.md), `--body-file`·이슈 번호 앞자리 0 제거는 [GitHub 연동 수단](../../30_contract/github-integration.md).
- 위임 경로가 이슈 댓글을 등록하지 않고(외부 쓰기를 드래프트 PR 하나로) 원장 질의를 PR 본문의 건너뛴 목록으로 넘기며 이 이슈 번호 파일만 옮기는 결정은 [ADR 0037](../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md). 이관 뒤 PR 전에 세션이 끊기면 번호 없는 `--resume`이 위임 기록을 찾지 못하는 한계는 원장 [K-0091](../../70_ledger/active/K-0091-issue-work-resume-delegation-after-clear.md)(수용).
- 번호를 받은 정리와 구현 감사를 생략한 이슈의 완료 조건은 [ADR 0038](../../50_adr/active/0038-issue-work-start-choice-and-self-verification.md). 최종 감사를 자동 호출한 이슈의 완료 조건은 [ADR 0039](../../50_adr/active/0039-issue-work-audit-auto-call.md).
- 교차 감사 이슈와 위임 이슈의 검증 뒤 변경까지 보고, 세지 않는 변경 다섯을 한 정의로 쓰는 결정은 [ADR 0031](../../50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md). 위임 경로의 한 번 다시 실행은 [ADR 0037](../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md).
- 이 판별이 놓치는 경우는 셋이고 모두 수용했다. 짧은 SHA와 이름이 같은 태그나 브랜치([K-0105](../../70_ledger/active/K-0105-short-sha-same-name-ref-hides-post-verify-change.md)), 커밋한 변경을 작업 트리에서만 되돌려 둔 경우([K-0106](../../70_ledger/active/K-0106-clear-misses-committed-change-reverted-in-worktree.md)), Git이 변경을 보지 않도록 표시한 파일([K-0107](../../70_ledger/active/K-0107-index-flagged-file-change-invisible-to-verify-diff.md))이다.
- 헬퍼·테스트 배치는 [ADR 0001](../../50_adr/active/0001-skill-deterministic-helper-test-convention.md).
