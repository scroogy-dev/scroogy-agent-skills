---
last_synced: 2026-12-20
source_hash: 7d3db9b
status: current
---

# issue-work 이슈 등록(--create) 호출 흐름

## What

초안을 쓰기 전에 대화에서 정한 작업을 되말하고 질문 단계로 모호점을 물은 뒤, 이슈 본문 템플릿 구조로 초안을 쓰고 승인받은 뒤 GitHub 이슈로 등록한다. 요약 제시에서 위임 가능 기준 넷을 보고해 `agent-ready` 라벨을 권장하고, 라벨을 붙일지는 승인에서 사용자가 정한다. 대상 저장소에 라벨이 없으면 라벨 생성도 승인받은 뒤 만든다. 등록 때부터 완료의 정의(AC)가 있는 이슈가 되며, 이어서 만든 이슈로 시작 선택을 한다. 등록 승인은 작업 시작을 승인하지 않으며, 기록을 남기는 방식을 고르기 전에는 active 작업 파일을 옮기거나 지우지 않는다.

## How

```
issue-work/SKILL.md `### --create`
├── 1. 되말하기와 질문                  # 초안 전에 무엇을·왜·무엇은 하지 않는지 2~3문장으로 되말한 뒤 `## 질문 단계`대로 왜 하는지·범위 경계·완료 판정 가운데 모호한 것을 묻고, 답을 처리한 뒤 초안으로
│   ├── 답의 기록                       # 답한 것은 초안 `정한 것`, 답하지 않은 것은 `검토 필요`
│   └── 답이 없는 질문                  # 다시 묻지 않고 다음 순서의 질문을 이어 묻고, 마지막 묶음 뒤 `검토 필요`로. 그만 묻자고 하면 묻지 않은 질문도 `검토 필요`로
├── 2. 초안 작성                        # templates/issue-body-template.md 구조로 .ai/99_workspace/issue-create-body.md 1회, 이미 있으면 덮어쓸지 질의, 제목은 파일 밖에서 따로 정함
├── 3. 요약 제시                        # 경로·제목 전문·목표 한 줄·포함·제외·완료의 정의 묶음별 AC 수·정한 것·검토 필요만, 초안 전문은 출력 안 함
│   ├── 목록 제시                       # 포함·제외 목록은 초안의 묶음대로 나눠 항목 한 문장 그대로, 완료의 정의는 포함과 같은 묶음 제목마다 AC 수
│   ├── 분할 권고                       # 서로 독립으로 머지할 수 있는 항목이 있으면 권고, 수치 기준 없음, 결정은 사용자
│   ├── AC 대응 점검                    # 포함 항목 하나가 AC 하나 이상의 결과로 판정되는지, AC 없는 포함 항목 보고(없으면 `없음`)
│   ├── AC 범위 점검                    # 같은 대응 기준으로 포함 항목에 대응하지 않는 AC 보고(없으면 `없음`), 뺄지는 사용자가 정하고 AI가 스스로 빼지 않음
│   ├── 운영 의존 AC 점검               # 초안 AC 가운데 운영 배포 뒤에만 판정되는 AC 보고(없으면 `없음`), `## 배포 후 확인`으로 옮길지는 사용자가 정함
│   └── 위임 가능 점검                  # 기준 넷(열린 결정 없음·명령으로 판정·되돌리기·외부 쓰기는 드래프트 PR 하나)마다 충족 여부 보고, 넷을 모두 채우면 `agent-ready` 라벨 권장. 되돌리기는 git-pr 신호 1~3번 사본
├── 4. 승인                             # 승인 대상: 제목·초안 파일·대상 저장소·라벨 여부, 승인 전 gh issue create 미실행
│   ├── 대상 저장소                     # upstream 원격 URL → 없으면 branch.<브랜치>.remote → 정할 수 없으면 질의, 못 정하면 등록 안 함
│   ├── 라벨                            # 붙일지는 사용자가 정함, 권장과 달라도 되고 기준에 못 미친 이슈에도 붙일 수 있음
│   ├── 라벨 생성                       # 승인 전 조회, 대소문자 비구분
│   │   ├── gh label list --repo '<대상 저장소>' --search 'agent-ready' --json name -q '.[].name'   # 종료 코드 0이 아니면 조회 실패
│   │   ├── 라벨이 없을 때              # 붙이기로 정하면 라벨 생성도 승인 대상, 승인 답에서 붙이기로 바꾸면 생성을 넣어 다시 질의
│   │   ├── 이미 있는 라벨              # 만들지 않고 설명·색 그대로
│   │   ├── 조회 실패                   # 알리고 라벨 붙일 이슈는 등록 안 함, 붙이지 않을 이슈는 등록
│   │   └── MCP 폴백                    # gh를 쓸 수 없으면 조회 안 함, 라벨 붙이기로 정했으면 MCP로 등록하지 않고 라벨 없이 등록할지 다시 승인 (원장 K-0087)
│   ├── 수정 요청                       # 같은 파일 갱신 후 3단계부터 다시
│   └── 거절                            # 초안 파일 경로 안내 후 종료
├── 5. 등록
│   ├── gh label create 'agent-ready' --repo '<대상 저장소>' --description '에이전트가 끝까지 처리할 수 있는 이슈'   # 라벨 생성을 승인했을 때만 등록 전, 색·--force 없음, 실패하면 등록 안 함
│   ├── gh issue create --repo '<대상 저장소>' --title '<제목>' --body-file '.ai/99_workspace/issue-create-body.md' --label 'agent-ready'   # 라벨을 붙이기로 정한 이슈
│   ├── gh issue create --repo '<대상 저장소>' --title '<제목>' --body-file '.ai/99_workspace/issue-create-body.md'   # 라벨을 붙이지 않기로 정한 이슈, 두 명령은 코드 블록을 나눠 둠
│   ├── 폴백: GitHub MCP 이슈 생성      # gh 없음·미인증, github.com 한정, owner·repo·제목·본문 모두 승인값, 라벨 없는 이슈만 등록하고 라벨을 넘기지 않음
│   └── 실패                            # 재시도 없이 오류 보고, 초안 파일 보존
├── 6. 번호 보고                        # 이슈 번호·URL
└── 7. 시작 질의                        # `## 진행 방식`의 시작 선택. 기록을 남기는 방식이면 "새 이슈 시작 시" 1단계부터(진행 중 active/ 이슈가 archive/로 옮겨진다는 사실을 함께 알림), 즉시 수행이면 active/를 그대로 두고 진행, 보류면 등록에서 종료
```

### 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant SK as issue-work/SKILL.md
    participant GH as gh
    participant MCP as GitHub MCP

    Note over SK: 1. 무엇을·왜·무엇은 하지 않는지 2~3문장으로 되말하기
    opt 모호점 있음 (5개씩 묶어 질문, 질문마다 추천안과 이유)
        Note over SK: 답한 것은 정한 것, 답이 없거나 묻지 않은 것은 검토 필요로
    end
    Note over SK: 2. 이슈 본문 템플릿 구조로 issue-create-body.md를 1회 작성
    loop 수정 요청이 있는 동안
        Note over SK: 3. 요약 제시 (목록은 초안의 묶음대로 한 문장씩, 묶음별 AC 수와 정한 것, 분할 권고, AC가 대응하지 않는 포함 항목, 포함 항목에 대응하지 않는 AC, 운영 의존 AC, 위임 가능 기준 넷과 라벨 권장)
        opt gh 사용 가능
            SK->>GH: label list --repo --search agent-ready
            GH-->>SK: 라벨 이름 목록 또는 조회 실패
        end
        Note over SK: 4. 제목·초안 파일·대상 저장소·라벨 여부 승인 질의 (라벨이 없고 붙이면 라벨 생성 포함)
    end
    alt 거절, 대상 저장소 미확정, 라벨을 붙이는데 조회 실패
        Note over SK: 등록하지 않고 초안 파일 경로 안내 후 종료
    else 승인
        alt gh 사용 가능
            opt 라벨 생성 승인
                SK->>GH: label create agent-ready --repo --description
                GH-->>SK: 생성 결과 또는 오류
                break 라벨 생성 실패
                    Note over SK: 이슈를 등록하지 않고 오류 보고, 초안 파일 보존
                end
            end
            SK->>GH: issue create --repo --title --body-file (라벨을 붙이면 --label agent-ready)
            GH-->>SK: 이슈 URL 또는 오류
        else gh 없음·미인증 (github.com 한정, 라벨 없는 이슈만)
            SK->>MCP: 이슈 생성 (owner·repo·제목·본문 승인값, 라벨 없음)
            MCP-->>SK: 이슈 번호 또는 오류
        end
        alt 이슈 생성 실패
            Note over SK: 재시도 없이 오류 보고, 초안 파일 보존
        else 생성 성공
            Note over SK: 6. 번호·URL 보고
            Note over SK: 7. 진행 방식을 추천하고 시작 선택을 받음
            alt 기록을 남기는 방식
                Note over SK: 새 이슈 시작 시 1단계부터 진행
            else 즉시 수행
                Note over SK: active 이슈를 그대로 두고 수정·자체 검증·보고
            else 시작 보류
                Note over SK: 등록에서 종료, active 작업 파일은 그대로
            end
        end
    end
```

