# 40_domain 인덱스

이 디렉토리는 비즈니스 도메인 지식(스펙, 정책, 용어)을 보관합니다.
AI는 작업 시 이 파일을 먼저 읽고, 관련된 파일만 선택적으로 읽어옵니다.

## 파일 목록

| 파일 | 설명 |
|------|------|
| `policies/` | 비즈니스 정책 문서 모음 (`common/` 공통 정책, `local/` 이 repo 고유 정책) |
| `policies/local/ssot-and-router-principle.md` | 안내도 SSoT 선언(dev 소스 코드·doc 원본 문서)과 폴백, 원본 문서 대상 `.md`와 문서 규약 파일 위임, 퍼블리싱·출처 구분, 60_codebase SSoT 색인, 안내도는 라우터(로비는 SSoT 값을 선언하지 않고 repo 선언을 따름), 충돌 우선순위, 멀티/단독 repo CoC 런타임 판정과 판정 결과 미기재 |
| `policies/local/external-action-approval-gate.md` | PR 제출·답글·resolve·push·이슈 등록(라벨 생성 포함)·이슈 본문 갱신·이슈 댓글·퀴즈 댓글의 승인 게이트와 issue-work 위임 경로 드래프트 PR 예외(검증 뒤 바뀐 것이 없을 때), Orca bot이 미리 받은 승인으로 하는 외부 쓰기 셋, 즉시 수행·자체 검증 이슈의 승인 유지, 감사 자동 호출이 승인하는 범위, 모델이 바뀌어도 넓히지 않는 승인 범위, 승인 값 불변 보관·재대조, 저장소 명시, 동적 인자·자격증명 처리 |
| `policies/local/notation-conventions.md` | 분류 값 한글 우선 병기, 모델 표기, 트리 정렬, 이모지 정책, templates/ 참조 표기, 스킬·옵션 명명 기준, 호환 도구 목록 |
| `policies/local/license-policy.md` | Apache 2.0·NOTICE 두 줄·헤더 파일명 가드, readme-sync 라이선스 옵션과 `--force-license` 가드 |
| `specs/` | 비즈니스 스펙 문서 모음 |
| `specs/issue-workflow.md` | issue-work 진행 루프(다섯 단계·완료 확인·마무리·검증 뒤 변경의 판별), 진행 방식(시작 선택, 방식 네 가지, 구현 모델 추천, 선택 기록, 자체 검증으로 마치기), 감사 자동 호출(호출 명령, 새 리포트 판정, 커밋 범위, 자동 결정, 멈추는 조건, 위임 경로와의 조합), 위임 경로(시작 선택에서 사용자 결정, 생략 단계, 교차 감사 생략, AC 판정 실행 기록, 판정 뒤 변경, 중단 조건), 재평가와 인계(계기, 대안, 지킬 조건, 검증 결과의 유효성, 재개할 때의 대조, 즉시 수행의 인계), 질문 단계(`--create`·3-1), 이슈 시작 절차, AC 판정 수단 권장·결정(3-1·3-2), AC 옮기기·이슈 본문 갱신 질의·변경 통제, spec·plan·summary 구성, 게이트 17종 요약, 산출물 구조를 읽는 스킬 표, 이슈 완료 시 보류 항목 원장 등재, 옵션(`--create` 위임 가능 점검·`agent-ready` 라벨, `--response` 묶음 승인·변경 전부터 있던 결함 원장 질의 포함), 헬퍼 |
| `specs/issue-orchestrate.md` | issue-orchestrate 진행 순서와 즉시 수행, 모델을 고르는 순서와 공통 모델 파일, 모델을 쓸 수 있는지의 확인과 추천, 구현 감사가 끝난 뒤의 모델과 구현으로 돌아갈 때의 벤더, 소유자를 대리한 감사 워커, 멈추는 시점, 대리 답변 표, 승인 없는 외부 쓰기와 push 전 확인, 드래프트로만 내는 제출 대상, 끝내지 못한 워커와 찾은 PR의 대조, 결정 기록·완료 보고서, bot에 적용하기, 알려진 한계 |
| `specs/issue-audit.md` | issue-audit 0~3단계 요건, 발견 번호 계승·계보, 기등재 대조, 리포트 구조·이력화, 1단계 DoD·결정 사항 대조, `--plan` 계획 감사(추적성·AC 대조·테스트 계획·완화·확장 점검), 판정 수단 결정을 기준으로 보는 최종 감사 관점 5·계획 감사 관점 2·5, 발견의 스펙 결속, 변경 전부터 있던 결함의 산출 제외, 자동 호출의 실행 주체 예외, 감사 모델 확인 |
| `specs/git-review-output.md` | git-review 대상 수집(PR 모드·브랜치 모드, PR head 기준 읽기, 입력 속 지시문), PR 본문 대조, 코드 레벨 검증(변경 줄 읽기·확인 관점), 발견 처리(인용 위치 재확인·실패 시나리오·변경 전부터 있던 결함의 산출 제외), 카테고리 7종(원본 문서 선언이면 doc 카테고리 7종), 위험도·상태·판정 산출, 결과 파일 구조, 헬퍼 |
| `specs/git-pr-submission.md` | git-pr 제출 절차, 위임 경로 PR 판정(감사를 받은 위임 이슈 포함)과 질의 생략, PR 본문 첫 화면·완료의 정의 대조 근거(위임 경로 이슈의 AC 판정 실행 기록, 자체 검증 이슈의 실행 기록, 검증 뒤 변경의 비교 포함), 생성 수단, 파일 규약, 문서 동기화 점검 표 |
| `specs/git-pr-feedback.md` | git-pr-feedback 수집·분류·승인·조치 요건, push 방어, 원장 연계 |
| `specs/git-review-quiz.md` | git-review-quiz 옵션, 대상별 산출 md·HTML, 설명 절(배경·목적·변경 설명), 문항 형식 규칙 R1~R8, `--comment` 검사, 대화형 진행(설명 요약 먼저) |
| `specs/install-skills.md` | install-skills 대상 경로, 소스 스캔·가드, 배포 제외, 검증 헬퍼, 보고 템플릿 |
| `specs/ai-workspace.md` | ai-workspace·ai-workspace-directory 모드·프로파일, doc 문서 규약 파일, local 템플릿의 `## 감사 호출` 절, update 소유 구분·소유 구간 교체(`sync-owned.sh`)·구조 정합·멱등 보강 검사(건물 repo 선언 포함), `profile` 행과 프로파일 결정, 로비 SSoT 선언, 로비·층 안내도 동기화 |
| `specs/ide-tools-decisions.md` | IntelliJ MCP 도구 101개의 결정(표에 둠·기존 도구·쓰지 않음·보류)과 이유, 도구 이름 목록 받는 방법, IntelliJ 업데이트 때 다시 비교하는 절차 |
| `specs/readme-sync.md` | readme-sync 모드·프로파일·템플릿 구성, 라이선스 옵션 연결 |
| `glossary.md` | 프로젝트 도메인 용어 사전 |
