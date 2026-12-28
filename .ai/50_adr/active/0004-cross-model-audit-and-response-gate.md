---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/29
related_jira:
last_harvested: 2026-12-28
---

# ADR: 교차모델 audit 실행 주체와 리포트 보정 게이트

## 결정

- 교차모델 `issue-audit`(교차 감사)은 진행 루프의 구현 검증 단계에서 받는다. 사용자가 직접, 구현 모델과 다른 벤더(Non-Anthropic 포함) 모델로 수동 수행하고 구현 AI는 실행하지 않는다. plan의 마지막 고정 Task(Task N)는 마무리이며 교차 감사를 받지 않는다 (#145). issue-work 위임 경로는 교차 감사를 받지 않고 summary `최종 audit 모델` 행에 적은 `생략` 기록으로 완료 조건을 채운다 (#169, [ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)). 교차 감사를 받을지는 사용자가 시작 선택에서 정하며, 생략하면 자체 검증을 마친 뒤 같은 행의 `생략` 기록으로 완료 조건을 채운다 (#178, [ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)). 사용자가 감사 실행 방식을 `자동 호출`로 정한 이슈는 예외로, 구현 AI가 로컬 규칙 파일의 호출 명령으로 다른 벤더 도구의 감사를 호출하고 리포트 머리말의 감사 모델을 옮겨 적는다 (#171, [ADR 0039](./0039-issue-work-audit-auto-call.md)). Orca bot이 조율하는 이슈는 구현에 참여하지 않은 bot이 소유자를 대리해 다른 벤더의 새 워커로 감사를 띄운다. 이것은 `직접` 실행으로 본다. bot이 리포트의 감사 모델과 effort를 확인해 검토 워커에게 기록을 지시하며, 구현 AI는 여전히 감사를 실행하거나 지시 없이 기록을 채우지 않는다 (#182, [ADR 0040](./0040-issue-orchestrate-bot-coordination-skill.md)).
- 최종 감사의 벤더 비교 기준은 구현 모델이다. summary Task별 `수행 모델`에 나열된 벤더 전부와 달라야 한다. 설계 모델은 비교 대상이 아니다. 계획 감사는 `계획 모델` 행에 나열된, 계획을 쓰거나 고친 벤더 전부와 달라야 한다. 두 감사 모두 감사를 받을 때의 기록과 견주고, 사용자가 직접 실행한 감사의 리포트도 검토하거나 기록하기 전에 벤더를 확인한다 (#179, [ADR 0041](./0041-issue-work-reevaluation-and-handoff.md)).
- 모델 기록은 "벤더, 모델명 (모델 ID)" 형식으로 통일한다. audit 리포트 상단에도 `> 감사 모델:` 메타 줄을 두어 summary의 audit 모델 칸과 교차 대조할 수 있게 한다 (#26, #104).
- 리포트 검토는 issue-work `--response`로 한다. 피드백만 먼저 제시하고 항목 단위로 승인받으며, 승인 없는 자동 보정은 금지다 (#31). 스펙 결속이 `없음`인 중간(MEDIUM) 발견만 예외로 원장 이관을 한 묶음으로 승인받는다. 사용자는 묶음 안에서도 항목별로 처리 방향이나 스펙 결속을 바꿀 수 있고, 묶음 전체를 거절하면 항목별로 묻는다 (#170). 자동 호출로 정한 이슈는 항목별 승인을 묻지 않고 기본값이 있는 발견을 구현 AI가 결정해 summary `자동 결정` 표에 적으며, 기본값이 없는 발견은 멈춰 사용자가 정한다 (#171, [ADR 0039](./0039-issue-work-audit-auto-call.md)). 최종 감사 리포트에서는 결정만 받고 소스를 고치지 않으며, 반영으로 정한 발견은 다음 회차의 계획 수립에서 plan에 Task로 더해 고친다. 계획 감사 리포트의 승인분은 spec·plan에 바로 반영한다 (#145).
- 순서 게이트: 1단계 적합성 발견(미충족·부분 충족)의 처리 방향이 전부 확정되기 전에는 2단계 비판적 발견의 승인 질의·결정에 들어가지 않는다. 예외는 사용자 명시 지시로만 연다 (#52).
- 스펙 결속 값과 변경 전부터 있던 결함의 분류는 `--response`에서 사용자만 바꾼다. 구현 AI는 의견과 근거만 적는다. 변경 전부터 있던 결함은 2단계 발견의 질의를 마친 뒤 결함마다 원장에 올릴지 기본값 없이 묻고 승인한 것만 올리며, 거절 기록은 남기지 않는다 (#170). 자동 호출로 정한 이슈도 구현 AI가 리포트의 등급·스펙 결속·분류를 바꾸지 않고, 변경 전부터 있던 결함은 사용자에게 묻는다 (#171).
- 등급별 기본 제시값을 따른다. 낮음(LOW)은 원장 이관, 정보(INFO)는 기록만이 기본이며 사용자 명시 승격 없이는 보정 루프에 넣지 않는다 ([ADR 0006](0006-risk-matrix-and-treatment.md)).
- summary 지표(`audit 발견`·`보정 반영`·`재시도`)는 이슈 전체 누적이다. 여러 회차가 같은 발견을 재확인해도 1건으로 세고, 한 발견은 발견이 나온 주 Task 하나에만 귀속한다 (PR #44 리뷰, #145). 고친 Task는 `대응 발견` 필드에 발견 번호만 적는다 (#145). 사용자가 일반 발견으로 바꾼 변경 전부터 있던 결함은 번호가 없어 제목을 적고 지표에 세지 않는다 (#170).
- 재검증은 전체 재감사를 유지한다. 보정분만 보는 delta 재검증은 하지 않는다 (#62). 지난 구현 검증 뒤에 구현이 바뀌었으면 고친 발견의 위험도와 관계없이 다시 받는다 (#145).
- 감사 종료 기준을 유한 체크리스트로 고정할 수 있다. 체크리스트 밖 신규 방어 제안은 별도 개선 사항으로 분리하며 미충족 사유로 삼지 않는다 (#64).

## 근거

<details>
<summary>상세 펼치기</summary>

- #28 진행 중 교차모델 audit이 같은 세션의 Sonnet 서브에이전트로 자동 수행되어, 구현자가 만든 컨텍스트를 같은 하네스에서 읽는 형태라 독립성이 약했다 (#29).
- "리포트 보고 진행하지 말고 피드백만" 같은 자연어 지시는 휘발되어 신규 세션·다른 모델에서 재현이 보장되지 않는다. 한 번이라도 빠뜨리면 구현 AI가 리포트를 받자마자 자동 보정할 여지가 있다 (#31).
- 옵션 이름 `--response`는 감사 도메인의 auditee/management response 용어와 일치한다. `--feedback`은 무엇에 대한 피드백인지 모호해 기각했다.
- 옵션 플래그와 workflow 절차 문서를 둘 다 두는 것은 #29 F-1 선례를 따른 것이다. 컨텍스트 초기화 후에도 절차가 유지되어야 한다.
- 품질 속성은 기능이 존재해야 의미가 있다. 스펙이 요구한 기능이 없는 상태에서 그 기능의 품질을 다듬으면 2단계 발견의 전제가 흔들리고, 다음 회차에 같은 1단계 지적이 반복된다 (#52).
- issue-audit은 이미 1단계 → 2단계 순서로 리포트를 만든다. 소비 쪽(`--response`)에만 순서가 없어 절차가 비대칭이었다.
- 지표 누적·주 Task 귀속 규칙이 없으면 후속 작성자가 회차별 값을 덮어쓰거나 반복 발견을 더해 보정률이 달라진다.
- 부분 충족(PARTIAL) 반복으로 감사가 종결되지 않는 문제(#64 push 승인 게이트 완전성)를 막기 위해 종료 기준을 유한 체크리스트 6항목으로 고정했다.
- 2026-11-25 #145에서 일부 변경: 교차 감사의 자리를 Task N에서 구현 검증 단계로 옮기고 `--response`의 최종 감사 처리를 결정만 받는 단계로 바꿨다. 보정이 Task N 안에서 되풀이되어 한 Task 블록에 쌓였고(17차 감사 사례), 계획으로 돌아갈 자리가 없었다. 지표는 발견을 고치는 일이 다른 Task가 되면서 "가장 직접 수정된 주 Task" 기준이 맞지 않아 발견이 나온 Task 기준으로 고쳤다. 수행 주체, 벤더 비교 기준, 피드백 먼저, 순서 게이트는 그대로다 ([ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md)).

- 2026-12-14 #169에서 일부 변경: issue-work 위임 경로를 교차 감사의 예외로 두었다. 위임 경로는 모든 AC 판정을 실행해 통과한 커밋을 기록하고 사용자의 드래프트 PR 점검이 감사 자리를 맡는다. 다른 벤더 모델 실행을 사용자가 직접 해야 해 위임 경로가 멈추기 때문이다. 기존 경로의 수행 주체·벤더 비교·`--response` 게이트는 그대로다 ([ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)).
- 2026-12-15 #170에서 일부 변경: 이슈 목표에서 벗어난 중간(MEDIUM) 발견을 항목마다 묻느라 승인 질의가 길어져 묶음 승인을 두었다. 구현 AI가 결속을 `없음`으로 바꿀 수 있으면 자기 구현에 대한 지적을 원장 이관으로 돌릴 수 있어, 값은 사용자만 바꾼다. 거절한 결함이 다시 나오면 다시 묻는다. 거절 기록은 둘 자리를 새로 만들어야 하고, 원장에 올리면 반복이 멈추기 때문이다.
- 2026-12-20 #178에서 일부 변경: 교차 감사를 모든 이슈에 요구하던 것을 사용자가 고르게 했다. 실패 비용이 낮고 테스트로 확인할 수 있는 이슈에도 같은 감사를 요구해 절차가 무거웠기 때문이다. 감사를 고른 이슈의 실행 주체, 벤더 조건, 재감사 규칙은 그대로다 ([ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)).
- 2026-12-22 #171에서 일부 변경: 사용자가 고른 이슈에서만 구현 AI가 다른 벤더 도구로 감사를 호출하고 기본값대로 결정하는 예외를 두었다. 사용자가 감사를 실행하고 항목마다 승인하는 동안 진행이 멈췄기 때문이다. 감사를 금지한 근거였던 독립성은 고정된 호출 문장, 벤더 확인, 리포트 값을 바꾸지 않는 규칙으로 지킨다. 직접으로 정한 이슈의 실행 주체와 `--response` 게이트, 벤더 조건, 전체 재감사는 그대로다 ([ADR 0039](./0039-issue-work-audit-auto-call.md)).
- 2026-12-27 #182에서 일부 변경: 사용자를 대리해 감사를 띄우는 주체로 Orca bot을 더했다. bot은 spec·plan·코드를 쓰지 않으므로 구현한 세션이 감사를 부르는 것과 다르고, 감사 워커는 작성 워커와 벤더와 세션이 모두 다르다. issue-work와 issue-audit의 "사용자가 직접 실행" 문구는 바꾸지 않았다.
- 2026-12-28 #179에서 일부 변경: 계획을 쓴 모델이 여럿일 때 대표 모델 하나와만 견주면 감사한 벤더가 계획을 쓴 이슈를 놓친다. 직접 실행한 감사에는 리포트를 받을 때의 벤더 확인이 없어 독립성이 없는 결과가 검증 근거가 될 수 있었다. 실행 주체, `--response` 게이트, 전체 재감사는 그대로다 ([ADR 0041](./0041-issue-work-reevaluation-and-handoff.md)).
</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- 같은 세션 서브에이전트로 자동 audit (#28 실제 사례): 독립성이 약해 기각.
- delta 재검증 (#62): 검증 비용은 가장 낮으나 보정이 만든 회귀를 놓칠 수 있어 배제. 비용 절감은 등급별 처리 기준으로 달성한다.
- `--response` 순서 게이트의 강도: 순서만 강제하는 안 대신, 1단계 미해소 동안 2단계 보정 착수 금지를 채택했다. 충족·판정 불가는 게이트 대상이 아니다.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #26 issue-audit 리포트에 감사 모델 기재 추가](https://github.com/scroogy-dev/scroogy-agent-skills/issues/26)
- [Issue #28 install-skills Antigravity 경로 공식화 및 설치 검증 결정적화](https://github.com/scroogy-dev/scroogy-agent-skills/issues/28)
- [Issue #29 교차모델 audit 실행 주체 명확화](https://github.com/scroogy-dev/scroogy-agent-skills/issues/29)
- [Issue #31 audit 리포트 검토→피드백→승인 실행 흐름 옵션화](https://github.com/scroogy-dev/scroogy-agent-skills/issues/31)
- [Issue #52 --response 1단계 적합성 발견 우선 처리](https://github.com/scroogy-dev/scroogy-agent-skills/issues/52)
- [Issue #62 issue-audit 심각도 체계 개선](https://github.com/scroogy-dev/scroogy-agent-skills/issues/62)
- [Issue #64 git-pr-feedback 스킬 신규 작성](https://github.com/scroogy-dev/scroogy-agent-skills/issues/64)
- [Issue #104 모델 기록 형식에 모델 ID 병기 도입](https://github.com/scroogy-dev/scroogy-agent-skills/issues/104)
- [PR #44 리뷰 코멘트 (지표 누적·귀속 규칙)](https://github.com/scroogy-dev/scroogy-agent-skills/pull/44)
- 일부 변경: [Issue #145](https://github.com/scroogy-dev/scroogy-agent-skills/issues/145), [ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md)
- 일부 변경: [Issue #169](https://github.com/scroogy-dev/scroogy-agent-skills/issues/169), [ADR 0037](./0037-issue-work-delegation-path-and-draft-pr.md)
- 일부 변경: [Issue #170](https://github.com/scroogy-dev/scroogy-agent-skills/issues/170)
- 일부 변경: [Issue #178](https://github.com/scroogy-dev/scroogy-agent-skills/issues/178), [ADR 0038](./0038-issue-work-start-choice-and-self-verification.md)
- 일부 변경: [Issue #171](https://github.com/scroogy-dev/scroogy-agent-skills/issues/171), [ADR 0039](./0039-issue-work-audit-auto-call.md)
- 일부 변경: [Issue #179](https://github.com/scroogy-dev/scroogy-agent-skills/issues/179), [ADR 0041](./0041-issue-work-reevaluation-and-handoff.md)

</details>
