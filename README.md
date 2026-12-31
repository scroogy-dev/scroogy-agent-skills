# scroogy-agent-skills

[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0)

개인적으로 사용할 [Agent Skills](https://agentskills.io/)를 모아두는 프로젝트입니다.

Agent Skills는 특정 벤더에 종속되지 않는 오픈 포맷으로, Claude Code, Codex, Antigravity, GitHub Copilot 등 다양한 AI 개발 도구에서 호환됩니다.

## Skill 목록

| Skill | 설명 |
|-------|------|
| [ai-workspace](./ai-workspace/) | `.ai/` 디렉토리 구조 초기화 및 갱신 (dev/doc 프로파일) |
| [ai-workspace-directory](./ai-workspace-directory/) | 멀티 repo 워크스페이스 루트의 로비 `.ai/AI-CONTEXT.md` 생성·재구성 (ai-workspace의 자매) |
| [code-map](./code-map/) | 소스코드 기능별 엔트리포인트·호출 흐름 또는 원본 문서 파일 지도를 `.ai/60_codebase/`에 색인 (SSoT 색인) |
| [context-harvest](./context-harvest/) | 소스코드 바깥의 What+Why를 수집·증류하여 `.ai/30_contract/`, `40_domain/`, `50_adr/` 문서 생성 |
| [context-save](./context-save/) | 대화 맥락을 `.ai/99_workspace/notes/`에 임시 저장 (세션 간 맥락 전달용) |
| [git-commit](./git-commit/) | Conventional Commits 규칙에 따른 커밋 메시지 작성 |
| [git-pr](./git-pr/) | PR 제목/메시지 작성 (첫 화면의 리뷰어 확인 요청·되돌리기·영향 범위·완료의 정의(AC) 대조, 비즈니스+테크 관점) 후 승인 게이트를 거쳐 정식/드래프트 PR 생성 (issue-work 위임 경로 이슈의 드래프트 PR만 승인 질의 없이 제출) |
| [git-pr-feedback](./git-pr-feedback/) | PR 리뷰 코멘트 수집·분류 후 항목별 의견 제시, 사용자 선택에 따라 답글 게시·코드 변경·원장 등재로 대응 |
| [git-qa](./git-qa/) | 배포 대상 PR에서 repo별 QA 체크리스트 생성 |
| [git-review](./git-review/) | 비즈니스/테크 리뷰 수행 |
| [git-review-context](./git-review-context/) | 리뷰 전 변경사항 사전 분석 |
| [git-review-quiz](./git-review-quiz/) | PR 변경의 배경·목적·변경 설명을 먼저 보여 주고 이해도를 문항으로 점검 (대화형·PR 댓글 게시, 대상별 로컬 md·HTML 산출) |
| [install-skills](./install-skills/) | repo의 skill을 5개 AI 도구 경로에 선택 설치 (self-install형, `--all`/`--clear`/`--self`) |
| [issue-audit](./issue-audit/) | 이슈 스펙(완료의 정의·결정 사항) 대비 구현을 독립 감사인 관점에서 검증(최종 감사). `--plan`은 구현 전 spec·plan을 이슈 본문(완료의 정의 AC 포함)·`.ai` 문서에 대조하는 계획 감사 |
| [issue-orchestrate](./issue-orchestrate/) | Orca bot이 이슈 작업을 워커에게 맡겨 조율할 때 따르는 규칙과 bot의 `SOUL.md`·공통 모델 파일 템플릿. 단계별 모델 선택과 쓸 수 있는지의 확인, 멈추는 시점, 대리 답변, 결정 기록, 완료 보고, 드래프트 PR 뒤의 리뷰 조율과 머지 요청을 정함 (조율하는 bot 전용, 워커는 issue-work를 따름) |
| [issue-work](./issue-work/) | 이슈 등록(`--create`)과 이슈 단위 스펙/계획/요약 관리, 계획·검증·구현 루프 진행 워크플로우. 시작하기 전에 진행 방식과 구현 모델을 추천하고 사용자가 고른 조건으로 진행 (즉시 수행, 자율 개발, 감사 포함, 드래프트 PR까지 위임). 이슈마다 고르면 다른 벤더 도구로 감사를 자동 호출하고 기본값대로 결정. 작업 도중 조건이나 모델이 바뀌면 남은 작업을 다시 판단하고 유효한 검증 결과를 이어 씀 |
| [readme-sync](./readme-sync/) | 프로젝트 분석 후 README.md 생성/재작성 |

## Skill 간 관계

```
ai-workspace (디렉토리 스캐폴딩)
├── ai-workspace-directory ← 워크스페이스 루트의 로비 .ai/AI-CONTEXT.md 라우터, ai-workspace의 자매
├── code-map            ← .ai/60_codebase/ 활용, context-harvest와 쌍
├── context-harvest     ← .ai/30_contract/, 40_domain/, 50_adr/ 활용, code-map과 쌍
├── context-save        ← .ai/99_workspace/notes/ 활용, issue-work --resume로 자동 로드
├── git-commit          ← 독립 사용 가능
├── git-pr              ← git-commit 규칙 참조, .ai/ 문서 활용, issue-audit 최종 감사 리포트(교차 감사를 생략한 위임 이슈는 issue-work AC 판정 실행 기록)로 완료의 정의 대조
├── git-pr-feedback     ← git-pr 제출 후 단계, git-commit 규칙 참조, .ai/70_ledger/ 등재
├── git-qa              ← git-pr 참고, 독립 사용 가능
├── git-review          ← .ai/ 문서 활용
├── git-review-context  ← .ai/ 문서 활용, git-review와 함께 사용 가능
├── git-review-quiz     ← .ai/ 문서 활용, git-review와 독립
├── issue-audit         ← issue-work 스펙 활용, .ai/ 문서 활용, .ai/70_ledger/ 대조
├── issue-orchestrate   ← issue-work·issue-audit·git-pr·git-pr-feedback 필수, Orca의 orchestration 스킬 필수, PR 감시에 Orca의 orca-cli 스킬 사용
├── issue-work          ← .ai/90_issues/ 활용, .ai/70_ledger/ 등재
└── readme-sync         ← 독립 사용 가능
```

`issue-orchestrate`를 뺀 모든 관계는 **권장(약한 의존)**이며, 각 skill은 단독으로도 사용할 수 있습니다.
`issue-orchestrate`는 다른 skill의 절차를 조율하므로 위에 필수로 적은 skill이 모두 설치되어 있어야 합니다. `orca-cli`는 PR 감시에만 쓰는 권장 skill이며, 없으면 PR 감시를 걸 수 없습니다.
`git-review`와 `git-review-context`는 함께 쓸 수 있지만 호출 의존 관계는 없습니다.

## 설치 방법

[install-skills](./install-skills/) skill을 사용하여 원하는 skill을 Claude Code·Agents·Antigravity·Codex·Junie 경로(`~/.claude/skills/` 등 5개)에 선택 설치할 수 있습니다.

최초 1회, 이 저장소 루트에서 install-skills 자신을 홈에 설치합니다 (self-install 부트스트랩):

```
/install-skills --self
```

이후에는 어느 스킬 repo 루트에서든 복제본 없이 실행할 수 있습니다:

```
/install-skills
```

### issue-work 문서 구조가 바뀐 버전으로 올릴 때

issue-work·issue-audit·git-pr은 #145부터 새 구조의 이슈 본문·spec·plan·summary만 읽습니다 (완료의 정의가 AC 행, plan에 테스트 계획, summary에 루프 기록).

- 진행 중인 옛 구조 이슈가 있으면 그 이슈를 마친 뒤에 세 스킬을 함께 재설치합니다.
- 새 버전을 설치한 뒤에 시작하는 이슈부터 새 구조를 씁니다.

## 라이선스

이 프로젝트는 [Apache License 2.0](./LICENSE)에 따라 라이선스가 부여됩니다.

- 상업적 이용, 수정, 배포, 특허 사용, 개인 사용이 자유롭게 허용됩니다.
- 수정된 파일에는 변경 사항을 명시해야 합니다.
- 원본의 [NOTICE](./NOTICE) 파일을 배포 시 포함해야 합니다.
- 소스 파일 헤더 템플릿은 [LICENSE_HEADER.txt](./LICENSE_HEADER.txt)를 참고하세요.

### 개인 저작물 고지

이 프로젝트는 **scroogy-dev**의 개인 저작물입니다. 특정 기업이나 조직의 업무와 무관하게, 개인적인 목적으로 개발 및 관리되고 있습니다.

```
Copyright 2026 scroogy-dev (scroogy@swtest.co.kr)
```
