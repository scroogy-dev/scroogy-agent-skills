---
name: ai-workspace
description: 프로젝트의 .ai 디렉토리 구조와 repo 안내도 AI-CONTEXT.md를 초기화하거나 최신 구조로 갱신합니다. dev(개발) 또는 doc(문서) 프로파일을 선택할 수 있습니다. 개별 repo의 층(floor)을 담당하며, 멀티 repo 워크스페이스 루트의 로비는 자매 스킬 ai-workspace-directory가 담당합니다. .ai 디렉토리, AI-CONTEXT.md 갱신, 안내도, workspace 초기화 시 사용합니다.
---

## 개요

현재 프로젝트 루트에 `.ai/` 디렉토리와 AI 협업을 위한 기본 구조를 생성하거나 갱신합니다.
이 skill 디렉토리의 `templates/` 아래 파일을 기준으로 구성합니다.

### 설계 원칙

- **SSoT는 안내도의 선언이 정합니다.** `AI-CONTEXT.md` 본문 2번째 줄(H1 제목과 그 뒤 빈 줄 제외)의 `> SSoT: <값>.` 선언이 정하며, dev는 소스 코드, doc은 원본 문서(`## 프로젝트 도메인` 표 `ssot_dir` 아래 문서 파일)입니다. repo 안내도(`.ai/AI-CONTEXT.md`)는 라우터일 뿐 진실의 원천이 아닙니다.
- **컨벤션 우선 (CoC).** 멀티 repo는 `<상위 워크스페이스>/<repo>` 컨벤션으로만 지원합니다. 이 repo가 멀티 워크스페이스의 일부인지 단독 repo인지는 `<repo>/../.ai/AI-CONTEXT.md` 존재 여부로 **자동 판정**합니다. 별도 메타 필드(`building`/`lobby` 등)는 두지 않습니다 (YAGNI). 컨벤션을 벗어난 구조는 지원하지 않습니다.
- **상위 워크스페이스와의 도메인 동기화.** 멀티 워크스페이스의 일부인 경우 repo 안내도의 `## 프로젝트 도메인` 표(`domain`/`keywords`)는 상위 워크스페이스 안내도 `Repos` 표의 동일 path 행과 **1:1 동기화**됩니다 (`ai-workspace-directory`의 drift 메타 일치 검사 대상).

## 이 구조와 함께 사용 가능한 skill

- **ai-workspace-directory** (자매): 멀티 repo 워크스페이스 루트의 상위 안내도 `.ai/AI-CONTEXT.md`(로비) 생성·재구성. 상위 안내도의 `Repos` 표는 각 repo의 `path`/`domain`/`keywords`/`status`를 가지고, 본 스킬이 만드는 repo 안내도의 `## 프로젝트 도메인` 표(`domain`/`keywords`)와 **1:1 동기화 대상**입니다.
- **code-map**: SSoT 색인. 소스코드 기능별 엔트리포인트·호출 흐름 또는 원본 문서 파일 지도 (`.ai/60_codebase/` 활용)
- **git-commit**: Conventional Commits 규칙에 따른 커밋 메시지 작성
- **git-pr**: PR 제목/메시지 작성 (비즈니스+테크 관점, `.ai/50_adr/`, `.ai/30_contract/`, `.ai/40_domain/` 활용) 후 승인 게이트를 거쳐 정식/드래프트 PR 생성
- **git-pr-feedback**: PR 리뷰 코멘트 수집·분류 후 항목별 대응 (답글 게시·코드 변경·원장 등재). 수용한 지적을 `.ai/70_ledger/`에 등재하고, 코드 수정으로 원인이 사라진 기존 항목을 종결합니다.
- **git-qa**: 배포 대상 PR에서 repo별 QA 체크리스트 생성 (`.ai/99_workspace/` 활용)
- **git-review**: 비즈니스/테크 리뷰 수행 (`.ai/30_contract/`, `.ai/40_domain/` 활용)
- **git-review-context**: 리뷰 전 변경사항 사전 분석 (`.ai/99_workspace/` 활용)
- **git-review-quiz**: PR 변경에서 비즈니스·테크 문항을 만들어 대화형으로 풀거나 PR 댓글로 게시 (`.ai/30_contract/`, `.ai/40_domain/`, `.ai/99_workspace/` 활용)
- **issue-audit**: 이슈 스펙 대비 구현 독립 감사 (`.ai/30_contract/`, `.ai/40_domain/`, `.ai/50_adr/` 활용). `--plan`은 구현 전 spec·plan을 이슈 본문·`.ai` 문서에 대조하는 계획 감사입니다. `.ai/70_ledger/`의 기등재 항목을 대조해 이미 수용한 발견을 신규로 재보고하지 않습니다.
- **issue-work**: 이슈 단위 스펙/계획/요약 관리 (`.ai/90_issues/` 활용). `--response`로 감사 발견을 수용할 때와 이슈 완료 시 spec 제외 `보류` 항목을 승인받을 때 `.ai/70_ledger/`에 등재합니다. 원장 `index.md` 골격과 항목 템플릿(`ledger-entry-template.md`)은 둘 다 본 스킬이 배포합니다. 등재 주체가 issue-work·git-pr-feedback 둘이라 어느 한쪽 스킬에 두지 않습니다.

## 사용법

```
/ai-workspace [dev|doc]
```

- `dev`: 개발 프로젝트용 — 기술 스택, 코딩 컨벤션 섹션 포함
- `doc`: 문서 프로젝트용 — 기술 스택, 코딩 컨벤션 섹션 없음
- 프로파일을 생략하면 안내도의 `profile` 값을 쓰고, 값이 없거나 유효하지 않으면 사용자에게 선택을 요청합니다.

---

## 실행 절차

### 1단계: 프로파일 확인

`$ARGUMENTS`의 프로파일 인자와 안내도의 `profile` 행을 헬퍼로 대조해 이번 실행의 프로파일을 정합니다.

