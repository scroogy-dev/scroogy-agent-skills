---
last_synced: 2026-12-23
source_hash: 1b631c3
status: current
---

# git-pr 제출 호출 흐름

## What

PR 제목·본문을 파일로 쓰고, 유형 확인과 승인 게이트를 거쳐 push·PR 생성까지 한다. 승인받은 저장소·SHA를 불변값으로 보관해 생성 직전마다 재확인한다. issue-work 위임 경로로 진행한 이슈만 담은 드래프트 PR(위임 경로 PR)은 유형 확인·미커밋 변경·메시지 승인·임시 파일 삭제를 묻지 않고 제출하며, 가드는 그대로 거친다. 최종 감사를 자동 호출해 받은 위임 이슈는 최종 감사 리포트로 판정한다.

## How

```
git-pr/SKILL.md `## PR 제출`
├── 위임 경로 PR 판정                   # 1단계 전, 이슈 목록을 처음 만들 때와 다시 만들 때(2단계 재수행, 3단계 베이스·소스 변경)마다. 아니게 되면 1단계 유형 확인·3단계 승인, 한 번 아니면 끝까지 승인. git-pr은 issue-work를 호출하지 않고 이슈 문서만 읽음
│   ├── 같은 저장소 이슈                # 모두 `#n`, 다른 저장소 이슈가 하나라도 있으면 아님
│   ├── 모든 이슈가 위임                # 이슈마다 summary `진행 경로`가 `위임`, plan `테스트 계획` 줄이 하나 이상이고 모든 `확인` 칸이 `위임 실행 <짧은 SHA>`, spec AC마다 그 AC의 줄이 하나 이상(spec이나 AC 행이 없으면 아님)
│   │   ├── 검증 뒤 변경                # 이슈마다 아래 `완료의 정의 대조`의 `검증 뒤 변경`에서 바뀐 것이 없어야 함(비교하지 못해도 바뀐 것). 하나라도 바뀌면 위임 경로 PR 아님, 이유를 알리고 승인. git-pr은 판정을 다시 실행하지 않음. 소스 SHA는 1단계 전에는 현재 커밋, 다시 판정할 때는 2단계 기준 SHA(앞선 판정의 커밋과 다르면 다시 판정)
│   │   └── 리포트가 있는 위임 이슈      # 감사를 받은 위임 이슈가 아닌데 최종 감사 리포트가 있으면 판정과 관계없이 위임 경로 PR 아님
│   ├── 이슈 문서 찾기                  # .ai/90_issues/archive/issue-<번호>/ 먼저, 없으면 active/. summary가 없거나 이슈 목록을 만든 diff(`<베이스>...<소스 SHA>`)에 들어 있지 않으면 위임 아님(판정과 위임 경로 이슈에 똑같이)
│   ├── 위임 경로 이슈                  # 같은 저장소 이슈이고 `진행 경로`가 `위임`. 이슈 섹션 본문 규칙 넷은 위임 경로 PR이 아니어도 이슈마다 적용, 승인·질의 생략은 위임 경로 PR에만. 최종 감사 리포트가 있으면 위임 안내와 실행 기록 근거 대신 리포트 판정
│   ├── 감사를 받은 위임 이슈           # 위임 경로 이슈 가운데 summary `감사 실행`이 `자동 호출`이고 `최종 audit 모델` 행의 모델 칸이 비어 있지 않고 `생략`도 아님. `생략한 단계` 줄로 판정하지 않음
│   │   ├── 판정                        # `위임 실행` 조건 대신 셋 모두: 최종 감사 리포트가 있음, 모든 `확인` 칸이 리포트 머리말 `감사 회차`의 `최종 <n>차`, 1단계 충족·2단계 통과나 주의. 하나라도 없으면 위임 경로 PR 아님
│   │   └── 같은 리포트                 # issue-<번호>-audit-report.md 를 99_workspace 먼저, 없으면 archive에서 찾아 판정·결함 질문·완료의 정의 대조가 함께 읽음. active/와 `rejected` 이름은 읽지 않음
│   └── 자체 검증 이슈                  # 교차 감사를 생략한 같은 저장소 이슈. 이 이슈가 든 PR은 위임 경로 PR이 아니며 승인을 늘 받음. 최종 감사 리포트가 있으면 해당하지 않음
│       ├── 기록이 있는 이슈            # diff 안의 summary에서 `진행 경로`가 `위임`이 아니고 `독립 검증`의 구현 값이 `생략`
│       └── 기록이 없는 이슈            # summary가 없고 같은 대화에서 issue-work 즉시 수행으로 진행
├── 1. PR 유형 확인                     # 정식 기본, 기본값도 확인 응답 필수 (--draft 면 이 질의만 생략)
│   ├── 베이스 브랜치 자동 감지         # 원격 기본 브랜치
│   ├── scripts/verify-submit.sh --normalize <URL>   # 베이스·소스 저장소 대조, 포크면 제출 미지원 (메시지만 작성 여부 질의)
│   └── 위임 경로                       # 묻지 않고 드래프트. 정식 PR을 명시하면 위임 경로 PR이 아니고 3단계 승인. 값을 정하지 못해 묻는 질의(베이스 감지 실패, 같은 저장소 판정 불가, 포크)는 그대로
├── 2. 메시지 작성                      # 기준 SHA 고정, 미커밋 변경 있으면 커밋·제외 질의(위임 경로는 묻지 않고 제외), 이후 PR 제목 → PR 메시지 구조 → 문서 동기화 점검 순
│   ├── scripts/validate-title.sh --title '<제목>' | <제목 파일>   # exit 0/1/2. 제목 끝 이슈 토큰은 `#n`이나 `소유자/저장소#n`(섞어 나열 가능, 호스트가 다른 이슈도 이 형식)
│   ├── templates/pr-body-template.md   # 이슈 목록 → 이슈별 첫 화면 5항목(접기 밖, 없으면 `없음`) + 접기 안 헤더 5개(없으면 `없음`)
│   │   ├── 이슈 참조 표기              # 이슈 목록·이슈 헤더·제목 공통. 이슈의 저장소와 베이스 저장소를 `호스트/소유자/저장소`로 맞춰 대소문자 구분 없이 견줌 → 같으면 `#n`, 호스트만 같으면 `소유자/저장소#n`, 호스트가 다르면 이슈 URL, 판정 불가면 다른 저장소 표기, 베이스를 모르면 받은 형식 그대로
│   │   ├── 첫 화면                     # 목적·범위 → 리뷰어 확인 요청(질문) → 리스크·주의사항 → 완료의 정의 대조(`충족 n/m (충족 아닌 AC와 상태)`) → 이번 PR에서 하지 않는 것
│   │   │   ├── 위임 경로 이슈          # 목적·범위 첫 줄 `위임 경로: 교차 감사를 생략한 위임 이슈 (…)`, 리뷰어 확인 요청에 spec `변경 이력`의 `구체화` 행마다 질문, 이번 PR에서 하지 않는 것에 `건너뛴 원장 등재`·`건너뛴 원장 해소 기재`·`건너뛴 문서 동기화 반영` 세 줄(위임 경로 PR이 아니면 뒤 둘은 `없음`, 원장 등재는 spec 제외 `보류` 가운데 같은 출처·대상 항목만 뺌, issue-work 중복 판정 사본)
│   │   │   ├── 감사를 받은 위임 이슈   # 목적·범위 첫 줄 `위임 경로: 다른 벤더 감사를 받은 위임 이슈 (…)`, 리뷰어 확인 요청에 리포트 `## 변경 전부터 있던 결함`마다 원장에 올릴지 질문. 위임 경로 PR이 아니어도 같음
│   │   │   └── 자체 검증 이슈          # 목적·범위 첫 줄 `자체 검증: 교차 감사를 생략한 이슈 (…)`
│   │   ├── 리스크·주의사항             # 목록 첫 세 줄은 이슈마다 `되돌리기`·`영향 범위`·`배포 후 확인`(이 순서, 항상), 다른 위험은 넷째 줄부터
│   │   │   ├── 되돌리기                # 머지 뒤 revert 원복 여부. 신호 네 가지(데이터 변경·저장소 밖 결과·공개 계약·밖에 남는 사본, git-review에 사본) 없으면 `revert로 원복`, 조치를 적을 수 있으면 `추가 조치 필요 (신호·조치)`, 하나라도 없으면 `원복 불가 (신호·조치 없음)`
│   │   │   ├── 영향 범위               # 바뀐 것과 읽거나 호출하는 쪽 한 단계 `(읽는 쪽: …)`, 없으면 `읽는 쪽: 없음`
│   │   │   └── 배포 후 확인            # 이슈 본문 `## 배포 후 확인` 항목을 `; `로 이어 한 줄, 없거나 `없음`이거나 섹션이 없으면 `없음`, 읽지 못하면 `조회 실패 (이슈 본문을 직접 확인)`
│   │   │       └── gh issue view '<이슈 번호>' --repo '<저장소>' --json body -q .body > <임시 파일>   # 종료 코드 0이 아니면 조회 실패. 저장소는 참조의 저장소, `#n`이면 베이스 저장소. gh 없음·미인증이면 github.com일 때만 MCP 폴백
│   │   ├── 완료의 정의 대조            # 대조 목록은 spec 완료의 정의 AC 행(본문 AC 유무와 무관, spec이 없으면 이슈 본문 AC 행, 둘 다 없으면 `없음`, 행 끝 `(R<n>)` 제외). 최종 감사 리포트 `### 완료의 정의(DoD) 대조` 표(99_workspace를 먼저 찾고 없으면 90_issues/archive/issue-<번호>/, 회차 번호가 붙은 파일은 안 씀)의 첫 열 AC 번호로 이음(번호가 같은 행이 하나가 아니면 판정 없음). 이관(plan `테스트 계획`의 `확인` 칸이 `이관`) → 미검증(리포트 행의 AC 문장이 spec AC 문장과 다르거나 `감사 대상 커밋` 뒤에 바뀌었으면 포함) 순으로 보고 그 밖은 리포트 판정 그대로, spec 체크박스는 근거로 안 씀
│   │   │   ├── 위임 경로 대조 근거     # 위임 경로 이슈는 그 AC 줄이 하나 이상이고 모두 `위임 실행 <짧은 SHA>`이며 그 커밋 뒤에 바뀐 것이 없으면 상태 순서보다 먼저 `충족`, 근거 열에 테스트와 SHA(PR head와 맞추지 않음). 최종 감사 리포트가 있으면 쓰지 않음
│   │   │   ├── 자체 검증 대조 근거     # `이관`을 먼저 보고 AC마다 판정, 못 채우면 `미검증`. 기록이 있으면 [D] 줄 하나 이상이 모두 `자체 검증 <짧은 SHA>`이고 나머지 줄에 확인 날짜가 있으며 검증 뒤 변경이 없음, 기록이 없으면 같은 대화의 통과 결과와 검증한 파일 내용이 소스 SHA에 있음. 근거 열에 `자체 검증`
│   │   │   ├── 검증 뒤 변경            # 위 세 근거(리포트·위임 실행·자체 검증)가 함께 씀. git diff --name-only --no-renames --ignore-submodules=none '<기준 커밋>' '<소스 SHA>'. 바뀌었거나 비교하지 못하면 `이관`이 아닌 AC는 `미검증`, 근거 열에 기준 커밋과 바뀐 파일이나 이유
│   │   │   │   ├── 기준 커밋           # 리포트 머리말 `감사 대상 커밋`(줄이 없거나 `미커밋 포함`이면 비교하지 못한 것), 줄마다의 `위임 실행`·`자체 검증` 커밋. 여럿이면 하나라도 바뀌면 바뀐 것
│   │   │   │   ├── 세지 않는 변경      # 다섯(issue-work `### 구현 검증` 사본: 이슈 작업 기록·마무리 문서·체크박스·`확인` 칸·`이관` 줄). 다른 이슈의 커밋과 기본 브랜치 병합으로 바뀐 파일은 셈
│   │   │   │   └── 옮겨진 이슈 문서    # archive로 옮긴 spec·plan은 내용으로 견주고 경로 참조 수정은 세지 않음
│   │   │   └── 실행 증거               # 대조 목록이 비어 요약 줄이 `없음`인 PR만. 접기 안 대조 표 자리에 대화·작업 기록에 있는 실행 결과만 옮김(실행하지 않음) `| 명령 | 결과 | 실행 커밋 |`, 기준 SHA와 다르면 `(기준 SHA와 다름)`, 확인 불가는 `미확인`, 기록 없으면 `실행 기록 없음`
│   │   ├── 접기 안                     # 완료의 정의 대조 표(`| AC | 상태 | 근거 |`, 근거는 plan `테스트 계획`의 테스트와 감사 판정, 못 보는 항목은 누가 보는지·확인 날짜, 이관 AC는 넘긴 원장 항목·이슈 번호와 표지 뒤 확인 날짜) → 전후 예시(동작 차이 없으면 `없음`) → 배경 → 1. 비즈니스 관점 → 2. 테크 관점
│   │   └── 테크 관점                   # 구현 요약 → 호출 흐름 → 실패 경로(없으면 `없음`) → 참고사항
│   │       └── 호출 흐름               # 색인 대신 SSoT 직접 확인(AI-CONTEXT 선언, 선언이 없으면 소스 코드로 보고 AI-CONTEXT가 있을 때만 1줄 알림), 기능별 트리 → 작성 대상 기준 3행 해당 시 바로 다음 mermaid (소제목 없음, `## 시퀀스 다이어그램 작성 규칙`)
│   ├── 문서 동기화 점검                # README·AI-CONTEXT·60_codebase 갱신 권고만, 실행 여부 질의. 위임 경로 PR은 묻지 않고 권고를 PR 끝 블록에 남기고, 점검 뒤 건너뛴 목록 줄을 채움
│   │   └── 원장 대조                   # .ai/70_ledger/index.md active/ 항목의 재검토 조건·원인 vs diff → 재검토 이력·종결 권고, 승인분만 반영, 해소는 4단계로
│   │       └── 승격 이관               # 이슈 생성 별도 승인 → 승격(이슈 #N) → archive/ → index 항목 목록 → 4단계 원장 해소 기재의 들어오는 링크 갱신
│   └── 산출: .ai/99_workspace/pr-<이슈>-title.md·pr-<이슈>-body.md   # 1회만 쓰고 이후 파일 참조. 다른 저장소 이슈도 파일 이름에는 번호만
├── 3. 최종 제시 및 승인 (생략 불가)     # 제목 전문, 본문 경로+요약(이슈 목록·리뷰어 확인 요청·리스크·이슈별 되돌리기·영향 범위 두 줄 그대로·미충족 완료 항목·결정사항), 대상 저장소·베이스·소스·SHA·동기화 상태·유형, push 여부·원격. 예외는 위임 경로 PR뿐: 질의 없이 보고로 남기고 push·대상 원격은 위임 승인에 포함, 저장소·SHA는 그대로 불변 보관
└── 4. PR 생성                         # 아래 확인·push 네 명령은 줄 끝 && 체인, 앞 확인이 실패하면 뒤 명령을 실행하지 않음. 위임 경로 PR도 같은 확인을 하고, 강제 push가 필요하거나 확인이 실패하면 중단·보고 뒤 git-pr의 별도 승인
    ├── verify-submit.sh --remote <원격> --repo <승인 저장소>          # fetch·push URL이 모두 승인 저장소와 같고 push URL 1개일 때만, 정규화 실패 행은 URL 원문 없이 종류·기대 형식
    ├── verify-submit.sh --branch <소스> --expect <SHA>              # 로컬 head 재확인
    ├── git push -u <원격> <소스>                                     # 승인받은 경우만
    ├── verify-submit.sh --remote <원격> --branch <소스> --expect <SHA>   # ls-remote 완전 ref 1행·SHA 일치
    ├── gh pr create [--draft] --repo --base --head --title "$(cat …)" --body-file   # 확인과 생성 사이에 다른 동작 금지
    │   └── 폴백: GitHub MCP create_pull_request (github.com 한정, 승인값 전부 명시)
    ├── gh pr view <번호> --json headRefOid                            # 생성 후 승인 SHA 대조
    ├── 원장 해소 기재                                                  # 종결 승인 항목만: 해소(PR #<번호>) → archive/ → index → 들어오는 링크 갱신, 커밋·push 별도 승인. 위임 경로 PR은 하지 않음
    │   └── 들어오는 링크 갱신                                          # index 갱신 뒤·커밋과 push 앞, 옮긴 항목을 가리키는 .ai/ 링크(같은 디렉토리 원장 링크 포함, 90_issues/archive/ 제외)를 새 경로로
    │       └── scripts/check-ledger-links.sh '.ai'                     # 끊긴 원장 링크 1행씩·exit 1, 이동과 무관한 기존 끊김은 목록으로 알리고 질의
    └── 임시 파일 삭제 질의                                            # 대조 통과·보고 뒤에만. 위임 경로 PR은 묻지 않고 보존
