---
last_synced: 2026-12-28
source_hash: d599f18
status: current
---

# issue-work --response 호출 흐름

## What

교차모델 audit 리포트(최종 감사·계획 감사)를 검토해 피드백을 먼저 제시하고, 항목별 승인을 받은 뒤 승인분만 반영한다. 스펙 결속이 `없음`인 중간(MEDIUM) 발견만 묶음으로 한 번에 승인받는다. 최종 감사 리포트에서는 결정만 받고 소스를 고치지 않으며, 반영으로 정한 발견은 다음 회차가 고친다([진행 루프 흐름](loop-call-flow.md)). 계획 감사 리포트의 승인분은 spec·plan에 바로 반영한다. 이관은 원장 `.ai/70_ledger/`로 고정한다. 감사 실행 방식이 `자동 호출`인 이슈는 항목별 승인을 묻지 않고 [진행 루프 흐름](loop-call-flow.md)의 `감사 자동 호출`대로 결정하며, 기록과 등재 형식은 이 흐름의 5단계를 쓴다.

## How

```
issue-work/SKILL.md `### --response`
├── 1. 리포트 확보          # 인자 경로 또는 .ai/99_workspace/issue-<번호>-audit-report.md·-plan-audit-report.md 자동 탐색, 여러 개면 선택, 없으면 중단. 직접 실행한 감사는 검토하기 전에 감사 모델의 벤더를 작성 모델의 모든 벤더와 견주고(`재평가와 인계`의 `지킬 조건`), 겹치거나 읽을 수 없으면 쓰지 않음
├── 2. 피드백만 제시        # 1단계 발견(최종 감사는 DoD·결정 사항 대조, 계획 감사는 요구사항·DoD 대조)과 2단계 발견 분리, 같은 결함이 양쪽에 있으면 1단계 1건으로 병합, 위험도는 축 근거를 검토해 매트릭스로 재산출, 파일 수정 금지
│   ├── 스펙 결속 의견       # 의견과 근거만, 값은 사용자만 바꿈. 빈칸도 대신 채우지 않음
│   └── 변경 전부터 있던 결함 의견   # 최종 감사 리포트만: 성립 여부·분류 의견, 분류는 사용자만 바꿈. 일반 발견으로 바꾸면 처리 방향 표로 옮기고 새 F- 번호 없이 `대응 발견`에 제목, 지표 제외
├── 3. 처리 방향 표         # 2단계는 등급별 기본값(HIGH 반영·MEDIUM 은 결속 `없음`이면 이관, 그 밖은 판단·LOW 이관·INFO 보류), 1단계 미해소 건수 명시
│   ├── 종류                # 최종 감사 리포트만: 발견의 원인 이름 칸, 같은 원인이 summary `종류별 발견`에 있으면 그 이름, 승인 질의에서 사용자가 고칠 수 있음
│   ├── 스펙 결속 칸         # 리포트 값 그대로, 1단계 발견과 값이 없는 발견은 `-`
│   └── 변경 전부터 있던 결함 표   # 처리 방향 표와 따로, 등급·제목·의견
├── 4. 항목별 승인 질의     # 순서 게이트: 1단계 FAIL·PARTIAL 미해소 0건 전에는 2단계 질의 금지, LOW 는 명시 승격 없이 보정 루프 제외 (자동 호출 이슈는 질의 없이 자동 결정, 기본값이 없으면 멈춤)
│   ├── 묶음 승인            # MEDIUM·결속 `없음`을 다른 2단계 발견보다 먼저 한 번에. 1단계로 병합한 항목 제외, 방향·결속을 바꾼 항목은 묶음에서 뺌, 전체 거절이면 항목별로
│   └── 변경 전부터 있던 결함 질의   # 2단계 질의를 마친 뒤 결함마다 원장에 올릴지, 기본값 없음, 거절한 결함도 다시 나오면 다시 물음
└── 5. 승인분만 반영
    ├── 최종 감사 리포트     # 결정만, 소스 수정 없음. 반영분은 다음 회차 계획 수립에서 plan Task로 → 구현 단계에서 고침
    │   ├── 종류 기록        # summary `종류별 발견`에 종류·발견·루프 회차, `고친 Task`는 반영이면 다음 회차에 Task를 더할 때, 이관·보류면 이때 `이관 K-<번호>`·`보류`
    │   └── 지표             # 발견이 나온 Task 블록 `audit 발견`에 건수. `보정 반영`은 고친 Task를 마칠 때 같은 블록에, 고친 Task의 `대응 발견`에는 발견 번호
    ├── 계획 감사 리포트     # 승인분을 spec·plan에 보정 (R 이 바뀌면 3-1 승인 게이트 재수행), `계획 감사` 줄에 `수행 · 발견 N건 · 보정 N건` (Task 지표에 세지 않음) 자동 호출 이슈는 고치기 전에 변경 통제로 분류해 구체화만 고치고 `자동 결정` 표에 적음
    └── 원장
        ├── 신규 등재        # .ai/70_ledger/ledger-entry-template.md → active/K-<번호>-<slug>.md, index.md 갱신, 수용 사유·재검토 조건 필수
        ├── 변경 전부터 있던 결함 등재   # 승인분만 같은 형식으로, 출처 `이슈 #N (최종 감사 <n>차, 변경 전부터 있던 결함)`, 거절 기록 없음, 지표·`종류별 발견` 제외
        ├── 기등재 재제기    # 계속 수용(재검토 이력 추가) / 승격(이슈 #N, archive/) / 해소(PR #N, archive/), 새 번호 없음
        ├── 원인 소멸 종결   # 승인분 보정으로 원인이 사라진 active/ 항목을 해소로 archive/
        ├── 해소 기재 시점   # 최종 감사의 해소는 고친 Task를 마친 뒤. PR 있으면 기재, 없으면 미확정·재검토 이력만 남기고 git-pr 생성 후 기재로 (승격은 대상 아님)
        │   ├── git config branch.<작업 브랜치>.remote   # PR 유무 조회는 이슈 완료 시 원장 해소 기재와 같음, 원격 URL을 [호스트/]소유자/저장소로 읽어 대상 저장소 확정
        │   └── gh pr list --repo '<대상 저장소>' --head '<작업 브랜치>' --state open --json number   # 대상 저장소 확정·조회 실패나 PR 2개 이상이면 PR 없음 경로
        └── 옮긴 뒤 링크 갱신   # 승격·이번에 반영·원인 소멸 종결로 archive/에 옮긴 항목만, 이슈 완료 시 원장 해소 기재의 들어오는 링크 갱신을 같이 수행 (미확정으로 active/에 둔 항목 제외)
            └── scripts/check-ledger-links.sh '.ai'   # 끊긴 원장 링크 1행씩·exit 1
