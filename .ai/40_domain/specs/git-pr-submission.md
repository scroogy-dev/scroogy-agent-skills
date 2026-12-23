---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/58
last_harvested: 2026-12-23
---

# PR 제출(git-pr) 요건

## 요건

- 제목은 Conventional Commits 형식이며 `validate-title.sh`로 검사한다. 본문은 이슈별 비즈니스·테크 관점이며 형식은 `templates/pr-body-template.md`다.
- 이슈 참조 표기: 이슈 목록·이슈 헤더·제목 끝 이슈 번호 나열에 같은 표기를 쓴다. 이슈의 저장소(참조가 `소유자/저장소#n`·이슈 URL이면 그 저장소, `#n`만 있으면 베이스 저장소)를 베이스 저장소와 `호스트/소유자/저장소`로 맞춰 대소문자를 구분하지 않고 견준다. 같으면 `#n`, 호스트가 같고 저장소가 다르면 `소유자/저장소#n`, 호스트가 다르면 이슈 URL로 적는다. 판정할 수 없으면 다른 저장소 표기로 적고, 베이스 저장소를 몰라 호스트도 견줄 수 없으면 받은 형식 그대로 적는다. 제목 규격은 URL을 받지 않아 호스트가 다른 이슈도 제목에는 `소유자/저장소#n`으로 적고, 제목·본문 파일 이름에는 저장소를 떼고 번호만 쓴다. git-qa는 PR 본문의 이 참조를 그 저장소의 이슈로 읽는다 (#162).
- PR 본문 이슈 섹션: 첫 화면(접기 밖)은 목적·범위 → 리뷰어 확인 요청(사람이 판단할 결정·트레이드오프를 질문으로) → 리스크·주의사항 → 완료의 정의 대조(`충족 n/m`과 충족이 아닌 AC의 번호·상태) → 이번 PR에서 하지 않는 것 5항목이다. 접기 안은 완료의 정의 대조 표 → 전후 예시 → 배경 → 비즈니스 관점 → 테크 관점(구현 요약·호출 흐름·실패 경로·참고사항) 5헤더다. 10개 모두 항상 두고 내용이 없으면 `없음`을 적으며, 동작 차이가 없는 변경의 전후 예시도 `없음`이다 (#130).
- 완료의 정의 대조 근거: 최종 감사 리포트 `issue-<번호>-audit-report.md`의 `### 완료의 정의(DoD) 대조` 표다. 리포트는 `.ai/99_workspace/`에서 먼저 찾고 없으면 `.ai/90_issues/archive/issue-<번호>/`에서 찾으며, 회차 번호가 붙은 파일은 쓰지 않는다 (#145 최종 감사 6차). 대조 목록은 spec의 AC 행이고 리포트 표의 첫 열 AC 번호로 잇는다. 대조 근거와 전후 예시는 diff·테스트·감사 리포트에서 확인한 것만 적는다 (#130, #145).
  - 대조 목록: 이슈 본문의 AC 유무와 관계없이 같다. spec이 없으면 이슈 본문의 AC 행을 쓰고 본문에도 AC가 없으면 `없음`을 적는다. `충족 n/m`의 m은 대조 목록의 AC 개수이고, 행 끝의 `(R<n>)`은 옮기지 않는다.
  - AC 상태: `이관` → `미검증` 순서로 먼저 맞는 값을 쓰고, 그 밖은 리포트 판정(충족·부분 충족·미충족)을 그대로 옮긴다. 리포트가 없거나 번호가 같은 행이 하나가 아니거나, 리포트 행의 AC 문장이 spec의 AC 문장과 다르거나, 판정 불가(N/A)면 `미검증`이다. `이관`은 plan `테스트 계획`의 `확인` 칸에 `이관`이 적힌 AC다 (#145 최종 감사 4차). `이관` AC의 근거에는 넘긴 원장 항목이나 이슈 번호와 표지 뒤에 남긴 확인 날짜를 적는다 (#145 최종 감사 5차). spec 체크박스만으로 충족으로 세지 않는다.
  - 검증 뒤 변경 (#183): 검증한 커밋과 제출할 소스 SHA를 비교해, 그 뒤에 구현이나 판정 기준이 바뀌었으면 `이관`이 아닌 AC는 `충족`으로 두지 않고 `미검증`으로 둔다. 리포트의 부분 충족과 미충족 판정도 옮기지 않는다. 최종 감사 리포트, 위임 경로 대조 근거, 자체 검증 기록이 모두 이 규칙을 쓴다.
    - 기준 커밋: 리포트 머리말의 `감사 대상 커밋`, 그 AC 줄마다의 `위임 실행` 커밋, `[D]` 줄마다의 `자체 검증` 커밋이다. 여럿이면 하나라도 그 뒤에 바뀐 것이 있을 때 바뀐 것으로 본다.
    - 세지 않는 변경: 이슈 작업 기록, 마무리 문서, 체크박스, `확인` 칸, `이관` 줄 다섯이며 issue-work 구현 검증 목록의 사본이다. 다른 이슈의 커밋이나 기본 브랜치 병합으로 바뀐 파일은 세므로, 통합 배포 PR에서는 먼저 검증한 이슈가 `미검증`이 될 수 있다.
    - 비교하지 못할 때: 커밋을 찾을 수 없거나, 비교 명령이 실패하거나, 리포트에 `감사 대상 커밋` 줄이 없거나 `미커밋 포함`이 있으면 바뀐 것으로 본다. 근거 열에 기준 커밋과 바뀐 파일이나 비교하지 못한 이유를 적는다.
    - 옮겨진 이슈 문서: `--clear`가 archive로 옮긴 spec·plan은 경로 대신 내용으로 견주고, 이관에 맞춰 고친 경로 참조는 세지 않는다.
    - 알려진 한계: 짧은 SHA와 이름이 같은 태그나 브랜치가 바뀐 커밋을 가리키면 비교가 비어, 바뀐 구현이 `충족`으로 적히고 위임 이슈의 PR이 승인 없이 제출될 수 있다([K-0105](../../70_ledger/active/K-0105-short-sha-same-name-ref-hides-post-verify-change.md)). Git이 변경을 보지 않도록 표시한 파일로 판정이 통과했으면 그 내용이 없는 커밋이 `충족`으로 적힐 수 있다([K-0107](../../70_ledger/active/K-0107-index-flagged-file-change-invisible-to-verify-diff.md)). 마무리 뒤에 plan Task N에 없는 문서를 고치면 정상으로 마친 이슈도 `미검증`이 된다([K-0098](../../70_ledger/active/K-0098-self-verify-unlisted-doc-after-finish-marks-unverified.md)). 모두 수용했다.
    - 범위 밖: 이미 연 PR의 본문을 리뷰 반영 뒤에 고치는 절차는 없다. git-pr을 실행할 때만 판정한다.
  - 근거 열: plan `테스트 계획`이 그 AC에 적은 테스트와 감사 판정을 적는다. `테스트로 못 보는 항목`의 줄은 누가 보는지와 사용자가 확인한 날짜를 적는다.
  - 실행 증거: 대조 목록이 비어 `없음`을 적은 PR은 요약 줄을 `없음` 그대로 두고, 접기 안 대조 표 자리에 `| 명령 | 결과 | 실행 커밋 |` 표를 둔다. 대화와 작업 기록에 이미 있는 결과만 옮기고 git-pr은 테스트를 실행하지 않는다. 실행 커밋이 기준 SHA와 다르면 `(기준 SHA와 다름)`, 확인할 수 없으면 `미확인`을 적고, 옮길 기록이 없으면 `실행 기록 없음` 한 줄을 둔다 (#152).
- 머지 위험 두 줄: 이슈마다 첫 화면 `리스크·주의사항` 목록의 첫 두 줄로 `되돌리기`, `영향 범위`를 항상 둔다. `되돌리기`는 머지 뒤 원복만 다루며 값은 `revert로 원복`·`추가 조치 필요`·`원복 불가`다. 원복이 어려운 변경의 신호 4개(저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 의존하는 공개 계약 변경, 저장소 밖에 남는 사본)가 없으면 `revert로 원복`이고, 있으면 신호와 조치(또는 조치가 없는 이유)를 붙인다. `영향 범위`는 바뀐 것과 읽거나 호출하는 쪽 한 단계다. 신호 목록의 원본은 git-pr이고 git-review에 사본이 있다 (#152).
- 배포 후 확인 줄: 머지 위험 두 줄 다음 셋째 줄에 `배포 후 확인:`을 항상 두어 이슈 본문 `## 배포 후 확인` 항목을 옮긴다. 다른 위험은 넷째 줄부터 적는다. 여럿이면 `; `로 이어 한 줄에 적고, 항목이 없거나 `없음`이거나 섹션이 없으면 `배포 후 확인: 없음`, 이슈 본문을 읽지 못하면 `배포 후 확인: 조회 실패 (이슈 본문을 직접 확인)`을 적는다. 이슈마다 `gh issue view '<이슈 번호>' --repo '<저장소>' --json body -q .body`로 본문을 임시 파일에 받고 종료 코드가 0이 아니면 조회 실패다. `gh`가 없거나 인증되지 않았으면 `github.com`일 때만 GitHub MCP로 읽는다 (#156).
- 절차: PR 유형 확인(정식/드래프트, `--draft`면 생략) → 제목·본문 파일 생성(`.ai/99_workspace/pr-<이슈번호>-title.md`·`-body.md`) → 최종 제시(제목 전문 + 본문 파일 경로 + 요약(이슈 목록·리뷰어 확인 요청·리스크·주의사항·되돌리기·영향 범위·미충족 완료 항목·결정사항) + 대상 저장소·베이스·소스·SHA·동기화 상태) → 승인 → 생성 → head SHA 대조 → 원장 해소 기재(원장 대조에서 종결을 승인받은 항목이 있을 때만, 생성된 PR 번호로 `해소(PR #N)` 기재 → `archive/` 이관 → index 갱신 → 들어오는 링크 갱신, 커밋·push는 별도 승인) → 임시 파일 삭제 질의.
- 위임 경로 PR: issue-work 위임 경로로 진행한 이슈의 드래프트 PR은 승인 질의 없이 제출한다. 아래 두 조건을 모두 채울 때만 위임 경로 PR이고, 아니면 지금처럼 승인을 받는다. 작성자가 정식 PR을 명시해도 위임 경로 PR이 아니다 (#169).
  - 같은 저장소 이슈: PR이 다루는 이슈가 모두 `#n`이다.
  - 모든 이슈가 위임: 이슈마다 summary `진행 경로`가 `위임`이고, plan `테스트 계획`의 줄이 하나 이상이며 모든 줄의 `확인` 칸이 `위임 실행 <짧은 SHA>`이고, spec 완료의 정의의 AC마다 그 AC의 줄이 하나 이상 있다. spec을 찾지 못하거나 AC 행이 없으면 아니다.
  - 감사를 받은 위임 이슈 (#171): summary `진행 경로`가 `위임`, `감사 실행`이 `자동 호출`이고 `최종 audit 모델` 행의 모델 칸이 비어 있지 않고 `생략`도 아닌 같은 저장소 이슈다. 위의 `위임 실행 <짧은 SHA>` 조건 대신 아래 셋을 모두 채울 때만 위임으로 센다. 나머지 조건은 그대로다.
    - 최종 감사 리포트가 있다. 리포트는 `완료의 정의 대조`와 같은 순서로 찾고 `active/`와 `rejected` 이름의 리포트는 읽지 않는다.
    - 모든 줄의 `확인` 칸이 그 리포트 머리말 `감사 회차`의 번호에 대응하는 `최종 <n>차`다.
    - 그 리포트의 1단계 상태가 충족(PASS)이고 2단계 상태가 통과(PASS)나 주의(WARN)다.
  - 검증 뒤 변경 (#183): 이슈마다 위 `검증 뒤 변경`에서 바뀐 것이 없어야 한다. 하나라도 바뀌었거나 비교하지 못했으면 위임 경로 PR이 아니다. 감사를 받은 위임 이슈에도 똑같이 적용한다. git-pr은 판정을 다시 실행하거나 issue-work로 되돌리지 않고, 바뀐 파일이나 비교하지 못한 이유를 알린 뒤 유형 확인과 승인을 거친다.
  - 리포트가 있는 위임 이슈 (#183): 감사를 받은 위임 이슈가 아닌 위임 이슈에 최종 감사 리포트가 있으면 리포트 판정과 관계없이 위임 경로 PR이 아니다.
  - 이슈 문서: archive 다음 active에서 찾고, 이슈 목록을 만든 diff(`<베이스>...<소스 SHA>`)에 들어 있는 summary만 읽는다. 머지 전에 갈라져 기본 브랜치를 베이스로 둔 브랜치가 세지 않는 변경만 더하면 지난 기록으로 승인 없이 제출되는 한계는 원장 [K-0093](../../70_ledger/active/K-0093-git-pr-delegation-record-reused-by-pre-merge-branch.md)(수용)이다. 구현이나 판정 기준을 바꾼 브랜치는 승인을 받는다 (#183).
  - 판정 시점: 1단계 전에 하고 이슈 목록을 다시 만들 때마다 다시 한다. 2단계에서 고정한 기준 SHA가 앞선 판정에 쓴 커밋과 다르면 목록이 같아도 다시 한다 (#183). 아니게 되면 유형 확인과 승인을 받고, 한 번 아니라고 판정한 PR은 끝까지 승인을 받는다.
  - 생략하는 질의: 유형 확인(드래프트), 미커밋 변경(제외하고 진행), 메시지 승인(제시 내용을 보고로 남김, push·대상 원격 포함), 임시 파일 삭제(보존). 문서 동기화 점검은 권고만 PR 끝 블록에 남기고 원장 해소 기재는 하지 않는다. 값을 정하지 못해 묻는 질의(베이스 감지 실패, 같은 저장소 판정 불가, 포크)와 4단계 확인 실패·강제 push의 중단 뒤 별도 승인은 그대로다.
  - 위임 경로 이슈의 본문: 위임 경로 PR이 아니어도 위임 경로 이슈(같은 저장소 이슈이고 `진행 경로`가 `위임`)마다 그 이슈 섹션에 목적·범위 첫 줄의 위임 안내, 리뷰어 확인 요청의 구체화 결정(spec `변경 이력`의 `구체화` 행마다 질문), 완료의 정의 대조의 위임 경로 대조 근거(그 AC 줄이 모두 `위임 실행 <짧은 SHA>`이고 그 커밋 뒤에 바뀐 것이 없으면 `충족`, 근거에 테스트와 SHA), 이번 PR에서 하지 않는 것의 건너뛴 원장 등재·원장 해소 기재·문서 동기화 반영(위임 경로 PR이 아니면 뒤 둘은 `없음`)을 적는다. 최종 감사 리포트가 있는 이슈에는 위임 안내와 위임 경로 대조 근거를 쓰지 않고 리포트 판정을 쓴다 (#178). 감사를 받은 위임 이슈에는 목적·범위 첫 줄에 다른 벤더 감사를 받은 위임 이슈임을, 리뷰어 확인 요청에 그 리포트의 `## 변경 전부터 있던 결함`마다 원장에 올릴지 묻는 질문을 적는다. 위임 경로 PR이 아니어도 같다. 판정, 결함 질문, 완료의 정의 대조는 같은 리포트 하나를 읽는다 (#171).
- 자체 검증 이슈 (#178): 교차 감사를 받지 않고 자체 검증으로 마친 같은 저장소 이슈다. 이 이슈가 든 PR은 위임 경로 PR이 아니며 승인 질의를 생략하지 않는다.
  - 기록이 있는 이슈: 이슈 목록을 만든 diff에 든 summary에서 `진행 경로`가 `위임`이 아니고 `독립 검증`의 구현 값이 `생략`인 이슈다. AC의 `[D]` 줄이 하나 이상이고 모두 `자체 검증 <짧은 SHA>`이며 나머지 줄에 사용자 확인 날짜가 있고, 자체 검증 커밋 뒤에 구현이나 판정 기준이 바뀌지 않았을 때만 `충족`이다.
    - 자체 검증 커밋과 제출할 소스 SHA를 위 `검증 뒤 변경`대로 비교한다. 바뀐 것이 있거나 비교하지 못하면 `미검증`이다. 두 SHA가 같을 필요는 없다.
  - 기록이 없는 이슈: summary가 없고 같은 대화에서 즉시 수행으로 진행한 이슈다. 같은 대화에 통과한 결과가 있고 검증한 파일 내용이 제출할 소스 SHA에 들어 있는 AC만 `충족`이고, 아니면 `미검증`이다.
  - 첫 화면: 이슈 섹션의 목적·범위 첫 줄에 교차 감사를 생략했다고 적고, 완료의 정의 대조의 근거 열에 `자체 검증`을 적는다.
  - 감사 리포트: 최종 감사 리포트가 있으면 자체 검증 이슈로 보지 않고 리포트 판정을 쓴다.
- 생성 수단: `gh pr create --repo --base --head --body-file` 기본, GitHub MCP 폴백(`github.com` 한정, `base` 누락 보정). 베이스는 원격 기본 브랜치 자동 감지. 저장소 판정은 원격 URL 정규화(`verify-submit.sh`), `refs/heads/` 완전 ref 조회.
- push는 제출과 분리된 절차이며 push 전 저장소를 재확인한다. 승인한 원격의 fetch URL과 push URL을 정규화해 모두 승인한 대상 저장소와 같고 push URL이 정확히 1개일 때만 push한다(`verify-submit.sh --remote --repo`). 확인과 push는 줄 끝 `&&`로 이어 앞 확인이 실패하면 push하지 않는다 (#161). 포크 경로는 비지원 안내 후 종료한다.
- 승인 거절, 포크 미지원, 생성 수단 부재, MCP host 제한으로 종료할 때는 파일 경로를 안내한다. 대화에 본문 전문을 남기지 않는다.
- 문서 동기화 점검: 브랜치 diff 신호 → 의심 문서 → 권고 스킬 표. 스킬 디렉토리·description 변경은 README·AI-CONTEXT(readme-sync·ai-workspace), 디렉토리 구조 변경은 AI-CONTEXT 트리(ai-workspace), 호출 흐름 변경은 `.ai/60_codebase/`(code-map), domain·keywords 변경은 AI-CONTEXT와 상위 `Repos` 행(ai-workspace). 원장 `active/` 항목의 재검토 조건 대상·원인 파일 변경은 해당 `K-<번호>`(원장 대조: AI가 조건 문장과 diff를 읽어 재검토 이력 기록 또는 종결 권고, `.ai/70_ledger/index.md`가 없으면 생략). PR 끝에 `## 문서 동기화 점검` 블록으로 권고만 남긴다. 원장 반영은 항목별 승인분만 하며, 종결(해소)은 PR 번호를 모르는 이 단계에서 확정하지 않고 생성 후 원장 해소 기재로 넘긴다. 승격은 만든 이슈 번호로 `승격(이슈 #N)`을 적어 `archive/`로 옮기고 index 항목 목록을 갱신한 뒤 들어오는 링크 갱신을 수행한다.
- 들어오는 링크 갱신: `archive/`로 옮긴 원장 항목을 가리키는 `.ai/` 아래 문서(`.ai/90_issues/archive/` 제외)의 링크를 새 경로로 고치고 `check-ledger-links.sh`로 끊긴 원장 링크 0건을 확인한다. 같은 디렉토리의 원장 항목 링크도 대상이다 (#120).
- git-pr 제출 후 단계는 git-pr-feedback이 담당한다(관련 skill 역참조).

## 관련 결정

- [ADR 0011](../../50_adr/active/0011-git-pr-submission-and-approval-gate.md), [ADR 0018](../../50_adr/active/0018-ledger-proactive-review-and-resolve-timing.md), [ADR 0013](../../50_adr/active/0013-long-output-single-file-generation.md), [ADR 0021](../../50_adr/active/0021-ledger-archive-move-link-update.md), [ADR 0026](../../50_adr/active/0026-acceptance-criteria-across-issue-spec-pr.md), [ADR 0031](../../50_adr/active/0031-issue-work-loop-and-one-sentence-requirements.md), [ADR 0033](../../50_adr/active/0033-pr-merge-risk-lines-and-run-evidence.md), [ADR 0034](../../50_adr/active/0034-ac-judgment-timing-and-post-deploy-check.md), [ADR 0037](../../50_adr/active/0037-issue-work-delegation-path-and-draft-pr.md), [ADR 0038](../../50_adr/active/0038-issue-work-start-choice-and-self-verification.md), [ADR 0039](../../50_adr/active/0039-issue-work-audit-auto-call.md), 정책 [외부 공개 행위 승인 게이트](../policies/local/external-action-approval-gate.md), 계약 [GitHub 연동 수단](../../30_contract/github-integration.md)
- 절차 상세는 `git-pr/SKILL.md`가 SSoT다.

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #17](https://github.com/scroogy-dev/scroogy-agent-skills/issues/17), [#58](https://github.com/scroogy-dev/scroogy-agent-skills/issues/58), [#74](https://github.com/scroogy-dev/scroogy-agent-skills/issues/74), [#80](https://github.com/scroogy-dev/scroogy-agent-skills/issues/80), [#90](https://github.com/scroogy-dev/scroogy-agent-skills/issues/90), [#110](https://github.com/scroogy-dev/scroogy-agent-skills/issues/110), [#120](https://github.com/scroogy-dev/scroogy-agent-skills/issues/120), [#130](https://github.com/scroogy-dev/scroogy-agent-skills/issues/130), [#145](https://github.com/scroogy-dev/scroogy-agent-skills/issues/145), [#152](https://github.com/scroogy-dev/scroogy-agent-skills/issues/152), [#156](https://github.com/scroogy-dev/scroogy-agent-skills/issues/156), [#161](https://github.com/scroogy-dev/scroogy-agent-skills/issues/161), [#162](https://github.com/scroogy-dev/scroogy-agent-skills/issues/162), [#169](https://github.com/scroogy-dev/scroogy-agent-skills/issues/169), [#171](https://github.com/scroogy-dev/scroogy-agent-skills/issues/171), [#178](https://github.com/scroogy-dev/scroogy-agent-skills/issues/178), [#183](https://github.com/scroogy-dev/scroogy-agent-skills/issues/183)
- [PR #79 리뷰](https://github.com/scroogy-dev/scroogy-agent-skills/pull/79)

</details>
