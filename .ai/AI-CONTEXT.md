# AI-CONTEXT.md

> last updated: 2026-12-28
> SSoT: 소스 코드. 이 파일은 안내도일 뿐 진실의 원천이 아니다.

이 파일은 AI 어시스턴트를 위한 프로젝트 가이드입니다.
사람을 위한 안내는 프로젝트 루트의 [README.md](../README.md)를 참고하세요.

---

## 프로젝트 도메인

| 항목 | 값 |
|------|----|
| domain | Claude Code·Codex 등 다양한 AI 도구에서 호환되는 Agent Skills 모음 저장소 |
| keywords | agent skills, agentskills, claude code, codex, ai-workspace, ai 협업 가이드, skill 모음 |
| profile | dev |

> `domain`/`keywords`는 단독/멀티 여부와 무관하게 에이전트 진입 단서로 유지한다. 상위 워크스페이스 안내도(`../.ai/AI-CONTEXT.md`) 존재 여부는 런타임에 자동 판정한다 (CoC).

---

## 프로젝트 목적

개인적으로 사용하는 [Agent Skills](https://agentskills.io/)를 만들고 관리하는 저장소입니다.
Agent Skills 오픈 포맷을 따르며, Claude Code, Codex 등 다양한 AI 도구에서 호환됩니다.

---

## 프로젝트 규칙

1. **최소 변경 원칙** — 요청된 범위만 수정합니다. 불필요한 리팩토링, 주석 추가를 하지 않습니다.
2. **기존 패턴 준수** — 새 스킬 추가 시 기존 스킬 구조를 따릅니다.
3. **파일 생성 최소화** — 꼭 필요한 파일만 만듭니다. 기존 파일 편집을 우선합니다.
4. **커밋 전 확인** — 명시적으로 요청받지 않으면 커밋하지 않습니다.

상세 규칙은 아래 파일에 있으며, "사용 시점"에 먼저 읽고 작업을 진행합니다.
**아래 규칙은 모든 작업(스킬 실행 포함)에 선행 적용됩니다.**

| 파일 | 설명 | 사용 시점 |
|------|------|----------|
| `.ai/10_rules/architecture.md`       | 프로젝트 아키텍처 방향     | 코드 작성·리뷰·아키텍처 변경 시 |
| `.ai/10_rules/context-loading.md`    | 작업 전 컨텍스트 확인 절차 | 코드·문서 작업 전 |
| `.ai/10_rules/file-change-policy.md` | 파일 변경 규칙             | 파일 추가·삭제 시 |
| `.ai/10_rules/ide-tools.md`          | IDE 도구 우선 규칙 (IntelliJ MCP 연결 시 심볼·호출 관계·이름 변경·수정 후 검증과 테스트·커버리지·로컬 서버·디버깅 실행은 IDE 도구 먼저, 표에 없는 작업은 기존 도구, 연결 실패·문서·문자열 검색은 grep, 빈 결과는 grep으로 재확인, `[D]`·회귀 판정은 러너 명령) | 코드 탐색·수정·실행 전 |
| `.ai/10_rules/testing-principles.md` | 테스트 실행 원칙 (층·수단·환경) | 테스트 작성·실행 시 |
| `.ai/10_rules/writing-principles.md` | 산출물 작성 원칙 (소스 코드 미적용) | 산출 문서·PR·이슈·리뷰 코멘트 작성 시 |

---

## 디렉토리 구조

<!--
주요 디렉토리와 파일의 역할을 설명하세요.
`.ai/`는 한 줄로만 표시합니다 (예: `├── .ai/  # AI 협업 가이드 (상세는 ".ai 디렉토리 구조" 섹션)`).
내부 구조는 별도 섹션이 다루므로, 여기서는 코드 트리 개관만 담습니다.
표현 순서는 같은 단계 내에서 **대소문자 무시 알파벳순**으로 정렬하되 **디렉토리를 파일보다 위**에 둡니다(IDE 기본 표시 순서). `.`로 시작하는 숨김 항목도 같은 알파벳순으로 처리하며 별도 위치에 두지 않습니다.
-->

```
.
├── .ai/                        # AI 협업 가이드 문서 (이 디렉토리)
├── ai-workspace/               # .ai 작업공간 관리 스킬
│   ├── references/             # 구버전 마이그레이션 참조 문서
│   ├── scripts/                # 멱등 보강 검사·프로파일 판정 헬퍼, 소유 파일·구간 동기화 헬퍼 (check-context.sh, sync-owned.sh)
│   ├── templates/              # 프로파일별 템플릿 (원장 index 골격·항목 템플릿 포함)
│   └── tests/                  # 헬퍼 테스트(검사·프로파일 판정·소유 구간 동기화)·문서 구조 검사 + IDE 도구 목록 대조 헬퍼(check-ide-tool-list.sh)와 도구 이름 목록 사본 + update-3 파일 정리·update-4 멱등 보강 fixture + local 템플릿 `## 감사 호출` 절 검사 (배포 제외)
├── ai-workspace-directory/     # 워크스페이스 로비 .ai/AI-CONTEXT.md 생성·재구성 스킬
│   ├── references/             # 표준 섹션 구조·SSoT 체크리스트·예시
│   ├── scripts/                # 로비 형식·분량 검사 헬퍼 (check-lobby.sh)
│   └── tests/                  # 검사 헬퍼 테스트 + 정상 로비 fixture (배포 제외)
├── code-map/                   # 코드베이스 색인 스킬
│   ├── references/             # 모드별(local/doc/global) 실행 절차
│   └── tests/                  # 원본 문서 색인 절차·0단계 골격 판정·시퀀스 다이어그램 규칙 구조 검사 + 모의 실행 fixture (배포 제외)
├── context-harvest/            # 외부 소스에서 What+Why 수집·증류 스킬
│   ├── templates/              # 30_contract, 40_domain, 50_adr 템플릿
│   └── tests/                  # 수집 필터·ADR 상태 줄 구조 검사 + 모의 실행 fixture (배포 제외)
├── context-save/               # 대화 맥락 임시 저장 스킬
│   └── templates/              # 노트 템플릿
├── git-commit/                 # 커밋 메시지 작성 스킬
│   ├── scripts/                # 커밋 메시지 규격 검증 헬퍼 (validate-message.sh)
│   └── tests/                  # 검증 헬퍼 테스트 (배포 제외)
├── git-pr/                     # PR 제목/메시지 작성·제출 스킬
│   ├── scripts/                # 제목 규격·제출 가드·원장 링크 검사 헬퍼 (validate-title.sh, verify-submit.sh, check-ledger-links.sh)
│   ├── templates/              # PR 본문 템플릿
│   └── tests/                  # 헬퍼 테스트 + PR 본문 구성(되돌리기·영향 범위·배포 후 확인 줄·신호 목록)·이슈 참조 표기(이슈 목록·헤더·제목의 다른 저장소 이슈)·승인 요약·완료의 정의 대조 근거·자체 검증 이슈·감사를 받은 위임 이슈·검증 뒤 변경·실행 증거·원장 링크 갱신 조항 구조 검사 + issue-work 세지 않는 변경 목록과의 사본 대조 + 검증 뒤 변경의 비교 명령을 임시 저장소에서 실행하는 검사 (배포 제외)
├── git-pr-feedback/            # PR 리뷰 코멘트 검토·대응 스킬
│   ├── scripts/                # push 직전 가드·원장 링크 검사 헬퍼 (verify-push.sh, check-ledger-links.sh)
│   └── tests/                  # 가드 헬퍼 테스트 (배포 제외)
├── git-qa/                     # 배포 QA 체크리스트 생성 스킬
│   ├── templates/              # QA 체크리스트 템플릿
│   └── tests/                  # 1단계 이슈 참조 수집·다른 저장소 이슈 표시·4단계 자동 테스트 표시·배포 후 확인 묶음 조항 구조 검사 (배포 제외)
├── git-review/                 # 리뷰 수행 스킬
│   ├── scripts/                # 위험도·상태·판정 산출, 저장소 대조, 브랜치 변경 수집 헬퍼 (classify-risk.sh, resolve-target.sh, collect-branch-changes.sh)
│   ├── templates/              # 리뷰 결과 템플릿
│   └── tests/                  # 헬퍼 테스트(산출·저장소 대조·브랜치 수집) + 대상 수집·코드 레벨·발견 처리·PR 본문 대조(되돌리기·영향 범위) 조항과 결과 템플릿 구조 검사 + git-pr 신호 목록 사본 대조 + 코드 레벨 검증 모의 실행 fixture (배포 제외)
├── git-review-context/         # 리뷰 전 사전 분석 스킬
│   └── templates/              # 리뷰 컨텍스트 템플릿
├── git-review-quiz/            # 리뷰 퀴즈 생성·진행 스킬
│   ├── scripts/                # 형식 검사·HTML 렌더 헬퍼, 브랜치 변경 수집 헬퍼 사본 (check-quiz.sh, render-quiz-html.sh, collect-branch-changes.sh)
│   ├── templates/              # 퀴즈 산출 md 템플릿·HTML 템플릿(CSS·JS 포함)
│   └── tests/                  # 헬퍼 테스트(형식 검사·렌더·브랜치 수집·git-review 원본 사본 대조·SKILL.md 조항 구조) + fixture (배포 제외)
├── install-skills/             # skill 선택 설치 스킬 (self-install형)
│   ├── references/             # Antigravity 레거시 판정 상세
│   ├── scripts/                # 결정적 설치 검증 헬퍼 (verify-install.sh)
│   ├── templates/              # 설치 결과 보고 형식
│   └── tests/                  # 검증 헬퍼 테스트 + SKILL.md 스니펫 스모크·삭제 명령 검사(`${변수:?}` 형태·빈 변수 실행)·공백 변형 입력 재실행 (배포 제외)
├── issue-audit/                # 이슈 감사 스킬
│   ├── scripts/                # 위험도·상태·판정 산출·발견 번호 계승·계획 추적성·AC 대조 헬퍼 (classify-risk.sh, next-finding-number.sh, check-plan.sh)
│   ├── templates/              # 감사 리포트 템플릿
│   └── tests/                  # 헬퍼 테스트(추적성·AC 대조의 새 구조 fixture 포함) + 리포트 템플릿·감사 조항(감사 대상 선택·감사 생략 표시·자동 호출의 실행 주체 예외·감사 모델 확인, AC·결정 사항 대조, 테스트 계획, 관점 3 범위, 판정 수단 결정 기준, 스펙 결속, 변경 전부터 있던 결함의 산출 제외 등) 구조 검사 + git-review 정의 사본 대조 (배포 제외)
├── issue-orchestrate/          # Orca bot의 이슈 작업 조율 스킬 (조율하는 bot 전용)
│   ├── templates/              # bot의 SOUL.md·공통 모델 파일·결정 기록·완료 보고서 템플릿
│   └── tests/                  # SKILL.md 조항·템플릿 구조 검사 + issue-work·git-pr의 이름과 절 제목 대조 + push 전 확인·변경 통계 명령을 임시 저장소에서 실행하는 검사 (배포 제외)
├── issue-work/                 # 이슈 단위 작업 워크플로우 스킬
│   ├── scripts/                # --clear 완료·경로 검사, 지표 집계, 원장 링크 검사 헬퍼 (check-clear.sh, summarize-metrics.sh, check-ledger-links.sh)
│   ├── templates/              # 이슈 작업 문서(spec·plan·summary·workflow)·이슈 본문 템플릿
│   └── tests/                  # 헬퍼 테스트 + 템플릿 5종과 SKILL.md 조항(진행 방식·시작 선택·즉시 수행·자체 검증·감사 자동 호출·재평가와 인계·재개와 정리·--create·AC 옮기기·변경 통제·본문 갱신 질의·진행 루프·판정 수단 권장과 기존 판정 실패 확인·AC 범위 점검·위임 가능 점검과 신호 사본·`agent-ready` 라벨 결정·등록·생성·`--response` 결속 기본값·묶음 승인·변경 전부터 있던 결함 질의 등) 구조 검사 + 질문 단계 조항의 구절·문장 목록 검사 + `--create` 단계 번호 참조 검사 + 감사 자동 호출의 커밋 명령과 검증 뒤 변경의 비교 명령을 임시 저장소에서 실행하는 검사 + plan 템플릿 Task N 게이트 명령 반례 회귀 테스트 (배포 제외)
├── readme-sync/                # README.md 생성/갱신 스킬
│   ├── references/             # 라이선스 세부 사양 (Q1=(a) 분기 전용)
│   └── templates/              # README 템플릿
└── README.md
```

---

## 스킬 목록

| 스킬 | 설명 |
|------|------|
| `ai-workspace` | `.ai` 작업공간 설치 및 갱신 (dev/doc 프로파일 지원) |
| `ai-workspace-directory` | 멀티 repo 워크스페이스 루트의 로비 `.ai/AI-CONTEXT.md` 생성·재구성 (`ai-workspace`의 자매) |
| `code-map` | 소스코드 기능별 엔트리포인트·호출 흐름 또는 원본 문서 파일 지도를 `.ai/60_codebase/`에 색인 (SSoT 색인) |
| `context-harvest` | 소스코드 바깥의 What+Why를 수집·증류하여 `30_contract/`, `40_domain/`, `50_adr/` 문서 생성 |
| `context-save` | 대화 맥락을 `.ai/99_workspace/notes/`에 임시 저장 (세션 간 맥락 전달용) |
| `git-commit` | Conventional Commits 규칙에 따른 커밋 메시지 작성 |
| `git-pr` | PR 제목/메시지 작성 (첫 화면의 리뷰어 확인 요청·되돌리기·영향 범위·배포 후 확인·완료의 정의(AC) 대조, 비즈니스+테크 관점) 후 승인 게이트를 거쳐 정식/드래프트 PR 생성 (issue-work 위임 경로 이슈의 드래프트 PR만 승인 질의 없이 제출) |
| `git-pr-feedback` | PR 리뷰 코멘트를 수집·분류하고 항목별 의견 제시 후 사용자 선택에 따라 답글 게시·코드 변경·원장 등재로 대응 |
| `git-qa` | 배포 대상 PR에서 repo별 QA 체크리스트 생성 |
| `git-review` | 비즈니스/테크 리뷰 수행 |
| `git-review-context` | 리뷰 전 변경사항 사전 분석 |
| `git-review-quiz` | PR 변경의 배경·목적·변경 설명을 먼저 정리하고 비즈니스·테크 문항을 만들어 대화형으로 풀거나 PR 댓글로 게시 (대상별 로컬 md·HTML 산출, 문항별 변경 위치 표시, 힌트·정답 접기) |
| `install-skills` | repo의 skill을 5개 AI 도구 경로에 선택 설치 (self-install형, `--all`/`--clear`/`--self`) |
| `issue-audit` | 이슈 스펙(완료의 정의·결정 사항) 대비 구현을 독립 감사인 관점에서 검증(최종 감사). `--plan`은 구현 전 spec·plan을 이슈 본문(완료의 정의 AC 포함)·`.ai` 문서에 대조하는 계획 감사 |
| `issue-orchestrate` | Orca bot이 이슈 작업을 워커에게 맡겨 조율할 때 따르는 규칙과 bot의 `SOUL.md`·공통 모델 파일 템플릿. 단계별 모델 선택과 쓸 수 있는지의 확인, 멈추는 시점, 대리 답변, 결정 기록, 완료 보고를 정함 (조율하는 bot 전용, 워커는 issue-work를 따름) |
| `issue-work` | 이슈 등록(`--create`)과 이슈 단위 스펙/계획/요약 관리, 계획·검증·구현 루프 진행 워크플로우. 시작하기 전에 진행 방식과 구현 모델을 추천하고 사용자가 고른 조건으로 진행 (즉시 수행, 자율 개발, 감사 포함, 드래프트 PR까지 위임). 이슈마다 고르면 다른 벤더 도구로 감사를 자동 호출하고 기본값대로 결정. 작업 도중 조건이나 모델이 바뀌면 남은 작업을 다시 판단하고 유효한 검증 결과를 이어 씀 |
| `readme-sync` | 프로젝트를 분석하여 README.md 생성 또는 최신화 (init/update 모드, individual/business 프로파일) |

---

## 스킬 작성 규칙

### SKILL.md 포맷

모든 스킬은 YAML 프론트매터와 마크다운 본문으로 구성됩니다.

```markdown
---
name: <skill-name>          # 스킬 식별자 (디렉토리명과 일치)
description: <한 줄 설명>   # AI 도구가 스킬 선택 시 참고하는 설명
---
```

### 명명 규칙

- 스킬 디렉토리명: `kebab-case`
- `name` 필드: 디렉토리명과 동일하게 유지

### 언어

- 사용자 대화 및 스킬 설명: **한국어**
- 코드, 파일명, 기술 용어: **영어**

### 스킬 독립성

각 스킬은 AI-CONTEXT.md에 의존하지 않고 단독 실행 가능해야 합니다.
다른 스킬의 절차를 조율하는 `issue-orchestrate`만 예외로 issue-work·issue-audit·git-pr을 필수로 둡니다 ([ADR 0040](50_adr/active/0040-issue-orchestrate-bot-coordination-skill.md)).
공통 규칙(`context-loading.md`)은 스킬 본문에서도 명시적으로 참조하되,
이미 컨텍스트에 적재되어 있으면 재로딩하지 않습니다.
스킬 본문에는 해당 스킬의 고유 참조·단계만 기재합니다.

### 결정화 판단

로직을 `scripts/`로 분리할지는 [`10_rules/architecture.md`의 `## 디자인 원칙`](10_rules/architecture.md)이 정합니다 (판단 체크리스트, 위치별 역할 분담, 예외, ADR 0001·검증 레벨과의 관계).

### 테스트 위치

결정적 헬퍼(`scripts/`)의 테스트는 `<skill>/tests/`에 함께 두며(테스트 데이터 중첩), `install-skills` 배포 시 제외됩니다 → 메커니즘은 [`install-skills/SKILL.md`](../install-skills/SKILL.md), 규칙 배경은 [ADR](50_adr/active/0001-skill-deterministic-helper-test-convention.md).

---

## .ai 디렉토리 구조

<!-- 이 구간은 ai-workspace update가 최신본으로 덮어씁니다. 직접 고치면 사라집니다. -->

디렉토리명 앞의 숫자는 AI가 문서를 읽는 우선순위를 나타냅니다.
숫자가 낮을수록 먼저 읽어야 하며, 상위 우선순위 문서가 하위 우선순위 문서보다 우선합니다.

```
.ai/
├── 10_rules/        # [1순위] AI 행위 규칙
├── 20_templates/    # 필요 시 참조하는 템플릿
├── 30_contract/     # [2순위] 소프트웨어 계약 (index.md로 선택적 참조)
├── 40_domain/       # [3순위] 비즈니스 도메인 (index.md로 선택적 참조)
│   ├── policies/    # common/ (공통 정책, 동기화 대상) + local/ (이 repo 고유 정책)
│   └── specs/       # 기능 명세
├── 50_adr/          # [4순위] 의사결정 기록 (index.md로 선택적 참조)
├── 60_codebase/     # [5순위] 소스코드 엔트리포인트·호출 흐름 색인 (index.md로 선택적 참조)
├── 70_ledger/       # [6순위] 수용한 기술부채·known issue 원장 (index.md로 선택적 참조)
├── 90_issues/       # 이슈 단위 작업 (active/ + archive/)
└── 99_workspace/    # AI 임시 작업공간
```

## 에이전트 운영 지침

<!-- 이 구간은 ai-workspace update가 최신본으로 덮어씁니다. 직접 고치면 사라집니다. -->

> 전제: 상위 디렉토리에 `.ai/AI-CONTEXT.md`가 있으면 이 repo는 멀티 워크스페이스의 일부, 없으면 단독 repo다. 별도 메타 명시 없이 자동 판정한다 (CoC).

### 진입 절차 (질의 → 답변)

1. **진입 경로 식별**
   - **상위 워크스페이스에서 진입한 경우** (상위 안내도를 먼저 읽고 이 repo로 들어옴): `## 프로젝트 도메인`의 `domain` / `keywords`가 상위 안내도 `Repos` 행과 일치하는지 확인한다.
   - **이 repo를 직접 열고 진입한 경우** (IDE가 이 repo 폴더만 연 상태):
     - `../.ai/AI-CONTEXT.md`가 존재하면 상위 워크스페이스의 일부다. 인접 repo가 필요한 질의면 그 경로로 거슬러 올라가 다른 repo를 참조한다.
     - `../.ai/AI-CONTEXT.md`가 없으면 단독 repo다. 이 안내도만으로 답변을 시작한다.
2. `.ai/10_rules/context-loading.md`를 먼저 적재하고, 질의 유형에 따라 `30_contract/index.md`(계약) → `40_domain/index.md`(도메인 본문/정책) → `50_adr/index.md`(결정 이력) → `60_codebase/index.md`(코드 진입점) → `70_ledger/index.md`(수용한 기술부채·known issue) 중 필요한 항목만 **선택 적재**한다.
3. 답변 직전 정보 충돌 시 우선순위: **소스 코드 > 이 repo 안내도 > 상위 워크스페이스 안내도**.

### 작성 규칙 (이 파일을 손볼 때)

- 도메인 본문은 `40_domain/`, 계약은 `30_contract/`, 결정 이력은 `50_adr/`, 코드 상세는 `60_codebase/`, 수용한 기술부채·known issue는 `70_ledger/`에 둔다. 이 파일에는 포인터만.
- `domain`/`keywords`를 바꾸면 상위 워크스페이스 안내도의 `Repos` 행도 같이 갱신한다 (멀티 워크스페이스의 일부일 때에 한함).

## Git 정책

<!-- 이 구간은 ai-workspace update가 최신본으로 덮어씁니다. 직접 고치면 사라집니다. -->

아래 skill이 설치되어 있으면 해당 skill의 지침을 따릅니다.

| Skill | 설명 | 사용 시점 |
|-------|------|----------|
| `/git-commit` | 커밋 메시지 규칙 | 커밋 생성 시 |
| `/git-pr` | PR 생성 규칙 | PR 생성 시 |
| `/git-pr-feedback` | PR 리뷰 코멘트 검토·대응 규칙 | PR 리뷰 코멘트 대응 시 |
| `/git-review-context` | 리뷰 전 변경사항 사전 분석 | 사용자 요청 시 |
| `/git-review` | 리뷰 수행 절차 | 리뷰 수행 시 |
| `/git-review-quiz` | PR 변경 이해도 문항 생성·진행 | 리뷰 전 이해도 점검 시 |

## 이슈 작업 워크플로우

<!-- 이 구간은 ai-workspace update가 최신본으로 덮어씁니다. 직접 고치면 사라집니다. -->

아래 skill이 설치되어 있으면 해당 skill의 지침을 따릅니다.

| Skill | 설명 | 사용 시점 |
|-------|------|----------|
| `/issue-work` | 이슈 등록(`--create`)과 이슈 단위 스펙/계획/요약 관리 | 이슈 등록·이슈 작업 시 |
| `/issue-audit` | 이슈 스펙 대비 구현 독립 감사, `--plan` 계획 감사 | 계획·구현 검증 시 |
