---
last_synced: 2026-12-14
source_hash: 2f5208c
status: current
---

# issue-work 새 이슈 시작 호출 흐름

## What

이슈 단위로 spec·plan·summary를 만든다. 진행 루프의 다섯 단계 가운데 첫 회차의 계획 수립(1~4단계)과 계획 검증(5단계), 구현으로 가기 전의 이슈 본문 갱신 질의(6단계)에 해당한다. spec은 질문 단계로 사용자와 해석을 맞춘 뒤에 쓰고, 요구사항은 사용자 승인 뒤에 완료의 정의·plan으로 이어지고, 요구사항과 완료의 정의는 이슈 본문의 묶음 제목·문장·AC 번호를 그대로 쓴다. 3단계 전에 `agent-ready` 라벨로 위임 경로를 권장하고 사용자가 경로를 정하며, 위임 경로로 정한 이슈는 3-1 요구사항 승인·5단계 계획 감사 질의·6단계 이슈 본문 갱신 질의를 묻지 않고 건너뛴다. 구현부터 마무리까지, 뒤 회차, 위임 경로의 나머지 규칙은 [진행 루프 흐름](loop-call-flow.md)에 있다.

## How

```
issue-work/SKILL.md `## 새 이슈 시작 시`
├── 1. active/ 기존 이슈 → archive/ 이동
├── 2. templates/issue-workflow-template.md → active/issue-workflow.md   # 템플릿이 SSoT, 다르면 덮어쓰기
├── 경로 선택 (`## 위임 경로`)          # 3단계 전. 라벨이 있으면 위임 경로 권장, 없으면 권장 안 함. 경로는 사용자가 정하고(AI가 고르지 않음) 라벨은 승인을 갈음하지 않음. 3-2에서 summary `진행 경로`에 `위임`·`기존`
│   └── gh issue view '<앞자리 0 제거한 번호>' --repo '<대상 저장소>' --json labels -q '.labels[].name'   # 대소문자 무시 `agent-ready`. 조회 실패면 권장 없이 알리고 경로 질의, gh 없음·미인증만 github.com MCP 폴백
├── 3-1. 승인 전                        # 질문 단계 뒤 templates/issue-spec-template.md 로 목표·요구사항(`### 포함`·`### 제외`, 이슈 본문의 묶음 제목과 문장 그대로, R은 하위 목록 없는 한 문장)·연관 문서 후보 (30_contract·40_domain·50_adr index)
│   ├── 질문 단계                       # spec 파일 전에 `## 질문 단계`대로 이슈 본문 `검토 필요`와 본문이 정하지 않은 해석의 갈림길을 질문. `--create`의 답·`정한 것`·본문의 다른 문단은 이미 답한 것. 답이 없는 질문을 다음 묶음에 먼저 넣어 5개까지, 추천안대로도 답, 모든 답을 받은 뒤 spec
│   │   └── 혼합 답 분리                # 내용 단위로 나눠 이슈 본문에 없는 결과만 근거 없는 요구사항으로 따로 표시한 R, 같은 답의 범위 안 해석은 3-2에서 `결정 사항`으로
│   ├── 함께 해소 후보                  # 70_ledger index 의 관련 active/ 항목을 따로 표시·질의, 포함하면 R 첫 줄 끝에 `(함께 해소: K-<번호>)`, 미포함은 기록 안 함
│   └── 요구사항 승인 게이트            # spec 경로 + 목표 한 줄·포함·제외 목록·판정 수단 권장만 제시(목록은 spec의 묶음대로 나눠 R 한 문장 그대로), 이슈 본문 근거 없는 항목은 표시·질의. 승인 전에는 완료의 정의·결정 사항·plan·summary를 쓰지 않음. 위임 경로는 승인을 받지 않고 3-2로(질문 단계는 그대로, 물을 것이 나오면 위임 중단)
│       └── 판정 수단 권장              # AC마다(본문 AC가 대응하지 않는 R은 R마다) `기존 판정`·`새 테스트` 가운데 하나와 이유 한 줄. 기존 결정적 판정이 변경 전 실패·변경 뒤 통과면 `기존 판정`, 아니면 `새 테스트`. 명령으로 판정 못 하는 AC는 정하지 않음. 승인이 결정을 겸함(따로 정하지 않으면 권장대로), 새 게이트 없음
├── 3-2. 승인 후                        # 완료의 정의·결정 사항, templates/issue-plan-template.md·issue-summary-template.md, summary `계획 모델` 행
│   ├── AC 옮기기                       # 이슈 본문 AC(`- [ ] AC<n>: `·`- [x] AC<n>: `)를 같은 묶음·문장·번호로, 행 끝에 `(R<n>[, R<m>])`. 포함 R마다 AC 1개 이상, 같은 번호의 행은 하나, 레벨 태그·검증 명령·케이스 목록 없음
│   │   ├── AC 없는 R                   # 이슈 본문 AC가 대응하지 않는 R은 spec이 다음 번호로 직접 씀, 본문에 올릴지는 6단계. 번호는 뒤에만 추가
│   │   └── 운영 의존 AC                # 운영 배포 뒤에만 판정되는 AC(운영 배포·운영 데이터·운영 트래픽이 있어야 판정) 보고, `## 배포 후 확인`으로 옮길지 변경 통제의 완화로 질의. 옮기면 이슈 본문의 AC와 섹션을 함께 고침(섹션이 없으면 `## 완료의 정의` 바로 다음, 그것도 없으면 본문 끝, `없음`은 행으로 교체, `AC<n>: `·`(R<n>)` 뗌). 옮긴 뒤 머지 전 AC가 0건인 R은 편집 전에 대체 AC 제안, 없으면 R 제외를 완화로 질의하고 3-1 재승인
│   ├── 판정 수단 결정                  # 3-1에서 정한 판정 수단을 `결정 사항`에 `- D<n> 판정 수단(사용자 결정): AC<n> 기존 판정(<명령이나 테스트>), AC<m> 새 테스트` 한 행으로, 권장대로 승인한 AC까지 모두. R의 판정 수단은 그 R에 쓴 AC가 이어받음
│   ├── 결정 사항                       # 이슈 본문 `정한 것`은 `- D<n> <이름>: <내용>` 행으로. 답한 `검토 필요`와 3-1 질문의 답은 내용 단위로 나눠 이슈 본문 범위 안의 해석만 같은 형식으로, 이슈 본문에 없는 결과는 3-1 승인에서 확정된 R에만 반영하고 제외분은 적지 않음. 없으면 섹션을 두지 않음
│   ├── 테스트 계획                     # plan에 AC마다 층·테스트 한 줄 이상, 단위 먼저, 위 층은 이유, 명령으로 판정하지 못하면 `테스트로 못 보는 항목`. 줄은 판정 수단 결정에 한정, `기존 판정` AC는 그 판정 한 줄만(`단위로 못 보는 이유` 칸 `기존 판정`, `층` 칸은 기존 테스트의 층이나 명령이면 `-`), AC가 요구하지 않는 결과를 보는 줄은 쓰지 않음
│   ├── 설계 결정                       # 필요할 때만, 기준은 plan 템플릿
│   ├── 테스트 층 표                    # testing-principles-local.md 있으면 `테스트 계획`의 `층` 칸과 Task의 러너 호출·출력 판독·실행 셸을 그 표에서, 기기 확인 Task 없음
│   └── 변경 통제                       # 쓰는 중 확장·완화로 분류한 변경은 질의·재승인 없이 spec에 반영하지 않음 (`## 작업 진행 중`)
├── 4. 계획 종료 게이트                 # 문서에 없던 것을 spec `## 결정 사항`(제품·도메인)이나 plan `## 설계 결정`(설계)에, 발견이 없으면 체크만
├── 5. 계획 감사 질의                   # 이슈에 한 번, 기본값 없음. 위임 경로는 묻지 않고 건너뜀으로 처리
│   ├── 수행                            # 사용자가 계획 모델과 다른 벤더 모델로 issue-audit --plan → --response, 반영 결과가 다시 받는 조건에 맞으면 다시, 아니면 6단계. `계획 audit 모델` 행·`계획 감사` 줄 기록
│   ├── 건너뜀                          # `계획 audit 모델` 행·`계획 감사` 줄에 `생략`, 뒤 회차에서 다시 묻지 않음, 6단계로
│   └── 다시 받는 조건                  # AC·요구사항, `설계 결정`, `테스트 계획`(`확인` 칸 제외) 셋. 판별은 루프 기록 `계획 검증 커밋` 뒤 diff(`(미커밋 포함)`이면 diff 없이 바뀐 것으로 봄), 기존 AC 안의 Task 추가만으로는 받지 않음. 6단계나 Task 0에서 바뀐 것도 일반 Task 전에 다시 받음
└── 6. 이슈 본문 갱신 질의              # 대상: 이슈 본문에 없어 spec이 직접 쓴 AC가 있는 이슈. 아니면 summary `이슈 본문 갱신` 줄에 `대상 아님`. 위임 경로는 묻지 않고 거절과 같게 본문 유지(대상이면 `생략 · <AC 번호>`)
    ├── 대상 저장소                     # --create 4단계 규칙, 값은 작은따옴표 인용, gh 없으면 MCP 폴백(github.com 한정)
    ├── 기준 본문                       # 초안 직전 gh issue view --repo --json body > .ai/99_workspace/issue-<번호>-body-base.md, 조회 실패면 초안 안 씀
    ├── 초안                            # 기준 본문 + spec이 직접 쓴 AC 행(같은 번호·문장·묶음, `(R<n>)` 제외) → .ai/99_workspace/issue-<번호>-body.md 1회, 대화엔 경로·추가 AC 목록만. 기준 본문의 AC가 옮긴 AC와 다르면 spec을 먼저 맞추고, 번호가 겹치면 spec이 직접 쓴 AC에 다음 번호(`테스트 계획` AC 칸과 `판정 수단(사용자 결정)` 행의 번호도 따라 바꾸고 판정 수단 값은 그대로)
    ├── 실행 (승인 시만)                # 직전 재조회(mktemp) → cmp -s 기준 본문, 같을 때만 gh issue edit --repo --body-file, 다르거나 조회 실패면 미실행. 분기 결과를 rc로 받아 rm -f 뒤 블록 종료 코드로 반환, 편집 실패면 기록 없이 오류 보고·재시도 질의
    └── 기록                            # `갱신 · <AC 번호>` / `거절 · <AC 번호>`(거절하면 spec의 AC가 기준), spec AC 행은 그대로, 이후 Task 0