```

### 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant SK as issue-work/SKILL.md
    participant GIT as git
    participant GH as gh
    participant CL as check-ledger-links.sh

    Note over SK: 1. 리포트 확보 (인자 경로 또는 자동 탐색, 여러 개면 선택)
    alt 리포트 없음
        Note over SK: 사실을 알리고 중단
    else 리포트 있음
        Note over SK: 직접 실행한 감사는 검토 전에 벤더 확인, 겹치거나 읽을 수 없으면 쓰지 않는 리포트로 보존하고 알림
        Note over SK: 2. 피드백만 제시 (1단계·2단계 분리, 매트릭스로 위험도 재산출, 스펙 결속·변경 전부터 있던 결함은 의견만, 파일 수정 금지)
        Note over SK: 3. 처리 방향 표 (1단계 상단, 2단계는 등급과 스펙 결속의 기본 제시값, 이관은 원장, 최종 감사는 종류 칸, 변경 전부터 있던 결함은 따로)
        Note over SK: 4. 항목별 승인 질의 (1단계 미해소 0건 뒤에 2단계 질의)
        Note over SK: 2단계는 결속 없는 중간(MEDIUM) 묶음 승인 먼저, 나머지 항목별, 끝으로 변경 전부터 있던 결함의 원장 질의
        alt 5. 최종 감사 리포트
            Note over SK: 결정만 받음 (소스 수정 없음), 종류별 발견과 audit 발견 기록
            Note over SK: 반영분은 다음 회차 계획 수립에서 Task로, 보정 반영은 고친 Task를 마칠 때 기록
        else 계획 감사 리포트
            Note over SK: 승인분을 spec·plan에 보정, 계획 감사 줄에 건수 기록
        end
        Note over SK: 이관 항목과 승인한 변경 전부터 있던 결함은 원장 신규 등재, 기등재 재제기는 기존 K 항목 갱신
        opt 해소로 종결할 원장 항목 있음 (재제기 반영·원인 소멸, 최종 감사는 고친 Task를 마친 뒤)
            SK->>GIT: config branch.(작업 브랜치).remote
            GIT-->>SK: 작업 브랜치의 원격
            Note over SK: 원격 URL에서 대상 저장소 확정
            SK->>GH: pr list --repo 대상 저장소 --head 작업 브랜치 --state open --json number
            GH-->>SK: 열린 PR 번호 목록
            alt PR 1개
                Note over SK: 해소(PR 번호) 기재, archive/로 이동
            else PR 없음·확정 실패·조회 실패·2개 이상
                Note over SK: 미확정, active/에 두고 재검토 이력만 남김 (git-pr 생성 후 기재)
            end
        end
        opt archive/로 옮긴 항목 있음 (승격·재제기 반영·원인 소멸)
            Note over SK: 들어오는 링크 갱신
            SK->>CL: .ai
            alt 끊긴 원장 링크 있음
                CL-->>SK: exit 1, 끊긴 링크 1행씩
            else 0건
                CL-->>SK: exit 0
            end
        end
    end
```

