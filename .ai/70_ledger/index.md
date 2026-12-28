# 70_ledger 인덱스

이 디렉토리는 수용한 기술부채·known issue를 항목 단위로 보관합니다.
AI는 작업 시 이 파일을 먼저 읽고, 관련된 항목만 선택적으로 읽어옵니다.

등재 주체는 issue-work `--response`(감사 리포트에서 이관으로 정한 발견), issue-work 이슈 완료 시(spec 제외 `보류` 항목), git-pr-feedback(수용 — 원장 등재)입니다.
항목 파일 형식은 같은 디렉토리의 `ledger-entry-template.md`를 따릅니다. 등재 스킬이 둘(issue-work·git-pr-feedback)이라 어느 스킬에도 두지 않고 원장 골격과 함께 배포합니다.

## 파일 목록

| 파일 | 설명 |
|------|------|
| `ledger-entry-template.md` | 항목 파일 템플릿 — 필수 필드 7종의 형식 정의 |
| `active/` | 살아 있는 부채 — 아직 수용 상태인 항목 |
| `archive/` | 청산한 부채 — 승격 또는 해소로 종결된 항목 |

## 항목 목록

| 번호 | 제목 | 유형 | 위험도 | 상태 | 재검토 조건 |
|------|------|------|--------|------|-------------|
| [K-0001](archive/K-0001-update3-fixture-absent.md) | ai-workspace update-3 "기존 파일 정리"에 회귀 fixture가 없다 | 기술부채 | 낮음(LOW) | 해소(PR #124) | - |
| [K-0002](active/K-0002-audit-axis-tiebreak-absent.md) | issue-audit 영향·발생확률 축에 경계 판정 우선 규칙이 없다 | 기술부채 | 낮음(LOW) | 수용 | 교차모델 audit 2회 이상에서 같은 발견의 축 판정이 갈린 사례 관측 시, 또는 위험도 분류 소절의 축 값·정의·매트릭스 실질 변경 시 |
| [K-0003](active/K-0003-approved-file-content-unverified.md) | 승인한 제목·본문 파일의 내용 동일성이 제출 직전에 검증되지 않는다 | known issue | 낮음(LOW) | 수용 | git-pr 3·4단계 승인 게이트의 승인 대상·검증 값·절차 순서 실질 변경 시(이슈 #169 위임 경로 PR 예외는 재검토 완료), 또는 승인 후 파일 변조로 미승인 내용이 게시된 사례 관측 시 |
| [K-0004](active/K-0004-clear-preserve-destination-mismatch.md) | --clear 5단계 보존 목적지가 파일명의 이슈 번호를 대조하지 않는다 | known issue | 낮음(LOW) | 수용 | issue-work --clear 5단계 보존 목적지를 정하는 문장 실질 변경 시, 또는 이전 이슈 PR 파일이 다른 이슈 archive로 이관된 사례 관측 시 |
| [K-0005](active/K-0005-install-template-exclude-pattern-literal.md) | install-skills 설치 결과 템플릿이 배포 제외 패턴 리터럴을 복제한다 | 기술부채 | 낮음(LOW) | 수용 | install-skills SKILL.md 5단계 배포 제외 패턴 값 추가·변경·삭제 시, 또는 보고의 패턴 표기가 실제 배포와 다른 사례 관측 시 |
| [K-0006](active/K-0006-code-map-check-not-deterministic.md) | code-map `check` 모드의 정합성 점검이 결정적 헬퍼로 분리되지 않았다 | 기술부채 | 중간(MEDIUM) | 수용 | code-map local/doc/global 참조 문서의 정합성 점검 표 항목 추가·변경·삭제 시, 또는 `check` 모드를 처음 실행할 때 |
| [K-0007](active/K-0007-quiz-permalink-target-unverified.md) | git-review-quiz 댓글 permalink 검사가 확정 저장소·위치 행의 경로·줄 범위를 대조하지 않는다 | known issue | 낮음(LOW) | 수용 | `check-quiz.sh` `--comment` 모드의 인자·permalink 판정 규칙 실질 변경 시, 또는 게시된 퀴즈 댓글의 permalink가 다른 저장소·경로·줄 범위를 가리킨 사례 관측 시 |
| [K-0008](archive/K-0008-quiz-format-vocab-fixture-absent.md) | git-review-quiz 형식 검사에 지원하지 않는 형식 어휘 반례 fixture가 없다 | 기술부채 | 낮음(LOW) | 해소(PR #133) | - |
| [K-0009](archive/K-0009-plan-audit-fake-d-check-manual.md) | issue-audit 계획 감사의 가짜 `[D]` 사전 판별이 결정적 헬퍼로 분리되지 않았다 | 기술부채 | 낮음(LOW) | 해소(PR #148) | - |
| [K-0010](active/K-0010-check-plan-line-based-markdown-boundary.md) | issue-audit 추적성 헬퍼가 행 단위 파서라 여러 행 코드 스팬 등 그 밖의 마크다운 구성을 구분하지 않는다 | known issue | 낮음(LOW) | 수용 | 실제 spec·plan이 이 경계 때문에 오판정된 사례 관측 시, 또는 issue-work spec·plan 템플릿에 여러 행 코드 스팬·들여쓰기 코드 블록을 쓰는 구조가 도입될 때 |
| [K-0011](archive/K-0011-plan-audit-regression-exception-spec-only.md) | issue-audit 계획 감사의 회귀 방지 예외가 spec 본문 표기만 인정해 plan 전용 항목·템플릿 고정 블록을 예외로 읽지 못한다 | known issue | 낮음(LOW) | 승격(이슈 #108) | - |
| [K-0012](archive/K-0012-git-pr-push-url-unverified.md) | git-pr의 push 전 원격 대조가 fetch URL만 정규화해 push URL을 대조하지 않는다 | known issue | 낮음(LOW) | 해소(PR #165) | git-pr 4단계 push 절차 또는 `verify-submit.sh` 원격 대조 모드 실질 변경 시, 또는 push URL이 fetch URL과 다른 원격으로 git-pr을 실행한 사례 관측 시 |
| [K-0013](active/K-0013-issue-work-pr-lookup-fork-same-branch.md) | issue-work 원장 해소 기재의 PR 조회가 head 저장소를 대조하지 않아 같은 브랜치명의 포크 PR을 고를 수 있다 | known issue | 낮음(LOW) | 수용 | issue-work 이슈 완료 시 원장 해소 기재의 PR 유무 확인 절차 실질 변경 시, 또는 포크 PR 유입이나 원장 `해소(PR #N)`에 다른 저장소 PR 번호가 적힌 사례 관측 시 |
| [K-0014](active/K-0014-publishing-skill-deferred.md) | 퍼블리싱 실행·기록과 위키 직접 수정 탐지가 스킬 범위 밖이라 프롬프트로만 수행된다 | 기술부채 | 중간(MEDIUM) | 수용 | 퍼블리싱을 스킬로 만들기로 결정할 때, 또는 위키 직접 수정이 SSoT(원본 문서)와 어긋난 사례 관측 시 |
| [K-0015](archive/K-0015-ssot-declaration-silent-fallback.md) | SSoT 선언이 표준 값이 아니면 선언을 읽는 스킬이 경고 없이 소스 코드로 폴백한다 | known issue | 낮음(LOW) | 해소(PR #125) | - |
| [K-0016](active/K-0016-git-pr-adr-sync-check-absent.md) | git-pr 문서 동기화 점검이 변경과 ADR 결정의 어긋남을 대조하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | ADR 결정과 어긋난 변경이 머지된 사례 관측 시, 또는 git-pr 문서 동기화 점검 표의 행 실질 변경 시 |
| [K-0017](active/K-0017-adr-link-helper-absent.md) | ADR을 superseded/로 옮긴 뒤 끊긴 링크를 결정적 헬퍼로 검사하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 첫 `superseded/` 이동에서 링크 갱신 누락 관측 시, 또는 ADR index `## 수명 주기`의 들어오는 링크 갱신 행 실질 변경 시 |
| [K-0018](archive/K-0018-update4-rules-restore-profile-mismatch-row.md) | ai-workspace update-4에서 규칙 섹션·표를 프로파일이 어긋난 템플릿으로 복구하면 그 실행에서 `testing-principles.md` 행이 빠진다 | known issue | 낮음(LOW) | 해소(PR #137) | - |
| [K-0019](active/K-0019-seq-copy-literal-check-misses-meaning-change.md) | 시퀀스 규칙 사본 대조가 라벨·리터럴만 보아 리터럴을 남긴 의미 변경을 잡지 못한다 | 기술부채 | 낮음(LOW) | 수용 | git-pr·git-review-context·git-review-quiz 사본의 규칙 행이 code-map 원문과 뜻이 어긋난 사례 관측 시, 또는 사본의 규칙 유지 방식(`SEQ_ROWS` 대조)이나 code-map `## 시퀀스 다이어그램 작성 규칙` 행 실질 변경 시 |
| [K-0020](active/K-0020-quiz-link-to-pr-and-task-deferred.md) | PR 안내와 Task 진행에 이해 점검 퀴즈 연결이 없다 | 기술부채 | 중간(MEDIUM) | 수용 | 퀴즈 운영 방식(풀 사람·시점)을 정할 때, 또는 PR 리뷰 전후로 `/git-review-quiz`를 따로 호출하는 사용이 반복될 때 |
| [K-0021](active/K-0021-microworld-generation-deferred.md) | 변경 동작을 조작해 볼 축소 모형(마이크로월드) 생성 기능이 없다 | 기술부채 | 낮음(LOW) | 수용 | 서술·호출 흐름·시퀀스 다이어그램·전후 예시만으로 변경 동작을 이해하기 어려웠던 PR 사례가 반복될 때, 또는 마이크로월드 생성을 스킬로 만들기로 결정할 때 |
| [K-0022](active/K-0022-doc-profile-flow-substitute-format-deferred.md) | doc 프로파일 저장소 PR에 호출 흐름·시퀀스를 대신할 형식이 없다 | 기술부채 | 중간(MEDIUM) | 수용 | doc 저장소에서 git-pr로 PR을 여러 번 만들어 테크 관점 형식을 정할 수 있을 때, 또는 doc 저장소 PR의 테크 관점이 문서 구조 변경을 보여 주지 못해 리뷰에 지장이 생긴 사례 관측 시 |
| [K-0023](archive/K-0023-check-plan-include-label-trailing-comment.md) | issue-audit 추적성 헬퍼가 행 끝에 닫힌 주석이 붙은 `**포함**` 라벨을 인식하지 못한다 | known issue | 낮음(LOW) | 해소(PR #141) | - |
| [K-0024](active/K-0024-quiz-branch-name-sanitize-collision.md) | git-review-quiz 브랜치 모드 산출 파일 이름이 치환 뒤 같아지는 두 브랜치를 구분하지 못한다 | known issue | 중간(MEDIUM) | 수용 | 브랜치 모드 산출물이 다른 브랜치의 산출물을 덮어쓴 사례 관측 시, 또는 git-review-quiz 산출 파일 이름 규칙(브랜치 이름 치환 문자 집합·접두어) 변경 시 |
| [K-0025](archive/K-0025-quiz-branch-mode-untracked-files-excluded.md) | git-review-quiz 브랜치 모드 diff가 미추적 새 파일을 빼는데 SKILL.md는 작업 트리 변경을 포함한다고 적는다 | known issue | 중간(MEDIUM) | 해소(PR #153) | - |
| [K-0026](archive/K-0026-section-scan-multi-backtick-comment.md) | ai-workspace 구간 판정이 여러 백틱 코드 스팬 안의 `<!--`를 HTML 주석으로 읽는다 | known issue | 중간(MEDIUM) | 해소(PR #164) | 실제 안내도·인덱스에서 이 경계로 사용자 내용이 사라지거나 표준 구간이 중복된 사례 관측 시, 또는 `sync-owned.sh`·`check-context.sh`의 `MD_TRACK_AWK` 주석 판정 변경 시 |
| [K-0027](archive/K-0027-section-scan-heading-forms.md) | ai-workspace 구간 판정이 탭 구분·Setext·`#` 제목을 경계로 세지 않는다 | known issue | 중간(MEDIUM) | 해소(PR #164) | 실제 안내도·인덱스에서 이 세 형식의 제목과 내용이 사라진 사례 관측 시, 또는 `sync-owned.sh` `split_md`·`check-context.sh` `profile_state`의 제목 경계 판정 변경 시 |
| [K-0028](active/K-0028-consumer-skill-ide-tools-reference-deferred.md) | 소비 스킬 본문이 IDE 도구 우선 규칙(`ide-tools.md`)을 직접 참조하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 규칙 표가 있는데도 `code-map`·`git-review` 등 코드를 탐색하는 스킬 실행에서 IDE 도구 없이 grep만 쓴 사례가 반복될 때, 또는 `context-loading.md`의 `ide-tools.md` 라우팅이나 규칙 표의 스킬 선행 적용 문장이 바뀔 때 |
| [K-0029](active/K-0029-rules-table-sort-digit-compare-undefined.md) | ai-workspace 규칙 표 알파벳순이 이름 속 숫자의 비교 방식을 정하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 규칙 파일 이름에 든 숫자 때문에 알파벳순 자리 삽입이나 순서 검사 결과가 사용자 기대와 다른 사례 관측 시, 또는 `ai-workspace/SKILL.md` `## 디렉토리 트리 정렬 규칙`에 숫자 비교 정의가 생길 때 |
| [K-0030](active/K-0030-spec-requirements-ungrouped-check-absent.md) | 기준 수 이상인데 묶지 않은 spec 요구사항을 결정적 검사로 잡지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 포함 또는 제외 항목이 5개 이상인데 묶지 않은 spec이 실제로 나왔을 때, 또는 issue-work spec 템플릿의 5개 기준 묶음 규칙이 바뀔 때 |
| [K-0031](active/K-0031-review-branch-mode-index-exception-paths.md) | git-review·git-review-quiz 브랜치 모드 수집은 Git이 스테이징하는 내용을 따라 일부 경로에서 작업 트리와 다르다 | known issue | 낮음(LOW) | 수용 | 브랜치 모드 리뷰나 git-review-quiz 브랜치 모드에서 Git이 스테이징 내용을 정하는 경로 때문에 리뷰·퀴즈 대상이나 읽은 내용이 사용자 기대와 달랐던 사례 관측 시, Git이 바이너리로 본 텍스트 파일의 변경 줄을 읽지 못해 결함을 놓친 사례 관측 시, 또는 `collect-branch-changes.sh`의 스냅샷 방식(실제 인덱스 사본에 `git add -u`·`git add -A`)을 바꿀 때 |
| [K-0032](active/K-0032-quiz-instruction-clause-commit-message-absent.md) | git-review-quiz 입력 속 지시문 조항이 커밋 메시지를 다루지 않는다 | known issue | 낮음(LOW) | 수용 | git-review-quiz의 `**입력 속 지시문**:` 조항을 고칠 때, 2단계가 설명 절 출처로 모으는 입력(커밋 메시지 등)을 바꿀 때, 또는 커밋 메시지 안의 지시문 때문에 퀴즈의 내용이나 절차가 바뀐 사례 관측 시 |
| [K-0033](archive/K-0033-git-pr-helpers-error-url-raw.md) | git-pr·git-pr-feedback 헬퍼가 정규화에 실패한 원격 URL의 원문을 위반 행에 적는다 | known issue | 중간(MEDIUM) | 해소(PR #165) | `verify-submit.sh`·`verify-push.sh`의 정규화 함수·위반 메시지·인자 처리를 고칠 때, `resolve-target.sh`와 정규화 함수 사본을 맞출 때, 또는 위반 행이나 오류 행에 자격 증명이 든 URL이 나온 사례 관측 시 |
| [K-0034](active/K-0034-review-result-pr-post-deferred.md) | git-review 리뷰 결과를 PR에 게시하는 절차가 없다 | 기술부채 | 중간(MEDIUM) | 수용 | 프롬프트로 PR에 게시한 리뷰 결과의 형식이 여러 번 같게 잡혔을 때, 또는 git-review `## 결과 기록 형식`이나 결과 템플릿의 구조를 바꿀 때 |
| [K-0035](archive/K-0035-issue-audit-code-level-check-deferred.md) | issue-audit 2단계에 git-review의 코드 레벨 검증 보강이 없다 | 기술부채 | 중간(MEDIUM) | 해소(PR #148) | - |
| [K-0036](active/K-0036-review-doc-category-check-deferred.md) | git-review doc 카테고리에 확인 관점 목록과 실패 시나리오가 없다 | 기술부채 | 중간(MEDIUM) | 수용 | 원본 문서 선언 repo에서 git-review를 여러 번 실행해 doc 카테고리 리뷰 포인트 형식을 정할 수 있을 때, 코드 카테고리 확인 관점 목록이나 doc 카테고리 표를 바꿀 때 |
| [K-0037](active/K-0037-review-other-repo-pr-in-workspace-deferred.md) | git-review가 다른 저장소의 PR을 워크스페이스 안의 해당 저장소 디렉토리에서 리뷰하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 멀티 repo 워크스페이스에서 다른 저장소의 PR로 git-review를 실행해 중단된 사례가 반복될 때, 또는 git-review 1단계 저장소 확정 규칙이나 `resolve-target.sh` 대조 방식을 바꿀 때 |
| [K-0038](active/K-0038-debug-breakpoint-precheck-race.md) | 예외·메서드 중단점의 사전 확인과 설정 사이에 다른 세션이 같은 대상을 걸면 그 중단점의 설정을 덮어쓸 수 있다 | known issue | 낮음(LOW) | 수용 | IntelliJ MCP 설정 도구에 조건부 생성 옵션이 생길 때, 또는 여러 에이전트 세션이 함께 디버깅하다 중단점 설정이 바뀐 사례가 보고될 때 |
| [K-0039](active/K-0039-ide-tool-list-direct-fetch-deferred.md) | 목록 대조 헬퍼가 IntelliJ MCP 서버의 `tools/list`를 직접 호출하지 않고 사람이 모은 목록 파일로 대조한다 | 기술부채 | 낮음(LOW) | 수용 | IntelliJ 업데이트 때 목록 수집이 번거로워 대조를 미룬 사례가 나올 때, 또는 `check-ide-tool-list.sh`의 입력 방식을 바꿀 때 |
| [K-0040](active/K-0040-ide-tool-missing-notice-deferred.md) | IntelliJ MCP는 연결됐는데 규칙 표의 도구를 찾지 못해도 사용자에게 알리는 단계가 없다 | known issue | 낮음(LOW) | 수용 | 도구 이름 변경으로 IDE 도구를 쓰지 못하고 기존 도구로 넘어간 사례가 나올 때, 또는 `ide-tools.md`의 기존 도구 전환 조건을 바꿀 때 |
| [K-0041](active/K-0041-ide-inspection-kts-tools-deferred.md) | IntelliJ MCP의 inspection.kts 도구 6종과 `generate_psi_tree`를 규칙 표에 두지 않았다 | 기술부채 | 정보(INFO) | 수용 | 구조 검색이나 사용자 정의 검사가 필요한 작업에서 이 도구를 써 본 사례가 생길 때, 또는 IntelliJ 업데이트로 결정 목록을 다시 비교할 때 |
| [K-0042](active/K-0042-ide-jvm-memory-tools-deferred.md) | IntelliJ MCP의 `jvm_debug_memory_*` 도구 4종을 규칙 표에 두지 않았다 | 기술부채 | 정보(INFO) | 수용 | 메모리 누수·과다 사용 원인을 디버깅으로 찾아야 하는 사례가 생길 때, 또는 IntelliJ 업데이트로 결정 목록을 다시 비교할 때 |
| [K-0043](active/K-0043-ide-debug-attach-process-deferred.md) | IntelliJ MCP의 `xdebug_attach_to_process`를 규칙 표에 두지 않았다 | 기술부채 | 정보(INFO) | 수용 | IDE 밖에서 띄운 프로세스를 디버깅해야 하는 사례가 생길 때, 또는 IntelliJ 업데이트로 결정 목록을 다시 비교할 때 |
| [K-0044](active/K-0044-deployed-ide-tools-row-description-stale.md) | 이미 배포된 repo 안내도의 `ide-tools.md` 행 설명이 update로 갱신되지 않는다 | known issue | 낮음(LOW) | 수용 | 옛 행 설명 때문에 실행 작업(테스트·커버리지·로컬 서버·디버깅)에서 IDE 도구를 놓친 사례가 나올 때, 또는 update-4의 행 보존 규칙을 바꿀 때 |
| [K-0045](active/K-0045-nd-only-issue-recommends-next-round.md) | 사람 확인(`[ND]`)만 있는 이슈는 전부 확인해도 완료 확인이 `다음 회차`를 권장한다 | known issue | 낮음(LOW) | 수용 | `[ND]` 줄만 있는 이슈를 새 구조로 진행해 권장이 사용자 판단과 어긋난 사례가 나올 때, 또는 완료 확인의 권장 기준을 바꿀 때 |
| [K-0046](active/K-0046-check-plan-directory-input-not-rejected.md) | issue-audit 추적성 헬퍼가 파일 자리의 디렉토리를 입력 오류로 거르지 않는다 | known issue | 낮음(LOW) | 수용 | 디렉토리나 정규 파일이 아닌 경로를 넘겨 AC 대조·추적성 결과를 잘못 읽은 사례 관측 시, 또는 `check-plan.sh`의 인자·입력 검사 구간을 바꿀 때 |
| [K-0047](active/K-0047-locale-regression-c-utf8-not-checked.md) | 로케일 회귀 케이스가 `C.UTF-8`이 있는지 확인하지 않는다 | known issue | 낮음(LOW) | 수용 | `C.UTF-8`(`C.utf8`)이 없는 환경에서 로케일 회귀 케이스를 실행해 setlocale 경고로 거짓 실패하거나 AC 판정을 잘못 읽은 사례 관측 시, 또는 로케일 회귀 케이스의 건너뜀 조건을 바꿀 때 |
| [K-0048](active/K-0048-locale-regression-equality-only.md) | 로케일 회귀 케이스가 두 실행의 결과가 같은지만 보고 기대 판정은 보지 않는다 | known issue | 낮음(LOW) | 수용 | 로케일 회귀 케이스가 두 로케일의 같은 오판을 통과시켜 결함을 놓친 사례 관측 시, 또는 로케일 회귀 케이스의 비교 방식을 바꿀 때 |
| [K-0049](archive/K-0049-next-finding-number-matches-utf8.md) | issue-audit 발견 번호 헬퍼가 `UTF-8` 같은 단어 안의 `F-<숫자>`를 발견 번호로 읽는다 | known issue | 낮음(LOW) | 해소(PR #176) | - |
| [K-0050](active/K-0050-issue-audit-runner-stops-under-lc-all-c.md) | issue-audit 러너가 `LC_ALL=C`에서 첫 검사에서 멈춘다 | known issue | 낮음(LOW) | 수용 | issue-audit 러너를 `LC_ALL=C` 셸에서 돌려야 하는 상황이 생길 때, 이 현상 때문에 회귀 결과를 잘못 읽은 사례 관측 시, 또는 issue-audit 러너에 로케일 고정을 더할 때 |
| [K-0051](active/K-0051-branch-collect-workspace-exclude-case-sensitive.md) | 브랜치 모드 수집 헬퍼의 작업공간 제외가 대소문자를 구분해 대소문자가 다른 작업공간 디렉토리의 미추적 파일을 모은다 | known issue | 낮음(LOW) | 수용 | 작업공간 디렉토리 이름의 대소문자가 달라 이전 퀴즈·리뷰 산출물이 수집된 사례 관측 시, ai-workspace 등 스킬이 작업공간 디렉토리를 만드는 이름을 바꿀 때, 또는 `collect-branch-changes.sh`의 `git add -A` 경로 조건(`:(top,exclude).ai/99_workspace`)을 바꿀 때 |
| [K-0052](active/K-0052-ledger-link-check-code-span-false-positive.md) | 원장 링크 검사 헬퍼가 코드 스팬·코드 블록 안의 링크 문자열도 끊긴 링크로 보고한다 | known issue | 낮음(LOW) | 수용 | 코드 스팬·코드 블록 안의 링크 문자열 오탐 때문에 맞는 경로를 고치거나 끊긴 링크를 놓친 사례가 다시 관측될 때, 또는 `check-ledger-links.sh`의 링크 추출 구간을 바꿀 때 |
| [K-0053](active/K-0053-issue-0150-ac6-history-number-boundary.md) | 이슈 #150 AC6 검증 명령이 재검토 이력의 이슈 번호 뒤 경계를 보지 않아 `#1500`도 `#150`으로 인정한다 | known issue | 낮음(LOW) | 수용 | 이슈 #150 plan `테스트 계획`의 AC6 검증 명령을 다른 이유로 고칠 때, 또는 같은 `#<번호>` 패턴을 다른 이슈의 검증 명령에 옮겨 쓸 때 |
| [K-0054](active/K-0054-runner-branch-fixture-inherits-git-env.md) | 퀴즈·리뷰 러너의 브랜치 수집 fixture가 물려받은 Git 환경 변수로 호출한 쪽 저장소의 인덱스에 쓴다 | known issue | 중간(MEDIUM) | 수용 | 두 러너 가운데 하나를 Git 훅·CI 등 Git 환경 변수가 설정되는 곳에서 부르게 될 때, 러너 실행 뒤 인덱스나 스테이징 상태가 바뀐 사례 관측 시, 또는 두 러너의 Git 준비 절(`GIT_CONFIG_NOSYSTEM`·`GIT_CEILING_DIRECTORIES`를 내보내는 곳)을 고칠 때 |
| [K-0055](active/K-0055-issue-work-change-detection-shared-ledger-file.md) | issue-work의 바뀌었는지 판별이 일반 Task가 고친 원장 파일이면 다른 행의 변경까지 구현 변경으로 센다 | known issue | 낮음(LOW) | 수용 | 같은 원인으로 감사를 다시 받거나 예외 판단을 다시 하게 된 사례가 또 관측될 때, 또는 issue-work `### 구현 검증`의 `바뀌었는지의 판별` 조항을 고칠 때 |
| [K-0056](active/K-0056-testing-principles-local-layer-table-empty.md) | 이 repo의 로컬 테스트 원칙 파일에 테스트 층 표와 실행 셸이 비어 있다 | 기술부채 | 낮음(LOW) | 수용 | 표가 비어 있어 plan의 테스트 층이나 실행 셸 선택이 갈린 사례가 나올 때, 또는 `.ai/10_rules/testing-principles-local.md`를 고칠 때 |
| [K-0057](active/K-0057-create-move-variant-insert-unchecked.md) | issue-work 러너의 `--create` 승인 단계 이동 변형이 삽입 여부를 확인하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `--create`의 단계 이름이나 번호 형식을 바꿀 때, 또는 `cr-ac-report-moved.md`·`gk-cr-moved-approval.md` 변형이 줄만 빠진 채 통과한 사례가 관측될 때 |
| [K-0058](archive/K-0058-create-question-ask-phrase-unchecked.md) | issue-work 러너가 `--create` 되말하기와 질문 단계의 모호점 질문 지시를 검사하지 않는다 | 기술부채 | 낮음(LOW) | 해소(PR #154) | - |
| [K-0059](archive/K-0059-create-step-number-refs-unchecked.md) | issue-work 러너가 `--create` 단계 번호를 가리키는 참조 세 곳을 검사하지 않는다 | 기술부채 | 낮음(LOW) | 해소(PR #154) | - |
| [K-0060](active/K-0060-question-sentence-check-drops-rule-line.md) | issue-work 러너의 질문 단계 문장 목록 검사가 범위 안의 `---` 줄을 세지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 러너 `check_q_sentences`의 문장 나누기 규칙을 고칠 때, 또는 질문 단계 범위 안에 구분선이 들어가 하위 항목이 목록 밖으로 밀린 채 머지된 사례가 관측될 때 |
| [K-0061](active/K-0061-create-step-ref-location-unchecked.md) | issue-work 러너의 `--create` 단계 번호 참조 검사가 참조의 위치를 확인하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 러너 `check_create_step_refs`의 참조 탐색 범위나 시작 질의 제외 규칙을 고칠 때, 또는 `--create` 단계 참조 문장이 다른 단계로 옮겨지거나 시작 질의에 등록 단계 참조가 더해진 채 머지된 사례가 관측될 때 |
| [K-0062](active/K-0062-question-step-effect-unmeasured.md) | issue-work 질문 단계의 효과를 측정하지 않는다 | 기술부채 | 정보(INFO) | 수용 | 질문 단계를 거친 이슈가 몇 건 쌓인 뒤 감사나 PR 리뷰에서 요구 해석이 사용자 의도와 어긋난 발견이 다시 나올 때, 또는 summary `종류별 발견`의 종류 규칙을 고칠 때 |
| [K-0063](active/K-0063-review-merge-risk-multi-issue-format-absent.md) | git-review PR 본문 대조에 다중 이슈 PR의 되돌리기·영향 범위 기록 형식이 없다 | known issue | 낮음(LOW) | 수용 | 통합 배포 PR을 git-review로 리뷰하며 `PR 본문 대조`의 기록 형식이 리뷰마다 달라진 사례가 나올 때, 또는 이슈 #152 뒤에 git-review `## 결과 기록 형식`의 `PR 본문 대조` 항목이나 결과 템플릿의 `## PR 본문 대조`를 고칠 때 |
| [K-0064](active/K-0064-review-mismatch-na-precedence-absent.md) | git-review 되돌리기·영향 범위 대조에서 불일치와 확인 불가가 겹칠 때의 우선순위가 없다 | known issue | 낮음(LOW) | 수용 | 같은 PR의 되돌리기·영향 범위 대조에서 리뷰마다 `불일치(MISMATCH)`와 `확인 불가(N/A)`로 판정이 갈린 사례가 나올 때, 또는 이슈 #152 뒤에 git-review `PR 본문 대조`의 되돌리기·영향 범위 대조 기준 행을 고칠 때 |
| [K-0065](active/K-0065-review-revert-nonstandard-value-match.md) | git-review 되돌리기 대조가 허용 값 밖의 값을 신호만 맞으면 일치로 판정한다 | known issue | 낮음(LOW) | 수용 | 허용 값 밖의 `되돌리기` 값이 `일치(MATCH)`로 기록된 리뷰 사례가 나올 때, 또는 git-review `PR 본문 대조`의 되돌리기 대조 기준 행을 고칠 때 |
| [K-0066](active/K-0066-plan-table-code-span-pipe-unescaped.md) | issue-work plan 표 셀 안 코드 스팬의 파이프를 이스케이프하는 규칙·검사가 없다 | 기술부채 | 낮음(LOW) | 수용 | plan 표의 열이 밀려 `확인` 칸이나 다른 칸을 잘못 읽은 판정 사례가 나올 때, 또는 issue-work plan 템플릿의 `테스트 계획` 표 형식이나 그 표를 열 단위로 읽는 규칙을 고칠 때 |
| [K-0067](active/K-0067-qa-revert-irreversible-check-deferred.md) | git-qa가 PR 본문 `되돌리기`의 `원복 불가`를 배포 전 확인 항목으로 받지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `되돌리기: 원복 불가`를 적은 PR이 git-qa 배포 대상 목록에 들어올 때, 또는 git-qa 체크리스트 항목 구성을 고칠 때 |
| [K-0068](active/K-0068-merge-risk-grade-helper-deferred.md) | 되돌리기와 영향 범위를 조합한 머지 위험 등급 헬퍼가 없다 | 기술부채 | 정보(INFO) | 수용 | 두 줄만으로는 PR의 머지 위험을 가르기 어려웠던 사례가 나올 때, 또는 git-pr `리스크·주의사항`의 두 줄 형식을 고칠 때 |
| [K-0069](archive/K-0069-pr-issue-list-cross-repo-reference.md) | PR 이슈 목록이 다른 저장소 이슈를 `#n`으로만 남겨 git-qa가 PR 저장소의 같은 번호 이슈를 읽을 수 있다 | known issue | 중간(MEDIUM) | 해소(PR #166) | PR 저장소와 다른 저장소의 이슈를 연결한 PR이 git-pr로 만들어지거나 git-qa 배포 대상에 들어올 때, 또는 git-pr `[PR 헤더] 이슈 목록`·이슈 헤더 형식이나 git-qa 1단계 이슈 참조 추출 규칙을 고칠 때 |
| [K-0070](archive/K-0070-qa-mcp-fallback-condition-unchecked.md) | git-qa 러너가 배포 후 확인 조회의 MCP 폴백 발동·금지 조건 구절을 검사하지 않는다 | 기술부채 | 낮음(LOW) | 해소(PR #157) | - |
| [K-0071](active/K-0071-runner-phrase-prefix-allows-weakened-ending.md) | 조항 검사 구절이 어미 앞에서 끊겨 금지를 허용으로 약화한 문장도 통과한다 | 기술부채 | 낮음(LOW) | 수용 | 어미 앞에서 끊은 구절로 검사하는 조항이 허용·선택으로 약화된 채 러너를 통과한 사례가 나올 때, 또는 issue-work `JUDGE_ENV`·`CAND_ASK`나 항목에 적은 구절 목록을 고칠 때 |
| [K-0072](active/K-0072-issue-body-edit-interrupted-before-record.md) | 이슈 본문 편집 성공 뒤 summary 기록 전에 중단되면 재개할 때 같은 행을 다시 더할 수 있다 | known issue | 낮음(LOW) | 수용 | 재개한 작업에서 이슈 본문에 같은 AC 행이나 배포 후 확인 행이 중복된 사례가 나올 때, 또는 issue-work 6단계의 실행·기록, 완료 확인의 `배포 후 확인 후보`, `--resume` 절차를 고칠 때 |
| [K-0073](active/K-0073-install-runner-variant-input-zone-single-space-only.md) | install-skills 러너의 변형 입력 구역은 한 칸 표기 입력으로만 자동 검증된다 | 기술부채 | 낮음(LOW) | 수용 | `install-skills/SKILL.md`의 `rm -rf` 표기가 한 칸이 아니게 바뀔 때, 또는 `install-skills/tests/run-tests.sh`의 변형 사본 생성·사본 확인 코드를 고칠 때 |
| [K-0074](active/K-0074-install-runner-mixed-variant-expected-from-generator.md) | install-skills 러너의 혼합 표기 검사는 기대 공백을 생성 함수에서 얻는다 | 기술부채 | 낮음(LOW) | 수용 | `install-skills/tests/run-tests.sh`의 `variant_sep`·`variant_copy`·`variant_check`를 고칠 때, 또는 혼합 표기 회귀가 러너를 통과한 사례가 나올 때 |
| [K-0075](active/K-0075-sync-owned-real-file-check-ignores-exit-code.md) | ai-workspace 러너의 실제 파일 검사는 세 모드 호출의 종료 코드를 보지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `ai-workspace/tests/run-tests.sh`의 `own_unsupported_real`이나 `own_case`를 고칠 때, 또는 `sync-owned.sh`가 출력 없이 비정상 종료한 호출이 러너를 통과한 사례가 나올 때 |
| [K-0076](active/K-0076-section-scan-unlisted-markdown-constructs.md) | ai-workspace 형식 감지 목록 밖의 마크다운 구성은 구간 판정이 경계를 잘못 읽을 수 있다 | known issue | 낮음(LOW) | 수용 | 실제 안내도·인덱스에서 목록 밖 구성 때문에 사용자 내용이 사라지거나 표준 구간이 중복된 사례가 관측될 때, 또는 `sync-owned.sh`의 `unsupported_form`·`split_md`나 `MD_TRACK_AWK`의 구간 판정을 고칠 때 |
| [K-0077](archive/K-0077-verify-submit-repo-mode-arg-checks-unspecified.md) | verify-submit.sh 원격 URL 대조 모드의 필수 인자·빈 값·git 확인이 계획에 명시되지 않았다 | known issue | 낮음(LOW) | 해소(PR #165) | 이슈 #161 Task 3 구현에서 새 모드가 `--remote` 누락이나 빈 `--repo`를 종료 코드 2로 거르지 않은 것이 확인될 때, 또는 `git-pr/scripts/verify-submit.sh`의 인자 해석·모드 판정을 고칠 때 |
| [K-0078](archive/K-0078-verify-push-credential-test-network-guard-unspecified.md) | verify-push.sh 자격 증명 비노출 테스트에 네트워크 차단 전제가 명시되지 않았다 | known issue | 낮음(LOW) | 해소(PR #165) | `git-pr-feedback/tests/run-tests.sh`가 `verify-push.sh`를 `https` 원격으로 부르면서 `GIT_ALLOW_PROTOCOL=file`을 붙이지 않은 케이스가 확인될 때, 또는 러너 실행이 외부 네트워크 접속으로 지연·실패한 사례가 나올 때 |
| [K-0079](active/K-0079-step4-block-test-path-ampersand-substitution.md) | git-pr 4단계 블록 실행 검사가 임시 경로의 `&`를 awk 치환 문자로 해석한다 | known issue | 낮음(LOW) | 수용 | `TMPDIR`이나 임시 경로에 `&`가 있는 환경에서 `git-pr/tests/run-tests.sh`가 실패했다는 보고가 나올 때, 또는 같은 러너의 4단계 블록 `<skill 디렉토리>` 치환부를 고칠 때 |
| [K-0080](active/K-0080-git-pr-ledger-resolve-push-without-lease.md) | git-pr 원장 해소 기재 push가 원격 head를 `--force-with-lease`로 고정하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | git-pr 4단계 원장 해소 기재의 push 절차를 바꿀 때, 또는 원장 해소 기재 push가 다른 쪽이 갱신한 원격 head를 덮어쓰거나 거부된 사례가 나올 때 |
| [K-0081](active/K-0081-git-pr-external-issue-ac-evidence-by-number.md) | git-pr이 다른 저장소 이슈의 AC 대조 근거를 이슈 번호만으로 로컬 spec·감사 리포트에서 고른다 | known issue | 중간(MEDIUM) | 수용 | issue-work 이슈 디렉토리·감사 리포트 이름 규칙을 바꿀 때, git-pr `완료의 정의 대조`의 대조 목록·근거를 고르는 규칙을 바꿀 때, 또는 다른 저장소 이슈 섹션에 로컬 같은 번호 이슈의 AC가 붙은 사례가 나올 때 |
| [K-0082](active/K-0082-git-pr-draft-file-name-cross-repo-same-number.md) | 번호가 같은 다른 저장소 이슈의 PR 초안이 같은 파일 이름을 쓴다 | known issue | 중간(MEDIUM) | 수용 | git-pr 2단계 제목·본문 파일 경로 규칙(D5)을 바꿀 때, 또는 PR 초안 파일이 다른 PR의 초안으로 덮어쓰인 사례가 나올 때 |
| [K-0083](active/K-0083-git-qa-bundle-membership-not-tested.md) | git-qa 러너가 다른 저장소 이슈의 PR 저장소 묶음 소속을 검사하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `git-qa/SKILL.md` 2단계 묶음 문장이나 `git-qa/templates/`의 저장소 묶음·외부 이슈 블록 배치를 바꿀 때, 또는 QA 체크리스트에서 다른 저장소 이슈가 그 이슈를 참조한 PR이 아닌 다른 저장소 묶음에 놓인 사례가 나올 때 |
| [K-0084](active/K-0084-plan-audit-view5-flags-approved-extra-r-ac.md) | 계획 감사 관점 5가 3-1에서 승인한 추가 요구사항의 AC를 과잉 설계로 적을 수 있다 | known issue | 낮음(LOW) | 수용 | `issue-audit/SKILL.md` `--plan` 관점 3·5의 대상 문장을 바꿀 때, 또는 실제 계획 감사에서 3-1에서 승인한 R의 AC가 관점 5 과잉 설계 발견으로 올라온 사례가 한 번이라도 나올 때 |
| [K-0085](active/K-0085-issue-work-runner-misses-existing-test-layer-rule.md) | issue-work 러너가 plan 템플릿의 기존 테스트 층 규칙 문구를 검사하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `issue-work/templates/issue-plan-template.md` `## 테스트 계획` 주석의 `- 판정 수단: ` 안내 줄에서 `층` 칸 문구를 바꿀 때, 또는 `기존 판정` 줄의 `층` 칸이 그 테스트의 층과 다르게 적힌 plan이 실제로 나올 때 |
| [K-0086](active/K-0086-issue-work-label-forbidden-phrase-no-kill-case.md) | issue-work 러너의 MCP 라벨 금지 문구 0건 검사에 격추 케이스가 없다 | 기술부채 | 낮음(LOW) | 수용 | `issue-work/tests/run-tests.sh`의 `check_label_create`·`check_label_register`에서 `라벨 조회 도구`·`라벨 입력에` 0건 검사를 바꿀 때, 또는 `issue-work/SKILL.md` `--create` 승인·등록 단계에 MCP 라벨 조회나 MCP 라벨 입력 문장이 다시 들어간 사례가 나올 때 |
| [K-0087](active/K-0087-issue-work-create-mcp-label-fallback-host-unstated.md) | issue-work `--create` 승인 단계의 MCP 폴백 라벨 항목에 github.com 폴백 조건이 없다 | known issue | 낮음(LOW) | 수용 | 이슈 #168 Task 5(커밋 `0e6d7ca`) 뒤에 `issue-work/SKILL.md` `--create` 승인 단계 `라벨 생성` 항목의 `MCP 폴백` 문장이나 등록 단계의 MCP 폴백 호스트 제한 문장을 바꿀 때, 또는 `github.com`이 아닌 대상 저장소에서 라벨 없이 등록할지 다시 물은 뒤 폴백 불가로 끝난 사례가 나올 때 |
| [K-0088](active/K-0088-issue-work-merged-register-variant-range-unbounded.md) | issue-work 러너의 등록 블록 합치기 변형이 지울 범위를 두 등록 명령 행 사이로 한정하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | 이슈 #168 Task 4(커밋 `c8fc917`) 뒤에 `issue-work/SKILL.md` `--create` 등록 단계의 코드 블록 배치(블록 수·순서)를 바꿀 때, 또는 러너의 `lr-merge` 변형이 두 등록 명령 행 사이 밖의 행을 지운 사례가 나올 때 |
| [K-0089](active/K-0089-issue-work-create-label-state-not-rechecked.md) | issue-work `--create` 라벨 생성을 승인한 뒤 라벨 유무가 바뀌어도 실행 직전에 다시 확인하지 않는다 | known issue | 낮음(LOW) | 수용 | `issue-work/SKILL.md` `--create` 승인 단계 `라벨 생성` 항목의 조회 시점이나 등록 단계의 라벨 생성·등록 순서를 바꿀 때, 또는 승인과 실행 사이에 라벨 유무가 바뀌어 등록이 중단된 사례가 나올 때 |
| [K-0090](active/K-0090-issue-work-label-create-check-not-pinned.md) | issue-work 러너의 라벨 생성 검사가 조회 실패 조건과 생성 명령 행 개수를 고정하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `issue-work/tests/run-tests.sh`의 `check_label_create`·`LC_APPROVE`를 바꿀 때, `issue-work/SKILL.md` `--create` 승인 단계 `라벨 생성` 항목의 조회 명령·조회 실패 문장이나 등록 단계의 생성 명령을 바꿀 때, 또는 라벨 절 명령 행 검사가 놓친 변형이 다시 감사에서 지적될 때 |
| [K-0091](active/K-0091-issue-work-resume-delegation-after-clear.md) | issue-work `--clear` 뒤 PR 생성 전에 세션이 끊기면 번호 없는 `--resume`이 위임 경로 기록을 찾지 못한다 | known issue | 낮음(LOW) | 수용 | 번호 없는 issue-work `--resume`의 읽기 대상이나 `--clear`의 archive 이관 시점을 바꿀 때, 또는 `--clear` 뒤 세션이 끊긴 위임 경로 이슈를 번호 없는 `--resume`으로 찾지 못해 PR을 만들지 못한 사례가 나올 때 |
| [K-0092](active/K-0092-git-pr-delegation-timing-sha-sentence-no-kill-case.md) | git-pr 러너의 위임 경로 제출 검사가 저장소·SHA 보관 문장의 삭제를 잡지 못한다 | 기술부채 | 낮음(LOW) | 수용 | `git-pr/SKILL.md` 3단계 `위임 경로` 항목의 저장소·SHA 보관 문장이나 3단계의 불변 값 보관 일반 규칙을 바꿀 때, 또는 위임 경로 제출 규칙이 검사 없이 되돌려진 사례가 나올 때 |
| [K-0093](active/K-0093-git-pr-delegation-record-reused-by-pre-merge-branch.md) | 머지 전에 갈라진 브랜치가 세지 않는 변경만 더하면 지난 위임 기록으로 승인 없이 제출된다 | known issue | 중간(MEDIUM) | 수용 | `git-pr/SKILL.md` `## PR 제출`의 위임 경로 PR 판정 조건이나 `이슈 문서 찾기`의 위임 기록 유효 범위, `완료의 정의 대조`의 `검증 뒤 변경`에 있는 `세지 않는 변경`을 실질적으로 바꿀 때, 또는 세지 않는 변경만 더한 후속 브랜치가 지난 위임 기록으로 승인 없이 제출된 사례가 나올 때 |
| [K-0094](active/K-0094-issue-work-runner-misses-summary-fix-title-rule.md) | issue-work 러너가 summary 템플릿의 `대응 발견` 제목 기록 안내를 검사하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `issue-work/templates/issue-summary-template.md`의 `대응 발견` 안내 두 문장이나 `issue-work/SKILL.md` `--response` 2단계 `일반 발견으로 바꾼 결함` 항목을 바꿀 때, 또는 번호 없는 결함을 고친 Task의 `대응 발견`에 결함 제목이 빠진 summary가 실제로 나올 때 |
| [K-0095](active/K-0095-next-finding-number-reads-cited-finding-number.md) | issue-audit 발견 번호 헬퍼가 본문에 인용한 다른 이슈의 발견 번호까지 읽는다 | known issue | 낮음(LOW) | 수용 | 건너뛴 번호 때문에 발견 추적이나 이전 발견 대조를 잘못 읽은 사례가 나올 때, 또는 `issue-audit/scripts/next-finding-number.sh`의 번호 추출 구간을 바꿀 때 |
| [K-0096](active/K-0096-runner-awk-korean-compare-en-us-locale.md) | macOS `en_US.UTF-8`에서 러너의 awk가 서로 다른 한글 문자열을 같다고 본다 | known issue | 중간(MEDIUM) | 수용 | issue-audit이나 git-pr 러너의 한글 문자열을 견주는 awk 구간을 바꿀 때, 러너에 로케일 고정을 더할 때, 또는 이 현상 때문에 회귀 결과를 잘못 읽은 사례가 나올 때 |
| [K-0097](active/K-0097-issue-work-create-agent-ready-label-unused.md) | issue-work `--create`가 시작할 때 쓰지 않는 `agent-ready` 라벨을 계속 관리한다 | 기술부채 | 정보(INFO) | 수용 | `issue-work/SKILL.md` `--create`의 요약 제시·승인·등록 단계를 바꿀 때, 또는 `agent-ready` 라벨을 쓸지 다시 정할 때 |
| [K-0098](active/K-0098-self-verify-unlisted-doc-after-finish-marks-unverified.md) | 마무리 뒤 plan Task N에 없는 문서를 고치면 자체 검증 이슈의 AC가 `미검증`이 된다 | known issue | 낮음(LOW) | 수용 | issue-work `자체 검증으로 마치기`의 `Task N 진입` 목록이나 git-pr `자체 검증 대조 근거`의 `세지 않는 변경`을 바꿀 때, 또는 이 때문에 정상으로 마친 자체 검증 이슈가 PR에서 `미검증`으로 나온 사례가 나올 때 |
| [K-0099](active/K-0099-git-pr-runner-grep-q-sigpipe-on-long-section.md) | git-pr 러너의 `grep -q` 검사가 절이 길어지면 SIGPIPE로 거짓 결과를 낼 수 있다 | 기술부채 | 낮음(LOW) | 수용 | `git-pr/tests/run-tests.sh`에서 문구가 있는데도 실패하는 검사가 나올 때, git-pr `SKILL.md`의 이슈 섹션이나 `완료의 정의 대조` 항목이 크게 길어질 때, 또는 그 검사 함수를 고칠 때 |
| [K-0100](active/K-0100-issue-work-delegation-finish-commit-includes-staged-changes.md) | issue-work 위임 경로의 마무리 커밋에 사용자가 미리 스테이징한 변경이 함께 들어간다 | known issue | 중간(MEDIUM) | 수용 | `issue-work/SKILL.md` `## 위임 경로`의 `마무리 커밋`이나 `## 감사 자동 호출`의 `커밋 방법`을 다시 바꿀 때(이슈 #171 Task 6 뒤), 또는 위임 경로 PR에 사용자의 관련 없는 변경이 들어간 사례가 나올 때 |
| [K-0101](active/K-0101-runners-inherit-git-env-overwrite-outer-config.md) | issue-work·git-pr·git-pr-feedback 러너가 물려받은 Git 환경 변수로 바깥 저장소의 Git 설정을 덮어쓴다 | known issue | 중간(MEDIUM) | 수용 | 세 러너 가운데 하나를 Git 훅·CI 등 Git 환경 변수가 설정되는 곳에서 부르게 될 때, 러너 실행 뒤 바깥 저장소의 작성자나 커밋 서명 설정이 바뀐 사례가 나올 때, 세 러너의 임시 저장소 준비 절이나 issue-work 러너 앞부분의 `unset` 목록을 고칠 때, 또는 K-0054를 고칠 때 |
| [K-0102](active/K-0102-issue-work-runner-editor-path-single-quote.md) | issue-work 러너의 커밋 명령 검사가 임시 경로의 작은따옴표에서 편집기 명령이 끊겨 실패한다 | known issue | 낮음(LOW) | 수용 | `TMPDIR`이나 임시 경로에 작은따옴표가 있는 환경에서 `issue-work/tests/run-tests.sh`가 실패했다는 보고가 나올 때, 또는 같은 러너의 `ahx_run`을 고칠 때 |
| [K-0103](active/K-0103-workflow-template-l3-plan-audit-skip-exception-absent.md) | 워크플로 템플릿의 위임 안내에 계획 감사를 자동 호출하는 이슈의 생략 기록 예외가 없다 | known issue | 낮음(LOW) | 수용 | `issue-work/templates/issue-workflow-template.md`의 `위임 경로:` 단락이나 `issue-work/SKILL.md` `## 위임 경로`의 `생략 단계`를 바꿀 때, `생략한 단계` 줄을 판정에 쓰는 규칙이 생길 때, 또는 계획 감사를 자동 호출한 위임 이슈의 summary에 계획 감사 질의가 생략으로 적힌 사례가 나올 때 |
| [K-0104](active/K-0104-git-pr-follow-branch-test-uses-mixed-delegation-records.md) | git-pr 러너의 후속 브랜치 검사가 실제 기록으로 위임 종류를 정하지 않는다 | 기술부채 | 낮음(LOW) | 수용 | `git-pr/tests/run-tests.sh`의 `fb_docs`·`fb_record`·`fb_bases`·`fb_pr`·`fb_norm`·`fr_judge` 가운데 하나를 고칠 때, 이슈 #183 Task 8(`1b631c3`) 뒤에 `git-pr/SKILL.md`의 위임 경로 PR 판정 조건이나 `감사를 받은 위임 이슈`의 정의를 다시 바꿀 때, issue-audit 리포트 템플릿의 `감사 회차`·1단계·2단계 상태 줄 형식을 바꿀 때, 또는 이 검사가 통과했는데 위임 경로 PR이 승인 없이 잘못 제출된 사례가 나올 때 |
| [K-0105](active/K-0105-short-sha-same-name-ref-hides-post-verify-change.md) | 검증 커밋의 짧은 SHA와 이름이 같은 태그나 브랜치가 있으면 검증 뒤 변경을 놓친다 | known issue | 중간(MEDIUM) | 수용 | 짧은 SHA로 비교하는 문장이나 `위임 실행`의 표기를 바꿀 때, 저장소에 16진수 이름의 태그나 브랜치를 쓰기 시작할 때, 또는 이 때문에 잘못 제출된 사례가 나올 때 |
| [K-0106](active/K-0106-clear-misses-committed-change-reverted-in-worktree.md) | 검증 뒤 커밋한 변경을 작업 트리에서만 되돌려 두면 `--clear`가 놓친다 | known issue | 중간(MEDIUM) | 수용 | issue-work `바뀌었는지의 판별`의 비교 대상을 바꿀 때, git-pr의 커밋 비교를 바꾸거나 없앨 때, 또는 정리에서는 완료였는데 PR에서 `미검증`이 된 사례가 나올 때 |
| [K-0107](active/K-0107-index-flagged-file-change-invisible-to-verify-diff.md) | Git이 변경을 보지 않도록 표시한 파일을 고치면 검증 뒤 변경 판별이 놓친다 | known issue | 중간(MEDIUM) | 수용 | issue-work `바뀌었는지의 판별`의 비교 명령을 바꿀 때, 구현이나 테스트 파일에 이 표시를 쓰는 저장소에서 위임 경로를 쓰기 시작할 때, 또는 통과 기록과 커밋의 실제 결과가 달랐던 사례가 나올 때 |
| [K-0108](active/K-0108-issue-work-finish-dir-test-plan-lacks-directory.md) | issue-work 러너의 마무리 디렉토리 검사가 디렉토리를 적지 않은 plan으로 통과한다 | 기술부채 | 낮음(LOW) | 수용 | `issue-work/tests/run-tests.sh`의 `fd_plan`·`fd_counted`·`fd_doc`을 고칠 때, 또는 `마무리 문서` 규칙을 바꿀 때 |
| [K-0109](active/K-0109-open-pr-body-keeps-stale-fulfilled-after-review.md) | 이미 연 PR에 리뷰를 반영해도 본문의 지난 `충족`이 그대로 남는다 | known issue | 중간(MEDIUM) | 수용 | 리뷰를 반영한 PR의 본문에 지난 `충족`이 남아 리뷰어가 잘못 읽은 사례가 나올 때, git-pr이나 git-pr-feedback에 연 PR의 본문을 고치는 절차를 둘 때, 또는 git-pr `완료의 정의 대조`의 `검증 뒤 변경`을 바꿀 때 |
| [K-0110](active/K-0110-delegate-answer-table-stage-label-narrow.md) | 대리 답변 표의 `변경 통제의 확장과 완화` 행이 단계를 `구현`으로만 적는다 | 기술부채 | 정보(INFO) | 수용 | `issue-orchestrate` 스킬의 대리 답변 표에서 행이나 `단계` 칸을 고칠 때, 또는 bot이 계획 단계의 확장·완화 질의를 소유자에게 올리지 않은 사례가 나올 때 |
| [K-0111](archive/K-0111-issue-orchestrate-unguarded-rule-sentences.md) | `issue-orchestrate` 러너가 AC에 없는 규칙 문장 9곳이 지워져도 통과한다 | 기술부채 | 낮음(LOW) | 해소(PR #186) | - |
| [K-0112](active/K-0112-runners-delete-root-path-when-mktemp-fails.md) | ai-workspace·issue-work 러너가 임시 디렉토리를 만들지 못하면 최상위 바로 아래 경로를 지우려 한다 | known issue | 중간(MEDIUM) | 수용 | 두 러너의 임시 디렉토리 준비 절이나 아래에 적은 자리를 고칠 때, 관리자 권한으로 실행하는 컨테이너나 CI에서 러너를 부르게 될 때, 또는 러너가 임시 디렉토리 밖의 파일을 지운 사례가 나올 때 |
| [K-0113](active/K-0113-orchestrate-push-check-r100-hides-content-change.md) | push 전 확인이 이전 이슈 파일을 옮기며 내용을 바꾼 것을 `R100`으로 보고 통과시킬 수 있다 | known issue | 중간(MEDIUM) | 수용 | `issue-orchestrate/SKILL.md` `push하기 전의 확인`의 명령이나 허용하는 파일을 고칠 때, 이전 이슈 문서가 내용이 바뀐 채 확인 없이 push된 사례가 나올 때, 또는 issue-work가 시작할 때 이전 이슈를 옮기는 절차를 바꿀 때 |
| [K-0114](active/K-0114-orchestrate-change-stat-misses-ignored-submodule.md) | 완료 보고서의 변경 통계가 무시 설정이 있는 서브모듈의 커밋 변경을 세지 않는다 | known issue | 낮음(LOW) | 수용 | `issue-orchestrate`의 `변경 통계` 명령이나 완료 보고서 템플릿의 같은 줄을 고칠 때, 또는 서브모듈을 쓰는 저장소의 bot에 이 스킬을 적용할 때 |
| [K-0115](active/K-0115-orchestrate-order9-committed-without-report.md) | 순서 9의 워커가 커밋까지 마치고 완료 보고 없이 끝나면 다시 띄울 명령이 없다 | known issue | 중간(MEDIUM) | 수용 | `issue-orchestrate/SKILL.md`에서 순서표의 순서 9나 `다시 띄울 때의 명령` 가운데 순서 9의 항목과 이슈 디렉토리의 위치로 가르는 항목을 고칠 때(순서 10과 11의 항목만 더하거나 고치는 변경은 빼고 본다), 순서 9의 워커가 커밋한 뒤 보고 없이 끝난 사례가 나올 때, 또는 issue-work가 `archive/`로 옮긴 이슈의 재개를 지원하게 될 때 |
| [K-0116](active/K-0116-orchestrate-late-plan-audit-skip-leaves-no-body-draft.md) | 순서 3에서 계획 감사를 포기하면 계획 확정 때 이슈 본문 갱신 여부와 초안이 없다 | known issue | 낮음(LOW) | 수용 | `issue-orchestrate/SKILL.md`의 `이슈 본문 갱신`, `건너뛰는 순서`나 `모델 확인이 먼저`의 `감사가 없는 방식을 고르면`을 고칠 때, 또는 계획 감사를 포기한 이슈에서 이슈 본문 갱신을 묻지 않고 구현을 시작한 사례가 나올 때 |
| [K-0117](active/K-0117-orchestrate-order10-pr-lookup-ignores-base.md) | 순서 10을 다시 띄울 때 다른 베이스 브랜치로 연 PR을 이번 제출로 볼 수 있다 | known issue | 중간(MEDIUM) | 수용 | `issue-orchestrate/SKILL.md` `다시 띄울 때의 명령`의 `순서 10일 때`를 고칠 때, 한 작업 브랜치로 여러 베이스 브랜치에 PR을 여는 저장소의 bot에 이 스킬을 적용할 때, 또는 다른 베이스 브랜치의 PR을 이번 제출로 처리한 사례가 나올 때 |
| [K-0118](active/K-0118-issue-work-committed-l0-new-test-conflict.md) | 이미 커밋한 즉시 수행 변경에 새 테스트를 정하면 판정 수단의 규칙이 서로 어긋난다 | known issue | 중간(MEDIUM) | 수용 | `issue-work/SKILL.md` `## 재평가와 인계`의 `기록을 남기는 방식으로 바꾼 즉시 수행`이나 `### 구현`의 `기존 판정으로 채우는 실패 확인`을 고칠 때, `issue-audit/SKILL.md`에서 테스트 커밋의 순서를 보는 규칙을 고칠 때, 또는 즉시 수행에서 커밋한 기능에 새 테스트를 정한 사례가 나올 때 |
| [K-0119](active/K-0119-issue-work-delegation-model-change-without-target.md) | 위임 중에 바꿀 모델을 정하지 않고 모델 변경을 요청하면 멈출지 이어 갈지 정해지지 않는다 | known issue | 중간(MEDIUM) | 수용 | `issue-work/SKILL.md` `## 재평가와 인계`의 `위임 경로`에 있는 `변경이 필요할 때`나 `사용자가 바꾼 모델`을 고칠 때, `## 위임 경로`의 `중단 조건`을 고칠 때, 또는 위임 중에 모델 이름 없이 변경을 요청받고 AI가 모델을 스스로 고른 사례가 나올 때 |
| [K-0120](active/K-0120-issue-audit-unknown-author-vendor-not-stopped.md) | 작성 모델의 벤더를 모른다고 적힌 이슈도 issue-audit이 안내 없이 감사를 시작한다 | known issue | 중간(MEDIUM) | 수용 | `issue-audit/SKILL.md`의 `감사 모델 확인`을 고칠 때, `issue-work/SKILL.md` `## 재평가와 인계`의 `알 수 없을 때`나 `감사 독립성`을 고칠 때, 또는 벤더를 모르는 모델이 작업한 이슈를 감사하게 될 때 |

## 수명 주기

<!-- 이 구간은 ai-workspace update가 최신본으로 덮어씁니다. 직접 고치면 사라집니다. -->

등재(수용) → 재검토 → 종결(승격 또는 해소)의 한 방향으로 흐릅니다.

| 단계 | 상태 값 | 위치 | 계기와 수행 주체 |
|------|---------|------|------|
| 등재 | `수용` | `active/` | issue-work `--response`의 이관, issue-work 이슈 완료 시 spec 제외 `보류` 항목의 등재, git-pr-feedback의 수용 — 원장 등재 |
| 재검토 | `수용` 유지 | `active/` | 항목의 `재검토 조건` 충족 — issue-audit이 `기등재 K-<번호> 재제기`로 올리거나 git-pr-feedback이 같은 지적을 다시 받을 때, 또는 git-pr `문서 동기화 점검`의 원장 대조가 diff에서 재검토 조건의 대상 변경이나 원인이 남은 상태의 항목 원인 파일 변경을 감지해 권고하고 작성자가 승인할 때. 재제기·권고를 처리한 스킬이 판단 결과를 항목의 `재검토 이력` 표에 남긴다 |
| 종결(승격) | `승격(이슈 #N)` | `archive/` | 재검토 결과 지금 고쳐야 한다고 판단 — 재제기·권고를 처리한 스킬(issue-work `--response` / git-pr-feedback / git-pr `문서 동기화 점검`)이 이슈를 만들고 그 번호를 상태에 적는다 |
| 종결(해소) | `해소(PR #N)` | `archive/` | 원인이 사라짐 — 원인을 고친 작업의 스킬이 해소한 PR 번호를 상태에 적는다. issue-work 새 이슈 시작에서 `함께 해소` 후보로 범위에 넣은 항목은 이슈 완료 시(`--clear`) 적고, git-pr `문서 동기화 점검`의 원장 대조가 종결을 권고해 승인된 항목은 PR 생성 후 git-pr이 적는다. PR 번호를 알기 전에는 확정하지 않는다 |

- 상태가 `승격`·`해소`로 바뀐 항목은 `active/`에서 `archive/`로 옮기고 위 항목 목록을 함께 갱신합니다.
- 옮길 때 그 항목을 가리키는 다른 `.ai/` 문서의 링크(원장 항목 파일끼리의 링크 포함, `.ai/90_issues/archive/` 제외)도 새 경로로 고치고 끊긴 링크가 0건인지 확인합니다. 절차는 옮기는 스킬(issue-work·git-pr·git-pr-feedback)의 들어오는 링크 갱신을 따릅니다.
- 재검토·종결은 **새 항목을 만들지 않고 기존 항목을 갱신**합니다. 같은 결함에 새 `K` 번호를 따면 원장이 중복 보고를 막지 못하고, 갱신을 빠뜨리면 이미 해결된 항목이 `active/`에 남아 이후 감사의 억제 기준이 됩니다.
- 번호는 `active/`·`archive/`를 합쳐 가장 큰 번호 + 1로 채번합니다. archive를 빼고 세면 청산된 항목의 번호를 재사용하게 되어 출처 추적이 깨집니다.
- `active/`의 `수용` 항목만 issue-audit의 기등재 대조 대상입니다. 재검토 조건이 충족되지 않은 항목은 감사에서 신규 발견으로 다시 보고되지 않습니다. 이 대조가 같은 발견의 반복 보고를 막는 지점입니다.

### 상태별 처리 (같은 결함이 다시 올라왔을 때)

같은 결함을 다시 받는 두 소비자(issue-audit·git-pr-feedback)는 일치 항목의 상태에 따라 아래와 같이 갈라 처리합니다. 상태를 보지 않고 "원장에 이미 있음"으로만 판단하면, 한쪽은 회귀를 억제하고 다른 쪽은 종결한 항목을 다시 손대 원장 상태가 어긋납니다.

| 일치 항목의 상태·위치 | issue-audit | git-pr-feedback |
|------|------|------|
| `수용` (`active/`) · 재검토 조건 미충족 | 기등재 참조로만 적고 위험도 집계에서 제외 | 새로 등재하지 않고 기존 항목의 `재검토 이력`에 재확인 기록 (원인이 사라졌으면 아래 종결이 우선) |
| `수용` (`active/`) · 재검토 조건 충족 | `기등재 K-<번호> 재제기` 계보의 신규 발견 | 기존 항목을 갱신 — 계속 수용이면 이력·조건 갱신, 종결이면 상태 변경 + `archive/` 이관 |
| `승격(이슈 #N)` (`archive/`) · 연결 이슈가 열려 있음 | 기등재 참조로만 적고 집계에서 제외 (추적처가 이슈로 옮겨진 상태) | 등재하지 않고 연결된 이슈로 안내 |
| `승격(이슈 #N)` (`archive/`) · 연결 이슈가 닫힘 | `K-<번호> 재발` 계보의 신규 발견 | 새 번호로 등재하고 `출처`에 `K-<번호> 재발` 병기 |
| `해소(PR #N)` (`archive/`) · 결함 재등장 | `K-<번호> 재발` 계보의 신규 발견 | 새 번호로 등재하고 `출처`에 `K-<번호> 재발` 병기 |

- 억제 범위를 `active/수용`과 추적 중인 `승격`으로 한정해야 회귀가 집계에서 사라지지 않습니다. `해소` 항목의 재발은 이미 청산한 결함의 회귀이므로 억제 대상이 아닙니다.
- 연결 이슈의 개폐를 확인할 수단이 없으면 `승격` 항목은 참조 처리를 유지합니다. 확인 실패를 재발 판정으로 바꾸지 않습니다.
- 재발로 판정한 항목은 종결된 항목을 되살리지 않고 **새 번호로 등재**합니다. 되살리면 청산 이력이 흐려지고, 회귀는 이번 판단으로 새로 안고 가는 부채라 수용 사유·재검토 조건을 다시 정해야 합니다.
- 종결(`해소`)은 **재검토 조건 충족 여부와 독립**입니다. 원인이 사라진 항목은 조건이 미충족이어도 `해소(PR #N)`으로 종결해 `archive/`로 옮깁니다. 재검토 조건은 계속 수용할지 다시 볼 시점의 기준이지 종결의 전제가 아닙니다. 종결 주체는 원인을 고친 작업의 스킬이며, 그 스킬에서 원장 등재를 함께 선택했는지와 무관합니다.