```

### 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant SK as issue-work/SKILL.md
    participant GH as gh

    Note over SK: 1. active/ 기존 이슈 디렉토리를 archive/로 이동
    Note over SK: 2. issue-workflow.md를 템플릿과 비교해 다르면 덮어쓰기
    SK->>GH: issue view --repo --json labels (3단계 전)
    GH-->>SK: 라벨 목록 (실패면 권장 없이 알림)
    Note over SK: agent-ready가 있으면 위임 경로 권장, 경로는 사용자가 정함
    opt 물을 것 있음 (검토 필요·해석의 갈림길, 5개씩, 질문마다 추천안과 이유)
        loop 답이 없는 질문이 남은 동안
            Note over SK: 3-1. 질문 단계 (답이 없는 질문을 다음 묶음에 먼저)
        end
    end
    Note over SK: 3-1. spec 목표·요구사항·연관 문서 후보 작성, 함께 해소 후보와 이슈 본문에 없는 결과는 따로 표시
    alt 기존 경로
        loop 수정 요청이 있는 동안
            Note over SK: 요구사항 승인 게이트 (spec 경로와 목표 한 줄·포함·제외·판정 수단 권장만 제시, 목록은 spec의 묶음대로 나눠 R 한 문장 그대로, 승인이 판정 수단 결정을 겸함)
        end
    else 위임 경로
        Note over SK: 승인 없이 3-2로, 판정 수단은 권장대로
    end
    Note over SK: 3-2. 이슈 본문 AC를 같은 묶음·문장·번호로 옮기고 R 표기
    opt 이슈 본문 AC가 대응하지 않는 R 있음 (AC 없는 이슈는 모든 R)
        Note over SK: spec이 AC를 다음 번호로 직접 작성
    end
    opt 운영 배포 뒤에만 판정되는 AC 있음
        Note over SK: 보고하고 배포 후 확인으로 옮길지 완화로 질의 (옮긴 뒤 머지 전 AC가 없는 R은 대체 AC 먼저 제안)
    end
    Note over SK: 3-2. 결정 사항(판정 수단 결정 행 포함), plan 테스트 계획(판정 수단 결정에 한정, 필요하면 설계 결정), summary 작성 (테스트 층 표가 있으면 따름)
    Note over SK: 4. 계획 종료 게이트 (문서에 없던 것을 결정 사항이나 설계 결정에 기록)
    alt 계획 감사 수행
        loop 반영 결과가 다시 받는 조건에 맞는 동안
            Note over SK: 사용자가 issue-audit --plan 실행, 리포트는 --response로 검토해 spec·plan 보정
        end
    else 건너뜀 (위임 경로는 묻지 않고 이쪽)
        Note over SK: summary 계획 audit 모델 행과 계획 감사 줄에 생략 기록
    end
    alt 6. 갱신 질의 대상 아님
        Note over SK: summary 이슈 본문 갱신 줄에 대상 아님
    else 위임 경로이고 대상
        Note over SK: 묻지 않고 이슈 본문 유지, spec의 AC가 기준, summary에 생략과 AC 번호
    else 대상 (spec이 직접 쓴 AC 있음)
        SK->>GH: issue view --repo --json body
        GH-->>SK: 기준 본문 (body-base.md에 저장)
        Note over SK: 기준 본문에 spec이 직접 쓴 AC 행만 더한 초안을 body.md에 1회 쓰고 경로·추가 AC 목록 제시
        alt 승인
            SK->>GH: issue view --repo --json body (실행 직전 재조회)
            GH-->>SK: 현재 본문
            alt 기준 본문과 같음
                SK->>GH: issue edit --repo --body-file body.md
                alt 편집 성공 (블록 종료 코드 0)
                    Note over SK: summary에 갱신과 AC 번호
                else 편집 실패
                    Note over SK: 기록하지 않고 오류 보고, 다시 시도할지 질의
                end
            else 다르거나 조회 실패
                Note over SK: 실행하지 않고 바뀐 본문으로 초안을 다시 만들어 다시 질의
            end
        else 거절
            Note over SK: 이슈 본문 유지, spec의 AC가 기준, summary에 거절과 AC 번호
        end
    end
    Note over SK: Task 0으로 진행 (진행 루프 흐름)
```