## Why

- 근거는 `### --response` 동작 2~5항에 있다. 등급을 직접 고치면 매트릭스가 걷어낸 재량이 되살아나고, 이관 목적지를 원장으로 고정해야 사유 없는 무한 보류를 막으며, 재검토 조건이 없으면 같은 발견이 매 감사마다 신규로 올라온다.
- 최종 감사 리포트에서 소스를 고치지 않고 결정만 받는 절차와 발견의 종류를 이 단계에서 붙이는 결정은 [ADR 0031](../../50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md).
- 등급별 기본 처리 표의 값은 `issue-audit/SKILL.md` 등급별 기본 처리 기준을 따른다.
- 원장 [K-0013](../../70_ledger/active/K-0013-issue-work-pr-lookup-fork-same-branch.md): 해소 기재의 PR 유무 조회가 head 저장소를 대조하지 않아 같은 브랜치명의 포크 PR을 고를 수 있다(수용).
- 원장 [K-0094](../../70_ledger/active/K-0094-issue-work-runner-misses-summary-fix-title-rule.md): 러너가 summary 템플릿의 `대응 발견` 제목 기록 안내를 검사하지 않는다(수용).
- 자동 호출 이슈가 항목별 승인 대신 기본값대로 결정하고 등급·스펙 결속·분류를 바꾸지 않는 결정은 [ADR 0039](../../50_adr/active/0039-issue-work-audit-auto-call.md).
- 직접 실행한 감사의 리포트도 검토하기 전에 벤더를 확인하는 결정은 [ADR 0041](../../50_adr/active/0041-issue-work-reevaluation-and-handoff.md).
- 원장 형식은 ai-workspace가 배포하는 `ledger-entry-template.md`이며 git-pr-feedback과 공유한다([대응 흐름](../git-pr-feedback/respond-call-flow.md)).
- 명세: [이슈 단위 작업 워크플로우 요건](../../40_domain/specs/issue-workflow.md). 피드백 먼저·항목별 승인과 묶음 승인(#170)·1단계 우선 순서 게이트·지표 누적 규칙은 [ADR 0004](../../50_adr/active/0004-cross-model-audit-and-response-gate.md), 등급별 기본 처리와 중간(MEDIUM)의 결속 조건은 [ADR 0006](../../50_adr/active/0006-risk-matrix-and-treatment.md), 원장을 이관 목적지로 고정한 결정과 상태 행렬은 [ADR 0007](../../50_adr/active/0007-tech-debt-ledger-location-and-structure.md), 해소 기재 시점은 [ADR 0018](../../50_adr/active/0018-ledger-proactive-review-and-resolve-timing.md), 옮긴 뒤 들어오는 링크 갱신과 끊긴 원장 링크 검사 헬퍼는 [ADR 0021](../../50_adr/active/0021-ledger-archive-move-link-update.md), 계획 감사 리포트 보정과 R 변경 시 승인 게이트 재수행은 [ADR 0016](../../50_adr/active/0016-spec-requirements-layer-and-plan-audit.md).