## Why

- 이슈 등록 때 AC를 정하고 이슈 본문·spec·PR이 같은 AC 번호를 쓰게 하는 결정, 분할 권고에 수치 기준을 두지 않는 이유는 [ADR 0026](../../50_adr/active/0026-acceptance-criteria-across-issue-spec-pr.md). 포함과 완료의 정의를 같은 묶음으로 나누고 항목을 한 문장으로 쓰며 세부를 `정한 것`에 두는 결정은 [ADR 0031](../../50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md).
- 초안 전에 되말하고 질문 단계를 거치는 결정, 되말하기를 요약 제시와 합치지 않는 이유, 답이 없는 질문을 `검토 필요`로 3-1에 넘기는 결정은 [ADR 0032](../../50_adr/active/0032-issue-work-question-step.md).
- 이슈 등록은 외부 공개 행위라 승인 없이 실행하지 않는다([승인 게이트 정책](../../40_domain/policies/local/external-action-approval-gate.md)). 초안을 파일에 1회 쓰고 대화에는 요약만 내는 방식은 [ADR 0013](../../50_adr/active/0013-long-output-single-file-generation.md). 승인 뒤 초안 파일 내용을 다시 대조하지 않는 구조는 원장 [K-0003](../../70_ledger/active/K-0003-approved-file-content-unverified.md)과 같다.
- `--repo` 필수, 동적 값 작은따옴표 인용, MCP 폴백 github.com 한정은 [GitHub 연동 계약](../../30_contract/github-integration.md).
- 이슈 본문 템플릿의 판정 시점 기준과 `## 배포 후 확인` 섹션, 등록 때 운영 의존 AC를 보고하는 결정은 [ADR 0034](../../50_adr/active/0034-ac-judgment-timing-and-post-deploy-check.md).
- 포함 항목에 대응하지 않는 AC를 보고하는 결정과 이슈 본문 템플릿의 AC 범위 안내(공통 결과는 마무리 Task)는 [ADR 0035](../../50_adr/active/0035-ac-judgment-method-recommendation-and-user-decision.md).
- 위임 가능 기준 넷과 `agent-ready` 라벨 권장(결정은 사용자), 되돌리기 신호 1~3번 사본, 라벨 유무 조회·생성 승인·MCP 폴백은 라벨 없는 등록만, 등록 명령 블록 분리는 [ADR 0036](../../50_adr/active/0036-issue-create-delegation-criteria-and-agent-ready-label.md). 신호 목록의 원본·사본 관계는 [ADR 0033](../../50_adr/active/0033-pr-merge-risk-lines-and-run-evidence.md). 승인 뒤 라벨 유무를 다시 확인하지 않는 것은 원장 [K-0089](../../70_ledger/active/K-0089-issue-work-create-label-state-not-rechecked.md), 승인 단계 MCP 폴백 문장의 호스트 조건 누락은 [K-0087](../../70_ledger/active/K-0087-issue-work-create-mcp-label-fallback-host-unstated.md).
- 등록 승인과 작업 시작을 나누고 시작 질의에서 진행 방식을 고르게 하는 결정은 [ADR 0038](../../50_adr/active/0038-issue-work-start-choice-and-self-verification.md). 시작할 때 쓰지 않는 라벨 기능이 남은 것은 원장 [K-0097](../../70_ledger/active/K-0097-issue-work-create-agent-ready-label-unused.md)(수용).
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md) 옵션 표의 `--create` 행.