## Why

- 게이트 2건(계획 종료·구현 시작)의 근거는 `## 새 이슈 시작 시` 인용문에 있다. 문서를 쓴 주체와 읽는 주체가 다를 수 있고 세션이 바뀌면 전제가 유실된다.
- 3-1이 spec을 쓰기 전에 질문 단계를 거치고 답을 모두 받은 뒤 쓰는 결정, 질문의 답을 범위 안 해석(`결정 사항`)과 이슈 본문에 없는 결과(따로 표시한 R)로 나누는 기준은 [ADR 0032](../../50_adr/active/0032-issue-work-question-step.md).
- 한 문장 요구사항과 AC 행, `결정 사항`·`변경 이력`·`설계 결정`·`테스트 계획` 섹션, 계획 감사를 다시 받는 조건은 [ADR 0031](../../50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md).
- 검증 레벨 `[D]`·`[QD]`·`[ND]`의 정의와 강등 사유는 [ADR 0003](../../50_adr/active/0003-verification-levels-and-determinization.md)이며 레벨은 plan `테스트 계획`의 `레벨` 칸에 적는다. 계획·구현 테스트 관점 구분은 [ADR 0019](../../50_adr/active/0019-test-perspectives-and-task-level-placement.md). 테스트를 어느 층·러너·셸로 실행할지는 repo의 테스트 층 표가 정한다([ADR 0023](../../50_adr/active/0023-testing-principles-pair-and-consumer-skill-references.md)).
- 계획 종료·구현 시작 게이트와 `모델 기록` 표는 [ADR 0005](../../50_adr/active/0005-model-separation-gates.md). 계획 감사를 사용자가 타벤더 모델로 직접 수행하는 원칙은 [ADR 0004](../../50_adr/active/0004-cross-model-audit-and-response-gate.md). 요구사항 승인 게이트와 계획 감사 질의는 [ADR 0016](../../50_adr/active/0016-spec-requirements-layer-and-plan-audit.md). 함께 해소 후보와 해소 기재 시점은 [ADR 0018](../../50_adr/active/0018-ledger-proactive-review-and-resolve-timing.md).
- 이슈 본문·spec·PR이 같은 AC 번호를 쓰는 결정, 6단계 이슈 본문 갱신 질의(계획 감사 뒤·Task 0 전), 변경 통제 분류는 [ADR 0026](../../50_adr/active/0026-acceptance-criteria-across-issue-spec-pr.md). 이슈 본문 갱신은 외부 공개 행위라 [승인 게이트 정책](../../40_domain/policies/local/external-action-approval-gate.md)을 따르고, `gh` 인용·MCP 폴백 규칙은 [GitHub 연동 계약](../../30_contract/github-integration.md)을 따른다. 초안 파일을 승인 뒤 다시 대조하지 않는 구조는 원장 [K-0003](../../70_ledger/active/K-0003-approved-file-content-unverified.md)과 같다.
- AC에는 머지 전에 판정할 수 있는 결과만 쓰고 운영 배포 뒤의 확인은 이슈 본문 `## 배포 후 확인`으로 넘기는 결정, 운영 의존 AC의 정의, 3-2에서 완화로 질의하는 이유는 [ADR 0034](../../50_adr/active/0034-ac-judgment-timing-and-post-deploy-check.md). 이슈 본문 편집 직후 기록 전에 중단되면 재개할 때 같은 행을 다시 더할 수 있는 한계는 원장 [K-0072](../../70_ledger/active/K-0072-issue-body-edit-interrupted-before-record.md)(수용).
- 3-1에서 AC 판정 수단을 권장하고 사용자가 정하는 결정, `판정 수단(사용자 결정)` 행의 형식, `테스트 계획` 줄을 그 결정에 한정하는 규칙은 [ADR 0035](../../50_adr/active/0035-ac-judgment-method-recommendation-and-user-decision.md). 러너가 plan 템플릿의 기존 테스트 층 규칙 문구를 검사하지 않는 점은 원장 [K-0085](../../70_ledger/active/K-0085-issue-work-runner-misses-existing-test-layer-rule.md)(수용).
- 실제 spec의 요구사항 묶음 여부를 헬퍼로 판정하지 않는 것은 원장 [K-0030](../../70_ledger/active/K-0030-spec-requirements-ungrouped-check-absent.md)으로 수용했다.
- 3단계 전에 라벨로 위임 경로를 권장하고 사용자가 정하는 결정, 위임 경로가 건너뛰는 3-1 승인·5단계·6단계 질의, 라벨이 승인을 갈음하지 않는 이유는 [ADR 0037](../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md). 라벨 기준과 붙이는 결정은 [ADR 0036](../../50_adr/active/0036-issue-create-delegation-criteria-and-agent-ready-label.md).
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md)(질문 단계, 이슈 시작 절차, AC 옮기기·이슈 본문 갱신 질의·변경 통제, spec·plan·summary 구성, 게이트 15종 요약).
