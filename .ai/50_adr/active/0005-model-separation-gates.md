---
source: github_issue
source_url: https://github.com/scroogy-dev/scroogy-agent-skills/issues/43
related_jira:
last_harvested: 2026-12-28
---

# ADR: 모델 분리 운용을 위한 설계 문서 점검 게이트

## 결정

- 설계(spec/plan)·구현·audit을 서로 다른 모델이 맡을 수 있다는 상황만 전제한다. 특정 모델·벤더명은 절차·규칙에 하드코딩하지 않고 기록 필드의 값으로만 존재한다.
- 계획 종료 게이트: plan `## Tasks` 앞 고정 블록. "이 spec/plan만 보고, 작성에 참여하지 않은 모델이 구현에 필요한 내용을 알 수 있는가"를 점검하고, 문서에 없는 것(코드베이스 관례, 버전·환경 제약, 버린 대안)을 적는다. 제품·도메인 내용은 spec `## 결정 사항`에, 설계 내용은 plan `## 설계 결정`에 두고, 발견이 없으면 체크만 한다 (#145).
- 구현 시작 게이트(Task 0): 구현 첫 고정 Task. spec/plan을 읽고 문서만으로 알 수 없는 전제·모호점을 나열해 코드 작성 전에 사용자에게 질의하고, 답을 spec `## 결정 사항`이나 plan `## 설계 결정`에 적는다 (#145). 없으면 summary에 "전제 누락 없음"을 적는다. 판정 주체는 사람이다.
- summary `모델 기록` 표는 설계·구현·audit 행으로 나누고, Task별로 `수행 모델`·`audit 발견`·`보정 반영`·`재시도`를 기록한다. 세부 SSoT는 Task별 `수행 모델`이며, 한 Task를 둘 이상이 수행했으면 ` / `로 전부 나열한다. `계획 모델` 행도 대표값 대신 spec이나 plan을 쓰거나 고친 모델을 모두 나열한다. 모델은 파일을 고치기 전에 자기 모델과 effort를 적는다 (#179, [ADR 0041](./0041-issue-work-reevaluation-and-handoff.md)).
- `수행 모델` `-`는 미착수·스킵 Task 전용이다. Task N(마무리) 전에 모든 일반 Task의 `결과`가 완료·부분 완료·스킵 중 하나로 확정돼 있어야 한다 (#145).
- 이슈 종료 점검은 Task 0·일반 Task 체크박스에 더해 계획 종료 게이트의 `점검 완료` 체크박스와 루프 기록의 `결정`도 확인한다. Task N의 미체크는 미완료로 세지 않는다 (#145).
- 게이트 2건은 모델 분리 여부와 무관하게 동작하며, 기존 active 이슈에 소급하지 않는다.

## 근거

<details>
<summary>상세 펼치기</summary>

- 설계 문서에 작성 모델의 머릿속에만 있던 전제가 남으면 다른 모델이 문서만으로 구현에 착수할 수 없다. 같은 모델이라도 `--resume` 등 세션 교체 시 동일하게 적용된다.
- 이슈 단위 1행짜리 모델 기록으로는 "모델 분리가 재작업을 줄이는가"를 사후 확인할 수 없다. 보정률은 `보정 반영 / audit 발견`으로 grep 집계한다.
- PR #44 리뷰에서 우회 경로 3건이 드러났다. 전 Task `수행 모델: -`로 교차모델 조건 통과, summary `결과` 미확정으로 강화 조건 공집합화, 게이트 체크박스가 `## Tasks` 밖이라 종료 점검 누락. 각각 위 결정으로 닫았다.
- "계획·구현 모델"이 한 행이던 시절의 문구가 audit 벤더 조건에 남아 설계 벤더 배제로 읽혔다. #29에서 계승한 조건은 구현 기준이라 정합화했다.
- 2026-11-25 #145에서 일부 변경: spec 전제 섹션을 없애고 두 게이트가 찾은 것을 spec `결정 사항`과 plan `설계 결정`에 나눠 적게 했다. 전제 한 곳에 제품 결정과 설계가 섞여 58KB까지 커진 사례가 있었다. Task N이 마무리로 바뀌어 결과 확정 시점과 종료 점검도 맞췄다. 두 게이트 자체와 모델 기록은 그대로다 ([ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md)).
- 2026-12-28 #179에서 일부 변경: 작업 도중 모델이 바뀌는 이슈에서 계획을 고친 모델과 끊긴 모델이 기록에서 빠져 감사의 벤더 비교가 새었다. 그래서 `계획 모델` 행에 모두 적고, 넘길 때가 아닌 고치기 전에 적게 했다. 두 게이트와 모델명을 절차에 두지 않는 원칙은 그대로다 ([ADR 0041](./0041-issue-work-reevaluation-and-handoff.md)).

</details>

## 대안

<details>
<summary>상세 펼치기</summary>

- 구현 시작 게이트 위치: plan 고정 Task / workflow 절차 / 둘 다 중 "plan 고정 블록 + workflow `작업 진행 중` 한 줄"을 택했다 (#29 F-1 선례).
- 전제 섹션 위치: 기존 `연관 문서` 확장 대신 spec `## 전제 (Assumptions)` 신설.
- 설계 벤더까지 audit에서 배제: spec 결정 변경에 해당해 범위에서 제외했다.
- 모델 자동 전환·자동 선택, 보정률 자동 집계 도구: 비포함.

</details>

## 원본 출처

<details>
<summary>출처 목록 펼치기</summary>

- [Issue #43 모델 분리 운용 지원 (설계 문서 점검 게이트·Task별 모델·보정 지표)](https://github.com/scroogy-dev/scroogy-agent-skills/issues/43)
- [PR #44 리뷰 코멘트](https://github.com/scroogy-dev/scroogy-agent-skills/pull/44)
- 일부 변경: [Issue #145](https://github.com/scroogy-dev/scroogy-agent-skills/issues/145), [ADR 0031](./0031-issue-work-loop-and-one-sentence-requirements.md)
- 일부 변경: [Issue #179](https://github.com/scroogy-dev/scroogy-agent-skills/issues/179), [ADR 0041](./0041-issue-work-reevaluation-and-handoff.md)

</details>