```bash
# <skill 디렉토리>는 이 SKILL.md가 있는 디렉토리. 실행 시 실제 경로로 바꿔 씁니다.
check='<skill 디렉토리>/scripts/check-context.sh'

"$check" --profile '.ai/AI-CONTEXT.md' '<인자, 없으면 생략>'
```

- **종료 코드 0**: 출력된 값을 이번 실행의 프로파일로 씁니다.
- **종료 코드 1**: 출력된 `질의:` 사유를 보여 주고 사용자에게 `dev` / `doc` 중 선택을 요청합니다. 답한 값을 이번 실행의 프로파일로 씁니다.
- **종료 코드 2**: 호출 오류입니다. 오류를 보고하고 중단합니다.

프로파일을 안내도나 프로젝트의 내용을 보고 추정하지 않습니다. 인자와 `profile` 값이 달라도 안내도 값을 자동으로 바꾸지 않습니다. 사용자가 바꾸기로 답하면 그 값이 update-4 `#### 표준 구간 최신화`에서 반영됩니다. `profile` 행이 둘 이상이면 사용자가 고른 값으로 update-4가 행을 하나로 정리합니다.

### 2단계: 모드 결정

`.ai/` 디렉토리 존재 여부에 따라 모드를 결정합니다.

- **없음** → [init 모드](#init-모드) 실행
- **있음** → 사용자에게 선택 요청
  - `init`: 기존 `.ai/`를 완전히 덮어씁니다.
  - `update`: 기존 내용을 최대한 보존하며 구조를 최신화합니다. → [update 모드](#update-모드) 실행

---

## init 모드

### init-0단계: 멀티/단독 repo 자동 판정 (CoC)

`<repo>/..`의 `.ai/AI-CONTEXT.md` 존재 여부로 자동 판정합니다. **사용자에게 묻지 않습니다** (컨벤션 우선).

```bash
[ -f ../.ai/AI-CONTEXT.md ] && echo "multi" || echo "solo"
```

| 결과 | 의미 | 이후 처리 |
|------|------|----------|
| `multi` | 멀티 워크스페이스의 일부 | init-2단계 보고에서 *"상위 안내도: `../.ai/AI-CONTEXT.md`"* 안내. `## 프로젝트 도메인`의 `domain`/`keywords`를 상위 안내도 `Repos` 행과 일치시키도록 사용자에게 권유. |
| `solo` | 단독 repo | init-2단계 보고에서 *"이 repo는 단독 repo입니다."* 안내. `## 프로젝트 도메인`은 단독 repo여도 유지 (에이전트 진입 단서). |

> **판정 결과는 사용자 보고에만 노출하고, `AI-CONTEXT.md` 본문에는 기재하지 않는다.** 판정은 런타임에 매번 `<repo>/../.ai/AI-CONTEXT.md` 존재 여부로 자동 수행하므로, 안내도에는 **판정 규칙만** 둔다 (CoC). 정적 결과("이 repo는 단독/멀티다")를 git-tracked 안내도에 직접 기재하면, 클론 환경마다 부모 디렉토리 구조가 달라 거짓이 될 수 있다.

### init-1단계: 파일 복사

이 스킬 파일의 위치(`SKILL.md`가 있는 디렉토리)를 기준으로 `templates/` 경로를 찾아 복사합니다.

```bash
SKILL_DIR="<이 SKILL.md가 위치한 디렉토리>"
PROFILE="<선택된 프로파일: dev 또는 doc>"

# 기존 .ai/ 제거 — init은 전체 초기화 (2단계 모드 선택의 경고 참조).
# GNU cp는 대상 디렉토리가 이미 있으면 .ai/.ai/로 중첩 복사하므로, 제거가 이식성 보장도 겸한다.
rm -rf .ai

# 공통 파일 복사
cp -r "$SKILL_DIR/templates/shared/.ai/" .ai/

# 프로파일별 파일 복사 (AI-CONTEXT.md + 프로파일 전용 10_rules 등)
cp -r "$SKILL_DIR/templates/$PROFILE/.ai/"* .ai/
```

빈 디렉토리에는 `.gitkeep` 파일이 포함되어 있습니다 (templates에서 복사됨).

프로파일별 전용 파일 예시:
- `dev` 전용: `.ai/10_rules/architecture.md`, `.ai/10_rules/coding-convention.md`, `.ai/10_rules/testing-principles.md`, `.ai/10_rules/testing-principles-local.md`, `.ai/10_rules/ide-tools.md`
- `doc` 전용: `.ai/10_rules/document-convention.md`

산출물 작성 원칙 두 파일, 테스트 실행 원칙 두 파일(dev 전용), IDE 도구 우선 규칙(dev 전용), 원장 항목 템플릿도 위 일괄 복사에 포함됩니다. 아래 구분은 update 모드의 복사 정책이며, init은 기존 `.ai/`가 있어도 사용자 관리 파일까지 전체를 덮어씁니다 (2단계 모드 선택의 경고 참조):
- `writing-principles.md`: 버전 고정 — `context-loading.md`와 동일하게 항상 최신본 덮어쓰기
- `writing-principles-local.md`: 사용자 관리 — `coding-convention.md`와 동일하게 update에서 없을 때만 복사
- `testing-principles.md` (dev 전용): 버전 고정 — `writing-principles.md`와 동일하게 항상 최신본 덮어쓰기
- `testing-principles-local.md` (dev 전용): 사용자 관리 — `writing-principles-local.md`와 동일하게 update에서 없을 때만 복사
- `ide-tools.md` (dev 전용): 버전 고정 — `testing-principles.md`와 동일하게 항상 최신본 덮어쓰기
- `70_ledger/ledger-entry-template.md`: 스킬 소유 — update-3에서 항상 최신본 덮어쓰기

#### last updated 치환

복사 직후 `.ai/AI-CONTEXT.md`의 첫 줄 `> last updated: YYYY-MM-DD` placeholder를 **스킬 실행 시점의 시스템 날짜**(`date +%Y-%m-%d`)로 치환합니다 (`ai-workspace-directory`와 동일 정책).

```bash
sed -i.bak "s/> last updated: YYYY-MM-DD/> last updated: $(date +%Y-%m-%d)/" .ai/AI-CONTEXT.md && rm .ai/AI-CONTEXT.md.bak
```

### init-2단계: 완료 보고

생성된 파일 목록을 트리 구조로 출력하고, 사용자에게 다음 안내를 제공합니다.

- init-0단계 자동 판정 결과(`multi` / `solo`) 요약. `multi`이면 상위 안내도 경로(`../.ai/AI-CONTEXT.md`)와 `## 프로젝트 도메인` 동기화 안내, `solo`이면 단독 repo임을 명시.
- `.ai/AI-CONTEXT.md`의 주석 처리된 섹션(`<!-- ... -->`)을 프로젝트에 맞게 채워주세요.
- `## 프로젝트 도메인` 표의 `domain` / `keywords` 두 행을 채워주세요 (단독 repo여도 유지). doc 프로파일은 `ssot_dir` 행도 채워주세요. 멀티 워크스페이스인 경우 상위 안내도 `Repos` 표의 동일 path 행과 1:1 일치시켜야 합니다.
- 이슈 작업 시 `issue-work` skill(`/issue-work`)을 사용하세요.

---

## update 모드

기존 `.ai/` 내용을 최대한 보존하면서 최신 구조로 맞춥니다.

### update-1단계: 10_rules/ 정리

이전 버전에서 설치된 파일 중 개별 skill로 분리된 파일을 제거하고, 새 규칙 파일을 복사합니다.
사용자가 작성한 파일(`architecture.md`, `coding-convention.md`, `document-convention.md`, `file-change-policy.md`, `writing-principles-local.md`, `testing-principles-local.md`)은 그대로 유지합니다.

```bash
# 10_rules/ 디렉토리 보장 — 모드 결정은 .ai/ 존재만 확인하므로 10_rules/ 누락 상태로도 update에 진입할 수 있음
mkdir -p .ai/10_rules

# skill로 분리되어 더 이상 10_rules에 포함되지 않는 파일 제거
rm -f .ai/10_rules/git-commit-policy.md
rm -f .ai/10_rules/git-pr-policy.md
rm -f .ai/10_rules/git-review-policy.md
rm -f .ai/10_rules/git-review-context-builder.md
rm -f .ai/10_rules/issue-workflow.md

# 공통 규칙 파일: 버전 고정이라 항상 최신본으로 덮어쓰기
# (writing-principles.md는 누락·구버전 여부와 무관하게 덮어쓰는 것이 멱등 보강 — 헤더의 버전 표기는 추적용)
cp "$SKILL_DIR/templates/shared/.ai/10_rules/context-loading.md" .ai/10_rules/context-loading.md
cp "$SKILL_DIR/templates/shared/.ai/10_rules/writing-principles.md" .ai/10_rules/writing-principles.md

# 사용자 작성 대상 파일: 없을 때만 빈 템플릿 복사 (있으면 사용자 내용 보존)
[ ! -f .ai/10_rules/file-change-policy.md ] && \
  cp "$SKILL_DIR/templates/shared/.ai/10_rules/file-change-policy.md" .ai/10_rules/file-change-policy.md
[ ! -f .ai/10_rules/writing-principles-local.md ] && \
  cp "$SKILL_DIR/templates/shared/.ai/10_rules/writing-principles-local.md" .ai/10_rules/writing-principles-local.md

# dev 프로파일 전용 (testing-principles.md·ide-tools.md는 버전 고정이라 항상 덮어쓰고, 나머지는 없을 때만 빈 템플릿 복사)
if [ "$PROFILE" = "dev" ]; then
  [ ! -f .ai/10_rules/architecture.md ] && \
    cp "$SKILL_DIR/templates/dev/.ai/10_rules/architecture.md" .ai/10_rules/architecture.md
  [ ! -f .ai/10_rules/coding-convention.md ] && \
    cp "$SKILL_DIR/templates/dev/.ai/10_rules/coding-convention.md" .ai/10_rules/coding-convention.md
  cp "$SKILL_DIR/templates/dev/.ai/10_rules/testing-principles.md" .ai/10_rules/testing-principles.md
  [ ! -f .ai/10_rules/testing-principles-local.md ] && \
    cp "$SKILL_DIR/templates/dev/.ai/10_rules/testing-principles-local.md" .ai/10_rules/testing-principles-local.md
  cp "$SKILL_DIR/templates/dev/.ai/10_rules/ide-tools.md" .ai/10_rules/ide-tools.md
fi

# doc 프로파일 전용 (없을 때만 빈 템플릿 복사)
if [ "$PROFILE" = "doc" ]; then
  [ ! -f .ai/10_rules/document-convention.md ] && \
    cp "$SKILL_DIR/templates/doc/.ai/10_rules/document-convention.md" .ai/10_rules/document-convention.md
fi

# doc 프로파일: 기존 architecture.md가 있으면 삭제하지 않고 유지
# (시스템 아키텍처 용도로 사용자가 직접 관리하는 경우가 있어 판단을 사용자에게 위임)
```

### update-2단계: 20_templates/ 정리

이전 버전에서 설치된 템플릿 파일(issue-work skill로 이관된 `issue-*-template.md` 등)을 제거합니다.

```bash
rm -rf .ai/20_templates/*
```

### update-3단계: 콘텐츠 디렉토리 구조 정비

`30_contract/`, `40_domain/`, `50_adr/`, `60_codebase/`, `70_ledger/`, `90_issues/` 각각에 대해 아래를 수행합니다.

#### 하위 디렉토리 구조 생성

정의된 하위 디렉토리가 없으면 생성합니다. 대상 디렉토리 자체가 없으면 함께 생성합니다. 새로 생성한 빈 디렉토리에는 `.gitkeep` 파일을 함께 생성합니다.

| 디렉토리 | 생성할 하위 구조 |
|---------|--------------|
| `30_contract/` | (하위 디렉토리 없음) |
| `40_domain/` | `specs/`, `policies/common/`, `policies/local/` |
| `50_adr/` | `active/`, `superseded/` |
| `60_codebase/` | (하위 디렉토리 없음) |
| `70_ledger/` | `active/`, `archive/` |
| `90_issues/` | `active/`, `archive/` |

#### 스킬 소유 파일·구간 최신화

하위 디렉토리를 만든 뒤, 기존 파일을 정리하기 전에 실행합니다.

```bash
# <skill 디렉토리>는 이 SKILL.md가 있는 디렉토리. 실행 시 실제 경로로 바꿔 씁니다.
sync='<skill 디렉토리>/scripts/sync-owned.sh'

"$sync" --dirs '<skill 디렉토리>/templates' '.ai'
```

| 대상 | 처리 |
|------|------|
| 각 디렉토리의 `index.md`, `40_domain/glossary.md` | 없을 때만 템플릿본을 복사합니다. 있으면 아래 두 `index.md`의 구간 외에는 바꾸지 않습니다. |
| `70_ledger/ledger-entry-template.md` | 실행마다 템플릿 최신본으로 덮어씁니다. |
| `50_adr/index.md` | `## 수명 주기`를 템플릿 최신본으로 교체합니다. 섹션이 없으면 파일 끝에 추가합니다. |
| `70_ledger/index.md` | 머리말(첫 `##` 제목 앞 구간)과 `## 수명 주기`를 템플릿 최신본으로 교체합니다. 섹션이 없으면 파일 끝에 추가합니다. |

구간 밖의 내용(ADR 파일 목록, 원장 항목 목록, 사용자가 추가한 섹션)과 구간 안의 템플릿에 없는 `###` 소제목은 바꾸지 않습니다.

지원하지 않는 형식이 대상 파일(위 두 `index.md`, update-4의 `AI-CONTEXT.md`)에 있으면 구간 경계를 정할 수 없어, 헬퍼는 그 파일을 바꾸지 않고 `실패:` 행에 형식 이름과 줄 번호를 적어 보고합니다. 코드 펜스 밖의 행을 보며 여는 행·닫는 행은 펜스 안으로 봅니다. HTML 주석 안의 행(주석 안 코드 펜스의 행 포함)도 감지하므로, 주석 안의 제목을 세지 않는 구간 판정과 범위가 다릅니다. 행은 줄 끝의 CR(Carriage Return, 행 복귀 문자)과 앞 공백 3칸까지를 뺀 뒤 봅니다. 줄 번호가 가장 작은 1건만 보고하고 같은 행에 둘 이상이면 목록의 앞 형식을 보고하므로, 고친 뒤 다시 실행하면 다음 것이 보입니다.

- `여러 백틱 코드 스팬 속 주석 표식`: 백틱 2개 이상으로 연 코드 스팬 안에 `<!--`·`-->`가 있는 행
- `탭 구분 제목`: `#` 1~6개 바로 다음이 탭인 행
- `Setext 제목`: `-`만 또는 `=`만으로 된 행이고, 바로 앞 행이 코드 펜스 밖의 빈 줄(공백·탭만 있는 행 포함)이 아닌 행
- `## 제목 뒤 # 제목`: 첫 `## ` 제목(코드 펜스·HTML 주석 밖)보다 뒤에 있는 `# 제목`이나 `#`뿐인 행

종료 코드 1이면 update를 계속하고 `실패:` 행을 update-5 보고에 싣습니다. 실패한 파일은 변경 전 내용 그대로 남습니다. 복구까지 실패하면 `실패:` 행에 백업 경로가 나옵니다. 종료 코드 2이면 이 호출을 중단하고 보고합니다.

`70_ledger/`처럼 나중에 추가된 디렉토리가 기존 설치본에도 전파되는 경로입니다.
원장 항목 템플릿을 여기서 배포하는 이유는 등재 주체가 issue-work·git-pr-feedback 둘이기 때문입니다.
한쪽 스킬에 두면 다른 쪽이 그 스킬 설치를 전제하게 되고, 양쪽에 두면 형식이 이중화됩니다.

#### 기존 파일 정리

각 디렉토리 바로 아래에 파일이 있으면 내용과 파일명을 분석하여 적절한 하위 디렉토리로 이동합니다.

**이동 제외 — 루트 상주 파일:** 템플릿 골격이 디렉토리 루트에 배포하는 파일(각 디렉토리의 `index.md`, `40_domain/glossary.md`, `70_ledger/ledger-entry-template.md`)은 이동·`legacy/` 대상에서 제외하고 루트에 그대로 둡니다. 이 파일들은 항목이 아니라 디렉토리의 진입점이라, 아래 판단 기준을 그대로 적용하면 판정 앵커·키워드가 없다는 이유로 하위 디렉토리나 `legacy/`로 밀려 `context-loading.md`가 가리키는 공통 진입점이 깨집니다.

**이동 판단 기준:**

| 디렉토리 | 판단 기준 |
|---------|---------|
| `40_domain/` | 파일명·내용이 기능 명세이면 `specs/`, 정책이면 `policies/local/`로 이동 |
| `40_domain/policies/` | `policies/` 바로 아래에 파일이 있으면 `policies/local/`로 이동 |
| `50_adr/` | ADR의 `- **상태**:` 값이 `대체(ADR <번호>)`·`폐기(이슈 #N)`이면 `superseded/`, `유효`이거나 상태 줄이 없으면 `active/`로 이동 |
| `70_ledger/` | 항목의 `- **상태**:` 값이 `승격`·`해소`이면 `archive/`, 아니면 `active/`로 이동 |
| `90_issues/` | 모든 Task 체크박스가 완료되었거나 완료 표시가 있으면 `archive/`, 아니면 `active/`로 이동 |

판단이 불가능한 파일은 해당 디렉토리 안에 `legacy/`를 만들어 이동합니다.

### update-4단계: AI-CONTEXT.md 갱신

프로젝트를 분석하여 AI-CONTEXT.md를 갱신합니다. **이미 사용자가 작성한 섹션은 유지하고, 주석(`<!-- ... -->`)으로 비어있는 섹션만 채웁니다.** 표준 섹션 4개와 `profile` 행은 예외이며 아래 `#### 표준 구간 최신화`가 맞춥니다.

분석 대상:
- 프로젝트 루트의 `README.md`
- 디렉토리 구조 (`ls`, `find` 등)
- 기존 `.ai/AI-CONTEXT.md` 내용
- 멀티/단독 자동 판정: `<repo>/../.ai/AI-CONTEXT.md` 존재 여부 (CoC — 사용자에게 묻지 않음)

#### 멱등 보강 검사 (신규)

기존 사용자 작성분은 보존하되, 아래 항목이 누락되어 있으면 표준 골격을 정확한 위치에 삽입합니다. 이미 있으면 사용자 작성분을 그대로 유지합니다.

아래 표의 **검사**는 헬퍼가 수행하고, **누락 시 조치**는 이 절차가 수행합니다. 조치에는 내용 생성이 섞여 있어 명령으로 옮기지 않습니다.

```bash
# <skill 디렉토리>는 이 SKILL.md가 있는 디렉토리. 실행 시 실제 경로로 바꿔 씁니다.
check='<skill 디렉토리>/scripts/check-context.sh'

"$check" '.ai/AI-CONTEXT.md'   # 누락 없으면 무출력, 누락은 항목을 1행씩 출력하고 종료 코드 1
```

출력된 항목만 조치 대상으로 삼습니다. `## 프로젝트 규칙` 표는 상태(섹션 부재 / 표 부재 / 구버전 열 부족)를 구분해 출력하므로 그에 맞는 조치를 고릅니다.
헬퍼는 표의 15개 항목 중 13개를 판정합니다. `## 디렉토리 구조`의 `.ai/` 한 줄 압축과 트리 정렬 순서 2종은 트리 구조 해석이라 이 절차가 직접 판단합니다.

`## 프로젝트 규칙` 표에 행을 넣을 때는 `파일` 셀 경로(백틱·양끝 공백 제외)를 [디렉토리 트리 정렬 규칙](#디렉토리-트리-정렬-규칙)과 같은 대소문자 무시 알파벳순으로 비교해, 그 경로보다 뒤에 오는 첫 행 바로 앞에 넣습니다. 그런 행이 없으면 표 끝에 넣습니다. 경로 전체를 한 문자열로 비교하며 디렉토리 우선은 적용하지 않습니다. 아래 표는 이 자리를 "알파벳순 자리"라 부릅니다.

| 항목 | 검사 | 누락 시 조치 |
|------|------|-------------|
| 본문 첫 줄 `> last updated: YYYY-MM-DD` | 본문 첫 줄이 `> last updated: <ISO 날짜>` 형식인가? | 누락이거나 형식 불일치이면 표준 형식으로 삽입·정정한다. 형식이 맞으면 매 `update` 실행 시 **스킬 실행 시점의 시스템 날짜**(`date +%Y-%m-%d`)로 갱신한다 (`ai-workspace-directory`와 동일 정책). |
| 본문 두 번째 줄 SSoT 선언 | dev·doc 두 표준 문구 중 하나 존재? dev는 `> SSoT: 소스 코드. 이 파일은 안내도일 뿐 진실의 원천이 아니다.`, doc은 `> SSoT: 원본 문서. 이 파일은 안내도일 뿐 진실의 원천이 아니다.`이며 그 외 문구는 비표준이다. doc 문구이면 dev 표준 문구 4곳이 남아 있지 않은가? 대상은 `### 진입 절차`의 충돌 우선순위(`**소스 코드 > 이 repo 안내도 > 상위 워크스페이스 안내도**`)와 `60_codebase` 설명 3곳(`## .ai 디렉토리 구조` 트리 주석, `### 진입 절차` 2번의 `(코드 진입점)`, `### 작성 규칙`의 `코드 상세는`)이다. | 본문 첫 줄(`> last updated: ...`) 바로 아래에 선택한 프로파일의 표준 문구를 삽입한다. 비표준 문구이면 선택한 프로파일의 표준 문구로 교체한다. 건물 repo(`.ai/60_codebase/repository.yaml` 존재)이면 삽입·교체 모두 선택한 프로파일과 무관하게 dev 문구를 넣는다. doc 문구를 삽입·교체했으면 `## 프로젝트 도메인` 표에 `ssot_dir` 행이 없을 때 템플릿과 같은 자리표시자 행도 함께 넣는다(헬퍼를 한 번만 실행하므로 이 실행에서는 `ssot_dir` 검사가 돌지 않는다). dev 문구를 삽입·교체했으면 `## 프로젝트 규칙` 표에 `testing-principles.md`·`ide-tools.md` 행 가운데 없는 행마다 아래 같은 이름 항목의 표준 행을 알파벳순 자리에 함께 넣는다(같은 이유로 이 실행에서는 두 행 검사가 돌지 않는다). 위 4곳은 표준 섹션 안에 있어 아래 `#### 표준 구간 최신화`가 선언에 맞는 템플릿으로 교체한다. 이미 표준 문구이면 다른 프로파일 문구로 자동 전환하지 않는다. |
| 건물 repo(`repository.yaml` 존재)의 SSoT 선언 | 안내도와 같은 `.ai/` 아래 `60_codebase/repository.yaml`이 있는데 본문 두 번째 줄이 doc 표준 문구인가? code-map 건물 repo는 SSoT가 등록 repo의 소스 코드라 dev 문구로 선언한다(code-map `references/global.md` `## 전제 조건`). 비표준 문구는 위 SSoT 선언 행이 보고하므로 이 행은 doc 표준 문구만 본다. | 보고하고 dev 문구로 바꿀지 사용자에게 묻는다. 자동 전환하지 않는다. 승인해 dev 문구로 바꾸면 위 SSoT 선언 행의 4곳은 아래 `#### 표준 구간 최신화`가 dev 템플릿으로 교체한다. `testing-principles.md`·`ide-tools.md` 행 가운데 없는 행은 위 SSoT 선언 행의 dev 문구 조치와 같이 알파벳순 자리에 함께 넣는다. |
| `## 프로젝트 도메인` 섹션 | 섹션 존재? doc 선언이면 표에 첫 셀이 `ssot_dir`인 행 존재? | 헤더와 `## 프로젝트 목적` 사이에 3행 표(`domain` / `keywords` / `profile`)를 삽입한다. `domain`·`keywords`는 빈 값(`<...>`) 골격이고 `profile`은 1단계에서 정한 값이다. SSoT 선언이 doc 문구이면(이 실행에서 보존했거나 넣은 문구 기준, 선택한 프로파일과 무관) 골격에 `ssot_dir`(필수)·`publish`(선택) 행을 포함한다(템플릿과 같은 자리표시자). `ssot_dir` 행만 누락이면 표 끝에 템플릿과 같은 자리표시자 행을 삽입한 뒤 사용자 입력을 요청한다. `domain`/`keywords`는 사용자 입력을 요청하되, 멀티/단독 여부는 묻지 않는다 (CoC 자동 판정). |
| `## 프로젝트 도메인` 표의 `profile` 행 | 섹션의 첫 표에 첫 칸이 `profile`인 행이 정확히 하나이고 값이 `dev`·`doc`인가? SSoT 선언과 대조하지 않는다(건물 repo는 doc 프로파일과 `소스 코드` 선언이 함께 있을 수 있다). | 행이 없거나 값이 무효이거나 행이 둘 이상이면 아래 `#### 표준 구간 최신화`가 1단계에서 정한 프로파일로 맞춘다. 이 보고를 근거로 값을 고르지 않는다. |
| `## 프로젝트 규칙` 섹션 + 3열 표 | `## 프로젝트 규칙` 섹션과 3열 표(파일·설명·사용 시점)가 존재? 앞 3열의 이름·순서만 판정하고 뒤에 붙은 사용자 확장 열은 허용한다(사용자 작성분 보존 원칙). | 상태별로 조치한다 — **섹션 부재**: `## 프로젝트 목적` 바로 다음에 프로파일별 템플릿 골격(인라인 규칙 안내 주석 + 선행 적용 문구 + 3열 표, 템플릿의 `## 프로젝트 규칙` 섹션과 동일)을 삽입한다. **섹션은 있고 표 부재**: 기존 인라인 본문을 그대로 둔 채 섹션 끝에 프로파일별 3열 표(템플릿의 표와 동일)를 삽입한다. **2열(파일·설명) 구버전 표**: 헤더·구분선에 `사용 시점` 열만 추가하고 기존 행의 해당 셀은 `<사용 시점>` placeholder로 두어 사용자가 채운다 — 이 검사는 **열 확장만** 수행하며 기존 표에 기본 행을 보충하지 않는다 (표준 행은 아래 네 행 검사가, 구버전 기본 행 복원은 [구버전 구조 마이그레이션](#구버전-구조-마이그레이션)이 담당). 헤더가 `파일`·`설명`인 2열 표는 헬퍼가 같은 실행에서 아래 네 행 검사도 수행해 없는 표준 행을 함께 보고하므로, 보고된 행을 넓힌 표의 알파벳순 자리에 넣는다. **섹션 부재**·**섹션은 있고 표 부재**로 복구했으면 헬퍼 보고와 별개로, 본문 두 번째 줄(이 실행에서 보존했거나 넣은 문구 기준)이 dev 표준 문구일 때 `testing-principles.md`·`ide-tools.md` 행 가운데 표에 없는 행마다 아래 같은 이름 항목의 표준 행을 알파벳순 자리에 넣는다. 헬퍼를 한 번만 실행해 이 실행에서는 행 검사가 돌지 않고, 선택한 프로파일이 doc이면 복구한 골격에 두 행이 없기 때문이다. 기존 인라인 규칙·사용자 작성 행은 보존한다. 아래 네 행 검사와 행 순서 검사는 3열 표가 확인됐거나 헤더가 `파일`·`설명`인 2열 표일 때 수행한다. 헤더 이름이 다른 표는 첫 열이 `파일`이라는 보장이 없어 행 검사·순서 검사가 엉뚱한 표에 붙으므로 건너뛴다. |
| `## 프로젝트 규칙` 표의 `context-loading.md` 행 | `## 프로젝트 규칙` 표에 첫 번째 `파일` 셀이 `.ai/10_rules/context-loading.md`인 행이 존재? 행 인정은 `파일` 셀 정확 대조(백틱·양끝 공백 무시)이며, 경로가 설명·확장 열에만 있으면 인정하지 않는다. 행 탐색은 섹션의 첫 번째 표(위 검사에서 헤더를 검증한 그 표) 안에서만 하며, 같은 섹션의 두 번째 이후 표에 있는 동명 행은 인정하지 않는다 — 누락 시 조치가 이 표에 삽입하는 것이므로 다른 표의 행은 조치 결과 상태가 아니다. | 알파벳순 자리에 표준 행을 삽입한다 — 파일 `.ai/10_rules/context-loading.md`, 설명 "작업 전 컨텍스트 확인 절차", 사용 시점은 프로파일별로 dev "코드·문서 작업 전" / doc "문서 작업 전" (AI-CONTEXT 템플릿의 해당 행과 동일). 기존 사용자 작성 행은 보존한다. 버전 고정 파일(update-1에서 무조건 덮어쓰기)은 이 행 검사로 안내도 참조까지 함께 보장한다. |
| `## 프로젝트 규칙` 표의 `writing-principles.md` 행 | `## 프로젝트 규칙` 표에 첫 번째 `파일` 셀이 `.ai/10_rules/writing-principles.md`인 행이 존재? 행 인정 기준은 위 `context-loading.md` 행 검사와 같다. | 알파벳순 자리에 표준 행을 삽입한다 — 파일 `.ai/10_rules/writing-principles.md`, 설명 "산출물 작성 원칙 (소스 코드 미적용)", 사용 시점 "산출 문서·PR·이슈·리뷰 코멘트 작성 시" (AI-CONTEXT 템플릿의 해당 행과 동일, dev·doc 동일 문구). 기존 사용자 작성 행은 보존한다. |
| `## 프로젝트 규칙` 표의 `testing-principles.md` 행 | 본문 두 번째 줄이 dev 표준 문구일 때만 검사한다. `## 프로젝트 규칙` 표에 첫 번째 `파일` 셀이 `.ai/10_rules/testing-principles.md`인 행이 존재? 행 인정 기준은 위 `context-loading.md` 행 검사와 같다. doc 문구·비표준 문구이면 검사하지 않는다(파일 쌍이 dev 프로파일 전용이고, 비표준 문구는 위 SSoT 선언 행이 보고하며 어느 프로파일 문구로 바뀔지는 그 조치가 정한다). | 알파벳순 자리에 표준 행을 삽입한다 — 파일 `.ai/10_rules/testing-principles.md`, 설명 "테스트 실행 원칙 (층·수단·환경)", 사용 시점 "테스트 작성·실행 시" (dev AI-CONTEXT 템플릿의 해당 행과 동일). 기존 사용자 작성 행은 보존한다. 파일이 없는 repo(dev 선언 repo에 doc 프로파일로 update한 경우)도 행은 넣는다. `context-loading.md`의 라우팅이 "존재하면 읽는다"라 파일이 없으면 건너뛴다. |
| `## 프로젝트 규칙` 표의 `ide-tools.md` 행 | 본문 두 번째 줄이 dev 표준 문구일 때만 검사한다. `## 프로젝트 규칙` 표에 첫 번째 `파일` 셀이 `.ai/10_rules/ide-tools.md`인 행이 존재? 행 인정 기준은 위 `context-loading.md` 행 검사와 같다. doc 문구·비표준 문구이면 검사하지 않는다(파일이 dev 프로파일 전용이고, 비표준 문구는 위 SSoT 선언 행이 보고하며 어느 프로파일 문구로 바뀔지는 그 조치가 정한다). | 알파벳순 자리에 표준 행을 삽입한다 — 파일 `.ai/10_rules/ide-tools.md`, 설명 "IDE 도구 우선 규칙 (IntelliJ MCP 연결 시 심볼·호출 관계·이름 변경·수정 후 검증과 테스트·커버리지·로컬 서버·디버깅 실행은 IDE 도구 먼저, 표에 없는 작업은 기존 도구, 연결 실패·문서·문자열 검색은 grep, 빈 결과는 grep으로 재확인, `[D]`·회귀 판정은 러너 명령)", 사용 시점 "코드 탐색·수정·실행 전" (dev AI-CONTEXT 템플릿의 해당 행과 동일). 기존 사용자 작성 행은 보존한다. 파일이 없는 repo(dev 선언 repo에 doc 프로파일로 update한 경우)도 행은 넣는다. `context-loading.md`의 라우팅이 "존재하면 읽는다"라 파일이 없으면 건너뛴다. |
| `## 프로젝트 규칙` 표의 행 순서 | 섹션 첫 표의 데이터 행이 `파일` 셀 기준 알파벳순(위 알파벳순 자리와 같은 비교)인가? 헤더·구분선은 비교하지 않고, 같은 경로의 행이 이어지면 어긋남으로 보지 않는다. 수행 조건은 위 네 행 검사와 같고, SSoT 선언 종류와 무관하게 검사한다. 헬퍼는 처음 어긋난 두 경로를 1행으로 보고한다. | 보고되면 정렬할지 사용자에게 묻고, 승인한 경우에만 행 단위로 재정렬한다. 셀 내용·사용자 작성 행·확장 열은 행과 함께 그대로 옮긴다. 거절하면 표를 바꾸지 않고, 거절을 기억하지 않아 다음 실행에서 다시 권유한다. 같은 실행에서 위 항목들의 조치로 이 표에 넣을 행이 있으면 그 행을 먼저 알파벳순 자리에 넣은 뒤 묻고, 승인하면 넣은 행까지 포함해 재정렬한다(헬퍼는 행을 넣기 전 표를 보고한다). |
| `## 디렉토리 구조`의 `.ai/` 한 줄 압축 | placeholder 주석에 `.ai/`는 한 줄로만 표시하라는 가이드가 있는가? 본문 트리에 `.ai/` 하위가 2단계 이상 펼쳐져 있는가? | 가이드가 없으면 표준 주석으로 보강한다. 본문 트리에서 `.ai/` 하위가 펼쳐져 있으면 한 줄(`├── .ai/  # AI 협업 가이드 (상세는 ".ai 디렉토리 구조" 섹션)`)로 정렬을 권유한다. `.ai/` 외 코드 트리 사용자 작성분은 보존한다. |
| `## 디렉토리 구조` 트리 정렬 순서 | placeholder 주석에 IDE 정렬 순서 가이드가 있는가? 본문 트리가 같은 단계에서 대소문자 무시 알파벳순 + 디렉토리 우선 순서로 정렬되어 있는가? | 가이드가 없으면 표준 주석으로 보강한다(아래 [디렉토리 트리 정렬 규칙](#디렉토리-트리-정렬-규칙) 참고). 본문 트리가 어긋나 있으면 사용자에게 IDE 순서로 정렬할지 권유한다. 사용자 작성 주석·코멘트는 줄 단위로 매칭해 그대로 옮긴다. |
| `## 에이전트 운영 지침` 섹션 + 전제 컨벤션 한 줄 | 섹션과 *"전제: 상위 디렉토리에 `.ai/AI-CONTEXT.md`가 있으면 ..."* 한 줄이 존재? | 섹션이 없으면 `## .ai 디렉토리 구조` 바로 다음에 표준 골격(전제 한 줄 + `### 진입 절차` 3단계 + `### 작성 규칙`)을 삽입한다. 섹션이 있으면 아래 `#### 표준 구간 최신화`가 교체해 전제 줄을 채우고, 템플릿에 없는 `###` 소제목은 템플릿 본문 뒤에 유지한다. |
| 구버전 `## 워크스페이스 위치`(4행 표) → `## 프로젝트 도메인`(2행 표) 마이그레이션 | 구버전 섹션이 존재? | 섹션명을 `## 프로젝트 도메인`으로 변경하고, `building` / `lobby` 행을 삭제한 뒤 `domain` / `keywords` 두 행만 유지한다 (CoC로 흡수된 메타 필드 제거). |

#### 구버전 구조 마이그레이션

구버전 AI-CONTEXT.md("AI가 작업 시 지켜야 할 원칙"·"코딩 컨벤션"·"프로젝트 규칙"이 별도 섹션으로 분리된 형태)를 발견한 경우에만 [references/legacy-migration.md](references/legacy-migration.md)를 읽고 그 절차를 따릅니다.

> 일회성 마이그레이션 로직입니다. 운영 중인 프로젝트가 모두 신버전으로 전환 완료되면 이 소섹션과 참조 파일을 제거해도 됩니다.

#### 표준 구간 최신화

위 검사의 조치와 마이그레이션을 끝낸 뒤 실행합니다. SSoT 선언이 표준 문구로 정해져 있어야 표준 섹션의 템플릿을 고를 수 있습니다.

```bash
# <skill 디렉토리>는 이 SKILL.md가 있는 디렉토리. 실행 시 실제 경로로 바꿔 씁니다.
sync='<skill 디렉토리>/scripts/sync-owned.sh'

"$sync" --profile '<1단계에서 정한 프로파일>' '.ai'
"$sync" --context '<skill 디렉토리>/templates' '.ai'
```

- `--profile`: `## 프로젝트 도메인` 첫 표의 `profile` 행을 1단계에서 정한 값의 한 행으로 맞춥니다. 행이 없으면 표 끝에 넣고, 둘 이상이면 첫 행을 그 값으로 바꾸고 나머지를 지웁니다.
- `--context`: 표준 섹션 4개(`.ai 디렉토리 구조`, `에이전트 운영 지침`, `Git 정책`, `이슈 작업 워크플로우`)를 본문 2번째 줄의 SSoT 선언에 맞는 템플릿 최신본으로 교체합니다. 없는 섹션은 파일 끝에 템플릿 순서로 추가합니다. 템플릿은 `profile` 값과 상관없이 선언으로 고르므로, `소스 코드`로 선언한 건물 repo는 doc 프로파일이어도 dev 템플릿을 씁니다.

표준 섹션 밖의 내용과 표준 섹션 안의 템플릿에 없는 `###` 소제목은 바꾸지 않습니다. 소제목은 원래 순서대로 템플릿 본문 뒤에 놓입니다.

대상 파일에 지원하지 않는 형식이 있을 때의 동작은 update-3 `#### 스킬 소유 파일·구간 최신화`의 목록과 같습니다. 종료 코드 1이면 update를 계속하고 `실패:` 행을 update-5 보고에 싣습니다. 실패한 파일은 변경 전 내용 그대로 남습니다. 복구까지 실패하면 `실패:` 행에 백업 경로가 나옵니다. 종료 코드 2이면 그 호출을 중단하고 보고합니다.

### update-5단계: 완료 보고

변경된 내용을 요약하여 보고합니다.

- 새로 생성된 디렉토리/파일 목록
- 이동된 파일 목록 (이동 전 → 이동 후)
- 최신본으로 바꾼 파일·구간과 실패 항목 (`sync-owned.sh` 출력의 `교체:`·`추가:`·`실패:` 행)
- `legacy/`로 이동된 파일이 있으면 사용자에게 수동 분류를 요청합니다.

---

## 디렉토리 트리 정렬 규칙

`.ai/AI-CONTEXT.md`의 `## 디렉토리 구조` 트리(사용자가 채우는 프로젝트 루트 트리)를 작성·갱신할 때 적용하는 규칙입니다. `init` 모드의 보고 트리 출력과 `update` 모드의 멱등 보강 검사가 모두 이 규칙을 따릅니다.

- **같은 단계 내 정렬 기준**: 대소문자를 무시한 알파벳순으로 정렬합니다.
- **디렉토리 우선**: 디렉토리를 동일 단계의 파일보다 위에 둡니다.
- **숨김 항목 위치 고정 금지**: `.`로 시작하는 항목(예: `.ai/`, `.gitignore`)도 같은 알파벳순 규칙으로 처리하며 별도 위치(맨 위/맨 아래)에 모아두지 않습니다.
- **결과**: IntelliJ·VS Code 등 IDE의 기본 표시 순서와 일치합니다.

`## .ai 디렉토리 구조` 섹션의 트리(`10_rules/`, `20_templates/`, …)는 숫자 prefix가 정렬 키로 작동하므로 위 규칙과 자연스럽게 정합합니다.