```

### 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant SK as git-pr/SKILL.md
    participant GIT as git
    participant VS as verify-submit.sh
    participant VT as validate-title.sh
    participant GH as gh
    participant MCP as GitHub MCP
    participant CL as check-ledger-links.sh

    Note over SK: 위임 경로 PR 판정 (같은 저장소 이슈, 모든 이슈의 진행 경로가 위임, AC마다 위임 실행 줄이나 감사를 받은 위임 이슈의 리포트 조건 셋, diff 안의 summary만 읽음)
    SK->>GIT: diff --name-only --no-renames --ignore-submodules=none 검증 커밋 소스 SHA (위임 이슈마다)
    GIT-->>SK: 검증 뒤에 바뀐 파일
    Note over SK: 세지 않는 변경 밖의 변경이 있거나 비교하지 못하면 위임 경로 PR이 아님
    Note over SK: 1단계 PR 유형 확인 (--draft면 질의 생략, 위임 경로 PR은 묻지 않고 드래프트)
    SK->>GIT: 원격 기본 브랜치, 베이스·소스 원격 URL 조회
    GIT-->>SK: 베이스 브랜치, 원격 URL
    SK->>VS: --normalize 베이스·소스 원격 URL
    VS-->>SK: 호스트/소유자/저장소
    opt 저장소가 다름 (포크)
        Note over SK: 제출 미지원 안내, 메시지만 작성할지 질의
    end
    Note over SK: 2단계 기준 SHA 고정, 미커밋 변경은 커밋·제외 질의
    SK->>VT: --title 제목 또는 제목 파일
    VT-->>SK: exit 0 통과 / 1 위반 사유 / 2 사용오류
    Note over SK: 본문은 템플릿 구조, 이슈마다 첫 화면 5항목과 접기 안 헤더 5개
    Note over SK: 리스크·주의사항 첫 세 줄은 되돌리기(신호로 값 결정), 영향 범위(읽는 쪽 한 단계), 배포 후 확인
    SK->>GH: gh issue view 이슈 번호 --repo 저장소 --json body (이슈마다)
    GH-->>SK: 이슈 본문 (실패면 배포 후 확인: 조회 실패)
    Note over SK: 완료의 정의 대조는 spec AC 행을 리포트 표의 AC 번호로 이어 판정을 그대로 옮김, 리포트나 판정이 없거나 AC 문장이 다르면 미검증, 검증한 커밋 뒤에 바뀌었거나 비교하지 못해도 미검증
    opt 대조 목록이 비어 요약 줄이 없음
        Note over SK: 대조 표 자리에 대화·작업 기록의 실행 결과를 명령·결과·실행 커밋 표로 옮김, 없으면 실행 기록 없음
    end
    Note over SK: 호출 흐름은 트리 다음 mermaid (작성 대상 기준 해당 시), 실패 경로는 그 다음
    Note over SK: 문서 동기화 점검·원장 대조는 권고, 승인분만 반영
    Note over SK: 제목·본문 파일을 1회만 쓰기
    Note over SK: 3단계 최종 제시 및 승인 (생략 불가, 요약에 리뷰어 확인 요청·이슈별 되돌리기와 영향 범위·미충족 완료 항목)
    alt 거절
        Note over SK: 제출 없이 종료, 제목·본문 파일 경로 안내
    else 승인, 또는 위임 경로 PR이라 질의 없이 보고 (대상 저장소·SHA 불변 보관)
        SK->>VS: --remote 승인한 원격 --repo 승인 저장소
        VS->>GIT: remote get-url (fetch URL, push URL 전체)
        GIT-->>VS: 현재 URL
        VS-->>SK: exit 0 일치 / 1 위반 사유 (push URL 0개·2개 이상·다른 저장소)
        Note over SK: 확인·push는 && 체인, 실패하면 뒤 명령 없이 중단
        SK->>VS: --branch 소스 --expect 승인 SHA
        VS-->>SK: exit 0 일치 / 1 불일치
        opt push 승인
            SK->>GIT: push -u 승인한 원격 소스
        end
        SK->>VS: --remote 원격 --branch 소스 --expect 승인 SHA
        VS-->>SK: exit 0 일치 / 1 불일치·다중 ref
        alt gh 사용 가능
            SK->>GH: pr create [--draft] --repo --base --head --title --body-file
            GH-->>SK: PR 번호·URL
        else gh 없음·미인증 (github.com 한정)
            SK->>MCP: create_pull_request (승인값 전부 명시)
            MCP-->>SK: PR 번호·URL
        end
        SK->>GH: pr view PR 번호 --json headRefOid
        GH-->>SK: head SHA (승인 SHA와 대조)
        opt head SHA 일치, 종결 승인 항목 있음 (위임 경로 PR은 없음)
            Note over SK: 해소(PR 번호) 기재 → archive/ 이관 → index 갱신 → 들어오는 링크 갱신
            SK->>CL: '.ai'
            CL-->>SK: exit 0 무출력 / 1 끊긴 링크 1행씩
            Note over SK: 커밋·push는 별도 승인
        end
        Note over SK: 대조 통과·보고 뒤 임시 파일 삭제 질의 (위임 경로 PR은 묻지 않고 보존)
    end
```

