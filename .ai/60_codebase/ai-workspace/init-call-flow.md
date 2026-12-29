---
last_synced: 2026-12-22
source_hash: 8007c1c
status: current
---

# ai-workspace init 호출 흐름

## What

`.ai/`가 없거나 사용자가 init을 고른 repo에 `templates/`를 복사해 `.ai/` 구조와 `AI-CONTEXT.md`를 새로 만든다. 기존 `.ai/`는 사용자 관리 파일까지 전부 지운다.

## How

```
ai-workspace/SKILL.md
├── 1단계: 프로파일 확인
│   └── scripts/check-context.sh --profile <AI-CONTEXT.md> [dev|doc]   # 값 출력·exit 0, 물어야 하면 `질의:` 사유·exit 1이라 사용자 선택, exit 2면 중단. 파일 변경 없음
├── 2단계: 모드 결정                   # .ai/ 없음이면 init, 있으면 init·update 질의 (init은 전체 덮어쓰기 경고)
├── init-0단계: 멀티/단독 자동 판정    # [ -f ../.ai/AI-CONTEXT.md ], 사용자에게 묻지 않음 (CoC)
├── init-1단계: 파일 복사
│   ├── rm -rf .ai                     # 전체 초기화, GNU cp 중첩 복사 회피 겸함
│   ├── cp -r templates/shared/.ai/    # 공통 골격: 10_rules 공통 4종, 각 index.md, 70_ledger/ledger-entry-template.md, .gitkeep
│   ├── cp -r templates/<profile>/.ai/*   # AI-CONTEXT.md(`profile` 행은 그 프로파일 값, dev는 규칙 표 testing-principles.md·ide-tools.md 행, doc은 원본 문서 선언·ssot_dir·publish 행), dev 전용 architecture.md·coding-convention.md·testing-principles.md(버전 고정)·testing-principles-local.md(빈 `## 감사 호출` 절 포함)·ide-tools.md(버전 고정), doc 전용 document-convention.md(문서 규약 골격 H2 4칸)
│   └── sed "> last updated: YYYY-MM-DD"  # date +%Y-%m-%d 로 치환
└── init-2단계: 완료 보고              # 생성 트리, domain·keywords 입력 요청(doc은 ssot_dir도), multi면 상위 안내도 Repos 행 동기화 권유, solo면 단독 repo 명시
```

### 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant SK as ai-workspace/SKILL.md
    participant CC as scripts/check-context.sh
    participant RM as rm
    participant CP as cp
    participant SED as sed

    SK->>CC: 1단계 --profile AI-CONTEXT.md 인자
    alt 정해짐
        CC-->>SK: 값 출력, exit 0
    else 물어야 함
        CC-->>SK: 질의 사유 출력, exit 1
        Note over SK: 사용자에게 dev·doc 선택 요청, 내용으로 추정하지 않음
    end
    alt .ai/ 없음
        Note over SK: 2단계 init 모드로 진행
    else .ai/ 있음
        Note over SK: 2단계 init·update 선택 질의, init은 전체 덮어쓰기 경고
    end
    Note over SK: init-0단계 ../.ai/AI-CONTEXT.md 존재로 multi·solo 자동 판정(질의 없음)
    SK->>RM: rm -rf .ai
    SK->>CP: templates/shared/.ai/ 공통 골격 복사
    SK->>CP: templates/프로파일/.ai/ 전용 파일 복사
    SK->>SED: last updated 자리표시자를 실행일로 치환
    alt multi
        Note over SK: init-2단계 보고, 상위 안내도 Repos 행 동기화 권유
    else solo
        Note over SK: init-2단계 보고, 단독 repo 명시
    end
```

## Why

- 설계 근거는 `ai-workspace/SKILL.md` `### 설계 원칙`에 작성자가 기재했다. SSoT는 안내도 본문 2번째 줄의 선언이 정하고(dev 소스 코드, doc 원본 문서), 멀티·단독은 CoC로 런타임 판정, 멀티면 `## 프로젝트 도메인` 표를 상위 안내도 `Repos` 행과 1:1 동기화한다.
- 판정 결과를 `AI-CONTEXT.md` 본문에 적지 않는 이유는 `### init-0단계`의 인용문에 있다. 클론 환경마다 부모 디렉토리가 달라 정적 기재는 거짓이 된다.
- 자매 스킬 ai-workspace-directory와의 역할 분담은 `## 이 구조와 함께 사용 가능한 skill`에 있다.
- 명세: [.ai 작업공간과 안내도 요건](../../40_domain/specs/ai-workspace.md)(init 전체 초기화, dev/doc 프로파일, `.ai/` 읽기 우선순위).
- 정책: [SSoT 원칙과 안내도 라우터](../../40_domain/policies/local/ssot-and-router-principle.md)(멀티/단독 CoC 런타임 판정, 판정 결과 미기재의 근거 #5).
- 배포 골격의 결정: `70_ledger/` index·항목 템플릿은 [ADR 0007](../../50_adr/active/0007-tech-debt-ledger-location-and-structure.md), `writing-principles.md` 버전 고정 배포는 [ADR 0008](../../50_adr/active/0008-writing-principles-ssot-distribution.md). doc 전용 `document-convention.md`와 `writing-principles.md` 1.2.0의 위임 줄은 [ADR 0020](../../50_adr/active/0020-doc-ssot-original-documents-and-publishing-deferred.md). dev 전용 `testing-principles.md`·`testing-principles-local.md` 쌍과 dev 템플릿 규칙 표 행은 [ADR 0023](../../50_adr/active/0023-testing-principles-pair-and-consumer-skill-references.md). IDE 도구 우선 규칙 `ide-tools.md`를 배포하지 않는 결정은 [ADR 0042](../../50_adr/active/0042-ide-tools-rule-removal-and-reintroduction-condition.md). `profile` 행과 1단계 프로파일 결정 규칙은 [ADR 0028](../../50_adr/active/0028-ai-workspace-owned-sections-and-profile-row.md).