생략한 호출은 위 트리에서 확인한다.

## Why

- 각 가드의 근거는 `git-pr/SKILL.md` `## PR 제출` 1~4단계 본문에 작성자가 기재했다. 포크 미지원, 승인값 불변 보관, 원격 이름은 가변 별칭이라 URL 재정규화, `ls-remote` tail 패턴 위험, `--repo`·`--head` 생략 금지, 승인값 셸 보간 금지가 그것이다.
- 제목이 Conventional Commits를 따르는 이유는 `## PR 제목`(Squash Merge 시 커밋 메시지가 됨).
- 원장 [K-0003](../../70_ledger/active/K-0003-approved-file-content-unverified.md): 승인한 제목·본문 파일의 내용 동일성은 제출 직전에 검증하지 않는다(수용).
- 첫 화면 5항목과 접기 안 구성, 완료의 정의 대조를 최종 감사 리포트 판정으로 정하고 spec 체크박스를 쓰지 않는 이유, 승인 요약에 미충족 완료 항목을 더한 결정은 [ADR 0026](../../50_adr/active/0026-acceptance-criteria-across-issue-spec-pr.md). 대조 목록을 spec AC 행으로 두고 리포트 표의 AC 번호로 잇는 규칙은 [ADR 0031](../../50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md). PR 이해를 돕는 수단 가운데 보류한 것은 원장 [K-0020](../../70_ledger/active/K-0020-quiz-link-to-pr-and-task-deferred.md)(퀴즈 연결)·[K-0021](../../70_ledger/active/K-0021-microworld-generation-deferred.md)(마이크로월드)·[K-0022](../../70_ledger/active/K-0022-doc-profile-flow-substitute-format-deferred.md)(doc 저장소의 호출 흐름 대체 형식).
- 리스크·주의사항 첫 두 줄(`되돌리기`·`영향 범위`)의 자리·신호·값·형식, 신호 목록 원본을 이 스킬에 두고 git-review에 사본을 두는 결정, 승인 요약에 두 줄을 보이는 결정, AC 없는 PR의 실행 증거(실행하지 않고 옮기기만 함)는 [ADR 0033](../../50_adr/active/0033-pr-merge-risk-lines-and-run-evidence.md). 셋째 줄 `배포 후 확인`을 더해 첫 세 줄이 된 결정과 이슈 본문 조회(MCP 폴백 github.com 한정)는 [ADR 0034](../../50_adr/active/0034-ac-judgment-timing-and-post-deploy-check.md). 다른 저장소 이슈를 `소유자/저장소#n`(호스트가 다르면 이슈 URL)으로 남기는 표기는 [PR 제출 요건](../../40_domain/specs/git-pr-submission.md)의 `이슈 참조 표기`이며, 이 표기로 `#n`으로만 남기던 원장 [K-0069](../../70_ledger/archive/K-0069-pr-issue-list-cross-repo-reference.md)의 원인이 사라졌다. 다른 저장소 이슈의 AC 대조 근거를 번호만으로 고르는 한계는 원장 [K-0081](../../70_ledger/active/K-0081-git-pr-external-issue-ac-evidence-by-number.md), 번호가 같은 다른 저장소 이슈의 초안 파일 이름 충돌은 원장 [K-0082](../../70_ledger/active/K-0082-git-pr-draft-file-name-cross-repo-same-number.md)(둘 다 수용).
- 정책: [외부 공개 행위 승인 게이트](../../40_domain/policies/local/external-action-approval-gate.md)(git-pr·git-pr-feedback·git-review-quiz·issue-work --clear 공통). 제출까지 확장한 결정과 유형 확인·승인 게이트 필수화는 [ADR 0011](../../50_adr/active/0011-git-pr-submission-and-approval-gate.md).
- 계약: [GitHub 연동 수단](../../30_contract/github-integration.md)(gh 기본·MCP 폴백 github.com 한정, `refs/heads/` 완전 ref, 동적 인자 인용). 명세: [PR 제출 요건](../../40_domain/specs/git-pr-submission.md)(절차, 문서 동기화 점검 표).
- 원장 대조와 PR 생성 후 해소 기재(PR 번호를 알 때만 확정)는 [ADR 0018](../../50_adr/active/0018-ledger-proactive-review-and-resolve-timing.md). 원장 항목을 옮긴 뒤 들어오는 링크 갱신과 끊긴 원장 링크 검사 헬퍼는 [ADR 0021](../../50_adr/active/0021-ledger-archive-move-link-update.md).
- 위임 경로 PR만 승인 질의 없이 제출하는 예외, 판정 조건과 재판정 시점, 위임 기록의 유효 범위, 위임 경로 이슈의 본문 규칙 넷은 [ADR 0037](../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md). 원래 위임 PR이 머지되기 전에 갈라져 기본 브랜치를 베이스로 둔 브랜치가 세지 않는 변경만 더하면 지난 위임 기록으로 승인 없이 제출되는 한계는 원장 [K-0093](../../70_ledger/active/K-0093-git-pr-delegation-record-reused-by-pre-merge-branch.md)(수용).
- 자체 검증 이슈의 정의와 대조 근거, 첫 화면 안내, 최종 감사 리포트의 우선순위, 제출 승인 유지는 [ADR 0038](../../50_adr/active/0038-issue-work-start-choice-and-self-verification.md).
- 감사를 받은 위임 이슈의 정의와 판정 조건 셋, 같은 리포트 하나를 읽는 규칙, 첫 화면 안내와 결함 질문은 [ADR 0039](../../50_adr/active/0039-issue-work-audit-auto-call.md). 머지 전 분기 브랜치가 지난 감사 기록을 쓰는 한계도 K-0093으로 수용한다.
- 검증한 커밋 뒤의 변경을 세 근거에 똑같이 비교하는 결정은 [ADR 0026](../../50_adr/active/0026-acceptance-criteria-across-issue-spec-pr.md), 위임 경로 PR 조건에 넣은 결정은 [ADR 0037](../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md). 짧은 SHA와 이름이 같은 태그나 브랜치가 있거나([K-0105](../../70_ledger/active/K-0105-short-sha-same-name-ref-hides-post-verify-change.md)) Git이 보지 않도록 표시한 파일로 판정이 통과했으면([K-0107](../../70_ledger/active/K-0107-index-flagged-file-change-invisible-to-verify-diff.md)) 비교가 변경을 놓쳐 `충족`과 승인 없는 제출로 이어질 수 있다. plan Task N에 없는 문서를 고친 정상 이슈가 `미검증`이 되는 경우는 [K-0098](../../70_ledger/active/K-0098-self-verify-unlisted-doc-after-finish-marks-unverified.md). 모두 수용했다.
- 제목·본문을 파일에 1회만 쓰고 삭제 질의를 SHA 대조 뒤에 두는 정리 시점(A+B)은 [ADR 0013](../../50_adr/active/0013-long-output-single-file-generation.md).
- 테크 관점 호출 흐름의 트리 다음에 시퀀스 다이어그램을 두는 결정과 `## 시퀀스 다이어그램 작성 규칙` 사본 유지(원본 code-map)는 [ADR 0025](../../50_adr/active/0025-sequence-diagram-extended-to-git-pr-and-review-context.md). 사본 대조가 라벨·리터럴만 보는 한계는 원장 [K-0019](../../70_ledger/active/K-0019-seq-copy-literal-check-misses-meaning-change.md)(수용).
- 헬퍼·테스트 배치는 [ADR 0001](../../50_adr/active/0001-skill-deterministic-helper-test-convention.md).
