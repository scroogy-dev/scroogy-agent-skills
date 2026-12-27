#!/usr/bin/env bash
#
# issue-work 회귀 테스트 러너 (외부 의존성 없음, ADR 0001).
#
# plan 템플릿 Task N 블록의 [D] 게이트 명령(결과 확정·수행 모델 검사)을
# 템플릿 본문에서 추출해 fixture 에 실행한다 — 게이트 명령의 SSoT 는 템플릿
# 완료 기준의 접기 안 코드 블록이며(인스턴스화된 plan 의 자족성 때문에 scripts/ 헬퍼로 빼지 않는다),
# 문서의 명령이 깨지거나 반례를 다시 통과시키면 여기서 감지된다
# (install-skills 의 SKILL.md 스니펫 스모크와 같은 방식).
#
# 여기에 더해 SKILL.md `--response` 절의 단계 구조·앵커 토큰 계약을 스모크로 검사한다
# — 이슈 단위 plan 의 일회성 명령으로만 지켜지면 이후 문서 개정이 구조를 깨도 감지되지 않는다.
#
# 모두 통과하면 exit 0, 하나라도 실패하면 exit 1.

set -o pipefail

# 문자열을 바이트로 견준다. macOS awk 의 == 는 en_US.UTF-8 에서 서로 다른 한글 헤더를 같다고 보아, 템플릿·SKILL.md 구조 검사가 엉뚱한 구간을 읽는다.
export LC_ALL=C

# 임시 저장소를 만드는 검사가 바깥 저장소에 닿거나 바깥 설정으로 결과가 바뀌지 않게 Git 환경 변수를 비운다.
# 앞의 셋은 임시 저장소의 작업을 바깥 저장소에 기록하게 하고, 뒤의 넷은 경로 해석을 바꾼다 (issue #171 계획 감사 7차 F-23).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
unset GIT_LITERAL_PATHSPECS GIT_GLOB_PATHSPECS GIT_NOGLOB_PATHSPECS GIT_ICASE_PATHSPECS

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="$HERE/../templates/issue-plan-template.md"
SKILL="$HERE/../SKILL.md"

pass=0
fail=0

ok() { echo "ok     - $1"; pass=$((pass + 1)); }
ng() { echo "NOT OK - $1"; fail=$((fail + 1)); }

# 완료 기준 항목의 접기 안 bash 코드 블록에서 게이트 명령을 추출한다.
# 앵커 문구가 있는 본문 행 다음에 오는 첫 ```bash 블록이 대상이며,
# `P=`/`S=` 경로 할당 행은 제외한다 — fixture 경로는 호출자(run_gate·assert_pair_gate)가
# 로컬 변수로 주입하는 현행 계약을 그대로 유지하기 위함이다.
# 블록의 공통 들여쓰기(완료 기준 리스트 하위 배치)는 첫 행 기준으로 벗겨낸다.
# 블록 서식이 바뀌어 추출이 깨지면 아래 "추출:" 검사가 실패해 드리프트를 알린다.
extract_gate() {
  awk -v anchor="$1" '
    !found && index($0, anchor) { found = 1; next }
    found && !inblock && /^[[:space:]]*```bash[[:space:]]*$/ { inblock = 1; next }
    inblock && /^[[:space:]]*```[[:space:]]*$/ { exit }
    inblock {
      if (!measured) { match($0, /^[[:space:]]*/); ind = RLENGTH; measured = 1 }
      line = substr($0, ind + 1)
      if (line !~ /^[PS]=/) print line
    }
  ' "$TEMPLATE"
}

GATE0="$(extract_gate 'summary의 Task 헤더 집합이 plan과 일치')"
GATE1="$(extract_gate '블록마다 유효 `결과` 행 정확히 1개')"
GATE2="$(extract_gate '`-`도 아닌 행 정확히 1개')"

case "$GATE0" in '{ grep '*) ok "추출: Task 집합 대조 게이트" ;; *) ng "추출: Task 집합 대조 게이트 — [$GATE0]" ;; esac
case "$GATE1" in awk\ *) ok "추출: 결과 확정 게이트" ;; *) ng "추출: 결과 확정 게이트 — [$GATE1]" ;; esac
case "$GATE2" in awk\ *) ok "추출: 수행 모델 게이트" ;; *) ng "추출: 수행 모델 게이트 — [$GATE2]" ;; esac

# 경로 할당 행이 남으면 템플릿의 미치환 `<번호>` 경로가 fixture 경로를 덮어써
# 정상 fixture 검사부터 무너진다. 추출 단계에서 먼저 끊는다.
case "$GATE0$GATE1$GATE2" in
  *'.ai/90_issues/'*) ng "추출: 경로 할당 행이 제거되지 않음 (fixture 경로 주입 계약 위반)" ;;
  *) ok "추출: fixture 경로 주입 계약 유지" ;;
esac

# run_gate <awk 프로그램> <summary 경로> → stdout 에 위반 건수
run_gate() {
  local prog="$1" S="$2"
  eval "$prog"
}

# assert_pair_gate <집합 대조 프로그램> <plan> <summary> <기대: pass|fail> <설명>
# 집합 대조는 위반 건수가 아니라 출력 자체로 판정한다 (출력 0건이면 통과).
# stderr 는 버린다 — 경로 오기 fixture 의 `grep` 오류 메시지가 테스트 출력을 덮지 않게 하기 위함이며,
# 게이트가 실행 실패를 stdout 위반 행으로 환원하므로 판정에 필요한 정보는 stdout 에 남는다.
assert_pair_gate() {
  local out P="$2" S="$3"
  out="$(eval "$1" 2>/dev/null)"
  case "$4" in
    pass) if [ -z "$out" ]; then ok "$5 (diff 0건)"; else ng "$5 (기대 0건, 실제 [$out])"; fi ;;
    fail) if [ -n "$out" ]; then ok "$5 (diff 검출)"; else ng "$5 (기대 >0건, 실제 0건)"; fi ;;
  esac
}

# assert_gate <awk 프로그램> <fixture> <기대: pass|fail> <설명>
assert_gate() {
  local out
  out="$(run_gate "$1" "$2")"
  case "$3" in
    pass) if [ "$out" = "0" ]; then ok "$4 (위반 $out)"; else ng "$4 (기대 0, 실제 [$out])"; fi ;;
    fail) if [ -n "$out" ] && [ "$out" != "0" ]; then ok "$4 (위반 $out)"; else ng "$4 (기대 >0, 실제 [$out])"; fi ;;
  esac
}

sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT

# 정상 fixture: 확정된 일반 Task 3개(완료·부분 완료·스킵) + 미기입 Task N.
# Task 1 수행 모델은 모델 ID 확인 불가 표기 `(-)`가 수행 모델 게이트를 통과함을 고정한다(#104).
base="$sandbox/summary-valid.md"
cat > "$base" <<'EOF'
# Issue #99 실행요약 — 게이트 테스트 fixture

## Task별 수행 결과

### Task 0 (고정): 구현 시작 게이트 — 전제·모호점 확인

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 4.8 (claude-opus-4-8)
- **수행 effort**: high
- **audit 발견**: 0건

### Task 1: 본작업

- **결과**: 부분 완료
- **수행 모델**: OpenAI, GPT-6 (-)
- **수행 effort**: xhigh
- **audit 발견**: 1건

### Task 2: 후속 작업

- **결과**: 스킵
- **수행 모델**: -
- **수행 effort**: -
- **audit 발견**: 0건

### Task N (고정): 마무리

- **결과**: <!-- 완료 / 부분 완료 / 스킵 -->
- **수행 내용 요약**:
EOF

# 집합 대조용 plan fixture: base 와 Task 헤더가 정확히 같다.
plan="$sandbox/plan-valid.md"
cat > "$plan" <<'EOF'
# Issue #99 실행계획 — 게이트 테스트 fixture

## Tasks

### Task 0 (고정): 구현 시작 게이트 — 전제·모호점 확인

- [x] 완료

### Task 1: 본작업

- [x] 완료

### Task 2: 후속 작업

- [ ] 완료

### Task N (고정): 마무리

- [ ] 완료
EOF

# 반례 fixture 는 base 의 awk 변형으로 만든다 (BSD sed 의 GNU 확장 미지원 회피).

# F-1(3차 audit) 반례: Task 블록이 통째로 없으면 아래 두 게이트는 검사 대상이 사라져 통과한다.
awk '/^### Task 1:/{s=1} /^### Task 2:/{s=0} !s' "$base" > "$sandbox/f0-block-missing.md"
awk '/^### Task N/{s=1} !s' "$base" > "$sandbox/f0-taskn-missing.md"
: > "$sandbox/f0-empty.md"

# F-1 반례(2차 audit 재현): Task 0 결과 미확정 + Task 1 에 유효 행 중복 → 총개수는 상쇄돼 같다.
awk '/^- \*\*결과\*\*: 완료$/ && !a {print "- **결과**: "; a=1; next} {print}
     /^- \*\*결과\*\*: 부분 완료$/ && !b {print "- **결과**: 완료"; b=1}' \
  "$base" > "$sandbox/f1-offset.md"
# F-1 이웃 반례: 행 누락 / 유효 행 중복 / 허용 외 값
awk '!/^- \*\*결과\*\*: 부분 완료$/ {print}' "$base" > "$sandbox/f1-missing.md"
awk '{print} /^- \*\*결과\*\*: 스킵$/ {print}' "$base" > "$sandbox/f1-dup.md"
awk '/^- \*\*결과\*\*: 완료$/ && !a {print "- **결과**: 진행 중"; a=1; next} {print}' \
  "$base" > "$sandbox/f1-invalid.md"

# F-2 반례(2차 audit 재현): 완료 Task 의 수행 모델 빈 값 / 행 누락
awk '/^- \*\*수행 모델\*\*: Anthropic/ {print "- **수행 모델**: "; next} {print}' \
  "$base" > "$sandbox/f2-empty.md"
awk '!/^- \*\*수행 모델\*\*: OpenAI/ {print}' "$base" > "$sandbox/f2-missing.md"
# F-2 이웃 반례: 리터럴 `-`(기존 검사가 막던 유일한 형태) / 행 중복
awk '/^- \*\*수행 모델\*\*: Anthropic/ {print "- **수행 모델**: -"; next} {print}' \
  "$base" > "$sandbox/f2-dash.md"
awk '{print} /^- \*\*수행 모델\*\*: OpenAI/ {print}' "$base" > "$sandbox/f2-dup.md"

assert_pair_gate "$GATE0" "$plan" "$base" pass "집합 게이트: 정상 fixture 통과"
assert_pair_gate "$GATE0" "$plan" "$sandbox/f0-block-missing.md" fail "집합 게이트: Task 블록 전체 누락(3차 audit F-1 반례) 격추"
assert_pair_gate "$GATE0" "$plan" "$sandbox/f0-taskn-missing.md" fail "집합 게이트: Task N 블록 누락 격추"
assert_pair_gate "$GATE0" "$plan" "$sandbox/f0-empty.md"         fail "집합 게이트: 빈 summary 격추"

# F-1(4차 audit) 반례: 두 경로가 모두 잘못되면 빈 입력끼리 비교돼 diff 만으로는 통과한다.
assert_pair_gate "$GATE0" "$sandbox/f0-nonexistent-plan.md" "$sandbox/f0-nonexistent-summary.md" \
  fail "집합 게이트: plan·summary 경로 동시 누락(4차 audit F-1 반례) 격추"
assert_pair_gate "$GATE0" '.ai/90_issues/active/issue-<번호>/issue-<번호>-plan.md' \
  '.ai/90_issues/active/issue-<번호>/issue-<번호>-summary.md' \
  fail "집합 게이트: 미치환 <번호> 경로 격추"
assert_pair_gate "$GATE0" "$sandbox/f0-nonexistent-plan.md" "$base" fail "집합 게이트: plan 경로만 누락 격추"

assert_gate "$GATE1" "$base" pass "결과 게이트: 정상 fixture 통과"
assert_gate "$GATE2" "$base" pass "수행 모델 게이트: 정상 fixture 통과"

assert_gate "$GATE1" "$sandbox/f1-offset.md"  fail "결과 게이트: 미확정+중복 상쇄(2차 audit F-1 반례) 격추"
assert_gate "$GATE1" "$sandbox/f1-missing.md" fail "결과 게이트: 행 누락 격추"
assert_gate "$GATE1" "$sandbox/f1-dup.md"     fail "결과 게이트: 유효 행 중복 격추"
assert_gate "$GATE1" "$sandbox/f1-invalid.md" fail "결과 게이트: 허용 외 값 격추"

assert_gate "$GATE2" "$sandbox/f2-empty.md"   fail "수행 모델 게이트: 빈 값(2차 audit F-2 반례) 격추"
assert_gate "$GATE2" "$sandbox/f2-missing.md" fail "수행 모델 게이트: 행 누락(2차 audit F-2 반례) 격추"
assert_gate "$GATE2" "$sandbox/f2-dash.md"    fail "수행 모델 게이트: 리터럴 - 격추"
assert_gate "$GATE2" "$sandbox/f2-dup.md"     fail "수행 모델 게이트: 행 중복 격추"

# --- SKILL.md `--response` 절 구조 스모크 -------------------------------------
#
# 검사 대상은 spec 앵커 토큰 계약과 같다 — 번호 단계 5개, 그리고 각 앵커 토큰이
# 지정된 단계 범위 안에 있을 것. 단계 범위 추출(awk)은 다음 번호 단계 직전까지
# 포함하므로 단계 본문이 늘어나도 판정이 유지된다.

resp_section() { sed -n '/^### `--response`/,/^### `--clear`/p' "$1"; }

# check_response <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_response() {
  local sec s2 s3 s45
  sec="$(resp_section "$1")"
  [ "$(printf '%s\n' "$sec" | grep -cE '^  [0-9]+\. \*\*[^*]+\*\*')" = 5 ] || echo "번호 단계가 정확히 5개가 아님"
  s2="$(printf '%s\n' "$sec" | awk '/^  2\. /{f=1} /^  3\. /{f=0} f')"
  s3="$(printf '%s\n' "$sec" | awk '/^  3\. /{f=1} /^  4\. /{f=0} f')"
  # 4~5단계는 마지막 번호 단계라 종료 앵커가 없다 — 절 끝까지 잡으면 뒤에 붙은
  # 리스트 밖 최상위 블록(등급별 기본 제시값 등)까지 범위에 들어와, 실제 게이트
  # 토큰이 사라져도 그 블록의 토큰으로 통과한다. 첫 비공백-시작 행에서 끊는다.
  s45="$(printf '%s\n' "$sec" | awk '/^  4\. /{f=1} f && /^[^[:space:]]/ && !/^  4\. /{f=0} f')"
  printf '%s\n' "$s2"  | grep -q '1단계 발견'          || echo "2단계 범위에 '1단계 발견' 없음"
  printf '%s\n' "$s2"  | grep -q '2단계 발견'          || echo "2단계 범위에 '2단계 발견' 없음"
  printf '%s\n' "$s3"  | grep -q '상단'                || echo "3단계 범위에 '상단' 없음"
  printf '%s\n' "$s3"  | grep -q '미해소'              || echo "3단계 범위에 '미해소' 없음"
  # 번호 행만 본다 — 4단계의 묶음 승인 항목에도 같은 말이 있어, 단계 본문에서 게이트가 사라져도 통과한다 (issue #170).
  printf '%s\n' "$s45" | grep '^  [45]\. ' | grep '순서 게이트' > /dev/null || echo "4~5단계 범위에 '순서 게이트' 없음"
  printf '%s\n' "$sec" | grep -q '항목 단위로'         || echo "절 전체에 '항목 단위로' 없음"
  printf '%s\n' "$sec" | grep -q '자동 보정하지 않는다' || echo "절 전체에 '자동 보정하지 않는다' 없음"
  # 5단계는 결정만 받는다 — 소스를 고치는 시점은 다음 회차의 구현이고, 지표는 발견이 나온 Task 에 센다 (issue #145).
  local s5 t
  s5="$(printf '%s\n' "$s45" | awk '/^  5\. /{f=1} f')"
  for t in '결정만 받고 소스를 고치지 않는다' '다음 회차의 계획 수립에서 plan에 Task로 더하고' \
           '발견이 나온 Task 블록의 `audit 발견`' '고친 Task의 `대응 발견`' '승인분만 그 두 파일에 반영한다'; do
    printf '%s\n' "$s5" | grep -qF -- "$t" || echo "5단계 범위에 [$t] 없음"
  done
}

# assert_response <파일> <기대: pass|fail> <설명>
assert_response() {
  local out
  out="$(check_response "$1")"
  case "$2" in
    pass) if [ -z "$out" ]; then ok "$3 (위반 0건)"; else ng "$3 (기대 0건, 실제 [$out])"; fi ;;
    fail) if [ -n "$out" ]; then ok "$3 (위반 검출)"; else ng "$3 (기대 >0건, 실제 0건)"; fi ;;
  esac
}

# 반례 fixture 는 실제 SKILL.md 의 awk 변형으로 만든다 (구조 드리프트를 그대로 재현하기 위함).
awk '!/^  5\. /' "$SKILL" > "$sandbox/r-steps4.md"
awk '/^  4\. /{gsub(/순서 게이트/, "순서 규칙")} /^  5\. /{gsub(/순서 게이트/, "순서 규칙")} {print}' \
  "$SKILL" > "$sandbox/r-no-gate.md"
awk '/^  2\. /{gsub(/1단계 발견/, "적합성 발견"); gsub(/2단계 발견/, "비판적 발견")} {print}' \
  "$SKILL" > "$sandbox/r-no-split.md"
awk '/^  3\. /{gsub(/상단/, "앞쪽"); gsub(/미해소/, "남은")} {print}' "$SKILL" > "$sandbox/r-no-order.md"
awk '{gsub(/항목 단위로/, "하나씩"); print}' "$SKILL" > "$sandbox/r-no-approval.md"
awk '!/^### `--response`/' "$SKILL" > "$sandbox/r-no-section.md"

assert_response "$SKILL"                     pass "response 스모크: 실제 SKILL.md 통과"
assert_response "$sandbox/r-steps4.md"       fail "response 스모크: 번호 단계 수 변경 격추"
assert_response "$sandbox/r-no-gate.md"      fail "response 스모크: 순서 게이트 토큰 소실 격추"
assert_response "$sandbox/r-no-split.md"     fail "response 스모크: 2단계 구분 제시 소실 격추"
assert_response "$sandbox/r-no-order.md"     fail "response 스모크: 상단 배치·미해소 명시 소실 격추"
assert_response "$sandbox/r-no-approval.md"  fail "response 스모크: 항목별 승인 원칙 소실 격추"
assert_response "$sandbox/r-no-section.md"   fail "response 스모크: 절 헤더 소실 격추"
i=0
for p in '결정만 받고 소스를 고치지 않는다' '다음 회차의 계획 수립에서 plan에 Task로 더하고' \
         '발견이 나온 Task 블록의 `audit 발견`' '고친 Task의 `대응 발견`' '승인분만 그 두 파일에 반영한다'; do
  i=$((i + 1))
  DL="$p" awk '{ while ((k = index($0, ENVIRON["DL"]))) $0 = substr($0, 1, k - 1) substr($0, k + length(ENVIRON["DL"])); print }' "$SKILL" > "$sandbox/r-drop-$i.md"
  assert_response "$sandbox/r-drop-$i.md"    fail "response 스모크: 5단계 [$p] 삭제 격추"
done

# --- 템플릿 구조 계약 스모크 (issue #94 audit F-1·F-2) --------------------------
#
# 요구사항 섹션·DoD 그룹·대상 요구사항 필드 구조는 issue-0094 spec 의 일회성 [D]
# 명령으로만 검증되었다 — 이후 템플릿 개정이 구조를 깨도 정규 러너가 감지하지
# 못하므로, `--response` 스모크와 같은 방식으로 여기에 편입한다.
# F-2 보강: 존재·개수만 세면 헤더 중복, 섹션 밖 배치, 필드 위치 이동·빈 값,
# 옛 표기 공존이 위반 0건으로 통과한다 — 개수·소속·순서·값 형식까지 판정한다.

SPEC_TPL="$HERE/../templates/issue-spec-template.md"

# check_spec_structure <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 소속은 직전 `^## ` 헤더로 추적한다 — `###` 하위 헤더는 섹션을 바꾸지 않는다.
# 소속 비교는 접두사 매칭이 아니라 계약이 고정한 정확한 섹션명과의 동등 비교다 —
# 접두사 매칭은 `## 요구사항 참고` 같은 유사 헤더 아래 배치를 통과시킨다.
# 포함 목록의 R 번호는 완료의 정의 AC 행 끝의 `(R<n>)` 표기와 이어져야 한다 (issue #145) —
# 포함 R 마다 AC 행이 1개 이상이고, AC 행이 가리키는 R 은 포함 목록에 있어야 한다.
# AC 행은 완료의 정의 섹션 안의 것만 연결로 세고, 섹션 밖의 AC 행은 위반으로 센다.
# 섹션 순서(목표 → 요구사항 → DoD)는 헤더 위치로 판정한다 —
# 소속만 보면 요구사항 블록 전체를 DoD 뒤로 옮겨도 통과한다.
# 목표·완료의 정의 헤더도 개수를 판정한다 — 위치 판정은 헤더가 있을 때만 걸려 삭제·중복이 통과한다.
# R·AC 번호 집합은 출현 횟수로 누적한다 — 불리언 대입은 같은 번호의 중복 항목을 잃는다.
# HTML 주석 안의 형식 안내는 행으로 세지 않는다.
check_spec_structure() {
  awk '
    /^## /                           { sec = $0; list = "" }
    /<!--/                           { c = 1 }
    c                                { if (/-->/) c = 0; next }
    /^## 목표 \(Goal\)$/             { goal++; goal_at = NR }
    /^## 요구사항 \(Requirements\)$/ { req++; req_at = NR }
    /^## 완료의 정의 \(Definition of Done\)$/ { dod++; dod_at = NR }
    /^### 포함$/                     { inc++; if (sec != "## 요구사항 (Requirements)") mis++; inc_at = NR; list = "inc" }
    /^### 제외$/                     { exc++; if (sec != "## 요구사항 (Requirements)") mis++; exc_at = NR; list = "exc" }
    /^\*\*(포함|제외)\*\*/           { bold++ }
    list == "inc" && /^- /           { if ($0 ~ /^- R[0-9]+: /) { inc_items++
                                         n = $0; sub(/^- R/, "", n); sub(/:.*/, "", n); inc_rs[n]++
                                       } else inc_bad++ }
    list == "exc" && /^- /           { exc_items++ }
    /^- \[ \] AC[0-9]+: /            { if (sec != "## 완료의 정의 (Definition of Done)") { ac_mis++; next }
                                       n = $0; sub(/^- \[ \] AC/, "", n); sub(/:.*/, "", n); acs[n]++
                                       if (match($0, /\(R[0-9]+(, R[0-9]+)*\)$/)) {
                                         v = substr($0, RSTART + 1, RLENGTH - 2); gsub(/R/, "", v)
                                         m = split(v, a, /, /); for (i = 1; i <= m; i++) link[a[i]]++
                                       } }
    /^## 범위/                       { scope++ }
    /포함 \(In\)|비포함 ?\(Out\)/    { old++ }
    END {
      if (goal != 1)      print "목표 헤더 " goal + 0 "개 (기대 1개)"
      if (req != 1)       print "요구사항 헤더 " req + 0 "개 (기대 1개)"
      if (dod != 1)       print "완료의 정의 헤더 " dod + 0 "개 (기대 1개)"
      if (inc != 1)       print "포함 표기 " inc + 0 "개 (기대 1개)"
      if (exc != 1)       print "제외 표기 " exc + 0 "개 (기대 1개)"
      if (mis)            print "포함·제외 표기가 요구사항 섹션 밖: " mis "개"
      if (bold)           print "굵은 글씨 포함·제외 표지 " bold "행 (표지는 ### 포함·### 제외 제목)"
      if (inc == 1 && exc == 1 && inc_at > exc_at) print "포함·제외 순서 역전"
      if (goal_at && req_at && goal_at > req_at) print "목표·요구사항 섹션 순서 역전"
      if (req_at && dod_at && req_at > dod_at)   print "요구사항·완료의 정의 섹션 순서 역전"
      if (inc_items < 1)  print "포함 목록에 R<n> 항목 없음"
      if (inc_bad)        print "포함 목록에 R<n> 형식 아닌 항목: " inc_bad "개"
      if (exc_items < 1)  print "제외 목록에 항목 없음"
      if (ac_mis)         print "AC 행이 완료의 정의 섹션 밖: " ac_mis "개"
      for (n in inc_rs) if (!(n in link))   print "포함 R" n " 에 연결된 AC 행 없음"
      for (n in link)   if (!(n in inc_rs)) print "포함 목록에 없는 R" n " 을 가리키는 AC 행"
      for (n in inc_rs) if (inc_rs[n] > 1)  print "포함 R" n " 항목 중복: " inc_rs[n] "개"
      for (n in acs)    if (acs[n] > 1)     print "AC" n " 행 중복: " acs[n] "개"
      if (scope)          print "범위 헤더 잔존 (경계는 제외 목록으로 일원화)"
      if (old)            print "옛 포함(In)·비포함(Out) 표기 잔존"
    }
  ' "$1"
}

# check_plan_structure <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 총개수 비교는 고정 Task 의 오기와 일반 Task 의 누락이 상쇄되어 통과하므로
# 블록 단위로 센다. 고정 Task 는 spec R4 가 명명한 Task 0·Task N 뿐이므로 이 두 식별자에
# `(고정)` 표기가 붙은 헤더만 고정으로 분류한다 — 표기만 믿으면 일반 Task 헤더에 표기를 붙여
# 필드 계약을 우회하고, 부분 문자열 `고정` 매칭은 일반 Task 제목에 든 단어까지 오분류한다.
# 개수만 세면 값 형식 위반과 `목표` 다음 행 이탈이 통과하므로 (F-2),
# 값이 유효한 `R<n>[, R<m>]` 나열인지와 직전 행이 `목표` 필드인지도 함께 판정한다.
# 첫 Task 앞의 필드는 블록 단위 집계가 보지 못하므로 별도 위반으로 센다 (일반 Task에만 필드를 두는 계약).
# 값 형식만 보면 spec 포함 목록에 없는 번호(dangling 참조)가 형식상 통과하므로,
# spec 템플릿의 포함 R 번호 집합과 대조해 Task→요구사항 연결이 실제로 이어지는지도 판정한다.
check_plan_structure() {
  local valid
  valid="$(awk '/^### 포함$/ { list = 1; next } /^### / || /^## / || /^\*\*/ { list = 0 }
               list && /^- R[0-9]+: / { n = $0; sub(/^- /, "", n); sub(/:.*/, "", n); printf "%s ", n }' \
    "$SPEC_TPL")"
  awk -v valid="$valid" '
    BEGIN { split(valid, a); for (i in a) ok_rs[a[i]] = 1 }
    function flush() { if (!o) return
      if (fixed && c > 0) print "고정 Task에 대상 요구사항 필드: " t
      if (!fixed && c != 1) print "일반 Task 필드 " c "개: " t }
    /^### Task / { flush(); o = 1; t = $0; c = 0; fixed = ($0 ~ /^### Task (0|N) \(고정\)/) }
    !o && /^- \*\*대상 요구사항\*\*:/ { print "필드가 Task 블록 밖 (" NR "행)" }
    o && /^- \*\*대상 요구사항\*\*:/ {
      c++
      if ($0 !~ /^- \*\*대상 요구사항\*\*: R[0-9]+(, R[0-9]+)*$/) print "필드 값이 R<n> 나열이 아님: " t
      else {
        v = $0; sub(/^- \*\*대상 요구사항\*\*: /, "", v); gsub(/, /, " ", v)
        m = split(v, rs); for (i = 1; i <= m; i++)
          if (!(rs[i] in ok_rs)) print "필드 값이 spec 포함 목록에 없음(" rs[i] "): " t
      }
      if (prev !~ /^- \*\*목표\*\*:/) print "필드가 목표 다음 행이 아님: " t
    }
    { prev = $0 }
    END { flush() }
  ' "$1"
}

# assert_structure <검사 함수> <파일> <기대: pass|fail> <설명>
assert_structure() {
  local out
  out="$("$1" "$2")"
  case "$3" in
    pass) if [ -z "$out" ]; then ok "$4 (위반 0건)"; else ng "$4 (기대 0건, 실제 [$out])"; fi ;;
    fail) if [ -n "$out" ]; then ok "$4 (위반 검출)"; else ng "$4 (기대 >0건, 실제 0건)"; fi ;;
  esac
}

# 반례 fixture 는 실제 템플릿의 awk 변형으로 만든다 (구조 드리프트를 그대로 재현).
awk '!/^## 요구사항 \(Requirements\)$/' "$SPEC_TPL" > "$sandbox/s-no-req.md"
awk '!/^### 포함$/' "$SPEC_TPL" > "$sandbox/s-no-incl.md"
awk '!/^### 제외$/' "$SPEC_TPL" > "$sandbox/s-no-excl.md"
awk '!/^## 완료의 정의 \(Definition of Done\)$/' "$SPEC_TPL" > "$sandbox/s-no-dod.md"
awk '{print} END{print ""; print "## 완료의 정의 (Definition of Done)"}' "$SPEC_TPL" > "$sandbox/s-dup-dod.md"
awk '{print} END{print ""; print "## 범위 (Scope)"}' "$SPEC_TPL" > "$sandbox/s-scope-back.md"

# F-2 반례(2차 audit 재현·이웃 변형): 존재 검사만으로는 통과하는 변형들.
awk '{print} END{print ""; print "## 요구사항 (Requirements)"}' "$SPEC_TPL" > "$sandbox/s-dup-req.md"
awk '{print} /^### 포함$/{print ""; print "### 포함"}' "$SPEC_TPL" > "$sandbox/s-dup-incl.md"
awk '/^### 포함$/{next} {print} /^### 제외$/{print ""; print "### 포함"}' \
  "$SPEC_TPL" > "$sandbox/s-swap-order.md"
awk '!/^### 제외$/{print} END{print ""; print "### 제외"}' "$SPEC_TPL" > "$sandbox/s-excl-outside.md"
awk '{print} /^### 제외$/{print ""; print "**비포함 (Out)**"}' "$SPEC_TPL" > "$sandbox/s-old-coexist.md"
# PR #95 리뷰 반례: 소속·목록 항목까지 판정 — AC 행의 섹션 밖 이동, 목록 항목 삭제·형식 훼손.
awk '/^- \[ \] AC1: /{held = $0; next} {print} END{print ""; print held}' "$SPEC_TPL" > "$sandbox/s-ac-outside.md"
awk '!/^- R[0-9]+: /' "$SPEC_TPL" > "$sandbox/s-no-ritems.md"
awk '{gsub(/^- R1: /, "- "); print}' "$SPEC_TPL" > "$sandbox/s-bad-ritem.md"
awk '!/^- <검토했지만/' "$SPEC_TPL" > "$sandbox/s-no-excl-items.md"
# PR #95 2차 리뷰 반례: AC1 외 행의 소속 이탈 — 소속 검사가 AC1 패턴에만 걸리면 AC2 이동이 통과한다.
awk '/^- \[ \] AC2: /{held = $0; next} {print} END{print ""; print held}' "$SPEC_TPL" > "$sandbox/s-ac2-outside.md"
# PR #95 3차 리뷰 반례: 소속 접두사 매칭 우회 — 원 헤더는 비워 두고 블록을 유사 헤더 아래로
# 옮기면 `^## 요구사항`·`^## 완료의 정의` 접두사에 걸려 위반 0건으로 통과한다.
awk '/^### 포함$/{hold=1} /^## 완료의 정의/{hold=0} hold{buf = buf $0 "\n"; next} {print}
     END{print ""; print "## 요구사항 참고"; print ""; printf "%s", buf}' \
  "$SPEC_TPL" > "$sandbox/s-req-lookalike.md"
awk '/^## 완료의 정의 \(Definition of Done\)$/{print; hold=1; next} /^## 결정 사항/{hold=0} hold{buf = buf $0 "\n"; next} {print}
     END{print ""; print "## 완료의 정의 참고"; print ""; printf "%s", buf}' \
  "$SPEC_TPL" > "$sandbox/s-dod-lookalike.md"
# PR #95 3차 리뷰 반례: R2 에 연결된 AC 행 삭제 — AC 행 존재만 보면 포함 R2 의 연결 소실이 통과한다.
awk '!/^- \[ \] AC2: /' "$SPEC_TPL" > "$sandbox/s-no-r2link.md"
# PR #95 4차 리뷰 반례: 소속·연결만으로는 통과하는 변형 —
# 요구사항 블록 전체를 DoD 뒤로 이동 / 같은 번호의 AC 행·포함 항목 중복.
awk '/^## 요구사항 \(Requirements\)$/{hold=1} /^## 완료의 정의/{hold=0} hold{buf = buf $0 "\n"; next}
     /^## 결정 사항/ && buf{printf "%s", buf; buf=""} {print}' "$SPEC_TPL" > "$sandbox/s-req-after-dod.md"
awk '{print} /^- \[ \] AC2: /{print $0}' "$SPEC_TPL" > "$sandbox/s-dup-ac.md"
awk '{print} /^- R2: /{print $0}' "$SPEC_TPL" > "$sandbox/s-dup-ritem.md"
# PR #95 5차 리뷰 반례: 목표 헤더 삭제·중복 — 위치 판정은 헤더가 있을 때만 걸려 개수 없이는 통과한다.
awk '!/^## 목표 \(Goal\)$/' "$SPEC_TPL" > "$sandbox/s-no-goal.md"
awk '{print} END{print ""; print "## 목표 (Goal)"}' "$SPEC_TPL" > "$sandbox/s-dup-goal.md"
# issue #145: AC 행이 포함 목록에 없는 R 을 가리키는 dangling 참조.
awk '{sub(/\(R2\)$/, "(R9)"); print}' "$SPEC_TPL" > "$sandbox/s-ac-dangling.md"

assert_structure check_spec_structure "$SPEC_TPL"                  pass "spec 구조: 실제 템플릿 통과"
assert_structure check_spec_structure "$sandbox/s-no-req.md"       fail "spec 구조: 요구사항 헤더 소실 격추"
assert_structure check_spec_structure "$sandbox/s-no-incl.md"      fail "spec 구조: 포함 목록 소실 격추"
assert_structure check_spec_structure "$sandbox/s-no-excl.md"      fail "spec 구조: 제외 목록 소실 격추"
assert_structure check_spec_structure "$sandbox/s-no-dod.md"       fail "spec 구조: 완료의 정의 헤더 소실 격추"
assert_structure check_spec_structure "$sandbox/s-dup-dod.md"      fail "spec 구조: 완료의 정의 헤더 중복 격추"
assert_structure check_spec_structure "$sandbox/s-scope-back.md"   fail "spec 구조: 범위 섹션 재유입 격추"
assert_structure check_spec_structure "$sandbox/s-dup-req.md"      fail "spec 구조: 요구사항 헤더 중복(2차 audit F-2 반례) 격추"
assert_structure check_spec_structure "$sandbox/s-dup-incl.md"     fail "spec 구조: 포함 표기 중복 격추"
assert_structure check_spec_structure "$sandbox/s-swap-order.md"   fail "spec 구조: 포함·제외 순서 역전 격추"
assert_structure check_spec_structure "$sandbox/s-excl-outside.md" fail "spec 구조: 제외 표기 섹션 밖 배치 격추"
assert_structure check_spec_structure "$sandbox/s-old-coexist.md"  fail "spec 구조: 옛 비포함(Out) 표기 공존 격추"
assert_structure check_spec_structure "$sandbox/s-ac-outside.md"     fail "spec 구조: AC 행 섹션 밖 이동(PR #95 리뷰 반례) 격추"
assert_structure check_spec_structure "$sandbox/s-no-ritems.md"      fail "spec 구조: 포함 목록 R 항목 삭제 격추"
assert_structure check_spec_structure "$sandbox/s-bad-ritem.md"      fail "spec 구조: 포함 항목 R 번호 소실 격추"
assert_structure check_spec_structure "$sandbox/s-no-excl-items.md"  fail "spec 구조: 제외 목록 항목 삭제 격추"
assert_structure check_spec_structure "$sandbox/s-ac2-outside.md"    fail "spec 구조: AC2 행 섹션 밖 이동(PR #95 2차 리뷰 반례) 격추"
assert_structure check_spec_structure "$sandbox/s-req-lookalike.md"  fail "spec 구조: 유사 헤더 아래 포함·제외 이동(PR #95 3차 리뷰 반례) 격추"
assert_structure check_spec_structure "$sandbox/s-dod-lookalike.md"  fail "spec 구조: 유사 헤더 아래 AC 행 이동 격추"
assert_structure check_spec_structure "$sandbox/s-no-r2link.md"      fail "spec 구조: R2에 연결된 AC 행 삭제(포함 목록과 연결) 격추"
assert_structure check_spec_structure "$sandbox/s-req-after-dod.md"  fail "spec 구조: 요구사항 섹션 DoD 뒤 이동(PR #95 4차 리뷰 반례) 격추"
assert_structure check_spec_structure "$sandbox/s-dup-ac.md"         fail "spec 구조: AC2 행 중복 격추"
assert_structure check_spec_structure "$sandbox/s-dup-ritem.md"      fail "spec 구조: 포함 R2 항목 중복 격추"
assert_structure check_spec_structure "$sandbox/s-no-goal.md"        fail "spec 구조: 목표 헤더 소실(PR #95 5차 리뷰 반례) 격추"
assert_structure check_spec_structure "$sandbox/s-dup-goal.md"       fail "spec 구조: 목표 헤더 중복 격추"
assert_structure check_spec_structure "$sandbox/s-ac-dangling.md"    fail "spec 구조: AC 행의 포함 목록에 없는 R 참조 격추"

# 일반 Task 필드 누락 / 고정 Task 오기 / 중복 / 누락+오기 상쇄(총개수 우회) 반례.
awk '/^### Task 1:/{s=1} /^### Task 2:/{s=0} !(s && /^- \*\*대상 요구사항\*\*:/)' \
  "$TEMPLATE" > "$sandbox/p-field-missing.md"
awk '/^### Task 0/{f=1} {print} f && /^- \*\*목표\*\*:/{print "- **대상 요구사항**: R1"; f=0}' \
  "$TEMPLATE" > "$sandbox/p-field-fixed.md"
awk '{print} /^- \*\*대상 요구사항\*\*: R1$/{print}' "$TEMPLATE" > "$sandbox/p-field-dup.md"
awk '/^### Task 1:/{s=1} /^### Task 2:/{s=0} s && /^- \*\*대상 요구사항\*\*:/{next}
     /^### Task 0/{f=1} {print} f && /^- \*\*목표\*\*:/{print "- **대상 요구사항**: R1"; f=0}' \
  "$TEMPLATE" > "$sandbox/p-field-offset.md"

# F-2 반례(2차 audit 재현·이웃 변형): 블록당 개수만 세면 통과하는 변형들 —
# 필드를 목표 다음 행에서 작업 내용 아래로 이동 / 값 비움 / 쉼표 없는 나열.
awk '/^### Task 1:/{s=1} /^### Task 2:/{s=0}
     s && /^- \*\*대상 요구사항\*\*:/ { held = $0; next }
     { print }
     s && held && /^- \*\*작업 내용\*\*:/ { print held; held = "" }' \
  "$TEMPLATE" > "$sandbox/p-field-moved.md"
awk '{gsub(/^- \*\*대상 요구사항\*\*: R1$/, "- **대상 요구사항**:"); print}' \
  "$TEMPLATE" > "$sandbox/p-field-empty.md"
awk '{gsub(/^- \*\*대상 요구사항\*\*: R1$/, "- **대상 요구사항**: R1 R2"); print}' \
  "$TEMPLATE" > "$sandbox/p-field-invalid.md"
# PR #95 리뷰 반례: 일반 Task 제목에 든 `고정` 단어 — 오분류하면 거짓 위반이 나와 pass 가 깨진다.
awk '{gsub(/^### Task 1: <작업 이름>$/, "### Task 1: 고정 설정 갱신"); print}' \
  "$TEMPLATE" > "$sandbox/p-fixed-in-title.md"
# PR #95 2차 리뷰 반례: 첫 Task 앞의 최상위 필드 — 블록 집계만으로는 정상 필드가 남아 있어 통과한다.
awk 'NR == 1 { print; print ""; print "- **대상 요구사항**: R1"; next } { print }' \
  "$TEMPLATE" > "$sandbox/p-field-outside.md"
# PR #95 3차 리뷰 반례: dangling 참조 — 형식은 유효하나 spec 포함 목록에 없는 번호는 연결이 끊긴다.
awk '{gsub(/^- \*\*대상 요구사항\*\*: R1$/, "- **대상 요구사항**: R999"); print}' \
  "$TEMPLATE" > "$sandbox/p-field-dangling.md"
# PR #95 5차 리뷰 반례: 일반 Task 를 `(고정)`으로 개서하고 필드 삭제 — 표기만 믿으면 필드 계약을 우회한다.
awk '/^### Task 2/{s=1} /^### Task N/{s=0} s && /^- \*\*대상 요구사항\*\*:/{next}
     {gsub(/^### Task 2: /, "### Task 2 (고정): "); print}' \
  "$TEMPLATE" > "$sandbox/p-general-as-fixed.md"

assert_structure check_plan_structure "$TEMPLATE"                   pass "plan 구조: 실제 템플릿 통과"
assert_structure check_plan_structure "$sandbox/p-field-missing.md" fail "plan 구조: 일반 Task 필드 누락 격추"
assert_structure check_plan_structure "$sandbox/p-field-fixed.md"   fail "plan 구조: 고정 Task 필드 오기 격추"
assert_structure check_plan_structure "$sandbox/p-field-dup.md"     fail "plan 구조: 필드 중복 격추"
assert_structure check_plan_structure "$sandbox/p-field-offset.md"  fail "plan 구조: 누락+오기 상쇄(총개수 우회) 격추"
assert_structure check_plan_structure "$sandbox/p-field-moved.md"   fail "plan 구조: 필드 위치 이동(2차 audit F-2 반례) 격추"
assert_structure check_plan_structure "$sandbox/p-field-empty.md"   fail "plan 구조: 필드 빈 값 격추"
assert_structure check_plan_structure "$sandbox/p-field-invalid.md" fail "plan 구조: 필드 값 형식 위반 격추"
assert_structure check_plan_structure "$sandbox/p-fixed-in-title.md" pass "plan 구조: 일반 Task 제목의 고정 단어 오분류 없음(PR #95 리뷰 반례)"
assert_structure check_plan_structure "$sandbox/p-field-outside.md"  fail "plan 구조: Task 밖 최상위 필드(PR #95 2차 리뷰 반례) 격추"
assert_structure check_plan_structure "$sandbox/p-field-dangling.md" fail "plan 구조: spec 포함 목록에 없는 dangling 참조(PR #95 3차 리뷰 반례) 격추"
assert_structure check_plan_structure "$sandbox/p-general-as-fixed.md" fail "plan 구조: 일반 Task의 (고정) 개서 우회(PR #95 5차 리뷰 반례) 격추"

# --- summary 템플릿 effort 구조 (PR #103 리뷰 반례) -------------------------------
#
# 모델 기록 표 effort 열과 Task `수행 effort` 행은 issue-0102 spec R1·R2 의 일회성 [D]
# 명령으로만 검증되었고, 게이트·집계 파서는 effort 행을 읽지 않는다 — 삭제·이동해도
# 정규 러너가 통과하므로 여기에 편입한다.
# 표 행은 이름별로 센다 — 총 행 수만 보면 한 행 삭제와 다른 행 중복이 상쇄된다.
# 이름별 개수와 함께 헤더·구분선 바로 뒤 4행의 이름·순서도 본다 — 개수만 보면 행을
# 표 밖(파일 끝 등)으로 옮겨도 통과한다(PR #103 2차 리뷰 반례).
# 구분선도 셀을 정확히 3개로 본다 — 셀 수를 보지 않으면 effort 구분 셀 삭제가 통과한다(PR #103 3차 리뷰 반례).
# Task 블록도 블록 단위로 센다 — 한 블록의 누락을 다른 블록의 중복으로 상쇄할 수 없다.
# PR #105 리뷰 보강: 모델 ID 형식(issue #104)은 spec R1 의 일회성 [D] 명령으로만 검증되었고,
# 게이트는 `수행 모델` 값의 첫 글자만 본다 — 구 형식 단독 표기 0건, 괄호 전용·확인 불가 (-) 계약 문장,
# `수행 모델` 나열 예시의 항목별 괄호를 판정한다.
# PR #105 3차 리뷰 보강: 모델 기록 표 행마다 모델 열의 형식 안내를 본다 — 파일 전체 카운터만 보면
# 한 행에서 형식 안내 문구 전체를 지워도 다른 행의 확장 형식이 남아 통과한다.

SUMMARY_TPL="$HERE/../templates/issue-summary-template.md"

# check_summary_structure <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_summary_structure() {
  awk -F'|' '
    function chk() { if (!t) return
      if (n) { if (e) print "Task N 블록에 수행 effort 행: " t }
      else if (e != 1) print "수행 effort 행 " e + 0 "개: " t }
    BEGIN { split("계획 모델|계획 audit 모델|구현 모델|최종 audit 모델", want, "|") }
    /^\| 구분 \| 모델 \| effort \|$/ { hdr++; h = NR; next }
    h && NR == h + 1 && !/^\|-+\|-+\|-+\|$/ { print "모델 기록 표 3열 구분선이 헤더 바로 다음에 없음 (" NR "행)" }
    h && NR >= h + 2 && NR <= h + 5 {
      p = NR - h - 1; l = $2; gsub(/^ +| +$/, "", l)
      if (l != want[p]) print "모델 기록 표 " p "번째 행이 " want[p] " 아님 (" NR "행): " l }
    /^\| (계획 모델|계획 audit 모델|구현 모델|최종 audit 모델) \|/ {
      l = $2; gsub(/^ +| +$/, "", l); rows[l]++
      if (NF != 5) print "모델 기록 행 셀 수 " NF - 2 "개: " l
      if ($3 !~ /형식: 벤더, 모델명 \(모델 ID\)/) print "모델 기록 행 모델 열에 확장 형식 안내 없음: " l }
    /^### Task / { chk(); t = $0; n = ($0 ~ /^### Task N/); m = 0; e = 0 }
    !t && /^- \*\*수행 effort\*\*:/ { print "수행 effort 행이 Task 블록 밖 (" NR "행)" }
    t && /^- \*\*수행 모델\*\*:/ { m = NR }
    t && /^- \*\*수행 effort\*\*:/ { e++; if (NR != m + 1) print "수행 effort 행이 수행 모델 바로 다음이 아님: " t }
    { cp = $0; mfmt += gsub(/벤더, 모델명 \(모델 ID\)/, "", cp); mold += gsub(/벤더, 모델명/, "", cp) }
    /^괄호 안은 모델 ID 전용이며 / { idonly++ }
    /^모델 ID를 확인할 수 없으면 괄호를 남겨 `\(-\)`로 적는다\./ { unk++ }
    /^- 수행 모델: "벤더, 모델명 \(모델 ID\)" .*확인할 수 없으면 `\(-\)`로 적는다/ { tunk++ }
    /^  \(예: `[^`]* \/ [^`]*`\)/ { lx++
      match($0, /`[^`]*`/); k = split(substr($0, RSTART + 1, RLENGTH - 2), it, / \/ /)
      for (i = 1; i <= k; i++) if (it[i] !~ /[^ ] \([^()]+\)$/) print "수행 모델 나열 예시 " i "번째 항목에 모델 ID 괄호 없음: " it[i] }
    END { chk()
      if (mold)        print "구 형식 단독 표기(벤더, 모델명) 잔존: " mold "개"
      if (!mfmt)       print "확장 형식(벤더, 모델명 (모델 ID)) 표기 0개"
      if (idonly != 1) print "괄호 안 모델 ID 전용 문장 " idonly + 0 "개 (기대 1개)"
      if (unk != 1)    print "모델 기록 확인 불가 표기 (-) 문장 " unk + 0 "개 (기대 1개)"
      if (tunk != 1)   print "수행 모델 확인 불가 표기 (-) 안내 " tunk + 0 "개 (기대 1개)"
      if (lx != 1)     print "수행 모델 나열 예시 " lx + 0 "개 (기대 1개)"
      if (hdr != 1) print "모델 기록 표 헤더(구분·모델·effort) " hdr + 0 "개 (기대 1개)"
      for (i = 1; i <= 4; i++) if (rows[want[i]] != 1) print "모델 기록 " want[i] " 행 " rows[want[i]] + 0 "개 (기대 1개)" }
  ' "$1"
}

awk '{sub(/^\| 구분 \| 모델 \| effort \|$/, "| 구분 | 모델 |"); print}' "$SUMMARY_TPL" > "$sandbox/m-no-effort-col.md"
awk '/^\| 구현 모델 \|/{sub(/ \| <!--[^|]*--> \|$/, " |")} {print}' "$SUMMARY_TPL" > "$sandbox/m-row-cells.md"
awk '!/^\| 최종 audit 모델 \|/' "$SUMMARY_TPL" > "$sandbox/m-row-missing.md"
awk '/^\| 계획 audit 모델 \|/{next} {print} /^\| 구현 모델 \|/{print}' "$SUMMARY_TPL" > "$sandbox/m-row-offset.md"
# PR #103 2차 리뷰 반례: 행을 표 밖(파일 끝)으로 이동, 표 안 행 순서 교환 — 이름별 개수는 그대로다.
awk '/^\| 최종 audit 모델 \|/{held = $0; next} {print} END{print held}' "$SUMMARY_TPL" > "$sandbox/m-row-outside.md"
awk '/^\| 계획 audit 모델 \|/{held = $0; next} {print} /^\| 구현 모델 \|/{print held}' "$SUMMARY_TPL" > "$sandbox/m-row-order.md"
# PR #103 3차 리뷰 반례: 구분선에서 effort 구분 셀만 삭제 — 헤더·4개 행은 그대로다.
awk 'p && /^\|[-|]+\|$/{print "|------|------|"; p=0; next} {p = /^\| 구분 \| 모델 \| effort \|$/; print}' \
  "$SUMMARY_TPL" > "$sandbox/m-sep-cells.md"
awk '/^### Task 1:/{s=1} /^### Task 2:/{s=0} !(s && /^- \*\*수행 effort\*\*:/)' \
  "$SUMMARY_TPL" > "$sandbox/m-task-missing.md"
awk '{print} /^### Task 0/{s=1} s && /^- \*\*수행 effort\*\*:/{print; s=0}' "$SUMMARY_TPL" > "$sandbox/m-task-dup.md"
awk '/^### Task 2:/{s=1} /^### Task N/{s=0}
     s && /^- \*\*수행 effort\*\*:/ { held = $0; next }
     { print }
     s && held && /^- \*\*재시도\*\*:/ { print held; held = "" }' \
  "$SUMMARY_TPL" > "$sandbox/m-task-moved.md"
awk '{print} /^### Task N/{s=1} s && /^- \*\*결과\*\*:/{print "- **수행 effort**: -"; s=0}' \
  "$SUMMARY_TPL" > "$sandbox/m-taskn-effort.md"
awk '/^### Task 1:/{s=1} /^### Task 2:/{s=0; d=1} s && /^- \*\*수행 effort\*\*:/{next}
     {print} d && /^- \*\*수행 effort\*\*:/{print; d=0}' \
  "$SUMMARY_TPL" > "$sandbox/m-task-offset.md"
# PR #105 리뷰 반례(issue #104 모델 ID 형식): 구 형식 되돌림 / 한 행만 괄호 누락 / 계약 문장 삭제 / 나열 예시 괄호 누락.
awk '{gsub(/ \(모델 ID\)/, ""); print}' "$SUMMARY_TPL" > "$sandbox/m-id-old.md"
awk '/^\| 최종 audit 모델 \|/{sub(/ \(모델 ID\)/, "")} {print}' "$SUMMARY_TPL" > "$sandbox/m-id-row-old.md"
awk '!/^괄호 안은 모델 ID 전용이며 /' "$SUMMARY_TPL" > "$sandbox/m-id-no-only.md"
awk '!/^모델 ID를 확인할 수 없으면 괄호를 남겨 /' "$SUMMARY_TPL" > "$sandbox/m-id-no-unk.md"
awk '/^- 수행 모델: /{sub(/, 모델 ID를 확인할 수 없으면 `\(-\)`로 적는다/, "")} {print}' \
  "$SUMMARY_TPL" > "$sandbox/m-id-task-no-unk.md"
awk '/^  \(예: `/{sub(/ \(gpt-6-astra\)/, "")} {print}' "$SUMMARY_TPL" > "$sandbox/m-id-list-bare.md"
awk '/^  \(예: `/{sub(/ \(claude-opus-4-8\)/, "")} {print}' "$SUMMARY_TPL" > "$sandbox/m-id-list-first-bare.md"
# PR #105 3차 리뷰 반례: 한 행에서 형식 안내 문구 전체 삭제 — 구 형식 흔적이 남지 않는다.
awk '/^\| 계획 모델 \|/{sub(/ 형식: 벤더, 모델명 \(모델 ID\)/, "")} {print}' "$SUMMARY_TPL" > "$sandbox/m-id-row-no-fmt.md"

assert_structure check_summary_structure "$SUMMARY_TPL"               pass "summary 구조: 실제 템플릿 통과"
assert_structure check_summary_structure "$sandbox/m-no-effort-col.md" fail "summary 구조: 모델 기록 표 effort 열 삭제 격추"
assert_structure check_summary_structure "$sandbox/m-row-cells.md"    fail "summary 구조: 모델 기록 행 셀 소실 격추"
assert_structure check_summary_structure "$sandbox/m-row-missing.md"  fail "summary 구조: 모델 기록 행 삭제 격추"
assert_structure check_summary_structure "$sandbox/m-row-offset.md"   fail "summary 구조: 모델 기록 행 삭제+중복 상쇄 격추"
assert_structure check_summary_structure "$sandbox/m-row-outside.md"  fail "summary 구조: 모델 기록 행 표 밖 이동(PR #103 2차 리뷰 반례) 격추"
assert_structure check_summary_structure "$sandbox/m-row-order.md"    fail "summary 구조: 모델 기록 행 순서 교환(PR #103 2차 리뷰 반례) 격추"
assert_structure check_summary_structure "$sandbox/m-sep-cells.md"    fail "summary 구조: 구분선 effort 셀 삭제(PR #103 3차 리뷰 반례) 격추"
assert_structure check_summary_structure "$sandbox/m-task-missing.md" fail "summary 구조: 일반 Task 수행 effort 누락 격추"
assert_structure check_summary_structure "$sandbox/m-task-dup.md"     fail "summary 구조: Task 0 수행 effort 중복 격추"
assert_structure check_summary_structure "$sandbox/m-task-moved.md"   fail "summary 구조: 수행 effort 수행 모델 뒤 이탈 격추"
assert_structure check_summary_structure "$sandbox/m-taskn-effort.md" fail "summary 구조: Task N 블록 수행 effort 오기 격추"
assert_structure check_summary_structure "$sandbox/m-task-offset.md"  fail "summary 구조: 블록 간 누락+중복 상쇄 격추"
assert_structure check_summary_structure "$sandbox/m-id-old.md"       fail "summary 구조: 모델 ID 형식 구 형식 되돌림(PR #105 리뷰 반례) 격추"
assert_structure check_summary_structure "$sandbox/m-id-row-old.md"   fail "summary 구조: 모델 기록 한 행만 (모델 ID) 누락 격추"
assert_structure check_summary_structure "$sandbox/m-id-no-only.md"   fail "summary 구조: 괄호 안 모델 ID 전용 문장 삭제 격추"
assert_structure check_summary_structure "$sandbox/m-id-no-unk.md"    fail "summary 구조: 모델 기록 확인 불가 (-) 문장 삭제 격추"
assert_structure check_summary_structure "$sandbox/m-id-task-no-unk.md" fail "summary 구조: 수행 모델 확인 불가 (-) 안내 삭제 격추"
assert_structure check_summary_structure "$sandbox/m-id-list-bare.md" fail "summary 구조: 수행 모델 나열 예시 뒤 항목 괄호 누락 격추"
assert_structure check_summary_structure "$sandbox/m-id-list-first-bare.md" fail "summary 구조: 수행 모델 나열 예시 앞 항목 괄호 누락 격추"
assert_structure check_summary_structure "$sandbox/m-id-row-no-fmt.md" fail "summary 구조: 모델 기록 한 행만 형식 안내 전체 삭제(PR #105 3차 리뷰 반례) 격추"

# --- 테스트 관점 조항 (issue #112) ------------------------------------------------
#
# 완료의 정의는 결과만 적고 검증은 plan `테스트 계획`과 Task 의 테스트 코드가 맡는다는 구분은 조항 문장이 곧 계약이다.
# SKILL.md "완료 기준 형식" 절과 spec 템플릿 DoD 주석의 테스트 관점 행을 판정한다.
# 절 범위를 다음 헤더까지로 잘라, 같은 문구가 다른 절에 있어도 세지 않는다.
# 행 안의 조항마다 앵커 문구를 판정하고, 문구마다 삭제 반례를 격추한다 — 낱말 두 개만 보면 조건 문구를 지워도 통과한다 (PR #113 리뷰 반례).
# issue #145: 완료의 정의가 AC 행만 두므로 [D] 인수 테스트 조항 대신 검증 명령·케이스 목록을 적지 않고
# plan `## 테스트 계획`이 맡는다는 문장을 판정한다.

# check_test_view_skill <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_test_view_skill() {
  awk '/^### 완료 기준 형식$/ { s = 1; next } /^#/ { s = 0 }
       s && /^- \*\*테스트 관점\*\*: / {
         n++
         if (!index($0, "spec 완료의 정의는 관찰할 수 있는 결과만 적고"))
           print "테스트 관점 행에 완료의 정의가 결과만 적는다는 문구 없음"
         if (!index($0, "검증 명령과 케이스 목록을 적지 않습니다"))
           print "테스트 관점 행에 검증 명령·케이스 목록을 적지 않는다는 문구 없음"
         if (!index($0, "plan `## 테스트 계획`이 AC마다 층과 테스트, 검증 레벨, 강등 사유를 잇고"))
           print "테스트 관점 행에 plan 테스트 계획 담당 없음"
         if (!index($0, "그 기능을 만드는 plan Task의 테스트 코드가 맡습니다"))
           print "테스트 관점 행에 케이스의 plan Task 담당 없음"
       }
       END { if (n != 1) print "테스트 관점 행 " n + 0 "개 (기대 1개)" }' "$1"
}

# check_test_view_spec <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_test_view_spec() {
  awk '/^## 완료의 정의 \(Definition of Done\)$/ { s = 1; next } /^## / { s = 0 }
       s && /^- 테스트 관점: / {
         n++
         if (!index($0, "검증 명령과 케이스 목록은 여기에 적지 않는다"))
           print "spec 템플릿 테스트 관점 행에 검증 명령·케이스 목록을 적지 않는다는 문장 없음"
         if (!index($0, "plan `## 테스트 계획`에 적는다"))
           print "spec 템플릿 테스트 관점 행에 plan 테스트 계획 담당 없음"
       }
       END { if (n != 1) print "spec 템플릿 테스트 관점 행 " n + 0 "개 (기대 1개)" }' "$1"
}

# drop_literal <파일> <문자열> → 문자열을 정규식 해석 없이 지운 사본을 표준 출력으로
drop_literal() {
  awk -v s="$2" '{ while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)); print }' "$1"
}

awk '!/^- \*\*테스트 관점\*\*: /' "$SKILL" > "$sandbox/tv-skill-del.md"
awk '!/^- 테스트 관점: /' "$SPEC_TPL" > "$sandbox/tv-spec-del.md"
drop_literal "$SKILL" 'spec 완료의 정의는 관찰할 수 있는 결과만 적고' > "$sandbox/tv-skill-no-result.md"
drop_literal "$SKILL" '검증 명령과 케이스 목록을 적지 않습니다' > "$sandbox/tv-skill-no-cmd.md"
drop_literal "$SKILL" 'plan `## 테스트 계획`이 AC마다 층과 테스트, 검증 레벨, 강등 사유를 잇고' > "$sandbox/tv-skill-no-plan.md"
drop_literal "$SKILL" '그 기능을 만드는 plan Task의 테스트 코드가 맡습니다' > "$sandbox/tv-skill-no-task.md"
drop_literal "$SPEC_TPL" '검증 명령과 케이스 목록은 여기에 적지 않는다' > "$sandbox/tv-spec-no-cmd.md"
drop_literal "$SPEC_TPL" 'plan `## 테스트 계획`에 적는다' > "$sandbox/tv-spec-no-plan.md"

assert_structure check_test_view_skill "$SKILL"                    pass "테스트 관점: SKILL.md 완료 기준 형식 행 통과"
assert_structure check_test_view_skill "$sandbox/tv-skill-del.md"  fail "테스트 관점: SKILL.md 완료 기준 형식 행 삭제 격추"
assert_structure check_test_view_skill "$sandbox/tv-skill-no-result.md" fail "테스트 관점: SKILL.md 결과만 적는다는 문구 삭제 격추"
assert_structure check_test_view_skill "$sandbox/tv-skill-no-cmd.md"    fail "테스트 관점: SKILL.md 검증 명령·케이스 목록 미기재 문구 삭제 격추"
assert_structure check_test_view_skill "$sandbox/tv-skill-no-plan.md"   fail "테스트 관점: SKILL.md plan 테스트 계획 담당 문구 삭제 격추"
assert_structure check_test_view_skill "$sandbox/tv-skill-no-task.md"   fail "테스트 관점: SKILL.md 케이스의 plan Task 담당 문구 삭제 격추"
assert_structure check_test_view_spec  "$SPEC_TPL"                 pass "테스트 관점: spec 템플릿 DoD 주석 행 통과"
assert_structure check_test_view_spec  "$sandbox/tv-spec-del.md"   fail "테스트 관점: spec 템플릿 DoD 주석 행 삭제 격추"
assert_structure check_test_view_spec  "$sandbox/tv-spec-no-cmd.md"       fail "테스트 관점: spec 템플릿 검증 명령·케이스 목록 미기재 문구 삭제 격추"
assert_structure check_test_view_spec  "$sandbox/tv-spec-no-plan.md"      fail "테스트 관점: spec 템플릿 plan 테스트 계획 담당 문구 삭제 격추"

# --- 테스트 배치 (issue #112, #145) ------------------------------------------------
#
# 구현 테스트를 그 기능을 만드는 Task 안에 두는 규칙은 plan 템플릿의 머리말 문단이 계약이다.
# issue #145: 일반 Task 가 테스트 작성·실패 확인 단계를 직접 가지므로 Task 1 의 테스트 [D] 예시와
# `작업 내용` 주석은 두지 않는다. Task 안의 단계는 아래 `테스트 먼저 Task` 케이스가 판정한다.

# check_placement_header <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# blockquote 문단이 여러 행에 걸치므로 `>` 빈 행 또는 `>` 아닌 행 전까지를 한 문단으로 모은다.
check_placement_header() {
  awk '/^## Tasks$/ { s = 1 } /^### Task 0/ { s = 0 }
       s && /^> \*\*테스트 배치\*\*/ { p = 1; n++ }
       p && (/^>[[:space:]]*$/ || !/^>/) { p = 0 }
       p { t = t $0 }
       END { if (n != 1) print "테스트 배치 규칙 " n + 0 "개 (기대 1개)"
             else { if (t !~ /그 기능을 만드는 Task 안에 둡니다/) print "테스트 배치 규칙에 Task 안 배치 문구 없음"
                    if (t !~ /테스트 자체가 작업 대상/) print "테스트 배치 규칙에 별도 테스트 Task 조건 문구 없음"
                    if (t !~ /전체 회귀는 Task N이 맡습니다/) print "테스트 배치 규칙에 전체 회귀 담당 문구 없음" } }' "$1"
}

awk '/^> \*\*테스트 배치\*\*/ { p = 1 } p && /^>[[:space:]]*$/ { p = 0 } !p' "$TEMPLATE" > "$sandbox/tp-header-del.md"
drop_literal "$TEMPLATE" '그 기능을 만드는 Task 안에 둡니다' > "$sandbox/tp-no-place.md"
drop_literal "$TEMPLATE" '테스트 자체가 작업 대상' > "$sandbox/tp-no-cond.md"
drop_literal "$TEMPLATE" '전체 회귀는 Task N이 맡습니다' > "$sandbox/tp-no-regress.md"

assert_structure check_placement_header  "$TEMPLATE"                    pass "테스트 배치: 머리말 문단 통과"
assert_structure check_placement_header  "$sandbox/tp-header-del.md"    fail "테스트 배치: 머리말 문단 삭제 격추"
assert_structure check_placement_header  "$sandbox/tp-no-place.md"      fail "테스트 배치: Task 안 배치 문구 삭제 격추"
assert_structure check_placement_header  "$sandbox/tp-no-cond.md"       fail "테스트 배치: 별도 테스트 Task 조건 문구 삭제 격추"
assert_structure check_placement_header  "$sandbox/tp-no-regress.md"    fail "테스트 배치: 전체 회귀 담당 문구 삭제 격추"

# --- 보류 항목 원장 등재 질의 (issue #118) ------------------------------------------
#
# 이슈 완료 시 spec 제외 `보류` 항목의 원장 등재 질의는 SKILL.md `## 이슈 완료 시` 3단계의 하위 항목과
# `--clear` 4단계의 연결 문장이 계약이다. 질의 행은 절 안에서 정확히 1개로 세고, 하위 항목 범위
# (질의 행부터 다음 형제 항목·번호 단계·최상위 행 전까지)에서 조항(질의 대상·승인분 등재·출처·필수 필드·
# 보류 항목 단위 중복 판정과 그 예시)마다 앵커 문구를 판정한다 — `보류`·`원장`·`등재` 낱말만 보면
# 조항 문구를 지워도 통과한다 (PR #113 리뷰 반례와 같은 취지).

# check_deferred_ledger <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_deferred_ledger() {
  awk '/^## 이슈 완료 시$/ { s = 1; next }
       /^## / { s = 0; b = 0 }
       s && /^   - \*\*보류 항목 원장 등재 질의\*\*: / { n++; b = 1; blk = blk $0 "\n"; next }
       b && (/^   - / || /^[0-9]+\. / || /^[^[:space:]]/) { b = 0 }
       b { blk = blk $0 "\n" }
       /^### `--clear`$/ { c = 1; next }
       c && /^#/ { c = 0 }
       c && /^  [0-9]+\. / { st = substr($0, 3, 1) }
       c && st == "4" && index($0, "**보류 항목 원장 등재 질의**") { m++ }
       END {
         if (n != 1) print "이슈 완료 시 절의 보류 항목 원장 등재 질의 행 " n + 0 "개 (기대 1개)"
         if (!index(blk, "사유가 `보류`인 항목을 보여 주고 원장 등재 여부를 묻는다")) print "질의 대상(spec 제외 보류 항목) 문구 없음"
         if (!index(blk, "승인한 항목만 등재한다")) print "승인분만 등재 문구 없음"
         if (!index(blk, "`출처`는 `이슈 #N`")) print "출처 이슈 #N 문구 없음"
         if (!index(blk, "**수용 사유**와 **재검토 조건**은 필수")) print "수용 사유·재검토 조건 필수 문구 없음"
         if (!index(blk, "보류 항목 하나씩 판정한다")) print "보류 항목 단위 중복 판정 문구 없음"
         if (!index(blk, "보류 A만 등재된 상태면 B는 질의하고, A·B가 모두 등재됐으면 둘 다 건너뛴다")) print "중복 판정 예시 문구 없음"
         if (!index(blk, "git-pr `SKILL.md` `이번 PR에서 하지 않는 것`의 위임 경로 `원장 등재` 대상에 이 규칙의 사본이 있다")) print "중복 판정의 git-pr 사본 위치 문구 없음"
         if (!index(blk, "한쪽을 고치면 다른 쪽도 함께 고친다")) print "중복 판정의 동기화 안내 문구 없음"
         if (m != 1) print "--clear 4단계의 보류 항목 원장 등재 질의 문장 " m + 0 "개 (기대 1개)"
       }' "$1"
}

awk '/^## 이슈 완료 시$/ { s = 1; print; next } /^## / { s = 0 } !(s && /보류/ && /원장/ && /등재/)' "$SKILL" > "$sandbox/dl-del.md"
drop_literal "$SKILL" '사유가 `보류`인 항목을 보여 주고 원장 등재 여부를 묻는다' > "$sandbox/dl-no-target.md"
drop_literal "$SKILL" '승인한 항목만 등재한다' > "$sandbox/dl-no-approval.md"
drop_literal "$SKILL" '`출처`는 `이슈 #N`' > "$sandbox/dl-no-source.md"
drop_literal "$SKILL" '**수용 사유**와 **재검토 조건**은 필수' > "$sandbox/dl-no-required.md"
drop_literal "$SKILL" '보류 항목 하나씩 판정한다' > "$sandbox/dl-no-unit.md"
drop_literal "$SKILL" '보류 A만 등재된 상태면 B는 질의하고, A·B가 모두 등재됐으면 둘 다 건너뛴다' > "$sandbox/dl-no-example.md"
awk '!index($0, "같은 3단계의 **보류 항목 원장 등재 질의**")' "$SKILL" > "$sandbox/dl-no-clear.md"
drop_literal "$SKILL" 'git-pr `SKILL.md` `이번 PR에서 하지 않는 것`의 위임 경로 `원장 등재` 대상에 이 규칙의 사본이 있다' > "$sandbox/dl-no-copy.md"
drop_literal "$SKILL" '한쪽을 고치면 다른 쪽도 함께 고친다' > "$sandbox/dl-no-sync.md"

assert_structure check_deferred_ledger "$SKILL"                      pass "보류 등재: 실제 SKILL.md 이슈 완료 시·--clear 4단계 통과"
assert_structure check_deferred_ledger "$sandbox/dl-del.md"          fail "보류 등재: 이슈 완료 시 절의 보류·원장·등재 행 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-target.md"    fail "보류 등재: 질의 대상 문구 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-approval.md"  fail "보류 등재: 승인분만 등재 문구 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-source.md"    fail "보류 등재: 출처 이슈 #N 문구 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-required.md"  fail "보류 등재: 수용 사유·재검토 조건 필수 문구 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-unit.md"      fail "보류 등재: 보류 항목 단위 중복 판정 문구 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-example.md"   fail "보류 등재: 중복 판정 예시 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-clear.md"     fail "보류 등재: --clear 4단계 연결 문장 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-copy.md"      fail "보류 등재: 중복 판정의 git-pr 사본 위치 문장 삭제 격추"
assert_structure check_deferred_ledger "$sandbox/dl-no-sync.md"      fail "보류 등재: 중복 판정의 동기화 안내 문장 삭제 격추"

# --- `--clear` 완료 확인 (check-clear.sh --completion) ---------------------------

CLEAR="$HERE/../scripts/check-clear.sh"
METRICS="$HERE/../scripts/summarize-metrics.sh"
LEDGER="$HERE/../scripts/check-ledger-links.sh"

for s in "$CLEAR" "$METRICS" "$LEDGER"; do
  [ -x "$s" ] || { echo "NOT OK - 헬퍼 실행 권한 없음 — $s"; fail=$((fail + 1)); }
done

# assert_clear <기대: pass|fail> <설명> <인자...>
assert_clear() {
  local want="$1" desc="$2"; shift 2
  local out rc
  out="$("$CLEAR" "$@" 2>&1)"; rc=$?
  case "$want" in
    pass) [ "$rc" -eq 0 ] && ok "$desc" || ng "$desc (기대 통과, 실제 exit $rc — $(printf '%s' "$out" | tr '\n' ' '))" ;;
    fail) [ "$rc" -eq 1 ] && ok "$desc" || ng "$desc (기대 exit 1, 실제 $rc)" ;;
    usage) [ "$rc" -eq 2 ] && ok "$desc" || ng "$desc (기대 exit 2, 실제 $rc)" ;;
  esac
}

# 완료 plan fixture: 게이트 체크 + Task 3개 전부 체크.
plan_done="$sandbox/plan-done.md"
cat > "$plan_done" <<'EOF'
# Issue #99 실행계획 — clear 게이트 fixture

## 계획 종료 게이트 (고정)

- [x] 점검 완료

## Tasks

### Task 0 (고정): 구현 시작 게이트

- [x] 완료

### Task 1: 본작업

- [x] 완료

### Task N (고정): 마무리

- [x] 완료
EOF

assert_clear pass "clear 완료 확인: 전부 체크된 plan 통과" --completion "$plan_done"

# 게이트만 미체크 — `## Tasks` 밖이라 Task 체크박스만 세면 놓치는 자리다.
awk '{gsub(/^- \[x\] 점검 완료$/, "- [ ] 점검 완료"); print}' "$plan_done" > "$sandbox/plan-gate-open.md"
assert_clear fail "clear 완료 확인: 계획 종료 게이트 미체크 격추" --completion "$sandbox/plan-gate-open.md"
# `set -o pipefail` 아래에서는 헬퍼의 exit 1 이 파이프라인 전체로 전파되므로 출력을 변수에 담아 본다.
gate_out="$("$CLEAR" --completion "$sandbox/plan-gate-open.md" 2>&1)"
printf '%s\n' "$gate_out" | grep -q '계획 종료 게이트 점검 완료' \
  && ok "clear 완료 확인: 게이트 미완료 사유 출력" \
  || ng "clear 완료 확인: 게이트 미완료 사유가 출력되지 않음 — [$gate_out]"

# 게이트 항목 자체가 사라진 경우 — 체크박스가 없으면 "미완료 0건"으로 통과해선 안 된다.
awk '!/점검 완료/' "$plan_done" > "$sandbox/plan-no-gate.md"
assert_clear fail "clear 완료 확인: 게이트 항목 소실 격추" --completion "$sandbox/plan-no-gate.md"

# 이웃 반례: 게이트 체크박스가 2개이고 둘 다 체크된 경우.
# 미체크만 세면 이 입력이 통과하므로 Task 쪽과 같이 유일성도 함께 센다.
awk '{print} /^- \[x\] 점검 완료$/{print "- [x] 점검 완료"}' "$plan_done" > "$sandbox/plan-gate-dup.md"
assert_clear fail "clear 완료 확인: 계획 종료 게이트 중복 격추" --completion "$sandbox/plan-gate-dup.md"
dup_gate_out="$("$CLEAR" --completion "$sandbox/plan-gate-dup.md" 2>&1)"
printf '%s\n' "$dup_gate_out" | grep -q '항목이 2개입니다' \
  && ok "clear 완료 확인: 게이트 중복 사유 출력" \
  || ng "clear 완료 확인: 게이트 중복 사유가 출력되지 않음 — [$dup_gate_out]"

# 5차 audit F-2 반례: Task 블록은 있는데 완료 체크박스가 없는 경우.
# 미체크만 세면 이 입력이 "미완료 0건"으로 통과한다.
awk 'BEGIN{n=0} /^### Task 0/{n=1} n && /^- \[x\] 완료$/{n=0; next} {print}' \
  "$plan_done" > "$sandbox/plan-task-no-box.md"
assert_clear fail "clear 완료 확인: Task 완료 체크박스 소실(5차 audit F-2 반례) 격추" \
  --completion "$sandbox/plan-task-no-box.md"
box_out="$("$CLEAR" --completion "$sandbox/plan-task-no-box.md" 2>&1)"
printf '%s\n' "$box_out" | grep -q '완료 체크박스가 없습니다' \
  && ok "clear 완료 확인: 체크박스 소실 사유 출력" \
  || ng "clear 완료 확인: 체크박스 소실 사유가 출력되지 않음 — [$box_out]"

# 이웃 반례: 한 블록에 완료 체크박스가 2개 — 어느 쪽이 판정 대상인지 정해지지 않는다.
awk '{print} /^### Task 1:/{d=1} d && /^- \[x\] 완료$/{print "- [ ] 완료"; d=0}' \
  "$plan_done" > "$sandbox/plan-task-dup-box.md"
assert_clear fail "clear 완료 확인: Task 완료 체크박스 중복 격추" --completion "$sandbox/plan-task-dup-box.md"

# Task 블록이 없는 파일(경로 오기) — 검사 대상 공집합을 통과로 보지 않는다.
printf '# 빈 문서\n' > "$sandbox/plan-empty.md"
assert_clear fail "clear 완료 확인: Task 블록 없음 격추" --completion "$sandbox/plan-empty.md"

assert_clear usage "clear 완료 확인: 읽을 수 없는 파일 (exit 2)" --completion "$sandbox/absent.md"
assert_clear usage "clear: 모드 미지정 (exit 2)"

# --- `--clear` 경로 참조 검증 (check-clear.sh --refs) ------------------------------

arch="$sandbox/archive/issue-0099"
mkdir -p "$arch"
cat > "$arch/issue-0099-summary.md" <<'EOF'
# Issue #99 실행요약

> 스펙: [issue-0099-spec.md](./issue-0099-spec.md)

- 작업 절차는 `.ai/90_issues/active/issue-workflow.md`를 따른다.
- 감사 리포트는 이 디렉토리의 `./issue-0099-audit-report.md`에 있다 (작성 시점 경로는 `.ai/99_workspace/issue-0099-audit-report.md`, --clear로 이관).
EOF

assert_clear pass "clear 경로 검증: 제외 2건만 남은 디렉토리 통과" --refs "$arch"

printf '자세한 내용은 `.ai/90_issues/active/issue-0099/issue-0099-plan.md` 참조.\n' >> "$arch/issue-0099-summary.md"
assert_clear fail "clear 경로 검증: active 경로 잔존 격추" --refs "$arch"

printf '초안은 `.ai/99_workspace/issue-0099-comment.md`에 있다.\n' > "$arch/note.md"
assert_clear fail "clear 경로 검증: 99_workspace 참조 잔존 격추" --refs "$arch"

assert_clear usage "clear 경로 검증: 디렉토리 아님 (exit 2)" --refs "$arch/note.md"

# --- 보정률 집계 (summarize-metrics.sh) --------------------------------------------

metrics_ok="$sandbox/summary-metrics.md"
cat > "$metrics_ok" <<'EOF'
# Issue #99 실행요약

## Task별 수행 결과

<!--
- audit 발견: 이 Task와 관련된 발견 건수 — 없으면 `0건`
- 보정 반영: 승인을 통과해 실제로 보정한 건수 — 없으면 `0건`
- 재시도: 재수정·재시도 횟수 — 없으면 `0회`
예시 주석 안의 숫자 99건 은 집계에 섞이지 않아야 한다.
-->

### Task 0 (고정): 구현 시작 게이트

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5 (claude-opus-5)
- **수행 effort**: high
- **audit 발견**: 1건
- **보정 반영**: 1건
- **재시도**: 0회

### Task 1: 본작업

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5 (claude-opus-5)
- **수행 effort**: high
- **audit 발견**: 2건
- **보정 반영**: 1건
- **재시도**: 1회

### Task N (고정): 마무리

- **결과**: 완료
- **수행 내용 요약**: 감사 리포트 1건
EOF

out="$("$METRICS" "$metrics_ok" 2>&1)"
if printf '%s\n' "$out" | grep -qx '보정률: 2/3'; then
  ok "보정률 집계: 3건 중 2건 → 2/3"
else
  ng "보정률 집계: 기대 [보정률: 2/3], 실제 [$(printf '%s' "$out" | tr '\n' ' ')]"
fi
printf '%s\n' "$out" | grep -qx '재시도: 1회' \
  && ok "보정률 집계: 재시도 합산" \
  || ng "보정률 집계: 재시도 합산 실패 — $(printf '%s' "$out" | tr '\n' ' ')"

# 주석 안 예시 숫자가 집계에 섞이면 합계가 커진다 — 위 2/3 판정이 그 회귀도 함께 막는다.
printf '%s\n' "$out" | grep -qx 'audit 발견: 3건' \
  && ok "보정률 집계: 주석 안 예시 숫자를 제외" \
  || ng "보정률 집계: 주석 제거 실패 — $(printf '%s' "$out" | tr '\n' ' ')"

# assert_metrics_fail <설명> <변형 명령...>
assert_metrics_fail() {
  local desc="$1" want="$2"; shift 2
  local f="$sandbox/metrics-case.md" out rc
  cp "$metrics_ok" "$f"
  "$@" "$f" || { ng "$desc — 변형 실패"; return; }
  out="$("$METRICS" "$f" 2>&1)"; rc=$?
  if [ "$rc" -ne 1 ]; then
    ng "$desc — exit 1 기대, 실제 $rc"
  elif printf '%s\n' "$out" | grep -qF "$want"; then
    ok "$desc"
  else
    ng "$desc — 사유에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

m_dash()    { awk '{gsub(/^- \*\*audit 발견\*\*: 1건$/, "- **audit 발견**: -"); print}' "$1" > "$1.t" && mv "$1.t" "$1"; }
m_nofield() { awk '!/^- \*\*보정 반영\*\*:/' "$1" > "$1.t" && mv "$1.t" "$1"; }
m_taskn()   { printf -- '- **audit 발견**: 5건\n' >> "$1"; }
m_word()    { awk '{gsub(/^- \*\*재시도\*\*: 1회$/, "- **재시도**: 미기록"); print}' "$1" > "$1.t" && mv "$1.t" "$1"; }

# 5차 audit F-3 반례: Task 1 의 지표 3종을 지우고 Task 0 에 같은 수만큼 중복시킨다.
# 파일 전체 개수만 세면 누락과 중복이 상쇄돼 계약 위반 summary 가 그대로 집계된다.
m_offset() {
  awk '
    /^### Task 1:/ { s = 1 }
    s && /^- \*\*(audit 발견|보정 반영|재시도)\*\*:/ { next }
    { print }
    /^- \*\*재시도\*\*: 0회$/ && !d { print "- **audit 발견**: 2건"; print "- **보정 반영**: 1건"; print "- **재시도**: 1회"; d = 1 }
  ' "$1" > "$1.t" && mv "$1.t" "$1"
}
# 이웃 반례: 한 Task 만 필드가 빠진 경우 (다른 Task 에는 그대로 있어 전역 개수는 0이 아니다).
m_onemiss() {
  awk '
    /^### Task 1:/ { s = 1 }
    s && /^- \*\*보정 반영\*\*:/ { next }
    { print }
  ' "$1" > "$1.t" && mv "$1.t" "$1"
}

assert_metrics_fail '보정률 집계: `-` 표기 격추'        "'audit 발견' 표기가"    m_dash
assert_metrics_fail '보정률 집계: 필드 누락 격추'        "'보정 반영' 필드를"     m_nofield
assert_metrics_fail '보정률 집계: Task N 지표 격추'      'Task N 블록에'          m_taskn
assert_metrics_fail '보정률 집계: 비수치 값 격추'        "'재시도' 표기가"        m_word
assert_metrics_fail '보정률 집계: Task별 누락+중복 상쇄(5차 audit F-3 반례) 격추' \
  "'audit 발견' 필드가 2개입니다"  m_offset
assert_metrics_fail '보정률 집계: 한 Task 만 필드 누락 격추' \
  "'보정 반영' 필드를"             m_onemiss

"$METRICS" >/dev/null 2>&1
[ $? -eq 2 ] && ok "사용오류: 인자 없음 (exit 2)" || ng "사용오류: 인자 없음 — exit 2 기대"
"$METRICS" "$sandbox/absent.md" >/dev/null 2>&1
[ $? -eq 2 ] && ok "사용오류: 읽을 수 없는 파일 (exit 2)" || ng "사용오류: 읽을 수 없는 파일 — exit 2 기대"

# --- 원장 링크 검사 (check-ledger-links.sh, issue #120) -----------------------------
#
# 케이스마다 새 `.ai` 트리를 만든다. 기본 트리는 K-0001 을 archive/ 로 옮기고 링크를 다 고친 상태이며,
# K-0001 과 active/ 에 남은 K-0002 가 서로를 가리킨다. 격추 케이스는 그 트리에서 한 곳만 바꾼다.
# 헬퍼 사본을 둔 issue-work·git-pr·git-pr-feedback 러너에 같은 케이스를 둔다. 한쪽을 고치면 나머지도 고친다.

# ledger_tree <이름> — 기본 트리를 "$sandbox/ledger-<이름>" 에 만들고 그 경로를 LT 에 둔다.
ledger_tree() {
  LT="$sandbox/ledger-$1"
  local A="$LT/.ai"
  mkdir -p "$A/70_ledger/active" "$A/70_ledger/archive" "$A/60_codebase/x"
  cat > "$A/70_ledger/index.md" <<'EOF'
# 원장

| [K-0002](active/K-0002-b.md) | 수용 |
| [K-0001](archive/K-0001-a.md#상태) | 해소 |
EOF
  printf '# K-0002\n\n관련: [K-0001](../archive/K-0001-a.md)\n' > "$A/70_ledger/active/K-0002-b.md"
  printf '# K-0001\n\n관련: [K-0002](../active/K-0002-b.md)\n' > "$A/70_ledger/archive/K-0001-a.md"
  printf '[K-0001](../../70_ledger/archive/K-0001-a.md#상태) [외부](https://example.com/70_ledger/active/K-0009-z.md)\n' \
    > "$A/60_codebase/x/flow.md"
}

# assert_ledger <기대: pass|fail|usage> <설명> <기대 출력> <인자...>
# 트리 루트(LT)에서 실행한다. fail 은 출력 전체가 기대 출력 1행과 같아야 한다
# — 기본 트리의 살아 있는 링크(앵커·외부 URL·상호 링크)가 오탐으로 섞이면 실패한다.
assert_ledger() {
  local want="$1" desc="$2" hit="$3"; shift 3
  local out rc
  out="$(cd "$LT" && "$LEDGER" "$@" 2>&1)"; rc=$?
  case "$want" in
    pass)  { [ "$rc" -eq 0 ] && [ -z "$out" ]; } && ok "$desc" \
             || ng "$desc (기대 exit 0·무출력, 실제 exit $rc — $(printf '%s' "$out" | tr '\n' ' '))" ;;
    fail)  { [ "$rc" -eq 1 ] && [ "$out" = "$hit" ]; } && ok "$desc" \
             || ng "$desc (기대 exit 1·[$hit], 실제 exit $rc — $(printf '%s' "$out" | tr '\n' ' '))" ;;
    usage) [ "$rc" -eq 2 ] && ok "$desc" || ng "$desc (기대 exit 2, 실제 $rc)" ;;
  esac
}

ledger_tree ok
assert_ledger pass "원장 링크: 옮긴 뒤 링크를 다 고친 트리 통과 (앵커·외부 URL·인자 생략)" ''

ledger_tree issue-archive
mkdir -p "$LT/.ai/90_issues/archive/issue-0001"
printf '[K-0001](../../../70_ledger/active/K-0001-a.md)\n' > "$LT/.ai/90_issues/archive/issue-0001/r.md"
assert_ledger pass "원장 링크: 90_issues/archive 아래 옛 경로만 남은 트리 통과" '' .ai

# 앵커를 붙인다 — 앵커를 떼지 못하면 파일 이름이 `.md` 로 끝나지 않아 후보에서 조용히 빠진다.
ledger_tree old-path
printf '# old\n[K-0001](../../70_ledger/active/K-0001-a.md#상태)\n' > "$LT/.ai/60_codebase/x/old.md"
assert_ledger fail "원장 링크: 옛 경로 링크 격추 (앵커 포함)" \
  '.ai/60_codebase/x/old.md:2: ../../70_ledger/active/K-0001-a.md#상태' .ai

ledger_tree incoming
printf '# K-0002\n\n관련: [K-0001](K-0001-a.md)\n' > "$LT/.ai/70_ledger/active/K-0002-b.md"
assert_ledger fail "원장 링크: 같은 디렉토리 들어오는 링크(남은 항목 → 옮긴 항목) 격추" \
  '.ai/70_ledger/active/K-0002-b.md:3: K-0001-a.md' .ai

ledger_tree outgoing
printf '# K-0001\n\n관련: [K-0002](K-0002-b.md)\n' > "$LT/.ai/70_ledger/archive/K-0001-a.md"
assert_ledger fail "원장 링크: 옮긴 항목에서 나가는 링크(옮긴 항목 → 남은 항목) 격추" \
  '.ai/70_ledger/archive/K-0001-a.md:3: K-0002-b.md' .ai

ledger_tree depth
printf '[K-0001](../70_ledger/archive/K-0001-a.md)\n' > "$LT/.ai/60_codebase/x/depth.md"
assert_ledger fail "원장 링크: 깊이 오계산 격추" \
  '.ai/60_codebase/x/depth.md:1: ../70_ledger/archive/K-0001-a.md' .ai

ledger_tree usage
assert_ledger usage "원장 링크: 없는 디렉토리 사용오류 격추" '' no-such-dir
assert_ledger usage "원장 링크: 인자 2개 사용오류 격추" '' .ai .ai

# 읽기 실패 (최종 감사 F-1). while 의 종료 상태가 마지막 awk 만 반영해, 앞 파일을 읽지 못해도 뒤 파일이 정상이면 0 이 나왔다.
# 정렬 순서로 첫·중간·마지막 위치에 읽을 수 없는 파일을 둔다. root 는 chmod 000 이어도 읽을 수 있어 읽기가 막히지 않으면 건너뛴다.
# ledger_unreadable <이름> <.ai 기준 파일> <위치> — 기본 트리에 읽을 수 없는 파일을 두고 종료 코드 2 를 기대한다.
ledger_unreadable() {
  ledger_tree "$1"
  local u="$LT/.ai/$2"
  printf '# 읽기 차단\n' > "$u"; chmod 000 "$u"
  if [ -r "$u" ]; then echo "skip   - 원장 링크: $3 파일 읽기 실패 (읽기를 막을 수 없는 환경)"
  else assert_ledger usage "원장 링크: $3 파일 읽기 실패 격추" '' .ai; fi
  chmod 644 "$u"
}
ledger_unreadable unreadable-first 60_codebase/a.md 첫
ledger_unreadable unreadable-mid   70_ledger/a.md   중간
ledger_unreadable unreadable-last  z.md             마지막

# 심볼릭 링크 루트 (최종 감사 F-2). find 가 명령행의 심볼릭 링크를 따라가지 않아 후보 0개로 통과했다.
# ledger_symlink <이름> — 기본 트리의 .ai 를 real-ai 로 옮기고 .ai 를 그 심볼릭 링크로 둔다.
ledger_symlink() {
  ledger_tree "$1"
  mv "$LT/.ai" "$LT/real-ai" && ln -s real-ai "$LT/.ai"
}

ledger_symlink symlink-ok
mkdir -p "$LT/real-ai/90_issues/archive/issue-0001"
printf '[K-0001](../../../70_ledger/active/K-0001-a.md)\n' > "$LT/real-ai/90_issues/archive/issue-0001/r.md"
assert_ledger pass "원장 링크: 심볼릭 링크 루트의 고친 트리 통과 (90_issues/archive 옛 경로·인자 생략)" ''

ledger_symlink symlink-old
printf '# old\n[K-0001](../../70_ledger/active/K-0001-a.md)\n' > "$LT/real-ai/60_codebase/x/old.md"
assert_ledger fail "원장 링크: 심볼릭 링크 루트의 옛 경로 격추 (.ai)" \
  '.ai/60_codebase/x/old.md:2: ../../70_ledger/active/K-0001-a.md' .ai
assert_ledger fail "원장 링크: 심볼릭 링크 루트의 옛 경로 격추 (.ai/)" \
  '.ai/60_codebase/x/old.md:2: ../../70_ledger/active/K-0001-a.md' .ai/

# glob 문자가 든 루트 (PR #123 리뷰). find -path 가 제외 경로를 glob 으로 읽어 루트의 [1] 이 문자 1 로 풀리면 90_issues/archive 가 빠지지 않았다.
# archive 의 옛 경로는 빠지고 그 밖의 옛 경로 1행만 나와야 한다.
ledger_tree 'glob[1]'
mkdir -p "$LT/.ai/90_issues/archive/issue-0001"
printf '[K-0001](../../../70_ledger/active/K-0001-a.md)\n' > "$LT/.ai/90_issues/archive/issue-0001/r.md"
printf '# old\n[K-0001](../../70_ledger/active/K-0001-a.md)\n' > "$LT/.ai/60_codebase/x/old.md"
assert_ledger fail "원장 링크: glob 문자가 든 루트에서 90_issues/archive 제외·옛 경로 격추" \
  "$LT/.ai/60_codebase/x/old.md:2: ../../70_ledger/active/K-0001-a.md" "$LT/.ai"

# `이름=값` 꼴 상대 루트 (PR #123 리뷰). awk 가 `scan=ledger/.ai/…` 인자를 변수 대입으로 읽어 파일을 검사하지 않고 0 으로 끝났다.
ledger_tree assign
mkdir "$LT/scan=ledger" && mv "$LT/.ai" "$LT/scan=ledger/.ai"
printf '# old\n[K-0001](../../70_ledger/active/K-0001-a.md)\n' > "$LT/scan=ledger/.ai/60_codebase/x/old.md"
assert_ledger fail "원장 링크: 이름=값 꼴 상대 루트의 옛 경로 격추" \
  'scan=ledger/.ai/60_codebase/x/old.md:2: ../../70_ledger/active/K-0001-a.md' scan=ledger/.ai

# --- 링크 갱신 규칙 (issue #120) --------------------------------------------------
#
# 원장 항목을 archive/ 로 옮긴 뒤의 링크 갱신은 SKILL.md `## 이슈 완료 시` 3단계 원장 해소 기재의 정의 행
# (`**들어오는 링크 갱신**:`)과 그 아래 헬퍼 호출 블록, `--response` 5단계의 참조 행이 계약이다.
# 정의 행은 파일 전체에서 정확히 1개로 세고 조각 8개를 그 행에서 판정한다. 위치·참조 판정은
# issue-0120 spec R2 의 두 [D] 를 옮긴 것이다. 호출 블록은 정의 행 다음 행부터 보류 항목 질의 행 앞까지에서
# 경로 설정 행과 호출 행을 본다 — 정의 행의 헬퍼 이름 조각으로는 경로 오타나 호출 행 누락을 잡지 못한다.
# 위반 행은 판정 이름(정의·위치·참조·호출)으로 시작하고, 격추 케이스는 노린 판정이 위반을 냈는지 본다.
# git-pr·git-pr-feedback 러너에도 같은 판정을 그 스킬의 적용 지점에 맞춰 둔다.

# check_link_rule <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_link_rule() {
  local re n line a cfg v blk
  re='^ *([0-9]+\.|-) \*\*들어오는 링크 갱신\*\*: '
  n=$(grep -cE "$re" "$1")
  if [ "$n" = 1 ]; then
    line=$(grep -E "$re" "$1")
    for a in '`.ai/` 아래 문서' '`.ai/90_issues/archive/` 제외' '`70_ledger/active/K-<번호>-`' \
             '링크가 있는 문서 위치에서 다시 계산' '`check-ledger-links.sh`' '0건' \
             '같은 디렉토리 링크' '옮긴 항목 안에서'; do
      case "$line" in *"$a"*) ;; *) echo "정의: 정의 행에 [$a] 없음" ;; esac
    done
  else
    echo "정의: 정의 행 ${n}개 (기대 1개)"
  fi
  awk '/^## 이슈 완료 시$/ { s = 1; next } /^## / { s = 0 }
       s && /\*\*원장 해소 기재\*\*/ && !a { a = NR }
       s && /^ *- \*\*들어오는 링크 갱신\*\*: / { b = NR }
       s && /\*\*보류 항목 원장 등재 질의\*\*/ { c = NR }
       END { if (!(a && b && c && a < b && b < c)) print "위치: 원장 해소 기재 " a+0 ", 정의 " b+0 ", 보류 " c+0 }' "$1"
  resp_section "$1" | awk '/^  5\. /{f=1} f && /^[^[:space:]]/ && !/^  5\. /{f=0} f' \
    | grep -q '들어오는 링크 갱신' || echo '참조: --response 5단계에 들어오는 링크 갱신 참조 없음'
  # 호출 블록: 정의 행 다음 행부터 보류 항목 질의 행(없으면 다음 `## ` 제목) 앞까지
  blk=$(awk '/^ *([0-9]+\.|-) \*\*들어오는 링크 갱신\*\*: / { r = 1; next }
             r && (/\*\*보류 항목 원장 등재 질의\*\*/ || /^## /) { r = 0 }
             r' "$1")
  n=$(grep -cE "^[[:space:]]*ledger_links='" "$1")
  [ "$n" = 1 ] || echo "호출: 경로 설정 행 ${n}개 (기대 1개)"
  cfg=$(printf '%s\n' "$blk" | grep -E "^[[:space:]]*ledger_links='")
  if [ -z "$cfg" ]; then
    echo '호출: 호출 블록에 경로 설정 행 없음'
  else
    v=${cfg#*\'}; v=${v%%\'*}
    case "$v" in '<skill 디렉토리>/'*) v="$HERE/../${v#'<skill 디렉토리>/'}" ;; esac
    { [ -f "$v" ] && [ -x "$v" ]; } || echo "호출: 경로 설정 값 [$v] 이 실행 가능한 파일이 아님"
    printf '%s\n' "$blk" | awk '/^[[:space:]]*ledger_links=/ { p = 1; next } p && /^[[:space:]]*"\$ledger_links"/ { n++ }
                                END { exit !n }' \
      || echo '호출: 경로 설정 행 뒤에 "$ledger_links" 호출 행 없음'
  fi
}

# assert_link_rule <파일> <기대: pass | 판정 이름> <설명>
# 격추 케이스는 노린 판정 이름으로 시작하는 위반 행이 있어야 통과한다
# — 변형이 다른 판정에만 걸리면 노린 판정이 깨져도 알 수 없다.
assert_link_rule() {
  local out
  out="$(check_link_rule "$1")"
  if [ "$2" = pass ]; then
    if [ -z "$out" ]; then ok "$3 (위반 0건)"; else ng "$3 (기대 0건, 실제 [$out])"; fi
  elif printf '%s\n' "$out" | grep -q "^$2: "; then
    ok "$3 ($2 위반 검출)"
  else
    ng "$3 (기대 [$2: …], 실제 [$out])"
  fi
}

# 호출 블록의 두 변형(lr-bad-path·lr-no-call)은 그 블록 행만 바꿔 정의·위치·참조 판정은 그대로 둔다.
awk '!/^ *([0-9]+\.|-) \*\*들어오는 링크 갱신\*\*: /' "$SKILL" > "$sandbox/lr-del.md"
drop_literal "$SKILL" '링크가 있는 문서 위치에서 다시 계산' > "$sandbox/lr-no-depth.md"
awk '/^ *- \*\*들어오는 링크 갱신\*\*: / { held = $0; next } { print }
     /^   - \*\*보류 항목 원장 등재 질의\*\*: / { print held }' "$SKILL" > "$sandbox/lr-moved.md"
awk '!/^ *- \*\*옮긴 뒤 링크 갱신\*\*: /' "$SKILL" > "$sandbox/lr-no-ref.md"
awk '/^[[:space:]]*ledger_links=/ { sub(/check-ledger-links\.sh/, "missing-helper.sh") } { print }' \
  "$SKILL" > "$sandbox/lr-bad-path.md"
awk '!/^[[:space:]]*"\$ledger_links"/' "$SKILL" > "$sandbox/lr-no-call.md"

assert_link_rule "$SKILL"                    pass "링크 갱신 규칙: 실제 SKILL.md 정의 행·적용 지점·호출 블록 통과"
assert_link_rule "$sandbox/lr-del.md"        정의 "링크 갱신 규칙: 정의 행 삭제 격추"
assert_link_rule "$sandbox/lr-no-depth.md"   정의 "링크 갱신 규칙: 정의 행의 깊이 재계산 조각 삭제 격추"
assert_link_rule "$sandbox/lr-moved.md"      위치 "링크 갱신 규칙: 정의 행을 보류 항목 질의 행 뒤로 이동 격추"
assert_link_rule "$sandbox/lr-no-ref.md"     참조 "링크 갱신 규칙: --response 5단계 옮긴 뒤 링크 갱신 참조 행 삭제 격추"
assert_link_rule "$sandbox/lr-bad-path.md"   호출 "링크 갱신 규칙: 경로 설정 값을 없는 파일로 바꾼 호출 블록 격추"
assert_link_rule "$sandbox/lr-no-call.md"    호출 "링크 갱신 규칙: 호출 행 삭제 격추"

# --- 테스트 원칙 조항 (issue #122) --------------------------------------------------
#
# `testing-principles` 파일 쌍을 조건부로 참조하는 조항은 문장이 곧 계약이다 (Task별 테스트 배치).
# SKILL.md `## 참조 문서`의 두 파일 항목, "새 이슈 시작 시" 3-2 범위의 층 표 참조·기기 확인 Task 문장,
# plan 템플릿 `## 테스트 계획` 안내의 층 행이 local 파일을 참조하는지를 앵커로 판정하고, 앵커마다 지운 사본과 범위 밖으로 옮긴 사본을 격추한다.
# 조건·우선순위의 뜻은 판정하지 않는다 (이슈 spec 의 [QD] 몫).

# check_testing_skill <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_testing_skill() {
  awk '/^## 참조 문서/ { r = 1; next } r && /^## / { r = 0 }
       r && /^  - `\.ai\/10_rules\/testing-principles\.md`·`\.ai\/10_rules\/testing-principles-local\.md` — / { n++ }
       /^   - \*\*3-2\. 승인 후\*\*/ { s = 1 } s && /^4\. / { s = 0 }
       s && /^     - \*\*테스트 층 표\*\*: / && index($0, "testing-principles-local.md`가 있으면 plan `테스트 계획`의 `층` 칸은 그 파일의 테스트 층 표에서 고르고") { l++ }
       s && index($0, "기기 확인 Task는 두지 않는다") { d++ }
       END { if (n != 1) print "참조 문서의 테스트 원칙 항목 " n + 0 "개 (기대 1개)"
             if (l < 1) print "3-2 테스트 층 표 항목에 층 칸의 testing-principles-local.md 참조 없음"
             if (d < 1) print "3-2 범위에 기기 확인 Task 문장 없음" }' "$1"
}

# check_testing_plan <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# issue #145: 층과 러너를 고르는 자리가 spec 완료의 정의 [D]와 Task 완료 기준에서 `## 테스트 계획`의 층 칸으로 바뀌었다.
check_testing_plan() {
  awk '/^## / { s = ($0 == "## 테스트 계획") }
       s && /^- 층: / { n++; if (index($0, "`.ai/10_rules/testing-principles-local.md`가 있으면 그 파일의 테스트 층 표를 따른다")) l++ }
       END { if (n != 1) print "테스트 계획 안내의 층 행 " n + 0 "개 (기대 1개)"
             else if (l < 1) print "테스트 계획 안내의 층 행에 testing-principles-local.md 참조 없음" }' "$1"
}

awk '!index($0, "  - `.ai/10_rules/testing-principles.md`·`.ai/10_rules/testing-principles-local.md` — ")' \
  "$SKILL" > "$sandbox/tr-ref-del.md"
drop_literal "$SKILL" '`.ai/10_rules/testing-principles-local.md`가 있으면 plan `테스트 계획`의 `층` 칸' > "$sandbox/tr-32-no-local.md"
drop_literal "$SKILL" '기기 확인 Task는 두지 않는다' > "$sandbox/tr-32-no-device.md"
awk '/^     - \*\*테스트 층 표\*\*: / { held = $0; next } { print } /^4\. / && held { print held; held = "" }' \
  "$SKILL" > "$sandbox/tr-32-moved.md"
drop_literal "$TEMPLATE" '`.ai/10_rules/testing-principles-local.md`가 있으면 그 파일의 테스트 층 표를 따른다' > "$sandbox/tr-plan-del.md"
awk '/^- 층: / { held = $0; next } { print } /^## Tasks$/ && held { print ""; print held; held = "" }' \
  "$TEMPLATE" > "$sandbox/tr-plan-moved.md"

assert_structure check_testing_skill "$SKILL"                      pass "테스트 원칙 조항: SKILL.md 참조 항목·3-2 층 표 문장 통과"
assert_structure check_testing_plan  "$TEMPLATE"                   pass "테스트 원칙 조항: plan 템플릿 테스트 계획 층 안내 통과"
assert_structure check_testing_skill "$sandbox/tr-ref-del.md"      fail "테스트 원칙 조항: SKILL.md 참조 항목 삭제 격추"
assert_structure check_testing_skill "$sandbox/tr-32-no-local.md"  fail "테스트 원칙 조항: 3-2 local 층 표 참조 삭제 격추"
assert_structure check_testing_skill "$sandbox/tr-32-no-device.md" fail "테스트 원칙 조항: 3-2 기기 확인 Task 문장 삭제 격추"
assert_structure check_testing_skill "$sandbox/tr-32-moved.md"     fail "테스트 원칙 조항: 3-2 층 표 항목의 4단계 이동 격추"
assert_structure check_testing_plan  "$sandbox/tr-plan-del.md"     fail "테스트 원칙 조항: 테스트 계획 층 안내의 local 참조 삭제 격추"
assert_structure check_testing_plan  "$sandbox/tr-plan-moved.md"   fail "테스트 원칙 조항: 테스트 계획 층 안내의 Tasks 섹션 이동 격추"

# --- 이슈 본문 템플릿 (issue #130) ------------------------------------------------
#
# `--create` 초안, 3-1 근거 판정, issue-audit `--plan` 1단계가 같은 이슈 본문 구조를 읽는다.
# 본문 헤더 6개(issue #145에서 `## 정한 것`을, issue #156에서 `## 배포 후 확인`을 더함)와 접기 제목 3개를 열거해 그 외 0건까지 판정하고(HTML 주석 안 안내문은 빼고 센다),
# 접기 안 헤더와 `## 검토 필요` 앞 접기를 위반으로 센다.
# 완료의 정의 섹션의 AC 행과 포함 항목 AC 규칙 문장은 섹션 범위로 판정한다.
# 규칙 문장은 주석 안 안내라 주석 행도 세며, 다른 섹션으로 옮긴 문장은 세지 않는다.

BODY_TPL="$HERE/../templates/issue-body-template.md"

# check_body_template <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_body_template() {
  awk '
    sec == "완료의 정의" && index($0, "포함 항목마다 AC를 1개 이상") { rule++ }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    /^## / { h = h $0 "|"; sec = substr($0, 4); if (d > 0) print "접기 안 헤더 " $0 }
    /^## 검토 필요$/ { k = 1 }
    /^<details>/ { d++; if (!k) print "검토 필요 앞 접기" }
    /^<\/details>/ { d-- }
    { t = $0; while (match(t, /<summary>[^<]+<\/summary>/)) { s = s substr(t, RSTART, RLENGTH) "|"; t = substr(t, RSTART + RLENGTH) } }
    sec == "완료의 정의" && /^- \[ \] AC[0-9]+: / { ac++ }
    /^### 포함$/ { if (sec == "범위") { bi++; bi_at = NR } else bout++ }
    /^### 제외$/ { if (sec == "범위") { be++; be_at = NR } else bout++ }
    /^\*\*(포함|제외)\*\*/ { bold++ }
    END {
      if (h != "## 목표|## 범위|## 완료의 정의|## 배포 후 확인|## 정한 것|## 검토 필요|") print "본문 헤더 구성 [" h "]"
      if (bi != 1 || be != 1) print "범위 표지 제목 포함 " bi + 0 "개·제외 " be + 0 "개 (기대 각 1개)"
      else if (bi_at > be_at) print "범위 포함·제외 표지 순서 역전"
      if (bout) print "포함·제외 표지 제목이 범위 섹션 밖: " bout "개"
      if (bold) print "굵은 글씨 포함·제외 표지 " bold "행 (표지는 ### 포함·### 제외 제목)"
      if (s != "<summary>배경</summary>|<summary>현재 동작 → 기대 동작</summary>|<summary>연관 문서</summary>|")
        print "접기 구성 [" s "]"
      if (ac < 1) print "완료의 정의에 AC 행 없음"
      if (rule < 1) print "완료의 정의 안내에 포함 항목 AC 규칙 없음"
    }' "$1"
}

awk '!/^## 목표$/' "$BODY_TPL" > "$sandbox/bt-no-goal.md"
awk '/^## 범위$/ { hold = 1 } /^## 완료의 정의$/ { hold = 0 } hold { buf = buf $0 "\n"; next }
     /^## 검토 필요$/ { printf "%s", buf } { print }' "$BODY_TPL" > "$sandbox/bt-swap-order.md"
awk '/^## 검토 필요$/ { hold = 1 } hold && /^<details>/ { hold = 0 } hold { buf = buf $0 "\n"; next }
     { print } /^<summary>배경<\/summary>$/ { print ""; printf "%s", buf }' "$BODY_TPL" > "$sandbox/bt-review-folded.md"
awk '{ sub(/<summary>배경<\/summary>/, "<summary>배경과 계기</summary>"); print }' "$BODY_TPL" > "$sandbox/bt-summary-renamed.md"
awk '!/^- \[ \] AC[0-9]+: /' "$BODY_TPL" > "$sandbox/bt-no-ac.md"
drop_literal "$BODY_TPL" '포함 항목마다 AC를 1개 이상' > "$sandbox/bt-no-rule.md"
BT_RULE="$(grep -F '포함 항목마다 AC를 1개 이상' "$BODY_TPL")" \
  awk 'index($0, "포함 항목마다 AC를 1개 이상") { next } /^## 완료의 정의$/ { print ENVIRON["BT_RULE"]; print "" } { print }' \
  "$BODY_TPL" > "$sandbox/bt-rule-in-scope.md"

assert_structure check_body_template "$BODY_TPL"                        pass "이슈 본문 템플릿: 실제 템플릿 통과"
assert_structure check_body_template "$sandbox/bt-no-goal.md"           fail "이슈 본문 템플릿: 목표 헤더 삭제 격추"
assert_structure check_body_template "$sandbox/bt-swap-order.md"        fail "이슈 본문 템플릿: 범위·완료의 정의 순서 바꿈 격추"
assert_structure check_body_template "$sandbox/bt-review-folded.md"     fail "이슈 본문 템플릿: 검토 필요의 접기 안 이동 격추"
assert_structure check_body_template "$sandbox/bt-summary-renamed.md"   fail "이슈 본문 템플릿: 접기 제목 변경 격추"
assert_structure check_body_template "$sandbox/bt-no-ac.md"             fail "이슈 본문 템플릿: 완료의 정의 AC 행 삭제 격추"
assert_structure check_body_template "$sandbox/bt-no-rule.md"           fail "이슈 본문 템플릿: 포함 항목 AC 규칙 문장 삭제 격추"
assert_structure check_body_template "$sandbox/bt-rule-in-scope.md"     fail "이슈 본문 템플릿: 포함 항목 AC 규칙 문장의 범위 섹션 이동 격추"

# --- --create 절 (issue #130) -----------------------------------------------------
#
# 이슈 등록은 외부 공개 행위라 승인 게이트·대상 저장소 명시·작업 파일 1개가 절 문장으로 지켜진다.
# `## 옵션` 아래 절 1개, 동작 단계 7개의 이름·순서(그 외 단계 0건, #151에서 `되말하기와 질문` 추가), 절이 가리키는 작업 파일 집합,
# 파일 전체의 `gh issue create --` 명령 행마다 `--repo '`·`--body-file`, 승인 전 미실행·active 무변경 문장을 판정한다.
# 분할 권고와 AC 미대응 포함 항목 보고는 요약 제시 단계 범위(다음 번호 단계 전까지)로 판정해, 다른 단계로 옮긴 문장은 세지 않는다.

# check_create_section <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_create_section() {
  local n sec got st p
  n="$(grep -c '^### `--create`$' "$1")"
  [ "$n" -eq 1 ] || echo "옵션 절 개수 ${n}개 (기대 1개)"
  awk '/^## 옵션$/ { o = NR } /^### `--create`$/ { c = NR }
       END { if (!o || !c || c < o) print "--create 절이 옵션 섹션 밖" }' "$1"
  sec="$(awk '/^### `--create`$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1")"
  got="$(printf '%s\n' "$sec" | grep -oE '^  [0-9]+\. \*\*[^*]+\*\*' | sed -E 's/^  [0-9]+\. //' | tr '\n' '|')"
  [ "$got" = '**되말하기와 질문**|**초안 작성**|**요약 제시**|**승인**|**등록**|**번호 보고**|**시작 질의**|' ] || echo "동작 단계 구성·순서 [$got]"
  got="$(printf '%s\n' "$sec" | grep -oE "\.ai/99_workspace/[^\`' )]+" | sort -u | tr '\n' '|')"
  [ "$got" = '.ai/99_workspace/issue-create-body.md|' ] || echo "작업 파일 [$got]"
  [ "$(grep -c 'gh issue create --' "$1")" -ge 1 ] || echo "gh issue create 명령 행 없음"
  grep -n 'gh issue create --' "$1" | grep -vF -e "--repo '" | sed 's/^/명령 행에 --repo 없음: /'
  grep -n 'gh issue create --' "$1" | grep -vF -e '--body-file' | sed 's/^/명령 행에 --body-file 없음: /'
  for p in '승인 전에는 `gh issue create`를 실행하지 않는다' 'active 작업 파일을 옮기거나 지우지 않는다'; do
    printf '%s\n' "$sec" | grep -qF -- "$p" || echo "절에 문장 없음 [$p]"
  done
  st="$(printf '%s\n' "$sec" | awk '/^  [0-9]+\. \*\*요약 제시\*\*/ { s = 1; print; next } s && /^  [0-9]+\. / { exit } s')"
  for p in '서로 독립으로 머지할 수 있는' '분할을 권고' '수치 기준은 두지 않' '결정은 사용자' 'AC가 대응하지 않는 포함 항목' \
           '완료의 정의의 묶음별 항목 수, 정한 것, 검토 필요' '포함과 같은 묶음 제목마다 AC 수'; do
    printf '%s\n' "$st" | grep -qF -- "$p" || echo "요약 제시 단계에 [$p] 없음"
  done
}

# 단계·명령 행 변형은 --create 절 범위(f)에서만 건다. 같은 모양의 행이 다른 절에 생겨도 사본이 어긋나지 않게 하기 위함이다.
awk '!/^### `--create`$/' "$SKILL" > "$sandbox/cr-no-section.md"
awk '/^### `--create`$/ { f = 1 } f && /^## / { f = 0 } f && /^### / && !/^### `--create`$/ { f = 0 }
     f && /^  [0-9]+\. \*\*요약 제시\*\*/ { sub(/\*\*요약 제시\*\*/, "**승인**"); print; next }
     f && /^  [0-9]+\. \*\*승인\*\*/ { sub(/\*\*승인\*\*/, "**요약 제시**"); print; next } { print }' \
  "$SKILL" > "$sandbox/cr-swap-steps.md"
awk '{ print } /^  [0-9]+\. \*\*시작 질의\*\*/ { print "  8. **정리**: 초안 파일을 지운다." }' "$SKILL" > "$sandbox/cr-extra-step.md"
drop_literal "$SKILL" '승인 전에는 `gh issue create`를 실행하지 않는다' > "$sandbox/cr-no-approval.md"
drop_literal "$SKILL" 'active 작업 파일을 옮기거나 지우지 않는다' > "$sandbox/cr-no-active.md"
awk -v r="--repo '[^']*' " '/gh issue create --/ { sub(r, "") } { print }' "$SKILL" > "$sandbox/cr-no-repo.md"
awk -v r=" --body-file '[^']*'" '/gh issue create --/ { sub(r, "") } { print }' "$SKILL" > "$sandbox/cr-no-body-file.md"
awk '{ print } /^  [0-9]+\. \*\*초안 작성\*\*/ { print "     - 제목은 `.ai/99_workspace/issue-create-title.md`에 따로 쓴다." }' \
  "$SKILL" > "$sandbox/cr-second-file.md"
drop_literal "$SKILL" '서로 독립으로 머지할 수 있는' > "$sandbox/cr-no-split-indep.md"
drop_literal "$SKILL" '분할을 권고' > "$sandbox/cr-no-split-advise.md"
drop_literal "$SKILL" '수치 기준은 두지 않' > "$sandbox/cr-no-split-number.md"
drop_literal "$SKILL" '결정은 사용자' > "$sandbox/cr-no-split-user.md"
drop_literal "$SKILL" 'AC가 대응하지 않는 포함 항목' > "$sandbox/cr-no-ac-report.md"
drop_literal "$SKILL" '완료의 정의의 묶음별 항목 수, 정한 것, 검토 필요' > "$sandbox/cr-no-decided.md"
drop_literal "$SKILL" '포함과 같은 묶음 제목마다 AC 수' > "$sandbox/cr-no-ac-count.md"
awk 'index($0, "AC가 대응하지 않는 포함 항목") { held = $0; next } { print }
     /^  [0-9]+\. \*\*승인\*\*/ && held { print held; held = "" }' "$SKILL" > "$sandbox/cr-ac-report-moved.md"
awk '/^### `--create`$/ { f = 1 } f && /^### `--workflow-only`$/ { f = 0 }
     f { buf = buf $0 "\n"; next } { line[++n] = $0 }
     END { for (i = 1; i <= n; i++) { if (line[i] == "## 옵션") printf "%s", buf; print line[i] } }' \
  "$SKILL" > "$sandbox/cr-before-options.md"

# variant_differs <원본> <사본> <설명> → 사본이 원본과 같으면 NOT OK.
# 변형 패턴이 원본에 걸리지 않으면 사본이 원본과 같아져, 원본이 통과할 때 fail 기대가 깨지거나
# 원본이 위반일 때 격추 케이스가 그대로 통과한다. 단계 번호가 밀려 패턴이 빗나가는 일을 여기서 잡는다(#151).
variant_differs() {
  if cmp -s "$1" "$2"; then ng "$3 (변형이 원본과 같음)"; else ok "$3 (변형이 원본과 다름)"; fi
}
for v in cr-swap-steps cr-extra-step cr-second-file cr-ac-report-moved; do
  variant_differs "$SKILL" "$sandbox/$v.md" "--create 절 사전 점검: $v"
done

assert_structure check_create_section "$SKILL"                          pass "--create 절: 실제 SKILL.md 통과"
assert_structure check_create_section "$sandbox/cr-no-section.md"       fail "--create 절: 절 헤더 삭제 격추"
assert_structure check_create_section "$sandbox/cr-swap-steps.md"       fail "--create 절: 요약 제시·승인 단계 순서 바꿈 격추"
assert_structure check_create_section "$sandbox/cr-extra-step.md"       fail "--create 절: 동작 단계 추가 격추"
assert_structure check_create_section "$sandbox/cr-no-approval.md"      fail "--create 절: 승인 전 미실행 문장 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-active.md"        fail "--create 절: active 무변경 문장 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-repo.md"          fail "--create 절: --repo 없는 명령 행 격추"
assert_structure check_create_section "$sandbox/cr-no-body-file.md"     fail "--create 절: --body-file 없는 명령 행 격추"
assert_structure check_create_section "$sandbox/cr-second-file.md"      fail "--create 절: 두 번째 작업 파일 경로 추가 격추"
assert_structure check_create_section "$sandbox/cr-no-split-indep.md"   fail "--create 절: 분할 권고 조건 문구 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-split-advise.md"  fail "--create 절: 분할 권고 문구 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-split-number.md"  fail "--create 절: 분할 수치 기준 미사용 문구 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-split-user.md"    fail "--create 절: 분할 결정 주체 문구 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-ac-report.md"     fail "--create 절: AC 미대응 포함 항목 보고 문구 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-decided.md"       fail "--create 절: 요약 제시의 묶음별 항목 수·정한 것 삭제 격추"
assert_structure check_create_section "$sandbox/cr-no-ac-count.md"      fail "--create 절: 묶음 제목별 AC 수 문구 삭제 격추"
assert_structure check_create_section "$sandbox/cr-ac-report-moved.md"  fail "--create 절: AC 미대응 포함 항목 보고의 승인 단계 이동 격추"
assert_structure check_create_section "$sandbox/cr-before-options.md"   fail "--create 절: 절의 옵션 섹션 앞 이동 격추"

# --- AC 정제 (issue #130) ---------------------------------------------------------
#
# 3-2가 이슈 본문의 AC를 번호와 문장 그대로 옮기고 `(R<n>)`으로 요구사항에 잇는다(issue #145에서 레벨 정제·출처 표기를 없앴다).
# SKILL.md는 3-2 범위(`3-2. 승인 후` 행부터 `4. ` 행 전까지)에 `AC 옮기기` 항목 1개와 그 항목 안의 조항 문구가 있는지 본다.
# 다른 단계나 다른 항목으로 옮긴 문장은 세지 않는다.
# spec 템플릿은 완료의 정의 AC 행이 `(R<n>)` 표기로 끝나고 옛 출처 표기(`(AC<n>)`·`(AC 없음: …)`)가 남지 않았는지(issue #145),
# plan 템플릿은 `## Tasks` 안내(Task 0 전까지)에 진행만 판정한다는 문장이 있는지 본다.

# check_ac_refine_skill <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_ac_refine_skill() {
  local r n p
  r="$(awk '/^   - \*\*3-2\. 승인 후\*\*/ { s = 1 } s && /^4\. / { exit } s' "$1")"
  [ -n "$r" ] || echo "3-2 범위 없음"
  n="$(printf '%s\n' "$r" | grep -c '^     - \*\*AC 옮기기\*\*: ')"
  [ "$n" -eq 1 ] || echo "3-2의 AC 옮기기 항목 ${n}개 (기대 1개)"
  r="$(printf '%s\n' "$r" | awk '/^     - \*\*AC 옮기기\*\*: / { s = 1; print; next } s && /^       / { print; next } { s = 0 }')"
  for p in '같은 묶음 제목·문장·번호로 옮기고' '`(R<n>)`이나 `(R<n>, R<m>)`으로 붙인다' '포함 R마다 AC가 1개 이상 연결' \
           '같은 AC 번호의 행은 하나' 'spec이 AC를 다음 번호로 직접 쓴다' '이슈 본문에 올릴지는 6단계가 묻는다' \
           'AC 번호는 뒤에만 추가하고 다시 매기지 않는다' '레벨 태그, 검증 명령, 케이스 목록을 적지 않는다'; do
    printf '%s\n' "$r" | grep -qF -- "$p" || echo "3-2 AC 옮기기에 [$p] 없음"
  done
}

# check_ac_refine_spec_tpl <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_ac_refine_spec_tpl() {
  awk '/^## 완료의 정의/ { s = 1; next } /^## / { s = 0 }
       /<!--/ { c = 1 }
       c { if (/-->/) c = 0; next }
       s && /^- \[ \] / {
         if ($0 ~ /^- \[ \] AC[0-9]+: .* \(R[0-9]+(, R[0-9]+)*\)$/) n++
         else print "R 표기로 끝나지 않는 완료의 정의 행 (행 " NR ")"
         if ($0 ~ /\(AC[0-9]+(, AC[0-9]+)*\)/ || index($0, "(AC 없음:")) print "옛 출처 표기가 남음 (행 " NR ")"
       }
       END { if (n < 1) print "R 표기가 붙은 AC 행 예시 없음" }' "$1"
}

# check_ac_refine_plan_tpl <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_ac_refine_plan_tpl() {
  local r p
  r="$(awk '/^## Tasks$/ { s = 1 } /^### Task 0/ { exit } s' "$1")"
  for p in '진행만 판정' 'spec에 없는 결과를 더하지 않는다'; do
    printf '%s\n' "$r" | grep -qF -- "$p" || echo "Tasks 안내에 [$p] 없음"
  done
}

# AC 옮기기 항목(하위 행 포함)을 3-2 범위 밖의 4단계 아래로 옮긴다.
awk '/^     - \*\*AC 옮기기\*\*: / { hold = 1; buf = $0 "\n"; next } hold && /^       / { buf = buf $0 "\n"; next }
     hold { hold = 0; held = 1 } { print } held && /^4\. / { printf "%s", buf; held = 0 }' "$SKILL" > "$sandbox/ar-moved-step4.md"
awk '{ print } /^     - \*\*AC 옮기기\*\*: / { print }' "$SKILL" > "$sandbox/ar-dup.md"
awk '/^## 완료의 정의/ { s = 1 } s && /^- \[ \] AC1: / { sub(/ \(R[0-9]+(, R[0-9]+)*\)$/, "") } { print }' \
  "$SPEC_TPL" > "$sandbox/ar-spec-no-rmark.md"
awk '/^- \[ \] AC1: / { sub(/ \(R1\)$/, " (AC1) (R1)") } { print }' "$SPEC_TPL" > "$sandbox/ar-spec-old-source.md"
awk '!index($0, "spec에 없는 결과를 더하지 않는다")' "$TEMPLATE" > "$sandbox/ar-plan-no-rule.md"

assert_structure check_ac_refine_skill    "$SKILL"                            pass "AC 정제: 실제 SKILL.md 3-2 AC 옮기기 통과"
for p in '같은 묶음 제목·문장·번호로 옮기고' '`(R<n>)`이나 `(R<n>, R<m>)`으로 붙인다' '포함 R마다 AC가 1개 이상 연결' \
         '같은 AC 번호의 행은 하나' 'spec이 AC를 다음 번호로 직접 쓴다' '이슈 본문에 올릴지는 6단계가 묻는다' \
         'AC 번호는 뒤에만 추가하고 다시 매기지 않는다' '레벨 태그, 검증 명령, 케이스 목록을 적지 않는다'; do
  drop_literal "$SKILL" "$p" > "$sandbox/ar-drop.md"
  assert_structure check_ac_refine_skill  "$sandbox/ar-drop.md"               fail "AC 정제: 3-2 AC 옮기기의 [${p}] 삭제 격추"
done
assert_structure check_ac_refine_skill    "$sandbox/ar-moved-step4.md"        fail "AC 정제: AC 옮기기 항목의 4단계 이동 격추"
assert_structure check_ac_refine_skill    "$sandbox/ar-dup.md"                fail "AC 정제: AC 옮기기 항목 중복 격추"
assert_structure check_ac_refine_spec_tpl "$SPEC_TPL"                         pass "AC 정제: 실제 spec 템플릿 AC 행 R 표기 통과"
assert_structure check_ac_refine_spec_tpl "$sandbox/ar-spec-no-rmark.md"      fail "AC 정제: spec 템플릿 AC 행 R 표기 삭제 격추"
assert_structure check_ac_refine_spec_tpl "$sandbox/ar-spec-old-source.md"    fail "AC 정제: spec 템플릿 옛 출처 표기 다시 넣기 격추"
assert_structure check_ac_refine_plan_tpl "$TEMPLATE"                         pass "AC 정제: 실제 plan 템플릿 Tasks 안내 통과"
assert_structure check_ac_refine_plan_tpl "$sandbox/ar-plan-no-rule.md"       fail "AC 정제: plan 템플릿 진행만 판정 문장 삭제 격추"

# --- 변경 통제 (issue #130) -------------------------------------------------------
#
# 3-2 작성과 작업 진행 중의 변경을 구체화·확장·완화로 나누고 확장·완화만 질의하는 규칙이 문장으로 지켜진다.
# SKILL.md는 `## 작업 진행 중` 범위의 `- **변경 통제**:` 항목 1개(다음 `- ` 항목 전까지)와 하위 3종 각 1개,
# 하위 행마다 정의·처리 문구, 3-2 범위(`3-2. 승인 후` 행부터 `4. ` 행 전까지)의 변경 통제 항목을 판정한다. 테스트 기대값 조항은 아래 `기대값 완화`가 본다.
# workflow 템플릿은 `active/issue-workflow.md`의 원본이라 `## 작업 진행 중`의 변경 통제 항목 1개와 세 분류·처리 문구를 본다.

WORKFLOW_TPL="$HERE/../templates/issue-workflow-template.md"

# check_change_control_skill <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_change_control_skill() {
  local b n k l p
  b="$(awk '/^## 작업 진행 중$/ { w = 1; next } w && /^## / { exit }
            w && /^- \*\*변경 통제\*\*:/ { s = 1; print; next } s && /^- / { s = 0 } s' "$1")"
  n="$(printf '%s\n' "$b" | grep -c '^- \*\*변경 통제\*\*:')"
  [ "$n" -eq 1 ] || echo "작업 진행 중의 변경 통제 항목 ${n}개 (기대 1개)"
  for k in 구체화 확장 완화; do
    n="$(printf '%s\n' "$b" | grep -cE "^  - \*\*$k\*\*: ")"
    [ "$n" -eq 1 ] || echo "변경 통제의 $k 항목 ${n}개 (기대 1개)"
  done
  l="$(printf '%s\n' "$b" | grep -E '^  - \*\*구체화\*\*: ')"
  for p in '판정 기준만 명확히' '질의 없이 반영' 'AC 문장은 바꾸지 않고 `결정 사항`이나 `테스트 계획`에 적는다'; do
    printf '%s\n' "$l" | grep -qF -- "$p" || echo "구체화 항목에 [$p] 없음"
  done
  l="$(printf '%s\n' "$b" | grep -E '^  - \*\*확장\*\*: ')"
  for p in '범위 확장' '원장 등재' '새 이슈(`--create`)'; do
    printf '%s\n' "$l" | grep -qF -- "$p" || echo "확장 항목에 선택지 [$p] 없음"
  done
  l="$(printf '%s\n' "$b" | grep -E '^  - \*\*완화\*\*: ')"
  for p in 'AC를 빼거나 제외로 옮기는' '재승인 없이 반영하지 않는다' '확장과 같은 파일·명령·승인 규칙으로 이슈 본문도 고친다'; do
    printf '%s\n' "$l" | grep -qF -- "$p" || echo "완화 항목에 [$p] 없음"
  done
  printf '%s\n' "$b" | head -1 | grep -qF '분류 기준선은 이슈 본문의 AC다' || echo "변경 통제 첫 행에 분류 기준선 없음"
  awk '/^   - \*\*3-2\. 승인 후\*\*/ { s = 1 } s && /^4\. / { exit } s && /^     - \*\*변경 통제\*\*: / && index($0, "`## 작업 진행 중`의 변경 통제를 따른다") { n++ }
       END { if (n != 1) print "3-2의 변경 통제 항목 " n + 0 "개 (기대 1개)" }' "$1"
}

# check_change_control_workflow <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_change_control_workflow() {
  local l n p
  l="$(awk '/^## 작업 진행 중$/ { s = 1; next } s && /^## / { exit } s && /^- \*\*변경 통제\*\*: /' "$1")"
  n="$(printf '%s\n' "$l" | grep -c .)"
  [ "$n" -eq 1 ] || echo "작업 진행 중의 변경 통제 항목 ${n}개 (기대 1개)"
  for p in '구체화(' '확장(' '완화(' '질의 없이 반영' '범위 확장·원장 등재·새 이슈(`--create`)' '재승인 없이 반영하지 않는다' \
           '커밋한 테스트의 기대값을 바꾸거나 단언을 줄이거나 테스트를 지우는 변경도 완화다' 'spec `변경 이력`에 적는다'; do
    printf '%s\n' "$l" | grep -qF -- "$p" || echo "변경 통제 항목에 [$p] 없음"
  done
}

awk '!/^- \*\*변경 통제\*\*:/' "$SKILL" > "$sandbox/cc-no-item.md"
for kv in 구체화:refine 확장:ext 완화:relax; do
  k="${kv%%:*}"; v="${kv#*:}"
  awk -v k="$k" '$0 ~ "^  - \\*\\*" k "\\*\\*: " { next } { print }' "$SKILL" > "$sandbox/cc-no-$v.md"
  awk -v k="$k" '{ print } $0 ~ "^  - \\*\\*" k "\\*\\*: " { print }' "$SKILL" > "$sandbox/cc-dup-$v.md"
done
drop_literal "$SKILL" '판정 기준만 명확히' > "$sandbox/cc-no-refine-def.md"
drop_literal "$SKILL" '질의 없이 반영' > "$sandbox/cc-no-refine-act.md"
drop_literal "$SKILL" '범위 확장' > "$sandbox/cc-no-ext-scope.md"
drop_literal "$SKILL" '원장 등재' > "$sandbox/cc-no-ext-ledger.md"
drop_literal "$SKILL" '새 이슈(`--create`)' > "$sandbox/cc-no-ext-create.md"
drop_literal "$SKILL" 'AC를 빼거나 제외로 옮기는' > "$sandbox/cc-no-relax-ac.md"
drop_literal "$SKILL" '재승인 없이 반영하지 않는다' > "$sandbox/cc-no-relax-act.md"
awk '!/^     - \*\*변경 통제\*\*: /' "$SKILL" > "$sandbox/cc-no-3-2-ref.md"
drop_literal "$SKILL" 'AC 문장은 바꾸지 않고 `결정 사항`이나 `테스트 계획`에 적는다' > "$sandbox/cc-no-refine-place.md"
drop_literal "$SKILL" '확장과 같은 파일·명령·승인 규칙으로 이슈 본문도 고친다' > "$sandbox/cc-no-relax-body.md"
drop_literal "$SKILL" '분류 기준선은 이슈 본문의 AC다' > "$sandbox/cc-no-base.md"
# 변경 통제 항목(하위 행 포함)을 `## 작업 진행 중` 밖의 `## 이슈 완료 시` 아래로 옮긴다.
awk '/^- \*\*변경 통제\*\*:/ { hold = 1; buf = $0 "\n"; next }
     hold && /^  - / { buf = buf $0 "\n"; next } hold { hold = 0 }
     { print } /^## 이슈 완료 시$/ { print ""; printf "%s", buf }' "$SKILL" > "$sandbox/cc-moved-out.md"
awk '!index($0, "변경 통제")' "$WORKFLOW_TPL" > "$sandbox/cc-wf-no-item.md"

assert_structure check_change_control_skill    "$SKILL"                          pass "변경 통제: 실제 SKILL.md 통과"
assert_structure check_change_control_skill    "$sandbox/cc-no-item.md"          fail "변경 통제: 변경 통제 항목 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-refine.md"        fail "변경 통제: 구체화 항목 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-ext.md"           fail "변경 통제: 확장 항목 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-relax.md"         fail "변경 통제: 완화 항목 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-dup-refine.md"       fail "변경 통제: 구체화 항목 중복 격추"
assert_structure check_change_control_skill    "$sandbox/cc-dup-ext.md"          fail "변경 통제: 확장 항목 중복 격추"
assert_structure check_change_control_skill    "$sandbox/cc-dup-relax.md"        fail "변경 통제: 완화 항목 중복 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-refine-def.md"    fail "변경 통제: 구체화 정의 문구 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-refine-act.md"    fail "변경 통제: 구체화 처리 문구 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-ext-scope.md"     fail "변경 통제: 확장 선택지 범위 확장 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-ext-ledger.md"    fail "변경 통제: 확장 선택지 원장 등재 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-ext-create.md"    fail "변경 통제: 확장 선택지 새 이슈 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-relax-ac.md"      fail "변경 통제: 완화의 AC 삭제·제외 이동 문구 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-relax-act.md"     fail "변경 통제: 완화 처리 문장 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-refine-place.md"  fail "변경 통제: 구체화를 적는 자리 문구 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-relax-body.md"    fail "변경 통제: 완화의 이슈 본문 갱신 문구 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-base.md"          fail "변경 통제: 분류 기준선 문구 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-no-3-2-ref.md"       fail "변경 통제: 3-2 항목 삭제 격추"
assert_structure check_change_control_skill    "$sandbox/cc-moved-out.md"        fail "변경 통제: 항목의 작업 진행 중 밖 이동 격추"
assert_structure check_change_control_workflow "$WORKFLOW_TPL"                   pass "변경 통제: 실제 workflow 템플릿 통과"
assert_structure check_change_control_workflow "$sandbox/cc-wf-no-item.md"       fail "변경 통제: workflow 템플릿 항목 삭제 격추"
for p in '구체화(' '확장(' '완화(' '질의 없이 반영' '범위 확장·원장 등재·새 이슈(`--create`)' '재승인 없이 반영하지 않는다' \
         '커밋한 테스트의 기대값을 바꾸거나' 'spec `변경 이력`에 적는다'; do
  drop_literal "$WORKFLOW_TPL" "$p" > "$sandbox/cc-wf-drop.md"
  assert_structure check_change_control_workflow "$sandbox/cc-wf-drop.md"        fail "변경 통제: workflow 템플릿 항목의 [$p] 삭제 격추"
done
awk '/^- \*\*변경 통제\*\*: / { buf = $0; next } { print } /^## 이슈 완료 시$/ { print ""; print buf }' "$WORKFLOW_TPL" > "$sandbox/cc-wf-moved.md"
assert_structure check_change_control_workflow "$sandbox/cc-wf-moved.md"         fail "변경 통제: workflow 템플릿 항목의 작업 진행 중 밖 이동 격추"

# --- 본문 갱신 질의 (issue #130) ---------------------------------------------------
#
# 이슈 본문에 없어 spec이 직접 쓴 AC가 있는 이슈가 계획 감사 뒤, Task 0 전에 이슈 본문 갱신 질의를 거친다.
# SKILL.md는 "새 이슈 시작 시" 번호 단계 1~6, 6단계 범위(`6. ` 행부터 다음 들여쓰지 않은 행 전까지)의 조항 문구,
# 6단계 `gh issue view` 명령 행 2개 이상·모두 `--repo '`, 파일 전체 `gh issue edit` 명령 행의 `--repo '`·`--body-file`,
# 5단계 범위(`5. ` 행부터 `6. ` 행 전까지)의 `Task 0` 0건을 판정한다.
# summary 템플릿은 `## 모델 기록`의 첫 `### Task ` 앞, `계획 감사` 줄 뒤에 `이슈 본문 갱신` 줄 1개와 값 3개를 본다.
# 계획 감사 항목은 SKILL.md·workflow 템플릿의 `## 작업 진행 중`에서 `plan-audit-report.md`를 담은 `- ` 행 1개가
# `6단계`와 `` `이슈 본문 갱신` 줄``을 언급하는지 본다. 세션이 바뀐 뒤 6단계를 건너뛰지 않게 하는 안내다.

# check_body_update_step <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_body_update_step() {
  local sec six p n
  sec="$(awk '/^## 새 이슈 시작 시$/ { f = 1; next } f && /^## / { exit } f' "$1")"
  [ "$(printf '%s\n' "$sec" | grep -oE '^[0-9]+\. ' | tr -d '. ' | tr '\n' '|')" = '1|2|3|4|5|6|' ] \
    || echo "새 이슈 시작 시 단계 번호가 1~6 아님"
  six="$(printf '%s\n' "$sec" | awk '/^6\. / { s = 1; print; next } s && /^[^[:space:]]/ { exit } s')"
  for p in '이슈 본문에 없어 spec이 직접 쓴 AC가 있는' '3-2 `AC 옮기기`의 AC 없는 R' 'Task 0 전에' '승인할 때만' "gh issue edit --repo '" \
           "--body-file '.ai/99_workspace/issue-<번호>-body.md'" '`- [ ] AC<n>: `' '행 끝의 `(R<n>)` 표기는 옮기지 않는다' \
           '초안을 쓰기 직전에' '실행 직전에' '기준 본문과 다르면 실행하지 않' '.ai/99_workspace/issue-<번호>-body-base.md' 'cmp -s' \
           '본문 편집이 성공했을 때만' '(exit "$rc")' '같은 번호와 문장' '변경 통제에 따라 spec을 먼저 맞춘다' \
           '`갱신 · <AC 번호>`' '`거절 · <AC 번호>`' 'spec의 AC가 기준이 된다'; do
    printf '%s\n' "$six" | grep -qF -- "$p" || echo "6단계에 [$p] 없음"
  done
  n="$(printf '%s\n' "$six" | grep -cF 'gh issue view ')"
  [ "$n" -ge 2 ] || echo "6단계 본문 조회 명령 ${n}개 (기대 2개 이상)"
  printf '%s\n' "$six" | grep -F 'gh issue view ' | grep -vF -e "--repo '" | sed 's/^/6단계 --repo 없는 조회 명령: /'
  n="$(grep -c 'gh issue edit --' "$1")"
  [ "$n" -ge 1 ] || echo "gh issue edit 명령 행 없음"
  grep -n 'gh issue edit --' "$1" | grep -vF -e "--repo '" | sed 's/^/--repo 없는 gh issue edit 행: /'
  grep -n 'gh issue edit --' "$1" | grep -vF -e '--body-file' | sed 's/^/--body-file 없는 gh issue edit 행: /'
  printf '%s\n' "$sec" | awk '/^5\. / { s = 1 } /^6\. / { s = 0 } s && /Task 0/ { print "5단계에 Task 0 직행: " $0 }'
}

# check_body_update_summary <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_body_update_summary() {
  awk '/^## 모델 기록$/ { s = 1; next } /^### Task / || (s && /^## /) { exit }
       s && /^- \*\*계획 감사\*\*: / { p = NR }
       s && /^- \*\*이슈 본문 갱신\*\*: / { n++; if (!p) b = 1; l = $0 }
       END {
         if (n != 1) print "모델 기록의 이슈 본문 갱신 줄 " n + 0 "개 (기대 1개)"
         if (b) print "이슈 본문 갱신 줄이 계획 감사 줄 앞"
         if (n == 1) {
           if (!index(l, "`갱신 · <AC 번호>`")) print "이슈 본문 갱신 줄에 값 [`갱신 · <AC 번호>`] 안내 없음"
           if (!index(l, "`거절 · <AC 번호>`")) print "이슈 본문 갱신 줄에 값 [`거절 · <AC 번호>`] 안내 없음"
           if (!index(l, "`대상 아님`")) print "이슈 본문 갱신 줄에 값 [`대상 아님`] 안내 없음"
         }
       }' "$1"
}

# check_body_update_audit_item <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_body_update_audit_item() {
  awk '/^## 작업 진행 중$/ { s = 1; next } s && /^## / { s = 0 }
       s && /^- / && /plan-audit-report\.md/ { n++
         if (!index($0, "6단계")) print "계획 감사 항목에 6단계 없음"
         if (!index($0, "`이슈 본문 갱신` 줄")) print "계획 감사 항목에 이슈 본문 갱신 줄 없음" }
       END { if (n != 1) print "작업 진행 중의 계획 감사 항목 " n + 0 "개 (기대 1개)" }' "$1"
}

# 6단계 사본. 문구 삭제는 drop_literal로 파일 전체에서 지운다(6단계 밖에 같은 문구가 남아도 6단계 판정은 실패해야 한다).
awk '/^6\. / { s = 1; next } s && /^[^[:space:]]/ { s = 0 } s { next } 1' "$SKILL" > "$sandbox/bu-no-step6.md"
i=0
for p in '이슈 본문에 없어 spec이 직접 쓴 AC가 있는' '3-2 `AC 옮기기`의 AC 없는 R' 'Task 0 전에' '승인할 때만' "gh issue edit --repo '" \
         "--body-file '.ai/99_workspace/issue-<번호>-body.md'" '`- [ ] AC<n>: `' '행 끝의 `(R<n>)` 표기는 옮기지 않는다' \
         '초안을 쓰기 직전에' '실행 직전에' '기준 본문과 다르면 실행하지 않' '.ai/99_workspace/issue-<번호>-body-base.md' 'cmp -s' \
         '본문 편집이 성공했을 때만' '(exit "$rc")' '같은 번호와 문장' '변경 통제에 따라 spec을 먼저 맞춘다' \
           '`갱신 · <AC 번호>`' '`거절 · <AC 번호>`' 'spec의 AC가 기준이 된다'; do
  i=$((i + 1)); drop_literal "$SKILL" "$p" > "$sandbox/bu-drop-$i.md"
done
# 기존 명령 행은 그대로 두고 `--repo` 없는 명령 행을 6단계 안에 더한다("모두 `--repo`" 판정만 걸리게 한다).
awk '{ print } /gh issue edit --repo / { print "       gh issue edit --body-file '\''.ai/99_workspace/issue-<번호>-body.md'\'' '\''<번호>'\''" }' \
  "$SKILL" > "$sandbox/bu-edit-no-repo.md"
awk '{ print } /^     gh issue view .*body-base\.md/ { print "     gh issue view '\''<번호>'\'' --json body -q .body" }' \
  "$SKILL" > "$sandbox/bu-view-no-repo.md"
awk '!(/gh issue view / && /"\$now"/)' "$SKILL" > "$sandbox/bu-view-one.md"
# 6단계 하위 행을 `6. ` 행 앞(5단계 하위)으로 옮긴다.
awk '/^6\. / { head = $0; m = 1; next }
     m && /^[^[:space:]]/ { printf "%s", buf; print head; print ""; m = 0 }
     m { buf = buf $0 "\n"; next } { print }' "$SKILL" > "$sandbox/bu-moved-step5.md"
awk '/^   - \*\*건너뜀\*\*: / { sub(/6단계로 진행한다/, "Task 0으로 진행한다") } { print }' "$SKILL" > "$sandbox/bu-step5-task0.md"

# summary 템플릿 사본.
awk '!/^- \*\*이슈 본문 갱신\*\*: /' "$SUMMARY_TPL" > "$sandbox/bu-sum-no-line.md"
awk '{ print } /^- \*\*이슈 본문 갱신\*\*: / { print }' "$SUMMARY_TPL" > "$sandbox/bu-sum-dup.md"
BU_LINE="$(grep -E '^- \*\*이슈 본문 갱신\*\*: ' "$SUMMARY_TPL")" \
  awk '/^- \*\*이슈 본문 갱신\*\*: / { next } /^- \*\*계획 감사\*\*: / { print ENVIRON["BU_LINE"] } { print }' \
  "$SUMMARY_TPL" > "$sandbox/bu-sum-before-audit.md"
BU_LINE="$(grep -E '^- \*\*이슈 본문 갱신\*\*: ' "$SUMMARY_TPL")" \
  awk '/^- \*\*이슈 본문 갱신\*\*: / { next } { print } /^### Task / && !d { print ""; print ENVIRON["BU_LINE"]; d = 1 }' \
  "$SUMMARY_TPL" > "$sandbox/bu-sum-in-task.md"
drop_literal "$SUMMARY_TPL" '`갱신 · <AC 번호>`' > "$sandbox/bu-sum-no-update.md"
drop_literal "$SUMMARY_TPL" '`거절 · <AC 번호>`' > "$sandbox/bu-sum-no-reject.md"
drop_literal "$SUMMARY_TPL" '`대상 아님`' > "$sandbox/bu-sum-no-na.md"

# 계획 감사 항목 사본 (SKILL.md·workflow 템플릿 각각).
for fv in "$SKILL:skill" "$WORKFLOW_TPL:wf"; do
  f="${fv%:*}"; v="${fv##*:}"
  awk '/^- / && /plan-audit-report\.md/ { gsub(/6단계/, "") } { print }' "$f" > "$sandbox/bu-$v-no-step6.md"
  awk -v s='`이슈 본문 갱신` 줄' '/^- / && /plan-audit-report\.md/ { while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)) } { print }' \
    "$f" > "$sandbox/bu-$v-no-line.md"
  awk '{ print } /^- / && /plan-audit-report\.md/ { print }' "$f" > "$sandbox/bu-$v-dup.md"
done

assert_structure check_body_update_step       "$SKILL"                            pass "본문 갱신 질의: 실제 SKILL.md 6단계 통과"
assert_structure check_body_update_step       "$sandbox/bu-no-step6.md"           fail "본문 갱신 질의: 6단계 삭제 격추"
i=0
for p in '대상 판정 spec이 직접 쓴 AC' '대상 판정 3-2 참조' 'Task 0 전 시점' '승인할 때만 실행' 'gh issue edit 명령' \
         '갱신 본문 파일' 'AC 행 형식' 'R 표기 미이전' '초안 직전 조회' '실행 직전 재조회' \
         '불일치 시 미실행' '기준 본문 파일' 'cmp -s 비교' '편집 성공 시만 기록' '종료 코드 반환' 'spec과 같은 번호·문장' '본문 AC가 다를 때' \
         '갱신 기록 값' '거절 기록 값' '거절 뒤 기준'; do
  i=$((i + 1))
  assert_structure check_body_update_step     "$sandbox/bu-drop-$i.md"            fail "본문 갱신 질의: 6단계 $p 문구 삭제 격추"
done
assert_structure check_body_update_step       "$sandbox/bu-edit-no-repo.md"       fail "본문 갱신 질의: --repo 없는 gh issue edit 행 격추"
assert_structure check_body_update_step       "$sandbox/bu-view-no-repo.md"       fail "본문 갱신 질의: --repo 없는 gh issue view 행 격추"
assert_structure check_body_update_step       "$sandbox/bu-view-one.md"           fail "본문 갱신 질의: 조회 명령 1개로 줄이기 격추"
assert_structure check_body_update_step       "$sandbox/bu-moved-step5.md"        fail "본문 갱신 질의: 6단계 하위 행의 5단계 이동 격추"
assert_structure check_body_update_step       "$sandbox/bu-step5-task0.md"        fail "본문 갱신 질의: 5단계 Task 0 직행 복원 격추"
assert_structure check_body_update_summary    "$SUMMARY_TPL"                      pass "본문 갱신 질의: 실제 summary 템플릿 통과"
assert_structure check_body_update_summary    "$sandbox/bu-sum-no-line.md"        fail "본문 갱신 질의: summary 이슈 본문 갱신 줄 삭제 격추"
assert_structure check_body_update_summary    "$sandbox/bu-sum-dup.md"            fail "본문 갱신 질의: summary 이슈 본문 갱신 줄 중복 격추"
assert_structure check_body_update_summary    "$sandbox/bu-sum-before-audit.md"   fail "본문 갱신 질의: summary 줄의 계획 감사 줄 앞 이동 격추"
assert_structure check_body_update_summary    "$sandbox/bu-sum-in-task.md"        fail "본문 갱신 질의: summary 줄의 첫 Task 블록 안 이동 격추"
assert_structure check_body_update_summary    "$sandbox/bu-sum-no-update.md"      fail "본문 갱신 질의: summary 값 갱신 삭제 격추"
assert_structure check_body_update_summary    "$sandbox/bu-sum-no-reject.md"      fail "본문 갱신 질의: summary 값 거절 삭제 격추"
assert_structure check_body_update_summary    "$sandbox/bu-sum-no-na.md"          fail "본문 갱신 질의: summary 값 대상 아님 삭제 격추"
assert_structure check_body_update_audit_item "$SKILL"                            pass "본문 갱신 질의: 실제 SKILL.md 계획 감사 항목 통과"
assert_structure check_body_update_audit_item "$sandbox/bu-skill-no-step6.md"     fail "본문 갱신 질의: SKILL.md 계획 감사 항목 6단계 삭제 격추"
assert_structure check_body_update_audit_item "$sandbox/bu-skill-no-line.md"      fail "본문 갱신 질의: SKILL.md 계획 감사 항목 이슈 본문 갱신 줄 삭제 격추"
assert_structure check_body_update_audit_item "$sandbox/bu-skill-dup.md"          fail "본문 갱신 질의: SKILL.md 계획 감사 항목 중복 격추"
assert_structure check_body_update_audit_item "$WORKFLOW_TPL"                     pass "본문 갱신 질의: 실제 workflow 템플릿 계획 감사 항목 통과"
assert_structure check_body_update_audit_item "$sandbox/bu-wf-no-step6.md"        fail "본문 갱신 질의: workflow 템플릿 계획 감사 항목 6단계 삭제 격추"
assert_structure check_body_update_audit_item "$sandbox/bu-wf-no-line.md"         fail "본문 갱신 질의: workflow 템플릿 계획 감사 항목 이슈 본문 갱신 줄 삭제 격추"
assert_structure check_body_update_audit_item "$sandbox/bu-wf-dup.md"             fail "본문 갱신 질의: workflow 템플릿 계획 감사 항목 중복 격추"

# --- 요구사항 묶음·하위 목록 (issue #140) -----------------------------------------
#
# 요구사항이 5개 이상이면 포함은 내용별, 제외는 사유별로 묶는 규칙과, R을 하위 목록 없는 한 문장으로 쓰고
# 세부를 `## 결정 사항`에 적는 규칙(issue #145)이 spec 템플릿 요구사항 안내에서 사라지지 않았는지 판정한다.
# 조항은 행 단위로 본다. 행은 `- <라벨>: `로 시작하는 줄과 두 칸 들여쓴 이어지는 줄이다.
# 같은 문구가 다른 행이나 다른 섹션에 있으면 세지 않는다. `5개 미만이면 묶지 않는다`는 포함 묶음·제외 묶음 두 행에 있다.

# group_req_section <파일> → spec 요구사항 섹션 (헤더 행 다음부터 다음 `## ` 앞까지)
group_req_section() { awk '/^## 요구사항 \(Requirements\)$/ { s = 1; next } /^## / { s = 0 } s' "$1"; }

# group_row <라벨> → 표준 입력에서 `- <라벨>: `로 시작하는 행과 두 칸 들여쓴 이어지는 줄
group_row() { awk -v l="- $1: " 'index($0, l) == 1 { s = 1; print; next } s && /^  / { print; next } { s = 0 }'; }

# group_need <섹션 내용> <라벨> <문구> → 그 행에 문구가 없으면 위반 1줄
group_need() { printf '%s\n' "$1" | group_row "$2" | grep -qF -- "$3" || echo "[$2] 행에 [$3] 없음"; }

# check_group_spec_tpl <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_group_spec_tpl() {
  local sec p
  sec="$(group_req_section "$1")"
  for p in '포함 묶음' '제외 묶음'; do
    [ "$(printf '%s\n' "$sec" | grep -c "^- $p: ")" -eq 1 ] || echo "요구사항 섹션의 [$p] 행이 1개가 아님"
  done
  for p in 'R은 한 문장으로 쓰고 하위 목록을 두지 않는다' '문장 그대로 옮기고' '세부는 `## 결정 사항`에 적는다'; do
    group_need "$sec" '포함' "$p"
  done
  for p in '포함 항목이 5개 이상이면' '`#### <묶음 이름>`' '5개 미만이면 묶지 않는다' '기능 영역을 가리키는 명사구' \
           '다시 매기지 않' '다음 번호를 받아 맞는 묶음' '이슈 본문의 포함이 묶여 있으면' '묶음 이름을 이어 쓴다'; do
    group_need "$sec" '포함 묶음' "$p"
  done
  for p in '제외 항목이 5개 이상이면' '`#### 보류`, `#### 대체`, `#### 불필요` 순서' '5개 미만이면 묶지 않는다' '항목이 없는 사유는 생략'; do
    group_need "$sec" '제외 묶음' "$p"
  done
  group_need "$sec" '근거 표기' '줄 끝에'
  group_need "$sec" '함께 해소 표기' '첫 줄 끝에 `(함께 해소: K-<번호>)`'
  if printf '%s\n' "$sec" | group_row '근거 표기' | grep -qF '하위 목록'; then echo '[근거 표기] 행에 옛 위치(하위 목록)가 남음'; fi
  printf '%s\n' "$sec" | awk '/^### 포함$/ { i = 1; next } /^### / { i = 0 }
    i && /^[ \t]+[-*] / { n++ }
    END { if (n) print "포함 예시의 R 항목 아래에 하위 목록 줄 " n "개 (R은 하위 목록 없는 한 문장)" }'
}

# 반례 fixture 는 실제 템플릿의 awk 변형으로 만든다. 문구 삭제는 요구사항 섹션의 그 행에서만 한다.
# group_drop_in_row <파일> <라벨> <문구> → 그 행(이어지는 줄 포함)에서만 문구를 지운 사본
group_drop_in_row() {
  awk -v l="- $2: " -v s="$3" '
    /^## / { q = ($0 == "## 요구사항 (Requirements)") }
    { if (q && index($0, l) == 1) r = 1; else if (r && !/^  /) r = 0 }
    r { while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)) }
    { print }' "$1"
}

# group_drop_row <파일> <라벨> → 요구사항 섹션의 그 행(이어지는 줄 포함)을 지운 사본
group_drop_row() {
  awk -v l="- $2: " '
    /^## / { q = ($0 == "## 요구사항 (Requirements)") }
    { if (q && index($0, l) == 1) r = 1; else if (r && !/^  /) r = 0 }
    !r' "$1"
}

GS_N=0
# group_spec_drop_case <라벨> <문구> → spec 템플릿의 그 행에서 문구를 지운 사본이 격추되는지 본다
group_spec_drop_case() {
  GS_N=$((GS_N + 1))
  group_drop_in_row "$SPEC_TPL" "$1" "$2" > "$sandbox/gs-drop-$GS_N.md"
  assert_structure check_group_spec_tpl "$sandbox/gs-drop-$GS_N.md" fail "요구사항 묶음: spec 템플릿 [$1] 행 [$2] 삭제 격추"
}

assert_structure check_group_spec_tpl "$SPEC_TPL" pass "요구사항 묶음: spec 템플릿 실제 템플릿 통과"
for p in 'R은 한 문장으로 쓰고 하위 목록을 두지 않는다' '문장 그대로 옮기고' '세부는 `## 결정 사항`에 적는다'; do
  group_spec_drop_case '포함' "$p"
done
for p in '포함 항목이 5개 이상이면' '`#### <묶음 이름>`' '5개 미만이면 묶지 않는다' '기능 영역을 가리키는 명사구' \
         '다시 매기지 않' '다음 번호를 받아 맞는 묶음' '이슈 본문의 포함이 묶여 있으면' '묶음 이름을 이어 쓴다'; do
  group_spec_drop_case '포함 묶음' "$p"
done
for p in '제외 항목이 5개 이상이면' '`#### 보류`, `#### 대체`, `#### 불필요` 순서' '5개 미만이면 묶지 않는다' '항목이 없는 사유는 생략'; do
  group_spec_drop_case '제외 묶음' "$p"
done
group_spec_drop_case '근거 표기' '줄 끝에'
group_spec_drop_case '함께 해소 표기' '첫 줄 끝에'

group_drop_row "$SPEC_TPL" '포함 묶음' > "$sandbox/gs-no-inc-row.md"
group_drop_row "$SPEC_TPL" '제외 묶음' > "$sandbox/gs-no-exc-row.md"
awk -v l="- 포함 묶음: " '
  /^## / { q = ($0 == "## 요구사항 (Requirements)"); d = ($0 == "## 완료의 정의 (Definition of Done)") }
  { if (q && index($0, l) == 1) r = 1; else if (r && !/^  /) r = 0 }
  r { held = held $0 "\n"; next }
  { print }
  d && /^<!--$/ { printf "%s", held; d = 0 }' "$SPEC_TPL" > "$sandbox/gs-inc-row-in-dod.md"
awk '/^## / { q = ($0 == "## 요구사항 (Requirements)") }
     q && /^- 근거 표기: / { $0 = $0 " 하위 목록에 적어도 된다." } { print }' "$SPEC_TPL" > "$sandbox/gs-basis-sublist.md"
awk '{ print } /^- R1: / { print "  - <세부 조건>" }' "$SPEC_TPL" > "$sandbox/gs-sublist-back.md"

assert_structure check_group_spec_tpl "$sandbox/gs-no-inc-row.md"     fail "요구사항 묶음: spec 템플릿 포함 묶음 행 삭제 격추"
assert_structure check_group_spec_tpl "$sandbox/gs-no-exc-row.md"     fail "요구사항 묶음: spec 템플릿 제외 묶음 행 삭제 격추"
assert_structure check_group_spec_tpl "$sandbox/gs-inc-row-in-dod.md" fail "요구사항 묶음: spec 템플릿 포함 묶음 행의 완료의 정의 주석 이동 격추"
assert_structure check_group_spec_tpl "$sandbox/gs-basis-sublist.md"  fail "요구사항 묶음: spec 템플릿 근거 표기 행에 하위 목록 다시 넣기 격추"
assert_structure check_group_spec_tpl "$sandbox/gs-sublist-back.md"   fail "요구사항 묶음: spec 템플릿 포함 예시 하위 목록 줄 다시 넣기 격추"

# 이슈 본문 템플릿의 범위 안내도 같은 5개 기준으로 묶고 포함 항목을 하위 목록 없는 한 문장으로 쓰도록 안내한다(issue #145).
# 범위 섹션(주석 행 포함)만 읽어, 규칙 문장을 다른 섹션으로 옮기면 세지 않는다.
# `5개 미만이면 묶지 않는다`는 포함·제외 두 곳에 있어 횟수로 판정한다.

# group_scope_section <파일> → 이슈 본문 범위 섹션 (헤더 행 다음부터 다음 `## ` 앞까지)
group_scope_section() { awk '/^## 범위$/ { s = 1; next } /^## / { s = 0 } s' "$1"; }

# check_group_body_tpl <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_group_body_tpl() {
  local sec p n
  sec="$(group_scope_section "$1")"
  for p in '포함 항목이 5개 이상이면' '`#### <묶음 이름>`' '제외 항목이 5개 이상이면' \
           '`#### 보류`, `#### 대체`, `#### 불필요` 순서' '항목이 없는 사유는 생략' '포함 항목은 하위 목록 없는 한 문장으로 쓴다'; do
    printf '%s\n' "$sec" | grep -qF -- "$p" || echo "범위 안내에 [$p] 없음"
  done
  n="$(printf '%s\n' "$sec" | grep -oF '5개 미만이면 묶지 않는다' | wc -l | tr -d ' ')"
  [ "$n" -eq 2 ] || echo "범위 안내의 [5개 미만이면 묶지 않는다] ${n}회 (기대 2회: 포함·제외)"
  for p in '관련 항목은 하위 목록으로 묶어도 된다' '세부 조건은 하위 목록에 둔다'; do
    if printf '%s\n' "$sec" | grep -qF -- "$p"; then echo "범위 안내에 옛 문장($p)이 남음"; fi
  done
}

# group_scope_drop <파일> <문구> [1] → 범위 섹션에서 문구를 지운 사본 (셋째 인자가 1이면 처음 1회만 지운다)
group_scope_drop() {
  awk -v s="$2" -v once="${3:-0}" '
    /^## / { q = ($0 == "## 범위") }
    q && !(once && done) {
      while ((i = index($0, s))) {
        $0 = substr($0, 1, i - 1) substr($0, i + length(s))
        if (once) { done = 1; break }
      }
    }
    { print }' "$1"
}

assert_structure check_group_body_tpl "$BODY_TPL" pass "요구사항 묶음: 이슈 본문 템플릿 실제 템플릿 통과"
GB_N=0
for p in '포함 항목이 5개 이상이면' '`#### <묶음 이름>`' '제외 항목이 5개 이상이면' \
         '`#### 보류`, `#### 대체`, `#### 불필요` 순서' '항목이 없는 사유는 생략' '포함 항목은 하위 목록 없는 한 문장으로 쓴다'; do
  GB_N=$((GB_N + 1))
  group_scope_drop "$BODY_TPL" "$p" > "$sandbox/gb-drop-$GB_N.md"
  assert_structure check_group_body_tpl "$sandbox/gb-drop-$GB_N.md" fail "요구사항 묶음: 이슈 본문 템플릿 [$p] 삭제 격추"
done

group_scope_drop "$BODY_TPL" '5개 미만이면 묶지 않는다' 1 > "$sandbox/gb-under5-once.md"
awk '/^## / { q = ($0 == "## 범위") }
     q && /^- 포함: / { $0 = $0 " 관련 항목은 하위 목록으로 묶어도 된다." } { print }' "$BODY_TPL" > "$sandbox/gb-old-sentence.md"
awk '/^## / { q = ($0 == "## 범위") }
     q && /^- 포함: / { $0 = $0 " 항목의 세부 조건은 하위 목록에 둔다." } { print }' "$BODY_TPL" > "$sandbox/gb-old-sublist.md"
GB_RULE="$(grep -F '포함 항목이 5개 이상이면' "$BODY_TPL")" \
  awk 'index($0, "포함 항목이 5개 이상이면") { next }
       /^## / { d = ($0 == "## 완료의 정의") }
       { print }
       d && /^<!--$/ { print ENVIRON["GB_RULE"]; d = 0 }' "$BODY_TPL" > "$sandbox/gb-inc-rule-in-dod.md"

assert_structure check_group_body_tpl "$sandbox/gb-under5-once.md"     fail "요구사항 묶음: 이슈 본문 템플릿 5개 미만 규칙 한 곳만 삭제 격추"
assert_structure check_group_body_tpl "$sandbox/gb-old-sentence.md"    fail "요구사항 묶음: 이슈 본문 템플릿 옛 하위 목록 문장 다시 넣기 격추"
assert_structure check_group_body_tpl "$sandbox/gb-old-sublist.md"     fail "요구사항 묶음: 이슈 본문 템플릿 세부 조건 하위 목록 문장 다시 넣기 격추"
assert_structure check_group_body_tpl "$sandbox/gb-inc-rule-in-dod.md" fail "요구사항 묶음: 이슈 본문 템플릿 포함 묶음 규칙의 완료의 정의 주석 이동 격추"

# SKILL.md 3-1 승인 요청과 `--create` 요약 제시는 목록을 묶음대로 나눠 보여 주고 항목은 한 문장 그대로 보여 준다.
# 3-1은 `3-1. 승인 전` 행부터 `3-2. 승인 후` 행 앞까지, 요약 제시는 `--create` 절의 그 단계(다음 번호 단계 앞까지)만 읽는다.
# 범위가 비면 문구 검사가 공집합 통과가 되므로 범위 실재를 먼저 판정한다.

# group_skill_31 <파일> → "새 이슈 시작 시" 3-1 범위
group_skill_31() { awk '/^   - \*\*3-1\. 승인 전/ { s = 1 } /^   - \*\*3-2\. 승인 후/ { s = 0 } s' "$1"; }

# group_skill_create_summary <파일> → `--create` 절의 요약 제시 단계
group_skill_create_summary() {
  awk '/^### `--create`$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1" \
    | awk '/^  [0-9]+\. \*\*요약 제시\*\*/ { s = 1; print; next } s && /^  [0-9]+\. / { exit } s'
}

# check_group_skill_31 <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_group_skill_31() {
  local sec p
  sec="$(group_skill_31 "$1")"
  if [ -z "$sec" ]; then echo '3-1 범위 없음'; return; fi
  for p in 'spec의 묶음대로 나눠 보여 주고' 'R은 한 문장 그대로 보여 준다' \
           '이슈 본문에 근거가 없는' '목록에서 따로 표시하고, 추가로 확정할지 제외할지 질의한다' \
           '첫 줄 끝에 `(함께 해소: K-<번호>)`'; do
    printf '%s\n' "$sec" | grep -qF -- "$p" || echo "3-1에 [$p] 없음"
  done
}

# check_group_skill_create <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_group_skill_create() {
  local st p
  st="$(group_skill_create_summary "$1")"
  if [ -z "$st" ]; then echo '--create 요약 제시 단계 범위 없음'; return; fi
  for p in '초안의 묶음대로 나눠 보여 주고' '항목은 한 문장 그대로 보여 준다'; do
    printf '%s\n' "$st" | grep -qF -- "$p" || echo "요약 제시 단계에 [$p] 없음"
  done
}

assert_structure check_group_skill_31     "$SKILL" pass "요구사항 묶음: SKILL.md 3-1 실제 SKILL.md 통과"
assert_structure check_group_skill_create "$SKILL" pass "요구사항 묶음: SKILL.md --create 실제 SKILL.md 통과"
GK_N=0
for p in 'spec의 묶음대로 나눠 보여 주고' 'R은 한 문장 그대로 보여 준다' \
         '이슈 본문에 근거가 없는' '목록에서 따로 표시하고, 추가로 확정할지 제외할지 질의한다'; do
  GK_N=$((GK_N + 1))
  drop_literal "$SKILL" "$p" > "$sandbox/gk-31-drop-$GK_N.md"
  assert_structure check_group_skill_31 "$sandbox/gk-31-drop-$GK_N.md" fail "요구사항 묶음: SKILL.md 3-1 [$p] 삭제 격추"
done
for p in '초안의 묶음대로 나눠 보여 주고' '항목은 한 문장 그대로 보여 준다'; do
  GK_N=$((GK_N + 1))
  drop_literal "$SKILL" "$p" > "$sandbox/gk-cr-drop-$GK_N.md"
  assert_structure check_group_skill_create "$sandbox/gk-cr-drop-$GK_N.md" fail "요구사항 묶음: SKILL.md --create [$p] 삭제 격추"
done

awk 'index($0, "spec의 묶음대로 나눠 보여 주고") { held = $0; next } { print }
     /^   - \*\*3-2\. 승인 후/ && held { print held; held = "" }' "$SKILL" > "$sandbox/gk-31-moved-32.md"
awk '{ sub(/R 첫 줄 끝에/, "R 문장 끝에"); print }' "$SKILL" > "$sandbox/gk-31-sentence-end.md"
awk 'index($0, "**목록 제시**") { held = $0; next } { print }
     /^  [0-9]+\. \*\*승인\*\*/ && held { print held; held = "" }' "$SKILL" > "$sandbox/gk-cr-moved-approval.md"
variant_differs "$SKILL" "$sandbox/gk-cr-moved-approval.md" "요구사항 묶음 사전 점검: gk-cr-moved-approval"

assert_structure check_group_skill_31     "$sandbox/gk-31-moved-32.md"        fail "요구사항 묶음: SKILL.md 3-1 새 항목의 3-2 이동 격추"
assert_structure check_group_skill_31     "$sandbox/gk-31-sentence-end.md"    fail "요구사항 묶음: SKILL.md 3-1 함께 해소 표기 위치 R 문장 끝 되돌리기 격추"
assert_structure check_group_skill_create "$sandbox/gk-cr-moved-approval.md"  fail "요구사항 묶음: SKILL.md --create 목록 제시 항목의 승인 단계 이동 격추"

# 포함·제외 표지는 `### 포함`·`### 제외` 제목이라 `#### ` 묶음 제목보다 한 단계 위로 보인다.
# 표지 하나를 굵은 글씨로 되돌린 사본은 spec 구조 검사·이슈 본문 템플릿 검사가 격추한다.
group_label_bold() { awk -v l="### $2" -v b="**$2**" '$0 == l { $0 = b } { print }' "$1"; }  # <파일> <표지 이름>
group_label_bold "$SPEC_TPL" 포함 > "$sandbox/gl-spec-inc-bold.md"
group_label_bold "$SPEC_TPL" 제외 > "$sandbox/gl-spec-exc-bold.md"
group_label_bold "$BODY_TPL" 포함 > "$sandbox/gl-body-inc-bold.md"
group_label_bold "$BODY_TPL" 제외 > "$sandbox/gl-body-exc-bold.md"
awk '/^### 포함$/ { hold = 1 } /^### 제외$/ { hold = 0 } hold { buf = buf $0 "\n"; next }
     { print } /^- <검토했지만 하지 않는 것>/ { print ""; printf "%s", buf }' "$BODY_TPL" > "$sandbox/gl-body-swap.md"

assert_structure check_spec_structure "$sandbox/gl-spec-inc-bold.md" fail "요구사항 표지: spec 템플릿 포함 표지 굵은 글씨 되돌리기 격추"
assert_structure check_spec_structure "$sandbox/gl-spec-exc-bold.md" fail "요구사항 표지: spec 템플릿 제외 표지 굵은 글씨 되돌리기 격추"
assert_structure check_body_template  "$sandbox/gl-body-inc-bold.md" fail "요구사항 표지: 이슈 본문 템플릿 포함 표지 굵은 글씨 되돌리기 격추"
assert_structure check_body_template  "$sandbox/gl-body-exc-bold.md" fail "요구사항 표지: 이슈 본문 템플릿 제외 표지 굵은 글씨 되돌리기 격추"
assert_structure check_body_template  "$sandbox/gl-body-swap.md"     fail "요구사항 표지: 이슈 본문 템플릿 포함·제외 표지 순서 역전 격추"

# --- 한 문장 요구사항과 AC 행 (issue #145) ----------------------------------------
#
# 이슈 본문은 포함과 완료의 정의를 같은 묶음 제목으로 나누고 포함 항목을 하위 목록 없는 한 문장으로 쓰며,
# 등록 때 정한 세부는 `## 정한 것`에 둔다. spec 은 완료의 정의를 묶음 제목 아래 `- [ ] AC<n>: … (R<n>)` 행으로 두고
# 레벨 태그·검증 명령·케이스 목록을 담지 않으며, `## 결정 사항`·`## 변경 이력`을 두고 `## 전제`를 두지 않는다.
# 규칙 문장은 주석 안 안내라 주석 행도 섹션 범위로 세고, 구조(제목·행·표)는 주석 밖에서만 센다.
# 다른 섹션으로 옮긴 규칙 문장과 구조는 세지 않는다.

# check_body_groups <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_body_groups() {
  awk '
    /^## / { sec = substr($0, 4); part = ""; grp = 0
             if (sec == "완료의 정의") dod_at = NR
             if (sec == "정한 것") { dec++; dec_at = NR }
             if (sec == "검토 필요") rev_at = NR }
    sec == "범위" && index($0, "포함 항목은 하위 목록 없는 한 문장으로 쓴다") { one++ }
    sec == "완료의 정의" && index($0, "포함과 같은 묶음 이름의 `### <묶음 이름>` 제목으로 나누고") { grule++ }
    sec == "완료의 정의" && index($0, "포함을 묶지 않았으면 제목 없이 둔다") { nrule++ }
    sec == "정한 것" && index($0, "`- 정한 것: (<묶음>) <내용>`") { drule++ }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "범위" && /^### 포함$/ { part = "inc"; next }
    sec == "범위" && /^### /      { part = "" }
    part == "inc" && /^#### /     { ig = ig substr($0, 6) "|" }
    part == "inc" && /^- /        { items++ }
    part == "inc" && /^[ \t]+[-*] / { subl++ }
    sec == "완료의 정의" && /^### / { dg = dg substr($0, 5) "|"; grp = 1 }
    sec == "완료의 정의" && /^- \[ \] AC[0-9]+: / { if (!grp) loose++ }
    sec == "정한 것" && /^- 정한 것: \(/ { drow++ }
    END {
      if (one != 1)   print "범위 안내의 한 문장 규칙 " one + 0 "개 (기대 1개)"
      if (grule != 1) print "완료의 정의 안내의 묶음 제목 규칙 " grule + 0 "개 (기대 1개)"
      if (nrule != 1) print "완료의 정의 안내의 묶지 않는 이슈 규칙 " nrule + 0 "개 (기대 1개)"
      if (items < 1)  print "포함 예시 항목 없음"
      if (subl)       print "포함 항목 아래 하위 목록 " subl "줄"
      if (ig == "")   print "포함 예시에 묶음 제목 없음"
      if (ig != dg)   print "포함 묶음 [" ig "]과 완료의 정의 묶음 [" dg "]이 다름"
      if (loose)      print "묶음 제목 밖의 AC 행 " loose "개"
      if (dec != 1)   print "정한 것 헤더 " dec + 0 "개 (기대 1개)"
      else if (!(dod_at && dod_at < dec_at && dec_at < rev_at)) print "정한 것 섹션이 완료의 정의와 검토 필요 사이가 아님"
      if (drule != 1) print "정한 것 안내의 행 형식 " drule + 0 "개 (기대 1개)"
      if (drow < 1)   print "정한 것 예시 행 없음"
    }' "$1"
}

awk '/^## / { d = ($0 == "## 완료의 정의") } d && /^### <묶음 이름>$/ { $0 = "### <다른 묶음>" } { print }' \
  "$BODY_TPL" > "$sandbox/bg-dod-renamed.md"
awk '/^## / { d = ($0 == "## 완료의 정의") } d && /^### <묶음 이름>$/ { next } { print }' "$BODY_TPL" > "$sandbox/bg-dod-nogroup.md"
awk '!/^#### <묶음 이름>$/' "$BODY_TPL" > "$sandbox/bg-inc-nogroup.md"
awk '{ print } /^- <이 이슈로 가능해져야 하는 것 한 문장>$/ { print "  - <세부 조건>" }' "$BODY_TPL" > "$sandbox/bg-sublist.md"
drop_literal "$BODY_TPL" '포함 항목은 하위 목록 없는 한 문장으로 쓴다' > "$sandbox/bg-no-one.md"
drop_literal "$BODY_TPL" '포함과 같은 묶음 이름의 `### <묶음 이름>` 제목으로 나누고' > "$sandbox/bg-no-grule.md"
drop_literal "$BODY_TPL" '포함을 묶지 않았으면 제목 없이 둔다' > "$sandbox/bg-no-nrule.md"
awk '!/^## 정한 것$/' "$BODY_TPL" > "$sandbox/bg-no-decided.md"
awk '!/^- 정한 것: \(/' "$BODY_TPL" > "$sandbox/bg-no-drow.md"
# 정한 것 섹션을 검토 필요 뒤(첫 접기 앞)로 옮긴다.
awk '/^## 정한 것$/ { hold = 1 } /^## 검토 필요$/ { hold = 0 } hold { buf = buf $0 "\n"; next }
     /^<details>$/ && buf { printf "%s", buf; buf = "" } { print }' "$BODY_TPL" > "$sandbox/bg-decided-late.md"

assert_structure check_body_groups "$BODY_TPL"                    pass "본문 묶음 대응: 실제 이슈 본문 템플릿 통과"
assert_structure check_body_groups "$sandbox/bg-dod-renamed.md"   fail "본문 묶음 대응: 완료의 정의 묶음 제목 이름 바꿈 격추"
assert_structure check_body_groups "$sandbox/bg-dod-nogroup.md"   fail "본문 묶음 대응: 완료의 정의 묶음 제목 삭제 격추"
assert_structure check_body_groups "$sandbox/bg-inc-nogroup.md"   fail "본문 묶음 대응: 포함 묶음 제목 삭제 격추"
assert_structure check_body_groups "$sandbox/bg-sublist.md"       fail "본문 묶음 대응: 포함 항목 아래 하위 목록 추가 격추"
assert_structure check_body_groups "$sandbox/bg-no-one.md"        fail "본문 묶음 대응: 한 문장 규칙 문구 삭제 격추"
assert_structure check_body_groups "$sandbox/bg-no-grule.md"      fail "본문 묶음 대응: 묶음 제목 규칙 문구 삭제 격추"
assert_structure check_body_groups "$sandbox/bg-no-nrule.md"      fail "본문 묶음 대응: 묶지 않는 이슈 규칙 문구 삭제 격추"
assert_structure check_body_groups "$sandbox/bg-no-decided.md"    fail "본문 묶음 대응: 정한 것 섹션 헤더 삭제 격추"
assert_structure check_body_groups "$sandbox/bg-no-drow.md"       fail "본문 묶음 대응: 정한 것 예시 행 삭제 격추"
assert_structure check_body_groups "$sandbox/bg-decided-late.md"  fail "본문 묶음 대응: 정한 것 섹션의 검토 필요 뒤 이동 격추"

# check_spec_ac_rows <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 완료의 정의 섹션은 주석까지 읽어 레벨 태그를 센다 — 주석의 안내에 태그가 남으면 그 모양대로 쓰게 된다.
check_spec_ac_rows() {
  awk '
    /^## / { sec = $0; part = ""; grp = 0 }
    sec == "## 완료의 정의 (Definition of Done)" && /\[(D|QD|ND)\]/ { tag++ }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "## 요구사항 (Requirements)" && /^### 포함$/ { part = "inc"; next }
    sec == "## 요구사항 (Requirements)" && /^### /      { part = "" }
    part == "inc" && /^#### /       { ig = ig substr($0, 6) "|" }
    part == "inc" && /^- R[0-9]+: / { rs++ }
    part == "inc" && /^[ \t]+[-*] / { subl++ }
    sec == "## 완료의 정의 (Definition of Done)" {
      if (/^### /) { t = substr($0, 5); dg = dg t "|"; grp = 1; if (t ~ /^R[0-9]+: / || t == "공통") oldg++ }
      else if (/^- \[ \] /) {
        rows++
        if ($0 !~ /^- \[ \] AC[0-9]+: .* \(R[0-9]+(, R[0-9]+)*\)$/) bad++
        if (!grp) loose++
      }
      else if (/^[ \t]*```/)          fence++
      else if (/<details>|<summary>/) fold++
      else if (/^>/)                  quote++
      else if (/^[ \t]*[-*] /)        other++
    }
    END {
      if (rs < 1)   print "포함 예시에 R 항목 없음"
      if (subl)     print "요구사항 R 항목 아래 하위 목록 " subl "줄 (R은 하위 목록 없는 한 문장)"
      if (rows < 1) print "완료의 정의에 AC 행 없음"
      if (bad)      print "`- [ ] AC<n>: … (R<n>)` 형식이 아닌 완료의 정의 행 " bad "개"
      if (tag)      print "완료의 정의 섹션에 레벨 태그 " tag "행"
      if (fence)    print "완료의 정의 섹션에 코드 블록 " fence "행 (검증 명령은 적지 않는다)"
      if (fold)     print "완료의 정의 섹션에 접기 " fold "행"
      if (quote)    print "완료의 정의 섹션에 인용 블록 " quote "행 (검증 레벨 안내는 두지 않는다)"
      if (other)    print "완료의 정의 섹션에 AC 행이 아닌 목록 " other "행 (케이스 목록은 적지 않는다)"
      if (oldg)     print "완료의 정의에 옛 그룹 제목(R<n>·공통) " oldg "개"
      if (ig == "") print "포함 예시에 묶음 제목 없음"
      if (ig != dg) print "포함 묶음 [" ig "]과 완료의 정의 묶음 [" dg "]이 다름"
      if (loose)    print "묶음 제목 밖의 AC 행 " loose "개"
    }' "$1"
}

awk '{ sub(/^- \[ \] AC1: /, "- [ ] [D]  AC1: "); print }' "$SPEC_TPL" > "$sandbox/sa-level-tag.md"
awk '/^- \[ \] AC1: / { sub(/ \(R1\)$/, "") } { print }' "$SPEC_TPL" > "$sandbox/sa-no-rmark.md"
awk '{ print } /^- \[ \] AC1: / { print "  <details>"; print "  <summary>검증 명령 — 출력 0건이면 통과</summary>"; print ""
       print "  ```bash"; print "  true"; print "  ```"; print ""; print "  </details>" }' "$SPEC_TPL" > "$sandbox/sa-command-fold.md"
awk '{ print } /^- \[ \] AC1: / { print "  - 케이스: <입력> → <기대 출력>" }' "$SPEC_TPL" > "$sandbox/sa-case-list.md"
awk '/^## / { d = ($0 == "## 완료의 정의 (Definition of Done)") } d && /^### <묶음 이름>$/ { $0 = "### R1: <짧은 이름>" } { print }' \
  "$SPEC_TPL" > "$sandbox/sa-rgroup.md"
awk '/^## / { d = ($0 == "## 완료의 정의 (Definition of Done)") } d && /^### <묶음 이름>$/ { next } { print }' \
  "$SPEC_TPL" > "$sandbox/sa-no-group.md"
awk '{ print } /^- R1: / { print "  - <세부 조건>" }' "$SPEC_TPL" > "$sandbox/sa-sublist.md"
awk '{ print } /^## 완료의 정의 \(Definition of Done\)$/ { print ""; print "> **검증 레벨** — 낮을수록 좋다(자동 검증에 가까움)." }' \
  "$SPEC_TPL" > "$sandbox/sa-level-quote.md"
awk '/^## / { d = ($0 == "## 완료의 정의 (Definition of Done)") }
     d && index($0, "- 테스트 관점: ") == 1 { $0 = $0 " 예: `[D]` 항목은 명령으로 판정한다." } { print }' \
  "$SPEC_TPL" > "$sandbox/sa-tag-in-comment.md"

assert_structure check_spec_ac_rows "$SPEC_TPL"                     pass "spec AC 행: 실제 spec 템플릿 통과"
assert_structure check_spec_ac_rows "$sandbox/sa-level-tag.md"      fail "spec AC 행: AC 행의 레벨 태그 다시 넣기 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-no-rmark.md"       fail "spec AC 행: AC 행 끝의 R 표기 삭제 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-command-fold.md"   fail "spec AC 행: 검증 명령 접기 다시 넣기 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-case-list.md"      fail "spec AC 행: AC 행 아래 케이스 목록 추가 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-rgroup.md"         fail "spec AC 행: 옛 R 그룹 제목 다시 넣기 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-no-group.md"       fail "spec AC 행: 완료의 정의 묶음 제목 삭제 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-sublist.md"        fail "spec AC 행: 요구사항 R 아래 하위 목록 추가 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-level-quote.md"    fail "spec AC 행: 검증 레벨 인용 블록 다시 넣기 격추"
assert_structure check_spec_ac_rows "$sandbox/sa-tag-in-comment.md" fail "spec AC 행: 완료의 정의 주석의 레벨 태그 격추"

# check_spec_decisions <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_spec_decisions() {
  awk '
    /^## / { sec = $0 }
    /^## 전제/ { pre++ }
    /^## 완료의 정의 \(Definition of Done\)$/ { dod_at = NR }
    /^## 결정 사항 \(Decisions\)$/ { dec++; dec_at = NR }
    /^## 변경 이력$/ { his_at = NR }
    /^## 연관 문서$/ { rel_at = NR }
    sec == "## 결정 사항 (Decisions)" {
      if (index($0, "- 적을 것: 경계 규칙·계산식·합의한 값·버린 대안")) keep++
      if (index($0, "- 적지 않을 것: 구현 방법")) drop++
      if (index($0, "plan `## 설계 결정`에 적는다")) plan++
      if (index($0, "`- D<n> <이름>: <내용>`")) fmt++
      if (index($0, "적을 결정이 없으면 이 섹션을 두지 않는다")) none++
    }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "## 결정 사항 (Decisions)" && /^- D[0-9]+ [^:]+: / { rows++ }
    sec == "## 결정 사항 (Decisions)" && index($0, "<summary>버린 대안과 이유</summary>") { fold++ }
    END {
      if (pre) print "전제 섹션 헤더 " pre "개 (결정 사항·설계 결정으로 옮겼다)"
      if (dec != 1) print "결정 사항 헤더 " dec + 0 "개 (기대 1개)"
      else {
        if (!(dod_at && dod_at < dec_at)) print "결정 사항 섹션이 완료의 정의 뒤가 아님"
        if (his_at && his_at < dec_at)    print "결정 사항 섹션이 변경 이력 뒤"
        if (!(rel_at && dec_at < rel_at)) print "결정 사항 섹션이 연관 문서 앞이 아님"
      }
      if (keep != 1) print "결정 사항 안내의 적을 것(경계 규칙·계산식·합의한 값·버린 대안) " keep + 0 "개 (기대 1개)"
      if (drop != 1) print "결정 사항 안내의 적지 않을 것(구현 방법) " drop + 0 "개 (기대 1개)"
      if (plan != 1) print "결정 사항 안내의 plan 설계 결정 담당 " plan + 0 "개 (기대 1개)"
      if (fmt != 1)  print "결정 사항 안내의 행 형식 " fmt + 0 "개 (기대 1개)"
      if (none != 1) print "결정 사항 안내의 섹션을 두지 않는 기준 " none + 0 "개 (기대 1개)"
      if (rows < 1)  print "결정 행(`- D<n> <이름>: `) 예시 없음"
      if (fold != 1) print "버린 대안 접기 " fold + 0 "개 (기대 1개)"
    }' "$1"
}

awk '!/^## 결정 사항 \(Decisions\)$/' "$SPEC_TPL" > "$sandbox/sd-no-section.md"
awk '{ print } END { print ""; print "## 전제 (Assumptions)" }' "$SPEC_TPL" > "$sandbox/sd-assumption-back.md"
awk '!/^- D[0-9]+ /' "$SPEC_TPL" > "$sandbox/sd-no-drow.md"
drop_literal "$SPEC_TPL" '- 적을 것: 경계 규칙·계산식·합의한 값·버린 대안' > "$sandbox/sd-no-keep.md"
drop_literal "$SPEC_TPL" '- 적지 않을 것: 구현 방법' > "$sandbox/sd-no-drop.md"
drop_literal "$SPEC_TPL" 'plan `## 설계 결정`에 적는다' > "$sandbox/sd-no-plan.md"
drop_literal "$SPEC_TPL" '적을 결정이 없으면 이 섹션을 두지 않는다' > "$sandbox/sd-no-none.md"
drop_literal "$SPEC_TPL" '<summary>버린 대안과 이유</summary>' > "$sandbox/sd-no-fold.md"
# 결정 사항 섹션(다음 헤더 앞까지)을 완료의 정의 앞으로 옮긴다.
awk '{ l[NR] = $0 }
     /^## 완료의 정의 \(Definition of Done\)$/ { d = NR } /^## 결정 사항 \(Decisions\)$/ { a = NR } /^## 변경 이력$/ { b = NR }
     END { for (i = 1; i < d; i++) print l[i]; for (i = a; i < b; i++) print l[i]
           for (i = d; i < a; i++) print l[i]; for (i = b; i <= NR; i++) print l[i] }' "$SPEC_TPL" > "$sandbox/sd-before-dod.md"

assert_structure check_spec_decisions "$SPEC_TPL"                      pass "결정 사항 섹션: 실제 spec 템플릿 통과"
assert_structure check_spec_decisions "$sandbox/sd-no-section.md"      fail "결정 사항 섹션: 섹션 헤더 삭제 격추"
assert_structure check_spec_decisions "$sandbox/sd-assumption-back.md" fail "결정 사항 섹션: 전제 섹션 다시 넣기 격추"
assert_structure check_spec_decisions "$sandbox/sd-no-drow.md"         fail "결정 사항 섹션: 결정 행 예시 삭제 격추"
assert_structure check_spec_decisions "$sandbox/sd-no-keep.md"         fail "결정 사항 섹션: 적을 것 문구 삭제 격추"
assert_structure check_spec_decisions "$sandbox/sd-no-drop.md"         fail "결정 사항 섹션: 적지 않을 것 문구 삭제 격추"
assert_structure check_spec_decisions "$sandbox/sd-no-plan.md"         fail "결정 사항 섹션: plan 설계 결정 담당 문구 삭제 격추"
assert_structure check_spec_decisions "$sandbox/sd-no-none.md"         fail "결정 사항 섹션: 섹션을 두지 않는 기준 문구 삭제 격추"
assert_structure check_spec_decisions "$sandbox/sd-no-fold.md"         fail "결정 사항 섹션: 버린 대안 접기 제목 삭제 격추"
assert_structure check_spec_decisions "$sandbox/sd-before-dod.md"      fail "결정 사항 섹션: 섹션의 완료의 정의 앞 이동 격추"

# check_spec_history <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 표는 섹션 안 주석 밖의 `|` 행으로 센다 — 첫 행이 머리, 둘째 행이 4칸 구분선, 셋째 행부터 예시 행이다.
check_spec_history() {
  awk '
    /^## / { sec = $0 }
    /^## 결정 사항 \(Decisions\)$/ { dec_at = NR }
    /^## 변경 이력$/ { his++; his_at = NR }
    /^## 연관 문서$/ { rel_at = NR }
    sec == "## 변경 이력" {
      if (index($0, "문장이 바뀐 회차만 적는다")) only++
      if (index($0, "- 적을 것: 바뀐 번호(R·AC·D), 변경 통제의 분류(구체화·확장·완화)")) keep++
      if (index($0, "- 적지 않을 것: spec 문장이 바뀌지 않은 회차")) drop++
      if (index($0, "적을 회차가 없으면 이 섹션을 두지 않는다")) none++
    }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "## 변경 이력" && /^\|/ {
      tl++
      if (tl == 1 && $0 != "| 시점 | 바뀐 것 | 분류 | 계기 |") print "표 머리가 [| 시점 | 바뀐 것 | 분류 | 계기 |]가 아님: " $0
      if (tl == 2 && $0 !~ /^\|[ :-]+\|[ :-]+\|[ :-]+\|[ :-]+\|$/) print "표 구분선이 4칸이 아님: " $0
    }
    END {
      if (his != 1) print "변경 이력 헤더 " his + 0 "개 (기대 1개)"
      else {
        if (!(dec_at && dec_at < his_at)) print "변경 이력 섹션이 결정 사항 뒤가 아님"
        if (!(rel_at && his_at < rel_at)) print "변경 이력 섹션이 연관 문서 앞이 아님"
      }
      if (tl < 3)    print "변경 이력 표에 머리·구분선·예시 행이 없음 (" tl + 0 "행)"
      if (only != 1) print "변경 이력 안내의 적는 회차 기준 " only + 0 "개 (기대 1개)"
      if (keep != 1) print "변경 이력 안내의 적을 것 " keep + 0 "개 (기대 1개)"
      if (drop != 1) print "변경 이력 안내의 적지 않을 것 " drop + 0 "개 (기대 1개)"
      if (none != 1) print "변경 이력 안내의 섹션을 두지 않는 기준 " none + 0 "개 (기대 1개)"
    }' "$1"
}

awk '!/^## 변경 이력$/' "$SPEC_TPL" > "$sandbox/sh-no-section.md"
awk '$0 == "| 시점 | 바뀐 것 | 분류 | 계기 |" { $0 = "| 시점 | 바뀐 것 | 분류 | 사유 |" } { print }' "$SPEC_TPL" > "$sandbox/sh-head-renamed.md"
awk '$0 == "| 시점 | 바뀐 것 | 분류 | 계기 |" { $0 = "| 시점 | 바뀐 것 | 계기 |" } { print }' "$SPEC_TPL" > "$sandbox/sh-head-dropcol.md"
awk '!/^\| <회차나 날짜> /' "$SPEC_TPL" > "$sandbox/sh-no-row.md"
drop_literal "$SPEC_TPL" '문장이 바뀐 회차만 적는다' > "$sandbox/sh-no-only.md"
drop_literal "$SPEC_TPL" '- 적을 것: 바뀐 번호(R·AC·D), 변경 통제의 분류(구체화·확장·완화)' > "$sandbox/sh-no-keep.md"
drop_literal "$SPEC_TPL" '- 적지 않을 것: spec 문장이 바뀌지 않은 회차' > "$sandbox/sh-no-drop.md"
drop_literal "$SPEC_TPL" '적을 회차가 없으면 이 섹션을 두지 않는다' > "$sandbox/sh-no-none.md"
awk '/^## 변경 이력$/ { next } { print } END { print ""; print "## 변경 이력" }' "$SPEC_TPL" > "$sandbox/sh-after-rel.md"

assert_structure check_spec_history "$SPEC_TPL"                    pass "변경 이력 섹션: 실제 spec 템플릿 통과"
assert_structure check_spec_history "$sandbox/sh-no-section.md"    fail "변경 이력 섹션: 섹션 헤더 삭제 격추"
assert_structure check_spec_history "$sandbox/sh-head-renamed.md"  fail "변경 이력 섹션: 표 머리 칸 이름 바꿈 격추"
assert_structure check_spec_history "$sandbox/sh-head-dropcol.md"  fail "변경 이력 섹션: 표 머리 분류 칸 삭제 격추"
assert_structure check_spec_history "$sandbox/sh-no-row.md"        fail "변경 이력 섹션: 표 예시 행 삭제 격추"
assert_structure check_spec_history "$sandbox/sh-no-only.md"       fail "변경 이력 섹션: 적는 회차 기준 문구 삭제 격추"
assert_structure check_spec_history "$sandbox/sh-no-keep.md"       fail "변경 이력 섹션: 적을 것 문구 삭제 격추"
assert_structure check_spec_history "$sandbox/sh-no-drop.md"       fail "변경 이력 섹션: 적지 않을 것 문구 삭제 격추"
assert_structure check_spec_history "$sandbox/sh-no-none.md"       fail "변경 이력 섹션: 섹션을 두지 않는 기준 문구 삭제 격추"
assert_structure check_spec_history "$sandbox/sh-after-rel.md"     fail "변경 이력 섹션: 섹션의 연관 문서 뒤 이동 격추"

# --- 설계 결정, 테스트 계획, 테스트 먼저 Task, 마무리 (issue #145) ------------------
#
# plan 템플릿은 계획 종료 게이트 뒤에 선택 섹션 `## 설계 결정`과 `## 테스트 계획`을 두고,
# 일반 Task 를 테스트 작성 → 실패 확인 → 구현 → 통과 확인 순서로, Task N 을 마무리로 둔다.
# 규칙 문장은 주석·머리말 안내라 섹션 범위로 세고, 구조(제목·행·표)는 주석 밖에서만 센다.

# check_plan_design <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_plan_design() {
  awk '
    /^## / { sec = $0; task = "" }
    /^### Task / { task = $0 }
    index($0, "전제 (Assumptions)") { pre++ }
    /^## 계획 종료 게이트 \(고정\)$/ { gate_at = NR }
    /^## 설계 결정$/ { des++; des_at = NR }
    /^## 테스트 계획$/ { tp_at = NR }
    sec == "## 계획 종료 게이트 (고정)" && /^- \*\*발견 시 조치\*\*: / {
      g++
      if (!index($0, "spec `## 결정 사항`"))      print "계획 종료 게이트의 발견 시 조치에 spec 결정 사항 없음"
      if (!index($0, "plan `## 설계 결정`"))      print "계획 종료 게이트의 발견 시 조치에 plan 설계 결정 없음"
      if (!index($0, "발견이 없으면 체크만 한다")) print "계획 종료 게이트의 발견 시 조치에 발견 없을 때의 처리 없음"
    }
    task ~ /^### Task 0 \(고정\)/ && index($0, "spec `## 결정 사항`이나 plan `## 설계 결정`") { t0++ }
    sec == "## 설계 결정" {
      if (index($0, "선택 섹션이다"))                                  opt++
      if (/^  - 시스템 구성: /)                                         k1++
      if (/^  - 다른 시스템과의 연결: /)                                k2++
      if (/^  - 애플리케이션 구조 안의 자리: /)                         k3++
      if (/^  - 영향 모듈, 순서의 근거, 관례: /)                        k4++
      if (/^- 적지 않을 것: / && index($0, "spec `## 결정 사항`에 적는다")) drop++
      if (index($0, "바꾸는 모듈이 하나이고 구조나 순서에서 고를 것이 없으면 이 섹션을 두지 않는다")) none++
      if (index($0, "같은 종류의 발견이 두 회차 이어지면 그때 만든다")) later++
    }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "## 설계 결정" && /^- \*\*[^*]+\*\*: / { rows++ }
    END {
      if (pre) print "옛 전제 섹션 참조 " pre "행"
      if (des != 1) print "설계 결정 헤더 " des + 0 "개 (기대 1개)"
      else if (!(gate_at && gate_at < des_at && des_at < tp_at)) print "설계 결정 섹션이 계획 종료 게이트와 테스트 계획 사이가 아님"
      if (g != 1)     print "계획 종료 게이트의 발견 시 조치 행 " g + 0 "개 (기대 1개)"
      if (t0 < 2)     print "Task 0의 작업 내용·완료 기준이 답을 적는 자리를 가리키지 않음 (" t0 + 0 "행)"
      if (opt != 1)   print "설계 결정 안내의 선택 섹션 문구 " opt + 0 "개 (기대 1개)"
      if (k1 != 1 || k2 != 1 || k3 != 1 || k4 != 1) print "설계 결정 안내의 적을 것 네 가지 " k1 + 0 "/" k2 + 0 "/" k3 + 0 "/" k4 + 0 " (기대 각 1개)"
      if (drop != 1)  print "설계 결정 안내의 적지 않을 것 " drop + 0 "개 (기대 1개)"
      if (none != 1)  print "설계 결정 안내의 섹션을 두지 않는 기준 " none + 0 "개 (기대 1개)"
      if (later != 1) print "설계 결정 안내의 뒤에 만드는 기준 " later + 0 "개 (기대 1개)"
      if (rows != 4)  print "설계 결정 예시 행 " rows + 0 "개 (기대 4개)"
    }' "$1"
}

awk '!/^## 설계 결정$/' "$TEMPLATE" > "$sandbox/pd-no-section.md"
drop_literal "$TEMPLATE" '선택 섹션이다' > "$sandbox/pd-no-opt.md"
for k in '시스템 구성' '다른 시스템과의 연결' '애플리케이션 구조 안의 자리' '영향 모듈, 순서의 근거, 관례'; do
  awk -v k="  - ${k}: " 'index($0, k) != 1' "$TEMPLATE" > "$sandbox/pd-no-key.md"
  assert_structure check_plan_design "$sandbox/pd-no-key.md" fail "설계 결정 섹션: 적을 것 안내의 ${k} 삭제 격추"
done
awk '/^## 설계 결정$/ { s = 1 } s && /^- 적지 않을 것: / { s = 0; next } { print }' "$TEMPLATE" > "$sandbox/pd-no-drop.md"
drop_literal "$TEMPLATE" '바꾸는 모듈이 하나이고 구조나 순서에서 고를 것이 없으면 이 섹션을 두지 않는다' > "$sandbox/pd-no-none.md"
drop_literal "$TEMPLATE" '같은 종류의 발견이 두 회차 이어지면 그때 만든다' > "$sandbox/pd-no-later.md"
awk '/^## / { s = ($0 == "## 설계 결정") } s && /^- \*\*시스템 구성\*\*: / { next } { print }' "$TEMPLATE" > "$sandbox/pd-no-row.md"
# 설계 결정 섹션(다음 헤더 앞까지)을 Tasks 뒤(파일 끝)로 옮긴다.
awk '/^## / { s = ($0 == "## 설계 결정") } s { buf = buf $0 "\n"; next } { print } END { print ""; printf "%s", buf }' \
  "$TEMPLATE" > "$sandbox/pd-late.md"
awk '/^- \*\*발견 시 조치\*\*: / { $0 = "- **발견 시 조치**: spec `## 전제 (Assumptions)` 섹션에 적는다." } { print }' \
  "$TEMPLATE" > "$sandbox/pd-gate-old.md"
drop_literal "$TEMPLATE" '발견이 없으면 체크만 한다' > "$sandbox/pd-gate-no-empty.md"
awk '/^### Task 0/ { t = 1 } /^### Task 1/ { t = 0 } t { sub(/ spec `## 결정 사항`이나 plan `## 설계 결정`/, " spec") } { print }' \
  "$TEMPLATE" > "$sandbox/pd-task0.md"

assert_structure check_plan_design "$TEMPLATE"                    pass "설계 결정 섹션: 실제 plan 템플릿 통과"
assert_structure check_plan_design "$sandbox/pd-no-section.md"    fail "설계 결정 섹션: 섹션 헤더 삭제 격추"
assert_structure check_plan_design "$sandbox/pd-no-opt.md"        fail "설계 결정 섹션: 선택 섹션 문구 삭제 격추"
assert_structure check_plan_design "$sandbox/pd-no-drop.md"       fail "설계 결정 섹션: 적지 않을 것 안내 삭제 격추"
assert_structure check_plan_design "$sandbox/pd-no-none.md"       fail "설계 결정 섹션: 섹션을 두지 않는 기준 삭제 격추"
assert_structure check_plan_design "$sandbox/pd-no-later.md"      fail "설계 결정 섹션: 뒤에 만드는 기준 삭제 격추"
assert_structure check_plan_design "$sandbox/pd-no-row.md"        fail "설계 결정 섹션: 예시 행 삭제 격추"
assert_structure check_plan_design "$sandbox/pd-late.md"          fail "설계 결정 섹션: 섹션의 Tasks 뒤 이동 격추"
assert_structure check_plan_design "$sandbox/pd-gate-old.md"      fail "설계 결정 섹션: 계획 종료 게이트의 옛 전제 섹션 되돌리기 격추"
assert_structure check_plan_design "$sandbox/pd-gate-no-empty.md" fail "설계 결정 섹션: 계획 종료 게이트의 발견 없을 때 문구 삭제 격추"
assert_structure check_plan_design "$sandbox/pd-task0.md"         fail "설계 결정 섹션: Task 0의 답을 적는 자리 삭제 격추"

# plan_tables <파일> → 테스트 계획 섹션의 주석 밖 표 행을 `<표>\t<행 번호>\t<행>`으로 낸다 (표: main·manual)
plan_tables() {
  awk '/^## / { s = ($0 == "## 테스트 계획"); k = "main" }
       /<!--/ { c = 1 } c { if (/-->/) c = 0; next }
       s && /^### 테스트로 못 보는 항목$/ { k = "manual"; n = 0 }
       s && /^\|/ { if (k != pk) { n = 0; pk = k } n++; print k "\t" n "\t" $0 }' "$1"
}

# check_test_plan <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 한 행의 칸 수를 함께 센다 — 머리만 보면 예시 행에서 칸이 빠져도 통과한다.
check_test_plan() {
  awk '
    /^## / { sec = $0 }
    /^## 설계 결정$/ { des_at = NR }
    /^## 테스트 계획$/ { tp++; tp_at = NR }
    /^## Tasks$/ { tasks_at = NR }
    sec == "## 테스트 계획" {
      if (/^### /) { if ($0 == "### 테스트로 못 보는 항목") man++; else print "테스트 계획 섹션의 모르는 하위 제목: " $0 }
      if (index($0, "spec의 AC마다 아래 두 표 가운데 한 줄 이상에 적는다")) each++
      if (index($0, "`[D]`·`[QD]` 줄에는 그 줄의 AC를 충족으로 판정한 교차 감사의 회차를 적는다")) c1++
      if (index($0, "`[ND]` 줄에는 사용자가 확인한 날짜를 적는다")) c2++
      if (index($0, "계획을 쓸 때는 비워 둔다")) c3++
      if (index($0, "줄을 더하거나 `확인` 외 칸을 바꾸면 그 줄의 `확인`을 비운다")) c4++
      if (index($0, "완료 확인에서 원장 등재나 새 이슈로 넘긴 AC의 줄에는 `이관 K-<번호>`나 `이관 #<이슈 번호>`를 적는다")) c5++
      if (index($0, "그 AC의 줄이 없으면 못 보는 항목 표에 `[ND]` 줄을 더해 적고")) c6++
      if (index($0, "확인 날짜를 적은 `[ND]` 줄은 `이관 K-<번호> · <날짜>`처럼 날짜를 남긴다")) c7++
      if (index($0, "`이관`으로 시작하는 `확인` 칸은 위 규칙으로 비우거나 바꾸지 않고, 사용자가 이관을 거둘 때만 지운다")) c8++
    }
    END {
      if (tp != 1) print "테스트 계획 헤더 " tp + 0 "개 (기대 1개)"
      else if (!(des_at && des_at < tp_at && tp_at < tasks_at)) print "테스트 계획 섹션이 설계 결정과 Tasks 사이가 아님"
      if (man != 1)  print "테스트로 못 보는 항목 제목 " man + 0 "개 (기대 1개)"
      if (each != 1) print "AC마다 한 줄 이상 적는다는 안내 " each + 0 "개 (기대 1개)"
      if (c1 != 1 || c2 != 1 || c3 != 1 || c4 != 1 || c5 != 1 || c6 != 1 || c7 != 1 || c8 != 1) print "확인 칸 안내 " c1 + 0 "/" c2 + 0 "/" c3 + 0 "/" c4 + 0 "/" c5 + 0 "/" c6 + 0 "/" c7 + 0 "/" c8 + 0 " (기대 각 1개)"
    }' "$1"
  plan_tables "$1" | awk -F'\t' '
    function cells(r) { return gsub(/\|/, "|", r) - 1 }
    { rows[$1]++; want = ($1 == "main") ? 6 : 5
      head = ($1 == "main") ? "| AC | 레벨 | 층 | 테스트 | 단위로 못 보는 이유 | 확인 |" : "| AC | 레벨 | 누가 보나 | 이유 | 확인 |"
      if ($2 == 1 && $3 != head) print $1 " 표 머리가 [" head "]가 아님: " $3
      if (cells($3) != want) print $1 " 표 행의 칸 수가 " want "이 아님: " $3
      if ($2 == 2 && $3 !~ /^[|-]+$/) print $1 " 표 구분선이 아님: " $3
      if ($2 > 2) {
        split($3, v, "|"); for (i in v) gsub(/^ +| +$/, "", v[i])
        if (v[2] !~ /^AC[0-9]+$/) print $1 " 표 예시 행의 AC 칸이 AC<n> 하나가 아님: " $3
        if ($1 == "main" && v[3] != "[D]") print "테스트 표 예시 행의 레벨이 [D]가 아님: " $3
        if ($1 == "manual" && v[3] != "[QD]" && v[3] != "[ND]") print "못 보는 항목 표 예시 행의 레벨이 [QD]·[ND]가 아님: " $3
        if (v[want + 1] != "") print $1 " 표 예시 행의 확인 칸이 비어 있지 않음: " $3
      } }
    END { if (rows["main"] < 3) print "테스트 표에 머리·구분선·예시 행이 없음 (" rows["main"] + 0 "행)"
          if (rows["manual"] < 3) print "못 보는 항목 표에 머리·구분선·예시 행이 없음 (" rows["manual"] + 0 "행)" }'
}

awk '!/^## 테스트 계획$/' "$TEMPLATE" > "$sandbox/tl-no-section.md"
awk '/^## / { s = ($0 == "## 테스트 계획") } s { buf = buf $0 "\n"; next } { print } END { print ""; printf "%s", buf }' \
  "$TEMPLATE" > "$sandbox/tl-late.md"
awk '/^\| AC \| 레벨 \| 층 / { sub(/ 층 \|/, "") } { print }' "$TEMPLATE" > "$sandbox/tl-no-layer-col.md"
awk '/^\| AC \| 레벨 \| 층 / { sub(/ 테스트 \|/, "") } { print }' "$TEMPLATE" > "$sandbox/tl-no-test-col.md"
awk '/^\| AC \| 레벨 \| 층 / { sub(/ 확인 \|$/, "") } { print }' "$TEMPLATE" > "$sandbox/tl-no-check-col.md"
awk '/^\| AC \| 레벨 \| 누가 보나 / { sub(/ 확인 \|$/, "") } { print }' "$TEMPLATE" > "$sandbox/tl-no-check-col2.md"
awk '/^\| AC \| 레벨 \| 누가 보나 / { sub(/ 누가 보나 \|/, "") } { print }' "$TEMPLATE" > "$sandbox/tl-no-who-col.md"
awk '/^\| AC1 \| \[D\] / { sub(/\[D\]/, "[ND]") } { print }' "$TEMPLATE" > "$sandbox/tl-main-nd.md"
awk '/^\| AC[0-9]+ \| \[ND\] / { sub(/\[ND\]/, "[D]") } { print }' "$TEMPLATE" > "$sandbox/tl-manual-d.md"
awk '/^\| AC1 \| \[D\] / { sub(/\| *\|$/, "| 최종 1차 |") } { print }' "$TEMPLATE" > "$sandbox/tl-prefilled.md"
awk '/^\| AC1 \| \[D\] / { sub(/^\| AC1 /, "| AC1, AC2 ") } { print }' "$TEMPLATE" > "$sandbox/tl-multi-ac.md"
awk '!/^### 테스트로 못 보는 항목$/' "$TEMPLATE" > "$sandbox/tl-no-manual.md"
drop_literal "$TEMPLATE" 'spec의 AC마다 아래 두 표 가운데 한 줄 이상에 적는다' > "$sandbox/tl-no-each.md"
drop_literal "$TEMPLATE" '`[D]`·`[QD]` 줄에는 그 줄의 AC를 충족으로 판정한 교차 감사의 회차를 적는다' > "$sandbox/tl-no-c1.md"
drop_literal "$TEMPLATE" '`[ND]` 줄에는 사용자가 확인한 날짜를 적는다' > "$sandbox/tl-no-c2.md"
drop_literal "$TEMPLATE" '계획을 쓸 때는 비워 둔다' > "$sandbox/tl-no-c3.md"
drop_literal "$TEMPLATE" '줄을 더하거나 `확인` 외 칸을 바꾸면 그 줄의 `확인`을 비운다' > "$sandbox/tl-no-c4.md"
drop_literal "$TEMPLATE" '완료 확인에서 원장 등재나 새 이슈로 넘긴 AC의 줄에는 `이관 K-<번호>`나 `이관 #<이슈 번호>`를 적는다' > "$sandbox/tl-no-c5.md"
# 줄이 없는 AC와 확인 날짜가 있는 줄의 이관 표지 (issue #145 최종 감사 5차 F-16).
drop_literal "$TEMPLATE" '그 AC의 줄이 없으면 못 보는 항목 표에 `[ND]` 줄을 더해 적고' > "$sandbox/tl-no-c6.md"
drop_literal "$TEMPLATE" '확인 날짜를 적은 `[ND]` 줄은 `이관 K-<번호> · <날짜>`처럼 날짜를 남긴다' > "$sandbox/tl-no-c7.md"
# 이관 표지는 뒤 회차의 확인 칸 갱신에서 그대로 둔다 (issue #145 최종 감사 6차 F-18).
drop_literal "$TEMPLATE" '`이관`으로 시작하는 `확인` 칸은 위 규칙으로 비우거나 바꾸지 않고, 사용자가 이관을 거둘 때만 지운다' > "$sandbox/tl-no-c8.md"

assert_structure check_test_plan "$TEMPLATE"                     pass "테스트 계획 표: 실제 plan 템플릿 통과"
assert_structure check_test_plan "$sandbox/tl-no-section.md"     fail "테스트 계획 표: 섹션 헤더 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-late.md"           fail "테스트 계획 표: 섹션의 Tasks 뒤 이동 격추"
assert_structure check_test_plan "$sandbox/tl-no-layer-col.md"   fail "테스트 계획 표: 테스트 표의 층 칸 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-test-col.md"    fail "테스트 계획 표: 테스트 표의 테스트 칸 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-check-col.md"   fail "테스트 계획 표: 테스트 표의 확인 칸 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-check-col2.md"  fail "테스트 계획 표: 못 보는 항목 표의 확인 칸 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-who-col.md"     fail "테스트 계획 표: 못 보는 항목 표의 누가 보나 칸 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-main-nd.md"        fail "테스트 계획 표: 테스트 표 행의 레벨 [ND] 격추"
assert_structure check_test_plan "$sandbox/tl-manual-d.md"       fail "테스트 계획 표: 못 보는 항목 행의 레벨 [D] 격추"
assert_structure check_test_plan "$sandbox/tl-prefilled.md"      fail "테스트 계획 표: 예시 행의 확인 칸 미리 채움 격추"
assert_structure check_test_plan "$sandbox/tl-multi-ac.md"       fail "테스트 계획 표: 한 줄에 AC 두 개 격추"
assert_structure check_test_plan "$sandbox/tl-no-manual.md"      fail "테스트 계획 표: 테스트로 못 보는 항목 제목 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-each.md"        fail "테스트 계획 표: AC마다 한 줄 이상 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c1.md"          fail "테스트 계획 표: 확인 칸의 감사 회차 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c2.md"          fail "테스트 계획 표: 확인 칸의 사용자 확인 날짜 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c3.md"          fail "테스트 계획 표: 확인 칸을 비워 두는 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c4.md"          fail "테스트 계획 표: 바뀐 줄의 확인을 비우는 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c5.md"          fail "테스트 계획 표: 넘긴 AC 줄에 이관을 적는 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c6.md"          fail "테스트 계획 표: 줄이 없는 AC에 ND 줄을 더해 이관을 적는 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c7.md"          fail "테스트 계획 표: 이관 표지 뒤에 확인 날짜를 남기는 안내 삭제 격추"
assert_structure check_test_plan "$sandbox/tl-no-c8.md"          fail "테스트 계획 표: 이관 표지를 그대로 두는 안내 삭제 격추"

# check_test_layer <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 예시 행은 단위 층(이유 `-`)과 단위보다 위 층(이유 있음)을 모두 보여 준다.
check_test_layer() {
  awk '
    /^## / { s = ($0 == "## 테스트 계획") }
    s && index($0, "단위 테스트를 먼저 고른다") { unit++ }
    s && index($0, "단위보다 위 층을 쓰면 `단위로 못 보는 이유` 칸에 이유를 적는다") { why++ }
    s && index($0, "테스트 케이스가 아닌 결정적 명령(bash 명령 등)도 테스트 표에 적는다") { cmd++ }
    END { if (unit != 1) print "단위 먼저 안내 " unit + 0 "개 (기대 1개)"
          if (why != 1)  print "위 층의 이유 안내 " why + 0 "개 (기대 1개)"
          if (cmd != 1)  print "결정적 명령 안내 " cmd + 0 "개 (기대 1개)" }' "$1"
  plan_tables "$1" | awk -F'\t' '
    $1 == "main" && $2 == 1 { h = ($3 ~ /\| 단위로 못 보는 이유 \|/) }
    $1 == "main" && $2 > 2 {
      split($3, v, "|"); for (i in v) gsub(/^ +| +$/, "", v[i])
      if (v[4] == "단위") { u++; if (v[6] != "-") print "단위 층 행의 이유 칸이 -가 아님: " $3 }
      else { o++; if (v[6] == "" || v[6] == "-") print "단위보다 위 층 행에 이유 없음: " $3 } }
    END { if (!h) print "테스트 표 머리에 단위로 못 보는 이유 칸 없음"
          if (u < 1) print "단위 층 예시 행 없음"
          if (o < 1) print "단위보다 위 층 예시 행 없음" }'
}

awk '/^\| AC \| 레벨 \| 층 / { sub(/ 단위로 못 보는 이유 \|/, "") } { print }' "$TEMPLATE" > "$sandbox/ty-no-col.md"
drop_literal "$TEMPLATE" '단위 테스트를 먼저 고른다' > "$sandbox/ty-no-unit.md"
drop_literal "$TEMPLATE" '단위보다 위 층을 쓰면 `단위로 못 보는 이유` 칸에 이유를 적는다' > "$sandbox/ty-no-why.md"
drop_literal "$TEMPLATE" '테스트 케이스가 아닌 결정적 명령(bash 명령 등)도 테스트 표에 적는다' > "$sandbox/ty-no-cmd.md"
awk -F'|' '/^\| AC[0-9]+ \| \[D\] \|/ && $4 !~ /^ 단위 $/ { print "|" $2 "|" $3 "|" $4 "|" $5 "| - |" $7 "|"; next } { print }' \
  "$TEMPLATE" > "$sandbox/ty-dash.md"

assert_structure check_test_layer "$TEMPLATE"              pass "테스트 층 이유: 실제 plan 템플릿 통과"
assert_structure check_test_layer "$sandbox/ty-no-col.md"  fail "테스트 층 이유: 단위로 못 보는 이유 칸 삭제 격추"
assert_structure check_test_layer "$sandbox/ty-no-unit.md" fail "테스트 층 이유: 단위 먼저 안내 삭제 격추"
assert_structure check_test_layer "$sandbox/ty-no-why.md"  fail "테스트 층 이유: 위 층의 이유 안내 삭제 격추"
assert_structure check_test_layer "$sandbox/ty-no-cmd.md"  fail "테스트 층 이유: 결정적 명령 안내 삭제 격추"
assert_structure check_test_layer "$sandbox/ty-dash.md"    fail "테스트 층 이유: 위 층 예시 행의 이유 비움 격추"

# check_test_first <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 일반 Task 의 최상위 필드는 목표·대상 요구사항·테스트 먼저·구현 네 개가 이 순서로 전부다.
# `테스트 먼저` 값이 비어 있으면 테스트 이름 목록과 실패 확인 행을, `쓰지 않음(<이유>)`이면 기존 테스트 전체 통과를 요구한다.
check_test_first() {
  awk '
    function flush() {
      if (t == "") return
      if (box != 1)  print "완료 체크박스 " box + 0 "개: " t
      if (seq != "목표|대상 요구사항|테스트 먼저|구현|") print "최상위 필드 구성이 다름 [" seq "]: " t
      if (pas != 1)  print "통과 확인 행 " pas + 0 "개: " t
      if (num < 1)   print "구현 번호 목록 없음: " t
      if (kind == "first") {
        first_n++
        if (names < 1) print "테스트 이름 목록 없음: " t
        if (red != 1)  print "실패 확인 행 " red + 0 "개: " t
        if (!redc)     print "실패 확인 행에 테스트 커밋 없음: " t
        if (!pasc)     print "통과 확인 행에 구현 커밋 없음: " t
      } else if (kind == "skip") {
        skip_n++
        if (red || names) print "테스트를 먼저 쓰지 않는 Task에 실패 확인이나 테스트 목록: " t
        if (!pasall)      print "테스트를 먼저 쓰지 않는 Task의 통과 확인이 기존 테스트 전체가 아님: " t
      } else print "테스트 먼저 값이 빈 값이나 쓰지 않음(<이유>)이 아님: " t
      t = ""
    }
    /^## Tasks$/ { s = 1 }
    /^### Task / { flush(); if ($0 !~ /^### Task (0|N) \(고정\)/) { t = $0; box = num = names = red = pas = 0; redc = pasc = pasall = 0; seq = kind = cur = "" } s = 0 }
    s && /^>/ {
      if (index($0, "테스트 작성 → 실패 확인 → 구현 → 통과 확인")) h1++
      if (index($0, "테스트 커밋과 구현 커밋을 나눕니다")) h2++
      if (index($0, "동작을 바꾸지 않는 Task")) h3++
      if (index($0, "문서만 고치는 Task")) k1++
      if (index($0, "화면 배치")) k2++
      if (index($0, "스파이크")) k3++
      if (index($0, "리팩터링")) k4++
      if (index($0, "구현 → 통과 확인 두 단계")) h4++
      if (index($0, "통과 확인은 기존 테스트 전체 통과")) h5++
      if (index($0, "먼저 쓰지 않는 이유를 한 줄")) h6++
    }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    t != "" && /^- \[ \] 완료$/ { box++ }
    t != "" && /^- \*\*[^*]+\*\*:/ {
      cur = $0; sub(/^- \*\*/, "", cur); sub(/\*\*:.*/, "", cur); seq = seq cur "|"
      if (cur == "테스트 먼저") kind = ($0 ~ /^- \*\*테스트 먼저\*\*:$/) ? "first" : ($0 ~ /^- \*\*테스트 먼저\*\*: 쓰지 않음\(.+\)$/) ? "skip" : "bad"
    }
    t != "" && cur == "테스트 먼저" && /^  - \*\*실패 확인\*\*: / { red++; if (index($0, "테스트 커밋")) redc = 1; next }
    t != "" && cur == "테스트 먼저" && /^  - / { if (!red) names++ }
    t != "" && cur == "구현" && /^  [0-9]+\. / { if (!pas) num++ }
    t != "" && cur == "구현" && /^  - \*\*통과 확인\*\*: / { pas++; if (index($0, "구현 커밋")) pasc = 1; if (index($0, "기존 테스트 전체")) pasall = 1 }
    END {
      flush()
      if (first_n < 1) print "테스트를 먼저 쓰는 Task 예시 없음"
      if (skip_n < 1)  print "테스트를 먼저 쓰지 않는 Task 예시 없음"
      if (h1 != 1) print "머리말의 네 단계 순서 " h1 + 0 "개 (기대 1개)"
      if (h2 != 1) print "머리말의 커밋 분리 " h2 + 0 "개 (기대 1개)"
      if (h3 != 1) print "머리말의 먼저 쓰지 않는 기준 " h3 + 0 "개 (기대 1개)"
      if (!k1 || !k2 || !k3 || !k4) print "머리말의 먼저 쓰지 않는 Task 네 가지 " k1 + 0 "/" k2 + 0 "/" k3 + 0 "/" k4 + 0
      if (h4 != 1) print "머리말의 두 단계 진행 " h4 + 0 "개 (기대 1개)"
      if (h5 != 1) print "머리말의 기존 테스트 전체 통과 " h5 + 0 "개 (기대 1개)"
      if (h6 != 1) print "머리말의 이유 한 줄 " h6 + 0 "개 (기대 1개)"
    }' "$1"
}

awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0} s && /^  - \*\*실패 확인\*\*: / { next } { print }' "$TEMPLATE" > "$sandbox/tf-no-red.md"
awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0} s && /^  - \*\*통과 확인\*\*: / { next } { print }' "$TEMPLATE" > "$sandbox/tf-no-green.md"
awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0} s && /^  - <테스트 파일>/ { next } { print }' "$TEMPLATE" > "$sandbox/tf-no-names.md"
# 테스트 먼저 필드(하위 행 포함)를 구현 뒤로 옮긴다.
awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0}
     s && /^- \*\*테스트 먼저\*\*:/ { h = 1 } s && /^- \*\*구현\*\*:/ { h = 0 }
     h { buf = buf $0 "\n"; next }
     s && buf && /^---$/ { printf "%s", buf; buf = "" } { print }' "$TEMPLATE" > "$sandbox/tf-after-impl.md"
awk '{ sub(/^- \*\*구현\*\*:$/, "- **작업 내용**:"); print }' "$TEMPLATE" > "$sandbox/tf-old-field.md"
awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0} s && /통과 확인/ { gsub(/구현 커밋/, "커밋") } { print }' "$TEMPLATE" > "$sandbox/tf-no-impl-commit.md"
awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0} s && /실패 확인/ { gsub(/테스트 커밋/, "커밋") } { print }' "$TEMPLATE" > "$sandbox/tf-no-test-commit.md"
awk '{ sub(/^- \*\*테스트 먼저\*\*: 쓰지 않음\(.+\)$/, "- **테스트 먼저**: 쓰지 않음"); print }' "$TEMPLATE" > "$sandbox/tf-skip-no-reason.md"
awk '/^### Task 2: /{s=1} /^### Task N/{s=0} s && /통과 확인/ { gsub(/기존 테스트 전체/, "테스트") } { print }' "$TEMPLATE" > "$sandbox/tf-skip-partial.md"
awk '{ print } /^### Task 1: /{s=1} s && /^- \[ \] 완료$/ { print; s=0 }' "$TEMPLATE" > "$sandbox/tf-dup-box.md"

assert_structure check_test_first "$TEMPLATE"                      pass "테스트 먼저 Task: 실제 plan 템플릿 통과"
assert_structure check_test_first "$sandbox/tf-no-red.md"          fail "테스트 먼저 Task: 실패 확인 행 삭제 격추"
assert_structure check_test_first "$sandbox/tf-no-green.md"        fail "테스트 먼저 Task: 확인 행(구현 뒤) 삭제 격추"
assert_structure check_test_first "$sandbox/tf-no-names.md"        fail "테스트 먼저 Task: 테스트 이름 목록 삭제 격추"
assert_structure check_test_first "$sandbox/tf-after-impl.md"      fail "테스트 먼저 Task: 테스트 먼저 필드의 구현 뒤 이동 격추"
assert_structure check_test_first "$sandbox/tf-old-field.md"       fail "테스트 먼저 Task: 옛 작업 내용 필드 되돌리기 격추"
assert_structure check_test_first "$sandbox/tf-no-test-commit.md"  fail "테스트 먼저 Task: 실패 확인 행의 테스트 커밋 삭제 격추"
assert_structure check_test_first "$sandbox/tf-no-impl-commit.md"  fail "테스트 먼저 Task: 구현 커밋 문구 삭제 격추"
assert_structure check_test_first "$sandbox/tf-skip-no-reason.md"  fail "테스트 먼저 Task: 먼저 쓰지 않는 이유 삭제 격추"
assert_structure check_test_first "$sandbox/tf-skip-partial.md"    fail "테스트 먼저 Task: 먼저 쓰지 않는 Task의 전체 테스트 문구 삭제 격추"
assert_structure check_test_first "$sandbox/tf-dup-box.md"         fail "테스트 먼저 Task: 완료 체크박스 중복 격추"
for p in '테스트 작성 → 실패 확인 → 구현 → 통과 확인' '테스트 커밋과 구현 커밋을 나눕니다' '동작을 바꾸지 않는 Task' '문서만 고치는 Task' \
         '화면 배치' '스파이크' '리팩터링' '구현 → 통과 확인 두 단계' '통과 확인은 기존 테스트 전체 통과' '먼저 쓰지 않는 이유를 한 줄'; do
  drop_literal "$TEMPLATE" "$p" > "$sandbox/tf-drop.md"
  # 케이스 설명에 격추 외 판정 낱말이 섞이지 않게 문구의 해당 낱말을 가린다.
  assert_structure check_test_first "$sandbox/tf-drop.md" fail "테스트 먼저 Task: 머리말의 [$(printf '%s' "$p" | sed 's/통과/…/g')] 삭제 격추"
done

# check_finish_task <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# Task N 의 작업은 이름을 열거한 여섯 개가 이 순서로 전부다. 교차 감사 실행 단계(issue-audit 호출)를 두지 않는다.
check_finish_task() {
  awk '
    /^### Task / { on = 0 }
    /^### Task N / { tn++; on = 1; if ($0 != "### Task N (고정): 마무리") print "Task N 헤더가 다름: " $0 }
    !on { next }
    index($0, "완료 확인에서 사용자가 `마무리`로 정한 뒤에만 들어간다") { enter++ }
    index($0, "이 Task에서 구현을 고치면 계획 수립으로 돌아간다") { back++ }
    index($0, "들어가기 직전에 구현 검증의 판별을 다시 해서, 마지막 교차 감사 뒤에 바뀐 것이 있으면 들어가지 않고 계획 수립으로 돌아간다") { gate++ }
    index($0, "`--clear`가 archive 이관 직전에 이 체크박스를 체크하고 PR은 그 뒤에 만든다") { tick++ }
    /issue-audit/ { audit++ }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    /^- \[ \] 완료$/ { box++ }
    /^- \*\*[^*]+\*\*:/ { cur = $0; sub(/^- \*\*/, "", cur); sub(/\*\*:.*/, "", cur); seq = seq cur "|" }
    cur == "작업 내용" && index($0, "repo 전체 테스트와 `테스트 계획`의 `[D]` 줄을 모두 실행해 통과를 확인한다. `확인` 칸에 `이관`을 적은 줄은 실행하지 않는다") { ex1++ }
    cur == "작업 내용" && /^  [0-9]+\. / { v = $0; if (!match(v, /\*\*[^*]+\*\*/)) v = "?"; else v = substr(v, RSTART + 2, RLENGTH - 4); steps = steps v "|" }
    cur == "완료 기준" && /^  - \[D\] /  { d++; if (index($0, "`테스트 계획`의 `[D]` 줄")) reg++
                                            if (index($0, "repo 전체 테스트와 `테스트 계획`의 `[D]` 줄(`확인` 칸에 `이관`을 적은 줄 제외)이 전부 통과")) ex2++
                                            if (index($0, "summary의 Task 헤더 집합이 plan과 일치")) g0++
                                            if (index($0, "블록마다 유효 `결과` 행 정확히 1개")) g1++
                                            if (index($0, "`-`도 아닌 행 정확히 1개")) g2++ }
    cur == "완료 기준" && /^  - \[QD\] / { q++; if (index($0, "서로 다른 벤더")) v1++; if (index($0, "벤더 전부와도 상이")) v2++ }
    cur == "완료 기준" && /^  - \[ND\] / { nd++ }
    END {
      if (tn != 1)  print "Task N 헤더 " tn + 0 "개 (기대 1개)"
      if (box != 1) print "Task N 완료 체크박스 " box + 0 "개 (기대 1개)"
      if (seq != "목표|작업 내용|완료 기준|") print "Task N 최상위 필드 구성이 다름 [" seq "]"
      if (steps != "전체 회귀|색인|충족 AC 체크|repo 고유 마무리|--clear|PR|") print "Task N 작업 구성이 다름 [" steps "]"
      if (audit)      print "Task N에 issue-audit 언급 " audit "행 (교차 감사는 구현 검증 단계에서 받는다)"
      if (enter != 1) print "마무리로 정한 뒤에만 들어간다는 문장 " enter + 0 "개 (기대 1개)"
      if (back != 1)  print "구현을 고치면 돌아간다는 문장 " back + 0 "개 (기대 1개)"
      if (gate != 1)  print "들어가기 직전에 구현 검증의 판별을 다시 한다는 문장 " gate + 0 "개 (기대 1개)"
      if (tick != 1)  print "체크박스를 --clear가 체크한다는 문장 " tick + 0 "개 (기대 1개)"
      if (d != 4 || reg != 1 || g0 != 1 || g1 != 1 || g2 != 1) print "Task N [D] 기준 " d + 0 "개, 회귀 " reg + 0 " 게이트 " g0 + 0 "/" g1 + 0 "/" g2 + 0 " (기대 4개, 각 1)"
      if (q != 2 || v1 != 1 || v2 != 1) print "Task N 벤더 교차 조건 " v1 + 0 "/" v2 + 0 " ([QD] " q + 0 "개, 기대 2개)"
      if (nd) print "Task N에 [ND] 기준 " nd "개 (기대 0개)"
      if (ex1 != 1 || ex2 != 1) print "Task N 전체 회귀의 이관 줄 제외 " ex1 + 0 "/" ex2 + 0 " (작업·완료 기준, 기대 각 1개)"
    }' "$1"
}

awk '{ sub(/^### Task N \(고정\): 마무리$/, "### Task N (고정): 교차모델 issue-audit 검증 (사용자 수동 수행)"); print }' "$TEMPLATE" > "$sandbox/fi-old-header.md"
for st in '전체 회귀' '색인' '충족 AC 체크' 'repo 고유 마무리' '--clear' 'PR'; do
  awk -v st="**${st}**" '/^### Task N/ { s = 1 } s && /^  [0-9]+\. / && index($0, st) { next } { print }' "$TEMPLATE" > "$sandbox/fi-no-step.md"
  assert_structure check_finish_task "$sandbox/fi-no-step.md" fail "마무리 Task: 작업 [${st}] 삭제 격추"
done
awk '/^### Task N/ { s = 1 } { print } s && /^- \*\*작업 내용\*\*:/ { print "  1. **교차 감사**: 다른 벤더 모델로 감사를 받는다."; s = 0 }' "$TEMPLATE" > "$sandbox/fi-audit-step.md"
awk '/^### Task N/ { s = 1 } s && /\*\*전체 회귀\*\*/ { $0 = $0 " `issue-audit`를 실행한다." } { print }' "$TEMPLATE" > "$sandbox/fi-audit-run.md"
# --clear 와 PR 의 순서를 바꾼다.
awk '/^### Task N/ { s = 1 } s && /^  [0-9]+\. \*\*--clear\*\*/ { held = $0; next } { print } held && /^  [0-9]+\. \*\*PR\*\*/ { print held; held = "" }' \
  "$TEMPLATE" > "$sandbox/fi-swap.md"
drop_literal "$TEMPLATE" '완료 확인에서 사용자가 `마무리`로 정한 뒤에만 들어간다' > "$sandbox/fi-no-enter.md"
drop_literal "$TEMPLATE" '이 Task에서 구현을 고치면 계획 수립으로 돌아간다' > "$sandbox/fi-no-back.md"
# 완료 확인 뒤에 생긴 변경을 Task N 진입 직전에 다시 가린다 (issue #145 최종 감사 5차 F-15·F-17).
drop_literal "$TEMPLATE" '들어가기 직전에 구현 검증의 판별을 다시 해서, 마지막 교차 감사 뒤에 바뀐 것이 있으면 들어가지 않고 계획 수립으로 돌아간다' > "$sandbox/fi-no-gate.md"
drop_literal "$TEMPLATE" '`--clear`가 archive 이관 직전에 이 체크박스를 체크하고 PR은 그 뒤에 만든다' > "$sandbox/fi-no-tick.md"
awk '!/^  - \[QD\] 구현에 여러 벤더가/' "$TEMPLATE" > "$sandbox/fi-no-vendor.md"
awk '/^### Task N/ { s = 1 } s && /^- \[ \] 완료$/ { next } { print }' "$TEMPLATE" > "$sandbox/fi-no-box.md"
# 넘긴 AC의 줄만 빼고 나머지 회귀는 그대로 둔다 (issue #145 최종 감사 4차 F-12).
drop_literal "$TEMPLATE" ' `확인` 칸에 `이관`을 적은 줄은 실행하지 않는다.' > "$sandbox/fi-no-ex1.md"
drop_literal "$TEMPLATE" '(`확인` 칸에 `이관`을 적은 줄 제외)' > "$sandbox/fi-no-ex2.md"
awk '/^### Task N/ { s = 1 } s { sub(/repo 전체 테스트와 `테스트 계획`의/, "`테스트 계획`의") } { print }' "$TEMPLATE" > "$sandbox/fi-no-repo.md"

assert_structure check_finish_task "$TEMPLATE"                    pass "마무리 Task: 실제 plan 템플릿 통과"
assert_structure check_finish_task "$sandbox/fi-old-header.md"    fail "마무리 Task: 옛 교차모델 감사 헤더 되돌리기 격추"
assert_structure check_finish_task "$sandbox/fi-audit-step.md"    fail "마무리 Task: 교차 감사 작업 추가 격추"
assert_structure check_finish_task "$sandbox/fi-audit-run.md"     fail "마무리 Task: 감사 실행 문구 추가 격추"
assert_structure check_finish_task "$sandbox/fi-swap.md"          fail "마무리 Task: --clear와 PR 순서 역전 격추"
assert_structure check_finish_task "$sandbox/fi-no-enter.md"      fail "마무리 Task: 들어가는 조건 문장 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-back.md"       fail "마무리 Task: 돌아가는 조건 문장 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-gate.md"       fail "마무리 Task: 들어가기 직전 판별 문장 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-tick.md"       fail "마무리 Task: 체크박스 기록 문장 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-vendor.md"     fail "마무리 Task: 벤더 교차 조건 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-box.md"        fail "마무리 Task: 완료 체크박스 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-ex1.md"        fail "마무리 Task: 전체 회귀 작업에서 이관 줄 제외 문장 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-ex2.md"        fail "마무리 Task: 회귀 완료 기준에서 이관 줄 제외 삭제 격추"
assert_structure check_finish_task "$sandbox/fi-no-repo.md"       fail "마무리 Task: 이관이 있을 때 repo 전체 테스트까지 빼기 격추"

# --- 루프 기록, 종류별 발견, 새 구조 fixture (issue #145) ---------------------------
#
# summary 템플릿은 `## 모델 기록` 뒤, `## Task별 수행 결과` 앞에 `## 루프 기록`과 `## 종류별 발견`을 두고,
# 일반 Task 블록에 `테스트`·`대응 발견` 필드를 둔다. plan 템플릿의 Task 는 회차 묶음 없이 이어진다.

# check_loop_table <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_loop_table() {
  awk '
    /^## / { sec = $0 }
    /^## 모델 기록$/ { model_at = NR }
    /^## 루프 기록$/ { loop++; loop_at = NR }
    /^## Task별 수행 결과$/ { task_at = NR }
    sec == "## 루프 기록" {
      if (index($0, "회차마다 한 줄을 적고 회차 1부터 적는다")) g1++
      if (index($0, "그 회차에 받지 않은 검증의 커밋 칸은 `-`로 둔다")) g2++
      if (index($0, "값이 있는 가장 최근 행")) g3++
      if (index($0, "감사 종류와 리포트 머리말의 감사 회차(`계획 2차`, `최종 1차`)")) g4++
      if (index($0, "1단계 상태·2단계 상태·종합 판정·테스트 계획 줄 수")) g5++
      if (index($0, "파일 이름은 적지 않는다")) g6++
      if (/^- 다시 시작한 단계: / && index($0, "`계획 검증`이나 `구현`")) g7++
      if (/^- 결정: / && index($0, "`마무리`나 `다음 회차`")) g8++
      if (index($0, "`(미커밋 포함)`이 있으면 diff로 가리지 않고 바뀐 것으로 본다")) g9++
    }
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "## 루프 기록" && /^\|/ {
      tl++; r = $0; n = gsub(/\|/, "|", r) - 1
      if (tl == 1 && $0 != "| 회차 | 바뀐 것 | 다시 시작한 단계 | 계획 검증 커밋 | 구현 검증 커밋 | 검증 결과 | 결정 |") print "루프 기록 표 머리가 다름: " $0
      if (n != 7) print "루프 기록 표 행의 칸 수가 7이 아님: " $0
      if (tl == 2 && $0 !~ /^[|-]+$/) print "루프 기록 표 구분선이 아님: " $0
    }
    END {
      if (loop != 1) print "루프 기록 헤더 " loop + 0 "개 (기대 1개)"
      else if (!(model_at && model_at < loop_at && loop_at < task_at)) print "루프 기록 섹션이 모델 기록과 Task별 수행 결과 사이가 아님"
      if (tl < 3) print "루프 기록 표에 머리·구분선·예시 행이 없음 (" tl + 0 "행)"
      if (g1 != 1 || g2 != 1 || g3 != 1 || g4 != 1 || g5 != 1 || g6 != 1 || g7 != 1 || g8 != 1 || g9 != 1)
        print "루프 기록 안내 " g1 + 0 g2 + 0 g3 + 0 g4 + 0 g5 + 0 g6 + 0 g7 + 0 g8 + 0 g9 + 0 " (기대 111111111)"
    }' "$1"
}

# check_plan_heads <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# Tasks 뒤의 제목은 Task 헤더가 전부다 — 회차 묶음 제목은 `## `·`### `·`#### ` 어느 수준으로 넣어도 위반이다.
check_plan_heads() {
  awk '
    /^```|^    ```/ { f = !f }
    f { next }
    /^## Tasks$/ { s = 1; next }
    s && /^##+ / {
      if ($0 ~ /^### Task [0-9]+: / || $0 == "### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)" || $0 == "### Task N (고정): 마무리") n++
      else print "Task 헤더가 아닌 제목: " $0
    }
    END { if (n < 4) print "Task 헤더 " n + 0 "개 (기대 4개 이상)" }' "$1"
}

LT='/^## / { s = ($0 == "## 루프 기록") }'
awk '!/^## 루프 기록$/' "$SUMMARY_TPL" > "$sandbox/lt-no-section.md"
awk "$LT"' s { buf = buf $0 "\n"; next } { print } END { print ""; printf "%s", buf }' "$SUMMARY_TPL" > "$sandbox/lt-late.md"
awk "$LT"' s && /^\| 회차 / { sub(/ 계획 검증 커밋 \| 구현 검증 커밋 \|/, " 검증한 커밋 |") } { print }' "$SUMMARY_TPL" > "$sandbox/lt-one-commit.md"
awk "$LT"' s && /^\| 회차 / { sub(/ 결정 \|$/, "") } { print }' "$SUMMARY_TPL" > "$sandbox/lt-no-decision.md"
awk "$LT"' s && /^\| 1 / { next } { print }' "$SUMMARY_TPL" > "$sandbox/lt-no-row.md"
awk "$LT"' s && /^\| 1 / { sub(/ [^|]*\|$/, "") } { print }' "$SUMMARY_TPL" > "$sandbox/lt-row-cells.md"
assert_structure check_loop_table "$SUMMARY_TPL"                 pass "루프 기록 표: 실제 summary 템플릿 통과"
assert_structure check_loop_table "$sandbox/lt-no-section.md"    fail "루프 기록 표: 섹션 헤더 삭제 격추"
assert_structure check_loop_table "$sandbox/lt-late.md"          fail "루프 기록 표: 섹션의 Task별 수행 결과 뒤 이동 격추"
assert_structure check_loop_table "$sandbox/lt-one-commit.md"    fail "루프 기록 표: 검증 커밋 칸 합침 격추"
assert_structure check_loop_table "$sandbox/lt-no-decision.md"   fail "루프 기록 표: 결정 칸 삭제 격추"
assert_structure check_loop_table "$sandbox/lt-no-row.md"        fail "루프 기록 표: 회차 1 예시 행 삭제 격추"
assert_structure check_loop_table "$sandbox/lt-row-cells.md"     fail "루프 기록 표: 예시 행의 칸 소실 격추"
for p in '회차마다 한 줄을 적고 회차 1부터 적는다' '그 회차에 받지 않은 검증의 커밋 칸은 `-`로 둔다' '값이 있는 가장 최근 행' \
         '감사 종류와 리포트 머리말의 감사 회차(`계획 2차`, `최종 1차`)' '1단계 상태·2단계 상태·종합 판정·테스트 계획 줄 수' \
         '파일 이름은 적지 않는다' '`계획 검증`이나 `구현`' '`마무리`나 `다음 회차`' \
         '`(미커밋 포함)`이 있으면 diff로 가리지 않고 바뀐 것으로 본다'; do
  drop_literal "$SUMMARY_TPL" "$p" > "$sandbox/lt-drop.md"
  assert_structure check_loop_table "$sandbox/lt-drop.md" fail "루프 기록 표: 안내의 [${p}] 삭제 격추"
done
awk '{ if (/^### Task 1: /) { print "## 회차 1"; print "" } print }' "$TEMPLATE" > "$sandbox/ph-h2.md"
awk '{ if (/^### Task 1: /) { print "### 회차 1"; print "" } print }' "$TEMPLATE" > "$sandbox/ph-h3.md"
awk '{ sub(/^### Task 1: /, "### Task 1-1: "); print }' "$TEMPLATE" > "$sandbox/ph-cycle-id.md"
assert_structure check_plan_heads "$TEMPLATE"               pass "루프 기록 표: 실제 plan 템플릿의 Task 헤더 통과"
assert_structure check_plan_heads "$sandbox/ph-h2.md"       fail "루프 기록 표: plan의 회차 묶음 제목(##) 추가 격추"
assert_structure check_plan_heads "$sandbox/ph-h3.md"       fail "루프 기록 표: plan의 회차 묶음 제목(###) 추가 격추"
assert_structure check_plan_heads "$sandbox/ph-cycle-id.md" fail "루프 기록 표: plan의 회차별 Task 번호 격추"

# check_kind_table <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_kind_table() {
  awk '
    function flush() {
      if (t == "") return
      if (gen) { if (ts != 1 || fx != 1) print "일반 Task의 테스트·대응 발견 필드 " ts + 0 "/" fx + 0 " (기대 1/1): " t }
      else if (ts || fx) print "고정 Task에 테스트·대응 발견 필드: " t
    }
    /^## / { sec = $0 }
    /^## 루프 기록$/ { loop_at = NR }
    /^## 종류별 발견$/ { k++; k_at = NR }
    /^## Task별 수행 결과$/ { task_at = NR }
    sec == "## 종류별 발견" {
      if (index($0, "발견이 없으면 이 섹션을 두지 않는다")) g1++
      if (index($0, "한 행에 한 종류의 한 회차를 적는다")) g2++
      if (index($0, "회차 번호가 이어진 두 행")) g3++
    }
    /^### Task / { flush(); t = $0; gen = ($0 ~ /^### Task [0-9]+: /); ts = fx = 0 }
    /<!--/ && !/-->/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "## 종류별 발견" && /^\|/ {
      tl++; r = $0; n = gsub(/\|/, "|", r) - 1
      if (tl == 1 && $0 != "| 종류 | 발견 | 회차 | 고친 Task |") print "종류별 발견 표 머리가 다름: " $0
      if (n != 4) print "종류별 발견 표 행의 칸 수가 4가 아님: " $0
    }
    t != "" && /^- \*\*테스트\*\*:/ { ts++ }
    t != "" && /^- \*\*대응 발견\*\*:/ { fx++ }
    END {
      flush()
      if (k != 1) print "종류별 발견 헤더 " k + 0 "개 (기대 1개)"
      else if (!(loop_at && loop_at < k_at && k_at < task_at)) print "종류별 발견 섹션이 루프 기록과 Task별 수행 결과 사이가 아님"
      if (tl < 3) print "종류별 발견 표에 머리·구분선·예시 행이 없음 (" tl + 0 "행)"
      if (g1 != 1 || g2 != 1 || g3 != 1) print "종류별 발견 안내 " g1 + 0 g2 + 0 g3 + 0 " (기대 111)"
    }' "$1"
}

KT='/^## / { s = ($0 == "## 종류별 발견") }'
awk '!/^## 종류별 발견$/' "$SUMMARY_TPL" > "$sandbox/kt-no-section.md"
awk "$KT"' s && /^\| 종류 / { sub(/ 회차 \|/, "") } { print }' "$SUMMARY_TPL" > "$sandbox/kt-no-round.md"
awk "$KT"' s { buf = buf $0 "\n"; next } { print } END { print ""; printf "%s", buf }' "$SUMMARY_TPL" > "$sandbox/kt-late.md"
awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0} s && /^- \*\*테스트\*\*:/ { next } { print }' "$SUMMARY_TPL" > "$sandbox/kt-no-test.md"
awk '/^### Task 2: /{s=1} /^### Task N/{s=0} s && /^- \*\*대응 발견\*\*:/ { next } { print }' "$SUMMARY_TPL" > "$sandbox/kt-no-fix.md"
awk '/^### Task 1: /{s=1} /^### Task 2: /{s=0} s && /^- \*\*테스트\*\*:/ { next } { print } /^### Task 2: /{d=1} d && /^- \*\*테스트\*\*:/ { print; d=0 }' \
  "$SUMMARY_TPL" > "$sandbox/kt-offset.md"
awk '{ print } /^### Task N/{s=1} s && /^- \*\*결과\*\*:/ { print "- **대응 발견**: -"; s=0 }' "$SUMMARY_TPL" > "$sandbox/kt-taskn.md"
assert_structure check_kind_table "$SUMMARY_TPL"              pass "발견 기록: 실제 summary 템플릿 통과"
assert_structure check_kind_table "$sandbox/kt-no-section.md" fail "발견 기록: 종류별 발견 헤더 삭제 격추"
assert_structure check_kind_table "$sandbox/kt-no-round.md"   fail "발견 기록: 회차 칸 삭제 격추"
assert_structure check_kind_table "$sandbox/kt-late.md"       fail "발견 기록: 섹션의 Task별 수행 결과 뒤 이동 격추"
assert_structure check_kind_table "$sandbox/kt-no-test.md"    fail "발견 기록: 일반 Task의 테스트 필드 삭제 격추"
assert_structure check_kind_table "$sandbox/kt-no-fix.md"     fail "발견 기록: 일반 Task의 대응 발견 필드 삭제 격추"
assert_structure check_kind_table "$sandbox/kt-offset.md"     fail "발견 기록: 블록 간 누락+중복 상쇄 격추"
assert_structure check_kind_table "$sandbox/kt-taskn.md"      fail "발견 기록: Task N의 대응 발견 필드 추가 격추"
for p in '발견이 없으면 이 섹션을 두지 않는다' '한 행에 한 종류의 한 회차를 적는다' '회차 번호가 이어진 두 행'; do
  drop_literal "$SUMMARY_TPL" "$p" > "$sandbox/kt-drop.md"
  assert_structure check_kind_table "$sandbox/kt-drop.md" fail "발견 기록: 안내의 [${p}] 삭제 격추"
done

# 한 회차만 돈 새 구조 예시 산출물. 변경 이력과 종류별 발견이 없다.
n_spec="$sandbox/n-spec.md"; n_plan="$sandbox/n-plan.md"; n_sum="$sandbox/n-summary.md"
cat > "$n_spec" <<'EOF'
# Issue #99 스펙 목록 정렬 옵션

## 목표 (Goal)

목록을 이름이나 날짜로 정렬해 볼 수 있다.

---

## 요구사항 (Requirements)

### 포함

- R1: 목록을 이름이나 날짜로 정렬한다.
- R2: 모르는 정렬 값은 오류로 끝난다.

### 제외

- 여러 열 정렬: 보류(쓰는 사람이 없다)

---

## 완료의 정의 (Definition of Done)

- [ ] AC1: 정렬 값으로 준 열의 순서대로 목록이 나온다. (R1)
- [ ] AC2: 모르는 정렬 값을 주면 종료 코드 2로 끝난다. (R2)

---

## 결정 사항 (Decisions)

- D1 같은 값의 순서: 입력 순서를 유지한다.

---

## 연관 문서

| 문서 | 역할 |
|------|------|
| `.ai/40_domain/specs/list.md` | 목록 명세 |
EOF
cat > "$n_plan" <<'EOF'
# Issue #99 실행계획 목록 정렬 옵션

> 스펙: [issue-0099-spec.md](./issue-0099-spec.md)

---

## 계획 종료 게이트 (고정)

> **점검 질문**: 이 spec/plan만 보고 구현할 수 있는가?

- [x] 점검 완료

---

## 테스트 계획

| AC | 레벨 | 층 | 테스트 | 단위로 못 보는 이유 | 확인 |
|----|------|----|--------|---------------------|------|
| AC1 | [D] | 단위 | sort_test: 이름순, 날짜순 | - | 최종 1차 |
| AC2 | [D] | 통합 | cli_test: 모르는 값 | 종료 코드는 실행해야 보인다 | 최종 1차 |

---

## Tasks

### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)

- [x] 완료
- **목표**: 전제를 확인한다.

---

### Task 1: 정렬 함수

- [x] 완료
- **목표**: 정렬 함수를 만든다.
- **대상 요구사항**: R1
- **테스트 먼저**:
  - sort_test: 이름순, 날짜순
  - **실패 확인**: 러너에서 2건 실패를 보고 테스트 커밋을 만든다.
- **구현**:
  1. 정렬 함수를 더한다.
  - **통과 확인**: 러너 0 실패를 보고 구현 커밋을 만든다.

---

### Task 2: 명령 인자

- [x] 완료
- **목표**: 정렬 인자를 읽는다.
- **대상 요구사항**: R2
- **테스트 먼저**:
  - cli_test: 모르는 값
  - **실패 확인**: 러너에서 1건 실패를 보고 테스트 커밋을 만든다.
- **구현**:
  1. 인자를 더한다.
  - **통과 확인**: 러너 0 실패를 보고 구현 커밋을 만든다.

---

### Task N (고정): 마무리

- [ ] 완료
- **목표**: 문서와 이슈 기록을 정리하고 PR을 만든다.
EOF
cat > "$n_sum" <<'EOF'
# Issue #99 실행요약 목록 정렬 옵션

## 다음 작업

> ▶️ 다음 작업: Task N (마무리)

## 모델 기록

| 구분 | 모델 | effort |
|------|------|--------|
| 계획 모델 | Anthropic, Claude Opus 5 (claude-opus-5) | high |
| 계획 audit 모델 | 생략 | 생략 |
| 구현 모델 | Anthropic, Claude Opus 5 (claude-opus-5) | high |
| 최종 audit 모델 | OpenAI, GPT-6 (gpt-6-astra) | high |

- **계획 감사**: 생략
- **이슈 본문 갱신**: 대상 아님

---

## 루프 기록

| 회차 | 바뀐 것 | 다시 시작한 단계 | 계획 검증 커밋 | 구현 검증 커밋 | 검증 결과 | 결정 |
|------|---------|------------------|----------------|----------------|-----------|------|
| 1 | spec·plan 작성, Task 1~2 | - | - | `abc1234` | 최종 1차: 1단계 충족, 2단계 통과, 종합 적합, 테스트 계획 2/2줄 | 마무리 |

---

## Task별 수행 결과

### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5 (claude-opus-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **수행 내용 요약**: 전제 누락 없음
- **특이 사항**:

---

### Task 1: 정렬 함수

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5 (claude-opus-5)
- **수행 effort**: high
- **audit 발견**: 2건
- **보정 반영**: 1건
- **재시도**: 1회
- **테스트**: `aaa1111`에서 2건 실패
- **대응 발견**: F-9
- **수행 내용 요약**: 정렬 함수를 더했다.
- **특이 사항**:

---

### Task 2: 명령 인자

- **결과**: 완료
- **수행 모델**: Anthropic, Claude Opus 5 (claude-opus-5)
- **수행 effort**: high
- **audit 발견**: 0건
- **보정 반영**: 0건
- **재시도**: 0회
- **테스트**: `bbb2222`에서 1건 실패
- **대응 발견**: -
- **수행 내용 요약**: 인자를 더했다.
- **특이 사항**:

---

### Task N (고정): 마무리

- **결과**: <!-- 완료 / 부분 완료 / 스킵 -->
- **수행 내용 요약**:
- **특이 사항**:
EOF

# 새 구조 fixture: 두 스크립트와 Task N 게이트 명령이 새 구조 문서를 읽는다.
assert_clear pass "새 구조 fixture: check-clear --completion의 plan 통과" --completion "$n_plan"
awk '/^### Task 2: /{s=1} s && /^- \[x\] 완료$/ { print "- [ ] 완료"; s=0; next } { print }' "$n_plan" > "$sandbox/n-plan-open.md"
assert_clear fail "새 구조 fixture: check-clear --completion의 일반 Task 미완료 plan 격추" --completion "$sandbox/n-plan-open.md"
n_out="$("$METRICS" "$n_sum" 2>&1)"
[ "$n_out" = "$(printf 'audit 발견: 2건\n보정 반영: 1건\n재시도: 1회\n보정률: 1/2')" ] \
  && ok "새 구조 fixture: summarize-metrics의 summary 통과 (새 필드는 세지 않음)" \
  || ng "새 구조 fixture: summarize-metrics 출력이 다름 — [$(printf '%s' "$n_out" | tr '\n' ' ')]"
# assert_n_metrics_fail <설명> <사유> <awk 프로그램>
assert_n_metrics_fail() {
  local out rc
  awk "$3" "$n_sum" > "$sandbox/n-sum-case.md"
  out="$("$METRICS" "$sandbox/n-sum-case.md" 2>&1)"; rc=$?
  if [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -qF -- "$2"; then ok "$1"; else ng "$1 (exit $rc, [$out])"; fi
}
assert_n_metrics_fail "새 구조 fixture: summarize-metrics의 재시도 필드 삭제 격추" "'재시도' 필드를" \
  '/^### Task 1: /{s=1} s && /^- \*\*재시도\*\*:/ { s=0; next } { print }'
assert_n_metrics_fail "새 구조 fixture: summarize-metrics의 마무리 블록 지표 격추" 'Task N 블록에' \
  '{ print } END { print "- **audit 발견**: 1건" }'
assert_pair_gate "$GATE0" "$n_plan" "$n_sum" pass "새 구조 fixture: Task 집합 게이트 통과"
assert_gate "$GATE1" "$n_sum" pass "새 구조 fixture: 결과 게이트 통과"
assert_gate "$GATE2" "$n_sum" pass "새 구조 fixture: 수행 모델 게이트 통과"
assert_pair_gate "$GATE0" "$plan_done" "$n_sum" fail "새 구조 fixture: Task 집합이 다른 plan 격추"

# 마무리 완료 검사: `--clear`가 Task N 의 한 단계라 Task N 의 미체크는 미완료로 세지 않는다.
# 격추 케이스는 어느 블록이 걸렸는지까지 본다.
assert_finish_fail() {
  local out rc
  out="$("$CLEAR" --completion "$2" 2>&1)"; rc=$?
  if [ "$rc" -eq 1 ] && [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] && printf '%s\n' "$out" | grep -qF -- "$3"; then ok "$1"; else ng "$1 (exit $rc, [$out])"; fi
}
assert_clear pass "마무리 완료 검사: Task N만 열린 plan 통과" --completion "$n_plan"
awk '/^### Task N/{s=1} s && /^- \[ \] 완료$/ { print "- [x] 완료"; s=0; next } { print }' "$n_plan" > "$sandbox/n-plan-n-done.md"
assert_clear pass "마무리 완료 검사: Task N까지 체크한 plan 통과" --completion "$sandbox/n-plan-n-done.md"
awk '/^### Task 1: /{s=1} s && /^- \[x\] 완료$/ { print "- [ ] 완료"; s=0; next } { print }' "$n_plan" > "$sandbox/n-plan-1-open.md"
awk '/^### Task 0 /{s=1} s && /^- \[x\] 완료$/ { print "- [ ] 완료"; s=0; next } { print }' "$n_plan" > "$sandbox/n-plan-0-open.md"
awk '/^### Task N/{s=1} s && /^- \[ \] 완료$/ { s=0; next } { print }' "$n_plan" > "$sandbox/n-plan-n-nobox.md"
awk '{ print } /^### Task N/{s=1} s && /^- \[ \] 완료$/ { print; s=0 }' "$n_plan" > "$sandbox/n-plan-n-dup.md"
awk '{ sub(/^### Task 2: 명령 인자$/, "### Task Next: 명령 인자"); print }' "$sandbox/n-plan-open.md" > "$sandbox/n-plan-next.md"
assert_finish_fail "마무리 완료 검사: 일반 Task가 열린 plan 격추"             "$sandbox/n-plan-1-open.md" '미완료: Task 1: 정렬 함수'
assert_finish_fail "마무리 완료 검사: Task 0이 열린 plan 격추"                "$sandbox/n-plan-0-open.md" '미완료: Task 0 (고정)'
assert_finish_fail "마무리 완료 검사: Task N 블록에 체크박스가 없는 plan 격추" "$sandbox/n-plan-n-nobox.md" '완료 체크박스가 없습니다'
assert_finish_fail "마무리 완료 검사: Task N 블록에 체크박스가 두 개인 plan 격추" "$sandbox/n-plan-n-dup.md" '완료 체크박스가 2개입니다'
assert_finish_fail "마무리 완료 검사: Task N으로 시작하는 다른 이름의 Task가 열린 plan 격추" "$sandbox/n-plan-next.md" '미완료: Task Next'

# check_one_round <산출물> <템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 표 머리만 있는 표와 내용 없는 섹션을 센다. 섹션 제목과 표 머리가 템플릿에 있는 것인지도 봐
# fixture 가 템플릿과 따로 놀지 않게 한다. 내용은 하위 제목·구분선(---)·주석·빈 줄을 뺀 줄이다.
check_one_round() {
  awk '
    function tflush() { if (tl > 0 && tl < 3) print "행이 없는 표: " th; tl = 0 }
    function hflush(lv) { while (d > 0 && lvl[d] >= lv) { if (!has[d]) print "내용 없는 섹션: " name[d]; d-- } }
    NR == FNR { if (/^## /) oksec[$0] = 1; if (/^\|/ && !pt) okhead[$0] = 1; pt = /^\|/; next }
    /<!--/ && !/-->/ { c = 1 }
    c { if (/-->/) c = 0; next }
    /^#+ / {
      tflush(); l = index($0, " ") - 1
      if (l == 2 && !($0 in oksec)) print "템플릿에 없는 섹션: " $0
      if (l == 2 && ($0 == "## 변경 이력" || $0 == "## 종류별 발견")) print "한 회차 산출물에 없어야 할 섹션: " $0
      if (l > 1) { hflush(l); d++; lvl[d] = l; name[d] = $0; has[d] = 0 }
      next
    }
    /^\|/ { if (tl == 0) { th = $0; if (!($0 in okhead)) print "템플릿에 없는 표 머리: " $0 } tl++ }
    !/^\|/ { tflush() }
    /[^ \t]/ && !/^---$/ { for (i = 1; i <= d; i++) has[i] = 1 }
    END { tflush(); hflush(0) }
  ' "$2" "$1"
}
assert_round() {
  local out
  out="$(check_one_round "$2" "$3")"
  case "$1" in
    pass) if [ -z "$out" ]; then ok "$4 (위반 0건)"; else ng "$4 (기대 0건, 실제 [$out])"; fi ;;
    fail) if printf '%s\n' "$out" | grep -qF -- "$5"; then ok "$4 (위반 검출)"; else ng "$4 (기대 [$5], 실제 [$out])"; fi ;;
  esac
}
awk '{ print } /^\| 1 \| spec·plan/ { print ""; print "## 종류별 발견"; print ""; print "| 종류 | 발견 | 회차 | 고친 Task |"; print "|------|------|------|-----------|" }' \
  "$n_sum" > "$sandbox/or-sum-headonly.md"
awk '/^## 연관 문서$/ { print "## 변경 이력"; print "" } { print }' "$n_spec" > "$sandbox/or-spec-empty.md"
awk '/^## Tasks$/ { print "### 테스트로 못 보는 항목"; print ""; print "| AC | 레벨 | 누가 보나 | 이유 | 확인 |"; print "|----|------|-----------|------|------|"; print "" } { print }' \
  "$n_plan" > "$sandbox/or-plan-headonly.md"
awk '/^## 테스트 계획$/ { print "## 설계 결정"; print ""; print "---"; print "" } { print }' "$n_plan" > "$sandbox/or-plan-empty.md"
assert_round pass "$n_spec" "$SPEC_TPL"    "한 회차 산출물: 새 구조 예시 spec 통과"
assert_round pass "$n_plan" "$TEMPLATE"    "한 회차 산출물: 새 구조 예시 plan 통과"
assert_round pass "$n_sum"  "$SUMMARY_TPL" "한 회차 산출물: 새 구조 예시 summary 통과"
assert_round fail "$sandbox/or-sum-headonly.md"  "$SUMMARY_TPL" "한 회차 산출물: 표 머리만 있는 종류별 발견 격추" '행이 없는 표: | 종류'
assert_round fail "$sandbox/or-spec-empty.md"    "$SPEC_TPL"    "한 회차 산출물: 내용 없는 변경 이력 격추" '내용 없는 섹션: ## 변경 이력'
assert_round fail "$sandbox/or-plan-headonly.md" "$TEMPLATE"    "한 회차 산출물: 표 머리만 있는 못 보는 항목 격추" '행이 없는 표: | AC | 레벨 | 누가'
assert_round fail "$sandbox/or-plan-empty.md"    "$TEMPLATE"    "한 회차 산출물: 내용 없는 설계 결정 격추" '내용 없는 섹션: ## 설계 결정'

# check_finish_block <summary 템플릿> → Task N 블록의 헤더와 `--clear` 기록 안내 (0건이면 통과)
check_finish_block() {
  awk '/^### Task / { s = 0 } /^### Task N/ { s = 1; n++; if ($0 != "### Task N (고정): 마무리") print "Task N 헤더가 다름: " $0 }
       s && index($0, "`--clear`가 `결과`에 `완료`를, `수행 내용 요약`에 `PR 대기(git-pr로 생성)`를 적는다") { g++ }
       s && /^- \*\*/ { f = $0; sub(/^- \*\*/, "", f); sub(/\*\*:.*/, "", f); q = q f "|" }
       END { if (n != 1) print "Task N 블록 " n + 0 "개 (기대 1개)"
             if (g != 1) print "--clear 기록 안내 " g + 0 "개 (기대 1개)"
             if (q != "결과|수행 내용 요약|특이 사항|") print "Task N 필드 구성이 다름 [" q "]" }' "$1"
}
awk '{ sub(/^### Task N \(고정\): 마무리$/, "### Task N (고정): 교차모델 issue-audit 검증 (사용자 수동 수행)"); print }' "$SUMMARY_TPL" > "$sandbox/fb-old.md"
drop_literal "$SUMMARY_TPL" '`PR 대기(git-pr로 생성)`' > "$sandbox/fb-no-pr.md"
assert_structure check_finish_block "$SUMMARY_TPL"          pass "summary 구조: 실제 템플릿 마무리 블록 통과"
assert_structure check_finish_block "$sandbox/fb-old.md"    fail "summary 구조: 옛 교차모델 감사 블록 되돌리기 격추"
assert_structure check_finish_block "$sandbox/fb-no-pr.md"  fail "summary 구조: 마무리 블록의 PR 대기 기록 안내 삭제 격추"

# 두 템플릿의 Task 헤더가 같아야 Task 집합 게이트가 새 이슈에서 통과한다.
diff <(grep -E '^### Task ' "$TEMPLATE") <(grep -E '^### Task ' "$SUMMARY_TPL") >/dev/null \
  && ok "summary 구조: plan 템플릿과 Task 헤더 집합 일치 통과" || ng "summary 구조: plan 템플릿과 Task 헤더 집합이 다름"

# --- 계획 수립과 계획 검증, 테스트 기대값 변경 (issue #145) --------------------------
#
# SKILL.md "새 이슈 시작 시"는 진행 루프의 계획 수립(1~4단계)과 계획 검증(5단계)이고, 변경 통제는
# 커밋한 테스트의 기대값 변경을 완화로 다룬다. 조항은 절·단계·항목 범위로 잘라 판정하므로
# 같은 문구가 다른 단계나 다른 항목에 있으면 세지 않는다.

# start_section <파일> → "새 이슈 시작 시" 절
start_section() { awk '/^## 새 이슈 시작 시$/ { f = 1; next } f && /^## / { exit } f' "$1"; }

# start_step <파일> <번호> → 그 번호 단계 (다음 들여쓰지 않은 행 전까지)
start_step() { start_section "$1" | awk -v n="$2. " 'index($0, n) == 1 { s = 1; print; next } s && /^[^[:space:]]/ { exit } s'; }

# start_32 <파일> → 3-2 범위
start_32() { awk '/^   - \*\*3-2\. 승인 후\*\*/ { s = 1 } s && /^4\. / { exit } s' "$1"; }

# item_block <행 머리> → 표준 입력에서 그 머리로 시작하는 행과 더 깊이 들여쓴 이어지는 줄
item_block() {
  awk -v l="$1" 'BEGIN { match(l, /^ */); d = RLENGTH }
    index($0, l) == 1 { s = 1; print; next }
    s { match($0, /^ */); if ($0 != "" && RLENGTH > d) print; else s = 0 }'
}

# need_all <내용> <자리 이름> <문구…> → 없는 문구를 한 줄씩 출력
need_all() {
  local c="$1" w="$2" p
  shift 2
  for p in "$@"; do printf '%s\n' "$c" | grep -qF -- "$p" || echo "${w}에 [$p] 없음"; done
}

# need_one <내용> <자리 이름> <행 머리> → 그 머리로 시작하는 행이 1개가 아니면 위반 1줄
need_one() {
  local n
  n="$(printf '%s\n' "$1" | awk -v l="$3" 'index($0, l) == 1 { n++ } END { print n + 0 }')"
  [ "$n" -eq 1 ] || echo "${2}의 [$3] 행 ${n}개 (기대 1개)"
}

# check_plan_build <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_plan_build() {
  local sec intro b p
  sec="$(start_section "$1")"
  [ "$(printf '%s\n' "$sec" | grep -oE '^[0-9]+\. ' | tr -d '. ' | tr '\n' '|')" = '1|2|3|4|5|6|' ] \
    || echo '새 이슈 시작 시 단계 번호가 1~6 아님'
  intro="$(printf '%s\n' "$sec" | awk '/^1\. / { exit } { print }')"
  need_all "$intro" '1단계 앞' '`## 진행 루프`의 다섯 단계 가운데 **계획 수립**(1~4단계)과 **계획 검증**(5단계)'
  need_one "$intro" '1단계 앞' '- **첫 회차의 계획 수립**: '
  need_one "$intro" '1단계 앞' '- **뒤 회차의 계획 수립**: '
  need_all "$(printf '%s\n' "$intro" | item_block '- **첫 회차의 계획 수립**: ')" '첫 회차 항목' 'spec·plan이 없으면 1단계부터 차례로 쓴다'
  b="$(printf '%s\n' "$intro" | item_block '- **뒤 회차의 계획 수립**: ')"
  need_all "$b" '뒤 회차 항목' '지난 회차의 결정을 반영해' '1~3단계를 다시 밟지 않는다'
  need_all "$(printf '%s\n' "$b" | item_block '  - **spec**: ')"    '뒤 회차 spec 항목' '요구사항·AC·결정이 바뀔 때만 고친다' '`변경 이력`'
  need_all "$(printf '%s\n' "$b" | item_block '  - **plan**: ')"    '뒤 회차 plan 항목' '발견을 고치는 Task를 Task N 앞에 다음 번호로 더한다'
  need_all "$(printf '%s\n' "$b" | item_block '  - **summary**: ')" '뒤 회차 summary 항목' '더한 Task의 블록'
  need_all "$(group_skill_31 "$1")" '3-1' '이슈 본문의 묶음 제목과 문장을 그대로 옮긴다'
  b="$(start_32 "$1")"
  for p in 'AC 옮기기' '결정 사항' '테스트 계획' '설계 결정' '테스트 층 표'; do need_one "$b" '3-2' "     - **${p}**: "; done
  need_all "$(printf '%s\n' "$b" | item_block '     - **결정 사항**: ')"   '3-2 결정 사항 항목' '이슈 본문의 `정한 것`' '사용자가 답한 `검토 필요`' '적을 결정이 없으면 섹션을 두지 않는다'
  need_all "$(printf '%s\n' "$b" | item_block '     - **테스트 계획**: ')" '3-2 테스트 계획 항목' 'AC마다' '단위 테스트를 먼저 고' '테스트로 못 보는 항목'
  need_all "$(printf '%s\n' "$b" | item_block '     - **설계 결정**: ')"   '3-2 설계 결정 항목' '필요할 때만'
  need_all "$(start_step "$1" 4)" '4단계' 'spec `## 결정 사항`이나 plan `## 설계 결정`' '발견이 없으면 체크만 한다'
  for p in '전제 (Assumptions)' '출처 AC' '출처 표기' '(AC 없음' '`[D]`/`[QD]`/`[ND]`로 정제' '### R<n>'; do
    printf '%s\n' "$sec" | grep -nF -- "$p" | sed "s/^/새 이슈 시작 시에 옛 구조 문구 남음: /" | cut -c1-80
  done
}

# check_plan_verify <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_plan_verify() {
  local st b got
  st="$(start_step "$1" 5)"
  need_all "$(printf '%s\n' "$st" | head -1)" '5단계 첫 행' '이슈에 한 번 묻'
  need_one "$st" '5단계' '   - **다시 받는 조건**: '
  need_one "$st" '5단계' '   - **바뀌었는지의 판별**: '
  b="$(printf '%s\n' "$st" | item_block '   - **다시 받는 조건**: ')"
  need_all "$(printf '%s\n' "$b" | head -1)" '다시 받는 조건' '수행으로 정한 이슈' '지난 계획 검증 뒤에' '하나라도 바뀌면' '조건은 이 셋이 전부다'
  got="$(printf '%s\n' "$b" | awk 'NR > 1 && /^ +- / { l = $0; sub(/^ +- /, "", l); sub(/: .*/, "", l); printf "%s|", l }')"
  [ "$got" = 'AC·요구사항|`설계 결정`|`테스트 계획`|' ] || echo "다시 받는 조건의 변경 목록 [$got]"
  need_all "$(printf '%s\n' "$b" | item_block '     - `테스트 계획`: ')" '테스트 계획 조건' '`확인` 칸만 바뀐 것은 변경으로 보지 않는다'
  need_all "$(printf '%s\n' "$st" | item_block '   - **바뀌었는지의 판별**: ')" '판별 항목' \
    'summary `루프 기록`' '`계획 검증 커밋` 칸에 값이 있는 가장 최근 행의 커밋 뒤 diff' \
    '`(미커밋 포함)`이 있으면 diff로 가리지 않고 바뀐 것으로 본다'
  need_all "$(printf '%s\n' "$st" | item_block '   - **수행**: ')" '수행 항목' '다시 받는 조건에 맞으면 계획 감사를 다시 받'
  need_all "$(printf '%s\n' "$st" | item_block '   - **건너뜀**: ')" '건너뜀 항목' '뒤 회차에서 다시 묻지 않는다'
  need_one "$st" '5단계' '   - **5단계 뒤의 변경**: '
  need_all "$(printf '%s\n' "$st" | item_block '   - **5단계 뒤의 변경**: ')" '5단계 뒤의 변경 항목' \
    '6단계나 구현 시작 게이트에서 다시 받는 조건에 맞는 변경이 생기면' '일반 Task를 시작하기 전에 계획 감사를 다시 받는다' \
    '건너뛰기로 정한 이슈와 조건에 맞지 않는 변경은 그대로 진행한다'
  need_all "$(start_step "$1" 6 | item_block '   - **기록**: ')" '6단계 기록 항목' '5단계의 `5단계 뒤의 변경`을 확인한 뒤 Task 0으로 진행한다'
  need_all "$(awk '/^## 작업 진행 중$/ { w = 1; next } w && /^## / { exit } w' "$1" | item_block '- 구현 착수 전 **Task 0')" 'Task 0 항목' '"새 이슈 시작 시" 5단계의 `5단계 뒤의 변경`을 확인한 뒤 구현을 시작한다'
}

# check_plan_skip <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_plan_skip() {
  local st
  st="$(start_step "$1" 5)"
  need_one "$st" '5단계' '   - **다시 받지 않는 변경**: '
  need_all "$(printf '%s\n' "$st" | item_block '   - **다시 받지 않는 변경**: ')" '다시 받지 않는 변경 항목' \
    '기존 AC 안에서 발견을 고치는 Task를 더한 것만으로는 다시 받지 않는다'
  printf '%s\n' "$st" | item_block '   - **다시 받는 조건**: ' | grep -F '발견을 고치는 Task' | sed 's/^/다시 받는 조건에 Task 추가가 있음: /'
}

# control_block <파일> → `## 작업 진행 중`의 변경 통제 항목
control_block() { awk '/^## 작업 진행 중$/ { w = 1; next } w && /^## / { exit } w' "$1" | item_block '- **변경 통제**: '; }

# check_expect_relax <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_expect_relax() {
  local b k
  b="$(control_block "$1")"
  if [ -z "$b" ]; then echo '작업 진행 중의 변경 통제 항목 없음'; return; fi
  need_all "$(printf '%s\n' "$b" | head -1)" '변경 통제 첫 행' '커밋한 테스트를 바꾸는 변경'
  need_one "$b" '변경 통제' '  - **완화**: '
  need_one "$b" '변경 통제' '  - **테스트 수정**: '
  need_one "$b" '변경 통제' '  - **기록**: '
  need_all "$(printf '%s\n' "$b" | item_block '  - **완화**: ')" '완화 항목' \
    '커밋한 테스트의 기대값을 바꾸거나 단언을 줄이거나 테스트를 지우는 변경도 완화다' '기대값이 처음부터 틀렸던 경우도 같다' '재승인 없이 반영하지 않는다'
  need_all "$(printf '%s\n' "$b" | item_block '  - **테스트 수정**: ')" '테스트 수정 항목' \
    '결과는 그대로이고' '이름·위치·준비 코드·호출 방식만 바뀌는' '질의 없이 반영한다'
  need_all "$(printf '%s\n' "$b" | item_block '  - **기록**: ')" '기록 항목' '승인 뒤에 바뀐 요구사항·AC·결정' 'spec `변경 이력`에 적는다'
  for k in 구체화 확장 '테스트 수정'; do
    printf '%s\n' "$b" | item_block "  - **${k}**: " | grep -qF '기대값' && echo "${k} 항목이 기대값 변경을 다룸"
  done
  return 0
}

# drop_cases <검사 함수> <라벨> <문구…> → 문구마다 지운 사본을 격추한다
drop_cases() {
  local fn="$1" l="$2" p
  shift 2
  for p in "$@"; do
    drop_literal "$SKILL" "$p" > "$sandbox/dc.md"
    assert_structure "$fn" "$sandbox/dc.md" fail "${l}: [${p}] 삭제 격추"
  done
}

# move_item <행 머리> <붙일 행 머리> → 그 항목(이어지는 줄 포함)을 붙일 행 앞으로 옮긴 SKILL.md 사본
move_item() {
  local blk
  blk="$(item_block "$1" < "$SKILL")"
  MV_BLK="$blk" awk -v l="$1" -v to="$2" 'BEGIN { match(l, /^ */); d = RLENGTH }
    index($0, l) == 1 { s = 1; next }
    s { match($0, /^ */); if ($0 != "" && RLENGTH > d) next; s = 0 }
    index($0, to) == 1 && !done { print ENVIRON["MV_BLK"]; done = 1 }
    { print }' "$SKILL"
}

assert_structure check_plan_build "$SKILL" pass "계획 수립 단계: 실제 SKILL.md 통과"
drop_cases check_plan_build '계획 수립 단계' \
  '`## 진행 루프`의 다섯 단계 가운데' 'spec·plan이 없으면 1단계부터 차례로 쓴다' '지난 회차의 결정을 반영해' '1~3단계를 다시 밟지 않는다' \
  '요구사항·AC·결정이 바뀔 때만 고친다' '발견을 고치는 Task를 Task N 앞에 다음 번호로 더한다' '더한 Task의 블록' \
  '이슈 본문의 묶음 제목과 문장을 그대로 옮긴다' '이슈 본문의 `정한 것`' '사용자가 답한 `검토 필요`' '적을 결정이 없으면 섹션을 두지 않는다' \
  '     - **테스트 계획**: ' '     - **설계 결정**: ' '단위 테스트를 먼저 고' '필요할 때만' \
  'spec `## 결정 사항`이나 plan `## 설계 결정`' '발견이 없으면 체크만 한다'
move_item '- **뒤 회차의 계획 수립**: ' '## 작업 진행 중' > "$sandbox/pb-later-out.md"
move_item '     - **결정 사항**: ' '5. ' > "$sandbox/pb-dec-step4.md"
awk '/^4\. / { sub(/spec `## 결정 사항`이나 plan `## 설계 결정`/, "spec `## 전제 (Assumptions)`") } { print }' "$SKILL" > "$sandbox/pb-old-premise.md"
awk '{ print } /^     - \*\*AC 옮기기\*\*: / { print "       - **출처 표기**: 항목마다 출처 AC를 표기한다." }' "$SKILL" > "$sandbox/pb-old-source.md"
awk '{ print } /^     - \*\*AC 옮기기\*\*: / { print "       - AC가 대응하지 않는 R의 항목은 `(AC 없음: <사유>)`로 적는다." }' "$SKILL" > "$sandbox/pb-old-none.md"
awk '/^## 새 이슈 시작 시$/ { f = 1 } f && /^6\. / { sub(/^6\. /, "7. "); f = 0 } { print }' "$SKILL" > "$sandbox/pb-renumber.md"
assert_structure check_plan_build "$sandbox/pb-later-out.md"   fail "계획 수립 단계: 뒤 회차 항목의 절 밖 이동 격추"
assert_structure check_plan_build "$sandbox/pb-dec-step4.md"   fail "계획 수립 단계: 결정 사항 항목의 4단계 이동 격추"
assert_structure check_plan_build "$sandbox/pb-old-premise.md" fail "계획 수립 단계: 4단계의 옛 전제 섹션 되돌리기 격추"
assert_structure check_plan_build "$sandbox/pb-old-source.md"  fail "계획 수립 단계: 옛 출처 표기 규칙 되돌리기 격추"
assert_structure check_plan_build "$sandbox/pb-old-none.md"    fail "계획 수립 단계: 옛 AC 없음 표기 되돌리기 격추"
assert_structure check_plan_build "$sandbox/pb-renumber.md"    fail "계획 수립 단계: 단계 번호 변경 격추"

assert_structure check_plan_verify "$SKILL" pass "계획 검증 조건: 실제 SKILL.md 통과"
drop_cases check_plan_verify '계획 검증 조건' \
  '이슈에 한 번 묻' '수행으로 정한 이슈' '지난 계획 검증 뒤에' '하나라도 바뀌면' '조건은 이 셋이 전부다' \
  '`확인` 칸만 바뀐 것은 변경으로 보지 않는다' '`계획 검증 커밋` 칸에 값이 있는 가장 최근 행의 커밋 뒤 diff' \
  '`(미커밋 포함)`이 있으면 diff로 가리지 않고 바뀐 것으로 본다' \
  '다시 받는 조건에 맞으면 계획 감사를 다시 받' '뒤 회차에서 다시 묻지 않는다' \
  '   - **5단계 뒤의 변경**: ' '6단계나 구현 시작 게이트에서 다시 받는 조건에 맞는 변경이 생기면' '일반 Task를 시작하기 전에 계획 감사를 다시 받는다' \
  '건너뛰기로 정한 이슈와 조건에 맞지 않는 변경은 그대로 진행한다' '5단계의 `5단계 뒤의 변경`을 확인한 뒤 Task 0으로 진행한다' \
  '"새 이슈 시작 시" 5단계의 `5단계 뒤의 변경`을 확인한 뒤 구현을 시작한다'
for p in '     - AC·요구사항: ' '     - `설계 결정`: ' '     - `테스트 계획`: '; do
  awk -v l="$p" 'index($0, l) != 1' "$SKILL" > "$sandbox/pv-no.md"
  assert_structure check_plan_verify "$sandbox/pv-no.md" fail "계획 검증 조건: 변경 목록의 [${p#     - }] 행 삭제 격추"
done
awk '{ print } /^     - `테스트 계획`: / { print "     - plan Task: Task가 더해졌다." }' "$SKILL" > "$sandbox/pv-extra.md"
move_item '   - **다시 받는 조건**: ' '5. ' > "$sandbox/pv-step4.md"
move_item '   - **바뀌었는지의 판별**: ' '> 게이트 2건' > "$sandbox/pv-step6.md"
assert_structure check_plan_verify "$sandbox/pv-extra.md" fail "계획 검증 조건: 변경 목록에 네 번째 조건 추가 격추"
assert_structure check_plan_verify "$sandbox/pv-step4.md" fail "계획 검증 조건: 다시 받는 조건의 4단계 이동 격추"
assert_structure check_plan_verify "$sandbox/pv-step6.md" fail "계획 검증 조건: 판별 항목의 6단계 이동 격추"
# 미커밋 감사의 판별(issue #145 최종 감사 2차 F-7) — 한쪽 판별 항목에만 남은 사본은 다른 쪽 검사에 걸린다.
DIRTY_RULE='`(미커밋 포함)`이 있으면 diff로 가리지 않고 바뀐 것으로 본다'
R="$DIRTY_RULE" awk 'index($0, "   - **바뀌었는지의 판별**: ") == 1 { i = index($0, ENVIRON["R"]); if (i) $0 = substr($0, 1, i - 1) substr($0, i + length(ENVIRON["R"])) } { print }' "$SKILL" > "$sandbox/pv-dirty.md"
assert_structure check_plan_verify "$sandbox/pv-dirty.md" fail "계획 검증 조건: 계획 검증 판별의 미커밋 규칙만 삭제 격추"

assert_structure check_plan_skip "$SKILL" pass "계획 검증 제외: 실제 SKILL.md 통과"
drop_cases check_plan_skip '계획 검증 제외' '   - **다시 받지 않는 변경**: ' '기존 AC 안에서' '발견을 고치는 Task를 더한 것만으로는 다시 받지 않는다'
awk '{ print } /^   - \*\*다시 받지 않는 변경\*\*: / { print }' "$SKILL" > "$sandbox/ps-dup.md"
move_item '   - **다시 받지 않는 변경**: ' '5. ' > "$sandbox/ps-step4.md"
awk '{ print } /^     - `테스트 계획`: / { print "     - plan Task: 발견을 고치는 Task가 더해졌다." }' "$SKILL" > "$sandbox/ps-in-cond.md"
assert_structure check_plan_skip "$sandbox/ps-dup.md"     fail "계획 검증 제외: 항목 중복 격추"
assert_structure check_plan_skip "$sandbox/ps-step4.md"   fail "계획 검증 제외: 항목의 4단계 이동 격추"
assert_structure check_plan_skip "$sandbox/ps-in-cond.md" fail "계획 검증 제외: 다시 받는 조건에 Task 추가 넣기 격추"

assert_structure check_expect_relax "$SKILL" pass "기대값 완화: 실제 SKILL.md 변경 통제 통과"
drop_cases check_expect_relax '기대값 완화' \
  '커밋한 테스트를 바꾸는 변경' '커밋한 테스트의 기대값을 바꾸거나' '단언을 줄이거나' '테스트를 지우는' '기대값이 처음부터 틀렸던 경우도 같다' \
  '재승인 없이 반영하지 않는다' '  - **테스트 수정**: ' '결과는 그대로이고' '이름·위치·준비 코드·호출 방식만 바뀌는' \
  '  - **기록**: ' 'spec `변경 이력`에 적는다'
ER_TXT='커밋한 테스트의 기대값을 바꾸거나 단언을 줄이거나 테스트를 지우는 변경도 완화다.'
drop_literal "$SKILL" "$ER_TXT" | ER_TXT="$ER_TXT" awk '/^  - \*\*구체화\*\*: / { $0 = $0 " " ENVIRON["ER_TXT"] } { print }' > "$sandbox/er-refine.md"
awk '{ print } /^  - \*\*테스트 수정\*\*: / { print "  - **테스트 수정**: 기대값 변경도 질의 없이 반영한다." }' "$SKILL" > "$sandbox/er-dup.md"
awk '/^  - \*\*테스트 수정\*\*: / { sub(/호출 방식만 바뀌는/, "호출 방식이나 기대값만 바뀌는") } { print }' "$SKILL" > "$sandbox/er-soft.md"
move_item '  - **테스트 수정**: ' '## 이슈 완료 시' > "$sandbox/er-out.md"
assert_structure check_expect_relax "$sandbox/er-refine.md" fail "기대값 완화: 기대값 변경의 구체화 이동 격추"
assert_structure check_expect_relax "$sandbox/er-dup.md"    fail "기대값 완화: 테스트 수정 항목 중복 격추"
assert_structure check_expect_relax "$sandbox/er-soft.md"   fail "기대값 완화: 테스트 수정에 기대값 넣기 격추"
assert_structure check_expect_relax "$sandbox/er-out.md"    fail "기대값 완화: 테스트 수정 항목의 변경 통제 밖 이동 격추"

# --- 진행 루프 (issue #145) -------------------------------------------------------
#
# SKILL.md `## 진행 루프`는 다섯 단계와 돌아가는 길, 마무리, PR 뒤 피드백을 정하고 `--response`·`--clear`·
# "이슈 완료 시"가 그 절차를 따른다. 조항은 절·소제목·항목 범위로 잘라 판정하므로 같은 문구가 다른 자리에 있으면
# 세지 않는다. 다시 받는 조건·보이는 값·권장 기준처럼 닫힌 목록은 항목 이름을 전부 이어 붙여 견준다.

# loop_section <파일> → `## 진행 루프` 절
loop_section() { awk '/^## 진행 루프$/ { f = 1; next } f && /^## / { exit } f' "$1"; }

# loop_part <파일> <소제목> → 그 소제목의 본문 (소제목이 빈 값이면 첫 소제목 앞)
loop_part() { loop_section "$1" | awk -v h="$2" 'BEGIN { s = (h == "") } /^### / { if (s && h == "") exit; s = ($0 == "### " h); next } s'; }

# item_names → 표준 입력에서 첫 행을 뺀 하위 항목 이름(`: ` 앞)을 `|`로 이어 출력
item_names() { awk 'NR > 1 && /^ +- / { l = $0; sub(/^ +- /, "", l); sub(/: .*/, "", l); printf "%s|", l }'; }

# h2_section <파일> <제목> → `## <제목>` 절, opt_section <파일> <옵션> → `### `<옵션>`` 절
h2_section()  { awk -v h="## $2" '$0 == h { f = 1; next } f && /^## / { exit } f' "$1"; }
opt_section() { awk -v h="### \`$2\`" '$0 == h { f = 1; next } f && /^##/ { exit } f' "$1"; }

# opt_step <파일> <옵션> <번호> → 옵션 절의 그 번호 단계
opt_step() { opt_section "$1" "$2" | awk -v n="  $3. " 'index($0, n) == 1 { s = 1; print; next } s && (/^  [0-9]+\. / || /^[^[:space:]]/) { exit } s'; }

# check_loop_stages <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_loop_stages() {
  local got b
  got="$(grep -E '^## ' "$1" | sed 's/^## //' | tr '\n' '|')"
  case "$got" in
    *'|새 이슈 시작 시|진행 루프|작업 진행 중|'*) ;;
    *) echo "## 진행 루프의 자리가 새 이슈 시작 시와 작업 진행 중 사이가 아님" ;;
  esac
  got="$(grep -c '^## 진행 루프$' "$1")"
  [ "$got" -eq 1 ] || echo "## 진행 루프 제목 ${got}개 (기대 1개)"
  got="$(loop_section "$1" | grep -E '^### ' | sed 's/^### //' | tr '\n' '|')"
  [ "$got" = '계획 수립|계획 검증|구현|구현 검증|완료 확인|마무리|PR 뒤 피드백|' ] || echo "진행 루프의 소제목 [$got]"
  b="$(loop_part "$1" '')"
  need_all "$b" '진행 루프 첫머리' '**계획 수립 → 계획 검증 → 구현 → 구현 검증 → 완료 확인**의 다섯 단계를 이 순서로 지난다' \
    '계획 수립에서 완료 확인까지 한 번 지나는 것이 한 회차다'
  need_one "$b" '진행 루프 첫머리' '- **돌아가는 길**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **돌아가는 길**: ')" '돌아가는 길' \
    '완료 확인에서 사용자가 `다음 회차`로 정하면 계획 수립으로 돌아간다' '`마무리`로 정하면 루프를 나가 Task N'
  need_all "$(printf '%s\n' "$b" | item_block '- **회차 기록**: ')" '회차 기록' 'summary `루프 기록`에 한 행을 더하고'
  need_all "$(printf '%s\n' "$b" | item_block '- **검증 기록**: ')" '검증 기록' \
    '`계획 검증 커밋`이나 `구현 검증 커밋` 칸에 감사 대상 커밋을' '감사 종류와 리포트 머리말의 감사 회차' \
    '리포트 머리말의 `감사 대상 커밋` 줄에서 옮기고' '`(미커밋 포함)`을 붙인다'
  need_one "$b" '진행 루프 첫머리' '- **감사 전 커밋**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **감사 전 커밋**: ')" '감사 전 커밋' \
    '감사를 받기 전에 감사 대상(계획 감사는 spec·plan, 교차 감사는 구현과 spec·plan)에 미커밋 변경이 있으면 커밋할지 사용자에게 묻는다' \
    '커밋한 대상으로 다시 받을 때까지 바뀐 것으로 본다는 사실을 함께 알린다'
  b="$(loop_part "$1" '계획 수립')"
  need_all "$b" '계획 수립' 'spec·plan이 없으면 쓰고, 지난 회차에서 바꿀 것이 나왔으면 고친다' '"새 이슈 시작 시" 1~4단계'
  need_all "$(printf '%s\n' "$b" | item_block '- **발견을 고치는 Task**: ')" '발견을 고치는 Task' \
    '`--response`에서 반영으로 정한 발견을 plan에 Task로 더한다'
  need_all "$(loop_part "$1" '계획 검증')" '계획 검증' '"새 이슈 시작 시" 5단계' '조건에 맞지 않으면 구현으로 간다'
  b="$(loop_part "$1" '구현')"
  need_one "$b" '구현' '- **테스트 먼저**: '
  need_one "$b" '구현' '- **테스트를 먼저 쓰지 않는 Task**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **테스트 먼저**: ')" '테스트 먼저' \
    '테스트 작성 → 실패 확인 → 테스트 커밋 → 구현 → 통과 확인 → 구현 커밋 순서로 진행한다' '재현 테스트'
  b="$(printf '%s\n' "$b" | item_block '- **테스트를 먼저 쓰지 않는 Task**: ')"
  need_all "$b" '테스트를 먼저 쓰지 않는 Task' '동작을 바꾸지 않는 Task' '구현 → 통과 확인 두 단계' '통과 확인은 기존 테스트 전체 통과' \
    '러너도 결정적 명령도 없는 repo만 통과 확인을 건너뛴다' '먼저 쓰지 않는 이유를 한 줄'
  got="$(printf '%s\n' "$b" | awk 'NR > 1 && /^  - / { sub(/^  - /, ""); printf "%s|", $0 }')"
  [ "$got" = '문서만 고치는 Task|자동 테스트가 보지 못하는 화면 배치|버릴 코드를 쓰는 스파이크|기존 테스트가 그대로 통과해야 하는 리팩터링|' ] \
    || echo "테스트를 먼저 쓰지 않는 Task의 기준 목록 [$got]"
}

# 구현 검증 판별의 diff 범위를 정하는 두 명령(issue #145 최종 감사 3차 F-10·F-11).
# 구조 검사가 SKILL.md에서 찾는 문구와 아래 실제 동작 검사가 실행하는 명령이 같은 값을 쓴다.
# 옵션은 서브모듈의 변경을 숨기는 Git 설정이 있어도 바뀐 서브모듈이 나오게 한다 (issue #183 최종 감사 1차 F-2).
IV_DIFF_CMD='git diff --name-only --no-renames --ignore-submodules=none'
IV_UNTRACKED_CMD='git ls-files --others --exclude-standard'

# check_impl_verify <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_impl_verify() {
  local b c got p
  b="$(loop_part "$1" '구현 검증')"
  for p in '감사 실행' '바뀌었는지의 판별' '검토'; do need_one "$b" '구현 검증' "- **${p}**: "; done
  need_all "$(printf '%s\n' "$b" | item_block '- **감사 실행**: ')" '감사 실행' \
    '지난 검증 뒤에 구현이 바뀌었으면' '교차 감사를 전체로 다시 받는다' '사용자가 구현 모델과 **다른 벤더 모델**' '직접 실행' \
    '고친 발견의 위험도에 따른 예외는 없다' '구현 AI는 감사를 실행하지 않는다' '스펙 위반·누락·소스코드와의 모순'
  c="$(printf '%s\n' "$b" | item_block '- **바뀌었는지의 판별**: ')"
  need_all "$(printf '%s\n' "$c" | head -1)" '판별 첫 행' '`구현 검증 커밋` 칸에 값이 있는 가장 최근 행의 커밋 뒤 diff' \
    '값이 있는 행이 없으면 받는다' '`(미커밋 포함)`이 있으면 diff로 가리지 않고 바뀐 것으로 본다' \
    'diff는 그 커밋과 지금 작업 트리의 차이' "\`$IV_DIFF_CMD <커밋>\`" "\`$IV_UNTRACKED_CMD\`" \
    '커밋하지 않은 변경, 지운 파일, Git이 무시하지 않는 미추적 파일' \
    '아래 다섯에 들지 않는 변경이 하나라도 있으면 바뀐 것' '세지 않는 변경은 이 다섯이 전부다' '교차 감사가 읽는 구현과 spec·plan' '문서만 고친 회차도' \
    'git-pr `SKILL.md` `완료의 정의 대조`의 `검증 뒤 변경`에 이 목록의 사본이 있다' '한쪽을 고치면 다른 쪽도 함께 고친다'
  got="$(printf '%s\n' "$c" | item_names)"
  [ "$got" = '이슈 작업 기록|마무리 문서|체크박스|`확인` 칸|`이관` 줄|' ] || echo "세지 않는 변경 목록 [$got]"
  need_all "$(printf '%s\n' "$c" | item_block '  - 이슈 작업 기록: ')" '이슈 작업 기록' \
    '`.ai/90_issues/`' '`.ai/99_workspace/`' '`.ai/70_ledger/`' 'spec·plan과 plan 일반 Task가 고친다고 적은 파일은 여기에 들지 않는다'
  need_all "$(printf '%s\n' "$c" | item_block '  - 마무리 문서: ')" '마무리 문서' 'plan Task N이 마무리로 적은 문서'
  need_all "$(printf '%s\n' "$c" | item_block '  - 체크박스: ')" '체크박스' 'spec·plan에서 체크 표시만 바뀐 것'
  need_all "$(printf '%s\n' "$c" | item_block '  - `확인` 칸: ')" '확인 칸' 'plan `테스트 계획`에서 `확인` 칸만 바뀐 것'
  need_all "$(printf '%s\n' "$c" | item_block '  - `이관` 줄: ')" '이관 줄' '`이관`을 적으려고 더한 `[ND]` 줄이다' \
    '그 밖의 `[ND]` 줄 변경(삭제, 내용 변경, `이관` 없는 추가)은 판정 기준이 바뀐 것으로 센다'
  need_all "$(printf '%s\n' "$b" | item_block '- **검토**: ')" '검토' '`--response`'
  need_all "$(h2_section "$1" '관련 skill' | item_block '- issue-audit (권장): ')" '관련 skill의 issue-audit' \
    '구현 검증' '**구현 AI는 감사를 실행하지 않습니다.**'
  for p in '교차모델 검증으로 고정' 'Task N(교차모델 audit)' 'Task N 교차모델' '마지막 고정 Task(교차모델'; do
    grep -nF -- "$p" "$1" | sed 's/^/Task N에서 교차 감사를 받는 옛 문구 남음: /' | cut -c1-90
  done
}

# check_done_check <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_done_check() {
  local b c d got p
  b="$(loop_part "$1" '완료 확인')"
  for p in '보이는 값' '확인 칸' '권장' '결정' '기준에 못 미친 마무리'; do need_one "$b" '완료 확인' "- **${p}**: "; done
  c="$(printf '%s\n' "$b" | item_block '- **보이는 값**: ')"
  need_all "$c" '보이는 값' '마지막 교차 감사 리포트' '새 판정 값을 만들지 않는다' '두 표에서 `확인` 칸이 채워진 줄 수' \
    '`이관`을 적은 줄은 채워진 줄로 세지 않는다'
  got="$(printf '%s\n' "$c" | item_names)"
  [ "$got" = '1단계 상태|2단계 상태|종합 판정|확인한 줄 수|' ] || echo "보이는 값 목록 [$got]"
  c="$(printf '%s\n' "$b" | item_block '- **권장**: ')"
  need_all "$(printf '%s\n' "$c" | head -1)" '권장 첫 행' '네 가지가 모두 맞으면 `마무리`, 그 밖은 `다음 회차`를 권장한다'
  got="$(printf '%s\n' "$c" | item_names)"
  [ "$got" = '1단계 상태|2단계 상태|확인한 줄 수|반영으로 정한 발견|' ] || echo "권장 기준 목록 [$got]"
  need_one "$c" '권장' '  - 1단계 상태: 충족(PASS)이다.'
  need_one "$c" '권장' '  - 2단계 상태: 통과(PASS)나 주의(WARN)다.'
  need_one "$c" '권장' '  - 확인한 줄 수: `테스트 계획`의 모든 줄을 확인했다.'
  need_all "$(printf '%s\n' "$c" | item_block '  - 반영으로 정한 발견: ')" '반영으로 정한 발견' '모두 닫았다' '이관이나 보류로 정한 발견은 세지 않는다'
  c="$(printf '%s\n' "$b" | item_block '- **확인 칸**: ')"
  need_all "$c" '확인 칸' '충족으로 판정한 AC의 `[D]`·`[QD]` 줄에 그 감사 회차를 적' '감사 대상 커밋의 `테스트 계획`에 같은 내용으로 있던 줄에만' \
    '새 회차로 다시 적' '`확인`이 빈 `[ND]` 줄과 지난 확인 뒤에 구현이 바뀐 `[ND]` 줄은 사용자에게 보여 주고' '사용자가 확인하지 않은 줄은 비워 둔다'
  # 이관 줄은 정의 하나와 규칙 하나로 둔다. 칸을 쓰는 규칙마다 예외를 달지 않는다 (issue #145 최종 감사 6차 F-18).
  need_one "$c" '확인 칸' '  - **이관 줄**: '
  need_all "$(printf '%s\n' "$c" | item_block '  - **이관 줄**: ')" '이관 줄' \
    '`확인` 칸이 `이관`으로 시작하는 줄이다' '이 항목의 어떤 동작도 이관 줄의 `확인` 칸을 바꾸지 않는다' \
    '감사 회차 적기, 비우기, `[ND]` 줄의 확인 날짜 적기' '표지는 사용자가 이관을 거둘 때만 지우고'
  [ "$(printf '%s\n' "$c" | awk '/^  - / { print (index($0, "  - **이관 줄**: ") == 1) ? "y" : "n"; exit }')" = y ] || echo '이관 줄이 확인 칸의 첫 하위 항목이 아님'
  ! printf '%s\n' "$c" | grep -qF -- '`이관` 표지를 적은 줄은 비우지 않는다' || echo '확인 칸에 비우기 규칙에만 붙인 5차의 이관 예외 문장 남음'
  need_all "$(printf '%s\n' "$b" | item_block '- **결정**: ')" '결정' '사용자가 정하고' '`결정` 칸에 적는다'
  c="$(printf '%s\n' "$b" | item_block '- **기준에 못 미친 마무리**: ')"
  need_all "$c" '기준에 못 미친 마무리' '남은 AC와 발견마다 완화·원장 등재·새 이슈 가운데 결정을 받는다' \
    '이 결정으로 바뀐 파일은 `### 마무리`의 들어가기 전 판별이 본다'
  need_one "$c" '기준에 못 미친 마무리' '  - **넘긴 AC**: '
  need_one "$c" '기준에 못 미친 마무리' '  - **완화한 AC**: '
  d="$(printf '%s\n' "$c" | item_block '  - **넘긴 AC**: ')"
  need_all "$d" '넘긴 AC' \
    '원장 등재나 새 이슈로 넘긴 AC는 spec에 그대로 두고' '그 AC의 줄마다 `확인` 칸에 `이관 K-<번호>`나 `이관 #<이슈 번호>`를 적는다' \
    'Task N 전체 회귀는 이 줄을 실행하지 않고' 'repo 전체 테스트와 나머지 `[D]` 줄은 그대로 전부 통과해야 한다' \
    '그 AC를 위해 커밋한 테스트가 실패하면' '변경 통제의 완화로 함께 승인받는다' '승인하지 않으면 그 AC를 넘길 수 없다' \
    '승인한 테스트 변경은 마지막 교차 감사 뒤의 구현 변경이라 `### 마무리`의 들어가기 전 판별에 걸리고' '다음 회차의 구현 검증을 거친 뒤에 마무리한다'
  # 줄이 없는 AC와 확인 날짜 (issue #145 최종 감사 5차 F-16).
  need_one "$d" '넘긴 AC' '    - **줄이 없는 AC**: '
  need_one "$d" '넘긴 AC' '    - **확인 날짜**: '
  need_all "$(printf '%s\n' "$d" | item_block '    - **줄이 없는 AC**: ')" '줄이 없는 AC' \
    '`테스트 계획`에 그 AC의 줄이 없으면 `테스트로 못 보는 항목`에 그 AC의 `[ND]` 줄을 하나 더해' '`확인` 칸에 표지를 적는다' \
    '`이관`을 적으려고 더한 줄이라 들어가기 전 판별에서 세지 않는다'
  need_all "$(printf '%s\n' "$d" | item_block '    - **확인 날짜**: ')" '확인 날짜' \
    '사용자 확인 날짜를 이미 적은 `[ND]` 줄은 `이관 K-<번호> · <날짜>`처럼 표지 뒤에 날짜를 남긴다' 'git-pr이 그 날짜를 PR 근거로 옮긴다'
  # 완화한 AC는 마무리 진입 판별에 걸려 새 기준으로 다시 판정받는다 (issue #145 최종 감사 5차 F-15·F-17).
  d="$(printf '%s\n' "$c" | item_block '  - **완화한 AC**: ')"
  need_all "$d" '완화한 AC' \
    '완화로 AC 문장이나 그 AC의 판정에 쓰는 `결정 사항`을 바꾸면' '마지막 교차 감사는 바뀐 기준으로 판정하지 않았다' \
    '`### 마무리`의 들어가기 전 판별에 걸려 다음 회차의 구현 검증에서 새 기준으로 다시 판정받는다' \
    'git-pr이 `미검증`으로 두는 규칙은 그대로 둔다'
  ! printf '%s\n' "$d" | grep -qF -- '`미검증`으로 보인다' || echo '완화한 AC에 다시 판정받지 않고 미검증으로 보인다는 4차 문장 남음'
}

# check_finish_entry <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_finish_entry() {
  local b c
  b="$(loop_part "$1" '마무리')"
  need_all "$b" '마무리' '사용자가 `마무리`로 정한 뒤에만 Task N에 들어간다' '교차 감사를 받지 않는다' \
    '전체 회귀, 색인, 충족 AC 체크, repo 고유 마무리, `--clear`, PR'
  # 완료 확인 뒤에 생긴 변경을 같은 판별로 다시 가린다 (issue #145 최종 감사 5차 F-15·F-17).
  need_one "$b" '마무리' '- **들어가기 전 판별**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **들어가기 전 판별**: ')" '들어가기 전 판별' \
    'Task N에 들어가기 직전에 `### 구현 검증`의 `바뀌었는지의 판별`을 같은 기준으로 다시 한다' \
    '완료 확인에서 승인한 완화와 넘긴 AC의 테스트 변경' '그 감사가 판정하지 않았기 때문이다' \
    '바뀐 파일을 사용자에게 보여 주고' '그 회차의 `결정`을 `다음 회차`로 고친 뒤 계획 수립으로 돌아간다' \
    '세지 않는 변경만 있으면' '그대로 Task N에 들어간다'
  need_one "$b" '마무리' '- **구현을 고칠 때**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **구현을 고칠 때**: ')" '구현을 고칠 때' 'Task N에서 구현을 고치면 계획 수립으로 돌아간다' '체크한 AC의 체크를 지운다'
  b="$(opt_step "$1" --clear 1)"
  need_one "$b" '--clear 1단계' '     - **체크박스**: '
  need_one "$b" '--clear 1단계' '     - **루프 기록의 결정**: '
  need_all "$(printf '%s\n' "$b" | item_block '     - **체크박스**: ')" '체크박스 검사' \
    '계획 종료 게이트 `점검 완료`, Task 0, 일반 Task' 'Task N의 미체크는 미완료로 세지 않는다' '`--clear`가 Task N의 한 단계'
  c="$(printf '%s\n' "$b" | item_block '     - **루프 기록의 결정**: ')"
  need_all "$c" '루프 기록의 결정 검사' 'summary `루프 기록` 마지막 행의 `결정`이 `마무리`인지 본다' \
    '결정 전이거나 `다음 회차`' '미완료 항목으로 보여 준다'
  need_all "$b" '--clear 1단계' '계속 진행할지 질의한다' '"$clear_check" --completion'
  b="$(opt_step "$1" --clear 4)"
  need_one "$b" '--clear 4단계' '     - **Task N 기록**: '
  need_all "$(printf '%s\n' "$b" | item_block '     - **Task N 기록**: ')" 'Task N 기록' \
    '1단계의 두 검사가 모두 통과' '이관 직전에 plan의 Task N 체크박스를 체크하고' '`결과`에 `완료`를' \
    '`수행 내용 요약`에 `PR 대기(git-pr로 생성)`를 적는다' '미완료를 안고 진행한 실행(중단·종료)에서는 체크하지 않는다'
  b="$(h2_section "$1" '이슈 완료 시' | awk '/^1\. / { s = 1 } /^2\. / { exit } s')"
  need_all "$b" '이슈 완료 시 1단계' 'Task N의 미체크는 미완료로 세지 않는다' \
    '최종 audit 모델("벤더, 모델명 (모델 ID)")이 summary `모델 기록` 표의 `최종 audit 모델` 행에 기록'
  b="$(opt_section "$1" --clear)"
  [ "$(printf '%s\n' "$b" | grep -oE '^  [0-9]+\. ' | tr -d '. ' | tr '\n' '|')" = '1|2|3|4|5|6|' ] || echo '--clear 단계 번호가 1~6 아님'
  need_all "$(printf '%s\n' "$b" | item_block '- **시점**: ')" '--clear 시점' 'PR을 만들기 직전'
}

# check_same_kind <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_same_kind() {
  local b
  b="$(loop_part "$1" '계획 수립')"
  need_one "$b" '계획 수립' '- **같은 종류의 발견**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **같은 종류의 발견**: ')" '같은 종류의 발견' \
    'summary `종류별 발견`' '지난 두 회차에 이어서 나왔으면' 'plan `설계 결정`부터 고친다' '섹션이 없으면 이때 만든다'
  b="$(opt_step "$1" --response 3)"
  need_one "$b" '--response 3단계' '     - **종류**: '
  need_all "$(printf '%s\n' "$b" | item_block '     - **종류**: ')" '종류 칸' '`종류` 칸을 둔다' '이미 있는 이름을 그대로 쓴다'
  b="$(opt_step "$1" --response 5)"
  need_one "$b" '--response 5단계' '     - **종류 기록**: '
  need_all "$(printf '%s\n' "$b" | item_block '     - **종류 기록**: ')" '종류 기록' 'summary `종류별 발견`에 적는다' '루프 회차 번호'
}

# check_pr_feedback <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_pr_feedback() {
  local b
  need_all "$(loop_part "$1" '마무리')" '마무리' 'PR은 Task N에서 git-pr로 만든다'
  b="$(loop_part "$1" 'PR 뒤 피드백')"
  need_all "$b" 'PR 뒤 피드백' '리뷰 피드백은 git-pr-feedback으로 처리한다' \
    '구현을 고쳤을 때 교차 감사를 다시 받을지는 사용자가 고른다' 'PR을 만든 뒤에는 이슈 문서를 고치지 않는다'
}

# swap_parts <소제목 A> <소제목 B> → 두 소제목 이름을 바꾼 SKILL.md 사본
swap_parts() { awk -v a="### $1" -v b="### $2" '/^## / { f = ($0 == "## 진행 루프") } f && $0 == a { print b; next } f && $0 == b { print a; next } { print }' "$SKILL"; }

# drop_row <행 머리> → 그 머리로 시작하는 행을 지운 SKILL.md 사본
drop_row() { awk -v l="$1" 'index($0, l) != 1' "$SKILL"; }

# add_after <행 머리> <더할 행> → 그 머리로 시작하는 행 뒤에 한 행을 더한 SKILL.md 사본
add_after() { ADD="$2" awk -v l="$1" '{ print } index($0, l) == 1 { print ENVIRON["ADD"] }' "$SKILL"; }

assert_structure check_loop_stages "$SKILL" pass "루프 다섯 단계: 실제 SKILL.md 통과"
drop_cases check_loop_stages '루프 다섯 단계' \
  '**계획 수립 → 계획 검증 → 구현 → 구현 검증 → 완료 확인**의 다섯 단계를 이 순서로 지난다' '계획 수립에서 완료 확인까지 한 번 지나는 것이 한 회차다' \
  '완료 확인에서 사용자가 `다음 회차`로 정하면 계획 수립으로 돌아간다' '`마무리`로 정하면 루프를 나가 Task N' \
  'summary `루프 기록`에 한 행을 더하고' '`계획 검증 커밋`이나 `구현 검증 커밋` 칸에 감사 대상 커밋을' '감사 종류와 리포트 머리말의 감사 회차' \
  '리포트 머리말의 `감사 대상 커밋` 줄에서 옮기고' '`(미커밋 포함)`을 붙인다' \
  '- **감사 전 커밋**: ' '계획 감사는 spec·plan, 교차 감사는 구현과 spec·plan' '미커밋 변경이 있으면 커밋할지 사용자에게 묻는다' \
  '커밋한 대상으로 다시 받을 때까지 바뀐 것으로 본다는 사실을 함께 알린다' \
  'spec·plan이 없으면 쓰고, 지난 회차에서 바꿀 것이 나왔으면 고친다' '`--response`에서 반영으로 정한 발견을 plan에 Task로 더한다' \
  '조건에 맞지 않으면 구현으로 간다' '테스트 작성 → 실패 확인 → 테스트 커밋' '→ 구현 커밋 순서로 진행한다' '재현 테스트' \
  '동작을 바꾸지 않는 Task' '확인 두 단계' '확인은 기존 테스트 전체' '러너도 결정적 명령도 없는 repo만' '먼저 쓰지 않는 이유를 한 줄'
for p in '계획 수립' '계획 검증' '구현' '구현 검증' '완료 확인'; do
  awk -v h="### $p" '$0 != h' "$SKILL" > "$sandbox/lp-no.md"
  assert_structure check_loop_stages "$sandbox/lp-no.md" fail "루프 다섯 단계: 소제목 [$p] 삭제 격추"
done
swap_parts '구현' '구현 검증' > "$sandbox/lp-swap.md"
drop_row '## 진행 루프' > "$sandbox/lp-no-h2.md"
awk '/^## 진행 루프$/ { s = 1 } s && /^## 작업 진행 중$/ { s = 0 } s { buf = buf $0 "\n"; next } /^## 이슈 완료 시$/ { printf "%s", buf } { print }' "$SKILL" > "$sandbox/lp-moved.md"
drop_row '  - 버릴 코드를 쓰는 스파이크' > "$sandbox/lp-no-spike.md"
add_after '  - 버릴 코드를 쓰는 스파이크' '  - 급한 수정' > "$sandbox/lp-extra.md"
assert_structure check_loop_stages "$sandbox/lp-swap.md"     fail "루프 다섯 단계: 구현과 구현 검증의 순서 바꾸기 격추"
assert_structure check_loop_stages "$sandbox/lp-no-h2.md"    fail "루프 다섯 단계: 절 제목 삭제 격추"
assert_structure check_loop_stages "$sandbox/lp-moved.md"    fail "루프 다섯 단계: 절의 작업 진행 중 뒤 이동 격추"
assert_structure check_loop_stages "$sandbox/lp-no-spike.md" fail "루프 다섯 단계: 테스트를 먼저 쓰지 않는 기준 한 줄 삭제 격추"
assert_structure check_loop_stages "$sandbox/lp-extra.md"    fail "루프 다섯 단계: 테스트를 먼저 쓰지 않는 기준 추가 격추"
move_item '- **감사 전 커밋**: ' '### 완료 확인' > "$sandbox/lp-commit-moved.md"
assert_structure check_loop_stages "$sandbox/lp-commit-moved.md" fail "루프 다섯 단계: 감사 전 커밋 항목의 구현 검증 이동 격추"

assert_structure check_impl_verify "$SKILL" pass "구현 검증 단계: 실제 SKILL.md 통과"
drop_cases check_impl_verify '구현 검증 단계' \
  '지난 검증 뒤에 구현이 바뀌었으면' '교차 감사를 전체로 다시 받는다' '**다른 벤더 모델**' '고친 발견의 위험도에 따른 예외는 없다' \
  '구현 AI는 감사를 실행하지 않는다' '스펙 위반·누락·소스코드와의 모순' '`구현 검증 커밋` 칸에 값이 있는 가장 최근 행의 커밋 뒤 diff' \
  '값이 있는 행이 없으면 받는다' '문서만 고친 회차도' \
  '`(미커밋 포함)`이 있으면 diff로 가리지 않고 바뀐 것으로 본다' \
  'diff는 그 커밋과 지금 작업 트리의 차이' "\`$IV_DIFF_CMD <커밋>\`" "\`$IV_UNTRACKED_CMD\`" \
  '커밋하지 않은 변경, 지운 파일, Git이 무시하지 않는 미추적 파일' \
  '아래 다섯에 들지 않는 변경이 하나라도 있으면 바뀐 것' '세지 않는 변경은 이 다섯이 전부다' '교차 감사가 읽는 구현과 spec·plan' \
  'git-pr `SKILL.md` `완료의 정의 대조`의 `검증 뒤 변경`에 이 목록의 사본이 있다' '한쪽을 고치면 다른 쪽도 함께 고친다' \
  '`이관`을 적으려고 더한 `[ND]` 줄이다' '그 밖의 `[ND]` 줄 변경(삭제, 내용 변경, `이관` 없는 추가)은 판정 기준이 바뀐 것으로 센다' \
  'spec·plan과 plan 일반 Task가 고친다고 적은 파일은 여기에 들지 않는다' 'plan Task N이 마무리로 적은 문서' \
  'spec·plan에서 체크 표시만 바뀐 것' 'plan `테스트 계획`에서 `확인` 칸만 바뀐 것' '**구현 AI는 감사를 실행하지 않습니다.**'
for p in '  - 이슈 작업 기록: ' '  - 마무리 문서: ' '  - 체크박스: ' '  - `확인` 칸: ' '  - `이관` 줄: '; do
  drop_row "$p" > "$sandbox/iv-no.md"
  assert_structure check_impl_verify "$sandbox/iv-no.md" fail "구현 검증 단계: 세지 않는 변경 [${p#  - }] 행 삭제 격추"
done
for p in '`.ai/90_issues/`' '`.ai/99_workspace/`' '`.ai/70_ledger/`'; do
  P="$p" awk 'index($0, "  - 이슈 작업 기록: ") == 1 { i = index($0, ENVIRON["P"]); if (i) $0 = substr($0, 1, i - 1) substr($0, i + length(ENVIRON["P"])) } { print }' "$SKILL" > "$sandbox/iv-path.md"
  assert_structure check_impl_verify "$sandbox/iv-path.md" fail "구현 검증 단계: 이슈 작업 기록 경로 [$p] 삭제 격추"
done
# 옛 열거로 되돌린 사본: 세지 않는 변경 목록이 달라져 걸린다.
add_after '  - `이관` 줄: ' '  - `테스트 계획`의 줄 삭제: plan `테스트 계획`에서 줄이 지워진 것.' > "$sandbox/iv-del.md"
assert_structure check_impl_verify "$sandbox/iv-del.md" fail "구현 검증 단계: 세지 않는 변경에 줄 삭제 추가 격추"
add_after '  - `이관` 줄: ' '  - 위험도: 낮음 발견만 고쳤다.' > "$sandbox/iv-extra.md"
move_item '- **감사 실행**: ' '### 마무리' > "$sandbox/iv-moved.md"
add_after '## 작업 진행 중' '- 계획의 마지막 Task는 교차모델 검증으로 고정한다.' > "$sandbox/iv-old.md"
add_after '- **용도**: 세션 종료' '- 최종 감사는 Task N 교차모델 audit에서 받는다.' > "$sandbox/iv-old2.md"
R="$DIRTY_RULE" awk 'index($0, "- **바뀌었는지의 판별**: ") == 1 { i = index($0, ENVIRON["R"]); if (i) $0 = substr($0, 1, i - 1) substr($0, i + length(ENVIRON["R"])) } { print }' "$SKILL" > "$sandbox/iv-dirty.md"
assert_structure check_impl_verify "$sandbox/iv-dirty.md" fail "구현 검증 단계: 구현 검증 판별의 미커밋 규칙만 삭제 격추"
assert_structure check_impl_verify "$sandbox/iv-extra.md" fail "구현 검증 단계: 세지 않는 변경에 위험도 추가 격추"
assert_structure check_impl_verify "$sandbox/iv-moved.md" fail "구현 검증 단계: 감사 실행 항목의 완료 확인 이동 격추"
assert_structure check_impl_verify "$sandbox/iv-old.md"   fail "구현 검증 단계: 작업 진행 중의 옛 교차모델 검증 문구 되돌리기 격추"
assert_structure check_impl_verify "$sandbox/iv-old2.md"  fail "구현 검증 단계: 옵션 절의 옛 Task N 교차모델 문구 되돌리기 격추"
# `[ND]` 줄 변경 전체나 삭제만 세지 않는 변경으로 되돌린 사본 (issue #178 D29, 목록을 옮긴 issue #183 D2·D6).
sed '/^  - `이관` 줄: /s/`이관`을 적으려고 더한 `\[ND\]` 줄이다/`[ND]` 줄의 변경이다/' "$SKILL" > "$sandbox/iv-nd-all.md"
sed '/^  - `이관` 줄: /s/(삭제, 내용 변경, /(내용 변경, /' "$SKILL" > "$sandbox/iv-nd-del.md"
for v in iv-nd-all iv-nd-del; do variant_differs "$SKILL" "$sandbox/$v.md" "구현 검증 단계 사전 점검: $v"; done
assert_structure check_impl_verify "$sandbox/iv-nd-all.md" fail "구현 검증 단계: [ND] 줄 변경 전체를 세지 않는 되돌리기 격추"
assert_structure check_impl_verify "$sandbox/iv-nd-del.md" fail "구현 검증 단계: [ND] 줄 삭제를 세지 않는 되돌리기 격추"

# 판별의 diff 범위 실제 동작(issue #145 최종 감사 3차 F-10·F-11): 임시 저장소에서 커밋 뒤에
# 수정·스테이징한 새 파일·삭제·이름 변경·미추적 파일·무시 파일을 만들고, SKILL.md가 적은 두 명령의 합이
# 무시 파일만 빼고 모두 내는지 본다. 앞 명령만으로는 미추적 파일이 빠진다는 사실(F-10의 원인)도 고정한다.
ivr="$sandbox/iv-repo"
ivg() { git -C "$ivr" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }
mkdir -p "$ivr"
ivg init -q
printf 'ignored.log\n' > "$ivr/.gitignore"
for f in mod del ren; do printf '%s\n' "$f" > "$ivr/$f.txt"; done
ivg add -A && ivg commit -q -m base
iv_base="$(ivg rev-parse HEAD)"
printf 'changed\n' >> "$ivr/mod.txt"
printf 'staged\n' > "$ivr/staged.txt" && ivg add staged.txt
rm "$ivr/del.txt"
ivg mv ren.txt renamed.txt
printf 'new\n' > "$ivr/untracked.txt"
printf 'log\n' > "$ivr/ignored.log"
iv_diff="$(cd "$ivr" && $IV_DIFF_CMD "$iv_base" | LC_ALL=C sort | paste -sd' ' -)"
iv_all="$(cd "$ivr" && { $IV_DIFF_CMD "$iv_base"; $IV_UNTRACKED_CMD; } | LC_ALL=C sort -u | paste -sd' ' -)"
iv_want='del.txt mod.txt ren.txt renamed.txt staged.txt untracked.txt'
if [ "$iv_all" = "$iv_want" ]; then ok "구현 검증 판별: 두 명령의 합이 무시 파일만 빼고 바뀐 파일을 모두 낸다"
else ng "구현 검증 판별: 두 명령의 합 (기대 [$iv_want], 실제 [$iv_all])"; fi
case " $iv_diff " in
  *' untracked.txt '*) ng "구현 검증 판별: 앞 명령만으로 미추적 파일이 나옴 (실제 [$iv_diff])" ;;
  *) ok "구현 검증 판별: 앞 명령만으로는 미추적 파일이 빠진다" ;;
esac

assert_structure check_done_check "$SKILL" pass "완료 확인 단계: 실제 SKILL.md 통과"
drop_cases check_done_check '완료 확인 단계' \
  '마지막 교차 감사 리포트' '새 판정 값을 만들지 않는다' '두 표에서 `확인` 칸이 채워진 줄 수' '네 가지가 모두 맞으면 `마무리`, 그 밖은 `다음 회차`를 권장한다' \
  '이관이나 보류로 정한 발견은 세지 않는다' '충족으로 판정한 AC의 `[D]`·`[QD]` 줄에 그 감사 회차를 적' '감사 대상 커밋의 `테스트 계획`에 같은 내용으로 있던 줄에만' \
  '새 회차로 다시 적' '`확인`이 빈 `[ND]` 줄과 지난 확인 뒤에 구현이 바뀐 `[ND]` 줄은 사용자에게 보여 주고' '사용자가 확인하지 않은 줄은 비워 둔다' \
  '`결정` 칸에 적는다' '남은 AC와 발견마다 완화·원장 등재·새 이슈 가운데 결정을 받는다' \
  '`이관`을 적은 줄은 채워진 줄로 세지 않는다' '  - **넘긴 AC**: ' '  - **완화한 AC**: ' '원장 등재나 새 이슈로 넘긴 AC는 spec에 그대로 두고' \
  '그 AC의 줄마다 `확인` 칸에 `이관 K-<번호>`나 `이관 #<이슈 번호>`를 적는다' 'Task N 전체 회귀는 이 줄을 실행하지 않고' \
  'repo 전체 테스트와 나머지 `[D]` 줄은 그대로 전부 통과해야 한다' '그 AC를 위해 커밋한 테스트가 실패하면' '변경 통제의 완화로 함께 승인받는다' \
  '승인하지 않으면 그 AC를 넘길 수 없다' \
  '  - **이관 줄**: ' '`확인` 칸이 `이관`으로 시작하는 줄이다' '이 항목의 어떤 동작도 이관 줄의 `확인` 칸을 바꾸지 않는다' \
  '감사 회차 적기, 비우기, `[ND]` 줄의 확인 날짜 적기' '표지는 사용자가 이관을 거둘 때만 지우고' \
  '이 결정으로 바뀐 파일은 `### 마무리`의 들어가기 전 판별이 본다' \
  '승인한 테스트 변경은 마지막 교차 감사 뒤의 구현 변경이라 `### 마무리`의 들어가기 전 판별에 걸리고' '다음 회차의 구현 검증을 거친 뒤에 마무리한다' \
  '    - **줄이 없는 AC**: ' '    - **확인 날짜**: ' '`테스트 계획`에 그 AC의 줄이 없으면 `테스트로 못 보는 항목`에 그 AC의 `[ND]` 줄을 하나 더해' \
  '`확인` 칸에 표지를 적는다' '`이관`을 적으려고 더한 줄이라 들어가기 전 판별에서 세지 않는다' \
  '사용자 확인 날짜를 이미 적은 `[ND]` 줄은 `이관 K-<번호> · <날짜>`처럼 표지 뒤에 날짜를 남긴다' 'git-pr이 그 날짜를 PR 근거로 옮긴다' \
  '완화로 AC 문장이나 그 AC의 판정에 쓰는 `결정 사항`을 바꾸면' '마지막 교차 감사는 바뀐 기준으로 판정하지 않았다' \
  '`### 마무리`의 들어가기 전 판별에 걸려 다음 회차의 구현 검증에서 새 기준으로 다시 판정받는다' 'git-pr이 `미검증`으로 두는 규칙은 그대로 둔다'
for p in '보이는 값|  - 1단계 상태' '보이는 값|  - 2단계 상태' '보이는 값|  - 종합 판정' '보이는 값|  - 확인한 줄 수: ' \
         '권장|  - 1단계 상태: ' '권장|  - 2단계 상태: ' '권장|  - 확인한 줄 수: ' '권장|  - 반영으로 정한 발견: '; do
  awk -v it="- **${p%%|*}**: " -v l="${p#*|}" '/^- / { s = (index($0, it) == 1) } s && index($0, l) == 1 { next } { print }' "$SKILL" > "$sandbox/dn-no.md"
  assert_structure check_done_check "$sandbox/dn-no.md" fail "완료 확인 단계: ${p%%|*}의 [${p#*|  - }] 행 삭제 격추"
done
awk '/^  - 1단계 상태: 충족\(PASS\)이다\.$/ { $0 = "  - 1단계 상태: 충족(PASS)이나 부분 충족(PARTIAL)이다." } { print }' "$SKILL" > "$sandbox/dn-soft1.md"
awk '/^  - 2단계 상태: 통과\(PASS\)나 주의\(WARN\)다\.$/ { $0 = "  - 2단계 상태: 보완 필요(FAIL)여도 된다." } { print }' "$SKILL" > "$sandbox/dn-soft2.md"
add_after '  - 반영으로 정한 발견: ' '  - 종합 판정: 적합(PASS)이다.' > "$sandbox/dn-extra.md"
awk '/^- \*\*결정\*\*: / { sub(/사용자가 정하고/, "구현 AI가 정하고") } { print }' "$SKILL" > "$sandbox/dn-ai.md"
assert_structure check_done_check "$sandbox/dn-soft1.md" fail "완료 확인 단계: 1단계 상태 기준을 부분 충족까지 넓히기 격추"
assert_structure check_done_check "$sandbox/dn-soft2.md" fail "완료 확인 단계: 2단계 상태 기준을 보완 필요까지 넓히기 격추"
assert_structure check_done_check "$sandbox/dn-extra.md" fail "완료 확인 단계: 권장 기준에 다섯 번째 추가 격추"
assert_structure check_done_check "$sandbox/dn-ai.md"    fail "완료 확인 단계: 결정 주체를 구현 AI로 바꾸기 격추"
move_item '  - **넘긴 AC**: ' '### 마무리' > "$sandbox/dn-moved.md"
assert_structure check_done_check "$sandbox/dn-moved.md" fail "완료 확인 단계: 넘긴 AC 항목의 마무리 절 이동 격추"
# 완화한 AC를 4차의 문장(다시 판정받지 않고 PR에서 미검증)으로 되돌리기 (issue #145 최종 감사 5차 F-15·F-17).
DN_OLD='  - **완화한 AC**: 완화로 문장을 바꾼 AC는 마지막 교차 감사 리포트가 그 문장을 판정하지 않았으므로 PR의 완료의 정의 대조에서 `미검증`으로 보인다. git-pr이 리포트 행의 문장과 spec의 AC 문장을 견주기 때문이다.'
L="$DN_OLD" awk 'index($0, "  - **완화한 AC**: ") == 1 { $0 = ENVIRON["L"] } { print }' "$SKILL" > "$sandbox/dn-old-relax.md"
assert_structure check_done_check "$sandbox/dn-old-relax.md" fail "완료 확인 단계: 완화한 AC를 4차의 미검증 문장으로 되돌리기 격추"
# 이관 줄을 5차의 모양(비우기 규칙에만 붙인 예외)으로 되돌리기, 다른 항목으로 옮기기, 하위 항목 순서 바꾸기 (issue #145 최종 감사 6차 F-18).
awk 'index($0, "  - **이관 줄**: ") == 1 { next }
     index($0, "  - 구현 검증을 다시 받은 회차에는") == 1 { $0 = $0 " `이관` 표지를 적은 줄은 비우지 않는다." } { print }' "$SKILL" > "$sandbox/dn-old-moved.md"
assert_structure check_done_check "$sandbox/dn-old-moved.md" fail "완료 확인 단계: 이관 줄을 5차의 비우기 예외 문장으로 되돌리기 격추"
add_after '  - **이관 줄**: ' '  - `이관` 표지를 적은 줄은 비우지 않는다.' > "$sandbox/dn-both.md"
assert_structure check_done_check "$sandbox/dn-both.md" fail "완료 확인 단계: 이관 줄 정의에 5차의 예외 문장 함께 두기 격추"
move_item '  - **이관 줄**: ' '- **권장**: ' > "$sandbox/dn-mv-moved.md"
assert_structure check_done_check "$sandbox/dn-mv-moved.md" fail "완료 확인 단계: 이관 줄 항목을 확인 칸 밖으로 옮기기 격추"
awk 'index($0, "  - **이관 줄**: ") == 1 { held = $0; next } { print }
     held != "" && index($0, "  - `확인`이 빈 `[ND]` 줄과") == 1 { print held; held = "" }' "$SKILL" > "$sandbox/dn-mv-last.md"
assert_structure check_done_check "$sandbox/dn-mv-last.md" fail "완료 확인 단계: 이관 줄 항목을 확인 칸의 끝으로 옮기기 격추"

assert_structure check_finish_entry "$SKILL" pass "마무리 진입: 실제 SKILL.md 통과"
drop_cases check_finish_entry '마무리 진입' \
  '사용자가 `마무리`로 정한 뒤에만 Task N에 들어간다' '교차 감사를 받지 않는다' '전체 회귀, 색인, 충족 AC 체크, repo 고유 마무리, `--clear`, PR' \
  'Task N에서 구현을 고치면 계획 수립으로 돌아간다' '체크한 AC의 체크를 지운다' '     - **체크박스**: ' '     - **루프 기록의 결정**: ' \
  'summary `루프 기록` 마지막 행의 `결정`이 `마무리`인지 본다' '결정 전이거나 `다음 회차`' '미완료 항목으로 보여 준다' '계속 진행할지 질의한다' \
  '     - **Task N 기록**: ' '1단계의 두 검사가 모두' '이관 직전에 plan의 Task N 체크박스를 체크하고' '`PR 대기(git-pr로 생성)`' \
  '미완료를 안고 진행한 실행(중단·종료)에서는 체크하지 않는다' '행에 기록' 'PR을 만들기 직전' \
  '- **들어가기 전 판별**: ' 'Task N에 들어가기 직전에 `### 구현 검증`의 `바뀌었는지의 판별`을 같은 기준으로 다시 한다' \
  '완료 확인에서 승인한 완화와 넘긴 AC의 테스트 변경' '그 감사가 판정하지 않았기 때문이다' '바뀐 파일을 사용자에게 보여 주고' \
  '그 회차의 `결정`을 `다음 회차`로 고친 뒤 계획 수립으로 돌아간다' '세지 않는 변경만 있으면' '그대로 Task N에 들어간다'
for p in "이슈 완료 시|## 이슈 완료 시" '--clear 1단계|### `--clear`'; do
  awk -v h="${p#*|}" '/^##/ { s = ($0 == h) } s { gsub(/Task N의 미체크는 미완료로 세지 않는다/, "Task N도 체크되어야 한다") } { print }' "$SKILL" > "$sandbox/fe-n.md"
  assert_structure check_finish_entry "$sandbox/fe-n.md" fail "마무리 진입: ${p%%|*}에서 Task N 미체크를 미완료로 되돌리기 격추"
done
move_item '     - **Task N 기록**: ' '  6. **경로 참조' > "$sandbox/fe-step5.md"
move_item '     - **루프 기록의 결정**: ' '  3. **이슈 댓글' > "$sandbox/fe-step2.md"
awk '/^### `--clear`$/ { f = 1 } f && /^  5\. / { sub(/^  5\. /, "  7. "); f = 0 } { print }' "$SKILL" > "$sandbox/fe-renum.md"
assert_structure check_finish_entry "$sandbox/fe-step5.md" fail "마무리 진입: Task N 기록의 --clear 5단계 이동 격추"
assert_structure check_finish_entry "$sandbox/fe-step2.md" fail "마무리 진입: 루프 기록 결정 검사의 --clear 2단계 이동 격추"
assert_structure check_finish_entry "$sandbox/fe-renum.md" fail "마무리 진입: --clear 단계 번호 변경 격추"
move_item '- **들어가기 전 판별**: ' '### 완료 확인' > "$sandbox/fe-gate-moved.md"
assert_structure check_finish_entry "$sandbox/fe-gate-moved.md" fail "마무리 진입: 들어가기 전 판별 항목의 구현 검증 절 이동 격추"

assert_structure check_same_kind "$SKILL" pass "같은 종류 발견: 실제 SKILL.md 통과"
drop_cases check_same_kind '같은 종류 발견' \
  '- **같은 종류의 발견**: ' '지난 두 회차에 이어서 나왔으면' 'plan `설계 결정`부터 고친다' '섹션이 없으면 이때 만든다' \
  '     - **종류**: ' '`종류` 칸을 둔다' '이미 있는 이름을 그대로 쓴다' '     - **종류 기록**: ' 'summary `종류별 발견`에 적는다'
move_item '- **같은 종류의 발견**: ' '### 완료 확인' > "$sandbox/sk-moved.md"
move_item '     - **종류**: ' '  3. **처리 방향 표' > "$sandbox/sk-step2.md"
assert_structure check_same_kind "$sandbox/sk-moved.md" fail "같은 종류 발견: 규칙의 구현 검증 이동 격추"
assert_structure check_same_kind "$sandbox/sk-step2.md" fail "같은 종류 발견: 종류 칸의 --response 2단계 이동 격추"

assert_structure check_pr_feedback "$SKILL" pass "PR 뒤 피드백: 실제 SKILL.md 통과"
drop_cases check_pr_feedback 'PR 뒤 피드백' \
  'PR은 Task N에서 git-pr로 만든다' '리뷰 피드백은 git-pr-feedback으로 처리한다' '구현을 고쳤을 때 교차 감사를 다시 받을지는 사용자가 고른다' \
  'PR을 만든 뒤에는 이슈 문서를 고치지 않는다' '### PR 뒤 피드백'
swap_parts '마무리' 'PR 뒤 피드백' > "$sandbox/pf-swap.md"
awk '{ sub(/교차 감사를 다시 받을지는 사용자가 고른다/, "교차 감사를 다시 받는다") } { print }' "$SKILL" > "$sandbox/pf-always.md"
assert_structure check_pr_feedback "$sandbox/pf-swap.md"   fail "PR 뒤 피드백: 마무리와 내용 바꾸기 격추"
assert_structure check_pr_feedback "$sandbox/pf-always.md" fail "PR 뒤 피드백: 사용자 선택을 필수로 바꾸기 격추"

# --- issue-workflow 템플릿 (issue #145) --------------------------------------------
#
# `issue-workflow-template.md`는 세션이 바뀐 AI가 읽는 절차 안내다. 다섯 단계와 돌아가는 길을 아스키 그림과
# 단계 목록으로 두고, 완료 확인의 결정 주체·마무리 Task·PR 뒤 피드백을 SKILL.md의 새 절차대로 적는다.
# 그림의 줄은 ASCII와 한글뿐이고 선은 한글보다 왼쪽에만 있다(글꼴마다 한글 폭이 달라도 어긋나지 않는다).

# wf_steps <파일> → `## 진행 루프`의 번호 단계 이름을 `|`로 이어 출력
wf_steps() { loop_section "$1" | grep -E '^[0-9]+\. \*\*' | sed -E 's/^([0-9]+)\. \*\*([^*]*)\*\*.*/\1 \2/' | tr '\n' '|'; }

# wf_step <파일> <번호> → `## 진행 루프`의 그 번호 단계 (다음 들여쓰지 않은 행 전까지)
wf_step() { loop_section "$1" | awk -v n="$2. **" 'index($0, n) == 1 { s = 1; print; next } s && /^[^[:space:]]/ { exit } s'; }

# wf_drawing <파일> → `## 진행 루프`의 첫 코드 블록 본문
wf_drawing() { loop_section "$1" | awk '/^```/ { if (f) exit; f = 1; next } f'; }

# check_workflow_flow <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_workflow_flow() {
  local b c got p
  got="$(grep -E '^## ' "$1" | sed 's/^## //' | tr '\n' '|')"
  [ "$got" = '디렉토리 구조|진행 루프|작업 진행 중|이슈 완료 시|' ] || echo "절 제목 순서 [$got]"
  need_all "$(h2_section "$1" '디렉토리 구조')" '디렉토리 구조' \
    '-spec.md      ← 목표, 요구사항, 완료의 정의, 결정 사항, 변경 이력, 연관 문서' \
    '-plan.md      ← 설계 결정, 테스트 계획, 실행 Task 목록' \
    '-summary.md   ← 다음 작업, 루프 기록, 종류별 발견, Task별 수행 결과'
  got="$(wf_steps "$1")"
  [ "$got" = '1 계획 수립|2 계획 검증|3 구현|4 구현 검증|5 완료 확인|' ] || echo "진행 루프의 단계 목록 [$got]"
  b="$(loop_section "$1")"
  need_all "$b" '진행 루프' '한 번 지나는 것이 한 회차다' 'summary `루프 기록`에 한 행을' 'issue-work SKILL.md `## 진행 루프`' \
    '미커밋 변경이 있으면 커밋할지 사용자에게 묻는다' '커밋한 대상으로 다시 받을 때까지 바뀐 것으로 본다'
  need_all "$(wf_step "$1" 1)" '1단계' '없으면 쓰고' '지난 회차의 결정을 반영' '반영으로 정한 발견은 plan에 Task로 더하고' \
    '같은 종류의 발견이 지난 두 회차에 이어서 나왔으면 plan `설계 결정`부터 고친다'
  need_all "$(wf_step "$1" 2)" '2단계' 'AC·요구사항, `설계 결정`, `테스트 계획` 가운데 하나가 바뀌었으면' '계획 감사를 다시 받는다' \
    '발견을 고치는 Task를 더한 것만으로는 다시 받지 않는다'
  need_all "$(wf_step "$1" 3)" '3단계' '테스트 작성 → 실패 확인 → 테스트 커밋 → 구현 → 통과 확인 → 구현 커밋' \
    '동작을 바꾸지 않는 Task'
  need_all "$(wf_step "$1" 4)" '4단계' '지난 검증 뒤에 구현이 바뀌었으면' '사용자가 구현 모델과 다른 벤더 모델로' '교차 감사를 전체로 다시 받는다' \
    '구현 AI는 감사를 실행하지 않는다'
  need_all "$(wf_step "$1" 5)" '5단계' '감사 상태와 `테스트 계획`의 확인한 줄 수' '루프를 나갈지는 사용자가 정하고' '`결정` 칸에 적는다'
  need_one "$b" '진행 루프' '- **권장 기준**: '
  c="$(printf '%s\n' "$b" | item_block '- **권장 기준**: ')"
  need_all "$(printf '%s\n' "$c" | head -1)" '권장 기준 첫 행' '네 가지가 모두 맞으면 `마무리`, 그 밖은 `다음 회차`를 권장한다' \
    '원장 등재나 새 이슈로 넘긴 AC는 `테스트 계획`의 `확인` 칸에 `이관`을 적고 Task N 전체 회귀에서 그 줄만 뺀다' \
    '줄이 없는 AC는 `[ND]` 줄을 더해 적고, 확인 날짜를 적은 줄은 표지 뒤에 날짜를 남긴다' \
    '`이관`을 적은 칸은 뒤 회차에서도 그대로 두고 사용자가 이관을 거둘 때만 지운다' \
    '완화나 테스트 변경으로 파일이 바뀌면 아래 마무리의 들어가기 전 판별에서 다음 회차로 돌아간다'
  # 완화한 AC는 마무리 진입 판별로 다시 판정받으므로 4차의 미검증 문장을 두지 않는다 (issue #145 최종 감사 5차 F-15·F-17).
  ! printf '%s\n' "$c" | grep -qF -- '완화로 문장을 바꾼 AC는 PR에서 `미검증`으로 보인다' || echo '권장 기준에 4차의 완화한 AC 미검증 문장 남음'
  got="$(printf '%s\n' "$c" | item_names)"
  [ "$got" = '1단계 상태|2단계 상태|확인한 줄 수|반영으로 정한 발견|' ] || echo "권장 기준 목록 [$got]"
  need_one "$c" '권장 기준' '  - 1단계 상태: 충족(PASS)이다.'
  need_one "$c" '권장 기준' '  - 2단계 상태: 통과(PASS)나 주의(WARN)다.'
  need_one "$c" '권장 기준' '  - 확인한 줄 수: `테스트 계획`의 모든 줄을 확인했다.'
  need_all "$(printf '%s\n' "$c" | item_block '  - 반영으로 정한 발견: ')" '반영으로 정한 발견' '모두 닫았다' '이관이나 보류로 정한 발견은 세지 않는다'
  need_one "$b" '진행 루프' '- **마무리**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **마무리**: ')" '마무리' '사용자가 `마무리`로 정한 뒤에만 Task N에 들어간다' \
    '전체 회귀, 색인, 충족 AC 체크, repo 고유 마무리, `--clear`, PR' '교차 감사를 받지 않는다' 'Task N에서 구현을 고치면 계획 수립으로 돌아간다' \
    '들어가기 직전에 4단계의 판별을 다시 해서' '마지막 교차 감사 뒤에 바뀐 것이 있으면 그 회차의 `결정`을 `다음 회차`로 고치고 1로 돌아간다'
  b="$(h2_section "$1" '작업 진행 중')"
  need_all "$(printf '%s\n' "$b" | grep -F 'Task 0(구현 시작 게이트)')" 'Task 0 항목' 'spec `## 결정 사항`이나 plan `## 설계 결정`에 적는다' \
    '`전제 누락 없음`'
  need_all "$(printf '%s\n' "$b" | grep -F -- '/issue-<번호>-audit-report.md')" '감사 리포트 항목' 'issue-work `--response`' '항목별 결정' \
    '소스를 고치지 않는다' '반영으로 정한 발견은 다음 회차'
  c="$(h2_section "$1" '이슈 완료 시' | awk '/^1\. / { s = 1 } /^2\. / { exit } s')"
  need_all "$c" '이슈 완료 시 1단계' '`점검 완료`, Task 0, 일반 Task' 'Task N의 미체크는 미완료로 세지 않는다' \
    'summary `루프 기록` 마지막 행의 `결정`이 `마무리`인지' '`최종 audit 모델` 행에 기록' '**대신 채우지 않는다.**'
  c="$(h2_section "$1" '이슈 완료 시' | awk '/^3\. / { s = 1 } /^4\. / { exit } s')"
  need_all "$c" '이슈 완료 시 3단계' '이관 직전에' 'Task N 체크박스를 체크하고' '`PR 대기(git-pr로 생성)`'
  for p in '전제 (Assumptions)' 'Task N(교차모델' '항목별 승인 후에만 보정' '3-2 정제'; do
    grep -nF -- "$p" "$1" | sed 's/^/옛 절차 문구 남음: /' | cut -c1-90
  done
}

# 한글 음절(U+AC00~U+D7A3)의 UTF-8 바이트. 로케일에 기대지 않게 바이트로 견준다.
HG="$(printf 's/\352[\260-\277][\200-\277]//g;s/[\353\354][\200-\277][\200-\277]//g;s/\355[\200-\235][\200-\277]//g;s/\355\236[\200-\243]//g')"

# check_loop_drawing <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_loop_drawing() {
  local d got
  got="$(loop_section "$1" | grep -c '^```')"
  [ "$got" -eq 2 ] || echo "진행 루프의 코드 펜스 행 ${got}개 (기대 2개)"
  d="$(wf_drawing "$1")"
  if [ -z "$d" ]; then echo '그림 없음'; return; fi
  printf '%s\n' "$d" | LC_ALL=C sed "$HG" | LC_ALL=C grep -n '[^ -~]' | cut -d: -f1 | sed 's/^/ASCII와 한글 밖의 문자가 있는 그림 줄: /'
  printf '%s\n' "$d" | LC_ALL=C grep -n "$(printf '[\352-\355]').*[|+]" | cut -d: -f1 | sed 's/^/한글 오른쪽에 선이 있는 그림 줄: /'
  got="$(printf '%s\n' "$d" | grep -oE '[0-9]+\. .*$' | tr '\n' '|')"
  [ "$got" = '1. 계획 수립|2. 계획 검증|3. 구현|4. 구현 검증|5. 완료 확인|' ] || echo "그림의 단계 [$got]"
  # 돌아가는 선: 완료 확인 줄에서 나가 세로선으로 올라가 계획 수립 줄로 들어온다.
  printf '%s\n' "$d" | awk '
    /^  \+--> 1\. 계획 수립$/ { a++; on = 1; next }
    /^  \+--- 5\. 완료 확인$/ { z++; if (!on) bad++; on = 0; next }
    on && !/^  \|/ { bad++ }
    END { if (a != 1) print "계획 수립으로 들어오는 선 " a + 0 "개 (기대 1개)"
          if (z != 1) print "완료 확인에서 나가는 선 " z + 0 "개 (기대 1개)"
          if (bad || on) print "돌아가는 세로선이 끊김" }'
  got="$(printf '%s\n' "$d" | grep -oE '이슈 등록|1\. 계획 수립|5\. 완료 확인|다음 회차로 정하면 1로 돌아간다|Task N \(마무리\)|git-pr-feedback' | tr '\n' '|')"
  [ "$got" = '이슈 등록|1. 계획 수립|5. 완료 확인|다음 회차로 정하면 1로 돌아간다|Task N (마무리)|git-pr-feedback|' ] || echo "그림의 앞뒤 길 [$got]"
}

# check_workflow_pr <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_workflow_pr() {
  local b
  b="$(loop_section "$1")"
  need_all "$(printf '%s\n' "$b" | item_block '- **마무리**: ')" '마무리' 'PR은 Task N에서 git-pr로 만든다'
  need_one "$b" '진행 루프' '- **PR 뒤 피드백**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **PR 뒤 피드백**: ')" 'PR 뒤 피드백' '리뷰 피드백은 git-pr-feedback으로 처리한다' \
    '구현을 고쳤을 때 교차 감사를 다시 받을지는 사용자가 고른다' 'PR을 만든 뒤에는 이슈 문서를 고치지 않는다'
}

# SKILL.md용 사본 함수를 workflow 템플릿에 쓴다 (함수 안의 SKILL만 바꾼다).
wf_drop_cases() { local SKILL="$WORKFLOW_TPL"; drop_cases "$@"; }
wf_move_item()  { local SKILL="$WORKFLOW_TPL"; move_item "$@"; }
wf_drop_row()   { local SKILL="$WORKFLOW_TPL"; drop_row "$@"; }
wf_add_after()  { local SKILL="$WORKFLOW_TPL"; add_after "$@"; }

# wf_sub <원래 문구> <바꿀 문구> → 첫 자리를 바꾼 workflow 템플릿 사본
wf_sub() { A="$1" B="$2" awk '{ if (!d && (i = index($0, ENVIRON["A"]))) { $0 = substr($0, 1, i - 1) ENVIRON["B"] substr($0, i + length(ENVIRON["A"])); d = 1 } print }' "$WORKFLOW_TPL"; }

assert_structure check_workflow_flow "$WORKFLOW_TPL" pass "워크플로우 흐름: 실제 workflow 템플릿 통과"
wf_drop_cases check_workflow_flow '워크플로우 흐름' \
  '목표, 요구사항, 완료의 정의, 결정 사항, 변경 이력, 연관 문서' '설계 결정, 테스트 계획, 실행 Task 목록' '루프 기록, 종류별 발견, ' \
  '한 번 지나는 것이 한 회차다' 'summary `루프 기록`에 한 행을' '지난 회차의 결정을 반영' '반영으로 정한 발견은 plan에 Task로 더하고' \
  '미커밋 변경이 있으면 커밋할지 사용자에게 묻는다' '커밋한 대상으로 다시 받을 때까지 바뀐 것으로 본다' \
  'plan `설계 결정`부터 고친다' 'AC·요구사항, `설계 결정`, `테스트 계획` 가운데' '계획 감사를 다시 받는다' '더한 것만으로는 다시 받지 않는다' \
  '테스트 작성 → 실패 확인 → 테스트 커밋' '동작을 바꾸지 않는 Task' '지난 검증 뒤에 구현이 바뀌었으면' '구현 모델과 다른 벤더 모델로' \
  '교차 감사를 전체로 다시 받는다' '구현 AI는 감사를 실행하지 않는다' '감사 상태와 `테스트 계획`의 확인한 줄 수' '루프를 나갈지는 사용자가 정하고' \
  '네 가지가 모두 맞으면 `마무리`, 그 밖은' '이관이나 보류로 정한 발견은 세지 않는다' '사용자가 `마무리`로 정한 뒤에만' \
  '전체 회귀, 색인, 충족 AC 체크' '교차 감사를 받지 않는다' 'Task N에서 구현을 고치면 계획 수립으로' \
  'spec `## 결정 사항`이나 plan `## 설계 결정`에' '항목별 결정' '소스를 고치지 않는다' '반영으로 정한 발견은 다음 회차' \
  'Task N의 미체크는 미완료로 세지 않는다' 'summary `루프 기록` 마지막 행의 `결정`이' '**대신 채우지 않는다.**' \
  'Task N 체크박스를 체크하고' '`PR 대기(git-pr로 생성)`' \
  '`확인` 칸에 `이관`을 적고 Task N 전체 회귀에서 그 줄만 뺀다' \
  '줄이 없는 AC는 `[ND]` 줄을 더해 적고' '확인 날짜를 적은 줄은 표지 뒤에 날짜를 남긴다' \
  '`이관`을 적은 칸은 뒤 회차에서도 그대로 두고 사용자가 이관을 거둘 때만 지운다' \
  '아래 마무리의 들어가기 전 판별에서 다음 회차로 돌아간다' '들어가기 직전에 4단계의 판별을 다시 해서' \
  '그 회차의 `결정`을 `다음 회차`로 고치고 1로 돌아간다'
for p in '  - 1단계 상태: ' '  - 2단계 상태: ' '  - 확인한 줄 수: ' '  - 반영으로 정한 발견: '; do
  wf_drop_row "$p" > "$sandbox/wf-no-crit.md"
  assert_structure check_workflow_flow "$sandbox/wf-no-crit.md" fail "워크플로우 흐름: 권장 기준 [${p#  - }] 행 삭제 격추"
done
for p in 1 2 3 4 5; do
  wf_drop_row "$p. **" > "$sandbox/wf-no-step.md"
  assert_structure check_workflow_flow "$sandbox/wf-no-step.md" fail "워크플로우 흐름: ${p}단계 설명 행 삭제 격추"
done
awk '/^3\. \*\*구현\*\*/ { hold = $0; next } { print } hold != "" && /^4\. \*\*/ { print hold; hold = "" }' "$WORKFLOW_TPL" > "$sandbox/wf-swap.md"
awk '/^## 진행 루프$/ { s = 1 } s && /^## 작업 진행 중$/ { s = 0 } s { buf = buf $0 "\n"; next } /^## 이슈 완료 시$/ { printf "%s", buf } { print }' \
  "$WORKFLOW_TPL" > "$sandbox/wf-moved.md"
wf_add_after '  - 반영으로 정한 발견: ' '  - 급한 일정: 남은 발견이 있어도 나간다.' > "$sandbox/wf-extra.md"
wf_sub '루프를 나갈지는 사용자가 정하고' '루프를 나갈지는 구현 AI가 정하고' > "$sandbox/wf-ai.md"
wf_sub '충족(PASS)이다.' '충족(PASS)이나 부분 충족(PARTIAL)이다.' > "$sandbox/wf-soft.md"
wf_sub 'spec `## 결정 사항`이나 plan `## 설계 결정`에 적는다' 'spec `## 전제 (Assumptions)`에 적는다' > "$sandbox/wf-assume.md"
assert_structure check_workflow_flow "$sandbox/wf-swap.md"   fail "워크플로우 흐름: 구현과 구현 검증의 순서 바꾸기 격추"
assert_structure check_workflow_flow "$sandbox/wf-moved.md"  fail "워크플로우 흐름: 진행 루프 절의 작업 진행 중 뒤 이동 격추"
assert_structure check_workflow_flow "$sandbox/wf-extra.md"  fail "워크플로우 흐름: 권장 기준 추가 격추"
assert_structure check_workflow_flow "$sandbox/wf-ai.md"     fail "워크플로우 흐름: 결정 주체를 구현 AI로 바꾸기 격추"
assert_structure check_workflow_flow "$sandbox/wf-soft.md"   fail "워크플로우 흐름: 1단계 상태 기준을 부분 충족까지 넓히기 격추"
assert_structure check_workflow_flow "$sandbox/wf-assume.md" fail "워크플로우 흐름: Task 0 답을 옛 전제 섹션에 적기 격추"
wf_sub '완화나 테스트 변경으로 파일이 바뀌면 아래 마무리의 들어가기 전 판별에서 다음 회차로 돌아간다.' '완화로 문장을 바꾼 AC는 PR에서 `미검증`으로 보인다.' \
  > "$sandbox/wf-old-relax.md"
assert_structure check_workflow_flow "$sandbox/wf-old-relax.md" fail "워크플로우 흐름: 권장 기준을 4차의 완화한 AC 미검증 문장으로 되돌리기 격추"

# 구현 검증의 세지 않는 변경 (issue #145 최종 감사 4차 F-14): workflow 템플릿 4단계가 SKILL.md `### 구현 검증`의
# 판별 항목에 있는 이름을 모두 적고 범위는 SKILL.md로 넘긴다. 이름은 SKILL.md에서 읽으므로 한쪽만 바뀌면 걸린다.
IV_SKILL_MD="$SKILL"
IV_OLD_STEP4='4. **구현 검증**: 지난 검증 뒤에 구현이 바뀌었으면 사용자가 구현 모델과 다른 벤더 모델로 교차 감사를 전체로 다시 받는다. spec·plan의 변경(체크박스와 `확인` 칸만 바뀐 것은 빼고)과 Git이 무시하지 않는 미추적 파일도 구현이 바뀐 것으로 센다. 구현 AI는 감사를 실행하지 않는다.'

# check_workflow_iv <workflow 템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과). SKILL.md는 IV_SKILL_MD에서 읽는다.
check_workflow_iv() {
  local names n s
  names="$(loop_part "$IV_SKILL_MD" '구현 검증' | item_block '- **바뀌었는지의 판별**: ' | item_names)"
  if [ -z "$names" ]; then echo 'SKILL.md 구현 검증의 세지 않는 변경 이름 없음'; return; fi
  s="$(wf_step "$1" 4)"
  need_all "$s" '4단계' '세지 않는 변경은' '다섯이 전부' 'issue-work SKILL.md `### 구현 검증`'
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    printf '%s\n' "$s" | grep -qF -- "$n" || echo "4단계에 세지 않는 변경 [$n] 없음"
  done <<EOF
$(printf '%s' "$names" | tr '|' '\n')
EOF
  ! printf '%s\n' "$s" | grep -qF '체크박스와 `확인` 칸만 바뀐 것은 빼고' || echo '4단계에 세지 않는 변경을 일부만 적은 옛 괄호 남음'
}

assert_structure check_workflow_iv "$WORKFLOW_TPL" pass "워크플로우 흐름: 4단계의 세지 않는 변경이 SKILL.md와 같은 실제 템플릿 통과"
for n in '이슈 작업 기록' '마무리 문서' '체크박스' '`확인` 칸' '`이관` 줄'; do
  N="$n" awk 'index($0, "4. **구현 검증**") == 1 { n = ENVIRON["N"]; while ((i = index($0, n))) $0 = substr($0, 1, i - 1) substr($0, i + length(n)) } { print }' \
    "$WORKFLOW_TPL" > "$sandbox/wiv-no.md"
  assert_structure check_workflow_iv "$sandbox/wiv-no.md" fail "워크플로우 흐름: 4단계의 세지 않는 변경 [$n] 삭제 격추"
done
L="$IV_OLD_STEP4" awk 'index($0, "4. **구현 검증**") == 1 { $0 = ENVIRON["L"] } { print }' "$WORKFLOW_TPL" > "$sandbox/wiv-old.md"
assert_structure check_workflow_iv "$sandbox/wiv-old.md" fail "워크플로우 흐름: 4단계를 3차 보정 때의 일부 예외 문장으로 되돌리기 격추"
add_after '  - `이관` 줄: ' '  - 원장 항목: `.ai/70_ledger/`의 항목만 바뀐 것이다.' > "$sandbox/wiv-skill5.md"
IV_SKILL_MD="$sandbox/wiv-skill5.md"
assert_structure check_workflow_iv "$WORKFLOW_TPL" fail "워크플로우 흐름: SKILL.md에만 세지 않는 변경을 하나 더하기 격추"
IV_SKILL_MD="$SKILL"

assert_structure check_loop_drawing "$WORKFLOW_TPL" pass "루프 그림: 실제 workflow 템플릿 통과"
awk '{ if ($0 ~ / 3\. 구현$/) sub(/3\. 구현$/, "3. 구현 검증"); else if ($0 ~ / 4\. 구현 검증$/) sub(/4\. 구현 검증$/, "4. 구현"); print }' "$WORKFLOW_TPL" > "$sandbox/ld-swap.md"
awk '{ sub(/^  \+--> 1\./, "       1."); sub(/^  \+--- 5\./, "       5."); if (/^  \|  /) sub(/^  \|/, "   "); print }' "$WORKFLOW_TPL" > "$sandbox/ld-noback.md"
awk '/^  \+--- 5\./ { sub(/^  \+---/, "      ") } { print }' "$WORKFLOW_TPL" > "$sandbox/ld-noout.md"
awk '/^  \+--> 1\./ { sub(/^  \+-->/, "      ") } { print }' "$WORKFLOW_TPL" > "$sandbox/ld-noin.md"
awk '/^  \|    3\. 구현$/ { sub(/^  \|/, "   ") } { print }' "$WORKFLOW_TPL" > "$sandbox/ld-cut.md"
awk '/^  \|  / { sub(/^  \|/, "  │") } { print }' "$WORKFLOW_TPL" > "$sandbox/ld-box.md"
wf_sub '테스트 작성 -> 실패 확인' '테스트 작성 → 실패 확인' > "$sandbox/ld-arrow.md"
wf_sub 'spec, plan이 없으면' 'spec·plan이 없으면' > "$sandbox/ld-dot.md"
awk '/^  \|    3\. 구현$/ { $0 = $0 "   |" } { print }' "$WORKFLOW_TPL" > "$sandbox/ld-right.md"
awk '/^## / { f = ($0 == "## 진행 루프") } f && /^```/ { c = !c; next } f && c { next } { print }' "$WORKFLOW_TPL" > "$sandbox/ld-none.md"
awk '/^## 진행 루프$/ { s = 1 } s && /^```/ { if (c) { print; print ""; print "```"; print "두 번째"; print "```"; s = 0; next } c = 1 } { print }' "$WORKFLOW_TPL" > "$sandbox/ld-two.md"
wf_sub 'Task N (마무리)' '끝' > "$sandbox/ld-notn.md"
for kv in 'swap:단계 순서 바꾸기' 'noback:돌아가는 선 전체 삭제' 'noout:완료 확인에서 나가는 선 삭제' 'noin:계획 수립으로 들어오는 선 삭제' \
          'cut:돌아가는 세로선 한 칸 끊기' 'box:선 그리기 문자(U+2502) 넣기' 'arrow:화살표(U+2192) 넣기' 'dot:가운뎃점(U+00B7) 넣기' \
          'right:한글 오른쪽에 선 두기' 'none:그림 삭제' 'two:코드 블록 추가' 'notn:마무리로 나가는 길 삭제'; do
  assert_structure check_loop_drawing "$sandbox/ld-${kv%%:*}.md" fail "루프 그림: ${kv#*:} 격추"
done
# 사본이 다른 이유로 걸리지 않는지 본다: 문자만 바꾼 사본은 문자 위반 한 종류만 낸다.
for k in box arrow dot; do
  got="$(check_loop_drawing "$sandbox/ld-$k.md" | grep -c 'ASCII와 한글 밖의 문자')"
  if [ "$got" -ge 1 ]; then ok "루프 그림: ${k} 사본의 문자 위반 검출 격추"; else ng "루프 그림: ${k} 사본의 문자 위반 검출 격추"; fi
done

assert_structure check_workflow_pr "$WORKFLOW_TPL" pass "PR 뒤 피드백 안내: 실제 workflow 템플릿 통과"
wf_drop_cases check_workflow_pr 'PR 뒤 피드백 안내' \
  'PR은 Task N에서 git-pr로 만든다' '리뷰 피드백은 git-pr-feedback으로 처리한다' '교차 감사를 다시 받을지는 사용자가 고른다' 'PR을 만든 뒤에는 이슈 문서를 고치지 않는다'
wf_drop_row '- **PR 뒤 피드백**: ' > "$sandbox/wp-no.md"
wf_move_item '- **PR 뒤 피드백**: ' '## 이슈 완료 시' > "$sandbox/wp-moved.md"
wf_sub '교차 감사를 다시 받을지는 사용자가 고른다' '교차 감사를 다시 받는다' > "$sandbox/wp-always.md"
assert_structure check_workflow_pr "$sandbox/wp-no.md"     fail "PR 뒤 피드백 안내: 항목 삭제 격추"
assert_structure check_workflow_pr "$sandbox/wp-moved.md"  fail "PR 뒤 피드백 안내: 항목의 진행 루프 밖 이동 격추"
assert_structure check_workflow_pr "$sandbox/wp-always.md" fail "PR 뒤 피드백 안내: 사용자 선택을 필수로 바꾸기 격추"

# ── 질문 단계 정의 (#151) ───────────────────────────────────────────────
# `--create`와 3-1이 함께 따르는 질문 단계의 규칙은 SKILL.md `## 질문 단계` 한 곳에 둔다(D1).
# 정의 절은 `## 디렉토리 구조` 다음, `## 새 이슈 시작 시` 앞에 있고, 정의 문구는 그 절 밖에 0건이다.
# Task 0은 질문 단계를 따르지 않는다(D6). 확인한 사실은 두 템플릿의 `연관 문서` 자리에 형식대로 적는다(D9).

# 정의 절이 적는 규칙 문구. 절 밖 0건 검사도 이 목록을 쓴다.
Q_DEF_PHRASES=(
  '무엇을 묻는지는 각 단계가 적는다'
  '사용자만 아는 것(의도, 우선순위, 포기해도 되는 것)만 묻는다'
  '이슈 본문이나 같은 대화에서 이미 답한 것은 묻지 않는다'
  '앞 단계가 남긴 `검토 필요`는 다음 단계 질문의 입력이 된다'
  '코드·문서로 확인할 수 있는 사실은 묻지 않고 확인해서'
  '`연관 문서`에 근거 위치와 함께 적는다'
  'spec `결정 사항`과 초안 `정한 것`에는 적지 않는다'
  '질문마다 AI의 추천안과 그 이유를 함께 낸다'
  '질문 하나하나에 붙인다'
  '한 번에 묻는 질문은 5개를 넘지 않는다'
  '중요한 순서로 5개씩 나눠 묻는다'
  '질문하지 않고 물을 것이 없다는 사실을 한 줄로 알린 뒤 다음 단계로 간다'
)

# q_has <내용> <문구> → 문구가 있으면 0. pipefail 아래 grep -q의 SIGPIPE 거짓 실패를 피해 끝까지 읽는다.
q_has() { printf '%s\n' "$1" | grep -F -- "$2" > /dev/null; }

# check_q_def <SKILL 파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_def() {
  local sec p
  sec="$(h2_section "$1" '질문 단계')"
  if [ -z "$(printf '%s' "$sec" | tr -d '[:space:]-')" ]; then echo '질문 단계 정의 절 범위 없음'; return; fi
  for p in "${Q_DEF_PHRASES[@]}"; do q_has "$sec" "$p" || echo "정의 절에 [$p] 없음"; done
}

# check_q_single <SKILL 파일> [plan 템플릿] → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_single() {
  local tpl="${2:-$TEMPLATE}" n outside p t0
  n="$(grep -c '^## 질문 단계$' "$1")"
  [ "$n" -eq 1 ] || echo "정의 절 ${n}개 (기대 1개)"
  awk '/^## 디렉토리 구조$/ { d = NR } /^## 질문 단계$/ { q = NR } /^## 새 이슈 시작 시$/ { s = NR }
       END { if (!(d && q && s && d < q && q < s)) print "정의 절 위치가 디렉토리 구조와 새 이슈 시작 시 사이가 아님" }' "$1"
  outside="$(awk '/^## / { f = ($0 == "## 질문 단계") } !f' "$1")"
  for p in "${Q_DEF_PHRASES[@]}"; do q_has "$outside" "$p" && echo "정의 절 밖에 [$p] 있음"; done
  t0="$(h2_section "$1" '작업 진행 중' | item_block '- 구현 착수 전 **Task 0(구현 시작 게이트)**')"
  [ -n "$t0" ] || echo '작업 진행 중의 Task 0 항목 없음'
  q_has "$t0" '질문 단계' && echo '작업 진행 중의 Task 0 항목에 질문 단계 있음'
  t0="$(awk '/^### Task 0 / { f = 1; print; next } f && /^### / { exit } f' "$tpl")"
  [ -n "$t0" ] || echo 'plan 템플릿 Task 0 블록 없음'
  q_has "$t0" '질문 단계' && echo 'plan 템플릿 Task 0 블록에 질문 단계 있음'
  return 0
}

# q_tpl_comment <파일> <구간 시작 정규식> <구간 끝 정규식> → 그 구간 안 HTML 주석의 줄
q_tpl_comment() {
  awk -v a="$2" -v b="$3" '$0 ~ a { f = 1; next } f && $0 ~ b { exit }
    f && /<!--/ { c = 1 } f && c { print } f && /-->/ { c = 0 }' "$1"
}

# check_q_tpl <spec 템플릿> <이슈 본문 템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_tpl() {
  local c
  c="$(q_tpl_comment "$1" '^## 연관 문서$' '^## ')"
  [ -n "$c" ] || echo 'spec 템플릿 연관 문서 주석 없음'
  q_has "$c" '| <문서나 위치> | 확인한 사실: <사실> |' || echo 'spec 템플릿 연관 문서 주석에 확인한 사실 행 형식 없음'
  # 이슈 본문 템플릿: `<summary>연관 문서</summary>` 앞의 마지막 주석(접기 3개 위 주석)
  c="$(awk '/<!--/ { c = 1; buf = "" } c { buf = buf $0 "\n" } /-->/ { c = 0 }
            /^<summary>연관 문서<\/summary>$/ { printf "%s", buf; exit }' "$2")"
  [ -n "$c" ] || echo '이슈 본문 템플릿 접기 위 주석 없음'
  q_has "$c" '- <경로나 위치>: 확인한 사실: <사실>' || echo '이슈 본문 템플릿 접기 위 주석에 확인한 사실 항목 형식 없음'
  q_has "$c" '접기 3개' || echo '이슈 본문 템플릿 접기 위 주석이 접기 3개 주석이 아님'
  q_has "$(cat "$2")" '- <경로나 링크>' || echo '이슈 본문 템플릿 연관 문서 접기의 기존 자리 없음'
  return 0
}

assert_structure check_q_def    "$SKILL" pass "질문 단계 정의: 실제 SKILL.md 통과"
QD_N=0
for p in "${Q_DEF_PHRASES[@]}"; do
  QD_N=$((QD_N + 1))
  drop_literal "$SKILL" "$p" > "$sandbox/qd-drop-$QD_N.md"
  assert_structure check_q_def "$sandbox/qd-drop-$QD_N.md" fail "질문 단계 정의: [$p] 삭제 격추"
done
awk '!/^## 질문 단계$/' "$SKILL" > "$sandbox/qd-no-head.md"
assert_structure check_q_def "$sandbox/qd-no-head.md" fail "질문 단계 정의: 절 제목 삭제 격추"

assert_structure check_q_single "$SKILL" pass "질문 단계 정의 한 곳: 실제 SKILL.md 통과"
awk '{ print } /^### `--create`$/ { print ""; print "- **상한**: 한 번에 묻는 질문은 5개를 넘지 않는다." }' "$SKILL" > "$sandbox/qs-dup-create.md"
awk '{ print } /^## 새 이슈 시작 시$/ { print ""; print "질문마다 AI의 추천안과 그 이유를 함께 낸다." }' "$SKILL" > "$sandbox/qs-dup-start.md"
awk 'index($0, "- 구현 착수 전 **Task 0(구현 시작 게이트)**") == 1 { $0 = $0 " 질문은 `## 질문 단계`를 따른다." } { print }' "$SKILL" > "$sandbox/qs-t0-skill.md"
awk '/^### Task 0 / { f = 1 } f && /^- \*\*목표\*\*:/ { $0 = $0 " 질의는 질문 단계를 따른다."; f = 0 } { print }' "$TEMPLATE" > "$sandbox/qs-t0-tpl.md"
awk '/^## 질문 단계$/ { f = 1 } f && /^## / && $0 != "## 질문 단계" { f = 0 } f { buf = buf $0 "\n"; next } { print } END { printf "%s", buf }' "$SKILL" > "$sandbox/qs-moved-end.md"
awk '{ print } /^## 질문 단계$/ && !d { d = 1; print ""; print "## 질문 단계"; print "" }' "$SKILL" > "$sandbox/qs-two-head.md"
assert_structure check_q_single "$sandbox/qs-dup-create.md" fail "질문 단계 정의 한 곳: 정의 문구를 --create에 복제 격추"
assert_structure check_q_single "$sandbox/qs-dup-start.md"  fail "질문 단계 정의 한 곳: 정의 문구를 새 이슈 시작 시에 복제 격추"
assert_structure check_q_single "$sandbox/qs-t0-skill.md"   fail "질문 단계 정의 한 곳: 작업 진행 중 Task 0 항목에 참조 추가 격추"
out="$(check_q_single "$SKILL" "$sandbox/qs-t0-tpl.md")"
if [ -n "$out" ]; then ok "질문 단계 정의 한 곳: plan 템플릿 Task 0 블록에 참조 추가 격추 (위반 검출)"; else ng "질문 단계 정의 한 곳: plan 템플릿 Task 0 블록에 참조 추가 격추 (기대 >0건, 실제 0건)"; fi
assert_structure check_q_single "$sandbox/qs-moved-end.md"  fail "질문 단계 정의 한 곳: 정의 절을 파일 끝으로 이동 격추"
assert_structure check_q_single "$sandbox/qs-two-head.md"   fail "질문 단계 정의 한 곳: 정의 절 제목 중복 격추"

# check_q_tpl_spec·check_q_tpl_body <파일> → 한쪽 템플릿만 사본으로 바꿔 검사한다 (assert_structure용 1인자 감싸기)
check_q_tpl_spec() { check_q_tpl "$1" "$BODY_TPL"; }
check_q_tpl_body() { check_q_tpl "$SPEC_TPL" "$1"; }
assert_structure check_q_tpl_spec "$SPEC_TPL" pass "질문 단계 템플릿: 실제 spec·이슈 본문 템플릿 통과"
drop_literal "$SPEC_TPL" '| <문서나 위치> | 확인한 사실: <사실> |' > "$sandbox/qt-spec-drop.md"
awk '/^## 연관 문서$/ { f = 1 } f && /<!--/ { c = 1 } c && index($0, "확인한 사실: <사실>") { held = $0; next } f && /-->/ { c = 0 }
     { print } END { if (held) print held }' "$SPEC_TPL" > "$sandbox/qt-spec-out.md"
drop_literal "$BODY_TPL" '- <경로나 위치>: 확인한 사실: <사실>' > "$sandbox/qt-body-drop.md"
awk 'index($0, "- <경로나 위치>: 확인한 사실: <사실>") { held = $0; next } { print }
     END { if (held) { print ""; print held } }' "$BODY_TPL" > "$sandbox/qt-body-moved.md"
assert_structure check_q_tpl_spec "$sandbox/qt-spec-drop.md"  fail "질문 단계 템플릿: spec 템플릿 확인한 사실 행 형식 삭제 격추"
assert_structure check_q_tpl_spec "$sandbox/qt-spec-out.md"   fail "질문 단계 템플릿: spec 템플릿 행 형식을 주석 밖으로 이동 격추"
assert_structure check_q_tpl_body "$sandbox/qt-body-drop.md"  fail "질문 단계 템플릿: 이슈 본문 템플릿 확인한 사실 항목 형식 삭제 격추"
assert_structure check_q_tpl_body "$sandbox/qt-body-moved.md" fail "질문 단계 템플릿: 이슈 본문 템플릿 항목 형식을 접기 위 주석 밖으로 이동 격추"

# ── 질문 단계 --create (#151) ───────────────────────────────────────────
# `--create`의 첫 동작 단계가 `**되말하기와 질문**`이고, 초안 작성 단계보다 앞에 있다(AC1, D8).
# 그 단계 범위(다음 번호 단계 전까지)에 되말하기·질문 문구(AC1, D2), 답의 기록 자리(AC5), 일부만 답했을 때의 처리(D11)가 있다.

# 되말하기와 질문 단계가 적는 문구
Q_CR_PHRASES=(
  '초안 파일을 쓰기 전에'
  '무엇을, 왜, 무엇은 하지 않는지'
  '2~3문장'
  '되말한 뒤 `## 질문 단계`대로'
  '왜 하는지, 범위 경계, 완료를 무엇으로 판정할지'
  '답을 처리한 뒤에 초안 작성으로 넘어간다'
  '답한 것은 초안 `정한 것`에'
  '답하지 않은 것은 `검토 필요`에 적는다'
  '다시 묻지 않고 다음 순서의 질문을 이어 묻는다'
  '마지막 묶음까지 물은 뒤 답이 없는 질문을 `검토 필요`에 적는다'
  '그만 묻자고 하면 아직 묻지 않은 질문도 `검토 필요`에 적는다'
)

# check_q_create <SKILL 파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_create() {
  local sec first st p
  sec="$(awk '/^### `--create`$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1")"
  if [ -z "$(printf '%s' "$sec" | tr -d '[:space:]')" ]; then echo '--create 절 범위 없음'; return; fi
  first="$(printf '%s\n' "$sec" | grep -E '^  [0-9]+\. \*\*' | head -n 1 | sed -E 's/^  [0-9]+\. (\*\*[^*]+\*\*).*/\1/')"
  [ "$first" = '**되말하기와 질문**' ] || echo "첫 동작 단계 [$first] (기대 **되말하기와 질문**)"
  printf '%s\n' "$sec" | awk '/^  [0-9]+\. \*\*되말하기와 질문\*\*/ { q = NR } /^  [0-9]+\. \*\*초안 작성\*\*/ { d = NR }
    END { if (!(q && d && q < d)) print "되말하기와 질문 단계가 초안 작성 단계 앞에 없음" }'
  st="$(printf '%s\n' "$sec" | awk '/^  [0-9]+\. \*\*되말하기와 질문\*\*/ { s = 1; print; next } s && /^  [0-9]+\. / { exit } s')"
  if [ -z "$st" ]; then echo '되말하기와 질문 단계 범위 없음'; return; fi
  for p in "${Q_CR_PHRASES[@]}"; do q_has "$st" "$p" || echo "되말하기와 질문 단계에 [$p] 없음"; done
}

assert_structure check_q_create "$SKILL" pass "질문 단계 --create: 실제 SKILL.md 통과"
QC_N=0
for p in "${Q_CR_PHRASES[@]}"; do
  QC_N=$((QC_N + 1))
  drop_literal "$SKILL" "$p" > "$sandbox/qc-drop-$QC_N.md"
  variant_differs "$SKILL" "$sandbox/qc-drop-$QC_N.md" "질문 단계 --create 사전 점검: [$p] 삭제"
  assert_structure check_q_create "$sandbox/qc-drop-$QC_N.md" fail "질문 단계 --create: [$p] 삭제 격추"
done
# 되말하기와 질문 단계 블록(하위 항목 포함)을 초안 작성 단계 뒤, 요약 제시 단계 앞으로 옮긴다.
awk '/^### `--create`$/ { f = 1 } f && /^  [0-9]+\. \*\*되말하기와 질문\*\*/ { h = 1 }
     h && /^  [0-9]+\. / && !/\*\*되말하기와 질문\*\*/ { h = 0 }
     h { buf = buf $0 "\n"; next }
     f && /^  [0-9]+\. \*\*요약 제시\*\*/ && buf != "" { printf "%s", buf; buf = "" }
     { print }' "$SKILL" > "$sandbox/qc-after-draft.md"
variant_differs "$SKILL" "$sandbox/qc-after-draft.md" "질문 단계 --create 사전 점검: 초안 작성 뒤 이동"
assert_structure check_q_create "$sandbox/qc-after-draft.md" fail "질문 단계 --create: 단계를 초안 작성 뒤로 이동 격추"

# ── 질문 단계 3-1·3-2 (#151) ────────────────────────────────────────────
# 3-1 범위(`3-1. 승인 전` 행부터 `3-2. 승인 후` 행 앞까지)에 spec 전 질문 단계 문구가 있다(AC2, D2, D3, D10, D11, D12).
# 3-2 `결정 사항` 항목에 3-1 답의 기록 기준이 있다(AC5, D12). spec 템플릿 `결정 사항` 주석은 그 기준을 가리키고
# 옛 지시 문장을 남기지 않는다. 기준 문장은 SKILL.md 3-2 한 곳에만 둔다.

Q_31_REF='spec 파일을 쓰기 전에 `## 질문 단계`를 거친다.'
Q_31_PHRASES=(
  "$Q_31_REF"
  '이슈 본문 `검토 필요` 항목'
  '본문이 정하지 않은 해석의 갈림길'
  '`--create`가 같은 대화에서 받은 답'
  '이미 답한 것으로 본다'
  '답이 없는 질문은 다음 묶음에 먼저 넣고'
  '추천안대로 하라는 답도 답으로 본다'
  '답을 모두 받은 뒤 spec을 쓴다'
  '이슈 본문에 없는 결과를 더하는 답은'
  '이슈 본문에 근거가 없는 요구사항으로 따로 표시한다'
  '이슈 본문에 없는 결과만 요구사항으로 쓰되'
  '같은 답 가운데 이슈 본문 범위 안의 해석은 요구사항에 넣지 않고 3-2에서 `결정 사항`에 옮긴다'
)
Q_32_PHRASES=(
  '이슈 본문의 `정한 것`'
  '사용자가 답한 `검토 필요`'
  '3-1 질문 단계에서 받은 답'
  '내용 단위로 나눠'
  '이슈 본문 범위 안의 해석만'
  '3-1 승인에서 확정된 R에만 반영'
  '제외된 내용은 `결정 사항`에 적지 않는다'
)
Q_TPL_DEC_REF='3-2의 `결정 사항` 기준을 따른다'
Q_TPL_DEC_OLD='사용자가 답한 `검토 필요`를 옮겨 적고'

# check_q_31 <SKILL 파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_31() {
  local sec p
  sec="$(group_skill_31 "$1")"
  if [ -z "$(printf '%s' "$sec" | tr -d '[:space:]')" ]; then echo '3-1 범위 없음'; return; fi
  for p in "${Q_31_PHRASES[@]}"; do q_has "$sec" "$p" || echo "3-1에 [$p] 없음"; done
}

# check_q_32 <SKILL 파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_32() {
  local blk p
  blk="$(start_32 "$1" | item_block '     - **결정 사항**: ')"
  if [ -z "$blk" ]; then echo '3-2 결정 사항 항목 없음'; return; fi
  for p in "${Q_32_PHRASES[@]}"; do q_has "$blk" "$p" || echo "3-2 결정 사항 항목에 [$p] 없음"; done
}

# check_q_32_tpl <spec 템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_32_tpl() {
  local c
  c="$(q_tpl_comment "$1" '^## 결정 사항' '^## ')"
  if [ -z "$c" ]; then echo 'spec 템플릿 결정 사항 주석 없음'; return; fi
  q_has "$c" "$Q_TPL_DEC_REF" || echo "spec 템플릿 결정 사항 주석에 [$Q_TPL_DEC_REF] 없음"
  q_has "$(cat "$1")" "$Q_TPL_DEC_OLD" && echo "spec 템플릿에 옛 문장 [$Q_TPL_DEC_OLD] 남음"
  return 0
}

assert_structure check_q_31 "$SKILL" pass "질문 단계 3-1: 실제 SKILL.md 통과"
Q31_N=0
for p in "${Q_31_PHRASES[@]}"; do
  Q31_N=$((Q31_N + 1))
  drop_literal "$SKILL" "$p" > "$sandbox/q31-drop-$Q31_N.md"
  variant_differs "$SKILL" "$sandbox/q31-drop-$Q31_N.md" "질문 단계 3-1 사전 점검: [$p] 삭제"
  assert_structure check_q_31 "$sandbox/q31-drop-$Q31_N.md" fail "질문 단계 3-1: [$p] 삭제 격추"
done
# 참조 문장을 3-1 행에서 빼 3-2 행 끝에 붙인다.
awk -v r="$Q_31_REF" 'index($0, "   - **3-1. 승인 전") == 1 && (i = index($0, r)) { $0 = substr($0, 1, i - 1) substr($0, i + length(r)) }
     index($0, "   - **3-2. 승인 후") == 1 { $0 = $0 " " r } { print }' "$SKILL" > "$sandbox/q31-moved-32.md"
variant_differs "$SKILL" "$sandbox/q31-moved-32.md" "질문 단계 3-1 사전 점검: 참조 문장 3-2 이동"
assert_structure check_q_31 "$sandbox/q31-moved-32.md" fail "질문 단계 3-1: 참조 문장을 3-2로 이동 격추"

assert_structure check_q_32 "$SKILL" pass "질문 단계 3-2: 실제 SKILL.md 통과"
Q32_N=0
for p in "${Q_32_PHRASES[@]}"; do
  Q32_N=$((Q32_N + 1))
  drop_literal "$SKILL" "$p" > "$sandbox/q32-drop-$Q32_N.md"
  variant_differs "$SKILL" "$sandbox/q32-drop-$Q32_N.md" "질문 단계 3-2 사전 점검: [$p] 삭제"
  assert_structure check_q_32 "$sandbox/q32-drop-$Q32_N.md" fail "질문 단계 3-2: [$p] 삭제 격추"
done

assert_structure check_q_32_tpl "$SPEC_TPL" pass "질문 단계 3-2 템플릿: 실제 spec 템플릿 통과"
drop_literal "$SPEC_TPL" "$Q_TPL_DEC_REF" > "$sandbox/q32t-drop.md"
# 옛 문장 복원: 결정 사항 주석 첫 줄을 #151 전의 문장으로 되돌린다.
awk '/^## 결정 사항/ { f = 1 } f && index($0, "요구사항을 어떻게 풀지 정한 제품·도메인 결정을 적는 자리다.") == 1 {
       $0 = "요구사항을 어떻게 풀지 정한 제품·도메인 결정을 적는 자리다. 이슈 본문의 `정한 것`과 사용자가 답한 `검토 필요`를 옮겨 적고, 계획을 쓰며 정한 것을 더한다."; f = 0 }
     { print }' "$SPEC_TPL" > "$sandbox/q32t-old.md"
variant_differs "$SPEC_TPL" "$sandbox/q32t-drop.md" "질문 단계 3-2 템플릿 사전 점검: 참조 구절 삭제"
variant_differs "$SPEC_TPL" "$sandbox/q32t-old.md"  "질문 단계 3-2 템플릿 사전 점검: 옛 문장 복원"
assert_structure check_q_32_tpl "$sandbox/q32t-drop.md" fail "질문 단계 3-2 템플릿: 참조 구절 삭제 격추"
assert_structure check_q_32_tpl "$sandbox/q32t-old.md"  fail "질문 단계 3-2 템플릿: 옛 문장 복원 격추"

# ── 질문 단계 문장 목록 (#151) ──────────────────────────────────────────
# 질문 단계 조항 4곳은 문장 전체를 닫힌 목록으로 검사한다(최종 감사 2차 F-4, K-0058, 계획 감사 7차 F-12).
# 범위: 정의 절 전체, `--create` 1단계(하위 항목 포함), 3-1 머리 행 한 줄, 3-2 `결정 사항` 항목. 이 4곳이 전부다.
# 범위를 문장으로 나눈 목록이 기대 문장 목록과 순서까지 같아야 통과한다. 정렬하지 않는다: 절차 문서는 문장 순서가 곧 선후다.
# 줄마다 `. `와 줄 끝에서 나누고, 목록 표지와 굵은 이름표는 그 줄의 첫 문장에 붙인다. 빈 줄과 `---` 줄은 세지 않는다(K-0060).
# 이 범위의 문장을 고치면 아래 배열도 함께 고친다. 배열을 고치는 것은 커밋한 테스트의 기대값 변경이라 변경 통제를 따른다.

Q_DEF_SENTENCES=(
  '`--create`와 "새 이슈 시작 시" 3-1은 초안이나 spec을 쓰기 전에 이 단계를 거쳐 사용자와 이해를 맞춘다.'
  '아래는 두 단계에 같은 규칙이며, 무엇을 묻는지는 각 단계가 적는다.'
  '- **묻는 것**: 사용자만 아는 것(의도, 우선순위, 포기해도 되는 것)만 묻는다.'
  '- **이미 답한 것**: 이슈 본문이나 같은 대화에서 이미 답한 것은 묻지 않는다.'
  '앞 단계가 남긴 `검토 필요`는 다음 단계 질문의 입력이 된다.'
  '- **확인할 수 있는 사실**: 코드·문서로 확인할 수 있는 사실은 묻지 않고 확인해서 `연관 문서`에 근거 위치와 함께 적는다.'
  'spec은 `연관 문서` 표에, 이슈 본문 초안은 `연관 문서` 접기에 템플릿 주석의 형식으로 적는다.'
  'spec `결정 사항`과 초안 `정한 것`에는 적지 않는다.'
  '- **추천안**: 질문마다 AI의 추천안과 그 이유를 함께 낸다.'
  '여러 질문을 한 번에 물을 때도 질문 하나하나에 붙인다.'
  '- **상한**: 한 번에 묻는 질문은 5개를 넘지 않는다.'
  '물을 것이 5개를 넘으면 중요한 순서로 5개씩 나눠 묻는다.'
  '- **물을 것이 없을 때**: 질문하지 않고 물을 것이 없다는 사실을 한 줄로 알린 뒤 다음 단계로 간다.'
)
Q_CR_SENTENCES=(
  '1. **되말하기와 질문**: 초안 파일을 쓰기 전에 대화에서 정한 작업을 무엇을, 왜, 무엇은 하지 않는지로 나눠 2~3문장으로 되말한다.'
  '되말한 뒤 `## 질문 단계`대로 왜 하는지, 범위 경계, 완료를 무엇으로 판정할지 가운데 모호한 것을 묻고, 답을 처리한 뒤에 초안 작성으로 넘어간다.'
  '- **답의 기록**: 답한 것은 초안 `정한 것`에, 답하지 않은 것은 `검토 필요`에 적는다.'
  '- **답이 없는 질문**: 다시 묻지 않고 다음 순서의 질문을 이어 묻는다.'
  '마지막 묶음까지 물은 뒤 답이 없는 질문을 `검토 필요`에 적는다.'
  '사용자가 그만 묻자고 하면 아직 묻지 않은 질문도 `검토 필요`에 적는다.'
)
Q_31_SENTENCES=(
  '- **3-1. 승인 전 (요구사항까지)**: spec 파일을 쓰기 전에 `## 질문 단계`를 거친다.'
  '묻는 대상은 이슈 본문 `검토 필요` 항목과 본문이 정하지 않은 해석의 갈림길이다.'
  '`--create`가 같은 대화에서 받은 답, 이슈 본문 `정한 것`, 이슈 본문의 다른 문단에서 이미 정한 범위는 이미 답한 것으로 본다.'
  '답이 없는 질문은 다음 묶음에 먼저 넣고 남은 자리를 다음 순서의 질문으로 채워 5개까지 묻는다.'
  '추천안대로 하라는 답도 답으로 본다.'
  '모든 질문에 답이 나올 때까지 이를 되풀이하고, 답을 모두 받은 뒤 spec을 쓴다.'
  '이슈 본문에 없는 결과를 더하는 답은 내용 단위로 나눠, 이슈 본문에 없는 결과만 요구사항으로 쓰되 이슈 본문에 근거가 없는 요구사항으로 따로 표시한다(아래 승인 요청의 따로 표시 규칙).'
  '같은 답 가운데 이슈 본문 범위 안의 해석은 요구사항에 넣지 않고 3-2에서 `결정 사항`에 옮긴다.'
  'spec 템플릿의 목표·요구사항(포함·제외)·연관 문서 후보까지 쓴다.'
  '요구사항은 이슈 본문의 묶음 제목과 문장을 그대로 옮긴다.'
  '연관 문서 후보는 `.ai/30_contract/index.md`, `.ai/40_domain/index.md`, `.ai/50_adr/index.md`를 훑어 제안한다.'
  '쓴 뒤 사용자에게 **승인**을 요청한다.'
)
Q_32_SENTENCES=(
  '- **결정 사항**: 이슈 본문의 `정한 것`은 `- D<n> <이름>: <내용>` 행으로 옮긴다.'
  '사용자가 답한 `검토 필요`와 3-1 질문 단계에서 받은 답은 내용 단위로 나눠 이슈 본문 범위 안의 해석만 같은 형식으로 옮긴다.'
  '이슈 본문에 없는 결과를 더하는 내용은 3-1 승인에서 확정된 R에만 반영하고, 제외된 내용은 `결정 사항`에 적지 않는다.'
  '계획을 쓰며 정한 제품·도메인 결정을 더한다.'
  '적을 결정이 없으면 섹션을 두지 않는다.'
)

# q_split_sentences → 표준 입력의 범위를 한 줄에 한 문장으로 나눠 출력
q_split_sentences() {
  awk '{
    sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "")
    if ($0 == "" || $0 == "---") next
    pre = ""
    if (match($0, /^(- |[0-9]+\. )/)) { pre = substr($0, 1, RLENGTH); $0 = substr($0, RLENGTH + 1) }
    if (match($0, /^\*\*[^*]+\*\*: /)) { pre = pre substr($0, 1, RLENGTH); $0 = substr($0, RLENGTH + 1) }
    sub(/^[ \t]+/, "")
    first = 1
    while ((i = index($0, ". "))) {
      s = substr($0, 1, i); if (first) { s = pre s; first = 0 }
      print s; $0 = substr($0, i + 2); sub(/^[ \t]+/, "")
    }
    if ($0 != "" || first) { if (first) $0 = pre $0; print }
  }'
}

# q_sent_range <범위 이름> <범위 내용> <기대 문장…> → 기대 목록과 다른 점을 한 줄씩 출력
q_sent_range() {
  local name="$1" body="$2"
  shift 2
  if [ -z "$(printf '%s' "$body" | tr -d '[:space:]-')" ]; then echo "$name 범위 없음"; return; fi
  # 앞 입력은 기대 문장, `p=1` 뒤 입력은 실제 문장
  awk -v n="$name" '
    !p { e[++ne] = $0; ce[$0]++; next }
    { a[++na] = $0; ca[$0]++ }
    END {
      bad = 0
      for (k in ce) {
        if (!(k in ca)) { print n "에 기대 문장 없음: [" k "]"; bad = 1 }
        else if (ca[k] != ce[k]) { print n "에 기대 문장 " ca[k] "번 나옴 (기대 " ce[k] "번): [" k "]"; bad = 1 }
      }
      for (k in ca) if (!(k in ce)) { print n "에 목록 밖 문장: [" k "]"; bad = 1 }
      if (!bad) for (i = 1; i <= ne; i++) if (e[i] != a[i]) { print n "의 문장 순서가 다름: " i "번째 [" a[i] "] (기대 [" e[i] "])"; break }
    }' <(printf '%s\n' "$@") p=1 <(printf '%s\n' "$body" | q_split_sentences)
}

# check_q_sentences <SKILL 파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_q_sentences() {
  local cr
  q_sent_range '정의 절' "$(h2_section "$1" '질문 단계')" "${Q_DEF_SENTENCES[@]}"
  cr="$(awk '/^### `--create`$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1" |
        awk '/^  [0-9]+\. \*\*되말하기와 질문\*\*/ { s = 1; print; next } s && /^  [0-9]+\. / { exit } s')"
  q_sent_range '--create 1단계' "$cr" "${Q_CR_SENTENCES[@]}"
  q_sent_range '3-1 머리 행' "$(awk 'index($0, "   - **3-1. 승인 전") == 1' "$1")" "${Q_31_SENTENCES[@]}"
  q_sent_range '3-2 결정 사항' "$(start_32 "$1" | item_block '     - **결정 사항**: ')" "${Q_32_SENTENCES[@]}"
}

# q_sent_body <문장> → 목록 표지와 굵은 이름표를 뗀 문장 본문
q_sent_body() { printf '%s\n' "$1" | sed -E 's/^(- |[0-9]+\. )//; s/^\*\*[^*]+\*\*: //'; }

# sub_literal <파일> <찾을 문자열> <바꿀 문자열> → 정규식 해석 없이 모든 출현을 바꾼 사본을 표준 출력으로
sub_literal() {
  awk -v a="$2" -v b="$3" '{ o = ""; while ((i = index($0, a))) { o = o substr($0, 1, i - 1) b; $0 = substr($0, i + length(a)) } print o $0 }' "$1"
}

# swap_literal <파일> <문자열 A> <문자열 B> → A와 B를 맞바꾼 사본을 표준 출력으로
swap_literal() {
  sub_literal "$1" "$2" '@@Q_SWAP@@' | sub_literal /dev/stdin "$3" "$2" | sub_literal /dev/stdin '@@Q_SWAP@@' "$3"
}

# q_sent_cases <키> <범위 이름> <기대 문장…> → 문장 삭제·글자 추가·인접 문장 교환·목록 밖 문장 추가 변형의 격추 케이스
q_sent_cases() {
  local key="$1" label="$2" i n b nb v
  shift 2
  local s=("$@")
  for ((i = 0; i < ${#s[@]}; i++)); do
    n=$((i + 1))
    b="$(q_sent_body "${s[$i]}")"
    v="$sandbox/qsl-$key-drop-$n.md"
    drop_literal "$SKILL" "$b" > "$v"
    variant_differs "$SKILL" "$v" "질문 단계 문장 목록 사전 점검: $label ${n}번째 문장 삭제"
    assert_structure check_q_sentences "$v" fail "질문 단계 문장 목록: $label ${n}번째 문장 삭제 격추"
    v="$sandbox/qsl-$key-char-$n.md"
    sub_literal "$SKILL" "$b" "${b%.}가." > "$v"
    variant_differs "$SKILL" "$v" "질문 단계 문장 목록 사전 점검: $label ${n}번째 문장 글자 추가"
    assert_structure check_q_sentences "$v" fail "질문 단계 문장 목록: $label ${n}번째 문장 글자 추가 격추"
    if [ "$n" -lt "${#s[@]}" ]; then
      nb="$(q_sent_body "${s[$n]}")"
      v="$sandbox/qsl-$key-swap-$n.md"
      swap_literal "$SKILL" "$b" "$nb" > "$v"
      variant_differs "$SKILL" "$v" "질문 단계 문장 목록 사전 점검: $label ${n}·$((n + 1))번째 문장 교환"
      assert_structure check_q_sentences "$v" fail "질문 단계 문장 목록: $label ${n}·$((n + 1))번째 문장 교환 격추"
    fi
  done
  v="$sandbox/qsl-$key-extra.md"
  sub_literal "$SKILL" "$b" "$b 목록 밖 문장을 더한다." > "$v"
  variant_differs "$SKILL" "$v" "질문 단계 문장 목록 사전 점검: $label 끝에 목록 밖 문장 추가"
  assert_structure check_q_sentences "$v" fail "질문 단계 문장 목록: $label 끝에 목록 밖 문장 추가 격추"
}

assert_structure check_q_sentences "$SKILL" pass "질문 단계 문장 목록: 실제 SKILL.md 통과"
q_sent_cases def '정의 절'          "${Q_DEF_SENTENCES[@]}"
q_sent_cases cr  '--create 1단계'   "${Q_CR_SENTENCES[@]}"
q_sent_cases 31  '3-1 머리 행'      "${Q_31_SENTENCES[@]}"
q_sent_cases 32  '3-2 결정 사항'    "${Q_32_SENTENCES[@]}"

# 감사가 보인 재현 변형
sub_literal "$SKILL" '가운데 모호한 것을 묻고' '가운데 모호한 것은 묻지 않고,' > "$sandbox/qsl-k0058.md"
sub_literal "$SKILL" '5개까지 묻는다' '6개까지 묻는다' > "$sandbox/qsl-f4-six.md"
drop_literal "$SKILL" '남은 자리를 다음 순서의 질문으로 채워 ' > "$sandbox/qsl-f4-fill.md"
swap_literal "$SKILL" '모든 질문에 답이 나올 때까지 이를 되풀이하고, 답을 모두 받은 뒤 spec을 쓴다.' \
  'spec 템플릿의 목표·요구사항(포함·제외)·연관 문서 후보까지 쓴다.' > "$sandbox/qsl-f12-swap.md"
for v in k0058:'K-0058 모호점을 묻지 않음' f4-six:'F-4 상한 6개' f4-fill:'F-4 빈자리 채우기 삭제' f12-swap:'F-12 답 완료와 spec 작성 교환'; do
  variant_differs "$SKILL" "$sandbox/qsl-${v%%:*}.md" "질문 단계 문장 목록 사전 점검: ${v#*:}"
  assert_structure check_q_sentences "$sandbox/qsl-${v%%:*}.md" fail "질문 단계 문장 목록: ${v#*:} 격추"
done

# ── --create 단계 번호 참조 (#151) ──────────────────────────────────────
# 다른 자리가 `--create` 단계를 번호로 가리키면 그 번호는 단계 이름의 실제 번호와 맞아야 한다(K-0059).
# 참조 자리는 아래 3곳이 전부다. SKILL.md 전체의 `` `--create` <n>단계 `` 출현은 뒤의 둘뿐이고,
# `--create` 절 안의 `<n>단계` 출현은 승인 단계의 한 곳뿐이다(`**시작 질의**` 단계는 "새 이슈 시작 시"의 단계를 가리켜 세지 않는다).
#   - `--create` 승인 단계의 "<n>단계 요약 제시부터" → `**요약 제시**`
#   - "새 이슈 시작 시" 6단계 `대상 저장소`의 "`--create` <n>단계의 대상 저장소 규칙" → `**승인**`
#   - 같은 줄의 "`--create` <n>단계와 같은 조건으로 GitHub MCP" → `**등록**`

# cr_step_num <--create 절 내용> <단계 이름> → `  <n>. **<단계 이름>**` 행의 번호 (없으면 빈 값)
cr_step_num() {
  printf '%s\n' "$1" | awk -v h="**$2**" 'match($0, /^  [0-9]+\. /) && index(substr($0, RLENGTH + 1), h) == 1 {
    n = $0; sub(/^  /, "", n); sub(/\..*/, "", n); print n; exit }'
}

# cr_ref <내용> <정규식> <자리 이름> <단계 이름> <기대 번호> → 참조가 한 번 나오고 번호가 기대와 같지 않으면 위반 출력
cr_ref() {
  local got n
  got="$(printf '%s\n' "$1" | grep -oE -- "$2" | sed -E 's/^`--create` //; s/단계.*//')"
  n="$(printf '%s' "$got" | grep -c .)"
  if [ "$n" -ne 1 ]; then echo "$3 참조 ${n}개 (기대 1개)"; return; fi
  [ -z "$5" ] && return
  [ "$got" = "$5" ] || echo "$3 참조가 ${got}단계 (**$4** 단계는 ${5}단계)"
}

# check_create_step_refs <SKILL 파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_create_step_refs() {
  local sec name n_sum n_app n_reg total inside
  sec="$(awk '/^### `--create`$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1")"
  if [ -z "$(printf '%s' "$sec" | tr -d '[:space:]')" ]; then echo '--create 절 범위 없음'; return; fi
  n_sum="$(cr_step_num "$sec" '요약 제시')"
  n_app="$(cr_step_num "$sec" '승인')"
  n_reg="$(cr_step_num "$sec" '등록')"
  for name in '요약 제시':"$n_sum" '승인':"$n_app" '등록':"$n_reg"; do
    [ -n "${name#*:}" ] || echo "--create 절에 **${name%%:*}** 단계 없음"
  done
  cr_ref "$sec" '[0-9]+단계 요약 제시부터' '승인 단계의 요약 제시' '요약 제시' "$n_sum"
  cr_ref "$(cat "$1")" '`--create` [0-9]+단계의 대상 저장소 규칙' '본문 갱신의 대상 저장소' '승인' "$n_app"
  cr_ref "$(cat "$1")" '`--create` [0-9]+단계와 같은 조건으로 GitHub MCP' '본문 갱신의 MCP 폴백' '등록' "$n_reg"
  total="$(grep -oE '`--create` [0-9]+단계' "$1" | grep -c .)"
  [ "$total" -eq 2 ] || echo "SKILL.md의 \`--create\` 단계 번호 참조 ${total}개 (기대 2개)"
  inside="$(printf '%s\n' "$sec" | awk '/^  [0-9]+\. \*\*시작 질의\*\*/ { s = 1; next } s && /^  [0-9]+\. / { s = 0 } !s' |
            grep -oE '[0-9]+단계' | grep -c .)"
  [ "$inside" -eq 1 ] || echo "--create 절 안의 단계 번호 참조 ${inside}개 (기대 1개, 시작 질의 단계 제외)"
}

assert_structure check_create_step_refs "$SKILL" pass "--create 단계 번호 참조: 실제 SKILL.md 통과"
sub_literal "$SKILL" '3단계 요약 제시부터' '2단계 요약 제시부터' > "$sandbox/csr-old-summary.md"
sub_literal "$SKILL" '`--create` 4단계의 대상 저장소 규칙' '`--create` 3단계의 대상 저장소 규칙' > "$sandbox/csr-old-approve.md"
sub_literal "$SKILL" '`--create` 5단계와 같은 조건으로' '`--create` 4단계와 같은 조건으로' > "$sandbox/csr-old-register.md"
awk '{ print } /^### `--resume`$/ { print ""; print "등록 절차는 `--create` 3단계를 따른다." }' "$SKILL" > "$sandbox/csr-extra-outside.md"
sub_literal "$SKILL" '요약 제시부터 다시 한다. 회차마다 새 파일을 만들지 않는다.' '요약 제시부터 다시 한다. 회차마다 새 파일을 만들지 않는다. 제목을 바꾸면 2단계 초안 작성부터 다시 한다.' > "$sandbox/csr-extra-inside.md"
# `**요약 제시**`와 `**승인**` 단계 블록(하위 항목 포함)의 순서와 번호를 함께 바꾸고 참조는 그대로 둔다.
awk '
  function flush() { sub(/^  [0-9]+\./, "  " na ".", b1); sub(/^  [0-9]+\./, "  " nb ".", a1); printf "%s%s%s%s", b1, b, a1, a; st = 0 }
  /^### `--create`$/ { f = 1 }
  f && st == 0 && /^  [0-9]+\. \*\*요약 제시\*\*/ { st = 1; na = $0; sub(/^  /, "", na); sub(/\..*/, "", na); a1 = $0 "\n"; a = ""; next }
  st == 1 && /^  [0-9]+\. \*\*승인\*\*/ { st = 2; nb = $0; sub(/^  /, "", nb); sub(/\..*/, "", nb); b1 = $0 "\n"; b = ""; next }
  st == 1 { a = a $0 "\n"; next }
  st == 2 && /^  [0-9]+\. / { flush() }
  st == 2 { b = b $0 "\n"; next }
  { print }' "$SKILL" > "$sandbox/csr-swap-steps.md"
for v in old-summary:'승인 단계의 요약 제시 참조를 #151 전 번호로 되돌림' old-approve:'대상 저장소 참조를 #151 전 번호로 되돌림' \
         old-register:'MCP 폴백 참조를 #151 전 번호로 되돌림' extra-outside:'다른 절에 --create 단계 번호 참조 추가' \
         extra-inside:'--create 절 안에 단계 번호 참조 추가' swap-steps:'요약 제시·승인의 순서와 번호를 바꾸고 참조 유지'; do
  variant_differs "$SKILL" "$sandbox/csr-${v%%:*}.md" "--create 단계 번호 참조 사전 점검: ${v#*:}"
  assert_structure check_create_step_refs "$sandbox/csr-${v%%:*}.md" fail "--create 단계 번호 참조: ${v#*:} 격추"
done

# --- 판정 시점과 배포 후 확인 (issue #156) ----------------------------------------
#
# 이슈 본문 템플릿의 `## 완료의 정의` 안내는 AC를 머지 전에 판정할 수 있는 결과로 한정하고(AC1),
# 운영 배포 뒤에만 볼 수 있는 결과는 바로 다음 섹션 `## 배포 후 확인`에 번호 없는 체크 행으로 쓴다(AC2).
# 구절은 섹션 범위(안내 주석 포함)로 판정하므로 다른 섹션으로 옮긴 구절은 세지 않는다.

# body_sec <파일> <섹션 이름> → 그 `## ` 섹션 범위(안내 주석 포함, 다음 `## ` 헤더 전까지)
body_sec() { awk -v h="## $2" '$0 == h { f = 1; next } f && /^## / { exit } f' "$1"; }

DT_PHRASES=('머지 전에 판정할 수 있는 결과만 AC로 쓴다' '운영 배포 뒤에만 볼 수 있는 결과는 `## 배포 후 확인`에 쓴다')
# _COND 배열: 조항의 조건(언제 하는지, 언제 하지 않는지, 무엇보다 먼저인지) 구절. 구절 목록이 조건을 빠뜨리면
# 조건을 지운 문장이 통과한다(issue-0156 plan `설계 결정` `구절 목록의 기준`, 최종 감사 1차 F-3·F-4, 2차 F-7·F-8).
DT_PHRASES_COND=('머지 전은 로컬·테스트 환경에서 판정할 수 있다는 뜻' '스테이징은 사용자가 요청한 이슈에서만 판정 환경에 넣는다'
                 '운영 환경에 배포되어야 볼 수 있거나 운영 데이터·운영 트래픽이 있어야 판정할 수 있는 결과' '운영 설정·ACL은 머지 전에 판정할 수 있는 산출물')
DEPLOY_SEC_COND=('이슈 진행 중에는 판정하지 않는다')

# check_dod_timing <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_dod_timing() {
  need_all "$(body_sec "$1" '완료의 정의')" '완료의 정의 섹션' "${DT_PHRASES[@]}" "${DT_PHRASES_COND[@]}"
}

# check_deploy_section <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 헤더·순서·행은 주석 밖에서 세고, `없음` 안내는 섹션의 안내 주석에서 찾는다.
check_deploy_section() {
  awk '
    /<!--/ { c = 1 }
    c { if (/-->/) c = 0; next }
    /^## / { if (prev == "## 완료의 정의") after = $0; prev = $0; sec = substr($0, 4); if ($0 == "## 배포 후 확인") n++ }
    sec == "배포 후 확인" && /^- \[[ xX]\] / { row++; if ($0 != "- [ ] <확인할 결과 한 문장>") print "배포 후 확인 행이 예시 형식과 다름: [" $0 "]" }
    sec == "배포 후 확인" && /^- \[[ xX]\] AC[0-9]+:/ { acrow++ }
    END {
      if (n != 1) print "배포 후 확인 헤더 " n + 0 "개 (기대 1개)"
      else if (after != "## 배포 후 확인") print "완료의 정의 다음 섹션이 [" after "] (기대 ## 배포 후 확인)"
      if (row < 1) print "배포 후 확인에 체크 행 없음"
      if (acrow) print "배포 후 확인에 AC 번호 행 " acrow "개"
    }' "$1"
  need_all "$(body_sec "$1" '배포 후 확인')" '배포 후 확인 섹션' '항목이 없으면 섹션을 지우지 않고 `없음`을 적는다' "${DEPLOY_SEC_COND[@]}"
}

drop_literal "$BODY_TPL" "${DT_PHRASES[0]}" > "$sandbox/dt-no-merge.md"
drop_literal "$BODY_TPL" "${DT_PHRASES[1]}" > "$sandbox/dt-no-deploy.md"
# 판정 시점 기준 행을 `## 범위` 섹션 끝(`## 완료의 정의` 앞)으로 옮긴다.
DT_LINE="$(grep -F -- "${DT_PHRASES[0]}" "$BODY_TPL")" \
  awk '$0 == ENVIRON["DT_LINE"] { next }
       /^## 완료의 정의$/ { print ENVIRON["DT_LINE"]; print "" } { print }' \
  "$BODY_TPL" > "$sandbox/dt-in-scope.md"

awk '/^## / { skip = ($0 == "## 배포 후 확인") } !skip' "$BODY_TPL" > "$sandbox/ds-no-section.md"
# 배포 후 확인 섹션을 `## 정한 것` 뒤(`## 검토 필요` 앞)로 옮긴다.
awk '/^## / { hold = ($0 == "## 배포 후 확인") } hold { buf = buf $0 "\n"; next }
     /^## 검토 필요$/ { printf "%s", buf } { print }' "$BODY_TPL" > "$sandbox/ds-after-decided.md"
sub_literal "$BODY_TPL" '- [ ] <확인할 결과 한 문장>' '- [ ] AC4: <확인할 결과 한 문장>' > "$sandbox/ds-ac-row.md"
drop_literal "$BODY_TPL" '항목이 없으면 섹션을 지우지 않고 `없음`을 적는다' > "$sandbox/ds-no-none.md"
# 예시 행만 바꾼다(안내 주석 안의 같은 문자열은 그대로 둔다). 내용을 비운 행과 번호를 붙인 행.
awk '$0 == "- [ ] <확인할 결과 한 문장>" { $0 = "- [ ] " } { print }' "$BODY_TPL" > "$sandbox/ds-empty-row.md"
awk '$0 == "- [ ] <확인할 결과 한 문장>" { $0 = "- [ ] 1. <확인할 결과 한 문장>" } { print }' "$BODY_TPL" > "$sandbox/ds-numbered-row.md"

for v in dt-no-merge dt-no-deploy dt-in-scope ds-no-section ds-after-decided ds-ac-row ds-no-none ds-empty-row ds-numbered-row; do
  variant_differs "$BODY_TPL" "$sandbox/$v.md" "판정 시점·배포 후 확인 사전 점검: $v"
done

assert_structure check_dod_timing "$BODY_TPL"                         pass "판정 시점 기준: 실제 이슈 본문 템플릿 통과"
assert_structure check_dod_timing "$sandbox/dt-no-merge.md"           fail "판정 시점 기준: 머지 전 판정 구절 삭제 격추"
assert_structure check_dod_timing "$sandbox/dt-no-deploy.md"          fail "판정 시점 기준: 배포 후 확인으로 보내는 구절 삭제 격추"
assert_structure check_dod_timing "$sandbox/dt-in-scope.md"           fail "판정 시점 기준: 기준 행의 범위 섹션 이동 격추"
assert_structure check_deploy_section "$BODY_TPL"                     pass "배포 후 확인 섹션: 실제 이슈 본문 템플릿 통과"
assert_structure check_deploy_section "$sandbox/ds-no-section.md"     fail "배포 후 확인 섹션: 섹션 삭제 격추"
assert_structure check_deploy_section "$sandbox/ds-after-decided.md"  fail "배포 후 확인 섹션: 정한 것 뒤로 옮김 격추"
assert_structure check_deploy_section "$sandbox/ds-ac-row.md"         fail "배포 후 확인 섹션: 예시 행의 AC 번호 격추"
assert_structure check_deploy_section "$sandbox/ds-no-none.md"        fail "배포 후 확인 섹션: 없음 안내 삭제 격추"
assert_structure check_deploy_section "$sandbox/ds-empty-row.md"      fail "배포 후 확인 섹션: 예시 행 내용 비움 격추"
assert_structure check_deploy_section "$sandbox/ds-numbered-row.md"   fail "배포 후 확인 섹션: 예시 행 번호 붙임 격추"

# drop_in_item <파일> <행 머리> <문자열> → 그 머리의 항목 블록(머리 행과 더 깊이 들여쓴 이어지는 줄) 안에서만 문자열을 지운 사본.
# 같은 구절이 다른 항목에도 있을 때 검사하는 범위 밖의 구절은 남긴다.
drop_in_item() {
  awk -v l="$2" -v s="$3" 'BEGIN { match(l, /^ */); d = RLENGTH }
    { if (index($0, l) == 1) b = 1; else if (b) { match($0, /^ */); if ($0 == "" || RLENGTH <= d) b = 0 }
      if (b) while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s))
      print }' "$1"
}

# cond_cases <검사 함수> <설명> <파일> <행 머리|-> <구절…> → 구절마다 검사 범위 안의 그 구절만 지운 사본이 격추되는지 본다.
# 행 머리를 주면 그 항목 블록 안에서만 지우고, `-`면 파일에서 지운다(파일에 한 번만 있는 구절).
cond_cases() {
  local fn="$1" l="$2" f="$3" h="$4" p
  shift 4
  for p in "$@"; do
    if [ "$h" = - ]; then drop_literal "$f" "$p"; else drop_in_item "$f" "$h" "$p"; fi > "$sandbox/cc.md"
    variant_differs "$f" "$sandbox/cc.md" "${l} 사전 점검: 조건 [${p}] 삭제"
    assert_structure "$fn" "$sandbox/cc.md" fail "${l}: 조건 [${p}] 삭제 격추"
  done
}

cond_cases check_dod_timing '판정 시점 기준' "$BODY_TPL" - "${DT_PHRASES_COND[@]}"
cond_cases check_deploy_section '배포 후 확인 섹션' "$BODY_TPL" - "${DEPLOY_SEC_COND[@]}"

# `--create` 3단계 요약 제시(AC3)와 3-2 AC 옮기기(AC4)가 운영 의존 AC를 보고한다.
# 두 자리 모두 운영 의존 AC의 정의를 직접 적는다(3-2는 이슈 본문 템플릿을 읽지 않는다).
# 항목은 그 단계·항목 범위에서 정확히 1개여야 하고, 다른 단계·항목으로 옮긴 항목은 세지 않는다.

OPS_DEF='운영 환경에 배포되어야 볼 수 있거나 운영 데이터·운영 트래픽이 있어야 판정할 수 있는 결과'
OPS_CREATE=('운영 배포 뒤에만 판정되는 AC를 보고한다' "$OPS_DEF" '`## 배포 후 확인`으로 옮길지는 사용자가 정한다')
OPS_CREATE_COND=('보고할 AC가 없으면 `없음`을 적는다')
OPS_MOVE=('운영 배포 뒤에만 판정되는 AC를 보고한다' "$OPS_DEF" '`## 배포 후 확인`으로 옮길지 묻고' '변경 통제의 완화'
          '`## 완료의 정의` 바로 다음에 만들고' '`없음`을 지우고 행으로 바꾼다' '`AC<n>: `와 `(R<n>)`을 떼고'
          '머지 전에 판정할 수 있는 AC를 대신 쓰자고 먼저 제안한다' '`## 완료의 정의`도 없으면 본문 끝에 만든다'
          '옮기면 머지 전에 판정할 AC가 하나도 남지 않는 R이 있으면' '이슈 본문을 고치기 전에'
          '함께 옮기는 AC가 여럿이어도 옮긴 뒤에 남는 AC로 판정한다')
OPS_MOVE_COND=('옮기기로 하면 완화와 같은 규칙으로 이슈 본문의 AC와 `## 배포 후 확인`을 함께 고친다' '이슈 본문에 `## 배포 후 확인`이 없으면'
               '값이 `없음`이면' '대신 쓸 AC가 없으면 그 R을 제외로 옮기는 완화로 질의하고 3-1 승인 게이트를 다시 거친다')

# create_summary_step <파일> → `--create` 3단계 요약 제시 범위(다음 번호 단계 전까지)
create_summary_step() {
  awk '/^### `--create`$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1" \
    | awk '/^  [0-9]+\. \*\*요약 제시\*\*/ { s = 1; print; next } s && /^  [0-9]+\. / { exit } s'
}

# check_ops_ac_create <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_ops_ac_create() {
  local st
  st="$(create_summary_step "$1")"
  need_one "$st" '--create 요약 제시' '     - **운영 의존 AC 점검**: '
  need_all "$(printf '%s\n' "$st" | item_block '     - **운영 의존 AC 점검**: ')" '운영 의존 AC 점검 항목' "${OPS_CREATE[@]}" "${OPS_CREATE_COND[@]}"
}

# check_ops_ac_move <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_ops_ac_move() {
  local b
  b="$(start_32 "$1" | item_block '     - **AC 옮기기**: ')"
  need_one "$b" '3-2 AC 옮기기' '       - **운영 의존 AC**: '
  need_all "$(printf '%s\n' "$b" | item_block '       - **운영 의존 AC**: ')" '3-2 운영 의존 AC 항목' "${OPS_MOVE[@]}" "${OPS_MOVE_COND[@]}"
}

move_item '     - **운영 의존 AC 점검**: ' '@@없는 행@@' > "$sandbox/oc-no-item.md"
move_item '     - **운영 의존 AC 점검**: ' '  5. **등록**' > "$sandbox/oc-step4.md"
move_item '       - **운영 의존 AC**: ' '@@없는 행@@' > "$sandbox/om-no-item.md"
move_item '       - **운영 의존 AC**: ' '     - **테스트 계획**: ' > "$sandbox/om-decision.md"
for v in oc-no-item oc-step4 om-no-item om-decision; do
  variant_differs "$SKILL" "$sandbox/$v.md" "운영 의존 AC 사전 점검: $v"
done

assert_structure check_ops_ac_create "$SKILL"                    pass "운영 의존 AC 점검: 실제 SKILL.md 통과"
assert_structure check_ops_ac_create "$sandbox/oc-no-item.md"    fail "운영 의존 AC 점검: 항목 삭제 격추"
assert_structure check_ops_ac_create "$sandbox/oc-step4.md"      fail "운영 의존 AC 점검: 항목의 4단계 승인 이동 격추"
drop_cases check_ops_ac_create '운영 의존 AC 점검' "${OPS_CREATE[@]}"
assert_structure check_ops_ac_move "$SKILL"                      pass "운영 의존 AC 옮기기: 실제 SKILL.md 통과"
assert_structure check_ops_ac_move "$sandbox/om-no-item.md"      fail "운영 의존 AC 옮기기: 항목 삭제 격추"
assert_structure check_ops_ac_move "$sandbox/om-decision.md"     fail "운영 의존 AC 옮기기: 항목의 결정 사항 이동 격추"
drop_cases check_ops_ac_move '운영 의존 AC 옮기기' "${OPS_MOVE[@]}"
cond_cases check_ops_ac_create '운영 의존 AC 점검' "$SKILL" '     - **운영 의존 AC 점검**: ' "${OPS_CREATE_COND[@]}"
cond_cases check_ops_ac_move '운영 의존 AC 옮기기' "$SKILL" '       - **운영 의존 AC**: ' "${OPS_MOVE_COND[@]}"

# --- 진행 중 운영 확인과 배포 후 확인 후보 (issue #156) ----------------------------
#
# 구현 중에는 운영 확인을 사용자에게 요청하지 않고 summary `배포 후 확인 후보` 줄 아래에 적으며(AC6),
# 완료 확인에서 `마무리`로 정했을 때만 그 후보를 이슈 본문 `## 배포 후 확인`에 더할지 한 번 묻는다(AC7).
# plan 템플릿 `## 테스트 계획` 안내는 운영 환경에서 확인하는 줄을 두지 않는다(AC8).
# 항목은 정해진 절·소제목·단계 범위에서 판정하므로 다른 자리로 옮긴 항목은 세지 않는다.

OPS_IMPL=('사용자에게 운영 확인을 요청하지 않는다' 'summary `배포 후 확인 후보` 줄 아래에 한 문장씩 적는다')
OPS_IMPL_COND=('구현 중에 운영 환경에서 확인해야 할 결과가 보여도' '이슈 본문에 더할지는 `### 완료 확인`의 `배포 후 확인 후보`에서 묻는다')
CAND_ASK=('후보를 이슈 본문 `## 배포 후 확인`에 더할지 한 번 묻는다' '`결정`이 `마무리`일 때만' '`다음 회차`로 정한 회차에는 묻지 않고'
          '표지가 없는 후보 행이 0건이면 묻지 않' '줄이 비어 있으면 `없음`을 적고 이미 값이 있으면 그대로 둔다'
          '"새 이슈 시작 시" 6단계와 같은 파일·명령·승인 규칙' '`## 완료의 정의` 바로 다음에 만들고' '`## 완료의 정의`도 없으면 본문 끝에 만든다' '`없음`을 지우고 행으로 바꾼다'
          '거절하면 이슈 본문을 바꾸지 않고 후보 행은 그대로 둔다' '` · 갱신`이나 ` · 거절` 표지를 붙이고'
          'summary `배포 후 확인 후보` 줄에 `갱신 · <n>건`이나 `거절 · <n>건`을 적는다')
CAND_ASK_COND=('기준에 못 미친 마무리의 결정을 받은 뒤에 묻는다' '사용자가 승인할 때만' '기준 본문 재조회, 실행 직전 `cmp -s` 비교, 편집 성공 시에만 기록'
               '후보 문장은 `- [ ] <문장>` 행으로 더한다' '이슈 본문에 `## 배포 후 확인`이 없으면' '값이 `없음`이면'
               '`<n>`은 이번에 물은 후보 행 수다' '표지가 없는 행만 묻고' '줄 값은 마지막 질의의 결과로 바꾼다')
CAND_NOTE_COND=('질의 전에는 비워 둔다' '사용자에게 묻지 않고 이 줄 바로 아래에 하위 행으로 한 문장씩 적는다'
                '다시 물을 때는 표지가 없는 행만 묻는다' '거절해도 후보 행은 지우지 않는다')
CAND_VALUES=('`갱신 · <n>건`' '`거절 · <n>건`' '`없음`')
WF_OPS=('구현 중에는 운영 확인을 사용자에게 요청하지 않고' 'summary `배포 후 확인 후보`에 적는다')
WF_ASK=('`마무리`로 정하면 summary `배포 후 확인 후보`를' '이슈 본문 `## 배포 후 확인`에 더할지 한 번 묻는다')
JUDGE_ENV=('운영 환경에서 확인하는 줄은 두지 않' '스테이징에서 확인하는 줄은 사용자가 요청한 이슈에서만 둔다')
JUDGE_ENV_COND=('운영 배포 뒤에만 볼 수 있는 결과는 이슈 본문 `## 배포 후 확인`으로 보낸다')

# check_ops_impl <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_ops_impl() {
  local b
  b="$(loop_part "$1" '구현')"
  need_one "$b" '구현' '- **운영 확인**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **운영 확인**: ')" '운영 확인 항목' "${OPS_IMPL[@]}" "${OPS_IMPL_COND[@]}"
}

# check_cand_ask <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 질의는 `마무리` 결정과 기준에 못 미친 마무리의 결정을 받은 뒤에 하므로 `### 완료 확인`의 마지막 최상위 항목이다.
check_cand_ask() {
  local b got
  b="$(loop_part "$1" '완료 확인')"
  need_one "$b" '완료 확인' '- **배포 후 확인 후보**: '
  need_all "$(printf '%s\n' "$b" | item_block '- **배포 후 확인 후보**: ')" '배포 후 확인 후보 질의' "${CAND_ASK[@]}" "${CAND_ASK_COND[@]}"
  got="$(printf '%s\n' "$b" | awk '/^- \*\*/ { l = $0; sub(/^- \*\*/, "", l); sub(/\*\*: .*/, "", l); p = q; q = l } END { print p "|" q }')"
  [ "$got" = '기준에 못 미친 마무리|배포 후 확인 후보' ] || echo "완료 확인의 마지막 두 항목 [$got] (기대 [기준에 못 미친 마무리|배포 후 확인 후보])"
}

# check_cand_line <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과). 조건 구절은 `## 모델 기록` 범위(안내 주석 포함)에서 찾는다.
check_cand_line() {
  CV="$(printf '%s\n' "${CAND_VALUES[@]}")" awk '
    /^## 모델 기록$/ { s = 1; next } /^### Task / || (s && /^## /) { exit }
    s && /^- \*\*이슈 본문 갱신\*\*: / { p = NR }
    s && /^- \*\*배포 후 확인 후보\*\*: / { n++; if (!p) b = 1; l = $0 }
    END {
      if (n != 1) print "모델 기록의 배포 후 확인 후보 줄 " n + 0 "개 (기대 1개)"
      if (b) print "배포 후 확인 후보 줄이 이슈 본문 갱신 줄 앞"
      if (n == 1) { k = split(ENVIRON["CV"], v, "\n"); for (i = 1; i <= k; i++) if (!index(l, v[i])) print "배포 후 확인 후보 줄에 값 [" v[i] "] 안내 없음" }
    }' "$1"
  need_all "$(body_sec "$1" '모델 기록')" '모델 기록 섹션' "${CAND_NOTE_COND[@]}"
}

# check_wf_ops <파일>·check_wf_ask <파일> → workflow 템플릿 3단계·5단계 (0건이면 통과)
check_wf_ops() { need_all "$(wf_step "$1" 3)" '3단계' "${WF_OPS[@]}"; }
check_wf_ask() { need_all "$(wf_step "$1" 5)" '5단계' "${WF_ASK[@]}"; }

# check_judge_env <파일> → plan 템플릿 `## 테스트 계획` 범위(안내 주석 포함) (0건이면 통과)
check_judge_env() { need_all "$(h2_section "$1" '테스트 계획')" '테스트 계획 섹션' "${JUDGE_ENV[@]}" "${JUDGE_ENV_COND[@]}"; }

# 이름 붙은 문장을 한 단계 줄에서 빼서 다른 단계 줄 끝에 붙인 workflow 템플릿 사본: wf_move_sentence <문장> <뺄 단계> <붙일 단계>
wf_move_sentence() {
  S=" $1" awk -v a="$2. **" -v b="$3. **" '
    index($0, a) == 1 { i = index($0, ENVIRON["S"]); if (i) $0 = substr($0, 1, i - 1) substr($0, i + length(ENVIRON["S"])) }
    index($0, b) == 1 { $0 = $0 ENVIRON["S"] }
    { print }' "$WORKFLOW_TPL"
}

move_item '- **운영 확인**: ' '@@없는 행@@' > "$sandbox/oi-no-item.md"
move_item '- **운영 확인**: ' '- **감사 실행**: ' > "$sandbox/oi-iv.md"
move_item '- **배포 후 확인 후보**: ' '@@없는 행@@' > "$sandbox/ca-no-item.md"
move_item '- **배포 후 확인 후보**: ' '- **권장**: ' > "$sandbox/ca-before-reco.md"
move_item '- **배포 후 확인 후보**: ' '- **기준에 못 미친 마무리**: ' > "$sandbox/ca-after-decision.md"
for v in oi-no-item oi-iv ca-no-item ca-before-reco ca-after-decision; do
  variant_differs "$SKILL" "$sandbox/$v.md" "운영 확인·후보 질의 사전 점검: $v"
done

assert_structure check_ops_impl "$SKILL"                       pass "운영 확인 항목: 실제 SKILL.md 통과"
assert_structure check_ops_impl "$sandbox/oi-no-item.md"       fail "운영 확인 항목: 항목 삭제 격추"
assert_structure check_ops_impl "$sandbox/oi-iv.md"            fail "운영 확인 항목: 항목의 구현 검증 이동 격추"
drop_cases check_ops_impl '운영 확인 항목' "${OPS_IMPL[@]}"
assert_structure check_cand_ask "$SKILL"                       pass "완료 확인 후보 질의: 실제 SKILL.md 통과"
assert_structure check_cand_ask "$sandbox/ca-no-item.md"       fail "완료 확인 후보 질의: 항목 삭제 격추"
assert_structure check_cand_ask "$sandbox/ca-before-reco.md"   fail "완료 확인 후보 질의: 항목의 권장 앞 이동 격추"
assert_structure check_cand_ask "$sandbox/ca-after-decision.md" fail "완료 확인 후보 질의: 항목의 결정 바로 다음(기준에 못 미친 마무리 앞) 이동 격추"
drop_cases check_cand_ask '완료 확인 후보 질의' "${CAND_ASK[@]}"

awk '!/^- \*\*배포 후 확인 후보\*\*: /' "$SUMMARY_TPL" > "$sandbox/cl-no-line.md"
awk '{ print } /^- \*\*배포 후 확인 후보\*\*: / { print }' "$SUMMARY_TPL" > "$sandbox/cl-dup.md"
awk '/^- \*\*배포 후 확인 후보\*\*: / { next } /^- \*\*이슈 본문 갱신\*\*: / { while ((getline l < f) > 0) if (l ~ /^- \*\*배포 후 확인 후보\*\*: /) print l }
     { print }' f="$SUMMARY_TPL" "$SUMMARY_TPL" > "$sandbox/cl-before.md"
awk '/^- \*\*배포 후 확인 후보\*\*: / { hold = $0; next } { print } /^### Task 0/ && hold != "" { print ""; print hold }' "$SUMMARY_TPL" > "$sandbox/cl-in-task0.md"
for v in cl-no-line cl-dup cl-before cl-in-task0; do
  variant_differs "$SUMMARY_TPL" "$sandbox/$v.md" "배포 후 확인 후보 줄 사전 점검: $v"
done
assert_structure check_cand_line "$SUMMARY_TPL"                pass "배포 후 확인 후보 줄: 실제 summary 템플릿 통과"
assert_structure check_cand_line "$sandbox/cl-no-line.md"      fail "배포 후 확인 후보 줄: 줄 삭제 격추"
assert_structure check_cand_line "$sandbox/cl-dup.md"          fail "배포 후 확인 후보 줄: 중복 격추"
assert_structure check_cand_line "$sandbox/cl-before.md"       fail "배포 후 확인 후보 줄: 이슈 본문 갱신 앞 이동 격추"
assert_structure check_cand_line "$sandbox/cl-in-task0.md"     fail "배포 후 확인 후보 줄: Task 0 블록 안 이동 격추"
for p in "${CAND_VALUES[@]}"; do
  drop_literal "$SUMMARY_TPL" "$p" > "$sandbox/cl-no-value.md"
  variant_differs "$SUMMARY_TPL" "$sandbox/cl-no-value.md" "배포 후 확인 후보 줄 사전 점검: 값 [$p] 삭제"
  assert_structure check_cand_line "$sandbox/cl-no-value.md"   fail "배포 후 확인 후보 줄: 값 [$p] 안내 삭제 격추"
done

# 후보 줄과 숫자·`건`이 든 하위 후보 행은 Task 블록 밖이라 보정률 집계에 섞이지 않는다.
metrics_cand="$sandbox/summary-metrics-cand.md"
awk 'NR == 1 { print; print ""; print "## 모델 기록"; print ""; print "- **배포 후 확인 후보**: 갱신 · 2건"
               print "  - 배포 뒤 1주 동안 결제 오류 0건 · 갱신"; print "  - 배포 뒤 3일 동안 지연 경고 5건 이하 · 갱신"; next } { print }' \
  "$metrics_ok" > "$metrics_cand"
cand_want="$("$METRICS" "$metrics_ok" 2>&1)"
cand_got="$("$METRICS" "$metrics_cand" 2>&1)"; cand_rc=$?
if [ "$cand_rc" -eq 0 ] && [ "$cand_got" = "$cand_want" ]; then
  ok "후보 줄 집계 제외: 후보 줄과 하위 행을 더해도 집계 출력이 같다"
else
  ng "후보 줄 집계 제외: 종료 코드 $cand_rc, 기대 [$(printf '%s' "$cand_want" | tr '\n' ' ')], 실제 [$(printf '%s' "$cand_got" | tr '\n' ' ')]"
fi

wf_drop_cases check_wf_ops 'workflow 운영 확인' "${WF_OPS[@]}"
wf_drop_cases check_wf_ask 'workflow 후보 질의' "${WF_ASK[@]}"
WF_OPS_SENT="$(wf_step "$WORKFLOW_TPL" 3 | grep -oE "${WF_OPS[0]}[^.]*\\.")"
WF_ASK_SENT="$(wf_step "$WORKFLOW_TPL" 5 | grep -oE "${WF_ASK[0]}[^.]*\\.")"
wf_move_sentence "$WF_OPS_SENT" 3 4 > "$sandbox/wo-step4.md"
wf_move_sentence "$WF_ASK_SENT" 5 3 > "$sandbox/wa-step3.md"
variant_differs "$WORKFLOW_TPL" "$sandbox/wo-step4.md" "workflow 운영 확인 사전 점검: 4단계로 옮김"
variant_differs "$WORKFLOW_TPL" "$sandbox/wa-step3.md" "workflow 후보 질의 사전 점검: 3단계로 옮김"
assert_structure check_wf_ops "$WORKFLOW_TPL"                  pass "workflow 운영 확인: 실제 workflow 템플릿 통과"
assert_structure check_wf_ops "$sandbox/wo-step4.md"           fail "workflow 운영 확인: 4단계로 옮김 격추"
assert_structure check_wf_ask "$WORKFLOW_TPL"                  pass "workflow 후보 질의: 실제 workflow 템플릿 통과"
assert_structure check_wf_ask "$sandbox/wa-step3.md"           fail "workflow 후보 질의: 3단계로 옮김 격추"

for p in "${JUDGE_ENV[@]}"; do
  drop_literal "$TEMPLATE" "$p" > "$sandbox/je-drop.md"
  variant_differs "$TEMPLATE" "$sandbox/je-drop.md" "판정 환경 행 사전 점검: [$p] 삭제"
  assert_structure check_judge_env "$sandbox/je-drop.md"       fail "판정 환경 행: [$p] 삭제 격추"
done
# 판정 환경 행을 `## 설계 결정` 안내 주석(`- 적지 않을 것:` 앞)으로 옮긴다.
awk '/^- 판정 환경: / { next } /^- 적지 않을 것: / { while ((getline l < f) > 0) if (l ~ /^- 판정 환경: /) print l } { print }' \
  f="$TEMPLATE" "$TEMPLATE" > "$sandbox/je-design.md"
variant_differs "$TEMPLATE" "$sandbox/je-design.md" "판정 환경 행 사전 점검: 설계 결정으로 옮김"
assert_structure check_judge_env "$TEMPLATE"                   pass "판정 환경 행: 실제 plan 템플릿 통과"
assert_structure check_judge_env "$sandbox/je-design.md"       fail "판정 환경 행: 설계 결정 섹션 이동 격추"
cond_cases check_ops_impl '운영 확인 항목' "$SKILL" '- **운영 확인**: ' "${OPS_IMPL_COND[@]}"
cond_cases check_cand_ask '완료 확인 후보 질의' "$SKILL" '- **배포 후 확인 후보**: ' "${CAND_ASK_COND[@]}"
cond_cases check_cand_line '배포 후 확인 후보 줄' "$SUMMARY_TPL" - "${CAND_NOTE_COND[@]}"
cond_cases check_judge_env '판정 환경 행' "$TEMPLATE" - "${JUDGE_ENV_COND[@]}"

# --- 판정 수단 권장과 결정 기록 (issue #167) ----------------------------------------
#
# 3-1 승인 요청은 AC마다 판정 수단(`기존 판정`·`새 테스트`) 권장을 기준과 함께 보여 주고(AC1),
# 사용자는 승인하면서 권장과 다르게 정할 수 있다(AC2). 정한 판정 수단은 3-2에서 spec `결정 사항`에
# `판정 수단(사용자 결정)` 행으로 남는다(AC3). 3-2 `결정 사항` 항목은 `check_q_sentences`의 닫힌 문장 목록이라
# 기록 규칙은 같은 들여쓰기의 형제 항목 `판정 수단 결정`에 둔다. 문구는 그 항목 블록 안에서만 센다.

METHOD_BASIS=('값은 `기존 판정`과 `새 테스트` 둘이 전부다'
              '변경 전에 실패하고 변경 뒤에 통과하면 `기존 판정`으로 그 판정 한 줄을 권장하고'
              '그렇지 않으면 `새 테스트`로 테스트를 먼저 쓰도록 권장한다' '작업 종류로 가르지 않는다'
              '명령으로 판정하지 못하는 AC는 판정 수단을 정하지 않고')
METHOD_OFFER=('AC마다 판정 수단 권장을 이유 한 줄과 함께 보여 준다' '이슈 본문의 AC가 대응하지 않는 R은 R마다 보여 주고'
              '3-2에서 그 R에 쓴 AC는 R의 판정 수단을 이어받는다' '사용자는 승인하면서 권장과 다른 판정 수단으로 정할 수 있다'
              '따로 정하지 않고 승인하면 권장대로 정한 것으로 본다' '판정 수단을 정하는 승인 게이트를 따로 두지 않는다')
METHOD_OFFER_LIST='**목표 한 줄**·**포함 목록**·**제외 목록**·**판정 수단 권장**만 대화에 제시하고'
METHOD_RECORD=('권장대로 승인한 AC까지 모두' '- D<n> 판정 수단(사용자 결정): AC<n> 기존 판정(<명령이나 테스트>), AC<m> 새 테스트')
MB_HEAD='     - **판정 수단 권장**: '
MR_HEAD='     - **판정 수단 결정**: '

# check_method_basis <파일> → 3-1의 판정 수단 권장 항목과 기준 문구 (0건이면 통과)
check_method_basis() {
  local b
  b="$(group_skill_31 "$1")"
  need_one "$b" '3-1' "$MB_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$MB_HEAD")" '판정 수단 권장 항목' "${METHOD_BASIS[@]}"
}

# check_method_offer <파일> → 같은 항목의 제시·결정 문구와 3-1 첫 항목의 제시 목록 (0건이면 통과)
check_method_offer() {
  local b
  b="$(group_skill_31 "$1")"
  need_all "$(printf '%s\n' "$b" | item_block "$MB_HEAD")" '판정 수단 권장 항목' "${METHOD_OFFER[@]}"
  need_all "$(printf '%s\n' "$b" | item_block '     - 승인 요청은 ')" '3-1 승인 요청 첫 항목' "$METHOD_OFFER_LIST"
}

# check_method_record <파일> → 3-2의 판정 수단 결정 항목과 행 형식 (0건이면 통과)
check_method_record() {
  local b
  b="$(start_32 "$1")"
  need_one "$b" '3-2' "$MR_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$MR_HEAD")" '판정 수단 결정 항목' "${METHOD_RECORD[@]}"
}

# check_method_record_tpl <spec 템플릿> → `## 결정 사항` 섹션(안내 주석 포함)의 판정 수단 안내 줄 (0건이면 통과)
check_method_record_tpl() {
  local b
  b="$(h2_section "$1" '결정 사항 (Decisions)')"
  need_one "$b" '결정 사항 섹션' '- 판정 수단: '
  need_all "$b" '결정 사항 섹션' "${METHOD_RECORD[@]}"
}

move_item "$MB_HEAD" '@@없는 행@@' > "$sandbox/mb-no-item.md"
move_item "$MB_HEAD" '     - **결정 사항**: ' > "$sandbox/mb-in-32.md"
move_item "$MR_HEAD" '@@없는 행@@' > "$sandbox/mr-no-item.md"
for v in mb-no-item mb-in-32 mr-no-item; do
  variant_differs "$SKILL" "$sandbox/$v.md" "판정 수단 권장·기록 사전 점검: $v"
done
awk '!/^- 판정 수단: /' "$SPEC_TPL" > "$sandbox/mr-tpl-no-line.md"
variant_differs "$SPEC_TPL" "$sandbox/mr-tpl-no-line.md" "판정 수단 기록 사전 점검: spec 템플릿 안내 줄 삭제"

assert_structure check_method_basis "$SKILL"                   pass "판정 수단 권장 기준: 실제 SKILL.md 통과"
assert_structure check_method_basis "$sandbox/mb-no-item.md"   fail "판정 수단 권장 기준: 항목 삭제 격추"
assert_structure check_method_basis "$sandbox/mb-in-32.md"     fail "판정 수단 권장 기준: 항목의 3-2 이동 격추"
drop_cases check_method_basis '판정 수단 권장 기준' "${METHOD_BASIS[@]}"
assert_structure check_method_offer "$SKILL"                   pass "판정 수단 권장 제시: 실제 SKILL.md 통과"
drop_cases check_method_offer '판정 수단 권장 제시' "${METHOD_OFFER[@]}" "$METHOD_OFFER_LIST"
assert_structure check_method_record "$SKILL"                  pass "판정 수단 기록: 실제 SKILL.md 통과"
assert_structure check_method_record "$sandbox/mr-no-item.md"  fail "판정 수단 기록: SKILL.md 항목 삭제 격추"
drop_cases check_method_record '판정 수단 기록: SKILL.md' "${METHOD_RECORD[@]}"
assert_structure check_method_record_tpl "$SPEC_TPL"           pass "판정 수단 기록: 실제 spec 템플릿 통과"
assert_structure check_method_record_tpl "$sandbox/mr-tpl-no-line.md" fail "판정 수단 기록: spec 템플릿 안내 줄 삭제 격추"
for p in "${METHOD_RECORD[@]}"; do
  drop_literal "$SPEC_TPL" "$p" > "$sandbox/mr-tpl-drop.md"
  variant_differs "$SPEC_TPL" "$sandbox/mr-tpl-drop.md" "판정 수단 기록 사전 점검: spec 템플릿 [$p] 삭제"
  assert_structure check_method_record_tpl "$sandbox/mr-tpl-drop.md" fail "판정 수단 기록: spec 템플릿 [$p] 삭제 격추"
done

# 6단계에서 spec이 직접 쓴 AC의 번호를 바꾸면 판정 수단 결정 행의 AC 번호도 따라 고친다(AC3, 최종 감사 1차 F-1).
METHOD_RENUMBER='spec `판정 수단(사용자 결정)` 행의 AC 번호도 고친다'

# check_method_renumber <파일> → 6단계 `초안` 항목(하위 항목 포함)의 번호 충돌 문구 (0건이면 통과)
check_method_renumber() {
  need_all "$(start_step "$1" 6 | item_block '   - **초안**: ')" '6단계 초안 항목' "$METHOD_RENUMBER"
}

drop_literal "$SKILL" "$METHOD_RENUMBER" |
  awk -v h="$MR_HEAD" -v p="$METHOD_RENUMBER" 'index($0, h) == 1 { $0 = $0 " " p } { print }' > "$sandbox/mrn-in-32.md"
variant_differs "$SKILL" "$sandbox/mrn-in-32.md" "판정 수단 기록 사전 점검: 6단계 문구의 3-2 이동"
assert_structure check_method_renumber "$SKILL"                  pass "판정 수단 기록: 6단계 번호 충돌 실제 SKILL.md 통과"
assert_structure check_method_renumber "$sandbox/mrn-in-32.md"   fail "판정 수단 기록: 6단계 번호 충돌 문구의 3-2 이동 격추"
drop_cases check_method_renumber '판정 수단 기록: 6단계 번호 충돌' "$METHOD_RENUMBER"

# --- 기존 판정의 실패 확인과 테스트 계획 한정 (issue #167) ---------------------------
#
# `기존 판정`으로 정한 AC의 Task는 새 테스트 없이 구현 전에 그 판정이 실패하는 것을 실패 확인으로 삼는다(AC4).
# `### 구현`에는 `테스트를 먼저 쓰지 않는 Task`와 별도 항목으로 두어 예외 목록 넷은 그대로 둔다(D4).
# plan `테스트 계획`의 줄은 spec의 판정 수단 결정에 한정한다(AC5). 칸 값 규칙은 plan 템플릿 주석 한 곳에 둔다(D14).
# `assert_structure`가 파일 하나를 받으므로 검사 함수는 파일마다 나눈다.

METHOD_RED=('`기존 판정`으로 정한 AC의 Task는 새 테스트를 쓰지 않는다' '구현 전에 그 판정이 실패하는 것을 보면 실패 확인을 마친 것으로 보고'
            '테스트 커밋은 만들지 않고' '변경 전 실패를 본 명령과 결과를 적는다'
            '`테스트 먼저` 필드에는 `기존 판정(<명령이나 테스트>)`을 적는다'
            '구현 전에 그 판정이 실패하지 않으면 실패 확인으로 보지 않고' '사용자에게 알려 그 AC의 판정 수단을 다시 정한다'
            '다시 정한 판정 수단은 spec `판정 수단(사용자 결정)` 행과 `변경 이력`, plan `테스트 계획` 줄과 `테스트 먼저` 필드에 옮겨 적는다'
            '판정 수단은 AC 단위로 적용한다'
            '한 Task에 `새 테스트`로 정한 AC가 함께 있으면 그 AC는 테스트 먼저 순서대로 테스트 커밋을 만든다')
METHOD_RED_PLAN=('`기존 판정`으로 정한 AC의 Task는 새 테스트를 쓰지 않고 `테스트 먼저` 필드에 `기존 판정(<명령이나 테스트>)`을 적습니다'
                 '구현 전에 그 판정이 실패하는 것을 보는 것이 실패 확인이며 테스트 커밋은 만들지 않습니다'
                 '같은 Task에 `새 테스트`로 정한 AC가 함께 있으면 그 AC는 테스트 먼저 순서대로 테스트 커밋을 만듭니다')
METHOD_RED_SUM='기존 판정으로 실패 확인을 채운 Task는 변경 전에 실패를 본 명령과 결과를 적는다'
METHOD_RED_WF='`기존 판정`으로 정한 AC의 Task는 새 테스트를 쓰지 않고 구현 전에 그 판정이 실패하는 것을 실패 확인으로 삼는다'
# 한 Task 안의 `새 테스트` AC는 테스트 먼저 순서를 따른다(D18, 최종 감사 1차 F-3).
METHOD_RED_WF_MIX='한 Task에 `새 테스트`로 정한 AC가 함께 있으면 그 AC는 테스트를 먼저 쓰고 테스트 커밋을 만든다'
METHOD_LINES=('줄은 spec `결정 사항`의 판정 수단 결정에 한정한다' '`기존 판정`으로 정한 AC는 그 판정 한 줄만 적고'
              'AC가 요구하지 않는 결과를 보는 줄은 적지 않는다')
METHOD_LINES_SKILL=('`기존 판정` 줄의 `층`·`단위로 못 보는 이유` 칸은 plan 템플릿 주석을 따르고'
                    '테스트 케이스가 아닌 명령이면 `층` 칸을 테스트 층 표에서 고르지 않는다')
METHOD_LINES_TPL=('층과 관계없이 `단위로 못 보는 이유` 칸에 `기존 판정`을 적는다' '테스트 케이스가 아닌 명령이면 `층` 칸에 `-`를 적는다')
MRED_HEAD='- **기존 판정으로 채우는 실패 확인**: '

# check_method_red <파일> → `### 구현`의 기존 판정 실패 확인 항목 (0건이면 통과)
check_method_red() {
  local b
  b="$(loop_part "$1" '구현')"
  need_one "$b" '구현' "$MRED_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$MRED_HEAD")" '기존 판정 실패 확인 항목' "${METHOD_RED[@]}"
}

# check_method_red_plan <plan 템플릿> → `## Tasks` 머리말(`>` 행)의 기존 판정 문구 (0건이면 통과)
check_method_red_plan() {
  need_all "$(awk '/^## Tasks$/ { s = 1; next } s && /^### / { exit } s && /^>/' "$1")" 'Tasks 머리말' "${METHOD_RED_PLAN[@]}"
}

# check_method_red_sum <summary 템플릿> → `- 테스트: ` 안내 줄의 기존 판정 기록 문구 (0건이면 통과)
check_method_red_sum() {
  need_one "$(cat "$1")" 'summary 템플릿' '- 테스트: '
  need_all "$(awk 'index($0, "- 테스트: ") == 1' "$1")" '테스트 안내 줄' "$METHOD_RED_SUM"
}

# check_method_red_wf <절차 가이드 템플릿> → `3. **구현**` 단계의 기존 판정 문구 (0건이면 통과)
check_method_red_wf() {
  need_all "$(wf_step "$1" 3)" '3단계' "$METHOD_RED_WF" "$METHOD_RED_WF_MIX"
}

# check_method_lines <파일> → 3-2 `테스트 계획` 항목의 판정 수단 한정 문구 (0건이면 통과)
check_method_lines() {
  need_all "$(start_32 "$1" | item_block '     - **테스트 계획**: ')" '3-2 테스트 계획 항목' "${METHOD_LINES[@]}" "${METHOD_LINES_SKILL[@]}"
}

# check_method_lines_tpl <plan 템플릿> → `## 테스트 계획` 섹션(안내 주석 포함)의 판정 수단 안내 줄 (0건이면 통과)
check_method_lines_tpl() {
  local b
  b="$(h2_section "$1" '테스트 계획')"
  need_one "$b" '테스트 계획 섹션' '- 판정 수단: '
  need_all "$b" '테스트 계획 섹션' "${METHOD_LINES[@]}" "${METHOD_LINES_TPL[@]}"
}

# tpl_drop_cases <검사 함수> <이름> <파일> <문구>... → 템플릿에서 문구마다 지운 사본의 격추
tpl_drop_cases() {
  local fn="$1" l="$2" f="$3" p
  shift 3
  for p in "$@"; do
    drop_literal "$f" "$p" > "$sandbox/tdc.md"
    variant_differs "$f" "$sandbox/tdc.md" "${l} 사전 점검: [${p}] 삭제"
    assert_structure "$fn" "$sandbox/tdc.md" fail "${l}: [${p}] 삭제 격추"
  done
}

move_item "$MRED_HEAD" '@@없는 행@@' > "$sandbox/mred-no-item.md"
move_item "$MRED_HEAD" '- **감사 실행**: ' > "$sandbox/mred-in-verify.md"
for v in mred-no-item mred-in-verify; do
  variant_differs "$SKILL" "$sandbox/$v.md" "기존 판정 실패 확인 사전 점검: $v"
done
awk '!/^- 판정 수단: /' "$TEMPLATE" > "$sandbox/ml-tpl-no-line.md"
variant_differs "$TEMPLATE" "$sandbox/ml-tpl-no-line.md" "테스트 계획 한정 사전 점검: plan 템플릿 안내 줄 삭제"

assert_structure check_method_red "$SKILL"                       pass "기존 판정 실패 확인: 실제 SKILL.md 통과"
assert_structure check_method_red "$sandbox/mred-no-item.md"     fail "기존 판정 실패 확인: 항목 삭제 격추"
assert_structure check_method_red "$sandbox/mred-in-verify.md"   fail "기존 판정 실패 확인: 항목의 구현 검증 이동 격추"
drop_cases check_method_red '기존 판정 실패 확인: SKILL.md' "${METHOD_RED[@]}"
assert_structure check_method_red_plan "$TEMPLATE"               pass "기존 판정 실패 확인: 실제 plan 템플릿 통과"
tpl_drop_cases check_method_red_plan '기존 판정 실패 확인: plan 템플릿' "$TEMPLATE" "${METHOD_RED_PLAN[@]}"
assert_structure check_method_red_sum "$SUMMARY_TPL"             pass "기존 판정 실패 확인: 실제 summary 템플릿 통과"
tpl_drop_cases check_method_red_sum '기존 판정 실패 확인: summary 템플릿' "$SUMMARY_TPL" "$METHOD_RED_SUM"
assert_structure check_method_red_wf "$WORKFLOW_TPL"             pass "기존 판정 실패 확인: 실제 절차 가이드 템플릿 통과"
tpl_drop_cases check_method_red_wf '기존 판정 실패 확인: 절차 가이드 템플릿' "$WORKFLOW_TPL" "$METHOD_RED_WF" "$METHOD_RED_WF_MIX"
assert_structure check_method_lines "$SKILL"                     pass "테스트 계획 한정: 실제 SKILL.md 통과"
drop_cases check_method_lines '테스트 계획 한정: SKILL.md' "${METHOD_LINES[@]}" "${METHOD_LINES_SKILL[@]}"
assert_structure check_method_lines_tpl "$TEMPLATE"              pass "테스트 계획 한정: 실제 plan 템플릿 통과"
assert_structure check_method_lines_tpl "$sandbox/ml-tpl-no-line.md" fail "테스트 계획 한정: plan 템플릿 안내 줄 삭제 격추"
tpl_drop_cases check_method_lines_tpl '테스트 계획 한정: plan 템플릿' "$TEMPLATE" "${METHOD_LINES[@]}" "${METHOD_LINES_TPL[@]}"

# --- AC 범위 보고와 안내 (issue #167) -----------------------------------------------
#
# `--create` 요약 제시는 포함 항목에 대응하지 않는 AC를 보고하고 뺄지는 사용자가 정한다(AC6).
# `보고할 AC가 없으면`은 `운영 의존 AC 점검` 항목에도 있어 `AC 범위 점검` 항목 블록 안에서만 센다.
# 이슈 본문 템플릿 `## 완료의 정의` 안내는 AC가 포함 항목의 결과만 판정한다고 적는다(AC7). 섹션 범위(안내 주석 포함)로 센다.

SCOPE_REPORT=('포함 항목에 대응하지 않는 AC를 보고한다' '보고할 AC가 없으면 `없음`을 적는다'
              'AC를 뺄지는 사용자가 정하고 AI가 스스로 빼지 않는다')
SCOPE_BODY=('AC는 포함 항목의 결과만 판정한다' '모든 이슈에 공통인 결과' '마무리 Task가 맡는다')
SR_HEAD='     - **AC 범위 점검**: '

# check_scope_report <파일> → `--create` 요약 제시의 AC 범위 점검 항목 (0건이면 통과)
check_scope_report() {
  local st
  st="$(group_skill_create_summary "$1")"
  need_one "$st" '--create 요약 제시' "$SR_HEAD"
  need_all "$(printf '%s\n' "$st" | item_block "$SR_HEAD")" 'AC 범위 점검 항목' "${SCOPE_REPORT[@]}"
}

# check_scope_body_tpl <이슈 본문 템플릿> → `## 완료의 정의` 섹션(안내 주석 포함)의 AC 범위 안내 (0건이면 통과)
check_scope_body_tpl() {
  need_all "$(body_sec "$1" '완료의 정의')" '완료의 정의 섹션' "${SCOPE_BODY[@]}"
}

move_item "$SR_HEAD" '@@없는 행@@' > "$sandbox/sr-no-item.md"
move_item "$SR_HEAD" '  5. **등록**' > "$sandbox/sr-step4.md"
for v in sr-no-item sr-step4; do
  variant_differs "$SKILL" "$sandbox/$v.md" "AC 범위 점검 사전 점검: $v"
done
# AC 범위 안내 줄을 `## 범위` 섹션 끝(`## 완료의 정의` 앞)으로 옮긴다.
SB_LINE="$(grep -F -- "${SCOPE_BODY[0]}" "$BODY_TPL")" \
  awk 'ENVIRON["SB_LINE"] != "" && $0 == ENVIRON["SB_LINE"] { next }
       /^## 완료의 정의$/ { print ENVIRON["SB_LINE"]; print "" } { print }' \
  "$BODY_TPL" > "$sandbox/sb-in-scope.md"
variant_differs "$BODY_TPL" "$sandbox/sb-in-scope.md" "AC 범위 안내 사전 점검: 범위 섹션 이동"

assert_structure check_scope_report "$SKILL"                  pass "AC 범위 점검: 실제 SKILL.md 통과"
assert_structure check_scope_report "$sandbox/sr-no-item.md"  fail "AC 범위 점검: 항목 삭제 격추"
assert_structure check_scope_report "$sandbox/sr-step4.md"    fail "AC 범위 점검: 항목의 4단계 승인 이동 격추"
drop_cases check_scope_report 'AC 범위 점검' "${SCOPE_REPORT[@]}"
assert_structure check_scope_body_tpl "$BODY_TPL"             pass "AC 범위 안내: 실제 이슈 본문 템플릿 통과"
assert_structure check_scope_body_tpl "$sandbox/sb-in-scope.md" fail "AC 범위 안내: 안내 줄의 범위 섹션 이동 격추"
tpl_drop_cases check_scope_body_tpl 'AC 범위 안내: 이슈 본문 템플릿' "$BODY_TPL" "${SCOPE_BODY[@]}"

# --- 위임 가능 점검 (issue #168) ---------------------------------------------------
#
# `--create` 요약 제시는 위임 가능 기준 넷마다 충족 여부를 보고하고, 넷을 모두 채운 이슈에 `agent-ready` 라벨을 권장한다(AC1).
# 요약 제시 단계 범위에서 `위임 가능 점검` 항목 1개를 보고, 그 항목 블록에서 본문 문구와 기준 넷의 하위 항목을 센다.
# 기준마다 내용 문구는 그 하위 항목 블록 안에서만 센다. 다른 기준의 하위 항목으로 옮긴 문구는 세지 않는다.
# `되돌리기` 하위의 9칸 번호 행 3개는 git-pr `리스크·주의사항`의 6칸 신호 번호 행 1~3과 들여쓰기를 뺀 글자로 같다(D5).

DG_PR_SKILL="$HERE/../../git-pr/SKILL.md"
DG_HEAD='     - **위임 가능 점검**: '
DG_OPEN='       - **열린 결정 없음**: '
DG_CMD='       - **명령으로 판정**: '
DG_REV='       - **되돌리기**: '
DG_WRITE='       - **외부 쓰기는 드래프트 PR 하나**: '
DG_TEXT=('위임 가능 기준 넷마다 충족 여부를 보고하고' '넷을 모두 채운 이슈에 `agent-ready` 라벨을 권장한다'
         '작업량은 기준이 아니며 수치 기준을 두지 않는다' '기준은 권장의 근거이고')
DG_OPEN_TEXT=('이슈 본문 `검토 필요`가 `없음`이다')
DG_CMD_TEXT=('모든 AC가 결정적 판정(테스트나 명령)으로 판정된다')
DG_REV_TEXT=('원복이 어려운 변경의 신호 가운데 저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경에 해당하지 않는다'
             '설치·배포된 산출물 신호만 해당하는 이슈는 기준을 채운 것으로 본다'
             '이 세 신호는 git-pr `SKILL.md` `리스크·주의사항`에 있는 신호 목록의 1~3번 사본이다. 원본을 고치면 함께 고친다')
DG_WRITE_TEXT=('운영 환경 호출이나 이슈 본문 수정이 필요하지 않다')

# dg_block <파일> → `--create` 요약 제시 단계 범위의 `위임 가능 점검` 항목 블록
dg_block() { group_skill_create_summary "$1" | item_block "$DG_HEAD"; }

# dg_sub <항목 블록> <하위 항목 머리> <문구…> → 하위 항목이 1개가 아니거나 그 블록에 없는 문구를 한 줄씩 출력
dg_sub() {
  local blk="$1" h="$2"
  shift 2
  need_one "$blk" '위임 가능 점검 항목' "$h"
  need_all "$(printf '%s\n' "$blk" | item_block "$h")" "[${h#       - }] 하위 항목" "$@"
}

# check_delegate_report <파일> → 위임 가능 점검 항목과 기준 넷 (0건이면 통과)
check_delegate_report() {
  local blk
  need_one "$(group_skill_create_summary "$1")" '--create 요약 제시' "$DG_HEAD"
  blk="$(dg_block "$1")"
  need_all "$blk" '위임 가능 점검 항목' "${DG_TEXT[@]}"
  dg_sub "$blk" "$DG_OPEN" "${DG_OPEN_TEXT[@]}"
  dg_sub "$blk" "$DG_CMD" "${DG_CMD_TEXT[@]}"
  dg_sub "$blk" "$DG_REV" "${DG_REV_TEXT[@]}"
  dg_sub "$blk" "$DG_WRITE" "${DG_WRITE_TEXT[@]}"
}

# dg_pr_signals <git-pr SKILL.md> → 이슈 섹션 설명의 `리스크·주의사항` 항목에서 6칸 신호 번호 행을 들여쓰기를 빼고
dg_pr_signals() {
  awk '/^### Issue: #\[이슈번호\]/ { f = 1; next } f && /^#### 1\. 비즈니스 관점$/ { exit } f' "$1" \
    | item_block '- **리스크·주의사항**: ' | grep -E '^      [0-9]+\. ' | sed -E 's/^ +//'
}

# check_delegate_signals <issue-work SKILL.md> → `되돌리기` 하위 행이 9칸 번호 행 3개이고 git-pr 신호 1~3과 같다 (0건이면 통과)
# 원본은 DG_PR_SKILL 이다. 원본 신호 행이 4개가 아니면 사본 대조의 기준이 흔들리므로 위반으로 낸다.
check_delegate_signals() {
  local rest mine theirs n
  theirs="$(dg_pr_signals "$DG_PR_SKILL")"
  n="$(printf '%s' "$theirs" | grep -c .)"
  [ "$n" -eq 4 ] || echo "git-pr 신호 번호 행 ${n}개 (기대 4개)"
  rest="$(dg_block "$1" | item_block "$DG_REV" | sed 1d)"
  n="$(printf '%s' "$rest" | grep -c .)"
  [ "$n" -eq 3 ] || echo "되돌리기 하위 행 ${n}개 (기대 9칸 신호 번호 행 3개)"
  printf '%s\n' "$rest" | grep -vE '^         [0-9]+\. [^ ]' | grep . | sed 's/^/되돌리기 하위의 9칸 번호 행이 아닌 행: /'
  mine="$(printf '%s\n' "$rest" | sed -E 's/^ +//')"
  [ "$mine" = "$(printf '%s\n' "$theirs" | head -3)" ] || echo '신호 사본: git-pr 신호 1~3과 다름'
}

move_item "$DG_HEAD" '@@없는 행@@' > "$sandbox/dg-no-item.md"
move_item "$DG_HEAD" '  5. **등록**' > "$sandbox/dg-approval.md"
sub_literal "$SKILL" '데이터 변환·삭제' '데이터 변환' > "$sandbox/dg-sig-word.md"
awk '{ print } index($0, "         3. ") == 1 { print "         4. 머지 뒤 저장소 밖에 사본이 남는 변경 (설치·배포된 산출물)" }' \
  "$SKILL" > "$sandbox/dg-sig-fourth.md"
for v in dg-no-item dg-approval dg-sig-word dg-sig-fourth; do
  variant_differs "$SKILL" "$sandbox/$v.md" "위임 가능 점검 사전 점검: $v"
done

assert_structure check_delegate_report "$SKILL"                  pass "위임 가능 점검: 실제 SKILL.md 통과"
assert_structure check_delegate_report "$sandbox/dg-no-item.md"  fail "위임 가능 점검: 항목 삭제 격추"
assert_structure check_delegate_report "$sandbox/dg-approval.md" fail "위임 가능 점검: 항목의 승인 단계 이동 격추"
drop_cases check_delegate_report '위임 가능 점검' "${DG_TEXT[@]}" \
  "$DG_OPEN" "$DG_CMD" "$DG_REV" "$DG_WRITE" \
  "${DG_OPEN_TEXT[@]}" "${DG_CMD_TEXT[@]}" "${DG_REV_TEXT[@]}" "${DG_WRITE_TEXT[@]}"

assert_structure check_delegate_signals "$SKILL"                    pass "위임 기준 신호 사본: 실제 두 SKILL.md 통과"
assert_structure check_delegate_signals "$sandbox/dg-sig-word.md"   fail "위임 기준 신호 사본: 사본 신호 한 낱말 변경 격추"
assert_structure check_delegate_signals "$sandbox/dg-sig-fourth.md" fail "위임 기준 신호 사본: 사본에 넷째 신호 행 추가 격추"

# --- 라벨 결정과 등록 (issue #168) ---------------------------------------------------
#
# 라벨을 붙일지는 승인에서 사용자가 정하고 권장과 다르게 정할 수 있다(AC2).
# 등록 명령은 붙이기로 정한 이슈에 `--label 'agent-ready'`를 붙이고 붙이지 않기로 정한 이슈에는 붙이지 않는다(AC3).
# 승인 단계 범위의 첫 행에서 승인 대상 문구를, `라벨` 항목 블록에서 결정 문구를 센다.
# 등록 단계 범위에서 라벨 있는 명령 행 1개, 라벨 없는 명령 행 1개, 그 밖의 `gh issue create --` 행 0개를 보고 문구를 센다.
# 등록 단계의 bash 코드 블록(펜스 행 사이)마다 `gh issue create --` 행은 1개 이하다. 블록을 통째로 실행해도
# 승인한 등록이 한 번만 일어나게 하기 위해서다(최종 감사 1차 F-1).
# MCP로는 라벨 없는 이슈만 등록하므로 등록 단계 범위에 MCP 라벨 입력 문구(`라벨 입력에`)는 0건이다(D6, 최종 감사 1차 F-2).
# 등록 단계의 `gh issue create --` 행은 들여쓰기를 뺀 글자 전체가 `LR_CMDS`의 두 행과 하나씩 같고 그 밖의 행은 0개다.
# 인자를 더한 변형을 금지 인자 하나씩 찾지 않고 명령 행 전수로 잡기 위해서다(최종 감사 1차 F-3).

# cr_step <파일> <단계 이름> → `--create` 절에서 `  <n>. **<단계 이름>**` 행부터 다음 번호 단계 전까지
cr_step() {
  awk '/^### `--create`$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1" \
    | awk -v h="**$2**" 'match($0, /^  [0-9]+\. /) { if (s) exit; if (index(substr($0, RLENGTH + 1), h) == 1) s = 1 } s'
}

LD_HEAD='     - **라벨**: '
LD_FIRST=('승인 대상은 제목, 초안 파일, 대상 저장소, 라벨 여부다')
LD_TEXT=('라벨을 붙일지는 사용자가 정한다' '요약 제시의 권장과 다르게 붙이거나 붙이지 않기로 정할 수 있고'
         '기준에 못 미친 이슈에도 붙일 수 있다')
LR_LABEL="--label 'agent-ready'"
LR_TEXT=('승인한 제목·초안 파일·대상 저장소·라벨 여부를 그대로 써서'
         "라벨을 붙이기로 정한 이슈는 \`--label 'agent-ready'\`를 붙여 등록하고"
         '붙이지 않기로 정한 이슈는 `--label` 없이 등록한다'
         'MCP로는 라벨을 붙이지 않기로 정한 이슈만 등록하고 이슈 생성 도구에 라벨을 넘기지 않는다')
LR_CMDS=("gh issue create --repo '<대상 저장소>' --title '<제목>' --body-file '.ai/99_workspace/issue-create-body.md' --label 'agent-ready'"
         "gh issue create --repo '<대상 저장소>' --title '<제목>' --body-file '.ai/99_workspace/issue-create-body.md'")

# check_label_decision <파일> → 승인 단계의 승인 대상 문구와 `라벨` 항목 (0건이면 통과)
check_label_decision() {
  local st
  st="$(cr_step "$1" '승인')"
  if [ -z "$st" ]; then echo '--create 승인 단계 범위 없음'; return; fi
  need_all "$(printf '%s\n' "$st" | head -1)" '승인 단계 첫 행' "${LD_FIRST[@]}"
  need_one "$st" '--create 승인' "$LD_HEAD"
  need_all "$(printf '%s\n' "$st" | item_block "$LD_HEAD")" '라벨 항목' "${LD_TEXT[@]}"
}

# check_label_register <파일> → 등록 단계의 라벨 있는·없는 명령 행과 그 전체 글자, 문구 (0건이면 통과)
check_label_register() {
  local st cmds n
  st="$(cr_step "$1" '등록')"
  if [ -z "$st" ]; then echo '--create 등록 단계 범위 없음'; return; fi
  cmds="$(printf '%s\n' "$st" | grep -F -- 'gh issue create --')"
  n="$(printf '%s\n' "$cmds" | grep -cF -- "$LR_LABEL")"
  [ "$n" -eq 1 ] || echo "등록 단계의 [$LR_LABEL] 명령 행 ${n}개 (기대 1개)"
  n="$(printf '%s\n' "$cmds" | grep . | grep -cvF -- '--label')"
  [ "$n" -eq 1 ] || echo "등록 단계의 --label 없는 명령 행 ${n}개 (기대 1개)"
  printf '%s\n' "$cmds" | grep -F -- '--label' | grep -vF -- "$LR_LABEL" | sed 's/^/등록 단계의 그 밖의 명령 행: /'
  printf '%s\n' "$cmds" | sed 's/^ *//' | LA="${LR_CMDS[0]}" LB="${LR_CMDS[1]}" awk '
    $0 == "" { next }
    $0 == ENVIRON["LA"] { a++; next }
    $0 == ENVIRON["LB"] { b++; next }
    { print "등록 단계의 기대와 글자가 다른 명령 행: " $0 }
    END { if (a != 1) print "등록 단계의 라벨 있는 명령 행 전체 글자 일치 " a + 0 "개 (기대 1개)"
          if (b != 1) print "등록 단계의 라벨 없는 명령 행 전체 글자 일치 " b + 0 "개 (기대 1개)" }'
  printf '%s\n' "$st" | awk '/^ *```/ { if (f) { if (n > 1) print "등록 단계의 코드 블록 하나에 등록 명령 행 " n "개 (기대 1개 이하)"; f = 0 }
    else { f = 1; n = 0 } next } f && index($0, "gh issue create --") { n++ }'
  printf '%s\n' "$st" | grep -F -- '라벨 입력에' | sed 's/^/등록 단계의 MCP 라벨 입력 문구 행: /'
  need_all "$st" '--create 등록 단계' "${LR_TEXT[@]}"
}

move_item "$LD_HEAD" '  4. **승인**' > "$sandbox/ld-summary.md"
awk '!(index($0, "gh issue create --") && index($0, "--label")) ' "$SKILL" > "$sandbox/lr-no-labeled.md"
awk '!(index($0, "gh issue create --") && !index($0, "--label")) ' "$SKILL" > "$sandbox/lr-no-plain.md"
LR_LABEL="$LR_LABEL" awk '{ if (index($0, "gh issue create --") && (i = index($0, " " ENVIRON["LR_LABEL"])))
  $0 = substr($0, 1, i - 1) substr($0, i + 1 + length(ENVIRON["LR_LABEL"])); print }' "$SKILL" > "$sandbox/lr-drop-arg.md"
# 두 등록 명령 코드 블록을 하나로 합친다: 첫 등록 명령 행 뒤의 닫는 펜스부터 다음 여는 펜스까지 지운다.
awk '{ l[NR] = $0 } END {
  for (i = 1; i <= NR; i++) if (index(l[i], "gh issue create --")) { I = i; break }
  for (b = I + 1; I && b <= NR && l[b] !~ /^ *```$/; b++) ;
  for (o = b + 1; I && o <= NR && l[o] !~ /^ *```/; o++) ;
  for (i = 1; i <= NR; i++) if (!(I && o <= NR && i >= b && i <= o)) print l[i]
}' "$SKILL" > "$sandbox/lr-merge.md"
awk '{ if (index($0, "gh issue create --") && index($0, "--label '\''agent-ready'\''")) $0 = $0 " --label '\''other'\''"; print }' \
  "$SKILL" > "$sandbox/lr-extra-label.md"
awk '{ if (index($0, "gh issue create --") && !index($0, "--label")) $0 = $0 " --milestone '\''v1'\''"; print }' \
  "$SKILL" > "$sandbox/lr-extra-milestone.md"
for v in ld-summary lr-no-labeled lr-no-plain lr-drop-arg lr-merge lr-extra-label lr-extra-milestone; do
  variant_differs "$SKILL" "$sandbox/$v.md" "라벨 결정·등록 사전 점검: $v"
done

assert_structure check_label_decision "$SKILL"                  pass "라벨 결정: 실제 SKILL.md 통과"
assert_structure check_label_decision "$sandbox/ld-summary.md"  fail "라벨 결정: 라벨 항목의 요약 제시 단계 이동 격추"
drop_cases check_label_decision '라벨 결정' "${LD_FIRST[@]}" "$LD_HEAD" "${LD_TEXT[@]}"

assert_structure check_label_register "$SKILL"                     pass "라벨 등록: 실제 SKILL.md 통과"
assert_structure check_label_register "$sandbox/lr-no-labeled.md" fail "라벨 등록: 라벨 있는 명령 행 삭제 격추"
assert_structure check_label_register "$sandbox/lr-no-plain.md"   fail "라벨 등록: 라벨 없는 명령 행 삭제 격추"
assert_structure check_label_register "$sandbox/lr-drop-arg.md"   fail "라벨 등록: 라벨 있는 명령 행의 --label 인자 삭제 격추"
assert_structure check_label_register "$sandbox/lr-merge.md"      fail "라벨 등록: 두 등록 명령 코드 블록 합치기 격추"
assert_structure check_label_register "$sandbox/lr-extra-label.md"     fail "라벨 등록: 라벨 있는 명령 행의 --label 인자 추가 격추"
assert_structure check_label_register "$sandbox/lr-extra-milestone.md" fail "라벨 등록: 라벨 없는 명령 행의 --milestone 인자 추가 격추"
drop_cases check_label_register '라벨 등록' "${LR_TEXT[@]}"

# --- 라벨 생성 (issue #168) -----------------------------------------------------------
#
# 대상 저장소에 `agent-ready` 라벨이 없으면 승인 없이 라벨을 만들지 않고, 승인하면 라벨을 만든 뒤 이슈를 등록한다(AC4).
# 승인 단계 범위의 `라벨 생성` 항목(아래에 조회 명령 코드 블록이 있다)에서 조회 명령 행과 승인 순서·조회 실패·MCP 문구를,
# 등록 단계 범위에서 생성 명령 행과 생성 실패 문구를 센다. 등록 단계 안에서 생성 명령 행이 첫 등록 명령 행보다 앞이고,
# 파일 전체의 `gh label create` 행에 `--force`가 없어야 한다(D11: 이미 있는 라벨의 설명과 색을 덮어쓰지 않는다).
# `gh`를 쓸 수 없으면 라벨 유무를 조회하지 않으므로 승인 단계 범위에 MCP 라벨 조회 문구(`라벨 조회 도구`)는 0건이다(D6).
# 파일 전체의 `gh label create ` 행은 들여쓰기를 뺀 글자 전체가 `LC_REGISTER`의 생성 명령 행과 같다.
# `--color` 같은 인자를 더한 변형도 잡기 위해서다(D8, 최종 감사 1차 F-3).

# item_span <행 머리> → 표준 입력에서 그 머리로 시작하는 행부터, 빈 줄을 건너뛰며 들여쓰기가 머리보다 깊은 행
# item_block 은 빈 줄에서 멈추므로 아래에 코드 블록(앞뒤 빈 줄)이 있는 항목은 이 함수로 읽는다.
item_span() {
  awk -v l="$1" 'BEGIN { match(l, /^ */); d = RLENGTH }
    index($0, l) == 1 { s = 1; print; next }
    s { if ($0 == "") { print; next } match($0, /^ */); if (RLENGTH > d) print; else s = 0 }'
}

LC_HEAD='     - **라벨 생성**: '
LC_APPROVE=("gh label list --repo '<대상 저장소>' --search 'agent-ready' --json name -q '.[].name'"
            '대소문자를 구분하지 않고 `agent-ready`와 같은 줄이 있으면 라벨이 있는 것으로 본다'
            '라벨이 없고 라벨을 붙이기로 정하면 라벨 생성도 승인 대상에 넣는다' '승인 없이 라벨을 만들지 않는다'
            '승인 답에서 라벨을 붙이기로 바꿨는데 라벨이 없으면 라벨 생성을 넣어 승인을 다시 묻는다'
            '라벨이 이미 있으면 만들지 않고 설명과 색을 바꾸지 않는다'
            '조회하지 못하면 그 사실을 알리고 라벨을 붙이기로 정한 이슈는 등록하지 않는다'
            '붙이지 않기로 정한 이슈의 등록은 막지 않는다'
            '`gh`를 쓸 수 없으면 라벨 유무를 조회하지 않는다'
            '라벨을 붙이기로 정했으면 라벨 유무와 관계없이 MCP로 등록하지 않고'
            '그 사실을 알린 뒤 라벨 없이 등록할지 다시 승인받는다'
            'MCP에는 라벨을 만드는 도구가 없고, MCP 이슈 생성 도구는 라벨을 붙일 권한이 없으면 라벨을 뺀 채 이슈를 만들기 때문이다')
LC_REGISTER=('라벨 생성을 승인했으면 등록 명령 전에 아래 명령으로 라벨을 만든다'
             "gh label create 'agent-ready' --repo '<대상 저장소>' --description '에이전트가 끝까지 처리할 수 있는 이슈'"
             '라벨을 만들지 못하면 이슈를 등록하지 않고 오류를 보고하며, 초안 파일은 남긴다')

# check_label_create <파일> → 승인 단계의 라벨 생성 항목, 등록 단계의 생성 명령과 순서, --force 없음, 생성 명령 행 전체 글자 (0건이면 통과)
check_label_create() {
  local ap rg lc ic
  ap="$(cr_step "$1" '승인')"
  rg="$(cr_step "$1" '등록')"
  need_one "$ap" '--create 승인' "$LC_HEAD"
  need_all "$(printf '%s\n' "$ap" | item_span "$LC_HEAD")" '라벨 생성 항목' "${LC_APPROVE[@]}"
  printf '%s\n' "$ap" | grep -F -- '라벨 조회 도구' | sed 's/^/승인 단계의 MCP 라벨 조회 문구 행: /'
  need_all "$rg" '--create 등록 단계' "${LC_REGISTER[@]}"
  lc="$(printf '%s\n' "$rg" | grep -nF -- 'gh label create ' | head -1 | cut -d: -f1)"
  ic="$(printf '%s\n' "$rg" | grep -nF -- 'gh issue create --' | head -1 | cut -d: -f1)"
  if [ -z "$lc" ] || [ -z "$ic" ]; then echo '등록 단계에 생성 명령 행이나 등록 명령 행 없음'
  elif [ "$lc" -gt "$ic" ]; then echo "등록 단계의 생성 명령 행(${lc}행)이 첫 등록 명령 행(${ic}행)보다 뒤"; fi
  grep -nF -- 'gh label create ' "$1" | grep -F -- '--force' | sed 's/^/--force 를 쓴 생성 명령 행: /'
  grep -nF -- 'gh label create ' "$1" | LC="${LC_REGISTER[1]}" awk '{ i = index($0, ":"); t = substr($0, i + 1)
    sub(/^ */, "", t); if (t != ENVIRON["LC"]) print "기대와 글자가 다른 생성 명령 행: " $0 }'
}

# 생성 명령 코드 블록(펜스 포함)을 그 뒤 첫 등록 명령 코드 블록의 닫는 펜스 다음으로 옮긴다.
awk '{ l[NR] = $0 } END {
  for (i = 1; i <= NR; i++) if (!L && index(l[i], "gh label create '\''")) L = i
  if (L) {
    for (a = L; a > 1 && l[a] !~ /^ *```/; a--) ;
    for (b = L + 1; b < NR && l[b] !~ /^ *```$/; b++) ;
    for (i = b + 1; i <= NR; i++) if (index(l[i], "gh issue create --")) { I = i; break }
    for (c = I; I && c < NR && l[c] !~ /^ *```$/; c++) ;
  }
  for (i = 1; i <= NR; i++) {
    if (L && I && i >= a && i <= b) continue
    print l[i]
    if (L && I && i == c) { print ""; for (j = a; j <= b; j++) print l[j] }
  }
}' "$SKILL" > "$sandbox/lc-reverse.md"
awk '{ if (index($0, "gh label create '\''")) $0 = $0 " --force"; print }' "$SKILL" > "$sandbox/lc-force.md"
awk '{ if (index($0, "gh label create '\''")) $0 = $0 " --color '\''FF0000'\''"; print }' "$SKILL" > "$sandbox/lc-color.md"
for v in lc-reverse lc-force lc-color; do
  variant_differs "$SKILL" "$sandbox/$v.md" "라벨 생성 사전 점검: $v"
done

assert_structure check_label_create "$SKILL"                 pass "라벨 생성: 실제 SKILL.md 통과"
assert_structure check_label_create "$sandbox/lc-reverse.md" fail "라벨 생성: 생성 명령 코드 블록의 등록 명령 뒤 이동 격추"
assert_structure check_label_create "$sandbox/lc-force.md"   fail "라벨 생성: 생성 명령 행의 --force 추가 격추"
assert_structure check_label_create "$sandbox/lc-color.md"   fail "라벨 생성: 생성 명령 행의 --color 추가 격추"
drop_cases check_label_create '라벨 생성' "$LC_HEAD" "${LC_APPROVE[@]}" "${LC_REGISTER[@]}"

# --- 위임 경로: 경로 선택·기록·승인 범위 (issue #169) ---------------------------------
#
# 위임 경로의 규칙은 SKILL.md `## 이슈 완료 시` 바로 뒤의 `## 위임 경로` 절 한 곳에 둔다(plan `설계 결정` 시스템 구성).
# 절 안의 항목은 `- **<이름>**: ` 머리로 1개씩 두고, 문구는 그 항목 범위(코드 블록과 하위 항목 포함) 안에서만 센다.
# 다른 절로 옮긴 항목과 문구는 세지 않는다.
# 경로는 시작 선택에서 정하고 이슈의 라벨을 읽지 않는다(#178 AC4). 이슈의 라벨을 조회하는 명령 행은 파일 전체에 0개이고,
# `--create`의 라벨 조회·생성·부착 명령은 남는다. "새 이슈 시작 시" 1단계 앞에 경로 선택을 가리키는 항목 1개를 둔다.
# 사용자가 경로를 정하고 정한 경로는 summary 템플릿 `## 모델 기록`의 첫 `### Task ` 앞 `진행 경로` 줄 1개에 남는다(AC2).
# 위임 승인은 드래프트 PR까지 다시 묻지 않는 승인이고 커밋·push를 포함하며, `--resume`은 위임 경로면 묻지 않고 이어 간다(AC3).

DL_HEAD_SEL='- **경로 선택**: '
DL_HEAD_REC='- **경로 기록**: '
DL_HEAD_SCOPE='- **승인 범위**: '
DL_HEAD_RESUME='- **재개**: '
DL_SUB_LABEL='  - **라벨과 승인**: '
DL_START_HEAD='- **위임 경로**: '
DLR_CMD="gh issue view '<앞자리 0 제거한 이슈 번호>' --repo '<대상 저장소>' --json labels -q '.labels[].name'"
DLR_HEAD=('위임 경로는 이슈를 시작할 때 한 번 승인받아 드래프트 PR까지 사용자를 기다리지 않고 진행하는 경로다')
DLR_SEL=('"새 이슈 시작 시" 1단계 전에 `## 진행 방식`의 시작 선택에서 정한다'
         '시작 승인 후 위임을 고르면 위임 경로이고, 단계별 승인을 고르면 기존 경로다')
DLR_LABEL=('이슈의 라벨을 조회하지 않는다' '`agent-ready` 라벨이 있는지에 따라 권장과 승인 범위를 바꾸지 않는다'
           '라벨을 붙일 권한이 있는 누구나 PR 제출을 승인한 셈이 되기 때문이다')
DLR_CREATE=("gh label list --repo '<대상 저장소>' --search 'agent-ready'" "gh label create 'agent-ready' --repo '<대상 저장소>'" "--label 'agent-ready'")
DLR_START=('1단계 전에 `## 위임 경로`의 경로 선택을 한다')
DLR_WF=('위임 경로: 이슈를 시작할 때 사용자가 시작 승인 후 위임을 고르면 드래프트 PR까지 사용자를 기다리지 않고 진행한다')
DLC_SEL=('경로는 사용자가 정하고 권장과 다른 경로로 정할 수 있다' 'AI가 스스로 경로를 고르지 않는다')
DLC_REC=('정한 경로는 summary `진행 경로` 줄에 `위임`이나 `기존`으로 적는다' '이 줄은 3-2에서 summary를 만들 때 적는다'
         '그 전에 세션이 끊기면 `--resume`은 `## 진행 방식`의 `재개와 정리`대로 시작 선택을 다시 받는다')
DLC_TPL_HEAD='- **진행 경로**: '
DLC_TPL_VALS=('`위임`' '`기존`' '`기존(위임 중단: <사유>)`')
DLS_SCOPE=('위임 경로를 승인하면 그 승인이 드래프트 PR 제출까지의 승인이 된다'
           '드래프트 PR을 만들 때까지 사용자에게 승인을 다시 묻지 않는다'
           '커밋과 작업 브랜치 push도 이 승인에 포함한다'
           '승인 질의 없이 제출하는 PR은 위임 경로 이슈의 드래프트 PR뿐이다')
DLS_RESUME=('`--resume`은 summary `진행 경로`가 `위임`이면 상황을 보고한 뒤 진행 여부를 묻지 않고 이어 간다')
DLS_RESUME_STEP=('summary `진행 경로`가 `위임`이면 `## 위임 경로`의 재개를 따른다')

# dl_section <파일> → `## 위임 경로` 절
dl_section() { h2_section "$1" '위임 경로'; }

# dl_item <파일> <행 머리> → `## 위임 경로` 절에서 그 머리의 항목 범위(코드 블록·하위 항목 포함)
dl_item() { dl_section "$1" | item_span "$2"; }

# check_dlg_place <파일> → `## 위임 경로` 절이 1개이고 `## 이슈 완료 시` 바로 뒤에 있다 (0건이면 통과)
check_dlg_place() {
  local got
  got="$(grep -c '^## 위임 경로$' "$1")"
  [ "$got" -eq 1 ] || echo "## 위임 경로 제목 ${got}개 (기대 1개)"
  got="$(grep -E '^## ' "$1" | sed 's/^## //' | tr '\n' '|')"
  case "$got" in
    (*'|이슈 완료 시|위임 경로|'*) ;;
    (*) echo '## 위임 경로의 자리가 ## 이슈 완료 시 바로 뒤가 아님' ;;
  esac
}

# check_dlg_recommend <파일> → 절 첫 문단, 경로 선택 항목과 라벨과 승인, 라벨 조회 명령 0건, `--create`의 라벨 명령, 새 이슈 시작 시 첫머리 (0건이면 통과)
check_dlg_recommend() {
  local sec it
  check_dlg_place "$1"
  sec="$(dl_section "$1")"
  need_one "$sec" '위임 경로 절' "$DL_HEAD_SEL"
  it="$(dl_item "$1" "$DL_HEAD_SEL")"
  need_all "$it" '경로 선택 항목' "${DLR_SEL[@]}"
  need_one "$it" '경로 선택 항목' "$DL_SUB_LABEL"
  need_all "$(printf '%s\n' "$it" | item_block "$DL_SUB_LABEL")" '라벨과 승인 하위 항목' "${DLR_LABEL[@]}"
  it="$(printf '%s\n' "$sec" | awk '/^- / { exit } { print }')"
  need_all "$it" '위임 경로 첫 문단' "${DLR_HEAD[@]}"
  printf '%s\n' "$it" | grep -F 'agent-ready' | cut -c1-90 | sed 's/^/위임 경로 첫 문단에 라벨 전제: /'
  grep -nE -- '--json [^ ]*labels|gh issue (view|list) .*label' "$1" | cut -c1-120 | sed 's/^/이슈 라벨 조회 명령: /'
  need_all "$(opt_section "$1" --create)" '--create 절' "${DLR_CREATE[@]}"
  it="$(start_section "$1" | awk '/^1\. / { exit } { print }')"
  need_one "$it" '새 이슈 시작 시 1단계 앞' "$DL_START_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$DL_START_HEAD")" '새 이슈 시작 시 위임 경로 항목' "${DLR_START[@]}"
}

# check_dlg_recommend_wf <workflow 템플릿> → 위임 경로 단락이 라벨을 전제로 하지 않는다 (0건이면 통과)
check_dlg_recommend_wf() {
  local l
  l="$(grep -F -- '위임 경로: ' "$1" | grep -v '^ ')"
  need_all "$l" 'workflow 위임 경로 단락' "${DLR_WF[@]}"
  grep -nF 'agent-ready' "$1" | cut -c1-90 | sed 's/^/workflow 템플릿에 라벨 전제: /'
}

# check_dlg_record <파일> → 사용자 결정 문구와 경로 기록 항목 (0건이면 통과)
check_dlg_record() {
  need_all "$(dl_item "$1" "$DL_HEAD_SEL")" '경로 선택 항목' "${DLC_SEL[@]}"
  need_one "$(dl_section "$1")" '위임 경로 절' "$DL_HEAD_REC"
  need_all "$(dl_item "$1" "$DL_HEAD_REC")" '경로 기록 항목' "${DLC_REC[@]}"
}

# check_dlg_record_tpl <summary 템플릿> → `## 모델 기록`의 첫 `### Task ` 앞 `진행 경로` 줄 1개와 값 셋 (0건이면 통과)
check_dlg_record_tpl() {
  local l v n
  n="$(grep -cF -- "$DLC_TPL_HEAD" "$1")"
  [ "$n" -eq 1 ] || echo "summary 템플릿의 진행 경로 줄 ${n}개 (기대 1개)"
  l="$(awk '/^## 모델 기록$/ { s = 1; next } /^### Task / || (s && /^## /) { exit } s' "$1" | grep -F -- "$DLC_TPL_HEAD")"
  [ -n "$l" ] || { echo '모델 기록의 첫 ### Task 앞에 진행 경로 줄 없음'; return; }
  for v in "${DLC_TPL_VALS[@]}"; do
    printf '%s\n' "$l" | grep -qF -- "$v" || echo "진행 경로 줄에 값 [$v] 안내 없음"
  done
}

# check_dlg_scope <파일> → 승인 범위·재개 항목과 `--resume` 4단계 (0건이면 통과)
check_dlg_scope() {
  local sec
  sec="$(dl_section "$1")"
  need_one "$sec" '위임 경로 절' "$DL_HEAD_SCOPE"
  need_one "$sec" '위임 경로 절' "$DL_HEAD_RESUME"
  need_all "$(dl_item "$1" "$DL_HEAD_SCOPE")"  '승인 범위 항목' "${DLS_SCOPE[@]}"
  need_all "$(dl_item "$1" "$DL_HEAD_RESUME")" '재개 항목' "${DLS_RESUME[@]}"
  need_all "$(opt_step "$1" '--resume' 4)" '--resume 4단계' "${DLS_RESUME_STEP[@]}"
}

# 절 이동: `## 위임 경로` 절 전체를 파일 끝으로 옮긴다.
awk '/^## 위임 경로$/ { s = 1 } s && /^## / && !/^## 위임 경로$/ { s = 0 } s { buf = buf $0 "\n"; next } { print } END { printf "%s", buf }' \
  "$SKILL" > "$sandbox/dl-sec-end.md"
move_item "$DL_HEAD_SEL" '## 이슈 완료 시' > "$sandbox/dl-sel-out.md"
move_item "$DL_HEAD_REC" '## 이슈 완료 시' > "$sandbox/dl-rec-out.md"
move_item "$DL_HEAD_SCOPE" '## 이슈 완료 시' > "$sandbox/dl-scope-out.md"
move_item "$DL_HEAD_RESUME" '## 이슈 완료 시' > "$sandbox/dl-resume-out.md"
move_item "$DL_START_HEAD" '## 진행 루프' > "$sandbox/dl-start-out.md"
add_after "$DL_HEAD_SEL" "  ${DLR_CMD}" > "$sandbox/dl-cmd-back.md"
add_after "$DL_HEAD_SEL" "  ${DLR_CMD/--json labels/--json title,labels}" > "$sandbox/dl-cmd-arg.md"
add_after '## 진행 방식' "${DLR_CMD}" > "$sandbox/dl-cmd-other.md"
sub_literal "$SKILL" '위임 경로는 이슈를 시작할 때' '위임 경로는 `agent-ready` 라벨이 붙은 이슈를 시작할 때' > "$sandbox/dl-head-label.md"
for v in dl-sec-end dl-sel-out dl-rec-out dl-scope-out dl-resume-out dl-start-out dl-cmd-back dl-cmd-arg dl-cmd-other dl-head-label; do
  variant_differs "$SKILL" "$sandbox/$v.md" "위임 경로 사전 점검: $v"
done

assert_structure check_dlg_recommend "$SKILL"                  pass "위임 경로 권장: 실제 SKILL.md 통과"
assert_structure check_dlg_recommend "$sandbox/dl-sec-end.md"  fail "위임 경로 권장: 위임 경로 절의 파일 끝 이동 격추"
assert_structure check_dlg_recommend "$sandbox/dl-sel-out.md"  fail "위임 경로 권장: 경로 선택 항목의 다른 절 이동 격추"
assert_structure check_dlg_recommend "$sandbox/dl-start-out.md" fail "위임 경로 권장: 새 이슈 시작 시 위임 경로 항목의 다른 절 이동 격추"
assert_structure check_dlg_recommend "$sandbox/dl-cmd-back.md"  fail "위임 경로 권장: 라벨 조회 명령 되돌리기 격추"
assert_structure check_dlg_recommend "$sandbox/dl-cmd-arg.md"   fail "위임 경로 권장: 인자를 바꾼 라벨 조회 명령 격추"
assert_structure check_dlg_recommend "$sandbox/dl-cmd-other.md" fail "위임 경로 권장: 다른 절의 라벨 조회 명령 격추"
assert_structure check_dlg_recommend "$sandbox/dl-head-label.md" fail "위임 경로 권장: 절 첫 문단의 라벨 전제 격추"
drop_cases check_dlg_recommend '위임 경로 권장' "$DL_HEAD_SEL" "$DL_SUB_LABEL" "$DL_START_HEAD" \
  "${DLR_HEAD[@]}" "${DLR_SEL[@]}" "${DLR_LABEL[@]}" "${DLR_CREATE[@]}" "${DLR_START[@]}"
assert_structure check_dlg_recommend_wf "$WORKFLOW_TPL" pass "위임 경로 권장: 실제 workflow 템플릿 통과"
tpl_drop_cases check_dlg_recommend_wf '위임 경로 권장 workflow' "$WORKFLOW_TPL" "${DLR_WF[@]}"

assert_structure check_dlg_record "$SKILL"                 pass "위임 경로 기록: 실제 SKILL.md 통과"
assert_structure check_dlg_record "$sandbox/dl-rec-out.md" fail "위임 경로 기록: 경로 기록 항목의 다른 절 이동 격추"
drop_cases check_dlg_record '위임 경로 기록' "$DL_HEAD_REC" "${DLC_SEL[@]}" "${DLC_REC[@]}"

awk -v h="$DLC_TPL_HEAD" 'index($0, h) != 1' "$SUMMARY_TPL" > "$sandbox/dl-tpl-del.md"
awk -v h="$DLC_TPL_HEAD" 'index($0, h) == 1 { buf = $0; next } { print } /^### Task / && buf != "" && !d { print buf; d = 1 }' \
  "$SUMMARY_TPL" > "$sandbox/dl-tpl-task.md"
awk -v h="$DLC_TPL_HEAD" '{ print } index($0, h) == 1 { print }' "$SUMMARY_TPL" > "$sandbox/dl-tpl-dup.md"
for v in dl-tpl-del dl-tpl-task dl-tpl-dup; do
  variant_differs "$SUMMARY_TPL" "$sandbox/$v.md" "위임 경로 기록 템플릿 사전 점검: $v"
done
assert_structure check_dlg_record_tpl "$SUMMARY_TPL"             pass "위임 경로 기록: 실제 summary 템플릿 통과"
assert_structure check_dlg_record_tpl "$sandbox/dl-tpl-del.md"  fail "위임 경로 기록: 진행 경로 줄 삭제 격추"
assert_structure check_dlg_record_tpl "$sandbox/dl-tpl-task.md" fail "위임 경로 기록: 진행 경로 줄의 Task 블록 이동 격추"
assert_structure check_dlg_record_tpl "$sandbox/dl-tpl-dup.md"  fail "위임 경로 기록: 진행 경로 줄 중복 격추"
for v in "${DLC_TPL_VALS[@]}"; do
  drop_literal "$SUMMARY_TPL" "$v" > "$sandbox/dl-tpl-val.md"
  assert_structure check_dlg_record_tpl "$sandbox/dl-tpl-val.md" fail "위임 경로 기록: 진행 경로 값 [$v] 삭제 격추"
done

assert_structure check_dlg_scope "$SKILL"                    pass "위임 경로 승인 범위: 실제 SKILL.md 통과"
assert_structure check_dlg_scope "$sandbox/dl-scope-out.md"  fail "위임 경로 승인 범위: 승인 범위 항목의 다른 절 이동 격추"
assert_structure check_dlg_scope "$sandbox/dl-resume-out.md" fail "위임 경로 승인 범위: 재개 항목의 다른 절 이동 격추"
drop_cases check_dlg_scope '위임 경로 승인 범위' "$DL_HEAD_SCOPE" "$DL_HEAD_RESUME" \
  "${DLS_SCOPE[@]}" "${DLS_RESUME[@]}" "${DLS_RESUME_STEP[@]}"

# --- 위임 경로: 생략·완료 조건·AC 판정·이슈 댓글 (issue #169) ---------------------------
#
# 위임 경로는 사용자 질의 단계 넷을 건너뛰고 summary `생략한 단계` 줄에 적는다(AC4). 넷과 이름 없는 질의의 기본값은
# `## 위임 경로` 절의 하위 목록이고, 하위 항목 이름을 전부 이어 붙여 닫힌 목록으로 견준다.
# 교차 감사를 받지 않고 `최종 audit 모델` 행의 `생략` 기록으로 완료 조건을 채운다(AC5).
# 모든 AC의 판정을 실행해 `위임 실행 <짧은 SHA>`로 적고, 통과하지 못하면 드래프트 PR을 만들지 않는다(AC6).
# 이슈 댓글을 등록하지 않고 초안 파일을 archive에 남긴다(AC7).
# 다른 절에는 `## 위임 경로`를 가리키는 문장만 두며, 그 문장은 자리(소절·단계·항목) 범위 안에서만 센다.

WORKFLOW_TPL_DW="$HERE/../templates/issue-workflow-template.md"
DW_SKIP_HEAD='- **생략 단계**: '
DW_SKIP_TEXT=('위임 경로는 아래 넷을 사용자에게 묻지 않고 건너뛴다' '건너뛴 단계는 summary `생략한 단계` 줄에 `<단계>(생략)`으로 적는다'
              '생략 단계는 이 넷이 전부다')
DW_SKIP_NAMES='요구사항 승인|계획 감사 질의|이슈 본문 갱신 질의|완료 확인의 결정|'
DW_SKIP_REQ=('"새 이슈 시작 시" 3-1의 승인을 받지 않고 3-2로 간다'
             '시작 선택에서 사용자가 이슈 본문의 범위로 위임을 승인했고 사용자 결정이 필요한 항목이 열려 있지 않은 이슈이기 때문이다')
DW_SKIP_AUDIT=('5단계를 묻지 않고 건너뜀으로 처리한다' 'summary `계획 audit 모델` 행과 `계획 감사` 줄에 `생략`을 적는다')
DW_SKIP_BODY=('6단계를 묻지 않고 거절과 같게 이슈 본문을 바꾸지 않으며 spec의 AC를 기준으로 둔다'
              'summary `이슈 본문 갱신` 줄에는 대상이면 `생략 · <AC 번호>`를, 대상이 아니면 `대상 아님`을 적는다')
DW_SKIP_DONE=('사용자에게 묻지 않고 아래 `완료 확인의 결정`으로 정한다')
DW_KEEP_HEAD='- **그대로 하는 단계**: '
DW_KEEP_TEXT=('3-1 질문 단계, 계획 종료 게이트, Task 0은 그대로 수행한다' '사용자에게 물을 것이 나오면 `중단 조건`의 첫째로 처리하고'
              '문서에 적기만 하면 되는 결정은 멈추지 않고 이어 간다' '이슈 본문에 근거가 없는 요구사항이 필요해지는 것도 `중단 조건`의 첫째다')
DW_ASK_HEAD='- **이름 없는 질의**: '
DW_ASK_TEXT=('생략 단계 넷에 이름이 나오지 않은 질의는 묻지 않고 아래 기본값으로 처리한다'
             'summary `생략한 단계` 줄에 `<단계>(<처리 값>)`를 `, `로 이어 적는다' '기본값은 되돌리기 쉬운 쪽이다')
DW_ASK_NAMES='커밋과 작업 브랜치 push|원장 함께 해소 후보|판정 수단|보류 항목 원장 등재, 원장 해소 기재, git-pr 문서 동기화 반영|`--clear`의 99_workspace 정리|git-pr 유형 확인|git-pr 임시 파일 삭제 질의|배포 후 확인 후보|'
DW_ASK_SUB=('  - 커밋과 작업 브랜치 push: |`승인 범위`대로 위임 승인에 포함한다'
            '  - 원장 함께 해소 후보: |포함하지 않는다. 원인 파일을 바꾸면 git-pr 원장 대조가 PR 본문의 건너뛴 목록에 올린다'
            '  - 판정 수단: |권장대로 정한다'
            '  - 보류 항목 원장 등재, 원장 해소 기재, git-pr 문서 동기화 반영: |하지 않고 PR 본문의 건너뛴 목록에 적는다'
            '  - `--clear`의 99_workspace 정리: |`이슈 댓글과 정리`대로 한다'
            '  - git-pr 유형 확인: |드래프트로 정한다'
            '  - git-pr 임시 파일 삭제 질의: |묻지 않고 보존한다'
            '  - 배포 후 확인 후보: |생기면 이슈 본문 수정이 필요하므로 `중단 조건`의 넷째로 멈춘다')
DW_DECIDE_HEAD='- **완료 확인의 결정**: '
DW_DECIDE_TEXT=('모든 일반 Task가 완료되고 `테스트 계획`의 모든 줄이 실행 결과로 통과하면 summary `루프 기록`의 `결정`에 `마무리`를 적는다'
                '그 밖이면 `AC 판정 실패`를 따른다'
                '`테스트 계획`에 `[QD]`·`[ND]` 줄이 필요해지면 명령으로 판정할 수 없는 AC가 생긴 것이라 `중단 조건`의 첫째로 멈춘다')
DW_ENTRY_HEAD='- **Task N 진입**: '
DW_ENTRY_TEXT=('`구현 검증 커밋`이 비어 있어 `### 마무리`의 `들어가기 전 판별`이 늘 바뀐 것으로 걸리므로 이 판별을 하지 않는다'
               '마지막 판정 뒤의 변경은 Task N 전체 회귀가 `테스트 계획`의 모든 줄을 다시 실행해 본다')
DW_PTR_HEAD='- **위임 경로**: '
DW_PTR_DONE=('위임 경로는 권장과 질의 없이 `결정`을 정한다' '`## 위임 경로`의 `완료 확인의 결정`을 따른다')
DW_PTR_FINISH=('위임 경로는 이 판별을 하지 않고 `## 위임 경로`의 `Task N 진입`을 따른다')
DW_PTR_LEDGER=('위임 경로는 이 단계의 원장 해소 기재와 보류 항목 질의를 하지 않는다' '`## 위임 경로`의 `이름 없는 질의`를 따른다')
DW_TPL_SKIP='- **생략한 단계**: '
DW_TPL_SKIP_VAL=('`<단계>(<처리 값>)`' '`, `')
DW_TPL_BODY=('`생략 · <AC 번호>`')
DW_WF_TEXT=('위임 경로: ' '요구사항 승인, 계획 감사 질의, 이슈 본문 갱신 질의, 완료 확인의 결정을 건너뛰고' '교차 감사를 받지 않고'
            '`위임 실행 <짧은 SHA>`' 'issue-work SKILL.md `## 위임 경로`')
DW_AUDIT_HEAD='- **교차 감사 생략**: '
DW_AUDIT_TEXT=('위임 경로는 교차 감사를 받지 않고 사용자의 드래프트 PR 점검이 그 자리를 맡는다'
               'summary `최종 audit 모델` 행에는 완료 확인에서 `결정`에 `마무리`를 적을 때 모델 칸과 effort 칸에 `생략`을 적는다'
               '이 생략 기록으로 이슈 완료 조건을 채운다' '그 전에 위임 경로를 멈추면 비워 둔 채 기존 경로대로 교차 감사를 받는다'
               '완료 확인 뒤 Task N 전체 회귀가 실패해 멈추면 적어 둔 `생략`을 비우고'
               '`루프 기록`은 `### 마무리`의 `구현을 고칠 때`를 따라 다음 회차 행을 더한다'
               'plan Task N의 교차 벤더 `[QD]` 두 줄은 이 생략 기록으로 채운 것으로 본다')
DW_PTR_VERIFY=('위임 경로는 교차 감사를 받지 않는다' '`## 위임 경로`의 `교차 감사 생략`을 따른다')
DW_PTR_DONE1=('위임 경로는 `최종 audit 모델` 행에 적은 `생략` 기록으로 이 조건을 채운다' '`## 위임 경로`의 `교차 감사 생략`을 따른다')
DW_TPL_AUDIT=('위임 경로는 완료 확인에서 `마무리`를 적을 때 `생략`' '위임 경로는 `생략`')
DW_TPL_QD='위임 경로는 summary `최종 audit 모델` 행의 `생략` 기록으로 위 두 `[QD]` 줄을 채운 것으로 본다'
DW_JUDGE_HEAD='- **AC 판정 기록**: '
DW_JUDGE_TEXT=('위임 경로는 모든 AC의 판정을 실행해 결과를 plan `테스트 계획`의 `확인` 칸에 `위임 실행 <짧은 SHA>`로 적는다'
               'SHA는 그 줄이 통과한 실행의 커밋이다' '감사 회차 대신 이 값이 PR의 완료의 정의 대조 근거가 된다'
               '통과하지 못한 AC가 있으면 드래프트 PR을 만들지 않는다')
DW_TPL_CONFIRM=('위임 경로는 `[D]` 줄에 그 줄이 통과한 실행의 커밋을 `위임 실행 <짧은 SHA>`로 적는다')
DW_TPL_STEP3=('위임 경로는 `테스트 계획`의 그 AC 줄이 모두 `위임 실행`인 AC를 체크한다')
DW_TPL_STEP6=('위임 경로의 드래프트 PR은 승인 질의 없이 제출한다')
DW_CMT_HEAD='- **이슈 댓글과 정리**: '
DW_CMT_TEXT=('`--clear` 3단계에서 이슈 댓글을 등록하지 않고 댓글 초안 파일을 남긴다'
             '외부 쓰기를 드래프트 PR 하나로 두기 위해서이고, 작업 요약은 PR 본문에 들어간다'
             '`--clear` 5단계는 파일을 지우지 않는다'
             '파일명에 이 이슈 번호가 든 파일(`issue-<번호>-*`, `pr-<앞자리 0 제거한 번호>-*`)만 `archive/issue-<번호>/`로 옮기고'
             '`.gitkeep`·`notes/`와 그 밖의 파일은 그 자리에 둔다' '댓글 초안 파일도 이 이슈 번호가 든 파일이라 archive에 남는다')
DW_PTR_CLEAR3=('위임 경로는 이슈 댓글 등록을 묻지 않고 등록하지 않으며 초안 파일을 남긴다' '`## 위임 경로`의 `이슈 댓글과 정리`를 따른다')
DW_PTR_CLEAR5=('위임 경로는 파일을 지우지 않고 이 이슈 번호가 든 파일만 옮긴다' '`## 위임 경로`의 `이슈 댓글과 정리`를 따른다')
DW_TPL_STEP5=('위임 경로는 이슈 댓글을 등록하지 않는다')
# PR #177 리뷰: git-pr 위임 경로는 미커밋 변경을 제외하므로 `--clear` 뒤 git-pr 전에 Task N 변경을 커밋한다.
DW_FIN_HEAD='- **마무리 커밋**: '
DW_FIN_TEXT=('Task N에서 `--clear`를 마친 뒤 git-pr을 부르기 전에 Task N에서 바꾼 파일을 위임 승인으로 커밋한다'
             '색인, 충족 AC 체크, repo 고유 마무리, `--clear`의 summary 갱신과 archive 이관이 이 커밋에 든다'
             '바꾼 파일만 지정해 stage하고 작업 트리 전체를 담지 않는다'
             'git-pr 위임 경로는 미커밋 변경을 묻지 않고 제외하며, 커밋한 diff에 archive의 summary가 없으면 위임 경로 PR로 보지 않기 때문이다')
DW_PTR_PR=('위임 경로는 git-pr을 부르기 전에 `## 위임 경로`의 `마무리 커밋`을 따른다')
DW_TPL_STEP6_FIN=('위임 경로는 `--clear` 뒤 Task N에서 바꾼 파일을 커밋한 다음 git-pr을 부른다')

# dw_need <파일> <행 머리> <자리 이름> <문구…> → `## 위임 경로` 절에 그 항목이 1개이고 문구가 그 항목 범위에 있다
dw_need() {
  local f="$1" h="$2" w="$3"
  shift 3
  need_one "$(dl_section "$f")" '위임 경로 절' "$h"
  need_all "$(dl_item "$f" "$h")" "$w" "$@"
}

# dw_done_step <파일> <번호> → `## 이슈 완료 시`의 그 번호 단계 (다음 번호 단계 전까지)
dw_done_step() { h2_section "$1" '이슈 완료 시' | awk -v n="$2. " 'index($0, n) == 1 { s = 1; print; next } s && /^[0-9]+\. / { exit } s'; }

# dw_tn_step <plan 템플릿> <단계 이름> → Task N 작업 내용에서 `  <n>. **<이름>**` 행
dw_tn_step() { awk '/^### Task N/ { s = 1 } s' "$1" | awk -v h="**$2**" '/^  [0-9]+\. / && index($0, h)'; }

# check_dlg_skip <파일> → 생략 단계 넷·그대로 하는 단계·이름 없는 질의·완료 확인의 결정·Task N 진입과 다른 절의 문장 (0건이면 통과)
check_dlg_skip() {
  local it got e
  dw_need "$1" "$DW_SKIP_HEAD" '생략 단계 항목' "${DW_SKIP_TEXT[@]}"
  it="$(dl_item "$1" "$DW_SKIP_HEAD")"
  got="$(printf '%s\n' "$it" | item_names)"
  [ "$got" = "$DW_SKIP_NAMES" ] || echo "생략 단계 목록 [$got]"
  need_all "$(printf '%s\n' "$it" | item_block '  - 요구사항 승인: ')"      '요구사항 승인' "${DW_SKIP_REQ[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - 계획 감사 질의: ')"     '계획 감사 질의' "${DW_SKIP_AUDIT[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - 이슈 본문 갱신 질의: ')" '이슈 본문 갱신 질의' "${DW_SKIP_BODY[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - 완료 확인의 결정: ')"   '완료 확인의 결정 하위' "${DW_SKIP_DONE[@]}"
  dw_need "$1" "$DW_KEEP_HEAD" '그대로 하는 단계 항목' "${DW_KEEP_TEXT[@]}"
  dw_need "$1" "$DW_ASK_HEAD" '이름 없는 질의 항목' "${DW_ASK_TEXT[@]}"
  it="$(dl_item "$1" "$DW_ASK_HEAD")"
  got="$(printf '%s\n' "$it" | item_names)"
  [ "$got" = "$DW_ASK_NAMES" ] || echo "이름 없는 질의 목록 [$got]"
  for e in "${DW_ASK_SUB[@]}"; do
    need_all "$(printf '%s\n' "$it" | item_block "${e%%|*}")" "[${e%%|*}] 하위 항목" "${e#*|}"
  done
  dw_need "$1" "$DW_DECIDE_HEAD" '완료 확인의 결정 항목' "${DW_DECIDE_TEXT[@]}"
  dw_need "$1" "$DW_ENTRY_HEAD" 'Task N 진입 항목' "${DW_ENTRY_TEXT[@]}"
  it="$(loop_part "$1" '완료 확인')"
  need_one "$it" '완료 확인' "$DW_PTR_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$DW_PTR_HEAD")" '완료 확인의 위임 경로 항목' "${DW_PTR_DONE[@]}"
  need_all "$(loop_part "$1" '마무리' | item_block '- **들어가기 전 판별**: ')" '들어가기 전 판별' "${DW_PTR_FINISH[@]}"
  need_all "$(dw_done_step "$1" 3)" '이슈 완료 시 3단계' "${DW_PTR_LEDGER[@]}"
  need_all "$(opt_step "$1" --clear 4)" '--clear 4단계' "${DW_PTR_LEDGER[@]}"
}

# check_dlg_skip_tpl <summary 템플릿> → `생략한 단계` 줄 1개와 값 형식, `이슈 본문 갱신` 줄의 `생략` 값 (0건이면 통과)
check_dlg_skip_tpl() {
  local m n
  m="$(awk '/^## 모델 기록$/ { s = 1; next } /^### Task / || (s && /^## /) { exit } s' "$1")"
  n="$(grep -cF -- "$DW_TPL_SKIP" "$1")"
  [ "$n" -eq 1 ] || echo "summary 템플릿의 생략한 단계 줄 ${n}개 (기대 1개)"
  need_one "$m" '모델 기록' "$DW_TPL_SKIP"
  need_all "$(printf '%s\n' "$m" | grep -F -- "$DW_TPL_SKIP")" '생략한 단계 줄' "${DW_TPL_SKIP_VAL[@]}"
  need_all "$(printf '%s\n' "$m" | grep -F -- '- **이슈 본문 갱신**: ')" '이슈 본문 갱신 줄' "${DW_TPL_BODY[@]}"
}

# check_dlg_skip_wf <workflow 템플릿> → `## 진행 루프`의 단계 목록 뒤 위임 경로 단락 1개 (0건이면 통과)
check_dlg_skip_wf() {
  local b
  b="$(loop_section "$1")"
  printf '%s\n' "$b" | awk -v h="${DW_WF_TEXT[0]}" '/^5\. \*\*/ { five = NR } index($0, h) == 1 { n++; at = NR }
    END { if (n != 1) print "진행 루프의 위임 경로 단락 " n + 0 "개 (기대 1개)"
          else if (!(five && at > five)) print "위임 경로 단락이 단계 목록 뒤가 아님" }'
  need_all "$(printf '%s\n' "$b" | grep -F -- "${DW_WF_TEXT[0]}")" '위임 경로 단락' "${DW_WF_TEXT[@]:1}"
}

# 3회차(최종 감사 2차 F-11, 계획 감사 6차 F-16): workflow 템플릿 `## 이슈 완료 시` 1·3단계에도 SKILL.md와 같은 위임 경로 문장을 두고,
# 템플릿에는 `## 위임 경로` 절이 없으므로 참조 앞에 출처(`issue-work SKILL.md `)를 밝힌다.
DW_WF_SRC='issue-work SKILL.md `## 위임 경로`의 '

# check_dlg_done_wf <workflow 템플릿> → `## 이슈 완료 시` 1단계의 위임 경로 생략 기록 예외 문장 (0건이면 통과)
check_dlg_done_wf() { need_all "$(dw_done_step "$1" 1)" '이슈 완료 시 1단계' "${DW_PTR_DONE1[@]}" "$DW_WF_SRC"; }

# check_dlg_skip_wf_done <workflow 템플릿> → `## 이슈 완료 시` 3단계의 원장 해소 기재·보류 항목 질의 생략 문장 (0건이면 통과)
check_dlg_skip_wf_done() { need_all "$(dw_done_step "$1" 3)" '이슈 완료 시 3단계' "${DW_PTR_LEDGER[@]}" "$DW_WF_SRC"; }

# check_dlg_done <파일> → 교차 감사 생략 항목과 구현 검증·이슈 완료 시 1단계의 문장 (0건이면 통과)
check_dlg_done() {
  local it
  dw_need "$1" "$DW_AUDIT_HEAD" '교차 감사 생략 항목' "${DW_AUDIT_TEXT[@]}"
  it="$(loop_part "$1" '구현 검증')"
  need_one "$it" '구현 검증' "$DW_PTR_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$DW_PTR_HEAD")" '구현 검증의 위임 경로 항목' "${DW_PTR_VERIFY[@]}"
  need_all "$(dw_done_step "$1" 1)" '이슈 완료 시 1단계' "${DW_PTR_DONE1[@]}"
}

# check_dlg_done_tpl <summary 템플릿> → `최종 audit 모델` 행의 위임 경로 `생략` 안내 (0건이면 통과)
check_dlg_done_tpl() {
  need_all "$(grep -F -- '| 최종 audit 모델 |' "$1")" '최종 audit 모델 행' "${DW_TPL_AUDIT[@]}"
}

# check_dlg_done_plan <plan 템플릿> → Task N의 두 번째 `[QD]` 줄 뒤 위임 경로 대체 문장 1개 (0건이면 통과)
check_dlg_done_plan() {
  awk '/^### Task N/ { s = 1 } s' "$1" | QD="$DW_TPL_QD" awk '/^  - \[QD\] / { q++; last = NR } index($0, ENVIRON["QD"]) { n++; at = NR }
    END { if (n != 1) print "Task N의 위임 경로 [QD] 대체 문장 " n + 0 "개 (기대 1개)"
          else if (!(q == 2 && at > last)) print "위임 경로 [QD] 대체 문장이 두 [QD] 줄 뒤가 아님" }'
}

# check_dlg_judge <파일> → AC 판정 기록 항목 (0건이면 통과)
check_dlg_judge() { dw_need "$1" "$DW_JUDGE_HEAD" 'AC 판정 기록 항목' "${DW_JUDGE_TEXT[@]}"; }

# check_dlg_judge_plan <plan 템플릿> → `테스트 계획`의 확인 주석과 Task N 충족 AC 체크·PR 단계의 위임 경로 문장 (0건이면 통과)
check_dlg_judge_plan() {
  need_all "$(h2_section "$1" '테스트 계획')" '테스트 계획 섹션' "${DW_TPL_CONFIRM[@]}"
  need_all "$(dw_tn_step "$1" '충족 AC 체크')" 'Task N 충족 AC 체크' "${DW_TPL_STEP3[@]}"
  need_all "$(dw_tn_step "$1" 'PR')" 'Task N PR' "${DW_TPL_STEP6[@]}"
}

# check_dlg_comment <파일> → 이슈 댓글과 정리 항목과 `--clear` 3·5단계의 문장 (0건이면 통과)
check_dlg_comment() {
  dw_need "$1" "$DW_CMT_HEAD" '이슈 댓글과 정리 항목' "${DW_CMT_TEXT[@]}"
  need_all "$(opt_step "$1" --clear 3)" '--clear 3단계' "${DW_PTR_CLEAR3[@]}"
  need_all "$(opt_step "$1" --clear 5)" '--clear 5단계' "${DW_PTR_CLEAR5[@]}"
}

# check_dlg_comment_plan <plan 템플릿> → Task N `--clear` 단계의 위임 경로 문장 (0건이면 통과)
check_dlg_comment_plan() { need_all "$(dw_tn_step "$1" '--clear')" 'Task N --clear' "${DW_TPL_STEP5[@]}"; }

# check_dlg_fin_commit <파일> → 마무리 커밋 항목과 `### 마무리` PR 항목의 문장 (0건이면 통과)
check_dlg_fin_commit() {
  dw_need "$1" "$DW_FIN_HEAD" '마무리 커밋 항목' "${DW_FIN_TEXT[@]}"
  need_all "$(loop_part "$1" '마무리' | item_block '- **PR**: ')" '마무리의 PR 항목' "${DW_PTR_PR[@]}"
}

# check_dlg_fin_commit_plan <plan 템플릿> → Task N PR 단계의 위임 경로 커밋 문장 (0건이면 통과)
check_dlg_fin_commit_plan() { need_all "$(dw_tn_step "$1" 'PR')" 'Task N PR' "${DW_TPL_STEP6_FIN[@]}"; }

# 항목 이동 변형은 DW_HEADS 의 번호로 파일을 나눈다: 0~4 생략, 5 교차 감사 생략, 6 AC 판정 기록, 7 이슈 댓글과 정리, 8 마무리 커밋.
DW_HEADS=("$DW_SKIP_HEAD" "$DW_KEEP_HEAD" "$DW_ASK_HEAD" "$DW_DECIDE_HEAD" "$DW_ENTRY_HEAD" "$DW_AUDIT_HEAD" "$DW_JUDGE_HEAD" "$DW_CMT_HEAD" "$DW_FIN_HEAD")
for ((i = 0; i < ${#DW_HEADS[@]}; i++)); do
  move_item "${DW_HEADS[$i]}" '## 이슈 완료 시' > "$sandbox/dw-out-$i.md"
  variant_differs "$SKILL" "$sandbox/dw-out-$i.md" "위임 경로 진행 사전 점검: [${DW_HEADS[$i]}] 다른 절 이동"
done
awk -v h="$DW_SKIP_HEAD" '{ print } index($0, "  - 완료 확인의 결정: ") == 1 && p { print "  - 교차 감사: 받지 않는다." } index($0, h) == 1 { p = 1 }' \
  "$SKILL" > "$sandbox/dw-skip-extra.md"
awk '{ print } index($0, "  - 배포 후 확인 후보: ") == 1 { print "  - 이슈 댓글 등록: 등록하지 않는다." }' "$SKILL" > "$sandbox/dw-ask-extra.md"
for v in dw-skip-extra dw-ask-extra; do variant_differs "$SKILL" "$sandbox/$v.md" "위임 경로 진행 사전 점검: $v"; done

assert_structure check_dlg_skip "$SKILL"                    pass "위임 경로 생략: 실제 SKILL.md 통과"
assert_structure check_dlg_skip "$sandbox/dw-skip-extra.md" fail "위임 경로 생략: 생략 단계 목록에 다섯째 항목 추가 격추"
assert_structure check_dlg_skip "$sandbox/dw-ask-extra.md"  fail "위임 경로 생략: 이름 없는 질의 목록에 항목 추가 격추"
for i in 0 1 2 3 4; do
  assert_structure check_dlg_skip "$sandbox/dw-out-$i.md" fail "위임 경로 생략: [${DW_HEADS[$i]}] 항목의 다른 절 이동 격추"
done
drop_cases check_dlg_skip '위임 경로 생략' "$DW_SKIP_HEAD" "$DW_KEEP_HEAD" "$DW_ASK_HEAD" "$DW_DECIDE_HEAD" "$DW_ENTRY_HEAD" \
  "${DW_SKIP_TEXT[@]}" "${DW_SKIP_REQ[@]}" "${DW_SKIP_AUDIT[@]}" "${DW_SKIP_BODY[@]}" "${DW_SKIP_DONE[@]}" \
  "${DW_KEEP_TEXT[@]}" "${DW_ASK_TEXT[@]}" "${DW_DECIDE_TEXT[@]}" "${DW_ENTRY_TEXT[@]}" \
  "${DW_PTR_DONE[@]}" "${DW_PTR_FINISH[@]}" "${DW_PTR_LEDGER[@]}"
for e in "${DW_ASK_SUB[@]}"; do drop_cases check_dlg_skip '위임 경로 생략' "${e#*|}"; done

assert_structure check_dlg_skip_tpl "$SUMMARY_TPL" pass "위임 경로 생략: 실제 summary 템플릿 통과"
awk -v h="$DW_TPL_SKIP" 'index($0, h) == 1 { buf = $0; next } { print } /^### Task / && buf != "" && !d { print buf; d = 1 }' \
  "$SUMMARY_TPL" > "$sandbox/dw-tpl-task.md"
variant_differs "$SUMMARY_TPL" "$sandbox/dw-tpl-task.md" "위임 경로 생략 템플릿 사전 점검: dw-tpl-task"
assert_structure check_dlg_skip_tpl "$sandbox/dw-tpl-task.md" fail "위임 경로 생략: 생략한 단계 줄의 Task 블록 이동 격추"
tpl_drop_cases check_dlg_skip_tpl '위임 경로 생략 템플릿' "$SUMMARY_TPL" "$DW_TPL_SKIP" "${DW_TPL_SKIP_VAL[@]}" "${DW_TPL_BODY[@]}"

assert_structure check_dlg_skip_wf "$WORKFLOW_TPL_DW" pass "위임 경로 생략: 실제 workflow 템플릿 통과"
DW_WF_LINE="$(grep -F -- "${DW_WF_TEXT[0]}" "$WORKFLOW_TPL_DW" | head -1)"
WL="$DW_WF_LINE" awk -v h="${DW_WF_TEXT[0]}" 'index($0, h) == 1 { next } { print } /^## 진행 루프$/ { print ""; print ENVIRON["WL"] }' \
  "$WORKFLOW_TPL_DW" > "$sandbox/dw-wf-top.md"
variant_differs "$WORKFLOW_TPL_DW" "$sandbox/dw-wf-top.md" "위임 경로 생략 workflow 사전 점검: dw-wf-top"
assert_structure check_dlg_skip_wf "$sandbox/dw-wf-top.md" fail "위임 경로 생략: workflow 위임 경로 단락의 단계 목록 앞 이동 격추"
tpl_drop_cases check_dlg_skip_wf '위임 경로 생략 workflow' "$WORKFLOW_TPL_DW" "${DW_WF_TEXT[@]}"
assert_structure check_dlg_skip_wf_done "$WORKFLOW_TPL_DW" pass "위임 경로 생략: 실제 workflow 템플릿 통과 (이슈 완료 시 3단계)"
tpl_drop_cases check_dlg_skip_wf_done '위임 경로 생략 workflow 이슈 완료 시' "$WORKFLOW_TPL_DW" "${DW_PTR_LEDGER[@]}" "$DW_WF_SRC"

assert_structure check_dlg_done "$SKILL" pass "위임 경로 완료 조건: 실제 SKILL.md 통과"
assert_structure check_dlg_done "$sandbox/dw-out-5.md" fail "위임 경로 완료 조건: 교차 감사 생략 항목의 다른 절 이동 격추"
drop_cases check_dlg_done '위임 경로 완료 조건' "$DW_AUDIT_HEAD" "${DW_AUDIT_TEXT[@]}" "${DW_PTR_VERIFY[@]}" "${DW_PTR_DONE1[@]}"
assert_structure check_dlg_done_wf "$WORKFLOW_TPL_DW" pass "위임 경로 완료 조건: 실제 workflow 템플릿 통과 (이슈 완료 시 1단계)"
tpl_drop_cases check_dlg_done_wf '위임 경로 완료 조건 workflow' "$WORKFLOW_TPL_DW" "${DW_PTR_DONE1[@]}" "$DW_WF_SRC"
assert_structure check_dlg_done_tpl "$SUMMARY_TPL" pass "위임 경로 완료 조건: 실제 summary 템플릿 통과"
tpl_drop_cases check_dlg_done_tpl '위임 경로 완료 조건 템플릿' "$SUMMARY_TPL" "${DW_TPL_AUDIT[@]}"
assert_structure check_dlg_done_plan "$TEMPLATE" pass "위임 경로 완료 조건: 실제 plan 템플릿 통과"
QD="$DW_TPL_QD" awk '{ l[NR] = $0 } END { for (i = 1; i <= NR; i++) if (index(l[i], ENVIRON["QD"])) m = i
  for (i = 1; i <= NR; i++) { if (i == m) continue; if (m && l[i] ~ /^  - \[QD\] / && !d) { print l[m]; d = 1 } print l[i] } }' \
  "$TEMPLATE" > "$sandbox/dw-qd-before.md"
variant_differs "$TEMPLATE" "$sandbox/dw-qd-before.md" "위임 경로 완료 조건 plan 사전 점검: dw-qd-before"
assert_structure check_dlg_done_plan "$sandbox/dw-qd-before.md" fail "위임 경로 완료 조건: [QD] 대체 문장의 [QD] 줄 앞 이동 격추"
tpl_drop_cases check_dlg_done_plan '위임 경로 완료 조건 plan' "$TEMPLATE" "$DW_TPL_QD"

assert_structure check_dlg_judge "$SKILL" pass "위임 경로 AC 판정: 실제 SKILL.md 통과"
assert_structure check_dlg_judge "$sandbox/dw-out-6.md" fail "위임 경로 AC 판정: AC 판정 기록 항목의 다른 절 이동 격추"
drop_cases check_dlg_judge '위임 경로 AC 판정' "$DW_JUDGE_HEAD" "${DW_JUDGE_TEXT[@]}"
assert_structure check_dlg_judge_plan "$TEMPLATE" pass "위임 경로 AC 판정: 실제 plan 템플릿 통과"
tpl_drop_cases check_dlg_judge_plan '위임 경로 AC 판정 plan' "$TEMPLATE" "${DW_TPL_CONFIRM[@]}" "${DW_TPL_STEP3[@]}" "${DW_TPL_STEP6[@]}"

assert_structure check_dlg_comment "$SKILL" pass "위임 경로 이슈 댓글: 실제 SKILL.md 통과"
assert_structure check_dlg_comment "$sandbox/dw-out-7.md" fail "위임 경로 이슈 댓글: 이슈 댓글과 정리 항목의 다른 절 이동 격추"
drop_cases check_dlg_comment '위임 경로 이슈 댓글' "$DW_CMT_HEAD" "${DW_CMT_TEXT[@]}" "${DW_PTR_CLEAR3[@]}" "${DW_PTR_CLEAR5[@]}"
assert_structure check_dlg_comment_plan "$TEMPLATE" pass "위임 경로 이슈 댓글: 실제 plan 템플릿 통과"
tpl_drop_cases check_dlg_comment_plan '위임 경로 이슈 댓글 plan' "$TEMPLATE" "${DW_TPL_STEP5[@]}"

assert_structure check_dlg_fin_commit "$SKILL" pass "위임 경로 마무리 커밋: 실제 SKILL.md 통과"
assert_structure check_dlg_fin_commit "$sandbox/dw-out-8.md" fail "위임 경로 마무리 커밋: 마무리 커밋 항목의 다른 절 이동 격추"
drop_cases check_dlg_fin_commit '위임 경로 마무리 커밋' "$DW_FIN_HEAD" "${DW_FIN_TEXT[@]}" "${DW_PTR_PR[@]}"
assert_structure check_dlg_fin_commit_plan "$TEMPLATE" pass "위임 경로 마무리 커밋: 실제 plan 템플릿 통과"
tpl_drop_cases check_dlg_fin_commit_plan '위임 경로 마무리 커밋 plan' "$TEMPLATE" "${DW_TPL_STEP6_FIN[@]}"

# --- 위임 경로: 중단 (issue #169) ---------------------------------------------------------
#
# 중단 조건 넷 가운데 하나가 생기면 위임 경로를 멈추고 사유를 보고하며, 그 뒤로는 기존 경로의 승인 단계를 다시 거친다(AC8).
# 다른 항목이 중단 조건을 첫째·둘째·넷째로 가리키므로 하위 항목 이름을 순서까지 닫힌 목록으로 견준다.
# AC 판정 실패로 멈추는 시점은 완료 확인과 Task N 전체 회귀 둘이다(spec D9). 구체화는 멈추지 않고 확장·완화는 멈춘다(spec D14).
# 중단 뒤에는 이미 건너뛴 3-1·6단계만 곧바로 다시 거치고 아직 이르지 않은 단계는 기존 순서대로 거친다(spec D10).

DS_STOP_HEAD='- **중단 조건**: '
DS_STOP_TEXT=('위임 경로는 아래 넷 가운데 하나가 생기면 멈추고 어느 조건인지와 그 근거를 사유로 사용자에게 보고한다'
              '중단 조건은 이 넷이 전부다')
DS_STOP_NAMES='결정 필요|판정 실패|되돌리기 기준|외부 쓰기|'
DS_STOP_SUB=('  - 결정 필요: |이슈 본문에 없는 결정이나 요구사항이 필요해진다'
             '  - 판정 실패: |AC 판정이 실패한 채 남는다'
             '  - 판정 실패: |남았는지는 `AC 판정 실패`로 정한다'
             '  - 되돌리기 기준: |diff가 되돌리기 기준(저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경)에 걸린다'
             '  - 외부 쓰기: |드래프트 PR 밖의 외부 쓰기가 필요해진다')
DS_FAIL_HEAD='- **AC 판정 실패**: '
DS_FAIL_TEXT=('AC 판정이 실패하면 구현 AI가 고친 뒤 다시 판정할 수 있다' '재시도 횟수 같은 수치 기준은 두지 않는다'
              '아래 둘 가운데 하나면 `중단 조건`의 둘째로 멈춘다')
DS_FAIL_NAMES='완료 확인|Task N 전체 회귀|'
DS_FAIL_SUB=('  - 완료 확인: |구현 AI가 더 고치지 않기로 하고, 실패가 남은 채 완료 확인에 이른다'
             '  - Task N 전체 회귀: |Task N 전체 회귀가 실패한다')
DS_SPEC_HEAD='- **구체화 결정**: '
DS_SPEC_TEXT=('`## 작업 진행 중`의 변경 통제에서 구체화로 분류한 변경은 질의 없이 반영하고 멈추지 않는다'
              'spec `변경 이력`에 적고' 'PR 본문의 리뷰어 확인 요청에 올린다'
              '확장·완화로 분류한 변경은 `중단 조건`의 첫째로 멈춘다')
DS_AFTER_HEAD='- **중단 뒤**: '
DS_AFTER_TEXT=('중단 보고를 마친 뒤 summary `진행 경로` 줄을 `기존(위임 중단: <사유>)`로 바꾸고 기존 경로로 이어 간다'
               '그 뒤로는 기존 경로의 승인 단계를 다시 거친다')
DS_AFTER_NAMES='이미 건너뛴 단계|아직 이르지 않은 단계|'
DS_AFTER_SUB=('  - 이미 건너뛴 단계: |위임 경로가 이미 건너뛴 단계 가운데 3-1 요구사항 승인과 6단계 이슈 본문 갱신 질의는 곧바로 다시 거친다'
              '  - 이미 건너뛴 단계: |summary `이슈 본문 갱신` 줄의 `생략` 값은 다시 거친 결과로 바꾼다'
              '  - 이미 건너뛴 단계: |이미 건너뛴 계획 감사 질의는 다시 묻지 않는다'
              '  - 아직 이르지 않은 단계: |기존 경로 순서대로 거친다'
              '  - 아직 이르지 않은 단계: |계획 감사 질의에 아직 이르지 않았으면 5단계에서 묻는다'
              '  - 아직 이르지 않은 단계: |교차 감사와 완료 확인은 진행 루프 순서대로 진행한다')
# 2회차(최종 감사 1차 F-5): summary를 만들기 전(3-2 전)의 중단. 하위 항목 이름 목록은 그대로 둔다.
DS_AFTER_PRE=('  - 아직 이르지 않은 단계: |summary를 만들기 전(3-2 전)에 멈추면 3-2에서 summary를 만들 때 `진행 경로` 줄에 처음부터 `기존(위임 중단: <사유>)`를 적는다')

# ds_subs <항목 범위> <자리 이름> <기대 이름 목록> <머리|문구…> → 하위 항목 이름의 닫힌 목록과 하위 항목별 문구
ds_subs() {
  local it="$1" w="$2" want="$3" got e
  shift 3
  got="$(printf '%s\n' "$it" | item_names)"
  [ "$got" = "$want" ] || echo "${w} 하위 목록 [$got]"
  for e in "$@"; do
    need_all "$(printf '%s\n' "$it" | item_block "${e%%|*}")" "[${e%%|*}] 하위 항목" "${e#*|}"
  done
}

# check_dlg_stop <파일> → 중단 조건·AC 판정 실패·구체화 결정·중단 뒤 항목 (0건이면 통과)
check_dlg_stop() {
  dw_need "$1" "$DS_STOP_HEAD" '중단 조건 항목' "${DS_STOP_TEXT[@]}"
  ds_subs "$(dl_item "$1" "$DS_STOP_HEAD")" '중단 조건' "$DS_STOP_NAMES" "${DS_STOP_SUB[@]}"
  dw_need "$1" "$DS_FAIL_HEAD" 'AC 판정 실패 항목' "${DS_FAIL_TEXT[@]}"
  ds_subs "$(dl_item "$1" "$DS_FAIL_HEAD")" 'AC 판정 실패' "$DS_FAIL_NAMES" "${DS_FAIL_SUB[@]}"
  dw_need "$1" "$DS_SPEC_HEAD" '구체화 결정 항목' "${DS_SPEC_TEXT[@]}"
  dw_need "$1" "$DS_AFTER_HEAD" '중단 뒤 항목' "${DS_AFTER_TEXT[@]}"
  ds_subs "$(dl_item "$1" "$DS_AFTER_HEAD")" '중단 뒤' "$DS_AFTER_NAMES" "${DS_AFTER_SUB[@]}" "${DS_AFTER_PRE[@]}"
}

DS_HEADS=("$DS_STOP_HEAD" "$DS_FAIL_HEAD" "$DS_SPEC_HEAD" "$DS_AFTER_HEAD")
for ((i = 0; i < ${#DS_HEADS[@]}; i++)); do
  move_item "${DS_HEADS[$i]}" '## 이슈 완료 시' > "$sandbox/ds-out-$i.md"
  variant_differs "$SKILL" "$sandbox/ds-out-$i.md" "위임 경로 중단 사전 점검: [${DS_HEADS[$i]}] 다른 절 이동"
done
awk '{ print } index($0, "  - 외부 쓰기: ") == 1 { print "  - 작업량 초과: 바꾼 파일이 많아진다." }' "$SKILL" > "$sandbox/ds-stop-extra.md"
awk 'index($0, "  - 결정 필요: ") == 1 { buf = $0; next } { print } index($0, "  - 판정 실패: ") == 1 && buf != "" { print buf; buf = "" }' \
  "$SKILL" > "$sandbox/ds-stop-swap.md"
awk '{ print } index($0, "  - Task N 전체 회귀: ") == 1 { print "  - 재시도 초과: 세 번 고쳐도 실패한다." }' "$SKILL" > "$sandbox/ds-fail-extra.md"
for v in ds-stop-extra ds-stop-swap ds-fail-extra; do variant_differs "$SKILL" "$sandbox/$v.md" "위임 경로 중단 사전 점검: $v"; done

assert_structure check_dlg_stop "$SKILL"                    pass "위임 경로 중단: 실제 SKILL.md 통과"
assert_structure check_dlg_stop "$sandbox/ds-stop-extra.md" fail "위임 경로 중단: 중단 조건 목록에 다섯째 항목 추가 격추"
assert_structure check_dlg_stop "$sandbox/ds-stop-swap.md"  fail "위임 경로 중단: 중단 조건 첫째·둘째 순서 바꿈 격추"
assert_structure check_dlg_stop "$sandbox/ds-fail-extra.md" fail "위임 경로 중단: AC 판정 실패 시점 목록에 항목 추가 격추"
for i in 0 1 2 3; do
  assert_structure check_dlg_stop "$sandbox/ds-out-$i.md" fail "위임 경로 중단: [${DS_HEADS[$i]}] 항목의 다른 절 이동 격추"
done
drop_cases check_dlg_stop '위임 경로 중단' "${DS_HEADS[@]}" \
  "${DS_STOP_TEXT[@]}" "${DS_FAIL_TEXT[@]}" "${DS_SPEC_TEXT[@]}" "${DS_AFTER_TEXT[@]}"
for e in "${DS_STOP_SUB[@]}" "${DS_FAIL_SUB[@]}" "${DS_AFTER_SUB[@]}" "${DS_AFTER_PRE[@]}"; do drop_cases check_dlg_stop '위임 경로 중단' "${e#*|}"; done

# --- `--response`의 결속 없는 중간 발견 (issue #170) ----------------------------------
# 스펙 결속이 `없음`인 중간(MEDIUM) 발견은 원장 이관이 기본값이고(AC3) 한 묶음으로 승인받는다(AC4). 결속 판정은 감사인이 적고
# 사용자만 바꾼다. 구현 AI가 바꾸거나 빈 칸을 채울 수 있으면 자기 구현에 대한 지적을 원장으로 돌릴 수 있다.
# 기본값 표는 등급·처리 방향 두 칸을 행 순서까지 견준다. 행이 빠지거나 합쳐지면 중간(MEDIUM) 발견의 기본값이 갈린다.

BD_ROWS='높음(HIGH)|반영
중간(MEDIUM), 스펙 결속이 `없음`|이관
중간(MEDIUM), 스펙 결속이 있거나 칸이 없거나 비어 있음|기본값 없음
낮음(LOW)|이관
정보(INFO)|보류'
BD_OPINION_HEAD='     - **스펙 결속 의견**: '
BD_OPINION=('리포트의 스펙 결속 값에 대한 의견과 근거만 적고 값을 바꾸지 않는다' '스펙 결속 판정은 사용자만 바꾼다'
            '칸이 없거나 비어 있어도 구현 AI가 대신 채우지 않는다')
BD_COL_HEAD='     - **스펙 결속 칸**: '
BD_COL=('처리 방향 표에 `스펙 결속` 칸을 두고 2단계 발견마다 리포트의 값을 그대로 옮긴다'
        '1단계 발견과 리포트에 값이 없는 발견은 `-`를 적는다')

# bd_rows <파일> → `등급별 기본 제시값` 표의 본문 행을 `<등급>|<처리 방향>`으로
bd_rows() {
  opt_section "$1" --response | awk -F'|' '
    index($0, "**등급별 기본 제시값**") == 1 { f = 1; next }
    f && /^\|/ { n++; if (n > 2) { a = $2; b = $3; gsub(/^ +| +$/, "", a); gsub(/^ +| +$/, "", b); print a "|" b } next }
    f && n { exit }'
}

# check_bind_default <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_bind_default() {
  local b got
  got="$(bd_rows "$1")"
  [ "$got" = "$BD_ROWS" ] || echo "기본 제시값 표 [$(printf '%s' "$got" | tr '\n' '/')]"
  b="$(opt_step "$1" --response 2)"
  need_one "$b" '--response 2단계' "$BD_OPINION_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$BD_OPINION_HEAD")" '스펙 결속 의견' "${BD_OPINION[@]}"
  b="$(opt_step "$1" --response 3)"
  need_one "$b" '--response 3단계' "$BD_COL_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$BD_COL_HEAD")" '스펙 결속 칸' "${BD_COL[@]}"
}

assert_structure check_bind_default "$SKILL" pass "결속 기본값: 실제 SKILL.md 통과"
drop_cases check_bind_default '결속 기본값' "$BD_OPINION_HEAD" "${BD_OPINION[@]}" "$BD_COL_HEAD" "${BD_COL[@]}"
while IFS='|' read -r g d; do
  drop_row "| $g | $d |" > "$sandbox/bd-row.md"
  variant_differs "$SKILL" "$sandbox/bd-row.md" "결속 기본값 사전 점검: [$g] 행 삭제"
  assert_structure check_bind_default "$sandbox/bd-row.md" fail "결속 기본값: [$g] 행 삭제 격추"
  case "$d" in 이관) to='기본값 없음' ;; *) to='이관' ;; esac
  swap_literal "$SKILL" "| $g | $d |" "| $g | $to |" > "$sandbox/bd-row.md"
  variant_differs "$SKILL" "$sandbox/bd-row.md" "결속 기본값 사전 점검: [$g] 처리 방향을 [$to]으로 변경"
  assert_structure check_bind_default "$sandbox/bd-row.md" fail "결속 기본값: [$g] 처리 방향을 [$to]으로 바꾼 표 격추"
done <<< "$BD_ROWS"
move_item "$BD_OPINION_HEAD" '  4. **항목별 승인 질의**' > "$sandbox/bd-op.md"
move_item "$BD_COL_HEAD" '  5. **승인분만 반영**' > "$sandbox/bd-col.md"
for v in bd-op bd-col; do variant_differs "$SKILL" "$sandbox/$v.md" "결속 기본값 사전 점검: $v"; done
assert_structure check_bind_default "$sandbox/bd-op.md"  fail "결속 기본값: 스펙 결속 의견의 3단계 이동 격추"
assert_structure check_bind_default "$sandbox/bd-col.md" fail "결속 기본값: 스펙 결속 칸의 4단계 이동 격추"

BU_INTRO='스펙 결속이 `없음`인 중간(MEDIUM) 발견만 항목별 승인 대신 4단계의 묶음 승인으로 한 번에 승인받는다'
BU_STEP='스펙 결속이 `없음`인 중간(MEDIUM) 발견은 예외로 아래 묶음 승인을 따른다'
BU_HEAD='     - **묶음 승인**: '
BU_TEXT=('2단계에서 정한 등급이 중간(MEDIUM)이고 스펙 결속이 `없음`인 2단계 발견을 한 표로 보여 주고 원장 이관을 한 번에 승인받는다')
BU_NAMES='**병합한 항목**|**순서**|**항목별 변경**|**전체 거절**|'
BU_SUB=('       - **병합한 항목**: |2단계에서 1단계 발견으로 병합한 항목은 묶음에 넣지 않는다'
        '       - **순서**: |순서 게이트를 지난 뒤 다른 2단계 발견보다 먼저 묻는다'
        '       - **순서**: |묶음에서 뺀 항목과 나머지 2단계 발견은 이어서 항목별로 묻는다'
        '       - **항목별 변경**: |사용자는 묶음 안에서도 항목별로 처리 방향이나 스펙 결속을 바꿀 수 있다'
        '       - **항목별 변경**: |처리 방향을 바꾼 항목은 묶음에서 빼고 바꾼 방향을 따른다'
        '       - **항목별 변경**: |스펙 결속을 바꾼 항목은 묶음에서 빼고 스펙 결속이 있는 중간(MEDIUM)으로 항목별로 묻는다'
        '       - **전체 거절**: |묶음 전체를 거절하면 그 안의 발견을 항목별로 묻는다')

# check_bundle <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_bundle() {
  local b it
  need_all "$(opt_section "$1" --response | awk '/^- \*\*/ { exit } { print }')" '--response 첫 문단' "$BU_INTRO"
  b="$(opt_step "$1" --response 4)"
  need_all "$(printf '%s\n' "$b" | awk 'NR == 1')" '--response 4단계 첫 행' "$BU_STEP"
  need_one "$b" '--response 4단계' "$BU_HEAD"
  it="$(printf '%s\n' "$b" | item_block "$BU_HEAD")"
  need_all "$it" '묶음 승인' "${BU_TEXT[@]}"
  ds_subs "$it" '묶음 승인' "$BU_NAMES" "${BU_SUB[@]}"
}

assert_structure check_bundle "$SKILL" pass "묶음 승인: 실제 SKILL.md 통과"
drop_cases check_bundle '묶음 승인' "$BU_INTRO" "$BU_STEP" "$BU_HEAD" "${BU_TEXT[@]}"
for e in "${BU_SUB[@]}"; do drop_cases check_bundle '묶음 승인' "${e#*|}"; done
move_item "$BU_HEAD" '  4. **항목별 승인 질의**' > "$sandbox/bu-step3.md"
move_item "$BU_HEAD" '**등급별 기본 제시값**' > "$sandbox/bu-step5.md"
move_item '       - **전체 거절**: ' '  5. **승인분만 반영**' > "$sandbox/bu-sub.md"
for v in bu-step3 bu-step5 bu-sub; do variant_differs "$SKILL" "$sandbox/$v.md" "묶음 승인 사전 점검: $v"; done
assert_structure check_bundle "$sandbox/bu-step3.md" fail "묶음 승인: 항목의 3단계 이동 격추"
assert_structure check_bundle "$sandbox/bu-step5.md" fail "묶음 승인: 항목의 5단계 뒤 이동 격추"
assert_structure check_bundle "$sandbox/bu-sub.md"   fail "묶음 승인: 전체 거절의 묶음 밖 이동 격추"

# --- `--response`의 변경 전부터 있던 결함 질의 (issue #170) ----------------------------
# 최종 감사 리포트의 `## 변경 전부터 있던 결함`은 산출과 지표에 들지 않으므로 결함마다 원장에 올릴지 묻고 승인한 것만 올린다(AC6).
# 조항은 단계마다 항목 하나다. 다른 단계로 옮기면 질의 순서나 쓰기 시점이 바뀌므로 자리를 함께 본다.

PQ_OPINION_HEAD='     - **변경 전부터 있던 결함 의견**: '
PQ_OPINION=('최종 감사 리포트의 `## 변경 전부터 있던 결함` 항목마다 결함이 성립하는지와 분류가 맞는지에 대한 의견과 근거만 적고 분류를 바꾸지 않는다'
            '분류는 사용자만 바꾼다')
PQ_GENERAL_HEAD='       - **일반 발견으로 바꾼 결함**: '
PQ_GENERAL=('사용자가 일반 발견으로 바꾼 결함은 원장 질의에서 빼고 처리 방향 표에 넣어 항목별로 묻는다'
            '새 `F-` 번호를 붙이지 않고 고친 Task의 `대응 발견`에 결함 제목을 적는다' '`audit 발견`과 `보정 반영`에는 세지 않는다')
PQ_TABLE_HEAD='     - **변경 전부터 있던 결함 표**: '
PQ_TABLE=('처리 방향 표에 넣지 않고 따로 보여 준다')
PQ_ASK_HEAD='     - **변경 전부터 있던 결함 질의**: '
PQ_ASK=('2단계 발견의 승인 질의를 모두 마친 뒤 결함마다 원장에 올릴지 묻는다' '기본값을 두지 않는다'
        '지난 감사에서 올리지 않기로 한 결함도 다시 나오면 다시 묻는다')
PQ_LEDGER_HEAD='     - **변경 전부터 있던 결함 등재**: '
PQ_LEDGER=('승인한 결함만 위 원장 등재 형식으로 올린다' '올리지 않기로 한 결함은 거절 기록을 남기지 않는다'
           '`F-` 번호가 없으므로 `출처`는 `이슈 #N (최종 감사 <n>차, 변경 전부터 있던 결함)`으로 적는다'
           '`audit 발견`·`보정 반영`·summary `종류별 발견`에 세지 않는다')

# check_pre_ask <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_pre_ask() {
  local b it
  b="$(opt_step "$1" --response 2)"
  need_one "$b" '--response 2단계' "$PQ_OPINION_HEAD"
  it="$(printf '%s\n' "$b" | item_block "$PQ_OPINION_HEAD")"
  need_all "$(printf '%s\n' "$it" | awk 'NR == 1')" '변경 전 결함 의견' "${PQ_OPINION[@]}"
  need_one "$it" '변경 전 결함 의견' "$PQ_GENERAL_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$PQ_GENERAL_HEAD")" '일반 발견으로 바꾼 결함' "${PQ_GENERAL[@]}"
  b="$(opt_step "$1" --response 3)"
  need_one "$b" '--response 3단계' "$PQ_TABLE_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$PQ_TABLE_HEAD")" '변경 전 결함 표' "${PQ_TABLE[@]}"
  b="$(opt_step "$1" --response 4)"
  need_one "$b" '--response 4단계' "$PQ_ASK_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$PQ_ASK_HEAD")" '변경 전 결함 질의' "${PQ_ASK[@]}"
  b="$(opt_step "$1" --response 5)"
  need_one "$b" '--response 5단계' "$PQ_LEDGER_HEAD"
  need_all "$(printf '%s\n' "$b" | item_block "$PQ_LEDGER_HEAD")" '변경 전 결함 등재' "${PQ_LEDGER[@]}"
}

assert_structure check_pre_ask "$SKILL" pass "변경 전 결함 질의: 실제 SKILL.md 통과"
# 같은 구절이 다른 항목에도 있을 수 있어 항목 안에서만 지운다.
for h in "$PQ_OPINION_HEAD" "$PQ_GENERAL_HEAD" "$PQ_TABLE_HEAD" "$PQ_ASK_HEAD" "$PQ_LEDGER_HEAD"; do
  drop_cases check_pre_ask '변경 전 결함 질의' "$h"
done
cond_cases check_pre_ask '변경 전 결함 질의' "$SKILL" "$PQ_OPINION_HEAD" "${PQ_OPINION[@]}"
cond_cases check_pre_ask '변경 전 결함 질의' "$SKILL" "$PQ_GENERAL_HEAD" "${PQ_GENERAL[@]}"
cond_cases check_pre_ask '변경 전 결함 질의' "$SKILL" "$PQ_TABLE_HEAD" "${PQ_TABLE[@]}"
cond_cases check_pre_ask '변경 전 결함 질의' "$SKILL" "$PQ_ASK_HEAD" "${PQ_ASK[@]}"
cond_cases check_pre_ask '변경 전 결함 질의' "$SKILL" "$PQ_LEDGER_HEAD" "${PQ_LEDGER[@]}"
while IFS='@' read -r h to n; do
  move_item "     - **$h**: " "$to" > "$sandbox/pq-mv.md"
  variant_differs "$SKILL" "$sandbox/pq-mv.md" "변경 전 결함 질의 사전 점검: [$h]의 $n 이동"
  assert_structure check_pre_ask "$sandbox/pq-mv.md" fail "변경 전 결함 질의: [$h]의 $n 이동 격추"
done <<'MOVES'
변경 전부터 있던 결함 의견@  4. **항목별 승인 질의**@3단계
변경 전부터 있던 결함 표@  5. **승인분만 반영**@4단계
변경 전부터 있던 결함 질의@  4. **항목별 승인 질의**@3단계
변경 전부터 있던 결함 등재@  5. **승인분만 반영**@4단계
MOVES

# --- 진행 방식: 검토·모델 후보·불가 조합·제시 (issue #178) ---------------------------------
#
# 진행 방식의 규칙은 SKILL.md `## 질문 단계`와 `## 새 이슈 시작 시` 사이의 `## 진행 방식` 절 한 곳에 둔다(plan `설계 결정` 시스템 구성).
# 절 안의 항목은 `- **<이름>**: ` 머리로 1개씩 두고 이름과 순서를 닫힌 목록(MD_ITEMS)으로 견준다. 항목을 더하는 Task가 목록에 이름을 더한다.
# 문구는 그 항목 범위(표와 하위 항목 포함) 안에서만 세고, 허용으로 약화한 문장을 놓치지 않게 어미까지 적는다(K-0071).

MD_ITEMS='시작 선택|검토|구현 모델 후보|방식|실행할 수 없는 조합|사용자 개입|제시|선택|이미 정한 사항|선택 기록|즉시 수행|자체 검증으로 마치기|독립 검증|재개와 정리|완료 보고|'
MD_HEAD_REVIEW='- **검토**: '
MD_HEAD_MODEL='- **구현 모델 후보**: '
MD_HEAD_MODE='- **방식**: '
MD_HEAD_LIMIT='- **실행할 수 없는 조합**: '
MD_HEAD_SHOW='- **제시**: '

# 추천 전에 읽는 것, 살피는 관점 넷, 방식을 정하지 않는 기준, 추천과 이유의 제시 (AC1, D1)
MDR_TEXT=('추천하기 전에 이슈 본문과 관련 코드·테스트·문서·ADR·프로젝트 규칙의 최신 상태를 읽는다'
          '점수 합계나 파일 수·줄 수·작업 유형으로 방식을 정하지 않는다')
MDR_VIEWS='실패 비용|검증 용이성|암묵지|난이도와 모호함|'
MDR_VIEW_TEXT=('데이터·외부 시스템·공개 계약에 미치는 영향과 운영에서만 확인할 수 있는 부분을 구별한다'
               '결과를 테스트나 명령으로 확인할 수 있는지 본다'
               '문서와 코드에 없는 지식의 양과 위치를 본다' '여러 시스템에 흩어진 근거와 사용자 결정이 필요한 부분을 구별한다'
               '구현의 난이도와 정답이 하나로 정해지지 않는 정도를 본다')
MDR_SHOW=('  - 추천: 진행 방식과 구현 모델을 함께 적는다' '  - 이유: 선택을 좌우한 이유만 간결하게 적는다')

# 후보의 출처 셋, 역량의 근거, 구현 후보 기준의 판단, 전환 구분과 시점, 위임 중의 수동 전환 (AC2, D2, D12, D23, D32)
MDM_TEXT=('후보는 아래 셋이 전부다' '판단 모델(추천하는 현재 모델)과 구현 모델은 달라도 된다')
MDM_SRC='현재 모델|전환할 수 있는 모델|사용자가 언급한 모델|'
MDM_SRC_TEXT=('지금 세션의 모델이다' '실행 환경에서 전환할 수 있다고 확인한 모델이다' '사용자가 후보로 이름을 든 모델이다')
MDM_SUBS='역량의 근거|판단 기준|전환 구분|전환 시점|위임과 수동 전환|'
MDM_SUB_TEXT=('역량의 근거@사용자가 문서에 적은 모델 등급이 있으면 그 등급을 따른다' '역량의 근거@모르는 역량은 `확인 필요`로 표시한다'
              '역량의 근거@근거 없는 성능 서열을 두지 않는다'
              '판단 기준@판단 모델과 구현 후보의 역량이나 권한이 다르면 구현 후보가 실제로 할 수 있는 작업과 검증을 기준으로 추천한다'
              '판단 기준@현재 모델이 직접 수행하는 비용과 다른 후보로 바꿀 때의 인계·재시도·추가 검증 비용을 비교한다'
              '전환 구분@사용자가 직접 바꾸는 수동 전환과 실행 환경이 지원하는 자동 전환을 구분해 알린다'
              '전환 시점@즉시 수행(L0)은 파일을 고치기 전에, 나머지 방식은 Task 0 전에 전환한다'
              '전환 시점@수동 전환이면 전환 방법과 이어서 실행할 명령을 안내하고 멈춘다'
              '위임과 수동 전환@위임을 고르면서 수동 전환이 필요한 모델을 고르면 한 번 멈춘다고 선택 전에 알린다'
              '위임과 수동 전환@이 멈춤은 `## 위임 경로`의 중단 조건으로 보지 않고 위임을 유지한다'
              '위임과 수동 전환@전환 뒤 `--resume`하면 묻지 않고 이어 간다')
# 특정 모델 이름이나 벤더별 전환 명령을 적지 않는다 (ADR 0005)
MDM_BAN='claude|opus|sonnet|haiku|fable|gpt|codex|gemini|anthropic|openai|google|/model|--model'

# 테스트 권한·감사 도구의 제약과 대안, 선택지에서 빼는 기준 (AC3, D20, D21)
MDL_TEXT=('제약과 가능한 대안을 안내하고 실행할 수 없는 조합은 선택지에서 뺀다')
MDL_SUBS='테스트 권한|감사 도구|위임의 방식|열린 결정|'
MDL_SUB_TEXT=('구현 후보가 필수 검증을 실행할 권한이 없으면 그 후보를 고르는 조합을 뺀다' '권한을 주거나 실행할 수 있는 다른 후보로 바꾸는 대안을 안내한다'
              '작성 모델과 다른 벤더 모델로 감사할 수 없으면 그 감사가 든 방식을 뺀다' '감사할 환경을 마련하거나 그 감사가 없는 방식을 고르는 대안을 안내한다'
              '감사할 수 있는지 모르면 빼지 않고 `확인 필요`로 표시한다'
              '위임은 자율 개발(L1)에서만 제안한다' '즉시 수행은 커밋과 PR 제출을 하지 않고, 나머지 두 방식은 사용자가 직접 감사를 실행해야 하기 때문이다'
              '사용자 결정이 필요한 항목이 열려 있으면 위임을 뺀다' '답을 받아 열린 항목이 없어지면 위임을 다시 넣는다')

# 제시 항목의 닫힌 목록과 L0~L3 표의 행과 열 (AC5, D6~D8, D10, D13)
MDS_TEXT=('선택을 받기 전에 아래 여덟 항목을 보여 준다')
MDS_NAMES='추천|이유|작성할 문서|수행·생략할 검증|직접 결정할 시점|위임할 행동|대안|옮겨질 active 이슈|'
MDS_SUB_TEXT=('방식은 `구현 감사(L2)`처럼 이름 뒤에 등급을 적는다' '쓸 문서를 모두 적고, 쓰지 않으면 `없음`을 적는다'
              '수행할 검증과 생략할 검증을 나눠 적는다' '사용자가 직접 정할 시점을 모두 적는다'
              '위임하면 사용자에게 묻지 않고 할 행동을 적고, 위임하지 않으면 `없음`을 적는다' '고를 수 있는 다른 조합과 추천과 달라지는 점을 적는다'
              '기록을 남기는 방식이면 `archive/`로 옮겨질 이슈 디렉토리를 적고, 없으면 `없음`을 적는다')
MDT_TEXT=('아래 네 가지는 대표 조합이다' '검증과 승인에 필요한 근거를 갖추는 범위에서 산출물과 순서를 조정할 수 있다')
MDT_HEAD='  | 방식 | 쓰는 경우 | 작성할 문서 | 검증 | 사용자가 정하는 시점 |'
MDT_ROWS='즉시 수행(L0)|자율 개발(L1)|구현 감사(L2)|계획·구현 감사(L3)|'
MDT_ROW_TEXT=('즉시 수행(L0) | 범위가 명확하고 실패 비용이 낮으며 결과를 쉽게 확인할 수 있다 | 없음 | 자체 검증 |'
              '자율 개발(L1) | 추적과 재개에 필요한 기록을 남기고 모델이 계획과 구현 방법을 정한다 | spec, plan, summary | 자체 검증 |'
              '| spec, plan, summary | 자체 검증, 독립 구현 감사 |' '| spec, plan, summary | 구현 전 독립 계획 감사, 자체 검증, 독립 구현 감사 |')
# 방식 이름부터 마지막 칸까지 행 전체. 검증 내용이나 사용자가 정하는 시점이 다른 행과 바뀌거나 비면 잡는다 (최종 감사 1차 F-6).
MDT_WANT=$(cat <<'EOF'
  | 즉시 수행(L0) | 범위가 명확하고 실패 비용이 낮으며 결과를 쉽게 확인할 수 있다 | 없음 | 자체 검증 | 시작 선택 |
  | 자율 개발(L1) | 추적과 재개에 필요한 기록을 남기고 모델이 계획과 구현 방법을 정한다 | spec, plan, summary | 자체 검증 | 시작 선택, 요구사항 승인, 완료 확인, PR 제출 |
  | 구현 감사(L2) | 자체 검증이 놓친 결함의 실패 비용이 크다 | spec, plan, summary | 자체 검증, 독립 구현 감사 | L1의 시점, 구현 감사 실행과 발견의 결정 |
  | 계획·구현 감사(L3) | 잘못된 계획으로 구현했을 때의 실패 비용도 크다 | spec, plan, summary | 구현 전 독립 계획 감사, 자체 검증, 독립 구현 감사 | L2의 시점, 계획 감사 실행과 발견의 결정 |
EOF
)

# md_section <파일> → `## 진행 방식` 절
md_section() { h2_section "$1" '진행 방식'; }

# md_item <파일> <행 머리> → `## 진행 방식` 절에서 그 머리의 항목 범위(표·하위 항목 포함)
md_item() { md_section "$1" | item_span "$2"; }

# md_names → 표준 입력에서 `  - <이름>: ` 하위 항목 이름을 `|`로 이어 출력 (굵은 이름은 세지 않는다)
md_names() { grep -E '^  - [^*]' | sed -E 's/^  - //; s/: .*//' | tr '\n' '|'; }

# md_bold_names → 표준 입력에서 `  - **<이름>**: ` 하위 항목 이름을 `|`로 이어 출력
md_bold_names() { grep -oE '^  - \*\*[^*]+\*\*: ' | sed -E 's/^  - \*\*//; s/\*\*: $//' | tr '\n' '|'; }

# md_same <실제> <기대> <자리 이름> → 목록이 다르면 위반 1줄
md_same() { [ "$1" = "$2" ] || echo "$3 [$1]"; }

# check_md_place <파일> → 절 1개, 질문 단계와 새 이슈 시작 시 사이의 자리, 항목 이름과 순서 (0건이면 통과)
check_md_place() {
  local got
  got="$(grep -c '^## 진행 방식$' "$1")"
  [ "$got" -eq 1 ] || echo "## 진행 방식 제목 ${got}개 (기대 1개)"
  got="$(grep -E '^## ' "$1" | sed 's/^## //' | tr '\n' '|')"
  case "$got" in
    (*'|질문 단계|진행 방식|새 이슈 시작 시|'*) ;;
    (*) echo '## 진행 방식의 자리가 질문 단계와 새 이슈 시작 시 사이가 아님' ;;
  esac
  md_same "$(md_section "$1" | grep -oE '^- \*\*[^*]+\*\*: ' | sed -E 's/^- \*\*//; s/\*\*: $//' | tr '\n' '|')" "$MD_ITEMS" '진행 방식 항목 목록'
}

# check_md_review <파일> → 검토 항목과 제시 항목의 추천·이유 (0건이면 통과)
check_md_review() {
  local it
  check_md_place "$1"
  it="$(md_item "$1" "$MD_HEAD_REVIEW")"
  need_all "$it" '검토 항목' "${MDR_TEXT[@]}" "${MDR_VIEW_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDR_VIEWS" '살피는 관점 목록'
  need_all "$(md_item "$1" "$MD_HEAD_SHOW")" '제시 항목' "${MDR_SHOW[@]}"
}

# check_md_model <파일> → 구현 모델 후보 항목 (0건이면 통과)
check_md_model() {
  local it p
  it="$(md_item "$1" "$MD_HEAD_MODEL")"
  need_all "$(printf '%s\n' "$it" | head -1)" '구현 모델 후보 첫 행' "${MDM_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDM_SRC" '후보의 출처 목록'
  md_same "$(printf '%s\n' "$it" | md_bold_names)" "$MDM_SUBS" '구현 모델 후보 하위 항목 목록'
  need_all "$it" '구현 모델 후보 항목' "${MDM_SRC_TEXT[@]}"
  for p in "${MDM_SUB_TEXT[@]}"; do
    need_all "$(printf '%s\n' "$it" | item_block "  - **${p%%@*}**: ")" "${p%%@*} 하위 항목" "${p#*@}"
  done
  md_section "$1" | grep -niE -- "$MDM_BAN" | cut -c1-90 | sed 's/^/진행 방식 절에 모델 이름이나 전환 명령: /'
}

# check_md_limit <파일> → 실행할 수 없는 조합 항목 (0건이면 통과)
check_md_limit() {
  local it
  it="$(md_item "$1" "$MD_HEAD_LIMIT")"
  need_all "$(printf '%s\n' "$it" | head -1)" '실행할 수 없는 조합 첫 행' "${MDL_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDL_SUBS" '실행할 수 없는 조합 목록'
  need_all "$it" '실행할 수 없는 조합 항목' "${MDL_SUB_TEXT[@]}"
}

# check_md_show <파일> → 제시 항목의 닫힌 목록과 방식 표 (0건이면 통과)
check_md_show() {
  local it
  it="$(md_item "$1" "$MD_HEAD_SHOW")"
  need_all "$(printf '%s\n' "$it" | head -1)" '제시 첫 행' "${MDS_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDS_NAMES" '제시 항목 목록'
  need_all "$it" '제시 항목' "${MDS_SUB_TEXT[@]}"
  it="$(md_item "$1" "$MD_HEAD_MODE")"
  need_all "$(printf '%s\n' "$it" | head -1)" '방식 첫 행' "${MDT_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | grep '^  | ' | head -1)" "$MDT_HEAD" '방식 표 머리'
  md_same "$(printf '%s\n' "$it" | grep '^  | ' | sed '1d; s/^  | //; s/ | .*//' | tr '\n' '|')" "$MDT_ROWS" '방식 표 행 목록'
  # 칸 수: 5열이면 행마다 `|`가 6개다.
  printf '%s\n' "$it" | grep '^  |' | awk -F'|' 'NF != 7 { print "방식 표의 칸 수가 다른 행: " $0 }'
  md_same "$(printf '%s\n' "$it" | grep '^  | ' | sed 1d)" "$MDT_WANT" '방식 표 행'
}

# 변형: 절 이동, 항목의 다른 절 이동, 항목 순서 교환, 목록 밖 항목 추가, 표의 행 삭제와 열 추가, 모델 이름 추가
awk '/^## 진행 방식$/ { s = 1 } s && /^## / && !/^## 진행 방식$/ { s = 0 } s { buf = buf $0 "\n"; next } { print } END { printf "%s", buf }' \
  "$SKILL" > "$sandbox/md-sec-end.md"
move_item "$MD_HEAD_REVIEW" '## 진행 루프' > "$sandbox/md-review-out.md"
move_item "$MD_HEAD_MODEL"  '## 진행 루프' > "$sandbox/md-model-out.md"
move_item "$MD_HEAD_LIMIT"  '## 진행 루프' > "$sandbox/md-limit-out.md"
move_item "$MD_HEAD_SHOW"   '## 진행 루프' > "$sandbox/md-show-out.md"
move_item "$MD_HEAD_MODEL" "$MD_HEAD_REVIEW" > "$sandbox/md-swap.md"
add_after "$MD_HEAD_LIMIT" '- **점수**: 관점마다 점수를 매긴다.' > "$sandbox/md-extra-item.md"
add_after '  - 검증 용이성: ' '  - 파일 수: 바뀌는 파일 수를 본다.' > "$sandbox/md-extra-view.md"
add_after '  - 사용자가 언급한 모델: ' '  - 목록 파일의 모델: 후보 목록 파일에 적은 모델이다.' > "$sandbox/md-extra-src.md"
add_after '  - 사용자가 언급한 모델: ' '  - **예시**: Opus로 전환한다.' > "$sandbox/md-model-name.md"
add_after '  - 열린 결정: ' '  - 작업량: 작업량이 크면 위임을 뺀다.' > "$sandbox/md-extra-limit.md"
add_after '  - 대안: ' '  - 점수: 방식마다 점수를 적는다.' > "$sandbox/md-extra-show.md"
drop_row '  | 계획·구현 감사(L3) | ' > "$sandbox/md-no-l3.md"
L="$MDT_HEAD" awk '$0 == ENVIRON["L"] { $0 = $0 " 점수 |" } { print }' "$SKILL" > "$sandbox/md-col.md"
# L2·L3의 검증 칸만 맞바꾼 사본과 L1의 사용자가 정하는 시점만 비운 사본 (최종 감사 1차 F-6)
awk -v a='| 자체 검증, 독립 구현 감사 |' -v b='| 구현 전 독립 계획 감사, 자체 검증, 독립 구현 감사 |' '
  function sw(l, f, t,   i) { i = index(l, f); return i ? substr(l, 1, i - 1) t substr(l, i + length(f)) : l }
  index($0, "  | 구현 감사(L2) | ") == 1 { print sw($0, a, b); next }
  index($0, "  | 계획·구현 감사(L3) | ") == 1 { print sw($0, b, a); next } { print }' "$SKILL" > "$sandbox/md-verify-swap.md"
awk 'index($0, "  | 자율 개발(L1) | ") == 1 { sub(/\| [^|]* \|$/, "|  |") } { print }' "$SKILL" > "$sandbox/md-l1-blank.md"
for v in md-sec-end md-review-out md-model-out md-limit-out md-show-out md-swap md-extra-item md-extra-view md-extra-src md-model-name \
         md-extra-limit md-extra-show md-no-l3 md-col md-verify-swap md-l1-blank; do
  variant_differs "$SKILL" "$sandbox/$v.md" "진행 방식 사전 점검: $v"
done

assert_structure check_md_review "$SKILL"                    pass "진행 방식 검토: 실제 SKILL.md 통과"
assert_structure check_md_review "$sandbox/md-sec-end.md"    fail "진행 방식 검토: 진행 방식 절의 파일 끝 이동 격추"
assert_structure check_md_review "$sandbox/md-review-out.md" fail "진행 방식 검토: 검토 항목의 다른 절 이동 격추"
assert_structure check_md_review "$sandbox/md-swap.md"       fail "진행 방식 검토: 항목 순서 교환 격추"
assert_structure check_md_review "$sandbox/md-extra-item.md" fail "진행 방식 검토: 목록 밖 항목 추가 격추"
assert_structure check_md_review "$sandbox/md-extra-view.md" fail "진행 방식 검토: 살피는 관점 추가 격추"
drop_cases check_md_review '진행 방식 검토' "$MD_HEAD_REVIEW" "${MDR_TEXT[@]}" "${MDR_VIEW_TEXT[@]}" "${MDR_SHOW[@]}"

assert_structure check_md_model "$SKILL"                    pass "진행 방식 모델 후보: 실제 SKILL.md 통과"
assert_structure check_md_model "$sandbox/md-model-out.md"  fail "진행 방식 모델 후보: 항목의 다른 절 이동 격추"
assert_structure check_md_model "$sandbox/md-extra-src.md"  fail "진행 방식 모델 후보: 후보의 출처 추가 격추"
assert_structure check_md_model "$sandbox/md-model-name.md" fail "진행 방식 모델 후보: 모델 이름 추가 격추"
drop_cases check_md_model '진행 방식 모델 후보' "$MD_HEAD_MODEL" "${MDM_TEXT[@]}" "${MDM_SRC_TEXT[@]}" "${MDM_SUB_TEXT[@]#*@}"

assert_structure check_md_limit "$SKILL"                     pass "진행 방식 불가 조합: 실제 SKILL.md 통과"
assert_structure check_md_limit "$sandbox/md-limit-out.md"   fail "진행 방식 불가 조합: 항목의 다른 절 이동 격추"
assert_structure check_md_limit "$sandbox/md-extra-limit.md" fail "진행 방식 불가 조합: 목록 밖 기준 추가 격추"
drop_cases check_md_limit '진행 방식 불가 조합' "$MD_HEAD_LIMIT" "${MDL_TEXT[@]}" "${MDL_SUB_TEXT[@]}"

assert_structure check_md_show "$SKILL"                    pass "진행 방식 제시: 실제 SKILL.md 통과"
assert_structure check_md_show "$sandbox/md-show-out.md"   fail "진행 방식 제시: 항목의 다른 절 이동 격추"
assert_structure check_md_show "$sandbox/md-extra-show.md" fail "진행 방식 제시: 제시 항목 추가 격추"
assert_structure check_md_show "$sandbox/md-no-l3.md"      fail "진행 방식 제시: 방식 표의 행 삭제 격추"
assert_structure check_md_show "$sandbox/md-col.md"        fail "진행 방식 제시: 방식 표의 열 추가 격추"
assert_structure check_md_show "$sandbox/md-verify-swap.md" fail "진행 방식 제시: 구현 감사와 계획·구현 감사의 검증 칸 맞바꾸기 격추"
assert_structure check_md_show "$sandbox/md-l1-blank.md"    fail "진행 방식 제시: 자율 개발의 사용자가 정하는 시점 비우기 격추"
drop_cases check_md_show '진행 방식 제시' "$MD_HEAD_SHOW" "${MDS_TEXT[@]}" "${MDS_SUB_TEXT[@]}" "${MDT_TEXT[@]}" "${MDT_ROW_TEXT[@]}"

# --- 진행 방식: 시작 선택·선택·이미 정한 사항·위임 안내 (issue #178) -------------------------
#
# 사용자가 명시적으로 선택하기 전에는 읽기만 하고(AC6), 고른 조건으로만 시작한다(AC7). 허용 범위 안의 즉시 수행 명시는 다시 묻지 않는다(AC8).
# 시작할 때 정한 감사는 5단계에서 다시 묻지 않고 `미정`만 해당 검증 때 묻는다(AC9). 위임은 승인 범위와 중단 조건을 알린 뒤 고른다(AC10).
# 규칙은 `## 진행 방식` 절의 항목 범위에서, 다른 절의 연결 문장은 그 자리(항목·단계) 범위에서만 센다.

MD_HEAD_START='- **시작 선택**: '
MD_HEAD_USER='- **사용자 개입**: '
MD_HEAD_PICK='- **선택**: '
MD_HEAD_KNOWN='- **이미 정한 사항**: '
MD_HEAD_REC='- **선택 기록**: '

# 시작 선택의 자리와 선택 전에 하지 않는 것, `--create` 시작 질의의 분기 (AC6, D4)
MDB_TEXT=('이슈를 시작할 때 "새 이슈 시작 시" 1단계 전에 한다' '`검토`에서 살핀 결과를 `제시`대로 보여 주고 `선택`을 받는다' '선택을 받기 전에는 읽기만 한다')
MDB_NAMES='선택 전에 하지 않는 것|보류·취소·무응답|등록 승인|이슈 없는 요청|'
MDB_SUB=('  - 선택 전에 하지 않는 것: |기존 이슈 이관, workflow 갱신, 파일 생성·수정, 브랜치 변경은 사용자가 명시적으로 선택하기 전에 하지 않는다'
         '  - 보류·취소·무응답: |명시적인 선택으로 보지 않고 처음 상태 그대로 끝낸다'
         '  - 등록 승인: |`--create`의 등록 승인은 작업 시작을 승인하지 않는다'
         '  - 등록 승인: |등록한 뒤에도 시작 선택을 받는다'
         '  - 이슈 없는 요청: |이슈 없는 간단한 요청에는 시작 선택을 요구하지 않는다')
MDB_PTR=('이슈를 시작할 때 1단계 전에 `## 진행 방식`의 시작 선택을 한다' '기록을 남기는 방식을 고른 뒤에만 1단계로 간다'
         '즉시 수행을 고르면 이 절을 진행하지 않고 `## 진행 방식`의 `즉시 수행`을 따른다' '뒤 회차에서는 시작 선택을 다시 하지 않는다')
MDB_CR_HEAD='  7. **시작 질의**: '
MDB_CR_TEXT=('만든 이슈로 `## 진행 방식`의 시작 선택을 한다')
MDB_CR_NAMES='기록을 남기는 방식|즉시 수행|시작 보류|'
MDB_CR_SUB=('     - **기록을 남기는 방식**: |"새 이슈 시작 시" 1단계부터 진행한다'
            '     - **기록을 남기는 방식**: |1단계가 그것을 `archive/`로 옮긴다는 사실을 질의에 함께 적는다'
            '     - **즉시 수행**: |1단계로 가지 않고 `## 진행 방식`의 `즉시 수행`대로 active 이슈를 그대로 두고 진행한다'
            '     - **시작 보류**: |등록에서 끝낸다')
MDB_CR_OLD='승인하면 그 절차 1단계부터 진행한다'

# 선택의 닫힌 목록과 고른 조건으로만 시작 (AC7, D5)
MDP_TEXT=('사용자에게 아래 네 가지 가운데 하나를 받는다' '사용자가 고른 조건으로만 시작한다'
          '고른 조건으로 시작할 수 없으면 조건을 스스로 바꾸지 않고, 이유를 알린 뒤 선택을 다시 받는다')
MDP_NAMES='추천안 수락|대안 선택|직접 설정|시작 보류|'
MDP_SUB=('  - 추천안 수락: |추천한 작업 방식, 독립 검증, 사용자 개입, 구현 모델로 시작한다'
         '  - 대안 선택: |보여 준 대안 가운데 고른 조합으로 시작한다'
         '  - 직접 설정: |작업 방식, 독립 검증, 사용자 개입, 구현 모델을 사용자가 하나씩 정한다'
         '  - 직접 설정: |`실행할 수 없는 조합`에 걸리면 이유와 대안을 알리고 다시 받는다'
         '  - 시작 보류: |시작하지 않고 `시작 선택`의 보류·취소·무응답을 따른다')

# 즉시 수행을 명시한 요청과 허용 범위 셋 (AC8, D17)
MDK_TEXT=('사용자가 이미 정한 것은 이어 쓰고, 결정이 필요한 시점에 미정인 것만 묻는다')
MDK_SUBS='즉시 수행 명시|범위를 벗어난 요청|시작할 때 정한 감사|미정인 감사|'
MDK_L0='  - **즉시 수행 명시**: '
MDK_L0_TEXT=('사용자가 허용 범위 안에서 즉시 수행을 명시하면 시작 선택을 다시 묻지 않고, 필요한 검증을 짧게 알린 뒤 진행한다'
             '허용 범위는 아래 셋을 모두 채운 경우다')
MDK_L0_NAMES='되돌리기|기존 변경|검증|'
MDK_L0_SUB=('    - 되돌리기: |저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경에 걸리지 않는다'
            '    - 기존 변경: |작업 트리의 기존 변경과 나눌 수 있다' '    - 검증: |필요한 검증을 실행할 수 있다')
MDK_OUT=('즉시 수행을 명시했어도 허용 범위를 벗어나면 벗어난 이유와 대안을 알리고 선택을 받는다')

# 시작할 때 정한 감사와 미정인 감사, summary의 세 줄 (AC9, D18, D19, D27)
MDA_SET=('시작 선택에서 정한 계획 감사와 구현 감사는 다시 묻지 않고 그 값대로 처리한다')
MDA_OPEN=('시작할 때 정하지 않은 감사는 해당 검증이 필요할 때 묻는다'
          '계획 감사는 "새 이슈 시작 시" 5단계에서, 구현 감사는 `### 구현 검증`에서 묻는다'
          '정하면 `독립 검증` 줄의 `미정`을 `수행`이나 `생략`으로 바꾸고, 뒤 회차와 `--resume`에서 다시 묻지 않는다')
MDA_STEP_HEAD='   - **시작 선택에서 정한 감사**: '
MDA_STEP=('summary `독립 검증` 줄의 계획 값이 `수행`이나 `생략`이면 묻지 않고 그 값대로 아래 `수행`이나 `건너뜀`을 따른다'
          '`미정`이면 이 단계에서 묻고, 정한 값으로 `독립 검증` 줄을 바꾼다' '줄이 없으면 `## 진행 방식`의 `선택 기록`으로 값을 정한다')
MDA_REL=('이슈마다 수행 여부를 시작 선택(`## 진행 방식`)이나 "새 이슈 시작 시" 5단계에서 정하고')
MDA_REC=('고른 조건은 3-2에서 summary를 만들 때 `## 모델 기록`의 아래 세 줄에 적는다' '즉시 수행은 summary를 만들지 않으므로 적지 않는다')
MDA_REC_NAMES='`진행 방식`|`독립 검증`|`진행 경로`|'
MDA_REC_SUBS='줄이 없는 summary|위임을 멈춘 뒤|'
MDA_REC_SUB=('  - `진행 방식`: |`자율 개발(L1)`, `구현 감사(L2)`, `계획·구현 감사(L3)`, `직접 설정` 가운데 하나를 적고 뒤에 ` · 구현 모델 <벤더, 모델명>`을 붙인다'
             '  - `독립 검증`: |`계획 <값> · 구현 <값>`으로 적는다' '  - `독립 검증`: |값은 `수행`, `생략`, `미정` 셋이다'
             '  - `독립 검증`: |L1은 `계획 생략 · 구현 생략`, L2는 `계획 생략 · 구현 수행`, L3는 `계획 수행 · 구현 수행`이다'
             '  - `진행 경로`: |단계별 승인은 `기존`, 시작 승인 후 위임은 `위임`을 적는다'
             '  - **줄이 없는 summary**: |`독립 검증` 줄이 없으면 `계획 미정 · 구현 수행`으로 본다'
             '  - **줄이 없는 summary**: |`계획 감사` 줄에 값이 있으면 계획 값은 그 값(`수행`이나 `생략`)을 따른다'
             '  - **줄이 없는 summary**: |`진행 경로`가 `위임`이면 `계획 생략 · 구현 생략`으로 본다')
MDA_TPL_MODE='- **진행 방식**: '
MDA_TPL_IND='- **독립 검증**: '
MDA_TPL_MODE_VAL=('`자율 개발(L1)`' '`구현 감사(L2)`' '`계획·구현 감사(L3)`' '`직접 설정`' '` · 구현 모델 <모델>`')
MDA_TPL_IND_VAL=('`계획 <값> · 구현 <값>`' '값은 `수행`·`생략`·`미정`' '해당 검증 때 정하면 `미정`을 `수행`이나 `생략`으로 바꾼다')

# 사용자 개입 둘, 위임의 승인 범위와 중단 조건 안내, 못 미친 기준, 위임을 멈춘 뒤의 값 (AC10, D5, D14, D20, D21, D26)
MDU_TEXT=('작업 방식, 독립 검증과 따로 정하며 아래 둘 가운데 하나다')
MDU_NAMES='단계별 승인|시작 승인 후 위임|'
MDU_SUBS='승인 범위 안내|중단 조건 안내|위임 판단|못 미친 기준 안내|'
MDU_SUB=('  - 단계별 승인: |요구사항 승인, 완료 확인, PR 제출처럼 정해진 시점마다 사용자가 승인한다'
         '  - 시작 승인 후 위임: |시작할 때 한 번 승인받고 드래프트 PR까지 진행한다'
         '  - **승인 범위 안내**: |위임을 고르면 커밋, 작업 브랜치 push, 드래프트 PR 제출까지 승인한다는 점을 선택 전에 알린다'
         '  - **중단 조건 안내**: |`## 위임 경로`의 중단 조건 넷을 선택 전에 알린다'
         '  - **중단 조건 안내**: |하나라도 생기면 이유를 보고하고 멈춘다는 점도 함께 알린다'
         '  - **위임 판단**: |`--create` 요약 제시의 `위임 가능 점검`에 적은 기준 넷을 이슈 본문과 코드에서 다시 살핀다'
         '  - **못 미친 기준 안내**: |못 미친 기준과 예상되는 중단 지점을 알린 뒤 위임을 고를 수 있게 한다')
MDU_OPEN=('사용자 결정이 필요한 항목이 열려 있으면 위임을 뺀다')
MDU_STOP_HEAD='  - **위임을 멈춘 뒤**: '
MDU_STOP=('`독립 검증`의 구현 값을 `수행`으로 바꾸고 교차 감사를 받는다'
          '계획 값은 계획 감사 질의를 이미 건너뛰었으면 `생략`으로 두고, 5단계에 이르기 전이면 `미정`으로 바꾼다'
          'summary를 만들기 전에 멈추면 3-2에서 이 값으로 적는다')
MDU_AFTER=('`독립 검증` 줄은 `## 진행 방식`의 `선택 기록`대로 바꾼다')

# 라벨을 읽지 않는 추천과 위임 판단 (AC4, D3)
MDN_REVIEW=('이슈의 라벨은 읽지 않는다')
MDN_JUDGE=('`agent-ready` 라벨과 무관하게')

# md_subs <항목 범위> <머리|문구…> → 하위 항목마다 그 범위 안의 문구
md_subs() {
  local it="$1" e
  shift
  for e in "$@"; do need_all "$(printf '%s\n' "$it" | item_block "${e%%|*}")" "[${e%%|*}] 하위 항목" "${e#*|}"; done
}

# md_start_intro <파일> → "새 이슈 시작 시" 1단계 앞
md_start_intro() { start_section "$1" | awk '/^1\. / { exit } { print }'; }

# check_md_before <파일> → 시작 선택 항목, "새 이슈 시작 시" 첫머리, `--create` 시작 질의 (0건이면 통과)
check_md_before() {
  local it
  check_md_place "$1"
  it="$(md_item "$1" "$MD_HEAD_START")"
  need_all "$(printf '%s\n' "$it" | head -1)" '시작 선택 첫 행' "${MDB_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDB_NAMES" '시작 선택 하위 목록'
  md_subs "$it" "${MDB_SUB[@]}"
  it="$(md_start_intro "$1")"
  need_one "$it" '새 이슈 시작 시 1단계 앞' "$MD_HEAD_START"
  need_all "$(printf '%s\n' "$it" | item_block "$MD_HEAD_START")" '새 이슈 시작 시의 시작 선택 항목' "${MDB_PTR[@]}"
  it="$(opt_step "$1" --create 7)"
  need_all "$(printf '%s\n' "$it" | head -1)" '--create 시작 질의 첫 행' "$MDB_CR_HEAD" "${MDB_CR_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | grep -oE '^     - \*\*[^*]+\*\*: ' | sed -E 's/^     - \*\*//; s/\*\*: $//' | tr '\n' '|')" "$MDB_CR_NAMES" '시작 질의 분기 목록'
  md_subs "$it" "${MDB_CR_SUB[@]}"
  printf '%s\n' "$it" | grep -F -- "$MDB_CR_OLD" | cut -c1-90 | sed 's/^/시작 질의에 늘 1단계부터 진행하는 옛 문구: /'
}

# check_md_pick <파일> → 선택 항목 (0건이면 통과)
check_md_pick() {
  local it
  it="$(md_item "$1" "$MD_HEAD_PICK")"
  need_all "$(printf '%s\n' "$it" | head -1)" '선택 첫 행' "${MDP_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDP_NAMES" '선택 목록'
  md_subs "$it" "${MDP_SUB[@]}"
}

# check_md_explicit <파일> → 이미 정한 사항 항목의 즉시 수행 명시와 범위를 벗어난 요청 (0건이면 통과)
check_md_explicit() {
  local it b
  it="$(md_item "$1" "$MD_HEAD_KNOWN")"
  need_all "$(printf '%s\n' "$it" | head -1)" '이미 정한 사항 첫 행' "${MDK_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_bold_names)" "$MDK_SUBS" '이미 정한 사항 하위 목록'
  b="$(printf '%s\n' "$it" | item_block "$MDK_L0")"
  need_all "$(printf '%s\n' "$b" | head -1)" '즉시 수행 명시' "${MDK_L0_TEXT[@]}"
  md_same "$(printf '%s\n' "$b" | item_names)" "$MDK_L0_NAMES" '즉시 수행 허용 범위 목록'
  md_subs "$b" "${MDK_L0_SUB[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - **범위를 벗어난 요청**: ')" '범위를 벗어난 요청' "${MDK_OUT[@]}"
}

# check_md_audit <파일> → 정한 감사와 미정인 감사, 5단계, 관련 skill, 선택 기록 (0건이면 통과)
check_md_audit() {
  local it
  it="$(md_item "$1" "$MD_HEAD_KNOWN")"
  need_all "$(printf '%s\n' "$it" | item_block '  - **시작할 때 정한 감사**: ')" '시작할 때 정한 감사' "${MDA_SET[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - **미정인 감사**: ')" '미정인 감사' "${MDA_OPEN[@]}"
  it="$(start_step "$1" 5)"
  need_one "$it" '5단계' "$MDA_STEP_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$MDA_STEP_HEAD")" '5단계의 정한 감사 항목' "${MDA_STEP[@]}"
  need_all "$(h2_section "$1" '관련 skill' | item_block '- issue-audit (권장): ')" '관련 skill의 issue-audit' "${MDA_REL[@]}"
  it="$(md_item "$1" "$MD_HEAD_REC")"
  need_all "$(printf '%s\n' "$it" | head -1)" '선택 기록 첫 행' "${MDA_REC[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDA_REC_NAMES" '선택 기록의 줄 목록'
  md_same "$(printf '%s\n' "$it" | md_bold_names)" "$MDA_REC_SUBS" '선택 기록 하위 목록'
  md_subs "$it" "${MDA_REC_SUB[@]}"
}

# check_md_audit_tpl <summary 템플릿> → 진행 방식·독립 검증 줄이 1개씩 진행 경로 줄 바로 앞에 있고 값 안내가 있다 (0건이면 통과)
check_md_audit_tpl() {
  local m
  m="$(awk '/^## 모델 기록$/ { s = 1; next } /^### Task / || (s && /^## /) { exit } s' "$1")"
  [ "$(grep -cF -- "$MDA_TPL_MODE" "$1")" -eq 1 ] || echo 'summary 템플릿의 진행 방식 줄이 1개가 아님'
  [ "$(grep -cF -- "$MDA_TPL_IND" "$1")" -eq 1 ] || echo 'summary 템플릿의 독립 검증 줄이 1개가 아님'
  md_same "$(printf '%s\n' "$m" | grep -B2 -F -- "$DLC_TPL_HEAD" | sed -E 's/^- \*\*([^*]+)\*\*: .*/\1/' | tr '\n' '|')" '진행 방식|독립 검증|진행 경로|' '모델 기록의 세 줄 순서'
  need_all "$(printf '%s\n' "$m" | grep -F -- "$MDA_TPL_MODE")" '진행 방식 줄' "${MDA_TPL_MODE_VAL[@]}"
  need_all "$(printf '%s\n' "$m" | grep -F -- "$MDA_TPL_IND")" '독립 검증 줄' "${MDA_TPL_IND_VAL[@]}"
}

# check_md_delegate <파일> → 사용자 개입 항목, 열린 결정, 위임을 멈춘 뒤의 값과 `중단 뒤`의 연결 문장 (0건이면 통과)
check_md_delegate() {
  local it
  it="$(md_item "$1" "$MD_HEAD_USER")"
  need_all "$(printf '%s\n' "$it" | head -1)" '사용자 개입 첫 행' "${MDU_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDU_NAMES" '사용자 개입 목록'
  md_same "$(printf '%s\n' "$it" | md_bold_names)" "$MDU_SUBS" '위임 안내 목록'
  md_subs "$it" "${MDU_SUB[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_LIMIT" | item_block '  - 열린 결정: ')" '열린 결정' "${MDU_OPEN[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_REC" | item_block "$MDU_STOP_HEAD")" '위임을 멈춘 뒤' "${MDU_STOP[@]}"
  need_all "$(dl_item "$1" "$DS_AFTER_HEAD" | head -1)" '중단 뒤 첫 행' "${MDU_AFTER[@]}"
}

# check_md_label <파일> → 검토와 위임 판단이 라벨을 읽지 않는다 (0건이면 통과)
check_md_label() {
  need_all "$(md_item "$1" "$MD_HEAD_REVIEW" | head -1)" '검토 첫 행' "${MDN_REVIEW[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_USER" | item_block '  - **위임 판단**: ')" '위임 판단' "${MDN_JUDGE[@]}"
}

# 변형: 항목의 다른 절 이동, 목록 밖 항목 추가, 분기를 옛 문구로 되돌리기
move_item "$MD_HEAD_START" '## 진행 루프' > "$sandbox/mdb-start-out.md"
move_item "$MD_HEAD_PICK"  '## 진행 루프' > "$sandbox/mdb-pick-out.md"
move_item "$MD_HEAD_KNOWN" '## 진행 루프' > "$sandbox/mdb-known-out.md"
move_item "$MD_HEAD_USER"  '## 진행 루프' > "$sandbox/mdb-user-out.md"
move_item "$MD_HEAD_REC"   '## 진행 루프' > "$sandbox/mdb-rec-out.md"
move_item "$MDA_STEP_HEAD" '4. ' > "$sandbox/mdb-step4.md"
drop_row "$MDB_CR_HEAD" > "$sandbox/mdb-no-cr.md"
add_after '     - **시작 보류**: ' '     - **라벨**: `agent-ready` 라벨이 있으면 바로 시작한다.' > "$sandbox/mdb-cr-extra.md"
sub_literal "$SKILL" "${MDB_CR_TEXT[0]}" "만든 이슈로 시작할지 묻고, ${MDB_CR_OLD}" > "$sandbox/mdb-cr-old.md"
add_after "$MDB_CR_HEAD" "     ${MDB_CR_OLD}." > "$sandbox/mdb-cr-both.md"
add_after '  - 이슈 없는 요청: ' '  - 라벨이 있는 이슈: 선택 없이 시작한다.' > "$sandbox/mdb-start-extra.md"
add_after '  - 시작 보류: ' '  - 무응답: 추천안으로 시작한다.' > "$sandbox/mdb-pick-extra.md"
add_after '    - 검증: ' '    - 작업량: 바꿀 파일이 적다.' > "$sandbox/mdb-l0-extra.md"
drop_row '    - 기존 변경: ' > "$sandbox/mdb-l0-less.md"
add_after "$MDU_STOP_HEAD" '  - **라벨**: 라벨이 있으면 구현 값을 그대로 둔다.' > "$sandbox/mdb-rec-extra.md"
add_after '  - 시작 승인 후 위임: ' '  - 무인 진행: 교차 감사까지 묻지 않고 진행한다.' > "$sandbox/mdb-user-extra.md"
for v in mdb-start-out mdb-pick-out mdb-known-out mdb-user-out mdb-rec-out mdb-step4 mdb-no-cr mdb-cr-extra mdb-cr-old mdb-cr-both mdb-start-extra \
         mdb-pick-extra mdb-l0-extra mdb-l0-less mdb-rec-extra mdb-user-extra; do
  variant_differs "$SKILL" "$sandbox/$v.md" "시작 선택 사전 점검: $v"
done

# md_sub_cases <검사 함수> <이름> <머리|문구…> → 문구마다 지운 사본의 격추
md_sub_cases() {
  local fn="$1" l="$2" e
  shift 2
  for e in "$@"; do drop_cases "$fn" "$l" "${e#*|}"; done
}

assert_structure check_md_before "$SKILL"                      pass "시작 선택 전: 실제 SKILL.md 통과"
assert_structure check_md_before "$sandbox/mdb-start-out.md"   fail "시작 선택 전: 시작 선택 항목의 다른 절 이동 격추"
assert_structure check_md_before "$sandbox/mdb-start-extra.md" fail "시작 선택 전: 선택 없이 시작하는 예외 추가 격추"
assert_structure check_md_before "$sandbox/mdb-no-cr.md"       fail "시작 선택 전: 시작 질의 첫 행 삭제 격추"
assert_structure check_md_before "$sandbox/mdb-cr-extra.md"    fail "시작 선택 전: 시작 질의의 분기 추가 격추"
assert_structure check_md_before "$sandbox/mdb-cr-old.md"      fail "시작 선택 전: 시작 질의를 옛 문구로 되돌리기 격추"
assert_structure check_md_before "$sandbox/mdb-cr-both.md"     fail "시작 선택 전: 시작 질의에 옛 문구 추가 격추"
drop_cases check_md_before '시작 선택 전' "$MD_HEAD_START" "${MDB_TEXT[@]}" "${MDB_PTR[@]}" "${MDB_CR_TEXT[@]}"
md_sub_cases check_md_before '시작 선택 전' "${MDB_SUB[@]}" "${MDB_CR_SUB[@]}"

assert_structure check_md_pick "$SKILL"                     pass "시작 선택: 실제 SKILL.md 통과"
assert_structure check_md_pick "$sandbox/mdb-pick-out.md"   fail "시작 선택: 선택 항목의 다른 절 이동 격추"
assert_structure check_md_pick "$sandbox/mdb-pick-extra.md" fail "시작 선택: 목록 밖 선택 추가 격추"
drop_cases check_md_pick '시작 선택' "$MD_HEAD_PICK" "${MDP_TEXT[@]}"
md_sub_cases check_md_pick '시작 선택' "${MDP_SUB[@]}"

assert_structure check_md_explicit "$SKILL"                    pass "즉시 수행 명시: 실제 SKILL.md 통과"
assert_structure check_md_explicit "$sandbox/mdb-known-out.md" fail "즉시 수행 명시: 이미 정한 사항 항목의 다른 절 이동 격추"
assert_structure check_md_explicit "$sandbox/mdb-l0-extra.md"  fail "즉시 수행 명시: 허용 범위 추가 격추"
assert_structure check_md_explicit "$sandbox/mdb-l0-less.md"   fail "즉시 수행 명시: 허용 범위 삭제 격추"
drop_cases check_md_explicit '즉시 수행 명시' "$MD_HEAD_KNOWN" "${MDK_TEXT[@]}" "${MDK_L0_TEXT[@]}" "${MDK_OUT[@]}"
md_sub_cases check_md_explicit '즉시 수행 명시' "${MDK_L0_SUB[@]}"

assert_structure check_md_audit "$SKILL"                    pass "정한 감사: 실제 SKILL.md 통과"
assert_structure check_md_audit "$sandbox/mdb-known-out.md" fail "정한 감사: 이미 정한 사항 항목의 다른 절 이동 격추"
assert_structure check_md_audit "$sandbox/mdb-rec-out.md"   fail "정한 감사: 선택 기록 항목의 다른 절 이동 격추"
assert_structure check_md_audit "$sandbox/mdb-step4.md"     fail "정한 감사: 5단계 항목의 4단계 이동 격추"
assert_structure check_md_audit "$sandbox/mdb-rec-extra.md" fail "정한 감사: 선택 기록의 목록 밖 항목 추가 격추"
drop_cases check_md_audit '정한 감사' "$MD_HEAD_REC" "$MDA_STEP_HEAD" "${MDA_SET[@]}" "${MDA_OPEN[@]}" "${MDA_STEP[@]}" "${MDA_REL[@]}" "${MDA_REC[@]}"
md_sub_cases check_md_audit '정한 감사' "${MDA_REC_SUB[@]}"

awk -v h="$MDA_TPL_IND" 'index($0, h) == 1 { buf = $0; next } { print } /^### Task / && buf != "" && !d { print buf; d = 1 }' \
  "$SUMMARY_TPL" > "$sandbox/mdb-tpl-task.md"
awk -v h="$MDA_TPL_MODE" 'index($0, h) == 1 { buf = $0; next } { print } index($0, "- **진행 경로**: ") == 1 && buf != "" { print buf }' \
  "$SUMMARY_TPL" > "$sandbox/mdb-tpl-order.md"
for v in mdb-tpl-task mdb-tpl-order; do variant_differs "$SUMMARY_TPL" "$sandbox/$v.md" "정한 감사 템플릿 사전 점검: $v"; done
assert_structure check_md_audit_tpl "$SUMMARY_TPL"              pass "정한 감사: 실제 summary 템플릿 통과"
assert_structure check_md_audit_tpl "$sandbox/mdb-tpl-task.md"  fail "정한 감사: 독립 검증 줄의 Task 블록 이동 격추"
assert_structure check_md_audit_tpl "$sandbox/mdb-tpl-order.md" fail "정한 감사: 진행 방식 줄의 자리 변경 격추"
tpl_drop_cases check_md_audit_tpl '정한 감사 템플릿' "$SUMMARY_TPL" "$MDA_TPL_MODE" "$MDA_TPL_IND" "${MDA_TPL_MODE_VAL[@]}" "${MDA_TPL_IND_VAL[@]}"

assert_structure check_md_delegate "$SKILL"                     pass "위임 선택 안내: 실제 SKILL.md 통과"
assert_structure check_md_delegate "$sandbox/mdb-user-out.md"   fail "위임 선택 안내: 사용자 개입 항목의 다른 절 이동 격추"
assert_structure check_md_delegate "$sandbox/mdb-user-extra.md" fail "위임 선택 안내: 목록 밖 개입 방식 추가 격추"
assert_structure check_md_delegate "$sandbox/mdb-rec-out.md"    fail "위임 선택 안내: 선택 기록 항목의 다른 절 이동 격추"
drop_cases check_md_delegate '위임 선택 안내' "$MD_HEAD_USER" "${MDU_TEXT[@]}" "${MDU_OPEN[@]}" "$MDU_STOP_HEAD" "${MDU_STOP[@]}" "${MDU_AFTER[@]}"
md_sub_cases check_md_delegate '위임 선택 안내' "${MDU_SUB[@]}"

assert_structure check_md_label "$SKILL" pass "위임 경로 권장: 실제 SKILL.md 통과 (검토와 위임 판단)"
drop_cases check_md_label '위임 경로 권장' "${MDN_REVIEW[@]}" "${MDN_JUDGE[@]}"

# --- 진행 방식: 즉시 수행·완료 보고 (issue #178) ---------------------------------------------
#
# 즉시 수행(L0)은 기존 active 이슈와 workflow를 그대로 두고 문서와 독립 감사 없이 고치고 검증해 보고한다(AC11).
# 즉시 수행을 골랐다는 이유만으로 외부 행동을 하지 않는다(AC12). 끝나지 않은 것은 방식과 모델에 무관하게 완료로 보고하지 않는다(AC15).

MD_HEAD_L0='- **즉시 수행**: '
MD_HEAD_DONE='- **완료 보고**: '

# 즉시 수행의 하위 항목과 문구 (AC11, D6, D9, D15, D17)
MDQ_TEXT=('문서와 독립 감사 없이 현재 브랜치에서 고치고, 자체 검증을 마친 뒤 결과를 보고한다')
MDQ_NAMES='시작 안내|브랜치|기존 변경|그대로 두는 것|만들지 않는 것|자체 검증|범위 이탈|결과 보고|외부 행동|'
MDQ_SUB=('  - 시작 안내: |파일을 고치기 전에 현재 브랜치 이름, 기존 미커밋 변경, 실행할 검증을 알린다'
         '  - 브랜치: |현재 브랜치에서 그대로 고친다' '  - 브랜치: |새 브랜치는 사용자가 요청할 때만 만든다'
         '  - 기존 변경: |기존 미커밋 변경을 되돌리거나 덮어쓰지 않는다'
         '  - 기존 변경: |이번 변경과 나눌 수 없으면 고치기 전에 충돌을 알리고 선택을 다시 받는다'
         '  - 그대로 두는 것: |기존 active 이슈 디렉토리와 `issue-workflow.md`를 옮기거나 고치지 않는다'
         '  - 만들지 않는 것: |별도 spec·plan·summary를 쓰지 않고 독립 감사를 받지 않는다'
         '  - 자체 검증: |이슈의 AC마다 그 AC를 보는 테스트나 명령을 실행한다' '  - 자체 검증: |AC가 없으면 이슈의 목표를 보는 검증을 실행한다'
         '  - 자체 검증: |사용자가 정한 판정 기준이 있으면 그 기준을 따른다' '  - 자체 검증: |마지막으로 파일을 고친 뒤에 실행한 결과만 근거로 쓴다'
         '  - 범위 이탈: |시작할 때 알리지 않은 허용 범위 이탈이 드러나면 멈추고, 벗어난 이유와 대안을 알린 뒤 선택을 다시 받는다'
         '  - 결과 보고: |바뀐 파일, AC별 결과, 실행한 명령과 결과, 확인하지 못한 항목을 보고한다'
         '  - 결과 보고: |끝나지 않은 것이 있으면 `완료 보고`를 따른다')

# 즉시 수행이 하지 않는 외부 행동 (AC12, D16)
MDX_HEAD='  - 외부 행동: '
MDX_TEXT=('즉시 수행을 선택했다는 이유만으로 커밋·push·PR 제출을 하지 않는다' '사용자가 따로 요청할 때만 요청한 행동을 하고, PR 제출 승인은 항상 받는다')

# 완료로 보고하지 않는 기준 (AC15, D9)
MDO_TEXT=('모든 방식에 적용하며 수행 모델과 무관하다'
           '필수 검증을 실행하지 못했거나 완료 조건을 충족하지 못하면 남은 항목을 알리고 완료로 보고하지 않는다')
MDO_NAMES='필수 검증|남은 항목|근거의 구분|넘긴 AC|지킬 수 없을 때|'
MDO_SUB=('  - 필수 검증: |AC와 사용자가 정한 판정 기준을 판정하는 데 필요한 검증이다' '  - 필수 검증: |검증을 줄이거나 다른 기준으로 바꿔 통과로 적지 않는다'
          '  - 남은 항목: |실행하지 못한 검증은 이유와 함께, 충족하지 못한 완료 조건은 AC마다 적는다'
          '  - 근거의 구분: |실제로 실행한 결과와 사용자가 확인한 결과만 검증 근거로 적는다'
          '  - 근거의 구분: |시작 선택이나 위임 승인은 검증 근거로 적지 않는다'
          '  - 넘긴 AC: |`### 완료 확인`에서 원장이나 새 이슈로 넘긴 AC는 충족으로 적지 않고 남은 항목에 넘긴 곳을 적는다'
          '  - 지킬 수 없을 때: |필수 검증이나 승인 범위를 지킬 수 없으면 해당 작업을 멈추고 이유를 알린다')

# check_md_l0 <파일> → 즉시 수행 항목 (0건이면 통과)
check_md_l0() {
  local it
  check_md_place "$1"
  it="$(md_item "$1" "$MD_HEAD_L0")"
  need_all "$(printf '%s\n' "$it" | head -1)" '즉시 수행 첫 행' "${MDQ_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDQ_NAMES" '즉시 수행 하위 목록'
  md_subs "$it" "${MDQ_SUB[@]}"
}

# check_md_l0_out <파일> → 즉시 수행의 외부 행동 (0건이면 통과)
check_md_l0_out() {
  local it
  it="$(md_item "$1" "$MD_HEAD_L0")"
  need_one "$it" '즉시 수행' "$MDX_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$MDX_HEAD")" '외부 행동' "${MDX_TEXT[@]}"
}

# check_md_done <파일> → 완료 보고 항목 (0건이면 통과)
check_md_done() {
  local it
  check_md_place "$1"
  it="$(md_item "$1" "$MD_HEAD_DONE")"
  need_all "$(printf '%s\n' "$it" | head -1)" '완료 보고 첫 행' "${MDO_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDO_NAMES" '완료 보고 하위 목록'
  md_subs "$it" "${MDO_SUB[@]}"
}

# 변형: 항목의 다른 절 이동, 목록 밖 예외 추가, 외부 행동의 다른 항목 이동
move_item "$MD_HEAD_L0"   '## 진행 루프' > "$sandbox/mdq-l0-out.md"
move_item "$MD_HEAD_DONE" '## 진행 루프' > "$sandbox/mdq-done-out.md"
move_item "$MDX_HEAD" '  - 필수 검증: ' > "$sandbox/mdq-ext-done.md"
add_after '  - 그대로 두는 것: ' '  - 오래된 이슈: 끝난 active 이슈는 `archive/`로 옮긴다.' > "$sandbox/mdq-l0-extra.md"
add_after "$MDX_HEAD" '  - 작은 변경: 작은 변경은 바로 커밋한다.' > "$sandbox/mdq-ext-extra.md"
add_after '  - 지킬 수 없을 때: ' '  - 즉시 수행: 즉시 수행은 검증 없이 완료로 보고한다.' > "$sandbox/mdq-done-extra.md"
for v in mdq-l0-out mdq-done-out mdq-ext-done mdq-l0-extra mdq-ext-extra mdq-done-extra; do
  variant_differs "$SKILL" "$sandbox/$v.md" "즉시 수행 사전 점검: $v"
done

assert_structure check_md_l0 "$SKILL"                    pass "즉시 수행: 실제 SKILL.md 통과"
assert_structure check_md_l0 "$sandbox/mdq-l0-out.md"    fail "즉시 수행: 항목의 다른 절 이동 격추"
assert_structure check_md_l0 "$sandbox/mdq-l0-extra.md"  fail "즉시 수행: active 이슈를 옮기는 예외 추가 격추"
assert_structure check_md_l0 "$sandbox/mdq-ext-extra.md" fail "즉시 수행: 커밋하는 예외 추가 격추"
drop_cases check_md_l0 '즉시 수행' "$MD_HEAD_L0" "${MDQ_TEXT[@]}"
md_sub_cases check_md_l0 '즉시 수행' "${MDQ_SUB[@]}"

assert_structure check_md_l0_out "$SKILL"                   pass "즉시 수행 외부 행동: 실제 SKILL.md 통과"
assert_structure check_md_l0_out "$sandbox/mdq-l0-out.md"   fail "즉시 수행 외부 행동: 즉시 수행 항목의 다른 절 이동 격추"
assert_structure check_md_l0_out "$sandbox/mdq-ext-done.md" fail "즉시 수행 외부 행동: 완료 보고 항목으로 이동 격추"
drop_cases check_md_l0_out '즉시 수행 외부 행동' "$MDX_HEAD" "${MDX_TEXT[@]}"

assert_structure check_md_done "$SKILL"                     pass "완료 보고: 실제 SKILL.md 통과"
assert_structure check_md_done "$sandbox/mdq-done-out.md"   fail "완료 보고: 항목의 다른 절 이동 격추"
assert_structure check_md_done "$sandbox/mdq-done-extra.md" fail "완료 보고: 완료로 보고하는 예외 추가 격추"
drop_cases check_md_done '완료 보고' "$MD_HEAD_DONE" "${MDO_TEXT[@]}"
md_sub_cases check_md_done '완료 보고' "${MDO_SUB[@]}"

# --- 진행 방식: 자체 검증으로 마치기·독립 검증·재개와 정리 (issue #178) ----------------------
#
# 구현 감사를 생략한 이슈는 자체 검증으로, 감사를 고른 이슈는 고른 대상만 감사받아 마친다(AC13). `### 완료 확인`의 보이는 값·권장
# 목록은 그대로 두고 다른 값은 `자체 검증으로 마치기`에만 적는다(plan `설계 결정`). 재개와 정리는 그 이슈의 기록을 따른다(AC14).
# 다른 절과 템플릿의 연결 문장은 그 자리(소절·단계·항목) 범위에서만 센다.

MD_HEAD_SELF='- **자체 검증으로 마치기**: '
MD_HEAD_IND='- **독립 검증**: '
MD_HEAD_BACK='- **재개와 정리**: '

# 대상, 실행 커밋, 충족 기준, 완료 확인의 값, Task N 진입, 남은 AC, 계획 재감사, 되돌릴 때 비우는 기록 (AC13, AC15, D7, D22, D28, D29)
MDV_TEXT=('대상은 `진행 경로`가 `위임`이 아니고 `독립 검증`의 구현 값이 `생략`인 이슈다' '직접 설정으로 구현 감사를 뺀 이슈도 같다'
          '다른 절과 템플릿의 `구현 감사를 생략한 이슈`는 이 대상을 가리킨다' '교차 감사를 받지 않고 아래대로 마친다')
MDV_NAMES='실행 커밋|충족 기준|보이는 값|권장|생략 기록|루프 기록|Task N 진입|남은 AC|계획 재감사|되돌릴 때 비우는 기록|전체 회귀 실패|기준에 못 미친 마무리|'
MDV_SUB=('  - 실행 커밋: |`[D]` 줄은 모두 한 커밋에서 실행하고, 통과한 줄의 `확인` 칸에 그 커밋의 `자체 검증 <짧은 SHA>`를 적는다'
         '  - 실행 커밋: |`[QD]`·`[ND]` 줄에는 사용자가 확인한 날짜를 적는다' '  - 실행 커밋: |통과하거나 확인받지 못한 줄은 비워 둔다'
         '  - 실행 커밋: |실행하기 전에 구현과 spec·plan에 미커밋 변경이 있으면 커밋할지 사용자에게 묻고, 커밋하지 않으면 `자체 검증`을 적지 않는다'
         '  - 실행 커밋: |`이관`으로 시작하는 줄은 실행하지 않고 `확인` 칸을 바꾸지 않는다'
         '  - 충족 기준: |AC의 `[D]` 줄이 하나 이상이고 모두 통과했으며, `[QD]`·`[ND]` 줄이 있으면 사용자가 모두 확인했을 때 충족이다'
         '  - 충족 기준: |구현 AI가 자기 구현의 `[QD]` 줄을 스스로 채점하지 않는다'
         '  - 보이는 값: |1단계 상태·2단계 상태·종합 판정은 `생략`으로, 확인한 줄 수는 `### 완료 확인`의 기준대로 보여 준다'
         '  - 권장: |모든 AC가 `충족 기준`을 채웠거나 `이관`이면 `마무리`를, 그 밖은 남은 AC를 보여 주며 `다음 회차`를 권장한다' '  - 권장: |결정은 사용자가 한다'
         '  - 생략 기록: |사용자가 `마무리`로 정할 때 summary `최종 audit 모델` 행의 모델 칸과 effort 칸에 `생략`을 적는다'
         '  - 생략 기록: |이 기록으로 이슈 완료 조건과 plan Task N의 교차 벤더 `[QD]` 두 줄을 채운 것으로 본다'
         '  - 루프 기록: |`구현 검증 커밋`은 `-`로 두고, `검증 결과`에 `자체 검증 <짧은 SHA>: 테스트 계획 n/m줄`을 적는다'
         '  - 루프 기록: |여기에 적은 커밋이 그 이슈의 자체 검증 커밋이다' '  - 루프 기록: |실행할 `[D]` 줄이 없으면 완료 확인 시점의 HEAD를 적는다'
         '  - Task N 진입: |`### 마무리`의 `들어가기 전 판별`에서 `구현 검증 커밋` 대신 자체 검증 커밋을 기준으로 쓴다'
         '  - Task N 진입: |바뀌었는지와 세지 않는 변경은 `### 구현 검증`의 `바뀌었는지의 판별`을 그대로 따른다'
         '  - Task N 진입: |바뀌었으면 바뀐 파일을 사용자에게 보여 주고, `되돌릴 때 비우는 기록`과 그 회차의 `결정` 칸을 비운 뒤 자체 검증과 완료 확인을 다시 한다'
         '  - Task N 진입: |회차는 더하지 않는다'
         '  - 남은 AC: |모든 AC가 `충족 기준`을 채웠거나 `이관`일 때만 Task N에 들어간다'
         '  - 남은 AC: |`Task N 진입`의 판별과 따로 보며, 남은 AC가 있으면 `마무리`로 정했어도 들어가지 않는다'
         '  - 남은 AC: |남은 항목을 AC마다 보여 주고, `최종 audit 모델` 행의 `생략`과 그 회차의 `결정` 칸을 비운 뒤 완료 확인을 다시 한다'
         '  - 계획 재감사: |계획 값이 `수행`인 이슈는 지난 계획 검증 뒤에 "새 이슈 시작 시" 5단계의 다시 받는 조건에 맞는 변경이 있으면 자체 검증보다 먼저 계획 감사를 다시 받는다'
         '  - 계획 재감사: |자체 검증 없이 완료 확인만 다시 할 때는 완료 확인보다 먼저 받는다'
         '  - 계획 재감사: |`이관`을 적으려고 더한 `[ND]` 줄은 조건에 맞는 변경으로 세지 않는다' '  - 계획 재감사: |이때도 회차는 더하지 않는다'
         '  - 되돌릴 때 비우는 기록: |`최종 audit 모델` 행의 `생략`, `확인` 칸의 `자체 검증` 표기, 사용자 확인 날짜 셋이다'
         '  - 되돌릴 때 비우는 기록: |`이관`으로 시작하는 `확인` 칸은 비우지 않는다'
         '  - 전체 회귀 실패: |Task N 전체 회귀가 실패하면 `되돌릴 때 비우는 기록`을 비우고 `### 마무리`의 `구현을 고칠 때`를 따라 다음 회차로 돌아간다'
         '  - 기준에 못 미친 마무리: |완화나 테스트 변경을 승인받으면 `Task N 진입`에 걸려 바뀐 기준으로 다시 검증한다')
MDV_PICK_HEAD='- **구현 감사 선택**: '
MDV_PICK=('위임 경로는 이 항목을 하지 않고 아래 `위임 경로` 항목을 따른다' '구현 값이 `수행`이면 아래 `감사 실행`을 따른다' '`생략`이면 교차 감사를 받지 않고 `## 진행 방식`의 `자체 검증으로 마치기`를 따른다'
          '`미정`이면 이 단계에서 감사 수행 여부를 묻고, 정한 값으로 `독립 검증` 줄을 바꾼다' '줄이 없으면 `## 진행 방식`의 `선택 기록`으로 값을 정한다')
MDV_DONE_HEAD='- **구현 감사를 생략한 이슈**: '
MDV_DONE=('`확인 칸`, `보이는 값`, `권장`은 `## 진행 방식`의 `자체 검증으로 마치기`를 따른다')
MDV_ENTRY=('구현 감사를 생략한 이슈는 기준 커밋과 바뀌었을 때의 처리를 `## 진행 방식`의 `자체 검증으로 마치기`대로 한다'
           '세지 않는 변경은 이 이슈도 `### 구현 검증`의 `바뀌었는지의 판별`에 적힌 목록만 쓴다')
MDV_FIX=('구현 감사를 생략한 이슈는 `## 진행 방식`의 `되돌릴 때 비우는 기록`도 비운다')
MDV_DONE1=('구현 감사를 생략한 이슈는 `최종 audit 모델` 행에 적은 `생략` 기록으로 이 조건을 채운다' '`## 진행 방식`의 `자체 검증으로 마치기`를 따른다')
MDV_TPL_MODEL=('구현 감사를 생략한 이슈와 위임 경로는 완료 확인에서 `마무리`를 적을 때 `생략`')
MDV_TPL_LOOP=('구현 감사를 생략한 이슈는 구현 검증 커밋을 `-`로 두고 검증 결과에 `자체 검증 <짧은 SHA>: 테스트 계획 n/m줄`을 적는다')
MDV_PLAN_CHECK=('구현 감사를 생략한 이슈는 `[D]` 줄에 `자체 검증 <짧은 SHA>`를, `[QD]` 줄에 사용자가 확인한 날짜를 적는다')
MDV_PLAN_AC=('구현 감사를 생략한 이슈는 issue-work `자체 검증으로 마치기`의 `충족 기준`을 채운 AC를 체크한다')
MDV_PLAN_QD='구현 감사를 생략한 이슈도 summary `최종 audit 모델` 행의 `생략` 기록으로 위 두 `[QD]` 줄을 채운 것으로 본다'
MDV_WF_HEAD='자체 검증: '
MDV_WF=('시작 선택이나 구현 검증에서 구현 감사를 생략한 이슈는 교차 감사를 받지 않고' '`확인` 칸에 `자체 검증 <짧은 SHA>`로 적는다'
        '자체 검증 커밋 뒤에 바뀐 것이 있으면 Task N에 들어가지 않고 자체 검증과 완료 확인을 다시 한다'
        'issue-work SKILL.md `## 진행 방식`의 `자체 검증으로 마치기`')

# 고른 대상별 감사와 벤더 조건 (AC13, D8)
MDI_TEXT=('고른 대상마다 따로 감사를 받는다' '직접 설정으로 둘 가운데 하나만 고를 수 있다' '감사는 사용자가 직접 실행하고 구현 AI는 실행하지 않는다')
MDI_NAMES='계획 감사|구현 감사|생략한 대상|'
MDI_SUB=('  - 계획 감사: |계획 값이 `수행`이면 계획 모델과 다른 벤더 모델로 "새 이슈 시작 시" 5단계대로 받는다'
         '  - 구현 감사: |구현 값이 `수행`이면 구현 모델과 다른 벤더 모델로 `### 구현 검증`대로 받는다'
         '  - 구현 감사: |구현에 여러 벤더가 관여했으면 그 벤더 모두와 다른 벤더 모델로 받는다'
         '  - 생략한 대상: |감사를 받지 않고, 감사를 통과한 것으로 적지 않는다')

# 재개와 정리의 대상 이슈와 따르는 기록, archive로 옮긴 이슈의 안내 (AC14, D19, D24, D31)
MDG_TEXT=('`--resume`과 `--clear`는 대상 이슈를 먼저 정하고 그 이슈의 기록을 따른다')
MDG_NAMES='번호를 받은 때|번호가 없는 때|재개|고른 기록이 없는 이슈|정리|'
MDG_SUB=('  - 번호를 받은 때: |그 이슈의 디렉토리만 재개하거나 정리하고 다른 active 이슈는 건드리지 않는다'
         '  - 번호를 받은 때: |`active/`에 그 이슈가 없으면 `archive/issue-<번호>/`를 본다' '  - 번호를 받은 때: |번호로 지정한 이슈라 명시적으로 언급한 것으로 본다'
         '  - 번호를 받은 때: |`archive/`에 있으면 이미 옮긴 이슈라고 알리고, summary Task N에 `PR 대기`가 있으면 PR을 아직 만들지 않았을 때 git-pr을 실행하라고 안내한다'
         '  - 번호를 받은 때: |둘 다 없으면 남긴 기록이 없다고 알린다' '  - 번호를 받은 때: |`active/`에 없는 이슈는 어느 경우든 재개하거나 정리하지 않고 끝낸다'
         '  - 번호를 받은 때: |다른 active 이슈 번호가 든 `99_workspace/` 파일도 정리 대상에 넣지 않는다'
         '  - 번호가 없는 때: |같은 대화에서 마지막으로 다룬 이슈가 즉시 수행이면 대상 이슈를 묻고, 답을 받기 전에는 다른 이슈를 재개하거나 정리하지 않는다'
         '  - 번호가 없는 때: |그 밖에는 `active/`의 이슈를 대상으로 한다'
         '  - 재개: |`진행 방식`·`독립 검증`·`진행 경로`를 요약에 보여 주고 그 값대로 다음 단계를 정한다'
         '  - 고른 기록이 없는 이슈: |summary를 만들기 전에 끊긴 이슈는 고른 기록이 없다고 알리고 시작 선택을 다시 받는다'
         '  - 고른 기록이 없는 이슈: |이미 쓴 spec은 그대로 이어 쓴다'
         '  - 고른 기록이 없는 이슈: |기록을 남기는 방식을 고르면 "새 이슈 시작 시" 1·2단계를 다시 하지 않고 3단계부터 이어 간다'
         '  - 정리: |`독립 검증`의 구현 값이 `생략`이면 `최종 audit 모델` 행의 `생략`을, `수행`이면 감사 모델 기록을 완료 조건으로 본다'
         '  - 정리: |`진행 경로`가 `위임`이면 `## 위임 경로`의 완료 조건을 따르고, 아래 남은 AC와 자체 검증 커밋은 보지 않는다'
         '  - 정리: |`진행 경로`가 `위임`이 아니고 구현 값이 `생략`이면 `자체 검증으로 마치기`의 `남은 AC`도 보고, 남은 AC가 있으면 미완료 항목으로 보여 준다'
         '  - 정리: |그 이슈는 자체 검증 커밋 뒤의 변경도 `자체 검증으로 마치기`의 `Task N 진입`과 같은 기준으로 판별하고, 바뀌었으면 바뀐 파일을 미완료 항목으로 보여 준다'
         '  - 정리: |자체 검증 커밋을 찾을 수 없어 판별하지 못해도 미완료 항목으로 보여 준다'
         '  - 정리: |`--clear`는 `되돌릴 때 비우는 기록`과 `결정` 칸을 비우지 않고, 자체 검증과 완료 확인을 다시 해야 한다고 알린다'
         '  - 정리: |Task N에서 실행한 `--clear`도 같은 기준을 쓰며, Task N이 바꾼 마무리 문서와 체크 표시는 세지 않는 변경이라 미완료로 보지 않는다'
         '  - 정리: |구현 값이 `미정`이면 미완료 항목으로 보여 준다')
MDG_OPT_HEAD='- **대상과 기록**: '
MDG_RESUME=('대상 이슈와 다음 단계는 `## 진행 방식`의 `재개와 정리`로 정한다')
MDG_CLEAR=('대상 이슈와 완료 조건은 `## 진행 방식`의 `재개와 정리`로 정한다' '번호를 받으면 `active/`에 다른 이슈가 있어도 그 이슈만 정리한다')
MDG_READ=('번호를 받으면 이슈 디렉토리는 그 이슈의 것만 읽는다')

# check_md_self <파일> → 자체 검증으로 마치기 항목과 루프·완료 조건의 연결 문장 (0건이면 통과)
check_md_self() {
  local it
  check_md_place "$1"
  it="$(md_item "$1" "$MD_HEAD_SELF")"
  need_all "$(printf '%s\n' "$it" | head -1)" '자체 검증으로 마치기 첫 행' "${MDV_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDV_NAMES" '자체 검증으로 마치기 하위 목록'
  md_subs "$it" "${MDV_SUB[@]}"
  it="$(loop_part "$1" '구현 검증')"
  need_one "$it" '구현 검증' "$MDV_PICK_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$MDV_PICK_HEAD")" '구현 감사 선택' "${MDV_PICK[@]}"
  it="$(loop_part "$1" '완료 확인')"
  need_one "$it" '완료 확인' "$MDV_DONE_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$MDV_DONE_HEAD")" '완료 확인의 연결' "${MDV_DONE[@]}"
  it="$(loop_part "$1" '마무리')"
  need_all "$(printf '%s\n' "$it" | item_block '- **들어가기 전 판별**: ')" '들어가기 전 판별의 연결' "${MDV_ENTRY[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '- **구현을 고칠 때**: ')" '구현을 고칠 때의 연결' "${MDV_FIX[@]}"
  need_all "$(dw_done_step "$1" 1 | grep -F -- "${MDV_DONE1[0]}")" '이슈 완료 시 1단계의 연결' "${MDV_DONE1[@]}"
}

# check_md_self_sum <summary 템플릿> → 최종 audit 모델 행과 루프 기록 안내 (0건이면 통과)
check_md_self_sum() {
  need_all "$(grep -F -- '| 최종 audit 모델 |' "$1")" '최종 audit 모델 행' "${MDV_TPL_MODEL[@]}"
  need_all "$(h2_section "$1" '루프 기록')" '루프 기록 안내' "${MDV_TPL_LOOP[@]}"
}

# check_md_self_plan <plan 템플릿> → 확인 칸 규칙, 충족 AC 체크, 두 `[QD]` 줄 뒤의 예외 문장 (0건이면 통과)
check_md_self_plan() {
  need_all "$(h2_section "$1" '테스트 계획')" '확인 칸 안내' "${MDV_PLAN_CHECK[@]}"
  need_all "$(dw_tn_step "$1" '충족 AC 체크')" 'Task N 충족 AC 체크' "${MDV_PLAN_AC[@]}"
  awk '/^### Task N/ { s = 1 } s' "$1" | QD="$MDV_PLAN_QD" awk '/^  - \[QD\] / { q++; last = NR } index($0, ENVIRON["QD"]) { n++; at = NR }
    END { if (n != 1) print "Task N의 자체 검증 [QD] 예외 문장 " n + 0 "개 (기대 1개)"
          else if (!(q == 2 && at > last)) print "자체 검증 [QD] 예외 문장이 두 [QD] 줄 뒤가 아님" }'
}

# check_md_self_wf <workflow 템플릿> → 단계 목록 뒤의 자체 검증 단락과 이슈 완료 시 1단계 (0건이면 통과)
check_md_self_wf() {
  local b
  b="$(loop_section "$1")"
  printf '%s\n' "$b" | awk -v h="$MDV_WF_HEAD" '/^5\. \*\*/ { five = NR } index($0, h) == 1 { n++; at = NR }
    END { if (n != 1) print "진행 루프의 자체 검증 단락 " n + 0 "개 (기대 1개)"
          else if (!(five && at > five)) print "자체 검증 단락이 단계 목록 뒤가 아님" }'
  need_all "$(printf '%s\n' "$b" | awk -v h="$MDV_WF_HEAD" 'index($0, h) == 1')" '자체 검증 단락' "${MDV_WF[@]}"
  need_all "$(dw_done_step "$1" 1 | grep -F -- "${MDV_DONE1[0]}")" '이슈 완료 시 1단계의 연결' "${MDV_DONE1[0]}" "issue-work SKILL.md ${MDV_DONE1[1]}"
}

# check_md_ind <파일> → 독립 검증 항목 (0건이면 통과)
check_md_ind() {
  local it
  it="$(md_item "$1" "$MD_HEAD_IND")"
  need_all "$(printf '%s\n' "$it" | head -1)" '독립 검증 첫 행' "${MDI_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDI_NAMES" '독립 검증 대상 목록'
  md_subs "$it" "${MDI_SUB[@]}"
}

# check_md_back <파일> → 재개와 정리 항목과 `--resume`·`--clear`의 연결 문장 (0건이면 통과)
check_md_back() {
  local it
  it="$(md_item "$1" "$MD_HEAD_BACK")"
  need_all "$(printf '%s\n' "$it" | head -1)" '재개와 정리 첫 행' "${MDG_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$MDG_NAMES" '재개와 정리 하위 목록'
  md_subs "$it" "${MDG_SUB[@]}"
  it="$(opt_section "$1" --resume)"
  need_one "$it" '--resume' "$MDG_OPT_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$MDG_OPT_HEAD")" '--resume 대상과 기록' "${MDG_RESUME[@]}"
  need_all "$(opt_step "$1" --resume 1)" '--resume 1단계' "${MDG_READ[@]}"
  it="$(opt_section "$1" --clear)"
  need_one "$it" '--clear' "$MDG_OPT_HEAD"
  need_all "$(printf '%s\n' "$it" | item_block "$MDG_OPT_HEAD")" '--clear 대상과 기록' "${MDG_CLEAR[@]}"
}

# 변형: 항목의 다른 절 이동, 목록 밖 항목 추가, 연결 문장의 자리 이동
move_item "$MD_HEAD_SELF"  '## 진행 루프' > "$sandbox/mdv-self-out.md"
move_item "$MD_HEAD_IND"   '## 진행 루프' > "$sandbox/mdv-ind-out.md"
move_item "$MD_HEAD_BACK"  '## 진행 루프' > "$sandbox/mdv-back-out.md"
move_item "$MDV_PICK_HEAD" '### 마무리' > "$sandbox/mdv-pick-done.md"
move_item "$MDV_DONE_HEAD" '### PR 뒤 피드백' > "$sandbox/mdv-done-fin.md"
add_after '  - 기준에 못 미친 마무리: ' '  - 작은 변경: 작은 변경은 자체 검증 없이 마친다.' > "$sandbox/mdv-self-extra.md"
add_after '  - 생략한 대상: ' '  - 같은 벤더: 다른 벤더가 없으면 같은 벤더로 감사한다.' > "$sandbox/mdv-ind-extra.md"
add_after '  - 번호가 없는 때: ' '  - 기록이 없는 이슈: 다른 active 이슈를 이어서 진행한다.' > "$sandbox/mdv-back-extra.md"
for v in mdv-self-out mdv-ind-out mdv-back-out mdv-pick-done mdv-done-fin mdv-self-extra mdv-ind-extra mdv-back-extra; do
  variant_differs "$SKILL" "$sandbox/$v.md" "자체 검증 사전 점검: $v"
done

assert_structure check_md_self "$SKILL"                     pass "자체 검증으로 마치기: 실제 SKILL.md 통과"
assert_structure check_md_self "$sandbox/mdv-self-out.md"   fail "자체 검증으로 마치기: 항목의 다른 절 이동 격추"
assert_structure check_md_self "$sandbox/mdv-self-extra.md" fail "자체 검증으로 마치기: 검증 없이 마치는 예외 추가 격추"
assert_structure check_md_self "$sandbox/mdv-pick-done.md"  fail "자체 검증으로 마치기: 구현 감사 선택 항목의 완료 확인 이동 격추"
assert_structure check_md_self "$sandbox/mdv-done-fin.md"   fail "자체 검증으로 마치기: 완료 확인 연결 항목의 마무리 이동 격추"
drop_cases check_md_self '자체 검증으로 마치기' "$MD_HEAD_SELF" "$MDV_PICK_HEAD" "$MDV_DONE_HEAD" "${MDV_TEXT[@]}" "${MDV_PICK[@]}" "${MDV_DONE[@]}" \
  "${MDV_ENTRY[@]}" "${MDV_FIX[@]}" "${MDV_DONE1[@]}"
md_sub_cases check_md_self '자체 검증으로 마치기' "${MDV_SUB[@]}"

assert_structure check_md_self_sum "$SUMMARY_TPL" pass "자체 검증으로 마치기: 실제 summary 템플릿 통과"
tpl_drop_cases check_md_self_sum '자체 검증 summary 템플릿' "$SUMMARY_TPL" "${MDV_TPL_MODEL[@]}" "${MDV_TPL_LOOP[@]}"
assert_structure check_md_self_plan "$TEMPLATE" pass "자체 검증으로 마치기: 실제 plan 템플릿 통과"
tpl_drop_cases check_md_self_plan '자체 검증 plan 템플릿' "$TEMPLATE" "${MDV_PLAN_CHECK[@]}" "${MDV_PLAN_AC[@]}" "$MDV_PLAN_QD"
assert_structure check_md_self_wf "$WORKFLOW_TPL" pass "자체 검증으로 마치기: 실제 workflow 템플릿 통과"
tpl_drop_cases check_md_self_wf '자체 검증 workflow 템플릿' "$WORKFLOW_TPL" "$MDV_WF_HEAD" "${MDV_WF[@]}" "${MDV_DONE1[0]}"
awk -v h="$MDV_WF_HEAD" 'index($0, h) == 1 { buf = $0; next } { print } /^## 작업 진행 중$/ && buf != "" { print ""; print buf }' \
  "$WORKFLOW_TPL" > "$sandbox/mdv-wf-out.md"
variant_differs "$WORKFLOW_TPL" "$sandbox/mdv-wf-out.md" "자체 검증 workflow 템플릿 사전 점검: 단락 이동"
assert_structure check_md_self_wf "$sandbox/mdv-wf-out.md" fail "자체 검증으로 마치기: workflow 단락의 다른 절 이동 격추"

assert_structure check_md_ind "$SKILL"                    pass "독립 검증 대상: 실제 SKILL.md 통과"
assert_structure check_md_ind "$sandbox/mdv-ind-out.md"   fail "독립 검증 대상: 항목의 다른 절 이동 격추"
assert_structure check_md_ind "$sandbox/mdv-ind-extra.md" fail "독립 검증 대상: 같은 벤더 예외 추가 격추"
drop_cases check_md_ind '독립 검증 대상' "$MD_HEAD_IND" "${MDI_TEXT[@]}"
md_sub_cases check_md_ind '독립 검증 대상' "${MDI_SUB[@]}"

assert_structure check_md_back "$SKILL"                     pass "재개와 정리 대상: 실제 SKILL.md 통과"
assert_structure check_md_back "$sandbox/mdv-back-out.md"   fail "재개와 정리 대상: 항목의 다른 절 이동 격추"
assert_structure check_md_back "$sandbox/mdv-back-extra.md" fail "재개와 정리 대상: 다른 이슈를 이어 가는 예외 추가 격추"
drop_cases check_md_back '재개와 정리 대상' "$MD_HEAD_BACK" "$MDG_OPT_HEAD" "${MDG_TEXT[@]}" "${MDG_RESUME[@]}" "${MDG_READ[@]}" "${MDG_CLEAR[@]}"
md_sub_cases check_md_back '재개와 정리 대상' "${MDG_SUB[@]}"

# --- 감사 자동 호출: 감사 실행 선택·호출 명령 (issue #171) ----------------------------------
#
# 감사 실행 방식(`직접`·`자동 호출`)은 시작 선택에서 정하고 summary `감사 실행` 줄에 남긴다. 정한 값은 5단계·구현 검증에서 다시 묻지 않고
# `미정`만 그 감사가 필요할 때 기본값 없이 묻는다(AC1). 로컬 규칙 파일에 호출 명령이 없으면 자동 호출을 선택지로 내지 않는다(AC2).
# 자동 호출의 규칙은 `## 위임 경로` 뒤의 `## 감사 자동 호출` 절 한 곳에 두고, 절의 항목 이름과 순서를 닫힌 목록(AH_ITEMS)으로 견준다.
# 항목을 더하는 Task가 자기 테스트 커밋에서 목록에 이름을 더한다. 문구는 그 항목 범위 안에서만 세고 어미까지 적는다(K-0071).

AH_ITEMS='대상|호출 명령|호출|커밋|리포트 확인|자동 결정|결정 기록|완료 확인|멈추는 조건|위임 경로|'
AH_HEAD_TARGET='- **대상**: '
AH_HEAD_CMD='- **호출 명령**: '

# 대상 항목: 적용 범위와 선택·실행 방식의 적용 (AC1, D1, D2, D11)
AHT_TEXT=('summary `감사 실행` 줄이 `자동 호출`인 이슈에서 `독립 검증`이 `수행`인 감사에만 적용한다' '`생략`인 감사는 호출하지 않는다')
AHT_NAMES='선택|실행 방식의 적용|직접|'
AHT_SUB=('  - 선택: |자동 호출은 사용자가 이슈마다 시작 선택이나 감사가 필요한 시점의 질의에서 명시적으로 고른 경우에만 한다'
         '  - 선택: |이 선택 말고 따로 승인 단계를 두지 않는다'
         '  - 실행 방식의 적용: |감사 수행 여부와 실행 방식은 따로 정한다'
         '  - 실행 방식의 적용: |수행하기로 정한 감사에는 모두 같은 실행 방식을 적용한다')

# `## 진행 방식`의 시작 선택·제시·선택·이미 정한 사항·선택 기록 (AC1, D1, D2, D11)
AHS_START=('독립 검증에서 수행하기로 정한 감사가 있으면 감사 실행 방식도 함께 고른다' '감사 실행 방식의 규칙은 `## 감사 자동 호출`을 따른다')
AHS_SHOW=('수행할 감사가 있으면 감사 실행 방식(`직접`이나 `자동 호출`)을 함께 적는다')
AHS_PICK=('수행하기로 정한 감사가 있으면 감사 실행 방식도 정한다')
AHS_SET=('시작 선택에서 정한 감사 실행 방식도 다시 묻지 않고 그 값대로 처리한다')
AHS_OPEN=('감사 실행 방식은 수행하기로 정한 감사가 처음 필요할 때 기본값 없이 묻고, 정한 값으로 `감사 실행` 줄의 `미정`을 바꾼다'
          '이미 정한 실행 방식은 다시 묻지 않는다')
AHS_REC=('수행하기로 정한 감사의 실행 방식은 같은 때 `진행 경로` 줄 뒤의 `감사 실행` 줄에 적는다'
         '값은 `직접`, `자동 호출`, `미정`, `해당 없음` 넷이다'
         '`해당 없음`은 `독립 검증`의 계획 값과 구현 값이 모두 `생략`일 때만 적고, 그 밖에 실행 방식을 아직 정하지 않았으면 `미정`을 적는다'
         '이미 정한 실행 방식은 감사 하나가 `미정`이어도 `미정`으로 바꾸지 않는다')
AHS_NOLINE=('`감사 실행` 줄이 없으면 `직접`으로 본다')
# "새 이슈 시작 시" 5단계와 `### 구현 검증`이 `감사 실행` 줄을 읽는다 (AC1)
AHS_STEP=('계획 값이 `수행`이면 summary `감사 실행` 줄도 본다'
          '`직접`이나 `자동 호출`이면 묻지 않고 그 값대로 하고, `미정`이면 이 단계에서 기본값 없이 묻고 정한 값으로 `감사 실행` 줄을 바꾼다')
AHS_VERIFY=('구현 값이 `수행`이면 summary `감사 실행` 줄도 본다'
            '`미정`이면 이 단계에서 기본값 없이 실행 방식을 묻고, 정한 값으로 `감사 실행` 줄을 바꾼다')
# summary 템플릿: `진행 경로` 줄 바로 뒤의 `감사 실행` 줄과 값 넷 (AC1, D11)
AHS_TPL_HEAD='- **감사 실행**: '
AHS_TPL_VAL=('`직접`' '`자동 호출`' '`미정`' '`해당 없음`' '`해당 없음`은 `독립 검증`의 두 값이 모두 `생략`일 때만 적는다' '줄이 없으면 `직접`으로 본다')

# 호출 명령 항목: 파일·절·항목, 자리표시자, 없는 것으로 보는 경우 (AC2, D4, D12, D15)
AHC_TEXT=('호출 명령은 사용자가 `.ai/10_rules/testing-principles-local.md`의 `## 감사 호출` 절에 적는다' '절에는 `호출 명령`과 `시간 제한` 두 항목을 둔다')
AHC_NAMES='호출 명령 항목|시간 제한 항목|없는 호출 명령|doc 프로파일|도구 이름|'
AHC_SUB=('  - 호출 명령 항목: |셸 명령 한 줄이다'
         "  - 호출 명령 항목: |호출 문장 자리에는 자리표시자 \`<호출 문장>\`을 작은따옴표로 감싸 \`'<호출 문장>'\`로 둔다"
         '  - 시간 제한 항목: |분 단위로 적는다'
         '  - 없는 호출 명령: |파일이나 `## 감사 호출` 절이 없거나 `호출 명령` 값이 비어 있으면 호출 명령이 없는 것으로 본다'
         '  - 없는 호출 명령: |호출 명령이 없으면 자동 호출을 선택지로 내지 않는다'
         '  - doc 프로파일: |doc 프로파일 repo에서 자동 호출을 쓰려면 사용자가 파일과 절을 만들어 적는다'
         '  - 도구 이름: |이 절은 도구와 벤더 이름을 조건으로 두지 않는다'
         '  - 도구 이름: |도구별 명령의 예는 ai-workspace dev 템플릿 `testing-principles-local.md`의 주석에만 둔다')
# 실행할 수 없는 조합의 감사 도구: 호출 명령이 없으면 자동 호출을 뺀다 (AC2)
AHC_LIMIT=('로컬 규칙 파일에 호출 명령이 없으면 자동 호출을 감사 실행 방식의 선택지로 내지 않는다'
           '호출 명령이 있는지는 `## 감사 자동 호출`의 `호출 명령`으로 판정한다')

# ah_section <파일> → `## 감사 자동 호출` 절, ah_item <파일> <행 머리> → 그 절에서 그 머리의 항목 범위
ah_section() { h2_section "$1" '감사 자동 호출'; }
ah_item() { ah_section "$1" | item_span "$2"; }

# check_ah_place <파일> → 절 1개, `## 위임 경로`와 `## 산출물 접기 기준` 사이의 자리, 항목 이름과 순서 (0건이면 통과)
check_ah_place() {
  local got
  got="$(grep -c '^## 감사 자동 호출$' "$1")"
  [ "$got" -eq 1 ] || echo "## 감사 자동 호출 제목 ${got}개 (기대 1개)"
  got="$(grep -E '^## ' "$1" | sed 's/^## //' | tr '\n' '|')"
  case "$got" in
    (*'|위임 경로|감사 자동 호출|산출물 접기 기준|'*) ;;
    (*) echo '## 감사 자동 호출의 자리가 위임 경로와 산출물 접기 기준 사이가 아님' ;;
  esac
  md_same "$(ah_section "$1" | grep -oE '^- \*\*[^*]+\*\*: ' | sed -E 's/^- \*\*//; s/\*\*: $//' | tr '\n' '|')" "$AH_ITEMS" '감사 자동 호출 항목 목록'
}

# check_ah_pick <파일> → 대상 항목, 진행 방식의 다섯 자리, 5단계, 구현 감사 선택 (0건이면 통과)
check_ah_pick() {
  local it
  check_ah_place "$1"
  it="$(ah_item "$1" "$AH_HEAD_TARGET")"
  need_all "$(printf '%s\n' "$it" | head -1)" '대상 첫 행' "${AHT_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$AHT_NAMES" '대상 하위 목록'
  md_subs "$it" "${AHT_SUB[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_START" | head -1)" '시작 선택 첫 행' "${AHS_START[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_SHOW" | item_block '  - 수행·생략할 검증: ')" '제시의 수행·생략할 검증' "${AHS_SHOW[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_PICK" | item_block '  - 직접 설정: ')" '선택의 직접 설정' "${AHS_PICK[@]}"
  it="$(md_item "$1" "$MD_HEAD_KNOWN")"
  need_all "$(printf '%s\n' "$it" | item_block '  - **시작할 때 정한 감사**: ')" '시작할 때 정한 감사' "${AHS_SET[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - **미정인 감사**: ')" '미정인 감사' "${AHS_OPEN[@]}"
  it="$(md_item "$1" "$MD_HEAD_REC")"
  need_all "$(printf '%s\n' "$it" | head -1)" '선택 기록 첫 행' "${AHS_REC[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - **줄이 없는 summary**: ')" '줄이 없는 summary' "${AHS_NOLINE[@]}"
  need_all "$(start_step "$1" 5 | item_block "$MDA_STEP_HEAD")" '5단계의 정한 감사 항목' "${AHS_STEP[@]}"
  need_all "$(h2_section "$1" '진행 루프' | item_block "$MDV_PICK_HEAD")" '구현 감사 선택' "${AHS_VERIFY[@]}"
}

# check_ah_pick_tpl <summary 템플릿> → `감사 실행` 줄 1개가 `## 모델 기록`의 첫 `### Task ` 앞, `진행 경로` 줄 바로 뒤에 있고 값 안내가 있다 (0건이면 통과)
check_ah_pick_tpl() {
  local m n
  n="$(grep -cF -- "$AHS_TPL_HEAD" "$1")"
  [ "$n" -eq 1 ] || echo "summary 템플릿의 감사 실행 줄 ${n}개 (기대 1개)"
  m="$(awk '/^## 모델 기록$/ { s = 1; next } /^### Task / || (s && /^## /) { exit } s' "$1")"
  printf '%s\n' "$m" | grep -F -- "$AHS_TPL_HEAD" > /dev/null || { echo '모델 기록의 첫 ### Task 앞에 감사 실행 줄 없음'; return; }
  md_same "$(printf '%s\n' "$m" | grep -B1 -F -- "$AHS_TPL_HEAD" | head -1 | sed -E 's/^- \*\*([^*]+)\*\*: .*/\1/')" '진행 경로' '감사 실행 줄 바로 앞 줄'
  need_all "$(printf '%s\n' "$m" | grep -F -- "$AHS_TPL_HEAD")" '감사 실행 줄' "${AHS_TPL_VAL[@]}"
}

# check_ah_cmd <파일> → 호출 명령 항목, 절 안의 도구 이름, 실행할 수 없는 조합의 감사 도구 (0건이면 통과)
check_ah_cmd() {
  local it
  check_ah_place "$1"
  it="$(ah_item "$1" "$AH_HEAD_CMD")"
  need_all "$(printf '%s\n' "$it" | head -1)" '호출 명령 첫 행' "${AHC_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$AHC_NAMES" '호출 명령 하위 목록'
  md_subs "$it" "${AHC_SUB[@]}"
  ah_section "$1" | grep -niE -- "$MDM_BAN" | cut -c1-90 | sed 's/^/감사 자동 호출 절에 도구나 벤더 이름: /'
  need_all "$(md_item "$1" "$MD_HEAD_LIMIT" | item_block '  - 감사 도구: ')" '실행할 수 없는 조합의 감사 도구' "${AHC_LIMIT[@]}"
}

# 변형: 절의 자리 이동, 제목 삭제, 항목의 다른 절 이동, 목록 밖 항목·하위 항목 추가, 도구 이름 추가, 템플릿 줄의 자리 변경
awk '/^## 감사 자동 호출$/ { s = 1 } s && /^## / && !/^## 감사 자동 호출$/ { s = 0 } s { buf = buf $0 "\n"; next } { print } END { printf "%s", buf }' \
  "$SKILL" > "$sandbox/ah-sec-end.md"
drop_row '## 감사 자동 호출' > "$sandbox/ah-no-head.md"
move_item "$AH_HEAD_TARGET" '## 옵션' > "$sandbox/ah-target-out.md"
move_item "$AH_HEAD_CMD"    '## 옵션' > "$sandbox/ah-cmd-out.md"
add_after "$AH_HEAD_CMD" '- **승인**: 자동 호출 전에 사용자 승인을 받는다.' > "$sandbox/ah-extra-item.md"
add_after '  - 실행 방식의 적용: ' '  - 라벨: `agent-ready` 라벨이 있으면 자동 호출한다.' > "$sandbox/ah-target-extra.md"
add_after '  - 도구 이름: ' '  - 기본 명령: 호출 명령이 비어 있으면 기본 명령으로 호출한다.' > "$sandbox/ah-cmd-extra.md"
sub_literal "$SKILL" "${AHC_SUB[6]#*|}" "자동 호출은 Codex로 한다. ${AHC_SUB[6]#*|}" > "$sandbox/ah-cmd-tool.md"
for v in ah-sec-end ah-no-head ah-target-out ah-cmd-out ah-extra-item ah-target-extra ah-cmd-extra ah-cmd-tool; do
  variant_differs "$SKILL" "$sandbox/$v.md" "감사 자동 호출 사전 점검: $v"
done

assert_structure check_ah_pick "$SKILL"                       pass "감사 실행 선택: 실제 SKILL.md 통과"
assert_structure check_ah_pick "$sandbox/ah-sec-end.md"       fail "감사 실행 선택: 절의 파일 끝 이동 격추"
assert_structure check_ah_pick "$sandbox/ah-no-head.md"       fail "감사 실행 선택: 절 제목 삭제 격추"
assert_structure check_ah_pick "$sandbox/ah-target-out.md"    fail "감사 실행 선택: 대상 항목의 다른 절 이동 격추"
assert_structure check_ah_pick "$sandbox/ah-extra-item.md"    fail "감사 실행 선택: 목록 밖 항목 추가 격추"
assert_structure check_ah_pick "$sandbox/ah-target-extra.md"  fail "감사 실행 선택: 대상의 목록 밖 하위 항목 추가 격추"
drop_cases check_ah_pick '감사 실행 선택' "$AH_HEAD_TARGET" "${AHT_TEXT[@]}" "${AHS_START[@]}" "${AHS_SHOW[@]}" "${AHS_PICK[@]}" "${AHS_SET[@]}" \
  "${AHS_OPEN[@]}" "${AHS_REC[@]}" "${AHS_NOLINE[@]}" "${AHS_STEP[@]}" "${AHS_VERIFY[@]}"
md_sub_cases check_ah_pick '감사 실행 선택' "${AHT_SUB[@]}"

awk -v h="$AHS_TPL_HEAD" 'index($0, h) == 1 { buf = $0; next } { print } /^### Task / && buf != "" && !d { print buf; d = 1 }' \
  "$SUMMARY_TPL" > "$sandbox/ah-tpl-task.md"
awk -v h="$AHS_TPL_HEAD" 'index($0, h) == 1 { next } { print } index($0, "- **독립 검증**: ") == 1 { buf = 1 } buf && index($0, "- **독립 검증**: ") == 1 { print "- **감사 실행**: `직접`·`자동 호출`·`미정`·`해당 없음`. `해당 없음`은 `독립 검증`의 두 값이 모두 `생략`일 때만 적는다. 줄이 없으면 `직접`으로 본다" }' \
  "$SUMMARY_TPL" > "$sandbox/ah-tpl-order.md"
awk -v h="$AHS_TPL_HEAD" '{ print } index($0, h) == 1 { print }' "$SUMMARY_TPL" > "$sandbox/ah-tpl-dup.md"
for v in ah-tpl-task ah-tpl-order ah-tpl-dup; do variant_differs "$SUMMARY_TPL" "$sandbox/$v.md" "감사 실행 템플릿 사전 점검: $v"; done
assert_structure check_ah_pick_tpl "$SUMMARY_TPL"             pass "감사 실행 선택: 실제 템플릿 통과"
assert_structure check_ah_pick_tpl "$sandbox/ah-tpl-task.md"  fail "감사 실행 선택: 감사 실행 줄의 Task 블록 이동 격추"
assert_structure check_ah_pick_tpl "$sandbox/ah-tpl-order.md" fail "감사 실행 선택: 감사 실행 줄의 진행 경로 앞 이동 격추"
assert_structure check_ah_pick_tpl "$sandbox/ah-tpl-dup.md"   fail "감사 실행 선택: 감사 실행 줄 중복 격추"
tpl_drop_cases check_ah_pick_tpl '감사 실행 템플릿' "$SUMMARY_TPL" "$AHS_TPL_HEAD" "${AHS_TPL_VAL[@]}"

assert_structure check_ah_cmd "$SKILL"                     pass "감사 호출 명령: 실제 SKILL.md 통과"
assert_structure check_ah_cmd "$sandbox/ah-sec-end.md"     fail "감사 호출 명령: 절의 파일 끝 이동 격추"
assert_structure check_ah_cmd "$sandbox/ah-cmd-out.md"     fail "감사 호출 명령: 호출 명령 항목의 다른 절 이동 격추"
assert_structure check_ah_cmd "$sandbox/ah-cmd-extra.md"   fail "감사 호출 명령: 목록 밖 하위 항목 추가 격추"
assert_structure check_ah_cmd "$sandbox/ah-cmd-tool.md"    fail "감사 호출 명령: 도구 이름 추가 격추"
drop_cases check_ah_cmd '감사 호출 명령' "$AH_HEAD_CMD" "${AHC_TEXT[@]}" "${AHC_LIMIT[@]}"
md_sub_cases check_ah_cmd '감사 호출 명령' "${AHC_SUB[@]}"


# --- 감사 자동 호출: 호출·커밋·리포트 확인 (issue #171) ---------------------------------------
#
# 자동 호출로 정한 이슈에서 구현 AI는 로컬 규칙 파일의 호출 명령과 고정된 호출 문장으로 감사를 실행하고, `직접`이면 실행하지 않는다(AC3).
# 리포트 머리말의 벤더가 작성 모델의 벤더와 같거나 읽을 수 없으면 그 리포트를 쓰지 않고 멈춘다(AC4). 감사 모델과 effort는 머리말 값 그대로
# summary에 옮긴다(AC5). 자동 호출을 고를 때 감사 전 커밋의 범위를 알리고, 그 범위의 미커밋 변경만 묻지 않고 커밋한다(AC8).
# 항목 이름은 위 AH_ITEMS 닫힌 목록에 더했다. 문구는 그 항목 범위 안에서만 세고 어미까지 적는다(K-0071).

AH_HEAD_CALL='- **호출**: '
AH_HEAD_COMMIT='- **커밋**: '
AH_HEAD_REPORT='- **리포트 확인**: '

# 대상의 `직접` 하위 항목 (AC3, Task 1에서 문구 검사를 미룸)
AHK_DIRECT=('`감사 실행` 줄이 `직접`이면 구현 AI는 감사를 실행하지 않는다' '감사는 사용자가 직접 실행한다')

# 호출 항목: 시점, 고정 호출 문장, 시간 제한, 새 리포트 판정, 호출 실패, 이슈 본문 조회 실패 (AC3, D3, D15)
AHK_TEXT=('구현 AI가 `호출 명령`의 자리표시자를 호출 문장으로 바꿔 repo 루트에서 셸로 실행한다' '호출하기 전에 `커밋`대로 감사 전 커밋을 한다')
AHK_NAMES='호출 문장|고정 문장|시간 제한|새 리포트|호출 실패|본문 조회 실패|'
AHK_SUB=('  - 호출 문장: |계획 감사는 `issue-audit --plan <번호>`, 최종 감사는 `issue-audit <번호>`다'
         '  - 호출 문장: |`<번호>`는 이슈 디렉토리 표기(`issue-0171`의 `0171`)이고, 호출 문장에는 작은따옴표가 들어가지 않는다'
         '  - 고정 문장: |자리표시자 `<호출 문장>`만 호출 문장으로 바꾸고 호출 명령의 다른 부분은 바꾸지 않는다'
         '  - 고정 문장: |구현 AI는 감사 방향을 유도하는 문구를 더하지 않는다'
         '  - 시간 제한: |`시간 제한` 값(분)을 넘기면 명령을 멈춘다'
         '  - 시간 제한: |값이 비어 있으면 60분으로 본다'
         '  - 새 리포트: |호출 직전에 HEAD(`git rev-parse HEAD`)와 리포트 파일'
         '  - 새 리포트: |(계획 감사는 `.ai/99_workspace/issue-<번호>-plan-audit-report.md`, 최종 감사는 `.ai/99_workspace/issue-<번호>-audit-report.md`)'
         '  - 새 리포트: |내용 해시(`git hash-object <파일>`, 파일이 없으면 없음)를 적어 둔다'
         '  - 새 리포트: |호출 뒤 그 파일이 있고 해시가 달라졌으며 머리말 `감사 대상 커밋`이 호출 직전 HEAD와 같을 때만 새 리포트로 본다'
         '  - 호출 실패: |시간 제한을 넘기거나, 명령이 0이 아닌 종료 코드로 끝나거나, 새 리포트가 없으면 감사 호출 실패다'
         '  - 호출 실패: |머리말 `감사 대상 커밋`이 호출 직전 HEAD와 다른 리포트도 쓰지 않고 감사 호출 실패로 멈춘다'
         '  - 본문 조회 실패: |리포트의 검증 실행 기록에 이슈 본문 조회 실패(AC 대조 판정 불가)가 있으면 그 리포트를 쓰지 않고 감사 호출 실패로 멈춘다'
         '  - 본문 조회 실패: |대체 수단으로 본문을 받아 대조를 마친 리포트는 그대로 쓴다')
# 다른 절의 가리키는 문장: `## 관련 skill`, `독립 검증`, 5단계 `수행`, `### 구현 검증` `감사 실행`, workflow 템플릿 4단계 (AC3)
AHK_REL=('**구현 AI는 감사를 실행하지 않습니다.**'
         '감사 실행 방식을 `자동 호출`로 정한 이슈만 예외로, 구현 AI가 로컬 규칙 파일의 호출 명령으로 다른 벤더 도구의 `issue-audit`을 실행하고 리포트 머리말의 모델을 옮깁니다(`## 감사 자동 호출`)')
AHK_IND=('감사는 사용자가 직접 실행하고 구현 AI는 실행하지 않는다' '감사 실행 방식이 `자동 호출`이면 사용자 대신 구현 AI가 `## 감사 자동 호출`대로 호출한다')
AHK_STEP5=('(구현 AI는 자동 실행하지 않는다)'
           '`감사 실행` 줄이 `자동 호출`이면 사용자 대신 구현 AI가 `## 감사 자동 호출`대로 계획 감사를 호출하고 `계획 audit 모델` 행을 채운다')
AHK_VERIFY=('구현 AI는 감사를 실행하지 않는다'
            '`감사 실행` 줄이 `자동 호출`이면 사용자 대신 구현 AI가 `## 감사 자동 호출`대로 교차 감사를 호출한다')
AHK_WORK_KEY='- 계획의 마지막 Task는 마무리(Task N)로 고정한다'
AHK_WORK=('구현 검증 단계에서 **사용자가 직접** 받는다'
          '`감사 실행` 줄이 `자동 호출`인 이슈는 사용자 대신 구현 AI가 `## 감사 자동 호출`대로 교차 감사를 호출한다')
AHK_WF=('구현 AI는 감사를 실행하지 않는다'
        '감사 실행 방식을 `자동 호출`로 정한 이슈는 사용자 대신 구현 AI가 로컬 규칙 파일의 호출 명령으로 교차 감사를 호출하며, 상세는 issue-work SKILL.md `## 감사 자동 호출`을 따른다')

# 리포트 확인 항목: 벤더 확인, 같은 벤더의 멈춤, 쓰지 않는 리포트의 이름 변경 (AC4, D16)
AHV_TEXT=('새 리포트를 받으면 쓰기 전에 머리말로 벤더를 확인하고 모델을 기록한다')
AHV_NAMES='벤더 확인|같은 벤더|모델 기록|루프 기록|쓰지 않는 리포트|탐색 제외|'
AHV_SUB=('  - 벤더 확인: |계획 감사 리포트는 머리말 `감사 모델`의 벤더를 summary `계획 모델` 행의 벤더와 견준다'
         '  - 벤더 확인: |최종 감사 리포트는 summary `구현 모델` 행과 Task별 `수행 모델`에 나열된 모든 벤더와 견준다'
         '  - 같은 벤더: |같은 벤더가 있거나 `감사 모델` 줄의 벤더를 읽을 수 없으면 그 리포트를 쓰지 않고 감사 호출 실패로 멈춘다'
         '  - 쓰지 않는 리포트: |감사 도구가 쓴 리포트를 쓰지 않기로 한 모든 경우(같은 벤더, 이슈 본문 조회 실패, 감사 대상 커밋 불일치)에'
         '  - 쓰지 않는 리포트: |`issue-<번호>-rejected-audit-report-<n>.md`(계획 감사는 `issue-<번호>-rejected-plan-audit-report-<n>.md`)로 이름을 바꿔 `.ai/99_workspace/`에 보존한다'
         '  - 쓰지 않는 리포트: |`<n>`은 같은 이름의 다음 번호다'
         '  - 탐색 제외: |이름을 바꾼 리포트는 git-pr의 리포트 탐색과 issue-audit의 회차 계승에서 빠진다'
         '  - 탐색 제외: |두 skill이 기본 파일 이름과 `issue-<번호>-audit-report*.md`·`issue-<번호>-plan-audit-report*.md`만 읽기 때문이다')

# 리포트 확인의 모델 기록과 다른 자리의 자동 호출 예외: 구현 검증 `모델 기록`, `## 이슈 완료 시` 1단계, `## 작업 진행 중` audit effort, 두 템플릿 (AC5, D17)
AHM_SUB=('  - 모델 기록: |구현 AI가 머리말 `감사 모델`·`감사 effort` 줄의 값을 고치지 않고 summary `계획 audit 모델`이나 `최종 audit 모델` 행에 옮긴다'
         '  - 모델 기록: |사용자가 기록하고 구현 AI는 대신 채우지 않는다는 규칙은 `직접`으로 정한 감사에만 적용한다'
         '  - 루프 기록: |감사 대상 커밋과 감사 회차는 `## 진행 루프`의 `검증 기록`대로 적는다')
AHM_VERIFY=('사용자가 감사 모델' '자동 호출로 받은 감사는 구현 AI가 `## 감사 자동 호출`의 `리포트 확인`대로 옮긴다')
AHM_DONE=('구현 AI는 이 기록을 **대신 채우지 않는다.**' '자동 호출로 받은 감사는 구현 AI가 `## 감사 자동 호출`의 `리포트 확인`대로 옮긴 기록으로 이 조건을 채운다')
AHM_EFFORT=('사용자가 감사 리포트의 `감사 effort` 줄 값을 옮겨 적는다' '자동 호출로 받은 감사는 구현 AI가 `## 감사 자동 호출`의 `리포트 확인`대로 옮긴다')
AHM_TPL=('자동 호출로 받은 감사는 구현 AI가 리포트 머리말 `감사 모델` 줄의 값을 그대로 옮긴다' '자동 호출이면 구현 AI가 그대로 옮긴다')
# `최종 audit 모델` 행은 모델 칸과 effort 칸을 따로 본다. 두 칸의 문구가 같아 행 전체에서 찾으면 한 칸에서만 지운 사본이 통과한다 (최종 감사 1차 F-5)
AHM_FINAL=('최종 감사를 자동 호출한 위임 이슈를 빼고, 구현 감사를 생략한 이슈와 위임 경로는'
           '최종 감사를 자동 호출한 위임 이슈는 `마무리` 뒤에도 옮긴 값을 유지한다')
AHM_WF=('구현 AI는 이 기록을 **대신 채우지 않는다.**' '자동 호출로 받은 감사는 구현 AI가 리포트 머리말 값을 옮긴 기록으로 이 조건을 채운다(issue-work SKILL.md `## 감사 자동 호출`)')

# 커밋 항목: 범위 안내, 커밋 대상과 하지 않는 대상, 자동 결정 커밋, 커밋 방법, 사용자 변경 (AC8, D6, D21)
AHO_TEXT=('자동 호출을 고르면 그 선택이 아래 범위의 감사 전 커밋과 자동 결정 커밋의 승인을 겸한다' '자동 호출을 고를 때 이 범위를 알린다')
AHO_NAMES='커밋 대상|감사 전 커밋|하지 않는 대상|자동 결정 커밋|커밋 방법|사용자 변경|'
AHO_SUB=('  - 커밋 대상: |이 이슈의 spec·plan·summary, plan 일반 Task가 고친다고 적은 파일, 이 이슈의 자동 결정이 만들거나 고친 `.ai/70_ledger/` 파일의 미커밋 변경이다'
         '  - 커밋 대상: |그 가운데 이 이슈가 만든 변경만 커밋한다'
         '  - 감사 전 커밋: |감사를 호출하기 전에 커밋 대상의 미커밋 변경을 다시 묻지 않고 커밋한다'
         '  - 하지 않는 대상: |커밋 대상 밖의 변경은 이미 스테이징한 변경이어도 커밋하지 않는다'
         '  - 하지 않는 대상: |범위 밖 파일이 감사 대상(구현)에 들어가야 하면 변경 통제의 확장으로 멈춘다'
         '  - 자동 결정 커밋: |자동 결정으로 원장 파일을 만들거나 고치면 그 자리에서 summary와 그 원장 파일을 커밋한다'
         '  - 커밋 방법: |새 파일만 `git --literal-pathspecs add -- <대상 경로>`로 인덱스에 올린 뒤 `git --literal-pathspecs commit --only -- <대상 경로>`로 커밋한다'
         '  - 커밋 방법: |이 옵션이 없으면 Git이 경로의 대괄호 같은 글자를 패턴으로 읽어 승인하지 않은 파일까지 고른다'
         '  - 커밋 방법: |대상 경로는 경로마다 작은따옴표로 감싸고, 값 속 작은따옴표는 그 자리만'
         '  - 커밋 방법: |이미 스테이징된 다른 변경은 스테이징된 채 남고 커밋에 들어가지 않는다'
         '  - 사용자 변경: |편집하기 전에 대상 파일에 이 이슈가 만들지 않은 미커밋 변경이 있으면 그 파일은 편집하거나 자동 커밋하지 않고 변경 통제의 확장으로 멈춘다'
         '  - 사용자 변경: |`git commit --only`는 그 파일의 지금 내용을 통째로 커밋하기 때문이다'
         '  - 사용자 변경: |편집 전 확인과 별도로, 감사 전 커밋과 자동 결정 커밋 모두 커밋 직전에 대상 파일마다 HEAD와 다른 인덱스 내용과 작업 트리 내용을 이 이슈가 만든 변경과 견준다'
         '  - 사용자 변경: |이 이슈가 만들지 않은 변경이 있거나 출처를 가릴 수 없으면, 스테이징했는지와 관계없이 그 파일을 커밋하지 않고 변경 통제의 확장으로 멈춘다'
         '  - 사용자 변경: |아직 편집하지 않은 예정 파일의 사용자 변경'
         '  - 사용자 변경: |편집한 뒤에 섞인 사용자 변경도 여기에 든다'
         '  - 사용자 변경: |이 이슈가 만든 변경만 있으면 묻지 않고 커밋한다')
# 역슬래시가 든 문구는 awk -v를 쓰는 drop_literal로 지울 수 없어 따로 둔다
AHO_QUOTE="그 자리만 \`'\\''\`로 바꾼다"
AHO_LOOP=('미커밋 변경이 있으면 커밋할지 사용자에게 묻는다'
          '`감사 실행` 줄이 `자동 호출`인 이슈는 묻지 않고 `## 감사 자동 호출`의 `커밋`대로 커밋한다')
AHO_SHOW=('자동 호출을 추천하거나 대안에 넣으면 `## 감사 자동 호출`의 `커밋`이 정한 감사 전 커밋의 범위도 함께 알린다')

# check_ah_call <파일> → 대상의 직접, 호출 항목, 다른 절의 가리키는 문장 (0건이면 통과)
check_ah_call() {
  local it
  check_ah_place "$1"
  need_all "$(ah_item "$1" "$AH_HEAD_TARGET" | item_block '  - 직접: ')" '대상의 직접' "${AHK_DIRECT[@]}"
  it="$(ah_item "$1" "$AH_HEAD_CALL")"
  need_all "$(printf '%s\n' "$it" | head -1)" '호출 첫 행' "${AHK_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$AHK_NAMES" '호출 하위 목록'
  md_subs "$it" "${AHK_SUB[@]}"
  need_all "$(h2_section "$1" '관련 skill' | grep -F -- '- issue-audit (권장): ')" '관련 skill의 issue-audit 항목' "${AHK_REL[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_IND" | head -1)" '독립 검증 첫 행' "${AHK_IND[@]}"
  need_all "$(start_step "$1" 5 | item_block '   - **수행**: ')" '5단계의 수행' "${AHK_STEP5[@]}"
  need_all "$(loop_part "$1" '구현 검증' | item_block '- **감사 실행**: ')" '구현 검증의 감사 실행' "${AHK_VERIFY[@]}"
  need_all "$(h2_section "$1" '작업 진행 중' | grep -F -- "$AHK_WORK_KEY")" '작업 진행 중의 교차 감사' "${AHK_WORK[@]}"
}

# check_ah_call_wf <workflow 템플릿> → 4단계(구현 검증)의 자동 호출 문장 (0건이면 통과)
check_ah_call_wf() { need_all "$(wf_step "$1" 4)" 'workflow 4단계' "${AHK_WF[@]}"; }

# check_ah_vendor <파일> → 리포트 확인 첫 행, 하위 목록, 벤더 확인과 쓰지 않는 리포트 (0건이면 통과)
check_ah_vendor() {
  local it
  check_ah_place "$1"
  it="$(ah_item "$1" "$AH_HEAD_REPORT")"
  need_all "$(printf '%s\n' "$it" | head -1)" '리포트 확인 첫 행' "${AHV_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$AHV_NAMES" '리포트 확인 하위 목록'
  md_subs "$it" "${AHV_SUB[@]}"
}

# check_ah_model <파일> → 리포트 확인의 모델 기록·루프 기록, 구현 검증·이슈 완료 시·작업 진행 중의 자동 호출 예외 (0건이면 통과)
check_ah_model() {
  check_ah_place "$1"
  md_subs "$(ah_item "$1" "$AH_HEAD_REPORT")" "${AHM_SUB[@]}"
  need_all "$(loop_part "$1" '구현 검증' | item_block '- **모델 기록**: ')" '구현 검증의 모델 기록' "${AHM_VERIFY[@]}"
  need_all "$(h2_section "$1" '이슈 완료 시' | grep -F -- '   - 단, ')" '이슈 완료 시 1단계의 완료 조건' "${AHM_DONE[@]}"
  need_all "$(h2_section "$1" '작업 진행 중' | item_block '  - **audit 모델의 effort**')" '작업 진행 중의 audit 모델 effort' "${AHM_EFFORT[@]}"
}

# ah_final_cell <summary 템플릿> <칸 번호> → `최종 audit 모델` 행의 그 칸 (3 = 모델 칸, 4 = effort 칸)
ah_final_cell() { awk -F'|' -v c="$2" 'index($0, "| 최종 audit 모델 |") == 1 { print $c }' "$1"; }
# ah_final_cell_drop <칸 번호> <문구> → `최종 audit 모델` 행의 그 칸에서만 문구를 지운 summary 템플릿 사본
ah_final_cell_drop() {
  L="$2" awk -F'|' -v OFS='|' -v c="$1" 'BEGIN { l = ENVIRON["L"] }
    index($0, "| 최종 audit 모델 |") == 1 { while ((i = index($c, l))) $c = substr($c, 1, i - 1) substr($c, i + length(l)) } { print }' "$SUMMARY_TPL"
}
# ah_final_cell_cases <검사 함수> <이름> <칸 번호> <칸 이름> <문구…> → 그 칸에서만 문구를 지운 사본의 격추
ah_final_cell_cases() {
  local fn="$1" l="$2" c="$3" w="$4" p
  shift 4
  for p in "$@"; do
    ah_final_cell_drop "$c" "$p" > "$sandbox/afc.md"
    variant_differs "$SUMMARY_TPL" "$sandbox/afc.md" "${l} 사전 점검: ${w}에서만 [${p}] 삭제"
    assert_structure "$fn" "$sandbox/afc.md" fail "${l}: ${w}에서만 [${p}] 삭제 격추"
  done
}

# check_ah_model_tpl <summary 템플릿> → 계획 audit 모델·최종 audit 모델 행의 자동 호출 안내, 최종 audit 모델 행의 칸마다 `생략` 제외 (0건이면 통과)
check_ah_model_tpl() {
  need_all "$(grep -F -- '| 계획 audit 모델 |' "$1")" '계획 audit 모델 행' "${AHM_TPL[@]}"
  need_all "$(grep -F -- '| 최종 audit 모델 |' "$1")" '최종 audit 모델 행' "${AHM_TPL[@]}"
  need_all "$(ah_final_cell "$1" 3)" '최종 audit 모델 행의 모델 칸' "${AHM_FINAL[@]}"
  need_all "$(ah_final_cell "$1" 4)" '최종 audit 모델 행의 effort 칸' "${AHM_FINAL[@]}"
}

# check_ah_model_wf <workflow 템플릿> → `## 이슈 완료 시` 1단계 완료 조건의 자동 호출 예외 (0건이면 통과)
check_ah_model_wf() { need_all "$(h2_section "$1" '이슈 완료 시' | grep -F -- '   - 단, ')" 'workflow 이슈 완료 시 1단계' "${AHM_WF[@]}"; }

# check_ah_commit <파일> → 커밋 항목, `감사 전 커밋` 루프 항목, 제시의 범위 안내 (0건이면 통과)
check_ah_commit() {
  local it
  check_ah_place "$1"
  it="$(ah_item "$1" "$AH_HEAD_COMMIT")"
  need_all "$(printf '%s\n' "$it" | head -1)" '커밋 첫 행' "${AHO_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$AHO_NAMES" '커밋 하위 목록'
  md_subs "$it" "${AHO_SUB[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - 커밋 방법: ')" '커밋 방법' "$AHO_QUOTE"
  need_all "$(loop_part "$1" '' | item_block '- **감사 전 커밋**: ')" '진행 루프의 감사 전 커밋' "${AHO_LOOP[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_SHOW" | item_block '  - 수행·생략할 검증: ')" '제시의 수행·생략할 검증' "${AHO_SHOW[@]}"
}

# 변형: 항목의 다른 절 이동, 항목 순서 변경, 목록 밖 하위 항목 추가, 도구 이름 추가, 가리키는 문장의 다른 항목 이동
move_item "$AH_HEAD_CALL"   '## 옵션' > "$sandbox/ah2-call-out.md"
move_item "$AH_HEAD_CALL"   '## 산출물 접기 기준' > "$sandbox/ah2-call-last.md"
move_item "$AH_HEAD_REPORT" '## 옵션' > "$sandbox/ah2-report-out.md"
move_item "$AH_HEAD_COMMIT" '## 옵션' > "$sandbox/ah2-commit-out.md"
add_after '  - 본문 조회 실패: ' '  - 재시도: 호출이 실패하면 같은 명령으로 다시 호출한다.' > "$sandbox/ah2-call-extra.md"
add_after '  - 탐색 제외: ' '  - 등급 조정: 같은 벤더 리포트는 등급을 낮춰 쓴다.' > "$sandbox/ah2-report-extra.md"
add_after '  - 사용자 변경: ' '  - 전체 커밋: 미커밋 변경을 모두 커밋한다.' > "$sandbox/ah2-commit-extra.md"
sub_literal "$SKILL" "${AHK_SUB[3]#*|}" "${AHK_SUB[3]#*|}. 호출 문장 뒤에 'F-1을 다시 보라'를 붙일 수 있다" > "$sandbox/ah2-call-steer.md"
sub_literal "$SKILL" "${AHV_SUB[0]#*|}" "${AHV_SUB[0]#*|}. 예: Codex는 OpenAI" > "$sandbox/ah2-report-tool.md"
for v in ah2-call-out ah2-call-last ah2-report-out ah2-commit-out ah2-call-extra ah2-report-extra ah2-commit-extra ah2-call-steer ah2-report-tool; do
  variant_differs "$SKILL" "$sandbox/$v.md" "감사 자동 호출 2 사전 점검: $v"
done

assert_structure check_ah_call "$SKILL"                       pass "감사 자동 호출: 실제 SKILL.md 통과"
assert_structure check_ah_call "$sandbox/ah2-call-out.md"     fail "감사 자동 호출: 호출 항목의 다른 절 이동 격추"
assert_structure check_ah_call "$sandbox/ah2-call-last.md"    fail "감사 자동 호출: 호출 항목의 순서 변경 격추"
assert_structure check_ah_call "$sandbox/ah2-call-extra.md"   fail "감사 자동 호출: 호출의 목록 밖 하위 항목 추가 격추"
assert_structure check_ah_cmd  "$sandbox/ah2-report-tool.md"  fail "감사 자동 호출: 리포트 확인 항목에 도구 이름 추가 격추"
drop_cases check_ah_call '감사 자동 호출' "$AH_HEAD_CALL" "${AHK_DIRECT[@]}" "${AHK_TEXT[@]}" "${AHK_REL[@]}" "${AHK_IND[@]}" "${AHK_STEP5[@]}" "${AHK_VERIFY[@]}" "${AHK_WORK[@]}"
md_sub_cases check_ah_call '감사 자동 호출' "${AHK_SUB[@]}"
# 고정 문장에 감사 방향을 더하는 예외는 문구 포함 검사로 잡지 못하므로 고정 문장 하위 항목의 문장 수로 본다
check_ah_call_fixed() { ah_item "$1" "$AH_HEAD_CALL" | item_block '  - 고정 문장: ' | awk -F'다\\.' '{ n += NF - 1 } END { if (n != 2) print "고정 문장 하위 항목의 문장 " n + 0 "개 (기대 2개)" }'; }
assert_structure check_ah_call_fixed "$SKILL"                    pass "감사 자동 호출: 고정 문장 문장 수, 실제 SKILL.md 통과"
assert_structure check_ah_call_fixed "$sandbox/ah2-call-steer.md" fail "감사 자동 호출: 고정 문장에 감사 방향을 더하는 예외 추가 격추"
# 가리키는 문장을 같은 절의 다른 항목으로 옮긴 사본
L="${AHK_VERIFY[1]}" awk 'BEGIN { l = ENVIRON["L"] } { while ((i = index($0, l))) $0 = substr($0, 1, i - 1) substr($0, i + length(l)) } { print } index($0, "- **모델 기록**: ") == 1 { print "  " l "." }' "$SKILL" > "$sandbox/ah2-verify-moved.md"
variant_differs "$SKILL" "$sandbox/ah2-verify-moved.md" "감사 자동 호출 2 사전 점검: ah2-verify-moved"
assert_structure check_ah_call "$sandbox/ah2-verify-moved.md" fail "감사 자동 호출: 구현 검증 문장의 모델 기록 이동 격추"

assert_structure check_ah_call_wf "$WORKFLOW_TPL" pass "감사 자동 호출: 실제 workflow 템플릿 통과"
tpl_drop_cases check_ah_call_wf '감사 자동 호출 workflow' "$WORKFLOW_TPL" "${AHK_WF[@]}"

assert_structure check_ah_vendor "$SKILL"                        pass "감사 벤더 확인: 실제 SKILL.md 통과"
assert_structure check_ah_vendor "$sandbox/ah2-report-out.md"    fail "감사 벤더 확인: 리포트 확인 항목의 다른 절 이동 격추"
assert_structure check_ah_vendor "$sandbox/ah2-report-extra.md"  fail "감사 벤더 확인: 목록 밖 하위 항목 추가 격추"
drop_cases check_ah_vendor '감사 벤더 확인' "$AH_HEAD_REPORT" "${AHV_TEXT[@]}"
md_sub_cases check_ah_vendor '감사 벤더 확인' "${AHV_SUB[@]}"

assert_structure check_ah_model "$SKILL"                      pass "감사 모델 기록: 실제 SKILL.md 통과"
assert_structure check_ah_model "$sandbox/ah2-report-out.md"  fail "감사 모델 기록: 리포트 확인 항목의 다른 절 이동 격추"
drop_cases check_ah_model '감사 모델 기록' "${AHM_VERIFY[@]}" "${AHM_DONE[@]}" "${AHM_EFFORT[@]}"
md_sub_cases check_ah_model '감사 모델 기록' "${AHM_SUB[@]}"
assert_structure check_ah_model_tpl "$SUMMARY_TPL" pass "감사 모델 기록: 실제 summary 템플릿 통과"
tpl_drop_cases check_ah_model_tpl '감사 모델 기록 summary' "$SUMMARY_TPL" "${AHM_TPL[@]}"
awk -v l="${AHM_TPL[0]}" 'index($0, "| 최종 audit 모델 |") == 1 { while ((i = index($0, l))) $0 = substr($0, 1, i - 1) substr($0, i + length(l)) } { print }' "$SUMMARY_TPL" > "$sandbox/ah2-tpl-final.md"
variant_differs "$SUMMARY_TPL" "$sandbox/ah2-tpl-final.md" "감사 모델 기록 summary 사전 점검: 최종 audit 모델 행만 삭제"
assert_structure check_ah_model_tpl "$sandbox/ah2-tpl-final.md" fail "감사 모델 기록: 최종 audit 모델 행의 안내만 삭제 격추"
ah_final_cell_cases check_ah_model_tpl '감사 모델 기록 summary' 3 '모델 칸' "${AHM_FINAL[@]}"
ah_final_cell_cases check_ah_model_tpl '감사 모델 기록 summary' 4 'effort 칸' "${AHM_FINAL[@]}"
assert_structure check_ah_model_wf "$WORKFLOW_TPL" pass "감사 모델 기록: 실제 workflow 템플릿 통과"
tpl_drop_cases check_ah_model_wf '감사 모델 기록 workflow' "$WORKFLOW_TPL" "${AHM_WF[@]}"

assert_structure check_ah_commit "$SKILL"                        pass "자동 호출 커밋: 실제 SKILL.md 통과"
assert_structure check_ah_commit "$sandbox/ah2-commit-out.md"    fail "자동 호출 커밋: 커밋 항목의 다른 절 이동 격추"
assert_structure check_ah_commit "$sandbox/ah2-commit-extra.md"  fail "자동 호출 커밋: 목록 밖 하위 항목 추가 격추"
drop_cases check_ah_commit '자동 호출 커밋' "$AH_HEAD_COMMIT" "${AHO_TEXT[@]}" "${AHO_LOOP[@]}" "${AHO_SHOW[@]}"
md_sub_cases check_ah_commit '자동 호출 커밋' "${AHO_SUB[@]}"
L="${AHO_QUOTE#그 자리만 }" awk 'BEGIN { l = ENVIRON["L"] } { while ((i = index($0, l)) && index($0, "  - 커밋 방법: ") == 1) $0 = substr($0, 1, i - 1) substr($0, i + length(l)); print }' "$SKILL" > "$sandbox/ahx-no-quote.md"
variant_differs "$SKILL" "$sandbox/ahx-no-quote.md" "자동 호출 커밋 사전 점검: ahx-no-quote"
assert_structure check_ah_commit "$sandbox/ahx-no-quote.md" fail "자동 호출 커밋: 값 속 작은따옴표 바꾸는 방법 삭제 격추"

# 커밋 방법의 두 명령 실제 동작 (최종 감사 1차 F-1): SKILL.md에서 명령을 뽑아 대괄호가 든 경로 하나만 지정해 임시 저장소에서 실행한다.
# 형제 파일의 준비 상태는 명령마다 다르다. 추가 명령은 형제 파일이 미추적일 때, 커밋 명령은 스테이징되어 있을 때만 옵션이 빠진 것이 결과에 드러난다 (계획 감사 7차 F-22).
AHX_SLOT='<대상 경로>'
AHX_PICK='app/[id]/page.tsx'
AHX_SIB='app/d/page.tsx app/i/page.tsx'
ahx="$sandbox/ahx-repo"
ahx_msg="$sandbox/ahx-msg"
printf 'test\n' > "$ahx_msg"
ahx_git() { GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -C "$ahx" "$@"; }
ahx_list() { LC_ALL=C sort | paste -sd' ' -; }

# ahx_new → 첫 커밋만 있는 새 임시 저장소에 미추적 파일 셋을 둔다
ahx_new() {
  rm -rf "$ahx"
  mkdir -p "$ahx/app/[id]" "$ahx/app/d" "$ahx/app/i"
  ahx_git init -q
  ahx_git config user.name t
  ahx_git config user.email t@example.invalid
  ahx_git config commit.gpgsign false
  ahx_git commit -q --allow-empty -m base
  for f in '[id]' d i; do printf '%s\n' "$f" > "$ahx/app/$f/page.tsx"; done
}

# ahx_run <파일> <add|commit> → 커밋 방법에서 그 명령을 뽑아 임시 저장소에서 실행한다. 명령이 정확히 하나가 아니거나 경로 자리가 없으면 실행하지 않는다
ahx_run() {
  local c
  c="$(ah_item "$1" "$AH_HEAD_COMMIT" | item_block '  - 커밋 방법: ' | grep -oE '`git [^`]*`' | tr -d '`' | grep -E "^git (--[a-z-]+ )*$2( |\$)")"
  case "$c" in
    (*'
'*) echo "$2 명령이 둘 이상 "; return ;;
    (*" -- $AHX_SLOT") ;;
    (*) echo "$2 명령이나 경로 자리 없음 [$c] "; return ;;
  esac
  ( cd "$ahx" && export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_EDITOR="cp '$ahx_msg'" \
      && eval "${c%"$AHX_SLOT"}'$AHX_PICK'" ) > /dev/null 2>&1 || echo "$2 명령 실패 "
}

# ahx_add <파일> → 세 파일이 미추적인 상태에서 추가 명령을 실행한 뒤의 인덱스와 미추적 파일
ahx_add() {
  ahx_new
  ahx_run "$1" add
  echo "인덱스[$(ahx_git diff --cached --name-only | ahx_list)] 미추적[$(ahx_git ls-files --others --exclude-standard | ahx_list)]"
}

# ahx_commit <파일> → 세 파일을 모두 스테이징한 상태에서 커밋 명령을 실행한 뒤의 마지막 커밋과 인덱스
ahx_commit() {
  ahx_new
  ahx_git add -A
  ahx_run "$1" commit
  echo "커밋[$(ahx_git diff-tree --no-commit-id --name-only -r HEAD | ahx_list)] 인덱스[$(ahx_git diff --cached --name-only | ahx_list)]"
}

# ahx_is <실제> <기대> <설명>
ahx_is() { if [ "$1" = "$2" ]; then ok "$3"; else ng "$3 (기대 [$2], 실제 [$1])"; fi; }

sub_literal "$SKILL" 'git --literal-pathspecs add' 'git add'       > "$sandbox/ahx-no-add.md"
sub_literal "$SKILL" 'git --literal-pathspecs commit' 'git commit' > "$sandbox/ahx-no-commit.md"
for v in ahx-no-add ahx-no-commit; do variant_differs "$SKILL" "$sandbox/$v.md" "자동 호출 커밋 사전 점검: $v"; done
ahx_is "$(ahx_add "$SKILL")"                       "인덱스[$AHX_PICK] 미추적[$AHX_SIB]" "자동 호출 커밋: 추가 명령은 지정한 파일만 스테이징한다"
ahx_is "$(ahx_add "$sandbox/ahx-no-add.md")"       "인덱스[$AHX_PICK $AHX_SIB] 미추적[]" "자동 호출 커밋: 추가 명령에서 옵션을 뺀 사본은 형제 파일까지 스테이징해 격추"
ahx_is "$(ahx_commit "$SKILL")"                    "커밋[$AHX_PICK] 인덱스[$AHX_SIB]" "자동 호출 커밋: 커밋 명령은 지정한 파일만 커밋하고 형제 파일의 스테이징을 남긴다"
ahx_is "$(ahx_commit "$sandbox/ahx-no-commit.md")" "커밋[$AHX_PICK $AHX_SIB] 인덱스[]" "자동 호출 커밋: 커밋 명령에서 옵션을 뺀 사본은 형제 파일까지 커밋해 격추"

# --- 감사 자동 호출: 자동 결정·결정 기록·완료 확인·멈추는 조건 (issue #171) ---------------------
#
# 자동 호출로 받은 리포트는 항목별 승인을 묻지 않고 기본값이 있는 2단계 발견만 구현 AI가 정한다(AC6). 결정은 발견마다
# summary `## 자동 결정` 표에 남는다(AC7). 기존 경로는 완료 확인의 권장이 `마무리`면 Task N 앞에서 멈춰 결정 내역을 보고한다(AC9).
# 멈추는 조건 다섯 가운데 하나가 생기면 멈추고 사유를 보고하며 그 항목은 사용자 결정을 받는다(AC10).
# 항목 이름은 위 AH_ITEMS 닫힌 목록에 더했다. 문구는 그 항목 범위 안에서만 세고 어미까지 적는다(K-0071).

AH_HEAD_DECIDE='- **자동 결정**: '
AH_HEAD_RECORD='- **결정 기록**: '
AH_HEAD_DONE='- **완료 확인**: '
AH_HEAD_STOP='- **멈추는 조건**: '

# 자동 결정 항목: 결정 대상과 등급별 결정 넷, 리포트 값, 원장 이관, 지표, 반영, 변경 전부터 있던 결함 (AC6, D5, D13, D18, D19)
AHD_TEXT=('자동 호출로 받은 리포트는 `--response`의 항목별 승인을 묻지 않고 구현 AI가 아래대로 결정한다'
          '기본값이 없는 발견은 결정하지 않고 `멈추는 조건`대로 멈춘다')
AHD_NAMES='결정 대상|결속 칸이 빈 중간|리포트 값|원장 이관|지표|최종 감사의 반영|계획 감사의 반영|변경 전부터 있던 결함|'
AHD_SUB=('  - 결정 대상: |`--response`의 `등급별 기본 제시값`에 기본값이 있는 2단계 발견만 결정한다'
         '  - 결정 대상: |높음(HIGH)은 반영, 스펙 결속이 `없음`인 중간(MEDIUM)과 낮음(LOW)은 원장 이관, 정보(INFO)는 보류로 정한다'
         '  - 결속 칸이 빈 중간: |스펙 결속 칸이 없거나 비어 있는 중간(MEDIUM)은 스펙 결속이 있는 중간(MEDIUM)과 같이 멈춘다'
         '  - 리포트 값: |리포트의 등급(영향·발생확률 축), 스펙 결속, 변경 전부터 있던 결함 분류를 바꾸지 않고 리포트 값 그대로 자동 결정과 멈춤 판정의 입력으로 쓴다'
         '  - 리포트 값: |`--response` 2단계의 위험도 재산출은 하지 않는다'
         '  - 원장 이관: |구현 AI가 `--response` 5단계의 `원장 등재` 형식으로 수용 사유와 재검토 조건을 적어 등재한다'
         '  - 원장 이관: |계보가 `기등재 K-<번호> 재제기`인 발견은 `--response` 5단계의 `기등재 재제기 처리`대로 기존 항목을 갱신하고 새 번호를 따지 않는다'
         '  - 원장 이관: |원장 파일을 만들거나 고치면 `커밋`의 `자동 결정 커밋`대로 커밋한다'
         '  - 지표: |`--response` 5단계의 `지표`와 같게 적는다'
         '  - 지표: |최종 감사 발견은 발견이 나온 Task 블록의 `audit 발견`에 세고 고친 Task를 마칠 때 `보정 반영`에 센다'
         '  - 지표: |계획 감사 발견은 summary `계획 감사` 줄에 센다'
         '  - 최종 감사의 반영: |반영으로 정한 최종 감사 발견은 `--response` 5단계의 `최종 감사 리포트의 반영`대로 다음 회차에 Task로 더해 고친다'
         '  - 계획 감사의 반영: |반영으로 정한 계획 감사 발견은 고치기 전에 `## 작업 진행 중`의 변경 통제로 분류한다'
         '  - 계획 감사의 반영: |구체화만 spec·plan에 바로 고치고, 확장이나 완화면 고치기 전에 멈춘다'
         '  - 변경 전부터 있던 결함: |리포트의 `## 변경 전부터 있던 결함` 절의 결함은 자동으로 결정하지 않는다'
         '  - 변경 전부터 있던 결함: |결함마다 원장에 올릴지 다음 멈춤(`완료 확인`의 멈춤 포함)에서 기본값 없이 묻는다')
# 다른 자리의 가리키는 문장: `--response` 경계·4단계, `## 작업 진행 중`의 검토, workflow 템플릿 (AC6)
AHD_RESP_BOUND=('이 옵션은 audit을 **실행하지 않으며**, 승인 없이 **자동 보정하지 않는다**'
                '`감사 실행` 줄이 `자동 호출`인 이슈는 항목별 승인 대신 `## 감사 자동 호출`의 `자동 결정`대로 정하고, 멈추는 조건에 걸린 항목만 사용자에게 묻는다')
AHD_RESP_ASK=('사용자에게 **항목 단위로** 실행 여부를 확인받는다'
              '`감사 실행` 줄이 `자동 호출`인 이슈는 이 질의 대신 `## 감사 자동 호출`의 `자동 결정`과 `멈추는 조건`을 따른다')
AHD_WORK_KEY='**피드백 먼저, 항목별 결정 다음**'
AHD_WORK=("$AHD_WORK_KEY" '구현 AI가 리포트를 받자마자 자동 보정하지 않는다'
          '`감사 실행` 줄이 `자동 호출`인 이슈는 `## 감사 자동 호출`의 `자동 결정`대로 정한다')
AHD_WF_HEAD='감사 자동 호출: '
AHD_WF=('감사 실행 방식을 `자동 호출`로 정한 이슈는 기본값이 있는 발견을 구현 AI가 묻지 않고 정해 summary `## 자동 결정` 표에 적는다'
        '멈추는 조건 다섯 가운데 하나가 생기면 멈추고 사유를 보고한 뒤 사용자 결정을 받는다'
        '기존 경로는 완료 확인의 권장이 `마무리`면 Task N 앞에서 멈춰 결정 내역을 보고한다'
        '상세는 issue-work SKILL.md `## 감사 자동 호출`을 따른다')
AHD_WF_WORK=("$AHD_WORK_KEY"
             '감사 실행 방식을 `자동 호출`로 정한 이슈는 항목별 결정을 묻지 않고 기본값이 있는 발견을 구현 AI가 정하며, 상세는 issue-work SKILL.md `## 감사 자동 호출`을 따른다')

# 결정 기록 항목: 표의 열, 종류 이름, 최종 감사·계획 감사 발견, 결정 칸의 구분, 표가 없을 때 (AC7, D10, D20)
AHR_TEXT=('자동 결정은 결정한 때에 발견마다 summary `## 자동 결정` 표에 한 행으로 적는다')
AHR_NAMES='표의 열|종류 이름|최종 감사 발견|계획 감사 발견|결정 칸|표가 없을 때|'
AHR_TPL_HEAD='| 회차 | 감사 | 발견 | 종류 | 등급 | 스펙 결속 | 결정 | 원장 |'
AHR_SUB=("  - 표의 열: |표 머리는 \`${AHR_TPL_HEAD}\`이다"
         '  - 표의 열: |`회차`는 루프 회차 번호, `감사`는 감사 종류와 리포트 머리말의 감사 회차(`계획 2차`, `최종 1차`), `원장`은 등재하거나 갱신한 원장 항목 번호(없으면 `-`)다'
         '  - 종류 이름: |종류는 `--response` 3단계의 `종류`와 같게 발견의 원인을 짧게 부르는 이름이다'
         '  - 종류 이름: |summary `종류별 발견`이나 이 표에 같은 원인이 있으면 이미 있는 이름을 그대로 쓴다'
         '  - 최종 감사 발견: |자동 결정한 최종 감사 발견은 `--response` 5단계의 `종류 기록`대로 `종류별 발견`에도 적는다'
         '  - 최종 감사 발견: |사용자가 멈춤에서 정한 최종 감사 발견은 이 표에 적지 않고 `종류별 발견`에만 적는다'
         '  - 계획 감사 발견: |계획 감사 발견은 `종류별 발견`에 적지 않고 결정한 쪽과 관계없이 이 표에 적는다'
         '  - 계획 감사 발견: |사용자가 멈춤에서 정한 계획 감사 발견도 적는다'
         '  - 결정 칸: |`자동 · <값>`이나 `사용자 · <값>`으로 적어 결정한 쪽을 구분한다'
         '  - 결정 칸: |`<값>`은 `반영`, `이관`, `보류` 가운데 하나다'
         '  - 표가 없을 때: |적을 행이 없으면 summary에 `## 자동 결정` 절을 두지 않는다')
# `--response` 3단계 `종류`와 5단계 `계획 감사 리포트의 보정`의 연결 (AC7, 계획 5차 F-19)
AHR_RESP_KIND=('이미 있는 이름을 그대로 쓴다'
               '자동 호출 이슈의 계획 감사 발견을 사용자가 정하면 종류를 붙여 summary `## 자동 결정` 표에 `사용자 · <값>`으로 적는다(`## 감사 자동 호출`의 `결정 기록`)')
AHR_RESP_PLAN=('승인분만 그 두 파일에 반영한다'
               '자동 호출 이슈는 사용자가 정한 계획 감사 발견도 summary `## 자동 결정` 표에 `사용자 · <값>`으로 적는다(`## 감사 자동 호출`의 `결정 기록`)')
# summary 템플릿 `## 자동 결정` 절의 안내 (AC7, D20)
AHR_TPL=('적을 행(자동 결정이나 자동 호출 이슈의 계획 감사 발견)이 없으면 이 섹션을 두지 않는다'
         '`자동 · <값>`이나 `사용자 · <값>`으로 적는다'
         '`종류별 발견`이나 이 표에 같은 원인이 있으면 이미 있는 이름을 그대로 쓴다'
         '계획 감사 발견은 결정한 쪽과 관계없이 이 표에만 적고 `종류별 발견`에는 적지 않는다'
         '자동 결정한 최종 감사 발견은 `종류별 발견`에도 적는다'
         'issue-work SKILL.md `## 감사 자동 호출`의 `결정 기록`')

# 완료 확인 항목: 기존 경로의 다음 회차 둘, 마무리 앞 멈춤, 보고, 멈춘 뒤의 결정 (AC9, D7, D22)
AHF_TEXT=('`진행 경로`가 `위임`이 아닌 자동 호출 이슈는 `### 완료 확인`의 `권장`을 낸 뒤 `결정`을 아래대로 다룬다')
AHF_NAMES='고칠 발견이 있는 다음 회차|고칠 발견이 없는 다음 회차|마무리 앞 멈춤|보고|멈춘 뒤의 결정|'
AHF_SUB=('  - 고칠 발견이 있는 다음 회차: |권장이 `다음 회차`이고 다음 회차에 고칠 반영 발견이 있으면 묻지 않고 `결정` 칸에 `다음 회차`를 적어 다음 회차로 간다'
         '  - 고칠 발견이 없는 다음 회차: |권장이 `다음 회차`인데 고칠 반영 발견이 0건이면(판정 불가 AC나 확인하지 못한 줄만 남은 경우) 다음 회차로 가지 않고 `결정` 칸을 비운 채 멈춰 남은 AC와 줄을 보고한다'
         '  - 마무리 앞 멈춤: |권장이 `마무리`이면 Task N에 들어가지 않고 `결정` 칸을 비운 채 멈춘다'
         '  - 보고: |마무리 앞 멈춤에서는 자동 결정 내역(summary `## 자동 결정` 표), 1단계 상태·2단계 상태, 확인한 줄 수, 묻지 않은 변경 전부터 있던 결함을 보고한다'
         '  - 멈춘 뒤의 결정: |멈춘 뒤의 `결정`은 사용자가 정한다'
         '  - 멈춘 뒤의 결정: |Task N(마무리와 PR)은 지금처럼 사용자가 정하고 승인한다')
AHF_LOOP=('사용자가 정하고' '구현 AI는 권장만 낸다'
          '`감사 실행` 줄이 `자동 호출`인 기존 경로 이슈는 `## 감사 자동 호출`의 `완료 확인`대로 다룬다')

# 멈추는 조건 항목: 닫힌 목록 다섯, 셋째 조건의 두 회차 기준, 사유 보고, 사용자 결정, 이어 감 (AC10, D10, D25)
AHP_TEXT=('자동 호출 이슈는 아래 다섯 가운데 하나가 생기면 자동 진행을 멈추고, 어느 조건인지와 그 근거를 사유로 사용자에게 보고한다'
          '멈추는 조건은 이 다섯이 전부다'
          '그 조건에 걸린 항목은 사용자 결정을 받고, 결정을 받은 뒤 같은 실행 방식으로 이어 간다')
AHP_NAMES='1단계 미충족|결속 있는 중간|같은 종류의 발견|변경 통제|감사 호출 실패|'
AHP_SUB=('  - 1단계 미충족: |리포트 1단계에 미충족(FAIL)이나 부분 충족(PARTIAL)인 항목이 남는다'
         '  - 결속 있는 중간: |스펙 결속이 있는 중간(MEDIUM) 발견이 나온다'
         '  - 결속 있는 중간: |스펙 결속 칸이 없거나 비어 있는 중간(MEDIUM)도 같다'
         '  - 같은 종류의 발견: |같은 종류의 발견이 두 회차 이어진다'
         '  - 같은 종류의 발견: |최종 감사는 summary `종류별 발견`의 이어진 두 루프 회차로 본다'
         '  - 같은 종류의 발견: |계획 감사는 summary `## 자동 결정` 표의 이어진 두 계획 감사 회차로 보고, 사용자가 멈춤에서 정한 계획 감사 발견도 센다'
         '  - 변경 통제: |변경 통제의 확장이나 완화가 필요하다'
         '  - 변경 통제: |`커밋`의 범위 밖 파일과 사용자 변경, `자동 결정`의 계획 감사 반영도 여기에 든다'
         '  - 감사 호출 실패: |감사 호출이 실패한다(도구 없음, 인증, 시간 초과)'
         '  - 감사 호출 실패: |`호출`과 `리포트 확인`이 감사 호출 실패로 멈추는 경우도 여기에 든다')
AHP_PLAN=('plan `설계 결정`부터 고친다'
          '자동 호출 이슈는 Task를 더하기 전에 `## 감사 자동 호출`의 `멈추는 조건`대로 멈춰 사용자 결정을 받는다')

# ah_head_item <파일> <머리> → 절의 그 항목 범위에서 첫 행, 하위 이름 목록, 하위 문구를 본다 (0건이면 통과)
ah_head_item() {
  local it w="$3" names="$4"
  it="$(ah_item "$1" "$2")"
  shift 4
  local text=() e
  while [ "$#" -gt 0 ] && [ "$1" != '--' ]; do text+=("$1"); shift; done
  [ "$#" -gt 0 ] && shift
  need_all "$(printf '%s\n' "$it" | head -1)" "${w} 첫 행" "${text[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$names" "${w} 하위 목록"
  md_subs "$it" "$@"
}

# check_ah_decide <파일> → 자동 결정 항목, `--response` 경계·4단계, `## 작업 진행 중`의 검토 (0건이면 통과)
check_ah_decide() {
  check_ah_place "$1"
  ah_head_item "$1" "$AH_HEAD_DECIDE" '자동 결정' "$AHD_NAMES" "${AHD_TEXT[@]}" -- "${AHD_SUB[@]}"
  need_all "$(opt_section "$1" --response | item_block '- **경계**: ')" '--response 경계' "${AHD_RESP_BOUND[@]}"
  need_all "$(opt_step "$1" --response 4 | awk 'NR == 1')" '--response 4단계 첫 행' "${AHD_RESP_ASK[@]}"
  need_all "$(h2_section "$1" '작업 진행 중' | grep -F -- "$AHD_WORK_KEY")" '작업 진행 중의 리포트 검토' "${AHD_WORK[@]}"
}

# check_ah_decide_wf <workflow 템플릿> → 단계 목록 뒤의 감사 자동 호출 단락과 작업 진행 중의 리포트 검토 (0건이면 통과)
check_ah_decide_wf() {
  local b
  b="$(loop_section "$1")"
  printf '%s\n' "$b" | awk -v h="$AHD_WF_HEAD" '/^5\. \*\*/ { five = NR } index($0, h) == 1 { n++; at = NR }
    END { if (n != 1) print "진행 루프의 감사 자동 호출 단락 " n + 0 "개 (기대 1개)"
          else if (!(five && at > five)) print "감사 자동 호출 단락이 단계 목록 뒤가 아님" }'
  need_all "$(printf '%s\n' "$b" | awk -v h="$AHD_WF_HEAD" 'index($0, h) == 1')" '감사 자동 호출 단락' "${AHD_WF[@]}"
  need_all "$(h2_section "$1" '작업 진행 중' | grep -F -- "$AHD_WORK_KEY")" 'workflow 작업 진행 중의 리포트 검토' "${AHD_WF_WORK[@]}"
}

# check_ah_record <파일> → 결정 기록 항목, `--response` 3단계 `종류`·5단계 `계획 감사 리포트의 보정` (0건이면 통과)
check_ah_record() {
  check_ah_place "$1"
  ah_head_item "$1" "$AH_HEAD_RECORD" '결정 기록' "$AHR_NAMES" "${AHR_TEXT[@]}" -- "${AHR_SUB[@]}"
  need_all "$(opt_step "$1" --response 3 | item_block '     - **종류**: ')" '--response 3단계의 종류' "${AHR_RESP_KIND[@]}"
  need_all "$(opt_step "$1" --response 5 | item_block '     - **계획 감사 리포트의 보정**: ')" '--response 5단계의 계획 감사 리포트의 보정' "${AHR_RESP_PLAN[@]}"
}

# check_ah_record_tpl <summary 템플릿> → `## 자동 결정` 절 1개가 종류별 발견과 Task별 수행 결과 사이, 표 머리와 칸 수, 안내 (0건이면 통과)
check_ah_record_tpl() {
  awk -v hd="$AHR_TPL_HEAD" '
    /^## / { sec = $0 }
    /^## 종류별 발견$/ { k_at = NR }
    /^## 자동 결정$/ { a++; a_at = NR }
    /^## Task별 수행 결과$/ { t_at = NR }
    /<!--/ && !/-->/ { c = 1 }
    c { if (/-->/) c = 0; next }
    sec == "## 자동 결정" && /^\|/ {
      tl++; r = $0; n = gsub(/\|/, "|", r) - 1
      if (tl == 1 && $0 != hd) print "자동 결정 표 머리가 다름: " $0
      if (n != 8) print "자동 결정 표 행의 칸 수가 8이 아님: " $0
    }
    END {
      if (a != 1) print "자동 결정 헤더 " a + 0 "개 (기대 1개)"
      else if (!(k_at && k_at < a_at && a_at < t_at)) print "자동 결정 섹션이 종류별 발견과 Task별 수행 결과 사이가 아님"
      if (tl < 3) print "자동 결정 표에 머리·구분선·예시 행이 없음 (" tl + 0 "행)"
    }' "$1"
  need_all "$(h2_section "$1" '자동 결정')" '자동 결정 절 안내' "${AHR_TPL[@]}"
}

# check_ah_done <파일> → 완료 확인 항목과 `### 완료 확인`의 `결정` (0건이면 통과)
check_ah_done() {
  check_ah_place "$1"
  ah_head_item "$1" "$AH_HEAD_DONE" '완료 확인' "$AHF_NAMES" "${AHF_TEXT[@]}" -- "${AHF_SUB[@]}"
  need_all "$(loop_part "$1" '완료 확인' | item_block '- **결정**: ')" '완료 확인의 결정' "${AHF_LOOP[@]}"
}

# check_ah_stop <파일> → 멈추는 조건 항목과 `### 계획 수립`의 `같은 종류의 발견` (0건이면 통과)
check_ah_stop() {
  check_ah_place "$1"
  ah_head_item "$1" "$AH_HEAD_STOP" '멈추는 조건' "$AHP_NAMES" "${AHP_TEXT[@]}" -- "${AHP_SUB[@]}"
  need_all "$(loop_part "$1" '계획 수립' | item_block '- **같은 종류의 발견**: ')" '계획 수립의 같은 종류의 발견' "${AHP_PLAN[@]}"
}

# 변형: 항목의 다른 절 이동, 항목 순서 변경, 목록 밖 하위 항목 추가, 멈추는 조건 추가, 도구 이름 추가, 가리키는 문장의 다른 자리 이동
move_item "$AH_HEAD_DECIDE" '## 옵션' > "$sandbox/ah3-decide-out.md"
move_item "$AH_HEAD_DECIDE" '## 산출물 접기 기준' > "$sandbox/ah3-decide-last.md"
move_item "$AH_HEAD_RECORD" '## 옵션' > "$sandbox/ah3-record-out.md"
move_item "$AH_HEAD_DONE"   '## 옵션' > "$sandbox/ah3-done-out.md"
move_item "$AH_HEAD_STOP"   '## 옵션' > "$sandbox/ah3-stop-out.md"
add_after '  - 변경 전부터 있던 결함: ' '  - 등급 조정: 리포트 등급이 과하면 한 단계 낮춰 결정한다.' > "$sandbox/ah3-decide-extra.md"
add_after '  - 표가 없을 때: ' '  - 생략: 자동 결정이 많으면 표를 적지 않는다.' > "$sandbox/ah3-record-extra.md"
add_after '  - 멈춘 뒤의 결정: ' '  - 자동 마무리: 권장이 `마무리`면 Task N에 들어간다.' > "$sandbox/ah3-done-extra.md"
add_after '  - 감사 호출 실패: ' '  - 발견 수: 발견이 다섯 건을 넘으면 멈춘다.' > "$sandbox/ah3-stop-extra.md"
sub_literal "$SKILL" "${AHD_SUB[0]#*|}" "${AHD_SUB[0]#*|}. 예: Codex 리포트" > "$sandbox/ah3-decide-tool.md"
# 4단계 가리키는 문장을 3단계 첫 행으로 옮긴 사본
L="${AHD_RESP_ASK[1]}" awk 'BEGIN { l = ENVIRON["L"] } { while ((i = index($0, l))) $0 = substr($0, 1, i - 1) substr($0, i + length(l)) } index($0, "  3. **처리 방향 표**") == 1 { $0 = $0 " " l "." } { print }' "$SKILL" > "$sandbox/ah3-ask-moved.md"
for v in ah3-decide-out ah3-decide-last ah3-record-out ah3-done-out ah3-stop-out ah3-decide-extra ah3-record-extra ah3-done-extra ah3-stop-extra ah3-decide-tool ah3-ask-moved; do
  variant_differs "$SKILL" "$sandbox/$v.md" "감사 자동 호출 3 사전 점검: $v"
done

assert_structure check_ah_decide "$SKILL"                       pass "자동 결정: 실제 SKILL.md 통과"
assert_structure check_ah_decide "$sandbox/ah3-decide-out.md"   fail "자동 결정: 자동 결정 항목의 다른 절 이동 격추"
assert_structure check_ah_decide "$sandbox/ah3-decide-last.md"  fail "자동 결정: 자동 결정 항목의 순서 변경 격추"
assert_structure check_ah_decide "$sandbox/ah3-decide-extra.md" fail "자동 결정: 목록 밖 하위 항목 추가 격추"
assert_structure check_ah_decide "$sandbox/ah3-ask-moved.md"    fail "자동 결정: 4단계 가리키는 문장의 3단계 이동 격추"
assert_structure check_ah_cmd    "$sandbox/ah3-decide-tool.md"  fail "자동 결정: 자동 결정 항목에 도구 이름 추가 격추"
drop_cases check_ah_decide '자동 결정' "$AH_HEAD_DECIDE" "${AHD_TEXT[@]}" "${AHD_RESP_BOUND[@]}" "${AHD_RESP_ASK[@]}" "${AHD_WORK[@]}"
md_sub_cases check_ah_decide '자동 결정' "${AHD_SUB[@]}"
assert_structure check_ah_decide_wf "$WORKFLOW_TPL" pass "자동 결정: 실제 workflow 템플릿 통과"
tpl_drop_cases check_ah_decide_wf '자동 결정 workflow' "$WORKFLOW_TPL" "$AHD_WF_HEAD" "${AHD_WF[@]}" "${AHD_WF_WORK[@]}"
awk -v h="$AHD_WF_HEAD" 'index($0, h) == 1 { buf = $0; next } { print } /^## 작업 진행 중$/ && buf != "" { print ""; print buf }' \
  "$WORKFLOW_TPL" > "$sandbox/ah3-wf-out.md"
awk -v h="$AHD_WF_HEAD" 'index($0, h) == 1 { next } { print } index($0, "1. **계획 수립**") == 1 { print ""; print h "감사 실행 방식을 `자동 호출`로 정한 이슈는 기본값이 있는 발견을 구현 AI가 묻지 않고 정해 summary `## 자동 결정` 표에 적는다." }' \
  "$WORKFLOW_TPL" > "$sandbox/ah3-wf-early.md"
for v in ah3-wf-out ah3-wf-early; do variant_differs "$WORKFLOW_TPL" "$sandbox/$v.md" "자동 결정 workflow 사전 점검: $v"; done
assert_structure check_ah_decide_wf "$sandbox/ah3-wf-out.md"   fail "자동 결정: workflow 단락의 다른 절 이동 격추"
assert_structure check_ah_decide_wf "$sandbox/ah3-wf-early.md" fail "자동 결정: workflow 단락의 단계 목록 앞 이동 격추"

assert_structure check_ah_record "$SKILL"                       pass "자동 결정 기록: 실제 SKILL.md 통과"
assert_structure check_ah_record "$sandbox/ah3-record-out.md"   fail "자동 결정 기록: 결정 기록 항목의 다른 절 이동 격추"
assert_structure check_ah_record "$sandbox/ah3-record-extra.md" fail "자동 결정 기록: 목록 밖 하위 항목 추가 격추"
drop_cases check_ah_record '자동 결정 기록' "$AH_HEAD_RECORD" "${AHR_TEXT[@]}" "${AHR_RESP_KIND[@]}" "${AHR_RESP_PLAN[@]}"
md_sub_cases check_ah_record '자동 결정 기록' "${AHR_SUB[@]}"
AR='/^## / { s = ($0 == "## 자동 결정") }'
awk '!/^## 자동 결정$/' "$SUMMARY_TPL" > "$sandbox/ah3-tpl-no-section.md"
awk "$AR"' s { buf = buf $0 "\n"; next } { print } END { print ""; printf "%s", buf }' "$SUMMARY_TPL" > "$sandbox/ah3-tpl-late.md"
awk "$AR"' s && /^\| 회차 / { sub(/ 종류 \|/, "") } { print }' "$SUMMARY_TPL" > "$sandbox/ah3-tpl-no-kind.md"
awk "$AR"' s && /^\| </ { next } { print }' "$SUMMARY_TPL" > "$sandbox/ah3-tpl-no-row.md"
awk '{ print } /^## 자동 결정$/ { print ""; print "## 자동 결정" }' "$SUMMARY_TPL" > "$sandbox/ah3-tpl-dup.md"
for v in ah3-tpl-no-section ah3-tpl-late ah3-tpl-no-kind ah3-tpl-no-row ah3-tpl-dup; do
  variant_differs "$SUMMARY_TPL" "$sandbox/$v.md" "자동 결정 기록 템플릿 사전 점검: $v"
done
assert_structure check_ah_record_tpl "$SUMMARY_TPL"                    pass "자동 결정 기록: 실제 summary 템플릿 통과"
assert_structure check_ah_record_tpl "$sandbox/ah3-tpl-no-section.md"  fail "자동 결정 기록: 자동 결정 헤더 삭제 격추"
assert_structure check_ah_record_tpl "$sandbox/ah3-tpl-late.md"        fail "자동 결정 기록: 섹션의 Task별 수행 결과 뒤 이동 격추"
assert_structure check_ah_record_tpl "$sandbox/ah3-tpl-no-kind.md"     fail "자동 결정 기록: 종류 칸 삭제 격추"
assert_structure check_ah_record_tpl "$sandbox/ah3-tpl-no-row.md"      fail "자동 결정 기록: 예시 행 삭제 격추"
assert_structure check_ah_record_tpl "$sandbox/ah3-tpl-dup.md"         fail "자동 결정 기록: 자동 결정 헤더 중복 격추"
tpl_drop_cases check_ah_record_tpl '자동 결정 기록 summary' "$SUMMARY_TPL" "${AHR_TPL[@]}"

assert_structure check_ah_done "$SKILL"                     pass "자동 호출 완료 확인: 실제 SKILL.md 통과"
assert_structure check_ah_done "$sandbox/ah3-done-out.md"   fail "자동 호출 완료 확인: 완료 확인 항목의 다른 절 이동 격추"
assert_structure check_ah_done "$sandbox/ah3-done-extra.md" fail "자동 호출 완료 확인: 목록 밖 하위 항목 추가 격추"
drop_cases check_ah_done '자동 호출 완료 확인' "$AH_HEAD_DONE" "${AHF_TEXT[@]}" "${AHF_LOOP[@]}"
md_sub_cases check_ah_done '자동 호출 완료 확인' "${AHF_SUB[@]}"

assert_structure check_ah_stop "$SKILL"                     pass "자동 호출 멈춤: 실제 SKILL.md 통과"
assert_structure check_ah_stop "$sandbox/ah3-stop-out.md"   fail "자동 호출 멈춤: 멈추는 조건 항목의 다른 절 이동 격추"
assert_structure check_ah_stop "$sandbox/ah3-stop-extra.md" fail "자동 호출 멈춤: 목록 밖 멈추는 조건 추가 격추"
drop_cases check_ah_stop '자동 호출 멈춤' "$AH_HEAD_STOP" "${AHP_TEXT[@]}" "${AHP_PLAN[@]}"
md_sub_cases check_ah_stop '자동 호출 멈춤' "${AHP_SUB[@]}"

# --- 감사 자동 호출: 위임 경로와의 조합 (issue #171) ---------------------------------------------
#
# 위임은 수행할 감사를 모두 자동 호출로 실행할 수 있을 때 L2·L3도 제안하고, 시작 승인에 감사마다 생략이나 자동 호출의 선택이 들어간다(AC11).
# 선택한 감사만 자동 호출하고 수행한 감사는 모델·effort를, 생략한 감사는 `생략`을 남긴다(AC12). 완료 확인의 권장이 `마무리`면 묻지 않고
# Task N과 드래프트 PR까지 진행한다(AC13). 멈추는 조건 다섯과 #169 중단 조건 넷을 함께 적용하고, 멈추면 `중단 뒤`를 따른다(AC15).
# 규칙은 `## 감사 자동 호출`의 `위임 경로` 항목에 두고 `멈추는 조건`·`생략 단계`·`중단 조건`의 닫힌 목록은 그대로 둔다.
# `- **위임 경로**: ` 머리는 "새 이슈 시작 시"와 진행 루프에도 있으므로 이 절 안에서만 찾고, 이동 변형도 이 절의 항목만 옮긴다.

AH_HEAD_DLG='- **위임 경로**: '
AHG_TEXT=('`진행 경로`가 `위임`인 자동 호출 이슈는 `## 위임 경로`를 따르되, 아래에 적은 것은 이 항목을 따른다'
          '`독립 검증`의 구현 값이 `생략`이면 `확인` 칸, 완료 확인, Task N 진입은 `## 위임 경로` 그대로 한다')
AHG_NAMES='시작 승인의 감사 선택|호출하는 감사|감사 기록|본문 갱신 생략|감사 회차 표기|위임의 완료 확인|고칠 발견이 없는 위임|진입 판별|정리의 완료 조건|결함의 확인 요청|함께 적용|멈춘 뒤의 감사 값|'

# 시작 승인의 감사 선택과 `## 진행 방식`의 네 자리 (AC11, D8, D9)
AHG_PICK_SUB=('  - 시작 승인의 감사 선택: |위임의 시작 승인에는 감사마다 생략할지 자동 호출할지가 들어간다'
              '  - 시작 승인의 감사 선택: |정한 값은 summary `독립 검증`과 `감사 실행` 줄에 남기고 다시 묻지 않는다')
AHG_MODE=('위임은 자율 개발(L1)에서만 제안한다'
          '수행할 감사를 모두 자동 호출로 실행할 수 있으면 구현 감사(L2)와 계획·구현 감사(L3)도 위임으로 제안한다'
          '사용자가 직접 감사를 실행해야 하는 조합은 위임으로 제안하지 않는다')
AHG_SCOPE=('드래프트 PR 제출까지 승인한다는 점을 선택 전에 알린다'
           '감사를 자동 호출하는 위임이면 `## 감사 자동 호출`의 감사 호출, 자동 결정, 커밋의 범위도 선택 전에 함께 알린다'
           '사용자가 승인한 범위에서만 진행하고 같은 승인을 다시 묻지 않는다')
AHG_STOPINFO=('감사를 자동 호출하는 위임이면 `## 감사 자동 호출`의 멈추는 조건 다섯도 함께 알린다')
AHG_NOLINE=('`독립 검증` 줄이 있는 위임 이슈는 그 줄과 `감사 실행` 줄의 값을 따른다')
# 위임을 멈춘 뒤에도 시작 선택에서 정한 계획 값은 5단계에서 다시 묻지 않는다 (AC11·AC15, D25, 최종 감사 1차 F-4)
AHG_ASK_HEAD='  - 아직 이르지 않은 단계: '
AHG_ASK_COND='계획 값이 `미정`이고 '
AHG_ASK=("${AHG_ASK_COND}"'계획 감사 질의에 아직 이르지 않았으면 5단계에서 묻는다')
AHG_KEEP=('자동 호출 위임(L2·L3)은 시작 선택에서 정한 계획 값을 다시 묻지 않고 그 값대로 한다. summary를 만들기 전에 멈춘 이슈도 같다')

# 호출하는 감사, 감사 기록, 본문 갱신 생략과 가리키는 문장 (AC12, D8, D23)
AHG_CALL_SUB=('  - 호출하는 감사: |고른 검증 수준에 해당하는 감사만 자동 호출한다'
              '  - 호출하는 감사: |구현 감사(L2)는 최종 감사만, 계획·구현 감사(L3)는 계획 감사와 최종 감사를 모두 호출한다'
              '  - 감사 기록: |수행한 감사의 모델과 effort는 `리포트 확인`의 `모델 기록`대로 적는다'
              '  - 감사 기록: |`최종 audit 모델` 행에는 `생략` 대신 리포트의 감사 모델을 적는다'
              '  - 감사 기록: |생략한 계획 감사는 `계획 audit 모델` 행과 `계획 감사` 줄에 `생략`을 적는다'
              '  - 본문 갱신 생략: |6단계를 묻지 않아 summary `이슈 본문 갱신` 줄에 적은 `생략 · <AC 번호>`는 issue-audit `--plan`이 `거절 · <AC 번호>`와 같게 다룬다')
AHG_PTR_PLAN=('계획 감사를 자동 호출로 정한 이슈는 건너뜀으로 적지 않고 `## 감사 자동 호출`의 `위임 경로`대로 묻지 않고 호출한다')
AHG_PTR_SKIP=('구현 감사를 자동 호출로 정한 이슈는 교차 감사를 생략하지 않고 `## 감사 자동 호출`의 `위임 경로`를 따른다')
AHG_PTR_VERIFY=('구현 감사를 자동 호출로 정한 위임 이슈는 `## 감사 자동 호출`의 `위임 경로`대로 교차 감사를 받는다')
# summary 템플릿 `최종 audit 모델` 행: 자동 호출한 위임은 두 칸 모두 `생략` 대상에서 빠지고 감사를 생략한 위임(L1)은 `생략`을 적는다 (F-5)
AHG_CELL_OUT='최종 감사를 자동 호출한 위임 이슈를 빼고, '
AHG_CELL_MODEL=("$AHG_CELL_OUT" '위임 경로는 완료 확인에서 `마무리`를 적을 때 `생략`')
AHG_CELL_EFFORT=("$AHG_CELL_OUT" '위임 경로는 `생략`')

# 감사 회차 표기, 완료 확인, 진입 판별, 정리, 결함의 확인 요청과 가리키는 문장 (AC13, D19, D23)
AHG_DONE_SUB=('  - 감사 회차 표기: |최종 감사를 자동 호출한 이슈는 plan `테스트 계획`의 `확인` 칸에 `위임 실행 <짧은 SHA>` 대신 `### 완료 확인`의 `확인 칸`대로 감사 회차를 적는다'
              '  - 위임의 완료 확인: |`### 완료 확인`의 `권장` 기준을 쓴다'
              '  - 위임의 완료 확인: |권장이 `마무리`이면 사용자에게 묻지 않고 `결정` 칸에 `마무리`를 적은 뒤 Task N에 들어가 드래프트 PR까지 진행한다'
              '  - 위임의 완료 확인: |권장이 `다음 회차`이고 고칠 반영 발견이 있으면 묻지 않고 `결정` 칸에 `다음 회차`를 적어 다음 회차로 간다'
              '  - 고칠 발견이 없는 위임: |권장이 `다음 회차`인데 고칠 반영 발견이 0건이면 `## 위임 경로`의 `중단 조건` 가운데 판정 실패로 멈춘다'
              '  - 고칠 발견이 없는 위임: |`[QD]`·`[ND]` 줄이 필요해서면 결정 필요로 멈춘다'
              '  - 진입 판별: |Task N에 들어가기 직전에 `### 마무리`의 `들어가기 전 판별`을 한다'
              '  - 진입 판별: |`커밋`의 커밋 대상 파일이 바뀌었으면 묻지 않고 그 회차의 `결정`을 `다음 회차`로 고쳐 다음 회차로 간다'
              '  - 진입 판별: |바뀐 파일이 모두 커밋 대상 밖이면 다음 회차로 가지 않고 `중단 조건` 가운데 결정 필요로 멈춘다'
              '  - 정리의 완료 조건: |`--clear`는 `최종 audit 모델` 행의 `생략` 대신 감사 모델 기록을 완료 조건으로 본다'
              '  - 결함의 확인 요청: |변경 전부터 있던 결함은 멈춰서 묻지 않고 PR 본문 `리뷰어 확인 요청`에 결함마다 원장에 올릴지 묻는 질문으로 올린다')
AHG_PTR_DECIDE=('최종 감사를 자동 호출한 이슈는 이 기준 대신 `## 감사 자동 호출`의 `위임 경로`대로 정한다')
AHG_PTR_ENTRY=('최종 감사를 자동 호출한 이슈는 `## 감사 자동 호출`의 `위임 경로`대로 이 판별을 한다')
AHG_PTR_JUDGE=('최종 감사를 자동 호출한 이슈는 `위임 실행` 대신 `## 감사 자동 호출`의 `위임 경로`대로 감사 회차를 적는다')
AHG_PTR_FINISH=('최종 감사를 자동 호출한 위임 이슈는 이 판별을 하고, 바뀌었을 때의 처리는 `## 감사 자동 호출`의 `위임 경로`를 따른다')
AHG_PTR_CLEAN=('최종 감사를 자동 호출한 위임 이슈는 `생략` 대신 감사 모델 기록을 완료 조건으로 본다')
AHG_PTR_DONE1=('최종 감사를 자동 호출한 위임 이슈는 `생략` 대신 구현 AI가 옮긴 감사 모델 기록으로 채운다')
AHG_PLAN_CHECK=('최종 감사를 자동 호출한 위임 이슈는 `위임 실행` 대신 감사 회차를 적는다(issue-work `## 감사 자동 호출`의 `위임 경로`)')
AHG_PLAN_AC=('최종 감사를 자동 호출한 위임 이슈는 마지막 교차 감사 리포트가 충족으로 판정한 AC를 체크한다')
AHG_PLAN_QD='최종 감사를 자동 호출한 위임 이슈는 `최종 audit 모델` 행에 옮긴 감사 모델로 위 두 `[QD]` 줄을 채점한다'
AHG_WF=('최종 감사를 자동 호출로 정한 위임 이슈는 교차 감사를 생략하지 않고 `확인` 칸에 감사 회차를 적으며, 완료 확인의 권장이 `마무리`면 묻지 않고 Task N과 드래프트 PR까지 진행한다'
        '감사를 자동 호출하는 위임 이슈는 중단 조건과 멈추는 조건 다섯을 함께 적용한다'
        '상세는 issue-work SKILL.md `## 감사 자동 호출`의 `위임 경로`를 따른다')

# 함께 적용, 멈춘 뒤의 감사 값과 가리키는 문장 (AC15, D25)
# `[QD]`·`[ND]` 줄이 필요해지면 권장과 고칠 발견 수를 보기 전에 멈춘다 (D23, 최종 감사 1차 F-3)
AHG_QD_STOP='`테스트 계획`에 `[QD]`·`[ND]` 줄이 필요해지면 `권장`과 고칠 반영 발견 수를 보기 전에 `중단 조건` 가운데 결정 필요로 멈춘다'
AHG_STOP_SUB=('  - 함께 적용: |`멈추는 조건` 다섯과 `## 위임 경로`의 `중단 조건` 넷을 함께 적용한다'
              '  - 함께 적용: |하나라도 생기면 멈추고 어느 조건인지와 그 근거를 사유로 보고한 뒤 `## 위임 경로`의 `중단 뒤`를 따른다'
              '  - 함께 적용: |그 뒤로는 기존 경로의 승인 단계를 다시 거친다'
              "  - 함께 적용: |${AHG_QD_STOP}"
              '  - 함께 적용: |감사가 그 줄의 AC를 충족으로 판정했거나 고칠 반영 발견이 있어도 멈춘다'
              '  - 함께 적용: |`[D]` 줄만 있는 위임은 이 이유로 멈추지 않는다'
              '  - 함께 적용: |plan Task N의 교차 벤더 `[QD]` 두 줄은 `테스트 계획`의 줄이 아니어서 이 멈춤에 들지 않는다'
              '  - 멈춘 뒤의 감사 값: |자동 호출 위임(L2·L3)이 멈추면 시작 선택에서 정한 `독립 검증`의 계획 값과 `감사 실행` 값을 그대로 둔다'
              '  - 멈춘 뒤의 감사 값: |감사를 생략한 위임(L1)이 멈추면 `감사 실행`을 `미정`으로 바꿔 구현 검증 때 묻는다')
AHG_PTR_STOP=('감사를 자동 호출하는 이슈는 `## 감사 자동 호출`의 `멈추는 조건`도 함께 적용한다')
AHG_PTR_AFTER=('`감사 실행` 줄도 `## 진행 방식`의 `선택 기록`대로 바꾸거나 그대로 둔다')
AHG_PTR_QD=('최종 감사를 자동 호출한 이슈에도 `[QD]`·`[ND]` 줄의 중단은 그대로 적용한다')
AHG_L1='감사를 생략한 위임(L1)의 '
AHG_REC_STOP=("${AHG_L1}"'계획 값은 계획 감사 질의를 이미 건너뛰었으면 `생략`으로 두고, 5단계에 이르기 전이면 `미정`으로 바꾼다'
              '감사를 생략한 위임(L1)이 멈추면 `감사 실행`을 `미정`으로 바꾼다'
              '자동 호출 위임(L2·L3)이 멈추면 시작 선택에서 정한 계획 값과 `감사 실행` 값을 그대로 둔다')

# check_ah_dlg_item <파일> → 절의 자리와 항목 목록, 위임 경로 항목의 첫 행과 하위 이름의 닫힌 목록 (0건이면 통과)
check_ah_dlg_item() {
  check_ah_place "$1"
  ah_head_item "$1" "$AH_HEAD_DLG" '위임 경로' "$AHG_NAMES" "${AHG_TEXT[@]}" --
}

# check_ah_dlg_pick <파일> → 시작 승인의 감사 선택, `## 진행 방식`의 위임의 방식·승인 범위 안내·중단 조건 안내·줄이 없는 summary, 중단 뒤의 계획 감사 질의 (0건이면 통과)
check_ah_dlg_pick() {
  local it
  check_ah_dlg_item "$1"
  md_subs "$(ah_item "$1" "$AH_HEAD_DLG")" "${AHG_PICK_SUB[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_LIMIT" | item_block '  - 위임의 방식: ')" '위임의 방식' "${AHG_MODE[@]}"
  it="$(md_item "$1" "$MD_HEAD_USER")"
  need_all "$(printf '%s\n' "$it" | item_block '  - **승인 범위 안내**: ')" '승인 범위 안내' "${AHG_SCOPE[@]}"
  need_all "$(printf '%s\n' "$it" | item_block '  - **중단 조건 안내**: ')" '중단 조건 안내' "${AHG_STOPINFO[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_REC" | item_block '  - **줄이 없는 summary**: ')" '줄이 없는 summary' "${AHG_NOLINE[@]}"
  need_all "$(dl_item "$1" "$DS_AFTER_HEAD" | item_block "$AHG_ASK_HEAD")" '중단 뒤의 아직 이르지 않은 단계' "${AHG_ASK[@]}" "${AHG_KEEP[@]}"
}

# check_ah_dlg_call <파일> → 호출하는 감사·감사 기록·본문 갱신 생략, 계획 감사 질의·교차 감사 생략·구현 검증의 가리키는 문장 (0건이면 통과)
check_ah_dlg_call() {
  check_ah_dlg_item "$1"
  md_subs "$(ah_item "$1" "$AH_HEAD_DLG")" "${AHG_CALL_SUB[@]}"
  need_all "$(dl_item "$1" "$DW_SKIP_HEAD" | item_block '  - 계획 감사 질의: ')" '생략 단계의 계획 감사 질의' "${AHG_PTR_PLAN[@]}"
  need_all "$(dl_item "$1" "$DW_AUDIT_HEAD")" '교차 감사 생략' "${AHG_PTR_SKIP[@]}"
  need_all "$(loop_part "$1" '구현 검증' | item_block "$DW_PTR_HEAD")" '구현 검증의 위임 경로' "${AHG_PTR_VERIFY[@]}"
}

# check_ah_dlg_call_tpl <summary 템플릿> → 최종 audit 모델 행의 칸마다 자동 호출한 위임의 제외와 감사를 생략한 위임의 `생략` (0건이면 통과)
check_ah_dlg_call_tpl() {
  need_all "$(ah_final_cell "$1" 3)" '최종 audit 모델 행의 모델 칸' "${AHG_CELL_MODEL[@]}"
  need_all "$(ah_final_cell "$1" 4)" '최종 audit 모델 행의 effort 칸' "${AHG_CELL_EFFORT[@]}"
}

# check_ah_dlg_done <파일> → 감사 회차 표기부터 결함의 확인 요청까지, 위임 경로 절 셋·마무리·정리·이슈 완료 시 1단계의 가리키는 문장 (0건이면 통과)
check_ah_dlg_done() {
  check_ah_dlg_item "$1"
  md_subs "$(ah_item "$1" "$AH_HEAD_DLG")" "${AHG_DONE_SUB[@]}"
  need_all "$(dl_item "$1" "$DW_DECIDE_HEAD")" '완료 확인의 결정' "${AHG_PTR_DECIDE[@]}"
  need_all "$(dl_item "$1" "$DW_ENTRY_HEAD")" 'Task N 진입' "${AHG_PTR_ENTRY[@]}"
  need_all "$(dl_item "$1" "$DW_JUDGE_HEAD")" 'AC 판정 기록' "${AHG_PTR_JUDGE[@]}"
  need_all "$(loop_part "$1" '마무리' | item_block '- **들어가기 전 판별**: ')" '들어가기 전 판별' "${AHG_PTR_FINISH[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_BACK" | item_block '  - 정리: ')" '재개와 정리의 정리' "${AHG_PTR_CLEAN[@]}"
  need_all "$(dw_done_step "$1" 1 | grep -F -- "${DW_PTR_DONE1[0]}")" '이슈 완료 시 1단계의 위임 경로' "${AHG_PTR_DONE1[@]}"
}

# check_ah_dlg_plan <plan 템플릿> → 확인 칸 규칙, 충족 AC 체크, 두 `[QD]` 줄 뒤의 채점 문장 1개 (0건이면 통과)
check_ah_dlg_plan() {
  need_all "$(h2_section "$1" '테스트 계획')" '확인 칸 안내' "${AHG_PLAN_CHECK[@]}"
  need_all "$(dw_tn_step "$1" '충족 AC 체크')" 'Task N 충족 AC 체크' "${AHG_PLAN_AC[@]}"
  awk '/^### Task N/ { s = 1 } s' "$1" | QD="$AHG_PLAN_QD" awk '/^  - \[QD\] / { q++; last = NR } index($0, ENVIRON["QD"]) { n++; at = NR }
    END { if (n != 1) print "Task N의 감사를 받은 위임 [QD] 문장 " n + 0 "개 (기대 1개)"
          else if (!(q == 2 && at > last)) print "감사를 받은 위임 [QD] 문장이 두 [QD] 줄 뒤가 아님" }'
}

# check_ah_dlg_wf <workflow 템플릿> → 진행 루프의 위임 경로 단락과 이슈 완료 시 1단계의 위임 항목 (0건이면 통과)
check_ah_dlg_wf() {
  need_all "$(loop_section "$1" | awk -v h="${DW_WF_TEXT[0]}" 'index($0, h) == 1')" 'workflow 위임 경로 단락' "${AHG_WF[@]}"
  need_all "$(dw_done_step "$1" 1 | grep -F -- "${DW_PTR_DONE1[0]}")" 'workflow 이슈 완료 시 1단계의 위임 경로' "${AHG_PTR_DONE1[@]}"
}

# check_ah_dlg_stop <파일> → 함께 적용·멈춘 뒤의 감사 값, 중단 조건·완료 확인의 결정·중단 뒤·위임을 멈춘 뒤의 가리키는 문장 (0건이면 통과)
check_ah_dlg_stop() {
  check_ah_dlg_item "$1"
  md_subs "$(ah_item "$1" "$AH_HEAD_DLG")" "${AHG_STOP_SUB[@]}"
  need_all "$(dl_item "$1" "$DS_STOP_HEAD" | head -1)" '중단 조건 첫 행' "${AHG_PTR_STOP[@]}"
  need_all "$(dl_item "$1" "$DW_DECIDE_HEAD")" '완료 확인의 결정' "${AHG_PTR_QD[@]}"
  need_all "$(dl_item "$1" "$DS_AFTER_HEAD" | head -1)" '중단 뒤 첫 행' "${AHG_PTR_AFTER[@]}"
  need_all "$(dl_item "$1" "$DS_AFTER_HEAD" | item_block "$AHG_ASK_HEAD")" '중단 뒤의 아직 이르지 않은 단계' "${AHG_ASK[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_REC" | item_block "$MDU_STOP_HEAD")" '위임을 멈춘 뒤' "${AHG_REC_STOP[@]}"
}

# 변형: 이 절의 위임 경로 항목만 다른 절로 이동, 멈추는 조건 앞으로 이동, 목록 밖 하위 항목 추가, 도구 이름 추가, 가리키는 문장의 자리 이동
ah_dlg_move() {
  local blk
  blk="$(ah_item "$SKILL" "$AH_HEAD_DLG")"
  MV_BLK="$blk" awk -v l="$AH_HEAD_DLG" -v to="$1" '/^## / { sec = ($0 == "## 감사 자동 호출") }
    index($0, to) == 1 && !d { print ENVIRON["MV_BLK"]; d = 1 }
    sec && index($0, l) == 1 { s = 1; next } s && /^  / { next } { s = 0; print }' "$SKILL"
}
# ah_dlg_sent_move <문장> <옮길 행 머리> → 그 문장을 지우고 옮길 행 끝에 붙인 사본
ah_dlg_sent_move() {
  L="$1" T="$2" awk 'BEGIN { l = ENVIRON["L"]; t = ENVIRON["T"] } { while ((i = index($0, l))) $0 = substr($0, 1, i - 1) substr($0, i + length(l)) }
    index($0, t) == 1 && !d { $0 = $0 " " l "."; d = 1 } { print }' "$SKILL"
}
ah_dlg_move '## 옵션' > "$sandbox/ah4-out.md"
ah_dlg_move "$AH_HEAD_STOP" > "$sandbox/ah4-order.md"
add_after '  - 멈춘 뒤의 감사 값: ' '  - 재승인: 드래프트 PR 앞에서 승인을 다시 받는다.' > "$sandbox/ah4-extra.md"
sub_literal "$SKILL" "${AHG_CALL_SUB[0]#*|}" "${AHG_CALL_SUB[0]#*|}. 예: Codex" > "$sandbox/ah4-tool.md"
ah_dlg_sent_move "${AHG_MODE[1]}" '  - 열린 결정: ' > "$sandbox/ah4-mode-moved.md"
ah_dlg_sent_move "${AHG_PTR_SKIP[0]}" "$DW_CMT_HEAD" > "$sandbox/ah4-skip-moved.md"
ah_dlg_sent_move "${AHG_PTR_ENTRY[0]}" "$DW_CMT_HEAD" > "$sandbox/ah4-entry-moved.md"
ah_dlg_sent_move "${AHG_PTR_STOP[0]}" "$DS_SPEC_HEAD" > "$sandbox/ah4-stop-moved.md"
drop_literal "$SKILL" "$AHG_ASK_COND" > "$sandbox/ah4-ask-old.md"
drop_literal "$SKILL" "$AHG_L1" > "$sandbox/ah4-no-l1.md"
sub_literal "$SKILL" "$AHG_QD_STOP" "$(printf '%s\n' "$AHG_QD_STOP" | sed 's/·`\[ND\]`//')" > "$sandbox/ah4-no-nd.md"
ah_dlg_sent_move "${AHG_PTR_QD[0]}" "$DW_CMT_HEAD" > "$sandbox/ah4-qd-moved.md"
for v in ah4-out ah4-order ah4-extra ah4-tool ah4-mode-moved ah4-skip-moved ah4-entry-moved ah4-stop-moved ah4-ask-old ah4-no-l1 ah4-no-nd ah4-qd-moved; do
  variant_differs "$SKILL" "$sandbox/$v.md" "감사 자동 호출 4 사전 점검: $v"
done

assert_structure check_ah_dlg_pick "$SKILL"                       pass "위임 감사 선택: 실제 SKILL.md 통과"
assert_structure check_ah_dlg_pick "$sandbox/ah4-out.md"          fail "위임 감사 선택: 위임 경로 항목의 다른 절 이동 격추"
assert_structure check_ah_dlg_pick "$sandbox/ah4-order.md"        fail "위임 감사 선택: 위임 경로 항목의 순서 변경 격추"
assert_structure check_ah_dlg_pick "$sandbox/ah4-extra.md"        fail "위임 감사 선택: 목록 밖 하위 항목 추가 격추"
assert_structure check_ah_dlg_pick "$sandbox/ah4-mode-moved.md"   fail "위임 감사 선택: L2·L3 위임 제안 문장의 열린 결정 이동 격추"
assert_structure check_ah_cmd      "$sandbox/ah4-tool.md"         fail "위임 감사 선택: 위임 경로 항목에 도구 이름 추가 격추"
drop_cases check_ah_dlg_pick '위임 감사 선택' "${AHG_TEXT[@]}" "${AHG_MODE[@]}" "${AHG_SCOPE[@]}" "${AHG_STOPINFO[@]}" "${AHG_NOLINE[@]}" "${AHG_KEEP[@]}"
assert_structure check_ah_dlg_pick "$sandbox/ah4-ask-old.md"      fail "위임 감사 선택: 중단 뒤의 질의 조건을 지운 옛 문장 격추"
md_sub_cases check_ah_dlg_pick '위임 감사 선택' "${AHG_PICK_SUB[@]}"

assert_structure check_ah_dlg_call "$SKILL"                       pass "위임 자동 호출: 실제 SKILL.md 통과"
assert_structure check_ah_dlg_call "$sandbox/ah4-out.md"          fail "위임 자동 호출: 위임 경로 항목의 다른 절 이동 격추"
assert_structure check_ah_dlg_call "$sandbox/ah4-skip-moved.md"   fail "위임 자동 호출: 교차 감사 생략 문장의 이슈 댓글과 정리 이동 격추"
drop_cases check_ah_dlg_call '위임 자동 호출' "${AHG_PTR_PLAN[@]}" "${AHG_PTR_SKIP[@]}" "${AHG_PTR_VERIFY[@]}"
md_sub_cases check_ah_dlg_call '위임 자동 호출' "${AHG_CALL_SUB[@]}"
assert_structure check_ah_dlg_call_tpl "$SUMMARY_TPL" pass "위임 자동 호출: 실제 summary 템플릿 통과"
ah_final_cell_cases check_ah_dlg_call_tpl '위임 자동 호출 summary' 3 '모델 칸' "${AHG_CELL_MODEL[@]}"
ah_final_cell_cases check_ah_dlg_call_tpl '위임 자동 호출 summary' 4 'effort 칸' "${AHG_CELL_EFFORT[@]}"

assert_structure check_ah_dlg_done "$SKILL"                       pass "위임 자동 마무리: 실제 SKILL.md 통과"
assert_structure check_ah_dlg_done "$sandbox/ah4-out.md"          fail "위임 자동 마무리: 위임 경로 항목의 다른 절 이동 격추"
assert_structure check_ah_dlg_done "$sandbox/ah4-entry-moved.md"  fail "위임 자동 마무리: Task N 진입 문장의 이슈 댓글과 정리 이동 격추"
drop_cases check_ah_dlg_done '위임 자동 마무리' "${AHG_PTR_DECIDE[@]}" "${AHG_PTR_ENTRY[@]}" "${AHG_PTR_JUDGE[@]}" "${AHG_PTR_FINISH[@]}" \
  "${AHG_PTR_CLEAN[@]}" "${AHG_PTR_DONE1[@]}"
md_sub_cases check_ah_dlg_done '위임 자동 마무리' "${AHG_DONE_SUB[@]}"
assert_structure check_ah_dlg_plan "$TEMPLATE" pass "위임 자동 마무리: 실제 plan 템플릿 통과"
tpl_drop_cases check_ah_dlg_plan '위임 자동 마무리 plan' "$TEMPLATE" "${AHG_PLAN_CHECK[@]}" "${AHG_PLAN_AC[@]}" "$AHG_PLAN_QD"
assert_structure check_ah_dlg_wf "$WORKFLOW_TPL" pass "위임 자동 마무리: 실제 workflow 템플릿 통과"
tpl_drop_cases check_ah_dlg_wf '위임 자동 마무리 workflow' "$WORKFLOW_TPL" "${AHG_WF[@]}" "${AHG_PTR_DONE1[@]}"

assert_structure check_ah_dlg_stop "$SKILL"                       pass "위임 자동 멈춤: 실제 SKILL.md 통과"
assert_structure check_ah_dlg_stop "$sandbox/ah4-out.md"          fail "위임 자동 멈춤: 위임 경로 항목의 다른 절 이동 격추"
assert_structure check_ah_dlg_stop "$sandbox/ah4-stop-moved.md"   fail "위임 자동 멈춤: 함께 적용 문장의 구체화 결정 이동 격추"
assert_structure check_ah_dlg_stop "$sandbox/ah4-qd-moved.md"     fail "위임 자동 멈춤: 완료 확인의 결정의 중단 유지 문장의 이슈 댓글과 정리 이동 격추"
assert_structure check_ah_dlg_stop "$sandbox/ah4-no-nd.md"        fail "위임 자동 멈춤: 함께 적용의 [ND] 줄 삭제 격추"
assert_structure check_ah_dlg_stop "$sandbox/ah4-ask-old.md"      fail "위임 자동 멈춤: 중단 뒤의 질의 조건을 지운 옛 문장 격추"
assert_structure check_ah_dlg_stop "$sandbox/ah4-no-l1.md"        fail "위임 자동 멈춤: 위임을 멈춘 뒤의 L1 한정 삭제 격추"
drop_cases check_ah_dlg_stop '위임 자동 멈춤' "${AHG_PTR_STOP[@]}" "${AHG_PTR_QD[@]}" "${AHG_PTR_AFTER[@]}" "${AHG_REC_STOP[@]}"
md_sub_cases check_ah_dlg_stop '위임 자동 멈춤' "${AHG_STOP_SUB[@]}"

# --- 세지 않는 변경 통일 (issue #183) -------------------------------------------------------
#
# 세지 않는 변경은 `### 구현 검증`의 `바뀌었는지의 판별` 한 곳에서 다섯으로 정하고, 자체 검증 이슈의 `Task N 진입`과
# `들어가기 전 판별`은 목록을 되풀이하지 않고 그 자리를 가리킨다(D2, D6). 비교하지 못하면 바뀐 것으로 본다(D8).
# 마무리 문서는 디렉토리로 적을 수 있되 구현·테스트 파일과 일반 Task의 문서는 센다(D10). plan 템플릿 Task N 주석이 같은 경계를 안내한다.
# 목록의 나머지 문구와 행 삭제 격추는 위 check_impl_verify·check_workflow_iv 가 맡는다.

SU_NAMES='이슈 작업 기록|마무리 문서|체크박스|`확인` 칸|`이관` 줄|'
SU_FAIL='기준 커밋을 찾을 수 없거나 비교 명령이 실패해도 바뀐 것으로 본다'
SU_DOC=('파일 이름을 직접 적은 문서는 plan 일반 Task가 고친다고 적었어도 세지 않는다'
        '디렉토리로 적으면 그 아래 문서도 세지 않되, 구현·테스트 파일과 plan 일반 Task가 고친다고 적은 문서는 센다')
SU_PTR='`### 구현 검증`의 `바뀌었는지의 판별`'
SU_TPL=('경로는 디렉토리 단위로 적어도 된다'
        '파일 이름을 직접 적은 문서는 일반 Task가 고친다고 적었어도 세지 않는다'
        '디렉토리로 적으면 그 아래 문서도 세지 않되, 구현·테스트 파일과 일반 Task가 고친다고 적은 문서는 센다')

# check_skip_unify <파일> → 다섯의 정의와 그 정의를 쓰는 자리 (0건이면 통과)
check_skip_unify() {
  local c it p
  c="$(loop_part "$1" '구현 검증' | item_block '- **바뀌었는지의 판별**: ')"
  need_all "$(printf '%s\n' "$c" | head -1)" '판별 첫 행' '세지 않는 변경은 이 다섯이 전부다' "$SU_FAIL"
  md_same "$(printf '%s\n' "$c" | item_names)" "$SU_NAMES" '세지 않는 변경 목록'
  need_all "$(printf '%s\n' "$c" | item_block '  - 마무리 문서: ')" '마무리 문서' "${SU_DOC[@]}"
  need_all "$(printf '%s\n' "$c" | item_block '  - `이관` 줄: ')" '이관 줄' '`이관`을 적으려고 더한 `[ND]` 줄이다' \
    '(삭제, 내용 변경, `이관` 없는 추가)은 판정 기준이 바뀐 것으로 센다'
  it="$(md_item "$1" "$MD_HEAD_SELF" | item_block '  - Task N 진입: ')"
  need_all "$it" 'Task N 진입' "$SU_PTR"
  for p in '이슈 작업 기록' '마무리 문서' '체크박스' '`이관`을 적으려고'; do
    ! printf '%s\n' "$it" | grep -F -- "$p" > /dev/null || echo "Task N 진입이 목록을 되풀이함 [$p]"
  done
  need_all "$(loop_part "$1" '마무리' | item_block '- **들어가기 전 판별**: ')" '들어가기 전 판별' "세지 않는 변경은 이 이슈도 ${SU_PTR}에 적힌 목록만 쓴다"
}

# check_skip_unify_plan <plan 템플릿> → Task N 고정 블록 주석의 디렉토리 단위 안내와 경계 (0건이면 통과)
check_skip_unify_plan() {
  need_all "$(awk '/^### Task N/ { s = 1 } s && /^<!--$/ { c = 1; next } c && /^-->$/ { exit } c' "$1")" 'Task N 주석' "${SU_TPL[@]}"
}

# 변형: 목록 추가·행 삭제, `[ND]` 줄 되돌리기, 디렉토리 경계 되돌리기, 가리키는 자리에 옛 목록 되돌리기
add_after '  - `이관` 줄: ' '  - 문서 파일: `.md` 파일의 변경이다.' > "$sandbox/su-extra.md"
drop_row '  - `이관` 줄: ' > "$sandbox/su-less.md"
sed '/^  - 마무리 문서: /s/세지 않되, 구현.*센다\./세지 않는다./' "$SKILL" > "$sandbox/su-dir-all.md"
sed '/^  - 마무리 문서: /s/적었어도 세지 않는다/적었으면 센다/' "$SKILL" > "$sandbox/su-file-count.md"
SU_OLD='세지 않는 변경은 `### 구현 검증`의 이슈 작업 기록·마무리 문서·체크박스, `테스트 계획`의 `확인` 칸만 바뀐 것, `이관`을 적으려고 더한 `[ND]` 줄이 전부다. '
O="$SU_OLD" awk 'index($0, "  - Task N 진입: ") == 1 { l = "  - Task N 진입: "; $0 = l ENVIRON["O"] substr($0, length(l) + 1) } { print }' "$SKILL" > "$sandbox/su-two-lists.md"
for v in su-extra su-less su-dir-all su-file-count su-two-lists; do variant_differs "$SKILL" "$sandbox/$v.md" "세지 않는 변경 통일 사전 점검: $v"; done

assert_structure check_skip_unify "$SKILL"                     pass "세지 않는 변경 통일: 실제 SKILL.md 통과"
assert_structure check_skip_unify "$sandbox/su-extra.md"       fail "세지 않는 변경 통일: 목록에 문서 파일 추가 격추"
assert_structure check_skip_unify "$sandbox/su-less.md"        fail "세지 않는 변경 통일: 목록에서 이관 줄 삭제 격추"
assert_structure check_skip_unify "$sandbox/iv-nd-all.md"      fail "세지 않는 변경 통일: [ND] 줄 변경 전체를 세지 않는 되돌리기 격추"
assert_structure check_skip_unify "$sandbox/iv-nd-del.md"      fail "세지 않는 변경 통일: [ND] 줄 삭제를 세지 않는 되돌리기 격추"
assert_structure check_skip_unify "$sandbox/su-dir-all.md"     fail "세지 않는 변경 통일: 디렉토리 아래의 구현·테스트 파일까지 세지 않는 완화 격추"
assert_structure check_skip_unify "$sandbox/su-file-count.md"  fail "세지 않는 변경 통일: 이름을 직접 적은 문서를 세는 변경 격추"
assert_structure check_skip_unify "$sandbox/su-two-lists.md"   fail "세지 않는 변경 통일: Task N 진입에 목록 되풀이 격추"
drop_cases check_skip_unify '세지 않는 변경 통일' "$SU_FAIL" "${SU_DOC[@]}" "$SU_PTR"
assert_structure check_skip_unify_plan "$TEMPLATE" pass "세지 않는 변경 통일: 실제 plan 템플릿 통과"
tpl_drop_cases check_skip_unify_plan '세지 않는 변경 통일 plan 템플릿' "$TEMPLATE" "${SU_TPL[@]}"

# --- 정리의 검증 뒤 변경 (issue #183) -------------------------------------------------------
#
# 교차 감사 이슈의 `--clear`는 마지막 교차 감사 뒤의 변경을 판별해 미완료 항목으로 보여 준다(AC4, D1). 비교하지 못해도 미완료다(D8).
# 규칙은 `재개와 정리`의 `정리` 한 곳에 두고 세지 않는 변경은 `바뀌었는지의 판별`을 가리킨다. `--clear` 1단계는 그 자리를 가리킨다.
# 하위 항목에 예외를 덧붙이는 것은 문장 수로 막는다.

CK_HEAD='    - 교차 감사 이슈: '
CK_TEXT=('`진행 경로`가 `위임`이 아니고 구현 값이 `수행`인 이슈다'
         '감사 모델 기록이 있어도 마지막 교차 감사 뒤의 변경을 본다'
         'summary `루프 기록`의 `구현 검증 커밋` 칸에서 가장 최근 값을 기준 커밋으로 삼아 `### 구현 검증`의 `바뀌었는지의 판별`대로 판별한다'
         '바뀌었으면 바뀐 파일을 미완료 항목으로 보여 준다'
         '그 칸에 값이 없거나 `(미커밋 포함)`이 있거나, 기준 커밋을 찾을 수 없거나 비교 명령이 실패하면 그 이유를 미완료 항목으로 보여 준다'
         '`--clear`는 기록을 비우지 않고, 구현 검증을 다시 받아야 한다고 알린다')
CK_STEP='남은 AC와 검증 뒤 변경은 `## 진행 방식`의 `재개와 정리`에 있는 `정리`대로 본다'

# sent_count <내용> <자리 이름> <기대 수> → `다.`로 끝나는 문장 수가 다르면 위반 1줄
sent_count() { printf '%s\n' "$1" | awk -F'다\\.' -v w="$2" -v e="$3" 'NF { n += NF - 1 } END { if (n + 0 != e) print w "의 문장 " n + 0 "개 (기대 " e "개)" }'; }

# check_clean_changed <파일> → `정리`의 교차 감사 이슈 항목과 `--clear` 1단계의 연결 문장 (0건이면 통과)
check_clean_changed() {
  local c it
  c="$(md_item "$1" "$MD_HEAD_BACK" | item_block '  - 정리: ')"
  need_one "$c" '정리' "$CK_HEAD"
  it="$(printf '%s\n' "$c" | item_block "$CK_HEAD")"
  need_all "$it" '정리의 교차 감사 이슈' "${CK_TEXT[@]}"
  sent_count "$it" '정리의 교차 감사 이슈' "${#CK_TEXT[@]}"
  need_all "$(opt_step "$1" --clear 1)" '--clear 1단계' "$CK_STEP"
}

# 변형: 항목의 자리 이동, 예외 추가, 대상·기록 처리·비교 실패의 뜻 바꾸기, 연결 문장의 다른 단계 이동
move_item "$CK_HEAD" '  - 고른 기록이 없는 이슈: ' > "$sandbox/ck-resume.md"
O="$CK_HEAD" awk 'index($0, ENVIRON["O"]) == 1 { $0 = $0 " 바뀐 파일이 적으면 완료로 본다." } { print }' "$SKILL" > "$sandbox/ck-extra.md"
sub_literal "$SKILL" "${CK_TEXT[0]}" '`진행 경로`가 `위임`이고 구현 값이 `수행`인 이슈다' > "$sandbox/ck-dlg.md"
sub_literal "$SKILL" "${CK_TEXT[5]}" '`--clear`는 감사 모델 기록을 비우고, 구현 검증을 다시 받아야 한다고 알린다' > "$sandbox/ck-erase.md"
sub_literal "$SKILL" "${CK_TEXT[4]}" '그 칸에 값이 없거나 비교 명령이 실패하면 판별하지 않고 완료로 본다' > "$sandbox/ck-pass.md"
drop_literal "$SKILL" "${CK_STEP}." | S="$CK_STEP" awk '/^### `--clear`$/ { f = 1 } { print } f && /^  2\. / { print "     " ENVIRON["S"] "."; f = 0 }' > "$sandbox/ck-step2.md"
for v in ck-resume ck-extra ck-dlg ck-erase ck-pass ck-step2; do variant_differs "$SKILL" "$sandbox/$v.md" "정리의 검증 뒤 변경 사전 점검: $v"; done

assert_structure check_clean_changed "$SKILL"                 pass "정리의 검증 뒤 변경: 실제 SKILL.md 통과"
assert_structure check_clean_changed "$sandbox/ck-resume.md"  fail "정리의 검증 뒤 변경: 교차 감사 이슈 항목의 정리 밖 이동 격추"
assert_structure check_clean_changed "$sandbox/ck-extra.md"   fail "정리의 검증 뒤 변경: 바뀐 파일이 적으면 완료로 보는 예외 추가 격추"
assert_structure check_clean_changed "$sandbox/ck-dlg.md"     fail "정리의 검증 뒤 변경: 대상을 위임 이슈로 뒤집기 격추"
assert_structure check_clean_changed "$sandbox/ck-erase.md"   fail "정리의 검증 뒤 변경: 감사 모델 기록을 비우는 변경 격추"
assert_structure check_clean_changed "$sandbox/ck-pass.md"    fail "정리의 검증 뒤 변경: 비교하지 못한 이슈를 완료로 보는 완화 격추"
assert_structure check_clean_changed "$sandbox/ck-step2.md"   fail "정리의 검증 뒤 변경: 연결 문장의 --clear 2단계 이동 격추"
drop_cases check_clean_changed '정리의 검증 뒤 변경' "$CK_HEAD" "${CK_TEXT[@]}" "$CK_STEP" \
  '그 칸에 값이 없거나' '`(미커밋 포함)`이 있거나' '기준 커밋을 찾을 수 없거나' '비교 명령이 실패하면'

# --- 이슈 완료 시의 검증 뒤 변경 (issue #183) -------------------------------------------------
#
# `--clear` 없이 `## 이슈 완료 시`만 따라도 같은 판별을 한다(AC5, D7). SKILL.md와 workflow 템플릿의 1단계는 규칙을 되풀이하지 않고
# `정리`를 가리킨다. 이슈의 종류를 가려 적으면 `정리`와 범위가 갈리므로 문장 수도 견준다.

CD_HEAD='   - **남은 AC와 검증 뒤 변경**: '
CD_SAME='`## 진행 방식`의 `재개와 정리`에 있는 `정리`와 같은 기준으로 본다'
CD_TEXT=('감사 모델이나 `생략` 기록이 있어도' '걸린 항목은 미완료 항목으로 보여 주고 계속할지 묻는다')

# check_done_changed <파일> <연결 문구> → `## 이슈 완료 시` 1단계의 항목 (0건이면 통과)
check_done_changed() {
  local s it
  s="$(dw_done_step "$1" 1)"
  need_one "$s" '이슈 완료 시 1단계' "$CD_HEAD"
  it="$(printf '%s\n' "$s" | item_block "$CD_HEAD")"
  need_all "$it" '남은 AC와 검증 뒤 변경' "$2" "${CD_TEXT[@]}"
  sent_count "$it" '남은 AC와 검증 뒤 변경' 2
}
check_done_changed_skill() { check_done_changed "$1" "$CD_SAME"; }
check_done_changed_wf() { check_done_changed "$1" "issue-work SKILL.md $CD_SAME"; }

# 변형: 항목의 3단계 이동, 자체 검증 이슈에만 한정하는 문장 추가
move_item "$CD_HEAD" '   - **원장 해소 기재**: ' > "$sandbox/cd-step3.md"
O="$CD_HEAD" awk 'index($0, ENVIRON["O"]) == 1 { $0 = $0 " 교차 감사를 받은 이슈는 보지 않는다." } { print }' "$SKILL" > "$sandbox/cd-extra.md"
O="$CD_HEAD" awk 'index($0, ENVIRON["O"]) == 1 { $0 = $0 " 교차 감사를 받은 이슈는 보지 않는다." } { print }' "$WORKFLOW_TPL" > "$sandbox/cd-wf-extra.md"
for v in cd-step3 cd-extra; do variant_differs "$SKILL" "$sandbox/$v.md" "이슈 완료 시의 검증 뒤 변경 사전 점검: $v"; done
variant_differs "$WORKFLOW_TPL" "$sandbox/cd-wf-extra.md" "이슈 완료 시의 검증 뒤 변경 사전 점검: cd-wf-extra"

assert_structure check_done_changed_skill "$SKILL"                pass "이슈 완료 시의 검증 뒤 변경: 실제 SKILL.md 통과"
assert_structure check_done_changed_skill "$sandbox/cd-step3.md"  fail "이슈 완료 시의 검증 뒤 변경: 항목의 3단계 이동 격추"
assert_structure check_done_changed_skill "$sandbox/cd-extra.md"  fail "이슈 완료 시의 검증 뒤 변경: 교차 감사 이슈를 빼는 예외 추가 격추"
drop_cases check_done_changed_skill '이슈 완료 시의 검증 뒤 변경' "$CD_HEAD" "$CD_SAME" "${CD_TEXT[@]}"
assert_structure check_done_changed_wf "$WORKFLOW_TPL"               pass "이슈 완료 시의 검증 뒤 변경: 실제 workflow 템플릿 통과"
assert_structure check_done_changed_wf "$sandbox/cd-wf-extra.md"     fail "이슈 완료 시의 검증 뒤 변경: workflow 템플릿의 교차 감사 이슈를 빼는 예외 추가 격추"
tpl_drop_cases check_done_changed_wf '이슈 완료 시의 검증 뒤 변경 workflow 템플릿' "$WORKFLOW_TPL" "$CD_HEAD" "issue-work SKILL.md $CD_SAME" "${CD_TEXT[@]}"

# --- 위임 판정 뒤 변경 (issue #183) -----------------------------------------------------------
#
# 감사를 생략한 위임(L1)은 `위임 실행` 커밋 뒤의 변경을 git-pr을 부르기 전에 찾아 한 번 다시 실행하고, 실패하면 판정 실패로 멈춘다(AC2, D3~D5).
# 규칙은 `## 위임 경로`의 `판정 뒤 변경` 한 곳에 두고 다른 자리는 그 항목을 가리킨다. 비교하지 못할 때는 D8, 병합과 다른 변경은 D9,
# 새 자동 커밋 두 곳의 안전장치는 D13이다. 기준 커밋이 있든 없든 HEAD와도 견줘 이 이슈가 만들지 않은 미커밋 변경을 찾는다(계획 감사 2차 F-10,
# 최종 감사 1차 F-1). `--clear` 없이 `## 이슈 완료 시`만 따르는 위임 이슈는 판별만 한다(최종 감사 1차 F-4).
# 하위 항목에 예외를 덧붙이는 것은 문장 수로 막는다. SHA 갱신의 이유와 plan 템플릿은 아래 `세지 않는 변경 통일:` 묶음이 맡는다.

PJ_HEAD='- **판정 뒤 변경**: '
PJ_TEXT=('위임 경로는 `위임 실행`을 적은 뒤의 변경을 git-pr을 부르기 전에 아래대로 다룬다')
PJ_NAMES='회귀 뒤 기록|판별|비교하지 못할 때|다시 실행|실패|커밋 방법|다른 변경|멈춘 뒤의 기록|감사를 받은 위임|마무리가 아닌 정리|'
PJ_ONCE='`테스트 계획`의 모든 `[D]` 줄을 그 커밋에서 한 번 실행한다'
PJ_ONLY='summary `루프 기록`의 `결정`이 `마무리`인 이슈만'
PJ_NOBASE='줄의 기준 커밋이 하나라도 없으면(`git cat-file -e '"'<SHA>^{commit}'"'` 실패) 바뀐 것으로 보고 다시 실행한다'
PJ_CMDFAIL='커밋은 있는데 비교 명령이 실패하면 `중단 조건`의 결정 필요로 멈춘다'
PJ_FAIL='다시 실행에서 한 줄이라도 실패하면 고쳐서 또 실행하지 않고 `중단 조건`의 판정 실패로 멈춘다'
PJ_FOREIGN='이 이슈가 만들지 않은 것이 있거나 출처를 가릴 수 없으면 커밋하지도 실행하지도 않고 `중단 조건`의 결정 필요로 멈춘다'
PJ_HEADDIFF='기준 커밋과 같은 내용으로 되돌린 파일은 앞의 비교에 나오지 않으므로, 기준 커밋이 있든 없든 HEAD와 작업 트리의 차이(`'"$IV_DIFF_CMD"' HEAD`와 `git ls-files --others --exclude-standard`)에서도 세지 않는 변경 밖의 파일을 똑같이 본다'
PJ_MERGED='이미 커밋된 변경은 여기에 들지 않는다'
PJ_SUB=('  - 회귀 뒤 기록: |Task N 전체 회귀를 실행하기 전에 이 이슈가 만든 구현과 spec·plan의 미커밋 변경을 아래 `커밋 방법`으로 커밋한다'
        "  - 판별: |${PJ_ONLY} "'`--clear`의 완료 확인에서 archive로 옮기기 전에 한다'
        '  - 판별: |줄마다 `위임 실행` 커밋과 작업 트리를 `### 구현 검증`의 `바뀌었는지의 판별`과 같은 기준으로 견준다'
        '  - 판별: |세지 않는 변경만 있으면 다시 실행하지 않고 정리를 이어 간다'
        "  - 비교하지 못할 때: |${PJ_NOBASE}"
        "  - 비교하지 못할 때: |${PJ_CMDFAIL}"
        '  - 다시 실행: |바뀌었으면 이 이슈가 만든 미커밋 변경을 `커밋 방법`으로 커밋하고'
        "  - 다시 실행: |${PJ_ONCE}"
        '  - 다시 실행: |커밋할 것이 없으면(이미 커밋된 병합 등) 지금 HEAD에서 실행한다'
        '  - 다시 실행: |모두 통과하면 `위임 실행` SHA를 실행한 커밋으로 고치고 정리를 이어 간다'
        "  - 실패: |${PJ_FAIL}"
        '  - 커밋 방법: |회귀 전 커밋과 다시 실행 전 커밋은 `## 감사 자동 호출`의 `커밋 방법`대로 한다'
        '  - 커밋 방법: |커밋 직전에 대상 파일마다 HEAD와 다른 인덱스 내용과 작업 트리 내용을 이 이슈가 만든 변경과 견준다'
        '  - 다른 변경: |회귀 전이나 다시 실행 전에, 커밋할 파일이나 `위임 실행` 커밋 뒤에 바뀐 것으로 센 파일의 미커밋 변경 가운데'
        "  - 다른 변경: |${PJ_FOREIGN}"
        "  - 다른 변경: |${PJ_HEADDIFF}"
        "  - 다른 변경: |${PJ_MERGED}"
        '  - 멈춘 뒤의 기록: |회귀 전이나 정리에서 멈추면 이유와 관계없이 archive로 옮기지 않고, spec에서 체크한 AC의 체크를 지우고, `생략`과 `루프 기록`을 `교차 감사 생략`대로 고친다'
        '  - 감사를 받은 위임: |최종 감사를 자동 호출한 이슈는 위의 커밋과 다시 실행을 하지 않고, 같은 자리에서 `## 감사 자동 호출`의 `진입 판별`을 다시 한다'
        '  - 감사를 받은 위임: |비교하지 못할 때와 멈춘 뒤의 기록도 그 항목을 따른다'
        '  - 마무리가 아닌 정리: |`결정`이 `마무리`가 아닌 이슈의 `--clear`(중단·종료)에서는 커밋, 다시 실행, `진입 판별`을 하지 않는다'
        '  - 마무리가 아닌 정리: |`--clear` 1단계대로 미완료 항목을 보여 주고 계속할지 묻는다')
# 하위 항목별 문장 수: `<이름>|<수>`. 문장을 더하려면 위 목록에도 더한다.
PJ_COUNT=('회귀 뒤 기록|3' '판별|3' '비교하지 못할 때|2' '실패|1' '커밋 방법|2' '다른 변경|3' '멈춘 뒤의 기록|2' '감사를 받은 위임|2' '마무리가 아닌 정리|2')
PJ_PTR_AUDIT='`판정 뒤 변경`의 다시 실행이 실패하거나 그 항목의 다른 이유로 멈춰도 같다'
PJ_PTR_FAIL='`판정 뒤 변경`의 다시 실행이 실패해도 같다'
PJ_CLEAN_HEAD='    - 위임 이슈: '
PJ_CLEAN=('`진행 경로`가 `위임`인 이슈다'
          '구현 값이 `생략`이면 `위임 실행` 커밋 뒤의 변경을 `## 위임 경로`의 `판정 뒤 변경`대로 다룬다'
          '구현 값이 `수행`이면 `구현 검증 커밋` 칸의 가장 최근 값 뒤의 변경을 `## 감사 자동 호출`의 `진입 판별`대로 다룬다'
          '구현 값이 `수행`이고 `결정`이 `마무리`인 이슈의 `--clear`는 바뀐 파일이나 비교하지 못한 이유를 미완료 항목으로 보여 주고, 계속할지 묻지 않고 `진입 판별`의 처리를 한다'
          '`--clear` 없이 `## 이슈 완료 시`만 따를 때는 같은 기준 커밋으로 `### 구현 검증`의 `바뀌었는지의 판별`만 하고, 바뀐 파일이나 비교하지 못한 이유를 미완료 항목으로 보여 준다'
          '이때는 커밋, 다시 실행, 다음 회차 전환을 하지 않는다')

# check_dlg_changed <파일> → 판정 뒤 변경 항목의 자리·하위 목록·문구·문장 수와 가리키는 자리 셋 (0건이면 통과)
check_dlg_changed() {
  local it c e
  dw_need "$1" "$PJ_HEAD" '판정 뒤 변경 항목' "${PJ_TEXT[@]}"
  dl_section "$1" | J="$DW_JUDGE_HEAD" P="$PJ_HEAD" awk '/^- \*\*/ { if (prev && index($0, ENVIRON["P"]) != 1) print "판정 뒤 변경이 AC 판정 기록 바로 뒤가 아님"; prev = (index($0, ENVIRON["J"]) == 1) }'
  it="$(dl_item "$1" "$PJ_HEAD")"
  ds_subs "$it" '판정 뒤 변경' "$PJ_NAMES" "${PJ_SUB[@]}"
  for e in "${PJ_COUNT[@]}"; do sent_count "$(printf '%s\n' "$it" | item_block "  - ${e%%|*}: ")" "${e%%|*}" "${e#*|}"; done
  need_all "$(dl_item "$1" "$DW_AUDIT_HEAD")" '교차 감사 생략' "$PJ_PTR_AUDIT"
  need_all "$(dl_item "$1" "$DS_FAIL_HEAD" | item_block '  - Task N 전체 회귀: ')" 'AC 판정 실패의 Task N 전체 회귀' "$PJ_PTR_FAIL"
  c="$(md_item "$1" "$MD_HEAD_BACK" | item_block '  - 정리: ')"
  need_one "$c" '정리' "$PJ_CLEAN_HEAD"
  c="$(printf '%s\n' "$c" | item_block "$PJ_CLEAN_HEAD")"
  need_all "$c" '정리의 위임 이슈' "${PJ_CLEAN[@]}"
  sent_count "$c" '정리의 위임 이슈' "${#PJ_CLEAN[@]}"
}

# 변형: 항목 이동, 목록 밖 하위 항목과 예외 추가, 횟수·시점·대상·비교 실패·다른 변경의 뜻 바꾸기
move_item "$PJ_HEAD" '## 이슈 완료 시' > "$sandbox/pj-out.md"
move_item "$PJ_HEAD" "$DS_STOP_HEAD" > "$sandbox/pj-order.md"
add_after '  - 마무리가 아닌 정리: ' '  - 작은 변경: 바뀐 줄이 적으면 다시 실행하지 않는다.' > "$sandbox/pj-extra.md"
sub_literal "$SKILL" "$PJ_ONCE" '`테스트 계획`의 모든 `[D]` 줄을 그 커밋에서 통과할 때까지 실행한다' > "$sandbox/pj-loop.md"
sub_literal "$SKILL" "$PJ_FAIL" '다시 실행에서 한 줄이라도 실패하면 고쳐서 한 번 더 실행하고, 그래도 실패하면 `중단 조건`의 판정 실패로 멈춘다' > "$sandbox/pj-twice.md"
sub_literal "$SKILL" "${PJ_TEXT[0]}" '위임 경로는 `위임 실행`을 적은 뒤의 변경을 git-pr이 PR을 만든 뒤에 아래대로 다룬다' > "$sandbox/pj-after-pr.md"
sub_literal "$SKILL" "$PJ_ONLY" '모든 이슈를' > "$sandbox/pj-any.md"
sub_literal "$SKILL" "$PJ_NOBASE" '기준 커밋이 없는 줄은 바뀌지 않은 것으로 본다' > "$sandbox/pj-nobase.md"
sub_literal "$SKILL" "$PJ_CMDFAIL" '커밋은 있는데 비교 명령이 실패하면 다시 실행한다' > "$sandbox/pj-cmdfail.md"
sub_literal "$SKILL" "$PJ_FOREIGN" '이 이슈가 만들지 않은 것이 있으면 그 파일을 빼고 커밋한 뒤 실행한다' > "$sandbox/pj-foreign.md"
sub_literal "$SKILL" "$PJ_MERGED" '이미 커밋된 변경도 여기에 든다' > "$sandbox/pj-merged.md"
H='  - 다른 변경: ' awk 'index($0, ENVIRON["H"]) == 1 { $0 = $0 " 테스트 파일이 아니면 이어 간다." } { print }' "$SKILL" > "$sandbox/pj-except.md"
sub_literal "$SKILL" "${PJ_CLEAN[1]}" '구현 값이 `생략`이면 바뀐 파일을 미완료 항목으로 보여 준다' > "$sandbox/pj-clean.md"
for v in pj-out pj-order pj-extra pj-loop pj-twice pj-after-pr pj-any pj-nobase pj-cmdfail pj-foreign pj-merged pj-except pj-clean; do
  variant_differs "$SKILL" "$sandbox/$v.md" "위임 판정 뒤 변경 사전 점검: $v"
done

assert_structure check_dlg_changed "$SKILL"                  pass "위임 판정 뒤 변경: 실제 SKILL.md 통과"
assert_structure check_dlg_changed "$sandbox/pj-out.md"      fail "위임 판정 뒤 변경: 항목의 다른 절 이동 격추"
assert_structure check_dlg_changed "$sandbox/pj-order.md"    fail "위임 판정 뒤 변경: 항목의 중단 조건 앞 이동 격추"
assert_structure check_dlg_changed "$sandbox/pj-extra.md"    fail "위임 판정 뒤 변경: 작은 변경을 빼는 하위 항목 추가 격추"
assert_structure check_dlg_changed "$sandbox/pj-loop.md"     fail "위임 판정 뒤 변경: 통과할 때까지 실행하는 변경 격추"
assert_structure check_dlg_changed "$sandbox/pj-twice.md"    fail "위임 판정 뒤 변경: 실패하면 고쳐서 두 번 실행하는 변경 격추"
assert_structure check_dlg_changed "$sandbox/pj-after-pr.md" fail "위임 판정 뒤 변경: git-pr 뒤로 미루는 변경 격추"
assert_structure check_dlg_changed "$sandbox/pj-any.md"      fail "위임 판정 뒤 변경: 마무리가 아닌 이슈까지 판별하는 변경 격추"
assert_structure check_dlg_changed "$sandbox/pj-nobase.md"   fail "위임 판정 뒤 변경: 기준 커밋이 없는 줄을 바뀌지 않은 것으로 보는 완화 격추"
assert_structure check_dlg_changed "$sandbox/pj-cmdfail.md"  fail "위임 판정 뒤 변경: 비교 명령이 실패해도 다시 실행하는 변경 격추"
assert_structure check_dlg_changed "$sandbox/pj-foreign.md"  fail "위임 판정 뒤 변경: 다른 변경을 빼고 실행하는 완화 격추"
assert_structure check_dlg_changed "$sandbox/pj-merged.md"   fail "위임 판정 뒤 변경: 이미 커밋된 병합에서 멈추는 변경 격추"
assert_structure check_dlg_changed "$sandbox/pj-except.md"   fail "위임 판정 뒤 변경: 다른 변경 항목에 예외 추가 격추"
assert_structure check_dlg_changed "$sandbox/pj-clean.md"    fail "위임 판정 뒤 변경: 정리가 판정 뒤 변경을 가리키지 않는 변경 격추"
drop_cases check_dlg_changed '위임 판정 뒤 변경' "$PJ_HEAD" "${PJ_TEXT[@]}" "$PJ_PTR_AUDIT" "$PJ_PTR_FAIL" "$PJ_CLEAN_HEAD" "${PJ_CLEAN[@]}"
md_sub_cases check_dlg_changed '위임 판정 뒤 변경' "${PJ_SUB[@]}"

# --- 감사 위임의 판별 (issue #183) -------------------------------------------------------------
#
# 감사를 자동 호출한 위임(L2·L3)은 `진입 판별`을 정리에서도 다시 하고, 비교하지 못하면 결정 필요로 멈춘다(AC2, D5, D8).
# 정리는 AC를 체크한 뒤라, 다음 회차로 갈 때뿐 아니라 결정 필요로 멈출 때도 옮기지 않고 체크를 지운다(계획 감사 2차 F-9).

EJ_HEAD='  - 진입 판별: '
EJ_CLEAR='`결정`이 `마무리`인 이슈는 `--clear`의 완료 확인에서도 archive로 옮기기 전에 이 판별을 같은 기준으로 다시 한다'
EJ_BLIND='`구현 검증 커밋`에 값이 없거나 `(미커밋 포함)`이 있거나, 그 커밋을 찾을 수 없거나 비교 명령이 실패하면 바뀐 파일을 알 수 없으므로 다음 회차로 가지 않고 결정 필요로 멈춘다'
EJ_ENTRY='Task N에 들어갈 때도 같다'
EJ_UNCHECK='`--clear`에서 다음 회차로 가거나 결정 필요로 멈추면 archive로 옮기지 않고 spec에서 체크한 AC의 체크를 지운다'

# check_ah_changed <파일> → `진입 판별`의 새 문장 넷과 문장 수 (0건이면 통과)
check_ah_changed() {
  local it
  it="$(ah_item "$1" "$AH_HEAD_DLG" | item_block "$EJ_HEAD")"
  need_all "$it" '진입 판별' "$EJ_CLEAR" "$EJ_BLIND" "$EJ_ENTRY" "$EJ_UNCHECK"
  sent_count "$it" '진입 판별' 8
}

# 변형: 비교하지 못한 이슈의 다음 회차 이동, 마무리 한정 삭제, 체크 해제를 다음 회차로만 좁히기(F-9의 되돌리기), 예외 추가, 다른 하위 항목 이동
sub_literal "$SKILL" "$EJ_BLIND" '`구현 검증 커밋`에 값이 없거나 비교 명령이 실패하면 다음 회차로 가서 감사를 다시 받는다' > "$sandbox/ej-next.md"
sub_literal "$SKILL" "$EJ_CLEAR" '`--clear`의 완료 확인에서도 archive로 옮기기 전에 이 판별을 같은 기준으로 다시 한다' > "$sandbox/ej-any.md"
sub_literal "$SKILL" "$EJ_UNCHECK" '`--clear`에서 다음 회차로 가면 archive로 옮기지 않고 spec에서 체크한 AC의 체크를 지운다' > "$sandbox/ej-f9.md"
H="$EJ_HEAD" awk 'index($0, ENVIRON["H"]) == 1 { $0 = $0 " 바뀐 파일이 적으면 정리를 이어 간다." } { print }' "$SKILL" > "$sandbox/ej-except.md"
ah_dlg_sent_move "$EJ_CLEAR" '  - 정리의 완료 조건: ' > "$sandbox/ej-moved.md"
for v in ej-next ej-any ej-f9 ej-except ej-moved; do variant_differs "$SKILL" "$sandbox/$v.md" "감사 위임의 판별 사전 점검: $v"; done

assert_structure check_ah_changed "$SKILL"                pass "감사 위임의 판별: 실제 SKILL.md 통과"
assert_structure check_ah_changed "$sandbox/ej-next.md"   fail "감사 위임의 판별: 비교하지 못한 이슈를 다음 회차로 보내는 변경 격추"
assert_structure check_ah_changed "$sandbox/ej-any.md"    fail "감사 위임의 판별: 마무리인 이슈로 한정하지 않는 변경 격추"
assert_structure check_ah_changed "$sandbox/ej-f9.md"     fail "감사 위임의 판별: 결정 필요로 멈출 때 AC 체크를 남기는 되돌리기 격추"
assert_structure check_ah_changed "$sandbox/ej-except.md" fail "감사 위임의 판별: 바뀐 파일이 적으면 이어 가는 예외 추가 격추"
assert_structure check_ah_changed "$sandbox/ej-moved.md"  fail "감사 위임의 판별: 정리에서 다시 하는 문장의 다른 하위 항목 이동 격추"
drop_cases check_ah_changed '감사 위임의 판별' "$EJ_CLEAR" "$EJ_BLIND" "$EJ_ENTRY" "$EJ_UNCHECK"

# --- 세지 않는 변경 통일: 회귀 뒤 SHA 갱신 (issue #183) -------------------------------------------
#
# 전체 회귀가 통과하면 모든 줄의 `위임 실행` SHA를 회귀를 실행한 커밋으로 고친다(AC6). 고치지 않으면 Task마다 다른 커밋에서 통과한
# 정상 위임 이슈가 바뀐 것으로 걸린다. plan 템플릿의 `확인` 칸 주석과 Task N `전체 회귀`도 같은 갱신을 안내한다.

SR_TEXT=('회귀가 통과하면 `테스트 계획` 모든 줄의 `위임 실행` SHA를 회귀를 실행한 커밋으로 고친다'
         '줄마다 다른 커밋에서 통과한 정상 이슈가 바뀐 것으로 걸리지 않게 하기 위해서다')
SR_ENTRY='전체 회귀가 통과하면 `판정 뒤 변경`대로 `위임 실행` SHA를 고친다'
SR_SRC='(issue-work `## 위임 경로`의 `판정 뒤 변경`)'
SR_TPL_CHECK="Task N 전체 회귀나 \`--clear\`의 다시 실행이 통과하면 SHA를 그 실행의 커밋으로 고친다${SR_SRC}"
SR_TPL_STEP1="감사를 생략한 위임 경로는 실행하기 전에 이 이슈의 미커밋 변경을 커밋하고, 통과하면 모든 줄의 \`위임 실행\` SHA를 실행한 커밋으로 고친다${SR_SRC}"

# check_regress_sha <파일> → 회귀 뒤 기록의 SHA 갱신과 Task N 진입의 가리키는 문장 (0건이면 통과)
check_regress_sha() {
  need_all "$(dl_item "$1" "$PJ_HEAD" | item_block '  - 회귀 뒤 기록: ')" '회귀 뒤 기록' "${SR_TEXT[@]}"
  need_all "$(dl_item "$1" "$DW_ENTRY_HEAD")" 'Task N 진입' "$SR_ENTRY"
}

# check_regress_sha_plan <plan 템플릿> → `확인` 칸 주석과 Task N 전체 회귀의 SHA 갱신 (0건이면 통과)
check_regress_sha_plan() {
  need_all "$(h2_section "$1" '테스트 계획')" '확인 칸 안내' "$SR_TPL_CHECK"
  need_all "$(dw_tn_step "$1" '전체 회귀')" 'Task N 전체 회귀' "$SR_TPL_STEP1"
}

sub_literal "$SKILL" "${SR_TEXT[0]}" '회귀가 통과해도 `테스트 계획`의 `위임 실행` SHA는 고치지 않는다' > "$sandbox/sr-keep.md"
variant_differs "$SKILL" "$sandbox/sr-keep.md" "세지 않는 변경 통일 사전 점검: sr-keep"
assert_structure check_regress_sha "$SKILL"               pass "세지 않는 변경 통일: 실제 SKILL.md 통과 (회귀 뒤 SHA 갱신)"
assert_structure check_regress_sha "$sandbox/sr-keep.md"  fail "세지 않는 변경 통일: 회귀 뒤에 SHA를 고치지 않는 변경 격추"
drop_cases check_regress_sha '세지 않는 변경 통일' "${SR_TEXT[@]}" "$SR_ENTRY"
assert_structure check_regress_sha_plan "$TEMPLATE" pass "세지 않는 변경 통일: 실제 plan 템플릿 통과 (회귀 뒤 SHA 갱신)"
tpl_drop_cases check_regress_sha_plan '세지 않는 변경 통일 plan 템플릿' "$TEMPLATE" "$SR_TPL_CHECK" "$SR_TPL_STEP1"

# --- 위임 판정 뒤 변경: 이슈마다 한 번 (issue #183) ---------------------------------------------
#
# 다시 실행은 이슈마다 한 번이다. 실행하기 전에 summary Task N의 `특이 사항`에 적고, 그 기록이 있는데 또 바뀌면 실행하지 않고 멈춘다(AC2, D3).
# 실행한 뒤에 적으면 실행 도중 세션이 끊겼을 때 다음 세션이 모르고 또 실행한다. 기록은 세지 않는 변경이라 스스로 판별에 걸리지 않는다.
# plan에 없던 동작이다. 소유자가 구현 중에 정했다(spec `변경 이력`).

RO_HEAD='  - 다시 실행: '
RO_MARK='`판정 다시 실행 <짧은 SHA>`'
RO_REC="실행하기 전에 실행할 커밋을 summary Task N의 \`특이 사항\`에 ${RO_MARK}로 적는다"
RO_LIMIT='다시 실행은 이슈마다 한 번이다'
RO_STOP='이 기록이 있는데 또 바뀐 것이 드러나면 커밋하지도 실행하지도 않고 `중단 조건`의 결정 필요로 멈춘다'
RO_SESSION='다른 세션에서 `--clear`를 다시 시작해도 이 기록을 먼저 본다'
RO_SKIP='기록은 이슈 작업 기록의 변경이라 바뀐 것으로 세지 않는다'

# check_rerun_once <파일> → `다시 실행`의 기록·횟수·멈춤 문장과 문장 수 (0건이면 통과)
check_rerun_once() {
  local it
  it="$(dl_item "$1" "$PJ_HEAD" | item_block "$RO_HEAD")"
  need_all "$it" '다시 실행' "$RO_REC" "$RO_LIMIT" "$RO_STOP" "$RO_SESSION" "$RO_SKIP"
  sent_count "$it" '다시 실행' 8
}

# check_rerun_place <summary 템플릿> → Task N 블록에 기록을 적을 `특이 사항` 줄 1개 (0건이면 통과)
check_rerun_place() { need_one "$(awk '/^### Task N/ { s = 1 } s' "$1")" 'summary Task N' '- **특이 사항**:'; }

sub_literal "$SKILL" "$RO_LIMIT" '다시 실행은 `--clear`를 시작할 때마다 한 번이다' > "$sandbox/ro-per-clear.md"
sub_literal "$SKILL" "$RO_STOP" '이 기록이 있는데 또 바뀐 것이 드러나면 기록을 고치고 다시 실행한다' > "$sandbox/ro-again.md"
sub_literal "$SKILL" "$RO_SESSION" '다른 세션에서 `--clear`를 다시 시작하면 이 기록을 지우고 시작한다' > "$sandbox/ro-session.md"
sub_literal "$SKILL" "$RO_REC" "모두 통과한 뒤에 실행한 커밋을 summary Task N의 \`특이 사항\`에 ${RO_MARK}로 적는다" > "$sandbox/ro-late.md"
H="$RO_HEAD" awk 'index($0, ENVIRON["H"]) == 1 { $0 = $0 " 병합만 더해졌으면 한 번 더 실행한다." } { print }' "$SKILL" > "$sandbox/ro-except.md"
for v in ro-per-clear ro-again ro-session ro-late ro-except; do variant_differs "$SKILL" "$sandbox/$v.md" "위임 판정 뒤 변경 사전 점검: $v"; done

assert_structure check_rerun_once "$SKILL"                    pass "위임 판정 뒤 변경: 실제 SKILL.md 통과 (이슈마다 한 번)"
assert_structure check_rerun_once "$sandbox/ro-per-clear.md"  fail "위임 판정 뒤 변경: --clear마다 한 번으로 늘리는 변경 격추"
assert_structure check_rerun_once "$sandbox/ro-again.md"      fail "위임 판정 뒤 변경: 기록이 있어도 또 실행하는 변경 격추"
assert_structure check_rerun_once "$sandbox/ro-session.md"    fail "위임 판정 뒤 변경: 다른 세션에서 기록을 지우고 시작하는 변경 격추"
assert_structure check_rerun_once "$sandbox/ro-late.md"       fail "위임 판정 뒤 변경: 통과한 뒤에야 기록하는 변경 격추"
assert_structure check_rerun_once "$sandbox/ro-except.md"     fail "위임 판정 뒤 변경: 병합이면 한 번 더 실행하는 예외 추가 격추"
drop_cases check_rerun_once '위임 판정 뒤 변경' "$RO_REC" "$RO_LIMIT" "$RO_STOP" "$RO_SESSION" "$RO_SKIP"
assert_structure check_rerun_place "$SUMMARY_TPL" pass "위임 판정 뒤 변경: 실제 summary 템플릿 통과 (기록할 자리)"
tpl_drop_cases check_rerun_place '위임 판정 뒤 변경 summary 템플릿' "$SUMMARY_TPL" '- **특이 사항**:'

# 임시 저장소에서 SKILL.md의 비교 명령과 `이슈 작업 기록` 경로를 꺼내 실행한다. 다시 실행한 커밋 뒤에 기록과 SHA 갱신만 커밋하면
# 남는 파일이 없고, 구현을 바꾸면 그 파일이 남는다. 기록의 표기는 SKILL.md에서 꺼내고, 새 셸에서 파일만 읽어 찾는다.
ro="$sandbox/ro-repo"
ro_dir='.ai/90_issues/active/issue-1'
ro_git() { GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -C "$ro" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }
ro_plan() { printf '| AC | 확인 |\n|----|------|\n| AC1 | 위임 실행 %s |\n' "$1" > "$ro/$ro_dir/issue-1-plan.md"; }

# ro_changed <파일> <기준 커밋> → 바뀐 것으로 세는 파일. plan은 `확인` 칸(마지막 칸)만 바뀌었으면 뺀다
ro_changed() {
  local c d p f
  c="$(loop_part "$1" '구현 검증' | item_block '- **바뀌었는지의 판별**: ')"
  d="$(printf '%s\n' "$c" | grep -oE '`git diff --name-only [^`]*<커밋>`' | head -1 | tr -d '`')"
  p="$(printf '%s\n' "$c" | item_block '  - 이슈 작업 기록: ' | grep -oE '`\.ai/[^`]*/`' | tr -d '`')"
  [ -n "$d" ] && [ -n "$p" ] || { echo '비교 명령이나 경로 없음'; return; }
  { ( cd "$ro" && GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null eval "${d%<커밋>}'$2'" ); ro_git ls-files --others --exclude-standard; } | sort -u | while IFS= read -r f; do
    case "$f" in
      (*-plan.md) cmp -s <(ro_git show "$2:$f" | sed 's/|[^|]*|$/|/') <(sed 's/|[^|]*|$/|/' "$ro/$f") || echo "$f" ;;
      (*) printf '%s\n' "$p" | F="$f" awk 'index(ENVIRON["F"], $0) == 1 { s = 1 } END { exit !s }' || echo "$f" ;;
    esac
  done | paste -sd' ' -
}

mkdir -p "$ro/$ro_dir" && ro_git init -q
printf 'v1\n' > "$ro/app.txt"; ro_plan 0000000
printf '### Task N (고정): 마무리\n\n- **특이 사항**:\n' > "$ro/$ro_dir/issue-1-summary.md"
ro_git add -A && ro_git commit -qm run
ro_sha="$(ro_git rev-parse --short HEAD)"
ro_mark="$(dl_item "$SKILL" "$PJ_HEAD" | item_block "$RO_HEAD" | grep -oE '`[^`]*<짧은 SHA>`' | head -1 | tr -d '`')"
printf -- '- **특이 사항**: %s\n' "${ro_mark%<짧은 SHA>}$ro_sha" >> "$ro/$ro_dir/issue-1-summary.md"
ro_plan "$ro_sha"
ahx_is "$(ro_changed "$SKILL" "$ro_sha")" '' "위임 판정 뒤 변경: 커밋하지 않은 기록과 SHA 갱신은 바뀐 것으로 세지 않는다"
ro_git commit -qam record
ahx_is "$(ro_changed "$SKILL" "$ro_sha")" '' "위임 판정 뒤 변경: 기록을 적은 커밋은 바뀐 것으로 세지 않는다"
ahx_is "$([ -n "$ro_mark" ] && env -i PATH="$PATH" LC_ALL=C bash -c 'grep -cF -- "$1" "$2"' _ "${ro_mark%<짧은 SHA>}" "$ro/$ro_dir/issue-1-summary.md")" 1 "위임 판정 뒤 변경: 새 셸에서 summary만 읽어 다시 실행한 기록을 찾는다"
printf 'v2\n' > "$ro/app.txt"
ahx_is "$(ro_changed "$SKILL" "$ro_sha")" 'app.txt' "위임 판정 뒤 변경: 기록이 있어도 또 바뀐 구현은 드러난다"

# --- 위임 판정 뒤 변경: 되돌려 둔 파일과 정리 없는 완료 (issue #183 최종 감사 1차 F-1·F-4) ------------
#
# F-1: 판정한 커밋 뒤에 바뀐 파일을 작업 트리에서만 이전 내용으로 되돌려 두면 기준 커밋과의 비교에 나오지 않는다. 그대로 실행하면
# 옛 내용으로 통과한 결과에 지금 HEAD의 SHA가 붙는다. 임시 저장소에서 SKILL.md의 두 비교 명령을 꺼내 실행해, 멈춰서 볼 미커밋 파일을 구한다.

sub_literal "$SKILL" "$PJ_HEADDIFF" '기준 커밋이 없어 바뀐 파일을 모르면 HEAD와 작업 트리의 차이(`'"$IV_DIFF_CMD"' HEAD`와 `git ls-files --others --exclude-standard`)에서 세지 않는 변경 밖의 파일을 본다' > "$sandbox/fc-old.md"
sub_literal "$SKILL" "${PJ_CLEAN[3]}" '구현 값이 `수행`이고 `결정`이 `마무리`인 이슈의 `--clear`는 바뀐 파일을 보여 주지 않고 `진입 판별`의 처리를 한다' > "$sandbox/fc-hide.md"
sub_literal "$SKILL" "${PJ_CLEAN[4]}" '`--clear` 없이 `## 이슈 완료 시`만 따를 때는 판별하지 않는다' > "$sandbox/fc-skip.md"
sub_literal "$SKILL" "${PJ_CLEAN[5]}" '이때도 커밋과 다시 실행을 한다' > "$sandbox/fc-run.md"
for v in fc-old fc-hide fc-skip fc-run; do variant_differs "$SKILL" "$sandbox/$v.md" "위임 판정 뒤 변경 사전 점검: $v"; done
assert_structure check_dlg_changed "$sandbox/fc-old.md"  fail "위임 판정 뒤 변경: 기준 커밋이 없을 때만 HEAD와 견주는 되돌리기 격추"
assert_structure check_dlg_changed "$sandbox/fc-hide.md" fail "위임 판정 뒤 변경: 감사를 받은 위임의 정리가 바뀐 파일을 숨기는 변경 격추"
assert_structure check_dlg_changed "$sandbox/fc-skip.md" fail "위임 판정 뒤 변경: 이슈 완료 시만 따를 때 판별하지 않는 변경 격추"
assert_structure check_dlg_changed "$sandbox/fc-run.md"  fail "위임 판정 뒤 변경: 이슈 완료 시만 따를 때 다시 실행하는 변경 격추"

fc="$sandbox/fc-repo"
fc_sum='.ai/90_issues/active/issue-1/issue-1-summary.md'
fc_run() { ( unset "${!GIT_@}"; export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null; cd "$fc" && "$@" ); }
fc_git() { fc_run git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }

# fc_stop <파일> <기준 커밋> → 커밋하거나 실행하기 전에 출처를 봐야 하는 미커밋 파일. 마무리 문서는 docs/guide.md 하나다.
# HEAD와의 비교를 언제 하는지는 `다른 변경`의 문장에서 읽는다.
fc_stop() {
  local c o p base head
  c="$(loop_part "$1" '구현 검증' | item_block '- **바뀌었는지의 판별**: ')"
  o="$(dl_item "$1" "$PJ_HEAD" | item_block '  - 다른 변경: ')"
  base="$(printf '%s\n' "$c" | grep -oE '`git diff --name-only [^`]*<커밋>`' | head -1 | tr -d '`')"
  head="$(printf '%s\n' "$o" | grep -oE '`git diff --name-only [^`]*HEAD`' | head -1 | tr -d '`')"
  p="$(printf '%s\n' "$c" | item_block '  - 이슈 작업 기록: ' | grep -oE '`\.ai/[^`]*/`' | tr -d '`')"
  [ -n "$base" ] && [ -n "$head" ] && [ -n "$p" ] || { echo '비교 명령이나 경로 없음'; return; }
  { fc_run eval "$head"; fc_git ls-files --others --exclude-standard; } | sort -u > "$sandbox/fc-dirty"
  if ! fc_git cat-file -e "$2^{commit}" 2> /dev/null || printf '%s\n' "$o" | grep -F -- '기준 커밋이 있든 없든' > /dev/null; then
    cp "$sandbox/fc-dirty" "$sandbox/fc-seen"
  else
    { fc_run eval "${base%<커밋>}'$2'"; fc_git ls-files --others --exclude-standard; } | sort -u > "$sandbox/fc-seen"
  fi
  comm -12 "$sandbox/fc-dirty" "$sandbox/fc-seen" | while IFS= read -r f; do
    [ "$f" = docs/guide.md ] || printf '%s\n' "$p" | F="$f" awk 'index(ENVIRON["F"], $0) == 1 { s = 1 } END { exit !s }' || echo "$f"
  done | paste -sd' ' -
}

mkdir -p "$fc/docs" "$fc/${fc_sum%/*}"
{
  fc_git init -q
  printf 'v1\n' | tee "$fc/x.txt" "$fc/y.txt" "$fc/docs/guide.md" "$fc/$fc_sum" > /dev/null
  fc_git add -A && fc_git commit -qm v1 && fc_a="$(fc_git rev-parse HEAD)"
  printf 'v2\n' > "$fc/x.txt" && fc_git commit -qam x-only && fc_x="$(fc_git rev-parse HEAD)"
  printf 'v2\n' > "$fc/y.txt" && fc_git commit -qam v2
} > /dev/null 2>&1 || ng '위임 판정 뒤 변경: 되돌려 둔 파일의 임시 저장소 준비 실패'

ahx_is "$(fc_stop "$SKILL" "$fc_a")" '' "위임 판정 뒤 변경: 깨끗한 병합은 멈추지 않고 다시 실행한다"
printf 'v2\n' | tee "$fc/docs/guide.md" "$fc/$fc_sum" > /dev/null
ahx_is "$(fc_stop "$SKILL" "$fc_a")" '' "위임 판정 뒤 변경: 이슈 기록과 마무리 문서만 미커밋인 정상 이슈는 멈추지 않는다"
printf 'v1\n' > "$fc/x.txt"
ahx_is "$(fc_run git diff --name-only "$fc_a" -- x.txt y.txt)" 'y.txt' "위임 판정 뒤 변경: 되돌려 둔 파일은 기준 커밋과의 비교에 나오지 않는다"
ahx_is "$(fc_stop "$SKILL" "$fc_a")" 'x.txt' "위임 판정 뒤 변경: 실제 SKILL.md 통과, 기준 커밋의 내용으로 되돌려 둔 파일에서 멈춘다"
ahx_is "$(fc_stop "$sandbox/fc-old.md" "$fc_a")" '' "위임 판정 뒤 변경: 기준 커밋이 없을 때만 HEAD와 견주는 사본은 되돌려 둔 파일을 놓친다"
ahx_is "$(fc_stop "$SKILL" 1234567123456712345671234567123456712345)" 'x.txt' "위임 판정 뒤 변경: 기준 커밋이 없어도 미커밋 파일에서 멈춘다"
fc_git stash -q && fc_git checkout -q "$fc_x" && printf 'v1\n' > "$fc/x.txt"
ahx_is "$(fc_stop "$SKILL" "$fc_a")" 'x.txt' "위임 판정 뒤 변경: 실제 SKILL.md 통과, 바뀐 파일이 되돌려 둔 하나뿐이어도 전체 회귀 전에 멈춘다"
printf 'v2\n' > "$fc/x.txt"; printf 'n\n' > "$fc/note.txt"
ahx_is "$(fc_stop "$SKILL" "$fc_a")" 'note.txt' "위임 판정 뒤 변경: 이 이슈가 만들지 않은 미추적 파일에서는 지금처럼 멈춘다"

# --- 구현 검증 판별: 서브모듈의 변경 (issue #183 최종 감사 1차 F-2) ------------------------------
#
# `.gitmodules`의 `ignore`나 `diff.ignoreSubmodules`가 있으면 `git diff`는 커밋된 서브모듈 변경도 내지 않는다. 임시 저장소에
# 서브모듈 항목만 두고 SKILL.md의 비교 명령을 꺼내 실행한다. 이슈 문서에 적힌 비교 명령은 모두 같은 옵션을 쓴다.

SM_WHY='`--ignore-submodules=none`은 서브모듈의 변경을 숨기는 Git 설정이 있어도 바뀐 서브모듈이 나오게 한다'

# check_submodule <파일> → 판별의 까닭 문장이 없거나 옵션이 빠진 비교 명령이 있으면 위반 (0건이면 통과)
check_submodule() {
  need_all "$(loop_part "$1" '구현 검증' | item_block '- **바뀌었는지의 판별**: ' | head -1)" '판별 첫 행' "$SM_WHY"
  grep -oE '`git diff --name-only [^`]*`' "$1" | grep -vF -- "$IV_DIFF_CMD " | sed 's/^/옵션이 빠진 비교 명령 /'
}

drop_literal "$SKILL" ' --ignore-submodules=none' > "$sandbox/sm-none.md"
sub_literal "$SKILL" "$IV_DIFF_CMD HEAD" 'git diff --name-only --no-renames HEAD' > "$sandbox/sm-head.md"
for v in sm-none sm-head; do variant_differs "$SKILL" "$sandbox/$v.md" "구현 검증 판별 사전 점검: $v"; done
assert_structure check_submodule "$SKILL"               pass "구현 검증 판별: 실제 SKILL.md 통과 (서브모듈 옵션)"
assert_structure check_submodule "$sandbox/sm-none.md"  fail "구현 검증 판별: 모든 비교 명령에서 서브모듈 옵션 삭제 격추"
assert_structure check_submodule "$sandbox/sm-head.md"  fail "구현 검증 판별: HEAD 비교에서만 서브모듈 옵션 삭제 격추"
drop_cases check_submodule '구현 검증 판별' "$SM_WHY"

sm="$sandbox/sm-repo"
sm_run() { ( unset "${!GIT_@}"; export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null; cd "$sm" && "$@" ); }
sm_git() { sm_run git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }
sm_set() { sm_git update-index --add --cacheinfo "160000,$1,engine"; }
# sm_diff <파일> <판별|HEAD> [<기준 커밋>] → SKILL.md의 비교 명령을 임시 저장소에서 실행한 출력
sm_diff() {
  local c
  if [ "$2" = HEAD ]; then c="$(dl_item "$1" "$PJ_HEAD" | item_block '  - 다른 변경: ' | grep -oE '`git diff --name-only [^`]*HEAD`' | head -1 | tr -d '`')"
  else c="$(loop_part "$1" '구현 검증' | item_block '- **바뀌었는지의 판별**: ' | grep -oE '`git diff --name-only [^`]*<커밋>`' | head -1 | tr -d '`')"; c="${c%<커밋>}'$3'"; fi
  sm_run eval "$c" | paste -sd' ' -
}

SM_1=1111111111111111111111111111111111111111
SM_2=2222222222222222222222222222222222222222
SM_3=3333333333333333333333333333333333333333
mkdir -p "$sm/engine"
{
  sm_git init -q && printf 'v1\n' > "$sm/app.txt" && sm_git add app.txt && sm_git commit -qm init
} > /dev/null 2>&1 || ng '구현 검증 판별: 서브모듈 임시 저장소 준비 실패'
# sm_base <.gitmodules에 더할 줄> → 그 .gitmodules로 서브모듈이 SM_1인 커밋(sm_a)과 SM_2인 커밋(sm_b)을 만든다
sm_base() {
  printf '[submodule "engine"]\n\tpath = engine\n\turl = ./engine\n%s' "$1" > "$sm/.gitmodules"
  sm_git add .gitmodules && sm_set "$SM_1" && sm_git commit -qm base && sm_a="$(sm_git rev-parse HEAD)" &&
    sm_set "$SM_2" && sm_git commit -qm engine && sm_b="$(sm_git rev-parse HEAD)" || ng '구현 검증 판별: 서브모듈 커밋 준비 실패'
}
for k in '.gitmodules의 ignore' 'diff.ignoreSubmodules'; do
  case "$k" in
    (.gitmodules*) sm_base "$(printf '\tignore = all')" ;;
    (*) sm_base ''; sm_git config diff.ignoreSubmodules all ;;
  esac
  ahx_is "$(sm_run git diff --name-only --no-renames "$sm_a")" '' "구현 검증 판별: $k 설정은 옵션 없는 명령에서 서브모듈 변경을 숨긴다"
  ahx_is "$(sm_diff "$SKILL" 판별 "$sm_a")" 'engine' "구현 검증 판별: 실제 SKILL.md 통과, $k 설정이 있어도 바뀐 서브모듈이 나온다"
  ahx_is "$(sm_diff "$SKILL" 판별 "$sm_b")" '' "구현 검증 판별: $k 설정에서 서브모듈이 같은 커밋이면 나오지 않는다"
  sm_set "$SM_3"
  ahx_is "$(sm_diff "$SKILL" HEAD)" 'engine' "구현 검증 판별: 실제 SKILL.md 통과, $k 설정이 있어도 커밋하지 않은 서브모듈 변경이 나온다"
  sm_set "$SM_2"
done

# 서브모듈이 없는 저장소: 수정·스테이징·삭제·이름 변경이 섞여도 옵션이 있는 명령과 없는 명령의 출력이 같다.
sm_git rm -q --cached engine && rm "$sm/.gitmodules" && sm_git add -A && sm_git config --unset diff.ignoreSubmodules
for f in mod del ren; do printf '%s\n' "$f" > "$sm/$f.txt"; done
sm_git add -A && sm_git commit -qm plain && sm_c="$(sm_git rev-parse HEAD)"
printf 'v2\n' > "$sm/mod.txt"; printf 'v2\n' > "$sm/new.txt"; sm_git add new.txt; rm "$sm/del.txt"; sm_git mv ren.txt moved.txt
ahx_is "$(sm_diff "$SKILL" 판별 "$sm_c")" 'del.txt mod.txt moved.txt new.txt ren.txt' "구현 검증 판별: 서브모듈이 없는 저장소의 바뀐 파일을 모두 낸다"
ahx_is "$(sm_diff "$SKILL" 판별 "$sm_c")" "$(sm_run git diff --name-only --no-renames "$sm_c" | paste -sd' ' -)" "구현 검증 판별: 서브모듈이 없는 저장소에서는 옵션이 결과를 바꾸지 않는다"

# --- 세지 않는 변경 통일: 마무리 문서로 덮인 spec·plan (issue #183 최종 감사 1차 F-5) ----------------
#
# Task N에 `.ai/`처럼 넓은 디렉토리나 plan의 이름을 적어도 이 이슈의 spec·plan은 마무리 문서가 아니다(D10의 예외). plan의 판정 기준이
# 바뀌면 드러나고, 체크 표시·`확인` 칸·`이관` 줄과 그 밖의 마무리 문서는 지금처럼 세지 않는다.

FD_OWN='이 이슈의 spec·plan은 이름으로 적든 디렉토리로 적든 마무리 문서로 보지 않는다'
check_own_docs() { need_all "$(loop_part "$1" '구현 검증' | item_block '- **바뀌었는지의 판별**: ' | item_block '  - 마무리 문서: ')" '마무리 문서' "$FD_OWN"; }
check_own_docs_plan() { need_all "$(awk '/^### Task N/ { s = 1 } s && /^<!--$/ { c = 1; next } c && /^-->$/ { exit } c' "$1")" 'Task N 주석' "$FD_OWN"; }
sub_literal "$SKILL" "$FD_OWN" '이 이슈의 spec·plan은 디렉토리로 적었을 때만 마무리 문서로 본다' > "$sandbox/fd-dir.md"
variant_differs "$SKILL" "$sandbox/fd-dir.md" "세지 않는 변경 통일 사전 점검: fd-dir"
assert_structure check_own_docs "$SKILL"               pass "세지 않는 변경 통일: 실제 SKILL.md 통과 (이 이슈의 spec·plan)"
assert_structure check_own_docs "$sandbox/fd-dir.md"   fail "세지 않는 변경 통일: 디렉토리로 적은 spec·plan을 마무리 문서로 보는 변경 격추"
drop_cases check_own_docs '세지 않는 변경 통일' "$FD_OWN"
assert_structure check_own_docs_plan "$TEMPLATE"       pass "세지 않는 변경 통일: 실제 plan 템플릿 통과 (이 이슈의 spec·plan)"
tpl_drop_cases check_own_docs_plan '세지 않는 변경 통일 plan 템플릿' "$TEMPLATE" "$FD_OWN"

fd="$sandbox/fd-repo"
fd_dir='.ai/90_issues/active/issue-1'
fd_git() { ( unset "${!GIT_@}"; export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null; git -C "$fd" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@" ); }
# fd_plan <[D] 테스트> <[D] 확인> <[ND] 줄…> → plan을 쓴다. Task N의 문서는 fd_doc이다
fd_plan() {
  local d="$1" c="$2"
  shift 2
  { printf '| AC | 레벨 | 테스트 | 확인 |\n|----|------|--------|------|\n| AC1 | [D] | %s | %s |\n\n' "$d" "$c"
    printf '| AC | 레벨 | 누가 보나 | 확인 |\n|----|------|-----------|------|\n'; printf '%s\n' "$@"
    printf '\n### Task N (고정): 마무리\n\n- [ ] 완료\n- 문서: `%s`\n' "$fd_doc"; } > "$fd/$fd_dir/issue-1-plan.md"
}
# fd_same <옛 plan> <새 plan> → 체크 표시, `확인` 칸, `이관`을 적으려고 더한 `[ND]` 줄만 다르면 성공
fd_same() {
  awk 'function key(l) { sub(/^- \[x\]/, "- [ ]", l); if (l ~ /^\| AC/) sub(/\|[^|]*\|$/, "|", l); return l }
    NR == FNR { a[++n] = key($0); seen[a[n]] = 1; next }
    { k = key($0); if (!(k in seen) && index($0, "| [ND] |") && $0 ~ /\| 이관 [^|]*\|$/) next; b[++m] = k }
    END { if (n != m) exit 1; for (i = 1; i <= n; i++) if (a[i] != b[i]) exit 1 }' "$1" "$2"
}
# fd_counted <SKILL.md> → fd_base 뒤에 바뀐 것으로 세는 파일. 규칙 문장이 없으면 마무리 문서에 덮인 plan을 통째로 뺀다
fd_counted() {
  local own='' c f
  [ -n "$(check_own_docs "$1")" ] || own=y
  c="$(loop_part "$1" '구현 검증' | item_block '- **바뀌었는지의 판별**: ' | grep -oE '`git diff --name-only [^`]*<커밋>`' | head -1 | tr -d '`')"
  { ( cd "$fd" && GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null eval "${c%<커밋>}'$fd_base'" ); fd_git ls-files --others --exclude-standard; } | sort -u | while IFS= read -r f; do
    case "$f" in
      ("$fd_dir"/*-plan.md)
        case "$own$f" in ("$fd_doc"*) continue ;; esac
        fd_git show "$fd_base:$f" > "$sandbox/fd-old"; fd_same "$sandbox/fd-old" "$fd/$f" || echo "${f##*/}" ;;
      ("$fd_doc"*|.ai/90_issues/*) ;;
      (*) echo "$f" ;;
    esac
  done | paste -sd' ' -
}

mkdir -p "$fd/$fd_dir" "$fd/.ai/50_adr" && fd_git init -q && printf 'v1\n' | tee "$fd/app.txt" "$fd/.ai/50_adr/a.md" > /dev/null
FD_ND='| AC2 | [ND] | 사용자 |  |'
drop_literal "$SKILL" "$FD_OWN" > "$sandbox/fd-old.md"
for fd_doc in '.ai/' "$fd_dir/issue-1-plan.md"; do
  fd_plan 'run.sh' '' "$FD_ND" && fd_git add -A && fd_git commit -q --allow-empty -m "base $fd_doc" && fd_base="$(fd_git rev-parse HEAD)"
  fd_plan 'run.sh' ''
  ahx_is "$(fd_counted "$SKILL")" 'issue-1-plan.md' "세지 않는 변경 통일: 실제 SKILL.md 통과, Task N에 [$fd_doc]를 적어도 [ND] 줄 삭제가 드러난다"
  ahx_is "$(fd_counted "$sandbox/fd-old.md")" '' "세지 않는 변경 통일: 규칙을 지운 사본은 [$fd_doc]에 덮인 [ND] 줄 삭제를 놓친다"
  fd_plan 'run.sh --quick' '' "$FD_ND"
  ahx_is "$(fd_counted "$SKILL")" 'issue-1-plan.md' "세지 않는 변경 통일: 실제 SKILL.md 통과, Task N에 [$fd_doc]를 적어도 판정 명령 변경이 드러난다"
  fd_plan 'run.sh' '최종 1차' '| AC2 | [ND] | 사용자 | 2026-01-01 |' '| AC3 | [ND] | K-0001 | 이관 K-0001 |'
  sed 's/^- \[ \]/- [x]/' "$fd/$fd_dir/issue-1-plan.md" > "$sandbox/fd-new" && cp "$sandbox/fd-new" "$fd/$fd_dir/issue-1-plan.md"
  ahx_is "$(fd_counted "$SKILL")" '' "세지 않는 변경 통일: Task N에 [$fd_doc]를 적은 이슈의 체크·확인·이관만의 변경은 세지 않는다"
done
fd_doc='.ai/'; printf 'v2\n' > "$fd/.ai/50_adr/a.md"
ahx_is "$(fd_counted "$SKILL")" '' "세지 않는 변경 통일: 디렉토리로 적은 마무리 문서의 변경은 지금처럼 세지 않는다"
printf 'v2\n' > "$fd/app.txt"
ahx_is "$(fd_counted "$SKILL")" 'app.txt' "세지 않는 변경 통일: 디렉토리 밖 구현의 변경은 지금처럼 센다"

# --- 재평가와 인계: 재평가 (issue #179) ---------------------------------------------------------
#
# 작업 도중의 재평가와 인계는 SKILL.md `## 작업 진행 중`과 `## 이슈 완료 시` 사이의 `## 재평가와 인계` 절 한 곳에 둔다(plan `설계 결정` 시스템 구성).
# 절 안의 항목은 `- **<이름>**: ` 머리로 1개씩 두고 이름과 순서를 닫힌 목록(RE_ITEMS)으로 견준다. 항목을 더하는 Task가 목록에 이름을 더한다.
# 문구는 그 항목 범위 안에서 어미까지 적고(K-0071), 행마다 문장 수를 견줘 문구를 남긴 채 예외 문장을 덧붙인 변형도 잡는다.

RE_ITEMS='재평가 계기|재평가|대안|질문 합치기|지킬 조건|검증 결과의 유효성|인계|전환 방법|재개할 때의 대조|위임 경로|즉시 수행의 인계|'
RE_HEAD_TRIG='- **재평가 계기**: '
RE_HEAD_JUDGE='- **재평가**: '
RE_HEAD_ALT='- **대안**: '
RE_HEAD_ASK='- **질문 합치기**: '

# re_section <파일> → `## 재평가와 인계` 절, re_item <파일> <행 머리> → 그 절에서 그 머리의 항목 범위
re_section() { h2_section "$1" '재평가와 인계'; }
re_item() { re_section "$1" | item_span "$2"; }

# re_sents <항목 범위> <행 머리|문장 수…> → 그 머리의 행 1개의 문장 수. 하위 항목이 있어도 머리 행만 센다
re_sents() {
  local it="$1" e
  shift
  for e in "$@"; do sent_count "$(printf '%s\n' "$it" | item_block "${e%%|*}" | head -1)" "[${e%%|*}] 행" "${e#*|}"; done
}

# re_deep_names → 표준 입력에서 `    - <이름>: ` 하위 항목 이름을 `|`로 이어 출력
re_deep_names() { grep -E '^    - [^*]' | sed -E 's/^    - //; s/: .*//' | tr '\n' '|'; }

# check_re_place <파일> → 절 1개, 작업 진행 중과 이슈 완료 시 사이의 자리, 항목 이름과 순서, 첫 문단 (0건이면 통과)
RE_INTRO=('시작할 때의 진행 방식과 구현 모델은 `## 진행 방식`이 정하고' '이 절은 시작한 뒤에 그 값을 유지할지 바꿀지와 남은 작업을 넘기는 방법을 정한다'
          '다른 절은 달라지는 자리에 이 절을 가리키는 문장만 둔다')
check_re_place() {
  local got
  got="$(grep -c '^## 재평가와 인계$' "$1")"
  [ "$got" -eq 1 ] || echo "## 재평가와 인계 제목 ${got}개 (기대 1개)"
  got="$(grep -E '^## ' "$1" | sed 's/^## //' | tr '\n' '|')"
  case "$got" in
    (*'|작업 진행 중|재평가와 인계|이슈 완료 시|'*) ;;
    (*) echo '## 재평가와 인계의 자리가 작업 진행 중과 이슈 완료 시 사이가 아님' ;;
  esac
  md_same "$(re_section "$1" | grep -oE '^- \*\*[^*]+\*\*: ' | sed -E 's/^- \*\*//; s/\*\*: $//' | tr '\n' '|')" "$RE_ITEMS" '재평가와 인계 항목 목록'
  need_all "$(re_section "$1" | awk '/^- / { exit } { print }')" '재평가와 인계 첫 문단' "${RE_INTRO[@]}"
}

# 계기 다섯의 닫힌 목록과 이슈 본문이 든 계기 넷, 횟수 기준 없음 (AC1, D1, D8)
RET_TEXT=('아래 다섯 가운데 하나가 드러나면 `재평가`를 한다' '계기는 이 다섯이 전부다')
RET_NAMES='범위와 위험의 변화|반복 실패|도구나 권한 부족|모델 변경 요청|재개할 때의 어긋남|'
RET_SUB=('  - 범위와 위험의 변화: |작업 범위나 위험이 시작할 때의 판단과 달라진다'
         '  - 범위와 위험의 변화: |예상 밖의 범위 증가' '  - 범위와 위험의 변화: |데이터 구조 변경' '  - 범위와 위험의 변화: |공개 계약 변경'
         '  - 범위와 위험의 변화: |새로운 설계나 사용자 정책 결정도 여기에 든다'
         '  - 반복 실패: |원인이 같은 실패가 되풀이되어 지금 방법으로 진행하기 어렵다' '  - 반복 실패: |횟수 기준은 두지 않는다'
         '  - 도구나 권한 부족: |남은 작업이나 필수 검증에 필요한 도구나 권한이 없어 지금대로 진행하기 어렵다'
         '  - 모델 변경 요청: |사용자가 모델을 바꾸자고 요청한다'
         '  - 재개할 때의 어긋남: |`재개할 때의 대조`에서 지금 모델이나 실행 환경이 기존 진행 방식과 맞지 않는다')
RET_SENT=("$RE_HEAD_TRIG|2" '  - 범위와 위험의 변화: |2' '  - 반복 실패: |2' '  - 도구나 권한 부족: |1' '  - 모델 변경 요청: |1' '  - 재개할 때의 어긋남: |1')

# check_re_trigger <파일> → 재평가 계기 항목 (0건이면 통과)
check_re_trigger() {
  local it
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_TRIG")"
  need_all "$(printf '%s\n' "$it" | head -1)" '재평가 계기 첫 행' "${RET_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$RET_NAMES" '재평가 계기 목록'
  md_subs "$it" "${RET_SUB[@]}"
  re_sents "$it" "${RET_SENT[@]}"
  printf '%s\n' "$it" | grep -E '[0-9]+ ?(번|회|차례)|(두|세|네|다섯|여섯|열) (번|회|차례)' | cut -c1-90 | sed 's/^/재평가 계기에 횟수 기준: /'
}

# 남은 작업만 보는 판단, 유지와 변경, AI가 스스로 바꾸지 않음 (AC1, D1, D9, D11, D12)
REJ_TEXT=('남은 작업만 보고 지금의 진행 방식, 검증 수준, 구현 모델을 `유지`할지 `변경`할지 판단한다'
          '`## 진행 방식`의 `검토`에 있는 관점 넷과 `실행할 수 없는 조합`을 남은 작업에 적용한다'
          'AI는 모델과 진행 방식을 추천만 하고 스스로 바꾸지 않는다'
          '결과가 `유지`든 `변경`이든, 모델을 바꾸지 않아도 `인계`의 `바꾼 값의 기록`대로 적는다')
REJ_NAMES='유지|변경|모델 변경 요청|'
REJ_SUB=('  - 유지: |묻지 않고 이어 가며 계기와 이유를 한 줄로 남긴다'
         '  - 변경: |달라진 것, 바꿔야 하는 이유, `대안`을 보여 준다' '  - 변경: |사용자만 정할 수 있는 사항에는 추천안과 이유를 함께 낸다'
         '  - 변경: |사용자가 고를 때까지 그 계기에 걸린 작업을 이어 가지 않는다'
         '  - 변경: |`반복 실패`와 `도구나 권한 부족`은 지금대로 진행하기 어려운 계기이므로 `변경`으로 판단한다'
         '  - 모델 변경 요청: |`유지`로 판단해도 `대안`을 보여 준다'
         '  - 모델 변경 요청: |사용자가 바꿀 모델을 이미 정했고 `지킬 조건`을 지킬 수 있으면 다시 묻지 않고 `인계`로 간다')
REJ_SENT=("$RE_HEAD_JUDGE|4" '  - 유지: |1' '  - 변경: |4' '  - 모델 변경 요청: |2')

# check_re_judge <파일> → 재평가 항목과 그 항목이 가리키는 `## 진행 방식`의 관점 넷·조합 (0건이면 통과)
check_re_judge() {
  local it
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_JUDGE")"
  need_all "$(printf '%s\n' "$it" | head -1)" '재평가 첫 행' "${REJ_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REJ_NAMES" '재평가 하위 목록'
  md_subs "$it" "${REJ_SUB[@]}"
  re_sents "$it" "${REJ_SENT[@]}"
  need_one "$(md_section "$1")" '진행 방식' "$MD_HEAD_REVIEW"
  need_one "$(md_section "$1")" '진행 방식' "$MD_HEAD_LIMIT"
  md_same "$(md_item "$1" "$MD_HEAD_REVIEW" | md_names | awk -F'|' '{ print NF - 1 }')" 4 '검토의 관점 수'
}

# 대안 셋, 실행할 수 없는 대안의 제외, 필수 검증 유지, 바꾼 방식의 적용 (AC2, D13, D14, D28)
REA_TEXT=('재평가가 `변경`이거나 사용자가 모델 변경을 요청하면' '`현재 모델의 계속 수행`, `모델 변경`, `검증 수준 조정` 가운데 할 수 있는 것을 추천과 함께 보여 준다' '셋은 함께 고를 수 있다'
          '실행할 수 없는 대안은 빼고 뺀 이유를 적는다' '셋 다 할 수 없으면 `## 진행 방식`의 `완료 보고`에 있는 `지킬 수 없을 때`를 따른다')
REA_NAMES='현재 모델의 계속 수행|모델 변경|검증 수준 조정|바꾼 방식의 적용|'
REA_SUB=('  - 현재 모델의 계속 수행: |지금 모델로 남은 작업을 이어 간다' '  - 현재 모델의 계속 수행: |effort를 바꾸는 것도 여기에 든다'
         '  - 모델 변경: |모델 후보와 역량의 근거는 `## 진행 방식`의 `구현 모델 후보`를 따른다' '  - 모델 변경: |바꾸기 전에 `지킬 조건`을 확인한다'
         '  - 검증 수준 조정: |독립 검증을 더하거나 뺄 수 있다'
         '  - 검증 수준 조정: |AC 판정에 필요한 `필수 검증`(`## 진행 방식`의 `완료 보고`)은 줄이지 않는다'
         '  - 바꾼 방식의 적용: |바꾼 값은 남은 단계부터 적용한다')
REA_DEEP_NAMES='새로 받는 계획 감사|기록을 남기는 방식으로 바꾼 즉시 수행|함께 보여 줄 것|'
REA_DEEP=('    - 새로 받는 계획 감사: |다음 일반 Task를 시작하기 전에 받는다'
          '    - 기록을 남기는 방식으로 바꾼 즉시 수행: |"새 이슈 시작 시" 1단계부터 진행한다'
          '    - 기록을 남기는 방식으로 바꾼 즉시 수행: |이미 고친 변경은 되돌리지 않고 계획에 적는다'
          '    - 함께 보여 줄 것: |즉시 수행에서 기록을 남기는 방식으로 바꾸는 대안에는 `## 진행 방식`의 `제시`에 있는 `옮겨질 active 이슈`를 함께 적는다'
          '    - 함께 보여 줄 것: |앞서 파일을 고친 모델을 대화에서 알 수 없으면 이때 함께 묻는다'
          '    - 기록을 남기는 방식으로 바꾼 즉시 수행: |이미 고친 변경의 AC는 판정 수단으로 기존 판정을 권장하고, 이미 커밋한 변경이면 새로 쓴 테스트도 기존 판정으로 적는다'
          '    - 기록을 남기는 방식으로 바꾼 즉시 수행: |실패 확인은 고치기 전의 커밋에서 그 판정을 실행해 한다')
REA_SENT=("$RE_HEAD_ALT|4" '  - 현재 모델의 계속 수행: |2' '  - 모델 변경: |2' '  - 검증 수준 조정: |2' '  - 바꾼 방식의 적용: |1'
          '    - 새로 받는 계획 감사: |1' '    - 기록을 남기는 방식으로 바꾼 즉시 수행: |4' '    - 함께 보여 줄 것: |2')

# check_re_alt <파일> → 대안 항목, 대안을 내는 계기, 가리키는 `## 진행 방식`의 자리 (0건이면 통과)
check_re_alt() {
  local it s
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_ALT")"
  need_all "$(printf '%s\n' "$it" | head -1)" '대안 첫 행' "${REA_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REA_NAMES" '대안 하위 목록'
  md_subs "$it" "${REA_SUB[@]}" "${REA_DEEP[@]}"
  md_same "$(printf '%s\n' "$it" | item_block '  - 바꾼 방식의 적용: ' | re_deep_names)" "$REA_DEEP_NAMES" '바꾼 방식의 적용 목록'
  re_sents "$it" "${REA_SENT[@]}"
  # 반복 실패·도구 부족·모델 변경 요청에서 대안을 낸다 (AC2)
  it="$(re_item "$1" "$RE_HEAD_JUDGE")"
  md_subs "$it" "${REJ_SUB[1]}" "${REJ_SUB[4]}" "${REJ_SUB[5]}"
  s="$(md_section "$1")"
  need_one "$s" '진행 방식' "$MD_HEAD_MODEL"
  need_one "$(printf '%s\n' "$s" | item_span "$MD_HEAD_SHOW")" '제시' '  - 옮겨질 active 이슈: '
  need_one "$(printf '%s\n' "$s" | item_span "$MD_HEAD_DONE")" '완료 보고' '  - 필수 검증: '
  need_one "$(printf '%s\n' "$s" | item_span "$MD_HEAD_DONE")" '완료 보고' '  - 지킬 수 없을 때: '
}

# 이미 묻거나 멈추는 자리의 질문에 합치고 재개 확인과는 따로 묻는다. 연결 문장 셋 (AC1, D6, D15)
REQ_TEXT=('같은 일로 이미 묻거나 멈추기로 정한 자리가 있으면 그 질문에 재평가의 결과를 더해 한 번에 묻는다' '그 자리의 선택지와 처리 규칙은 바꾸지 않는다')
REQ_NAMES='합치는 자리|재개 확인|'
REQ_SUB=('  - 합치는 자리: |`## 작업 진행 중`의 `변경 통제`에 있는 확장과 완화, `## 위임 경로`의 `중단 조건`, `## 감사 자동 호출`의 `멈추는 조건`, `## 진행 방식`의 `즉시 수행`에 있는 `범위 이탈`이다'
         '  - 재개 확인: |모델이나 진행 방식을 바꿀지 묻는 질문은 `--resume`의 재개 확인에 합치지 않고 그보다 먼저 따로 묻는다')
REQ_SENT=("$RE_HEAD_ASK|2" '  - 합치는 자리: |1' '  - 재개 확인: |1')
REQ_PTR_HEAD='- **재평가와 인계**: '
REQ_PTR='`## 재평가와 인계`의 `재평가 계기`가 드러나거나 모델을 바꾸면 그 절을 따른다'
REQ_CTRL='확장과 완화를 물을 때는 `## 재평가와 인계`의 `질문 합치기`대로 재평가의 결과를 더한다'
REQ_L0='이유와 대안은 `## 재평가와 인계`의 `재평가`와 `대안`대로 낸다'

# check_re_ask <파일> → 질문 합치기 항목, 합치는 자리의 이름, 연결 문장 셋의 자리 (0건이면 통과)
check_re_ask() {
  local it w
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_ASK")"
  need_all "$(printf '%s\n' "$it" | head -1)" '질문 합치기 첫 행' "${REQ_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REQ_NAMES" '질문 합치기 하위 목록'
  md_subs "$it" "${REQ_SUB[@]}"
  re_sents "$it" "${REQ_SENT[@]}"
  w="$(h2_section "$1" '작업 진행 중')"
  need_one "$w" '작업 진행 중' "$REQ_PTR_HEAD"
  need_all "$(printf '%s\n' "$w" | item_block "$REQ_PTR_HEAD")" '작업 진행 중의 재평가와 인계 항목' "$REQ_PTR"
  need_one "$(control_block "$1")" '변경 통제' '  - **확장**: '
  need_one "$(control_block "$1")" '변경 통제' '  - **완화**: '
  need_all "$(control_block "$1" | head -1)" '변경 통제 첫 행' "$REQ_CTRL"
  need_all "$(md_item "$1" "$MD_HEAD_L0" | item_block '  - 범위 이탈: ')" '즉시 수행의 범위 이탈' "$REQ_L0"
  need_one "$(dl_section "$1")" '위임 경로' "$DS_STOP_HEAD"
  need_one "$(ah_section "$1")" '감사 자동 호출' '- **멈추는 조건**: '
}

# 변형: 절의 자리, 항목 순서, 목록 추가·삭제, 뜻을 바꾼 문장, 예외 문장, 연결 문장의 다른 자리
awk '/^## 재평가와 인계$/ { s = 1 } s && /^## / && !/^## 재평가와 인계$/ { s = 0 } s { buf = buf $0 "\n"; next } { print } END { printf "%s", buf }' \
  "$SKILL" > "$sandbox/re-sec-end.md"
move_item "$RE_HEAD_JUDGE" "$RE_HEAD_TRIG" > "$sandbox/re-swap.md"
add_after "$RE_HEAD_ASK" '- **점수**: 남은 작업에 점수를 매긴다.' > "$sandbox/re-extra-item.md"
move_item "$RE_HEAD_TRIG"  '## 진행 루프' > "$sandbox/re-trig-out.md"
move_item "$RE_HEAD_JUDGE" '## 진행 루프' > "$sandbox/re-judge-out.md"
move_item "$RE_HEAD_ALT"   '## 진행 루프' > "$sandbox/re-alt-out.md"
move_item "$RE_HEAD_ASK"   '## 진행 루프' > "$sandbox/re-ask-out.md"
add_after '  - 재개할 때의 어긋남: ' '  - 작업량 증가: 바꿀 파일이 많아진다.' > "$sandbox/re-trig-extra.md"
drop_row '  - 도구나 권한 부족: ' > "$sandbox/re-trig-less.md"
sub_literal "$SKILL" '횟수 기준은 두지 않는다' '같은 실패가 세 번 이어지면 계기로 본다' > "$sandbox/re-trig-count.md"
sub_literal "$SKILL" '지금 방법으로 진행하기 어렵다. 횟수' '지금 방법으로 진행하기 어렵다(3회 이상). 횟수' > "$sandbox/re-trig-count2.md"
sub_literal "$SKILL" '추천만 하고 스스로 바꾸지 않는다' '추천하고, 사용자가 답하지 않으면 스스로 바꾼다' > "$sandbox/re-judge-self.md"
sub_literal "$SKILL" '추천만 하고 스스로 바꾸지 않는다.' '추천만 하고 스스로 바꾸지 않는다. 작은 변경은 스스로 바꾼다.' > "$sandbox/re-judge-except.md"
sub_literal "$SKILL" '남은 작업만 보고 지금의' '이슈 전체를 보고 지금의' > "$sandbox/re-judge-all.md"
sub_literal "$SKILL" '그 계기에 걸린 작업을 이어 가지 않는다' '그 계기에 걸린 작업을 이어 간다' > "$sandbox/re-judge-go.md"
sub_literal "$SKILL" '  - 유지: 묻지 않고 이어 가며' '  - 유지: 이어 갈지 물은 뒤' > "$sandbox/re-judge-askkeep.md"
sub_literal "$SKILL" "${REJ_TEXT[3]}" '모델을 바꿀 때만 `인계`의 `바꾼 값의 기록`대로 적는다' > "$sandbox/re-judge-modelonly.md"
sub_literal "$SKILL" '(`## 진행 방식`의 `완료 보고`)은 줄이지 않는다' '(`## 진행 방식`의 `완료 보고`)도 줄일 수 있다' > "$sandbox/re-alt-cut.md"
sub_literal "$SKILL" '실행할 수 없는 대안은 빼고 뺀 이유를 적는다' '실행할 수 없는 대안도 함께 보여 준다' > "$sandbox/re-alt-all.md"
drop_row '  - 현재 모델의 계속 수행: ' > "$sandbox/re-alt-less.md"
add_after '  - 검증 수준 조정: ' '  - 검증 생략: 검증을 건너뛰고 완료로 적는다.' > "$sandbox/re-alt-extra.md"
drop_row '    - 함께 보여 줄 것: ' > "$sandbox/re-alt-noshow.md"
sub_literal "$SKILL" "${REA_DEEP[5]#*|}" '이미 고친 변경의 AC는 이미 커밋한 변경이어도 판정 수단으로 새 테스트를 권장한다' > "$sandbox/re-alt-newtest.md"
sub_literal "$SKILL" "${REA_DEEP[6]#*|}" '실패 확인은 하지 않는다' > "$sandbox/re-alt-nofail.md"
sub_literal "$SKILL" '재평가의 결과를 더해 한 번에 묻는다' '재평가의 결과를 따로 한 번 더 묻는다' > "$sandbox/re-ask-twice.md"
sub_literal "$SKILL" '재개 확인에 합치지 않고 그보다 먼저 따로 묻는다' '재개 확인에 합쳐 묻는다' > "$sandbox/re-ask-resume.md"
sub_literal "$SKILL" '그 자리의 선택지와 처리 규칙은 바꾸지 않는다' '그 자리의 선택지는 `대안`으로 바꾼다' > "$sandbox/re-ask-options.md"
move_item "$REQ_PTR_HEAD" '## 작업 진행 중' > "$sandbox/re-ask-ptr-out.md"
drop_literal "$SKILL" " ${REQ_CTRL}." | P="$REQ_CTRL" awk '{ print } index($0, "  - **구체화**: AC가") == 1 { print "  - **재평가**: " ENVIRON["P"] "." }' > "$sandbox/re-ask-ctrl-sub.md"
drop_literal "$SKILL" " ${REQ_L0}." | P="$REQ_L0" awk '{ print } index($0, "  - 결과 보고: ") == 1 { print "    " ENVIRON["P"] "." }' > "$sandbox/re-ask-l0-sub.md"
for v in re-sec-end re-swap re-extra-item re-trig-out re-judge-out re-alt-out re-ask-out re-trig-extra re-trig-less re-trig-count re-trig-count2 \
         re-judge-self re-judge-except re-judge-all re-judge-go re-judge-askkeep re-judge-modelonly re-alt-cut re-alt-all re-alt-less re-alt-extra re-alt-noshow re-alt-newtest re-alt-nofail \
         re-ask-twice re-ask-resume re-ask-options re-ask-ptr-out re-ask-ctrl-sub re-ask-l0-sub; do
  variant_differs "$SKILL" "$sandbox/$v.md" "재평가 사전 점검: $v"
done

assert_structure check_re_trigger "$SKILL"                      pass "재평가 계기: 실제 SKILL.md 통과"
assert_structure check_re_trigger "$sandbox/re-sec-end.md"      fail "재평가 계기: 절을 파일 끝으로 이동 격추"
assert_structure check_re_trigger "$sandbox/re-swap.md"         fail "재평가 계기: 항목 순서 교환 격추"
assert_structure check_re_trigger "$sandbox/re-extra-item.md"   fail "재평가 계기: 목록 밖 항목 추가 격추"
assert_structure check_re_trigger "$sandbox/re-trig-out.md"     fail "재평가 계기: 항목의 자리 이동 격추"
assert_structure check_re_trigger "$sandbox/re-trig-extra.md"   fail "재평가 계기: 계기 추가 격추"
assert_structure check_re_trigger "$sandbox/re-trig-less.md"    fail "재평가 계기: 계기 삭제 격추"
assert_structure check_re_trigger "$sandbox/re-trig-count.md"   fail "재평가 계기: 횟수 기준으로 바꾸기 격추"
assert_structure check_re_trigger "$sandbox/re-trig-count2.md"  fail "재평가 계기: 문구를 남긴 채 횟수 기준 추가 격추"
drop_cases check_re_trigger '재평가 계기' "$RE_HEAD_TRIG" "${RE_INTRO[@]}" "${RET_TEXT[@]}"
md_sub_cases check_re_trigger '재평가 계기' "${RET_SUB[@]}"

assert_structure check_re_judge "$SKILL"                        pass "재평가 판단: 실제 SKILL.md 통과"
assert_structure check_re_judge "$sandbox/re-judge-out.md"      fail "재평가 판단: 항목의 자리 이동 격추"
assert_structure check_re_judge "$sandbox/re-judge-self.md"     fail "재평가 판단: AI가 스스로 바꾸게 한 사본 격추"
assert_structure check_re_judge "$sandbox/re-judge-except.md"   fail "재평가 판단: 스스로 바꾸는 예외 문장 추가 격추"
assert_structure check_re_judge "$sandbox/re-judge-all.md"      fail "재평가 판단: 이슈 전체를 보게 한 사본 격추"
assert_structure check_re_judge "$sandbox/re-judge-go.md"       fail "재평가 판단: 고르기 전에 이어 가게 한 사본 격추"
assert_structure check_re_judge "$sandbox/re-judge-askkeep.md"  fail "재평가 판단: 유지여도 묻게 한 사본 격추"
assert_structure check_re_judge "$sandbox/re-judge-modelonly.md"  fail "재평가 판단: 모델을 바꿀 때만 바꾼 값을 적는 사본 격추"
assert_structure check_re_judge "$sandbox/md-extra-view.md"     fail "재평가 판단: 가리키는 검토 관점의 수가 달라진 사본 격추"
drop_cases check_re_judge '재평가 판단' "$RE_HEAD_JUDGE" "${REJ_TEXT[@]}" "$MD_HEAD_LIMIT"
md_sub_cases check_re_judge '재평가 판단' "${REJ_SUB[@]}"

assert_structure check_re_alt "$SKILL"                       pass "재평가 대안: 실제 SKILL.md 통과"
assert_structure check_re_alt "$sandbox/re-alt-out.md"       fail "재평가 대안: 항목의 자리 이동 격추"
assert_structure check_re_alt "$sandbox/re-alt-cut.md"       fail "재평가 대안: 필수 검증을 줄이는 사본 격추"
assert_structure check_re_alt "$sandbox/re-alt-all.md"       fail "재평가 대안: 실행할 수 없는 대안을 보여 주는 사본 격추"
assert_structure check_re_alt "$sandbox/re-alt-less.md"      fail "재평가 대안: 대안 삭제 격추"
assert_structure check_re_alt "$sandbox/re-alt-extra.md"     fail "재평가 대안: 목록 밖 대안 추가 격추"
assert_structure check_re_alt "$sandbox/re-alt-noshow.md"    fail "재평가 대안: 옮겨질 이슈와 앞 모델의 질문 삭제 격추"
assert_structure check_re_alt "$sandbox/re-alt-newtest.md"   fail "재평가 대안: 이미 커밋한 변경에 새 테스트를 권장하는 사본 격추"
assert_structure check_re_alt "$sandbox/re-alt-nofail.md"    fail "재평가 대안: 고치기 전의 커밋에서 실패를 확인하지 않는 사본 격추"
drop_cases check_re_alt '재평가 대안' "$RE_HEAD_ALT" "${REA_TEXT[@]}" '  - 옮겨질 active 이슈: '
md_sub_cases check_re_alt '재평가 대안' "${REA_SUB[@]}" "${REA_DEEP[@]}" "${REJ_SUB[4]}" "${REJ_SUB[5]}"

assert_structure check_re_ask "$SKILL"                       pass "재평가 질문: 실제 SKILL.md 통과"
assert_structure check_re_ask "$sandbox/re-ask-out.md"       fail "재평가 질문: 항목의 자리 이동 격추"
assert_structure check_re_ask "$sandbox/re-ask-twice.md"     fail "재평가 질문: 같은 일을 두 번 묻게 한 사본 격추"
assert_structure check_re_ask "$sandbox/re-ask-resume.md"    fail "재평가 질문: 재개 확인에 합친 사본 격추"
assert_structure check_re_ask "$sandbox/re-ask-options.md"   fail "재평가 질문: 그 자리의 선택지를 바꾸는 사본 격추"
assert_structure check_re_ask "$sandbox/re-ask-ptr-out.md"   fail "재평가 질문: 작업 진행 중 연결 문장의 다른 절 이동 격추"
assert_structure check_re_ask "$sandbox/re-ask-ctrl-sub.md"  fail "재평가 질문: 변경 통제 연결 문장의 하위 항목 이동 격추"
assert_structure check_re_ask "$sandbox/re-ask-l0-sub.md"    fail "재평가 질문: 범위 이탈 연결 문장의 다른 항목 이동 격추"
drop_cases check_re_ask '재평가 질문' "$RE_HEAD_ASK" "${REQ_TEXT[@]}" "$REQ_PTR_HEAD" "$REQ_PTR" "$REQ_CTRL" "$REQ_L0"
md_sub_cases check_re_ask '재평가 질문' "${REQ_SUB[@]}"

# --- 재평가와 인계: 지킬 조건과 계획 모델 기록 (issue #179) -------------------------------------
#
# 모델이 바뀌어도 승인 범위, 감사 독립성, 필수 검증을 지킨다(AC8, D4, D10, D19, D24). 직접 실행한 감사의 벤더 확인은 두 감사가 모두 지나는
# `## 진행 루프`의 `검증 기록` 한 곳에서 부르고, 쓰지 않는 리포트의 이름 규칙은 `## 감사 자동 호출`의 원본만 가리킨다.

RE_HEAD_KEEP='- **지킬 조건**: '
REK_TEXT=('승인 범위, 감사 독립성, 필수 검증 셋이며 모델을 바꾸기 전과 재개할 때 본다'
          '하나라도 지킬 수 없으면 기존 승인만으로 그 단계를 진행하지 않고 사용자의 선택을 받는다')
REK_NAMES='승인 범위|감사 독립성|쓰지 않는 리포트|필수 검증|지킬 수 없을 때|'
REK_SUB=('  - 승인 범위: |모델이 바뀌어도 이미 받은 승인의 범위를 넓히지 않는다'
         '  - 승인 범위: |기존 선택과 승인이 유효하면 같은 내용을 다시 묻지 않고, 기존 중단 조건에 해당하면 멈춘다'
         '  - 승인 범위: |승인받은 행동을 지금 환경에서 할 수 있는지도 본다'
         '  - 승인 범위: |할 수 없다고 다른 방법으로 바꾸거나 범위를 넓히지 않는다'
         '  - 감사 독립성: |계획 감사는 summary `계획 모델` 행의 모든 벤더와, 구현 감사는 `구현 모델` 행과 Task별 `수행 모델`의 모든 벤더와 견준다'
         '  - 감사 독립성: |바꿀 모델의 벤더가 남은 감사를 맡을 모델의 벤더와 겹치면 바꾸기 전에 알리고, 맡을 모델을 모르면 `확인 필요`로 적는다'
         '  - 감사 독립성: |사용자가 직접 실행한 감사의 리포트는 검토하거나 summary에 적기 전에 머리말 `감사 모델`의 벤더를 같은 기준으로 견준다'
         '  - 감사 독립성: |자동 호출로 받은 리포트는 `## 감사 자동 호출`의 `리포트 확인`을 따른다'
         '  - 쓰지 않는 리포트: |직접 실행한 감사의 리포트에서 벤더가 겹치거나 벤더를 읽을 수 없으면 사용자에게 알리고, 그 리포트로 검증을 마치지 않는다'
         '  - 쓰지 않는 리포트: |리포트는 지우지 않고 `## 감사 자동 호출`의 `쓰지 않는 리포트`에 있는 이름과 자리로 바꿔 보존한다'
         '  - 쓰지 않는 리포트: |감사 결과를 summary `모델 기록`의 audit 모델 행, `루프 기록`, `계획 감사` 줄에 적지 않고, 사용자가 audit 모델 행에 이미 적었으면 알리고 비운다'
         '  - 쓰지 않는 리포트: |그 감사는 받지 않은 것으로 본다'
         '  - 쓰지 않는 리포트: |다른 벤더 모델로 다시 받을 수 없으면 `지킬 수 없을 때`를 따른다'
         '  - 필수 검증: |이어 갈 모델이 `## 진행 방식`의 `완료 보고`에 있는 `필수 검증`을 실행할 도구와 권한이 있는지 본다'
         '  - 필수 검증: |없으면 그 검증을 건너뛰거나 통과로 적지 않는다'
         '  - 지킬 수 없을 때: |그 단계를 진행하지 않고 `재평가`의 `변경`으로 다룬다'
         '  - 지킬 수 없을 때: |위임 경로는 이 절의 `위임 경로`를 따른다'
         '  - 감사 독립성: |감사를 받을 때의 기록과 견주며, 그 뒤에 더해진 모델 때문에 이미 받은 감사를 다시 견주지 않는다')
REK_SENT=("$RE_HEAD_KEEP|2" '  - 승인 범위: |4' '  - 감사 독립성: |5' '  - 쓰지 않는 리포트: |5' '  - 필수 검증: |2' '  - 지킬 수 없을 때: |2')
REK_LOOP_HEAD='- **검증 기록**: '
REK_LOOP='사용자가 직접 실행한 감사의 리포트는 `--response`로 검토하거나 여기에 적기 전에 `## 재평가와 인계`의 `지킬 조건`대로 감사 모델의 벤더를 확인한다'

# check_re_keep <파일> → 지킬 조건 항목, `검증 기록`의 연결 문장, 가리키는 이름 규칙과 필수 검증의 원본 (0건이면 통과)
check_re_keep() {
  local it
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_KEEP")"
  need_all "$(printf '%s\n' "$it" | head -1)" '지킬 조건 첫 행' "${REK_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REK_NAMES" '지킬 조건 하위 목록'
  md_subs "$it" "${REK_SUB[@]}"
  re_sents "$it" "${REK_SENT[@]}"
  need_one "$(loop_part "$1" '')" '진행 루프 첫머리' "$REK_LOOP_HEAD"
  need_all "$(loop_part "$1" '' | item_block "$REK_LOOP_HEAD")" '검증 기록' "$REK_LOOP"
  md_subs "$(ah_item "$1" "$AH_HEAD_REPORT")" "${AHV_SUB[4]}" "${AHV_SUB[5]}" "${AHV_SUB[6]}"
  re_section "$1" | grep -F 'rejected-' | cut -c1-90 | sed 's/^/재평가와 인계 절에 쓰지 않는 리포트의 이름 형식 사본: /'
  need_one "$(md_item "$1" "$MD_HEAD_DONE")" '완료 보고' '  - 필수 검증: '
}

# `계획 모델` 행에 쓰거나 고친 모델을 모두, 고치기 전에 적고 계획 감사를 그 모든 벤더와 견준다 (AC8, D10, D23, D28)
RPM_HEAD='  - **구현 AI가 채운다**: '
RPM_NAMES='계획 모델 행|이어 적기|재개한 모델|고치기 전에 적기|summary가 없던 때|'
RPM_SUB=('    - 계획 모델 행: |대표값 하나만 두지 않고 spec이나 plan을 쓰거나 고친 모델을 모두 적는다'
         '    - 계획 모델 행: |spec이나 plan을 고치는 모델은 고치기 전에 자기 모델과 effort를 적는다'
         '    - 계획 모델 행: |계획 단계를 이어 가기로 사용자가 정한 모델은 문서를 고치기 전이라도 그때 더한다'
         '    - 계획 모델 행: |체크박스, `확인` 칸, `이관` 줄만 바꾼 모델은 적지 않는다'
         '    - 이어 적기: |`계획 모델` 행이나 Task별 `수행 모델`·`수행 effort`에 앞 모델이 적혀 있으면 ` / `로 이어 적고 모델과 effort를 위치로 대응시킨다'
         '    - 이어 적기: |이미 있는 모델과 effort의 조합은 더하지 않는다'
         '    - 이어 적기: |고치지 못하고 끊긴 모델의 기록도 지우지 않는다'
         '    - 재개한 모델: |`## 재평가와 인계`의 `재개할 때의 대조`를 마친 뒤에 적는다'
         '    - 재개한 모델: |먼저 적으면 자기 기록과 견주게 되기 때문이다')
RPM_SENT=("$RPM_HEAD|2" '    - 계획 모델 행: |4' '    - 이어 적기: |3' '    - 재개한 모델: |2')
RPM_IND='  - 계획 감사: |계획에 여러 벤더가 관여했으면 그 벤더 모두와 다른 벤더 모델로 받는다'
RPM_VENDOR='  - 벤더 확인: |`계획 모델` 행에 모델이 여럿이면 나열된 모든 벤더와 견준다'

# check_re_plan_model <파일> → `구현 AI가 채운다`의 하위 항목, 독립 검증과 벤더 확인의 모든 벤더 비교 (0건이면 통과)
check_re_plan_model() {
  local w it
  w="$(h2_section "$1" '작업 진행 중')"
  need_one "$w" '작업 진행 중' "$RPM_HEAD"
  it="$(printf '%s\n' "$w" | item_block "$RPM_HEAD")"
  md_same "$(printf '%s\n' "$it" | re_deep_names)" "$RPM_NAMES" '구현 AI가 채운다 하위 목록'
  md_subs "$it" "${RPM_SUB[@]}"
  re_sents "$it" "${RPM_SENT[@]}"
  it="$(md_item "$1" "$MD_HEAD_IND")"
  md_subs "$it" "$RPM_IND"
  re_sents "$it" '  - 계획 감사: |2'
  it="$(ah_item "$1" "$AH_HEAD_REPORT")"
  md_subs "$it" "$RPM_VENDOR"
  re_sents "$it" '  - 벤더 확인: |3'
}

# summary 템플릿의 `모델 기록` 주석과 `계획 모델` 행의 두 칸
RPM_TPL=('`계획 모델` 행만 예외로, 대표값 대신 spec이나 plan을 쓰거나 고친 모델을 모두 적는다'
         '모델마다 "벤더, 모델명 (모델 ID)"를 ` / `로 이어 적고 effort 칸도 같은 순서로 잇는다'
         '계획 audit 모델의 벤더는 계획 감사를 받을 때 이 행에 있던 모든 벤더와 달라야 한다')
RPM_TPL_MODEL='쓰거나 고친 모델이 여럿이면 ` / `로 이어 모두 적는다'
RPM_TPL_EFFORT='모델이 여럿이면 모델 칸과 같은 순서로 ` / `로 잇는다'

# rpm_cell <summary 템플릿> <칸 번호> → `계획 모델` 행의 그 칸 (3 = 모델 칸, 4 = effort 칸)
rpm_cell() { awk -F'|' -v c="$2" 'index($0, "| 계획 모델 |") == 1 { print $c }' "$1"; }

# check_re_plan_model_tpl <summary 템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_re_plan_model_tpl() {
  need_all "$(h2_section "$1" '모델 기록' | awk '/^<!--$/ { f = 1; next } /^-->$/ { exit } f')" '모델 기록 주석' "${RPM_TPL[@]}"
  need_all "$(rpm_cell "$1" 3)" '계획 모델 행의 모델 칸' "$RPM_TPL_MODEL"
  need_all "$(rpm_cell "$1" 4)" '계획 모델 행의 effort 칸' "$RPM_TPL_EFFORT"
}

# 변형: 항목과 연결 문장의 자리 이동, 조건 삭제, 기존 승인으로 진행, 쓰지 않는 리포트를 그대로 두기, 대표값만 견주기, 고친 뒤에 적기
move_item "$RE_HEAD_KEEP" '## 진행 루프' > "$sandbox/rk-out.md"
drop_row '  - 승인 범위: ' > "$sandbox/rk-no-scope.md"
drop_row '  - 감사 독립성: ' > "$sandbox/rk-no-indep.md"
drop_row '  - 필수 검증: 이어 갈 모델' > "$sandbox/rk-no-verify.md"
add_after '  - 승인 범위: ' '  - 모델 등급: 등급이 높은 모델이면 승인을 다시 받지 않는다.' > "$sandbox/rk-extra.md"
sub_literal "$SKILL" "${REK_TEXT[1]}" '하나라도 지킬 수 없어도 기존 승인으로 그 단계를 진행한다' > "$sandbox/rk-go.md"
sub_literal "$SKILL" "${REK_TEXT[1]}." "${REK_TEXT[1]}. 급한 작업은 기존 승인으로 진행한다." > "$sandbox/rk-except.md"
sub_literal "$SKILL" "${REK_SUB[3]#*|}" '할 수 없으면 할 수 있는 다른 방법으로 바꾼다' > "$sandbox/rk-widen.md"
sub_literal "$SKILL" "${REK_SUB[4]#*|}" '계획 감사는 summary `계획 모델` 행의 대표 벤더와, 구현 감사는 `구현 모델` 행의 벤더와 견준다' > "$sandbox/rk-main-only.md"
sub_literal "$SKILL" "${REK_SUB[6]#*|}" '사용자가 직접 실행한 감사의 리포트는 summary에 적은 뒤에 머리말 `감사 모델`의 벤더를 같은 기준으로 견준다' > "$sandbox/rk-late.md"
sub_literal "$SKILL" "${REK_SUB[8]#*|}" '직접 실행한 감사의 리포트에서 벤더가 겹치면 그 사실을 표시하고 그 리포트로 검증을 마친다' > "$sandbox/rk-use.md"
sub_literal "$SKILL" "${REK_SUB[9]#*|}" '리포트는 이름을 바꾸지 않고 그대로 둔다' > "$sandbox/rk-keepname.md"
sub_literal "$SKILL" "${REK_SUB[10]#*|}" '감사 결과를 summary `모델 기록`의 audit 모델 행, `루프 기록`, `계획 감사` 줄에 적는다' > "$sandbox/rk-record.md"
sub_literal "$SKILL" "${REK_SUB[14]#*|}" '없으면 그 검증을 건너뛰고 통과로 적는다' > "$sandbox/rk-skip.md"
sub_literal "$SKILL" "${REK_SUB[17]#*|}" '지금 기록과 견주며, 그 뒤에 더해진 모델이 있으면 이미 받은 감사도 다시 견준다' > "$sandbox/rk-recheck.md"
sub_literal "$SKILL" "${REK_SUB[9]#*|}." "${REK_SUB[9]#*|}. 이름은 \`issue-<번호>-rejected-audit-report-<n>.md\`이다." > "$sandbox/rk-copy.md"
drop_literal "$SKILL" " ${REK_LOOP}." | P="$REK_LOOP" awk '{ print } index($0, "- **감사 전 커밋**: ") == 1 { print "  - " ENVIRON["P"] "." }' > "$sandbox/rk-loop-sub.md"
sub_literal "$SKILL" "${RPM_SUB[0]#*|}" 'spec과 plan을 쓴 대표 모델 하나를 적는다' > "$sandbox/rp-main.md"
sub_literal "$SKILL" "${RPM_SUB[1]#*|}" 'spec이나 plan을 고치는 모델은 고친 뒤에 자기 모델과 effort를 적는다' > "$sandbox/rp-late.md"
sub_literal "$SKILL" "${RPM_SUB[3]#*|}." "${RPM_SUB[3]#*|}. 문장 한두 개만 고친 모델도 적지 않는다." > "$sandbox/rp-except.md"
sub_literal "$SKILL" "${RPM_SUB[6]#*|}" '고치지 못하고 끊긴 모델의 기록은 지운다' > "$sandbox/rp-erase.md"
sub_literal "$SKILL" "${RPM_VENDOR#*|}" '`계획 모델` 행에 모델이 여럿이면 첫 벤더와 견준다' > "$sandbox/rp-first.md"
drop_literal "$SKILL" " ${RPM_IND#*|}." | P="${RPM_IND#*|}" awk '{ print } index($0, "  - 생략한 대상: ") == 1 { print "    " ENVIRON["P"] "." }' > "$sandbox/rp-ind-out.md"
add_after '    - 재개한 모델: ' '    - 작은 수정: 적지 않아도 된다.' > "$sandbox/rp-extra.md"
for v in rk-out rk-no-scope rk-no-indep rk-no-verify rk-extra rk-go rk-except rk-widen rk-main-only rk-late rk-use rk-keepname rk-record rk-skip rk-recheck rk-copy rk-loop-sub \
         rp-main rp-late rp-except rp-erase rp-first rp-ind-out rp-extra; do
  variant_differs "$SKILL" "$sandbox/$v.md" "지킬 조건 사전 점검: $v"
done

assert_structure check_re_keep "$SKILL"                      pass "지킬 조건: 실제 SKILL.md 통과"
assert_structure check_re_keep "$sandbox/rk-out.md"          fail "지킬 조건: 항목의 자리 이동 격추"
assert_structure check_re_keep "$sandbox/rk-no-scope.md"     fail "지킬 조건: 승인 범위 조건 삭제 격추"
assert_structure check_re_keep "$sandbox/rk-no-indep.md"     fail "지킬 조건: 감사 독립성 조건 삭제 격추"
assert_structure check_re_keep "$sandbox/rk-no-verify.md"    fail "지킬 조건: 필수 검증 조건 삭제 격추"
assert_structure check_re_keep "$sandbox/rk-extra.md"        fail "지킬 조건: 목록 밖 하위 항목 추가 격추"
assert_structure check_re_keep "$sandbox/rk-go.md"           fail "지킬 조건: 지킬 수 없어도 기존 승인으로 진행하는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-except.md"       fail "지킬 조건: 기존 승인으로 진행하는 예외 문장 추가 격추"
assert_structure check_re_keep "$sandbox/rk-widen.md"        fail "지킬 조건: 승인받은 행동을 다른 방법으로 바꾸는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-main-only.md"    fail "지킬 조건: 대표 벤더만 견주는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-late.md"         fail "지킬 조건: summary에 적은 뒤에 벤더를 확인하는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-use.md"          fail "지킬 조건: 벤더가 겹친 리포트로 검증을 마치는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-keepname.md"     fail "지킬 조건: 쓰지 않는 리포트를 그대로 두는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-record.md"       fail "지킬 조건: 쓰지 않는 리포트를 summary에 적는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-skip.md"         fail "지킬 조건: 실행할 수 없는 필수 검증을 통과로 적는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-recheck.md"      fail "지킬 조건: 뒤에 더해진 모델로 이미 받은 감사를 다시 견주는 사본 격추"
assert_structure check_re_keep "$sandbox/rk-copy.md"         fail "지킬 조건: 리포트 이름 형식을 옮겨 적은 사본 격추"
assert_structure check_re_keep "$sandbox/rk-loop-sub.md"     fail "지킬 조건: 검증 기록 연결 문장의 다른 항목 이동 격추"
drop_cases check_re_keep '지킬 조건' "$RE_HEAD_KEEP" "${REK_TEXT[@]}" "$REK_LOOP_HEAD" "$REK_LOOP" "${AHV_SUB[4]#*|}"
md_sub_cases check_re_keep '지킬 조건' "${REK_SUB[@]}"

assert_structure check_re_plan_model "$SKILL"                  pass "계획 모델 기록: 실제 SKILL.md 통과"
assert_structure check_re_plan_model "$sandbox/rp-main.md"     fail "계획 모델 기록: 대표 모델 하나만 적는 사본 격추"
assert_structure check_re_plan_model "$sandbox/rp-late.md"     fail "계획 모델 기록: 고친 뒤에 적게 한 사본 격추"
assert_structure check_re_plan_model "$sandbox/rp-except.md"   fail "계획 모델 기록: 적지 않는 모델을 늘리는 예외 문장 추가 격추"
assert_structure check_re_plan_model "$sandbox/rp-erase.md"    fail "계획 모델 기록: 끊긴 모델의 기록을 지우는 사본 격추"
assert_structure check_re_plan_model "$sandbox/rp-first.md"    fail "계획 모델 기록: 벤더 확인에서 첫 벤더만 견주는 사본 격추"
assert_structure check_re_plan_model "$sandbox/rp-ind-out.md"  fail "계획 모델 기록: 독립 검증 연결 문장의 다른 항목 이동 격추"
assert_structure check_re_plan_model "$sandbox/rp-extra.md"    fail "계획 모델 기록: 목록 밖 하위 항목 추가 격추"
drop_cases check_re_plan_model '계획 모델 기록' "$RPM_HEAD"
md_sub_cases check_re_plan_model '계획 모델 기록' "${RPM_SUB[@]}" "$RPM_IND" "$RPM_VENDOR"

sub_literal "$SUMMARY_TPL" "${RPM_TPL[2]}" '계획 audit 모델의 벤더는 이 행의 모든 벤더와 달라야 한다' > "$sandbox/rp-tpl-now.md"
variant_differs "$SUMMARY_TPL" "$sandbox/rp-tpl-now.md" "계획 모델 기록 사전 점검: rp-tpl-now"
assert_structure check_re_plan_model_tpl "$SUMMARY_TPL" pass "계획 모델 기록: 실제 summary 템플릿 통과"
assert_structure check_re_plan_model_tpl "$sandbox/rp-tpl-now.md" fail "계획 모델 기록: summary 템플릿에서 지금 행의 모든 벤더와 견주는 사본 격추"
for p in "${RPM_TPL[@]}" "$RPM_TPL_MODEL" "$RPM_TPL_EFFORT"; do
  drop_literal "$SUMMARY_TPL" "$p" > "$sandbox/rp-tpl.md"
  variant_differs "$SUMMARY_TPL" "$sandbox/rp-tpl.md" "계획 모델 기록 사전 점검: summary 템플릿 [${p}] 삭제"
  assert_structure check_re_plan_model_tpl "$sandbox/rp-tpl.md" fail "계획 모델 기록: summary 템플릿 [${p}] 삭제 격추"
done

# --- 재평가와 인계: 검증 결과의 유효성, 인계, 전환 방법 (issue #179) ------------------------------
#
# 모델을 바꿔도 완료한 작업과 유효한 검증 결과는 이어 쓴다(AC4, D20). 유효한지는 이미 있는 판별을 가리키기만 하고,
# 비교 명령과 세지 않는 변경의 이름을 이 절에 옮겨 적지 않는다(#183이 한 곳으로 모은 정의의 사본을 만들지 않는다).

RE_HEAD_VALID='- **검증 결과의 유효성**: '
REV_TEXT=('검증 결과를 이어 쓸지는 검증한 커밋 뒤의 변경으로만 정한다'
          '모델이 바뀌었다는 이유만으로 완료한 작업이나 검증을 다시 하지 않는다')
REV_NAMES='판별|유효한 결과|무효가 된 결과|다시 검증할 부분|'
REV_SUB=('  - 판별: |검증마다 아래 자리의 기준을 그대로 쓴다'
         '  - 판별: |커밋 없이 검증한 결과는 비교할 기준이 없으므로 바뀐 것으로 본다'
         '  - 판별: |즉시 수행에서 넘긴 결과는 `즉시 수행의 인계`를 따른다'
         '  - 유효한 결과: |바뀐 것이 없으면 그대로 이어 쓰고 다시 검증하지 않는다'
         '  - 유효한 결과: |결과가 `완료`인 Task는 다시 구현하지 않는다'
         '  - 유효한 결과: |그 뒤의 변경은 구현 검증과 Task N 전체 회귀가 본다'
         '  - 무효가 된 결과: |바뀐 것으로 판별한 결과는 검증 근거로 쓰지 않고, 바뀐 파일과 함께 미해결 사항에 적는다'
         '  - 다시 검증할 부분: |아직 받지 않았거나 지금 규칙이 늘 요구하는 검증이며, 다시 받을 감사와 Task N 전체 회귀가 여기에 든다'
         '  - 다시 검증할 부분: |`무효가 된 결과`와 나눠 남은 작업에 적는다')
REV_DEEP_NAMES='계획 감사|구현 감사와 자체 검증|위임 판정|'
REV_DEEP=('    - 계획 감사: |"새 이슈 시작 시" 5단계의 `다시 받는 조건`에 맞는 변경이 있는지를 같은 단계의 `바뀌었는지의 판별`로 본다'
          '    - 구현 감사와 자체 검증: |`### 구현 검증`의 `바뀌었는지의 판별`로 본다'
          '    - 위임 판정: |`## 위임 경로`의 `판정 뒤 변경`으로 본다'
          '    - 구현 감사와 자체 검증: |자체 검증의 기준 커밋은 `루프 기록`의 검증 결과 칸에 적은 자체 검증 커밋이다'
          '    - 위임 판정: |결정과 관계없이 그 항목의 `판별`로 비교만 하고, 커밋과 다시 실행은 하지 않는다')
REV_SENT=("$RE_HEAD_VALID|2" '  - 판별: |3' '  - 유효한 결과: |3' '  - 무효가 된 결과: |1' '  - 다시 검증할 부분: |2'
          '    - 계획 감사: |1' '    - 구현 감사와 자체 검증: |2' '    - 위임 판정: |2')
REV_JUDGE_HEAD='- **바뀌었는지의 판별**: '

# check_re_valid <파일> → 검증 결과의 유효성 항목, 가리키는 판별의 원본, 판별의 사본 없음 (0건이면 통과)
check_re_valid() {
  local it names n
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_VALID")"
  need_all "$(printf '%s\n' "$it" | head -1)" '검증 결과의 유효성 첫 행' "${REV_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REV_NAMES" '검증 결과의 유효성 하위 목록'
  md_subs "$it" "${REV_SUB[@]}" "${REV_DEEP[@]}"
  md_same "$(printf '%s\n' "$it" | re_deep_names)" "$REV_DEEP_NAMES" '판별 목록'
  re_sents "$it" "${REV_SENT[@]}"
  need_one "$(start_step "$1" 5)" '5단계' '   - **다시 받는 조건**: '
  need_one "$(start_step "$1" 5)" '5단계' "   $REV_JUDGE_HEAD"
  need_one "$(loop_part "$1" '구현 검증')" '구현 검증' "$REV_JUDGE_HEAD"
  need_one "$(dl_section "$1")" '위임 경로' "$PJ_HEAD"
  re_section "$1" | grep -E 'git diff --|git ls-files' | cut -c1-90 | sed 's/^/재평가와 인계 절에 비교 명령 사본: /'
  names="$(loop_part "$1" '구현 검증' | item_block "$REV_JUDGE_HEAD" | md_names)"
  md_same "$(printf '%s' "$names" | awk -F'|' '{ print NF - 1 }')" 5 '세지 않는 변경의 수'
  while IFS= read -r n; do
    [ -z "$n" ] || printf '%s\n' "$it" | grep -F -- "$n" | cut -c1-90 | sed "s/^/검증 결과의 유효성에 세지 않는 변경 [${n}] 사본: /"
  done <<< "$(printf '%s' "$names" | tr '|' '\n')"
}

# 넘길 것 넷, 적는 곳, 진행 중이던 Task, summary가 없던 때, 미커밋 변경, 바꾼 값의 기록 (AC3, D2, D28)
RE_HEAD_HAND='- **인계**: '
REH_TEXT=('모델을 바꿔 이어 갈 때 아래대로 넘긴다' '인계를 위한 새 파일을 만들지 않고 summary에 지금 있는 자리를 쓴다' '즉시 수행은 `즉시 수행의 인계`를 따른다')
REH_NAMES='넘길 것|적는 곳|진행 중이던 Task|summary가 없던 때|미커밋 변경|바꾼 값의 기록|'
REH_SUB=('  - 넘길 것: |완료한 작업, 남은 작업, 유효한 검증 결과, 미해결 사항 넷이 전부다'
         '  - 넘길 것: |새 모델은 이어 가기 전에 넘겨받은 내용이 커밋과 작업 트리에 맞는지 보고, 어긋난 것은 미해결 사항에 더한다'
         '  - 적는 곳: |완료한 작업과 유효한 검증 결과는 이미 적힌 Task 블록과 `루프 기록`을 가리킨다'
         '  - 적는 곳: |남은 작업, 미해결 사항, 미커밋 변경의 파일 목록은 summary `다음 작업`에 적는다'
         '  - 진행 중이던 Task: |`결과`에 `부분 완료`를, `특이 사항`에 테스트 커밋, 구현, 통과 확인 가운데 어디까지 했는지를 적는다'
         '  - 진행 중이던 Task: |넘기는 모델은 고치기 전에 적은 자기 `수행 모델`·`수행 effort`를 그대로 두고, 만든 테스트 커밋이 있으면 `테스트`에 그 커밋을 적고 넘긴다'
         '  - 진행 중이던 Task: |이어받은 모델은 `## 작업 진행 중`의 `구현 AI가 채운다`대로 고치기 전에 자기 모델과 effort를 이어 적는다'
         '  - summary가 없던 때: |summary를 만드는 모델은 summary가 없는 동안 파일을 고친 모델과 effort를 자기보다 먼저 적는다'
         '  - 미커밋 변경: |파일 목록을 넘긴다' '  - 미커밋 변경: |모델을 바꾼다는 이유로 커밋하지 않고, 커밋은 이미 받은 승인 범위에서만 한다'
         '  - 바꾼 값의 기록: |바꾼 값과 이유를 summary의 아래 자리에 적는다')
REH_DEEP_NONE='적는 칸|알 수 없을 때|넘기는 모델|'
REH_DEEP_VAL='구현 모델|진행 방식|새로 받을 감사|바꾼 이유|'
REH_DEEP=('    - 적는 칸: |spec을 고친 모델은 `계획 모델` 행에, 즉시 수행에서 구현을 고친 모델은 그 변경을 적은 Task의 `수행 모델`·`수행 effort`에 적는다'
          '    - 알 수 없을 때: |대화와 인계 글에서 알 수 없으면 사용자에게 묻는다'
          '    - 알 수 없을 때: |이 질문은 시작 선택을 다시 받거나 방식을 바꿀 때 함께 한다'
          '    - 알 수 없을 때: |모델 ID를 모르면 `(-)`를, effort를 모르면 `-`를 적고, 사용자도 모델을 모르면 미해결 사항에 적는다'
          '    - 넘기는 모델: |인계와 spec을 고친 모델과 effort를 대화에 적고, `--resume`이 시작 선택을 다시 받는다고 알린다'
          '    - 구현 모델: |구현 모델을 바꾸면 새 모델이 이어 가기 전에 `진행 방식` 줄의 구현 모델을 고친다'
          '    - 구현 모델: |수동 전환이면 넘기는 모델이 고치고 멈춘다'
          '    - 진행 방식: |방식을 바꿨으면 `진행 방식`·`독립 검증`·`감사 실행`·`진행 경로` 줄을 `## 진행 방식`의 `선택 기록`이 정한 값으로 고친다'
          '    - 진행 방식: |조정한 조합이 L1~L3에 맞지 않으면 `직접 설정`을 적는다'
          '    - 새로 받을 감사: |`감사 실행` 줄의 `해당 없음`을 `미정`으로 고친다'
          '    - 새로 받을 감사: |그 감사의 audit 모델 행에서 모델 칸과 effort 칸의 `생략`을 비우고, 계획 감사면 `계획 감사` 줄의 `생략`도 비운다'
          '    - 바꾼 이유: |그때의 Task 블록 `특이 사항`에 `재평가: <계기>, <유지나 이전 값 → 바꾼 값>, <정한 쪽>`을 한 줄로 적는다'
          '    - 바꾼 이유: |Task 0 전이면 Task 0 블록에 적는다' '    - 바꾼 이유: |재평가 결과가 `유지`여도 적는다' '    - 바꾼 이유: |즉시 수행은 결과 보고에 적는다'
          '    - 알 수 없을 때: |벤더를 모르면 `적는 칸`에도 벤더를 모른다고 적고, 그 칸과 견주는 감사는 벤더가 겹친 것으로 본다')
REH_SENT=("$RE_HEAD_HAND|3" '  - 넘길 것: |2' '  - 적는 곳: |2' '  - 진행 중이던 Task: |3' '  - summary가 없던 때: |1' '  - 미커밋 변경: |2' '  - 바꾼 값의 기록: |1'
          '    - 적는 칸: |1' '    - 알 수 없을 때: |4' '    - 넘기는 모델: |1' '    - 구현 모델: |2' '    - 진행 방식: |2' '    - 새로 받을 감사: |2' '    - 바꾼 이유: |4')
# `구현 AI가 채운다`와 `고른 기록이 없는 이슈`의 연결 문장
REH_FILL=('    - 고치기 전에 적기: |구현이나 테스트를 고치는 모델은 고치기 전에 그 Task의 `수행 모델`·`수행 effort`에 자기 모델과 effort를 적는다'
          '    - summary가 없던 때: |summary가 없는 동안 파일을 고친 모델은 `## 재평가와 인계`의 `인계`에 있는 `summary가 없던 때`대로 적는다')
REH_FILL_SENT=('    - 고치기 전에 적기: |1' '    - summary가 없던 때: |1')
REH_NOREC='  - 고른 기록이 없는 이슈: |spec을 쓴 모델을 대화에서 알 수 없으면 시작 선택과 함께 묻는다'

# check_re_hand <파일> → 인계 항목, 수행 모델을 적는 때와 이어 적기, 시작 선택의 연결 문장 (0건이면 통과)
check_re_hand() {
  local it w
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_HAND")"
  need_all "$(printf '%s\n' "$it" | head -1)" '인계 첫 행' "${REH_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REH_NAMES" '인계 하위 목록'
  md_subs "$it" "${REH_SUB[@]}" "${REH_DEEP[@]}"
  md_same "$(printf '%s\n' "$it" | item_block '  - summary가 없던 때: ' | re_deep_names)" "$REH_DEEP_NONE" 'summary가 없던 때 목록'
  md_same "$(printf '%s\n' "$it" | item_block '  - 바꾼 값의 기록: ' | re_deep_names)" "$REH_DEEP_VAL" '바꾼 값의 기록 목록'
  re_sents "$it" "${REH_SENT[@]}"
  w="$(h2_section "$1" '작업 진행 중' | item_block "$RPM_HEAD")"
  md_subs "$w" "${REH_FILL[@]}" "${RPM_SUB[4]}" "${RPM_SUB[5]}" "${RPM_SUB[6]}" "${RPM_SUB[7]}"
  re_sents "$w" "${REH_FILL_SENT[@]}"
  w="$(md_item "$1" "$MD_HEAD_BACK")"
  md_subs "$w" "$REH_NOREC"
  re_sents "$w" '  - 고른 기록이 없는 이슈: |4'
  need_one "$(md_section "$1")" '진행 방식' "$MD_HEAD_REC"
}

# 자동 전환과 수동 전환의 구분, 안내 다섯, 이어서 실행할 명령, 모델 이름과 벤더별 명령 없음 (AC7, D9, ADR 0005)
RE_HEAD_SWITCH='- **전환 방법**: '
RES_TEXT=('모델을 바꾸기로 정하면 `지킬 조건`을 확인하고 `인계`를 적은 뒤 전환한다' '실행 환경에 따라 자동 전환과 수동 전환을 나눠 안내한다')
RES_NAMES='자동 전환|수동 전환|이어서 실행할 명령|'
RES_SUB=('  - 자동 전환: |실행 환경이 지원한다고 확인했고 사용자가 그 모델을 골랐을 때만 한다' '  - 자동 전환: |새 모델에 `인계`의 `넘길 것`을 넘긴다'
         '  - 수동 전환: |자동 전환을 지원한다고 확인하지 못했으면 수동 전환으로 안내하고 멈춘다' '  - 수동 전환: |안내는 아래 다섯이 전부다'
         '  - 이어서 실행할 명령: |문서가 있는 이슈는 `/issue-work --resume <번호>`다' '  - 이어서 실행할 명령: |즉시 수행은 `/issue-work <번호>`에 인계 글을 붙인다')
RES_DEEP_NAMES='바꿀 모델|바꾸는 방법|인계를 적은 곳|실행할 명령|첫 작업|'
RES_DEEP=('    - 바꿀 모델: |사용자가 고른 모델을 적는다' '    - 바꾸는 방법: |지금 실행 환경에서 모델을 바꾸는 방법을 적고, 모르면 `확인 필요`로 적는다'
          '    - 인계를 적은 곳: |summary 경로를 적고, summary가 없으면 대화에 적었다고 알린다' '    - 실행할 명령: |아래 `이어서 실행할 명령`을 적는다'
          '    - 첫 작업: |새 모델이 이어서 할 첫 작업을 적는다')
RES_SENT=("$RE_HEAD_SWITCH|2" '  - 자동 전환: |2' '  - 수동 전환: |2' '  - 이어서 실행할 명령: |2'
          '    - 바꿀 모델: |1' '    - 바꾸는 방법: |1' '    - 인계를 적은 곳: |1' '    - 실행할 명령: |1' '    - 첫 작업: |1')
RES_PTR='전환 시점@그 뒤에 모델을 바꿀 때는 `## 재평가와 인계`를 따른다'

# check_re_switch <파일> → 전환 방법 항목, 전환 시점의 연결 문장, 절 전체의 모델 이름과 벤더별 명령 (0건이면 통과)
check_re_switch() {
  local it
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_SWITCH")"
  need_all "$(printf '%s\n' "$it" | head -1)" '전환 방법 첫 행' "${RES_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$RES_NAMES" '전환 방법 하위 목록'
  md_subs "$it" "${RES_SUB[@]}" "${RES_DEEP[@]}"
  md_same "$(printf '%s\n' "$it" | item_block '  - 수동 전환: ' | re_deep_names)" "$RES_DEEP_NAMES" '수동 전환의 안내 목록'
  re_sents "$it" "${RES_SENT[@]}"
  need_all "$(md_item "$1" "$MD_HEAD_MODEL" | item_block "  - **${RES_PTR%%@*}**: ")" "${RES_PTR%%@*} 하위 항목" "${RES_PTR#*@}"
  re_section "$1" | grep -niE -- "$MDM_BAN" | cut -c1-90 | sed 's/^/재평가와 인계 절에 모델 이름이나 전환 명령: /'
}

# 변형: 자리 이동, 목록 추가·삭제, 뜻을 바꾼 문장, 예외 문장, 판별의 사본, 연결 문장의 다른 자리
move_item "$RE_HEAD_VALID"  '## 진행 루프' > "$sandbox/rv-out.md"
sub_literal "$SKILL" "${REV_TEXT[1]}" '모델이 바뀌면 완료한 작업과 검증을 새 모델이 다시 한다' > "$sandbox/rv-redo.md"
sub_literal "$SKILL" "${REV_TEXT[1]}." "${REV_TEXT[1]}. 벤더가 바뀌면 다시 검증한다." > "$sandbox/rv-except.md"
sub_literal "$SKILL" "${REV_SUB[1]#*|}" '커밋 없이 검증한 결과도 그대로 이어 쓴다' > "$sandbox/rv-nocommit.md"
sub_literal "$SKILL" "${REV_SUB[4]#*|}" '결과가 `완료`인 Task도 새 모델이 다시 구현한다' > "$sandbox/rv-rebuild.md"
sub_literal "$SKILL" "${REV_SUB[6]#*|}" '바뀐 것으로 판별한 결과도 검증 근거로 쓴다' > "$sandbox/rv-stale.md"
drop_row '  - 무효가 된 결과: ' > "$sandbox/rv-merge.md"
add_after '    - 위임 판정: ' '    - 모델: 모델이 바뀌면 바뀐 것으로 본다.' > "$sandbox/rv-model.md"
add_after '    - 구현 감사와 자체 검증: ' '      - 이슈 작업 기록: `.ai/90_issues/` 아래 파일의 변경은 세지 않는다.' > "$sandbox/rv-copy.md"
sub_literal "$SKILL" "${REV_DEEP[1]#*|}" '`git diff --name-only <커밋>`의 출력으로 본다' > "$sandbox/rv-cmd.md"
sub_literal "$SKILL" "${REV_DEEP[3]#*|}" '자체 검증도 `루프 기록`의 `구현 검증 커밋`과 견준다' > "$sandbox/rv-selfcol.md"
sub_literal "$SKILL" "${REV_DEEP[4]#*|}" '결정과 관계없이 그 항목대로 커밋하고 다시 실행한다' > "$sandbox/rv-dlgrun.md"
P="   $REV_JUDGE_HEAD" awk 'index($0, ENVIRON["P"]) != 1' "$SKILL" > "$sandbox/rv-nosrc.md"
move_item "$RE_HEAD_HAND"   '## 진행 루프' > "$sandbox/rh-out.md"
sub_literal "$SKILL" "${REH_TEXT[1]}" '인계를 `issue-<번호>-handoff.md`에 새로 적는다' > "$sandbox/rh-file.md"
sub_literal "$SKILL" "${REH_SUB[0]#*|}" '완료한 작업과 남은 작업 둘이 전부다' > "$sandbox/rh-two.md"
sub_literal "$SKILL" "${REH_SUB[9]#*|}" '모델을 바꾸기 전에 미커밋 변경을 커밋한다' > "$sandbox/rh-commit.md"
sub_literal "$SKILL" "${REH_SUB[9]#*|}." "${REH_SUB[9]#*|}. 급하면 묻지 않고 커밋한다." > "$sandbox/rh-except.md"
sub_literal "$SKILL" "${REH_FILL[0]#*|}" '구현이나 테스트를 고친 모델은 Task를 마칠 때 그 Task의 `수행 모델`·`수행 effort`에 자기 모델과 effort를 적는다' > "$sandbox/rh-late.md"
sub_literal "$SKILL" "${REH_FILL[0]#*|}." "${REH_FILL[0]#*|}. 앞 모델이 적혀 있으면 적지 않는다." > "$sandbox/rh-skip.md"
sub_literal "$SKILL" "${RPM_SUB[4]#*|}" '`계획 모델` 행이나 Task별 `수행 모델`·`수행 effort`에 앞 모델이 적혀 있으면 적지 않는다' > "$sandbox/rh-skip2.md"
sub_literal "$SKILL" "${RPM_SUB[7]#*|}" '`## 재평가와 인계`의 `재개할 때의 대조`보다 먼저 적는다' > "$sandbox/rh-before.md"
sub_literal "$SKILL" "${REH_SUB[7]#*|}" 'summary를 만드는 모델은 자기 모델과 effort만 적는다' > "$sandbox/rh-self.md"
sub_literal "$SKILL" "${REH_DEEP[5]#*|}" '구현 모델을 바꾸면 새 모델이 Task를 마친 뒤에 `진행 방식` 줄의 구현 모델을 고친다' > "$sandbox/rh-value-late.md"
sub_literal "$SKILL" "${REH_DEEP[13]#*|}" '재평가 결과가 `유지`면 적지 않는다' > "$sandbox/rh-keep-norec.md"
sub_literal "$SKILL" "${REH_DEEP[15]#*|}" '벤더를 모르면 미해결 사항에만 적는다' > "$sandbox/rh-unknown.md"
drop_row '    - 새로 받을 감사: ' > "$sandbox/rh-audit.md"
add_after '  - 미커밋 변경: ' '  - 검증 로그: 실행한 출력을 모두 넘긴다.' > "$sandbox/rh-extra.md"
drop_literal "$SKILL" " ${REH_NOREC#*|}." | P="${REH_NOREC#*|}" awk '{ print } index($0, "  - 번호가 없는 때: ") == 1 { print "    " ENVIRON["P"] "." }' > "$sandbox/rh-norec-sub.md"
move_item "$RE_HEAD_SWITCH" '## 진행 루프' > "$sandbox/rs-out.md"
sub_literal "$SKILL" "${RES_SUB[0]#*|}" '실행 환경이 지원하면 사용자가 고르지 않아도 한다' > "$sandbox/rs-auto.md"
sub_literal "$SKILL" "${RES_SUB[0]#*|}." "${RES_SUB[0]#*|}. 급하면 고르지 않은 모델로도 바꾼다." > "$sandbox/rs-except.md"
sub_literal "$SKILL" "${RES_SUB[2]#*|}" '자동 전환을 지원하는지 모르면 자동 전환을 해 본다' > "$sandbox/rs-try.md"
drop_row '    - 첫 작업: ' > "$sandbox/rs-less.md"
add_after '    - 첫 작업: ' '    - 승인: 바꾼 모델에 새 승인을 준다.' > "$sandbox/rs-extra.md"
sub_literal "$SKILL" "${RES_SUB[5]#*|}" '즉시 수행도 `/issue-work --resume <번호>`다' > "$sandbox/rs-l0.md"
add_after "$RE_HEAD_SWITCH" '  벤더별 전환 명령은 `/model`이다.' > "$sandbox/rs-vendor.md"
add_after "$RE_HEAD_ALT" '  어려운 작업은 Opus로 바꾼다.' > "$sandbox/rs-name.md"
drop_literal "$SKILL" " ${RES_PTR#*@}." | P="${RES_PTR#*@}" awk '{ print } index($0, "  - **전환 구분**: ") == 1 { print "    " ENVIRON["P"] "." }' > "$sandbox/rs-ptr-sub.md"
for v in rv-out rv-redo rv-except rv-nocommit rv-rebuild rv-stale rv-merge rv-model rv-copy rv-cmd rv-selfcol rv-dlgrun rv-nosrc \
         rh-out rh-file rh-two rh-commit rh-except rh-late rh-skip rh-skip2 rh-before rh-self rh-value-late rh-keep-norec rh-unknown rh-audit rh-extra rh-norec-sub \
         rs-out rs-auto rs-except rs-try rs-less rs-extra rs-l0 rs-vendor rs-name rs-ptr-sub; do
  variant_differs "$SKILL" "$sandbox/$v.md" "인계 사전 점검: $v"
done

assert_structure check_re_valid "$SKILL"                    pass "검증 결과 이어 쓰기: 실제 SKILL.md 통과"
assert_structure check_re_valid "$sandbox/rv-out.md"        fail "검증 결과 이어 쓰기: 항목의 자리 이동 격추"
assert_structure check_re_valid "$sandbox/rv-redo.md"       fail "검증 결과 이어 쓰기: 모델이 바뀌면 다시 검증하게 한 사본 격추"
assert_structure check_re_valid "$sandbox/rv-except.md"     fail "검증 결과 이어 쓰기: 벤더를 이유로 다시 검증하는 예외 문장 추가 격추"
assert_structure check_re_valid "$sandbox/rv-nocommit.md"   fail "검증 결과 이어 쓰기: 커밋 없이 검증한 결과를 이어 쓰는 사본 격추"
assert_structure check_re_valid "$sandbox/rv-rebuild.md"    fail "검증 결과 이어 쓰기: 완료한 Task를 다시 구현하는 사본 격추"
assert_structure check_re_valid "$sandbox/rv-stale.md"      fail "검증 결과 이어 쓰기: 바뀐 뒤에도 근거로 쓰는 사본 격추"
assert_structure check_re_valid "$sandbox/rv-merge.md"      fail "검증 결과 이어 쓰기: 무효가 된 결과의 구분 삭제 격추"
assert_structure check_re_valid "$sandbox/rv-model.md"      fail "검증 결과 이어 쓰기: 모델을 판별 기준에 더한 사본 격추"
assert_structure check_re_valid "$sandbox/rv-copy.md"       fail "검증 결과 이어 쓰기: 세지 않는 변경 목록을 옮긴 사본 격추"
assert_structure check_re_valid "$sandbox/rv-cmd.md"        fail "검증 결과 이어 쓰기: 비교 명령을 옮긴 사본 격추"
assert_structure check_re_valid "$sandbox/rv-selfcol.md"    fail "검증 결과 이어 쓰기: 자체 검증을 구현 검증 커밋과 견주는 사본 격추"
assert_structure check_re_valid "$sandbox/rv-dlgrun.md"     fail "검증 결과 이어 쓰기: 인계하면서 위임 판정을 커밋하고 다시 실행하는 사본 격추"
assert_structure check_re_valid "$sandbox/rv-nosrc.md"      fail "검증 결과 이어 쓰기: 가리키는 계획 감사의 판별이 없는 사본 격추"
drop_cases check_re_valid '검증 결과 이어 쓰기' "$RE_HEAD_VALID" "${REV_TEXT[@]}" '   - **다시 받는 조건**: ' "$PJ_HEAD"
md_sub_cases check_re_valid '검증 결과 이어 쓰기' "${REV_SUB[@]}" "${REV_DEEP[@]}"

assert_structure check_re_hand "$SKILL"                     pass "모델 인계: 실제 SKILL.md 통과"
assert_structure check_re_hand "$sandbox/rh-out.md"         fail "모델 인계: 항목의 자리 이동 격추"
assert_structure check_re_hand "$sandbox/rh-file.md"        fail "모델 인계: 새 파일을 만드는 사본 격추"
assert_structure check_re_hand "$sandbox/rh-two.md"         fail "모델 인계: 넘길 것을 둘로 줄인 사본 격추"
assert_structure check_re_hand "$sandbox/rh-commit.md"      fail "모델 인계: 모델을 바꾼다는 이유로 커밋하는 사본 격추"
assert_structure check_re_hand "$sandbox/rh-except.md"      fail "모델 인계: 묻지 않고 커밋하는 예외 문장 추가 격추"
assert_structure check_re_hand "$sandbox/rh-late.md"        fail "모델 인계: Task를 마칠 때 적게 한 사본 격추"
assert_structure check_re_hand "$sandbox/rh-skip.md"        fail "모델 인계: 앞 모델이 적혀 있으면 적지 않는 예외 문장 추가 격추"
assert_structure check_re_hand "$sandbox/rh-skip2.md"       fail "모델 인계: 앞 모델이 적혀 있으면 적지 않게 한 사본 격추"
assert_structure check_re_hand "$sandbox/rh-before.md"      fail "모델 인계: 재개한 모델이 대조보다 먼저 적는 사본 격추"
assert_structure check_re_hand "$sandbox/rh-self.md"        fail "모델 인계: summary가 없던 때 고친 모델을 빼는 사본 격추"
assert_structure check_re_hand "$sandbox/rh-value-late.md"  fail "모델 인계: 구현 모델을 Task를 마친 뒤에 고치는 사본 격추"
assert_structure check_re_hand "$sandbox/rh-keep-norec.md"  fail "모델 인계: 유지한 재평가를 적지 않는 사본 격추"
assert_structure check_re_hand "$sandbox/rh-unknown.md"     fail "모델 인계: 모르는 벤더를 미해결 사항에만 적는 사본 격추"
assert_structure check_re_hand "$sandbox/rh-audit.md"       fail "모델 인계: 새로 받을 감사의 기록 삭제 격추"
assert_structure check_re_hand "$sandbox/rh-extra.md"       fail "모델 인계: 목록 밖 하위 항목 추가 격추"
assert_structure check_re_hand "$sandbox/rh-norec-sub.md"   fail "모델 인계: 시작 선택 연결 문장의 다른 항목 이동 격추"
drop_cases check_re_hand '모델 인계' "$RE_HEAD_HAND" "${REH_TEXT[@]}" "$MD_HEAD_REC"
md_sub_cases check_re_hand '모델 인계' "${REH_SUB[@]}" "${REH_DEEP[@]}" "${REH_FILL[@]}" "$REH_NOREC"

assert_structure check_re_switch "$SKILL"                   pass "모델 전환 안내: 실제 SKILL.md 통과"
assert_structure check_re_switch "$sandbox/rs-out.md"       fail "모델 전환 안내: 항목의 자리 이동 격추"
assert_structure check_re_switch "$sandbox/rs-auto.md"      fail "모델 전환 안내: 사용자가 고르지 않은 자동 전환을 허용한 사본 격추"
assert_structure check_re_switch "$sandbox/rs-except.md"    fail "모델 전환 안내: 고르지 않은 모델로 바꾸는 예외 문장 추가 격추"
assert_structure check_re_switch "$sandbox/rs-try.md"       fail "모델 전환 안내: 지원을 확인하지 못했는데 자동 전환하는 사본 격추"
assert_structure check_re_switch "$sandbox/rs-less.md"      fail "모델 전환 안내: 수동 전환의 안내 삭제 격추"
assert_structure check_re_switch "$sandbox/rs-extra.md"     fail "모델 전환 안내: 수동 전환의 안내 추가 격추"
assert_structure check_re_switch "$sandbox/rs-l0.md"        fail "모델 전환 안내: 즉시 수행을 --resume으로 잇는 사본 격추"
assert_structure check_re_switch "$sandbox/rs-vendor.md"    fail "모델 전환 안내: 벤더별 전환 명령 추가 격추"
assert_structure check_re_switch "$sandbox/rs-name.md"      fail "모델 전환 안내: 절의 다른 항목에 모델 이름 추가 격추"
assert_structure check_re_switch "$sandbox/rs-ptr-sub.md"   fail "모델 전환 안내: 전환 시점 연결 문장의 다른 항목 이동 격추"
drop_cases check_re_switch '모델 전환 안내' "$RE_HEAD_SWITCH" "${RES_TEXT[@]}" "${RES_PTR#*@}"
md_sub_cases check_re_switch '모델 전환 안내' "${RES_SUB[@]}" "${RES_DEEP[@]}"

# --- 재평가와 인계: 재개할 때의 대조와 위임 경로 (issue #179) -------------------------------------
#
# `--resume`은 지금 모델과 실행 환경에서 기존 진행 방식과 승인 범위를 유지할 수 있는지 본다(AC5, D16, D17, D26). 견줄 기록은 단계마다 다르므로
# 단계 이름을 `## 진행 루프`의 소제목에서 읽어 계획 단계와 구현 단계에 한 번씩 드는지 견준다. 위임 경로의 멈춤은 AC8이다(D18, D26).

RE_HEAD_CMP='- **재개할 때의 대조**: '
REM_TEXT=('`--resume`은 이어 가기 전에 지금 모델과 실행 환경에서 기존 진행 방식과 승인 범위를 유지할 수 있는지 확인한다'
          '모델은 벤더와 모델명만 견주고 effort와 모델 ID는 견주지 않는다')
REM_NAMES='견줄 모델|모델이 다를 때|견줄 기록이 없을 때|지금 모델을 읽을 수 없을 때|실행 환경|유지할 수 있을 때|'
REM_SUB=('  - 견줄 모델: |지금 단계에 맞는 기록과 견준다'
         '  - 모델이 다를 때: |`재평가`가 `유지`여도 기존 경로는 지금 모델로 이어 갈지 재개 확인보다 먼저 따로 묻는다'
         '  - 모델이 다를 때: |지금 모델로 이어 가기와 기록에 있는 모델로 바꾸기를 `대안`과 함께 보여 준다'
         '  - 모델이 다를 때: |위임 경로는 이 절의 `위임 경로`를 따른다'
         '  - 견줄 기록이 없을 때: |`진행 방식` 줄이 없어 견줄 수 없으면 같다고 보지 않고, 그 사실을 알린 뒤 지금 모델로 이어 갈지 묻는다'
         '  - 견줄 기록이 없을 때: |위임 경로는 이 절의 `위임 경로`에 있는 `사용자가 바꾼 모델`과 같게 다룬다'
         '  - 지금 모델을 읽을 수 없을 때: |견줄 기록이 없을 때와 나눠 다룬다'
         '  - 지금 모델을 읽을 수 없을 때: |기존 경로는 지금 모델의 벤더와 모델명을 사용자에게 묻고, 그 답을 지금 모델로 삼아 견주고 기록한다'
         '  - 지금 모델을 읽을 수 없을 때: |위임 경로는 묻지 않은 채 이어 가지 않고 이 절의 `위임 경로`에 있는 `지킬 수 없을 때`를 따른다'
         '  - 실행 환경: |남은 단계에 필요한 도구와 권한만 보고 `지킬 조건`을 지킬 수 있는지 확인한다'
         '  - 실행 환경: |테스트를 미리 실행하지 않는다'
         '  - 실행 환경: |확인할 수 없는 것은 `확인 필요`로 적고 막지 않으며, 그 단계에서 지킬 수 없으면 `재평가`를 한다'
         '  - 유지할 수 있을 때: |모델이 맞고 `지킬 조건`을 지킬 수 있으면 진행 방식과 승인 범위를 다시 묻지 않고 그대로 이어 간다'
         '  - 유지할 수 있을 때: |기존 경로의 재개 확인은 그대로 받는다')
REM_DEEP_WHO='계획 단계|구현 단계|'
REM_DEEP_DIFF='다시 묻지 않는 때|바꾸기 전의 모델|적는 곳|'
REM_DEEP=('    - 계획 단계: |summary `계획 모델` 행에 있거나 `진행 방식` 줄의 구현 모델이면 맞다'
          '    - 구현 단계: |`진행 방식` 줄의 구현 모델이면 맞다'
          '    - 다시 묻지 않는 때: |견줄 기록에 지금 적혀 있는 모델이거나, 사용자가 같은 대화나 지시에서 이미 정한 모델이다'
          '    - 다시 묻지 않는 때: |뒤의 경우는 `지킬 조건`을 확인하고 기록만 고친다'
          '    - 바꾸기 전의 모델: |구현 단계에서는 승인된 모델로 보지 않고, 그 모델로 다시 재개하면 묻는다'
          '    - 바꾸기 전의 모델: |계획 단계에서는 `계획 모델` 행에 남은 모델을 모두 맞는 것으로 보고 바꾸기 전의 모델인지 가리지 않는다'
          '    - 적는 곳: |지금 모델로 이어 가기로 정하면 `지킬 조건`을 확인한 뒤 계획 단계는 `계획 모델` 행에 더하고, 구현 단계는 `인계`의 `바꾼 값의 기록`대로 `진행 방식` 줄의 구현 모델을 고친다')
REM_SENT=("$RE_HEAD_CMP|2" '  - 견줄 모델: |1' '  - 모델이 다를 때: |3' '  - 견줄 기록이 없을 때: |2' '  - 지금 모델을 읽을 수 없을 때: |3' '  - 실행 환경: |3' '  - 유지할 수 있을 때: |2'
          '    - 계획 단계: |2' '    - 구현 단계: |2' '    - 다시 묻지 않는 때: |2' '    - 바꾸기 전의 모델: |2' '    - 적는 곳: |1')
# 단계마다 드는 이름. 진행 루프의 소제목이 아닌 이름은 `이슈 본문 갱신 질의`("새 이슈 시작 시" 6단계)와 `Task 0` 둘이다
REM_STAGE_PLAN='계획 수립|계획 검증|이슈 본문 갱신 질의|'
REM_STAGE_IMPL='Task 0|구현|구현 검증|완료 확인|마무리|'
# 연결 문장: `재개와 정리`의 `재개`, `--resume` 3단계와 4단계, `## 위임 경로`의 `재개`
REM_PTR_BACK='  - 재개: |이어 가기 전에 `## 재평가와 인계`의 `재개할 때의 대조`를 한다'
REM_PTR_3='`## 재평가와 인계`의 `재개할 때의 대조`를 하고 그 결과를 요약에 함께 적는다'
REM_PTR_4='모델이나 진행 방식을 바꿀지는 재개 확인보다 먼저 따로 묻는다'
RED_PTR='이어 가기 전에 `## 재평가와 인계`의 `재개할 때의 대조`를 하고 그 절의 `위임 경로`를 따른다'

# re_stage <재개할 때의 대조 항목> <계획 단계|구현 단계> → 그 단계의 첫 문장에 적힌 이름을 `|`로 이어 출력
re_stage() {
  printf '%s\n' "$1" | awk -v l="    - $2: " 'index($0, l) == 1 { s = substr($0, length(l) + 1); i = index(s, "다."); print substr(s, 1, i - 1); exit }' \
    | awk '{ n = split($0, a, ", "); for (i = 1; i <= n; i++) printf "%s|", a[i] }'
}

# check_re_resume <파일> → 재개할 때의 대조 항목, 진행 루프의 단계마다 한 번, 연결 문장 셋 (0건이면 통과)
check_re_resume() {
  local it plan impl all s n
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_CMP")"
  need_all "$(printf '%s\n' "$it" | head -1)" '재개할 때의 대조 첫 행' "${REM_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REM_NAMES" '재개할 때의 대조 하위 목록'
  md_subs "$it" "${REM_SUB[@]}" "${REM_DEEP[@]}"
  md_same "$(printf '%s\n' "$it" | item_block '  - 견줄 모델: ' | re_deep_names)" "$REM_DEEP_WHO" '견줄 모델 목록'
  md_same "$(printf '%s\n' "$it" | item_block '  - 모델이 다를 때: ' | re_deep_names)" "$REM_DEEP_DIFF" '모델이 다를 때 목록'
  re_sents "$it" "${REM_SENT[@]}"
  plan="$(re_stage "$it" '계획 단계')"
  impl="$(re_stage "$it" '구현 단계')"
  md_same "$plan" "$REM_STAGE_PLAN" '계획 단계에 드는 단계'
  md_same "$impl" "$REM_STAGE_IMPL" '구현 단계에 드는 단계'
  all="$(loop_section "$1" | grep -E '^### ' | sed 's/^### //' | grep -v '^PR 뒤 피드백$')"
  md_same "$(printf '%s\n' "$all" | grep -c .)" 6 '진행 루프의 단계 수'
  while IFS= read -r s; do
    n="$(printf '%s' "$plan$impl" | tr '|' '\n' | grep -cxF -- "$s")"
    [ "$n" -eq 1 ] || echo "진행 루프의 단계 [${s}]가 계획 단계와 구현 단계에 ${n}번 (기대 1번)"
  done <<< "$all"
  md_subs "$(md_item "$1" "$MD_HEAD_BACK")" "$REM_PTR_BACK"
  need_all "$(opt_step "$1" --resume 3)" '--resume 3단계' "$REM_PTR_3"
  need_all "$(opt_step "$1" --resume 4)" '--resume 4단계' "$REM_PTR_4"
}

# 위임 경로의 재평가와 재개. 중단 조건은 넷 그대로이고, 조건을 지킬 수 있으면 묻지 않고 이어 간다 (AC5, AC8, D18, D26)
RE_HEAD_DLG='- **위임 경로**: '
RED_TEXT=('`진행 경로`가 `위임`인 이슈의 재평가와 재개는 아래를 따른다' '`## 위임 경로`의 `중단 조건`은 늘리지 않는다')
RED_NAMES='변경이 필요할 때|사용자가 바꾼 모델|지킬 수 없을 때|위임할 수 없게 된 조합|'
RED_SUB=('  - 변경이 필요할 때: |재평가가 `변경`이면 사용자 결정이 필요한 것이므로 `중단 조건`의 `결정 필요`로 멈춘다'
         '  - 사용자가 바꾼 모델: |사용자가 모델 변경을 요청하거나 다른 모델로 `--resume`한 것은 중단으로 보지 않는다'
         '  - 사용자가 바꾼 모델: |`지킬 조건`을 모두 지킬 수 있으면 바뀐 모델을 알리고 `재개할 때의 대조`의 `적는 곳`대로 기록한 뒤, 묻지 않고 위임을 이어 간다'
         '  - 지킬 수 없을 때: |`지킬 조건`을 하나라도 지킬 수 없거나 지금 모델을 읽을 수 없으면 `중단 조건`의 `결정 필요`로 멈춘다'
         '  - 위임할 수 없게 된 조합: |사용자가 고른 조건이 `## 진행 방식`의 `실행할 수 없는 조합`에 있는 `위임의 방식`에 맞지 않으면 `## 위임 경로`의 `중단 뒤`를 따른다'
         '  - 위임할 수 없게 된 조합: |`진행 경로`와 `이미 건너뛴 단계`는 거기에 적힌 대로 한다'
         '  - 위임할 수 없게 된 조합: |`독립 검증`과 `감사 실행`에는 `## 진행 방식`의 `선택 기록`에 있는 `위임을 멈춘 뒤`가 정한 값 대신 사용자가 방금 고른 값을 적는다')
RED_SENT=("$RE_HEAD_DLG|2" '  - 변경이 필요할 때: |1' '  - 사용자가 바꾼 모델: |2' '  - 지킬 수 없을 때: |1' '  - 위임할 수 없게 된 조합: |3')

# check_re_dlg <파일> → 이 절의 위임 경로 항목, `## 위임 경로`의 연결 문장과 중단 조건 넷, 가리키는 자리 (0건이면 통과)
check_re_dlg() {
  local it d
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_DLG")"
  need_all "$(printf '%s\n' "$it" | head -1)" '재평가와 인계의 위임 경로 첫 행' "${RED_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$RED_NAMES" '재평가와 인계의 위임 경로 하위 목록'
  md_subs "$it" "${RED_SUB[@]}"
  re_sents "$it" "${RED_SENT[@]}"
  need_one "$(dl_section "$1")" '위임 경로' "$DL_HEAD_RESUME"
  d="$(dl_item "$1" "$DL_HEAD_RESUME")"
  need_all "$d" '위임 경로의 재개' "$RED_PTR"
  sent_count "$d" '위임 경로의 재개' 2
  d="$(dl_item "$1" "$DS_STOP_HEAD")"
  md_same "$(printf '%s\n' "$d" | md_names)" "$DS_STOP_NAMES" '중단 조건 목록'
  need_one "$(dl_section "$1")" '위임 경로' "$DS_AFTER_HEAD"
  need_one "$(dl_item "$1" "$DS_AFTER_HEAD")" '중단 뒤' '  - 이미 건너뛴 단계: '
  need_one "$(md_item "$1" "$MD_HEAD_LIMIT")" '실행할 수 없는 조합' '  - 위임의 방식: '
  need_one "$(md_item "$1" "$MD_HEAD_REC")" '선택 기록' '  - **위임을 멈춘 뒤**: '
}

# 변형: 자리 이동, 목록 추가·삭제, 단계 누락·중복, 뜻을 바꾼 문장, 예외 문장, 연결 문장의 다른 자리
move_item "$RE_HEAD_CMP" '## 진행 루프' > "$sandbox/rm-out.md"
sub_literal "$SKILL" "${REM_DEEP[0]#*|}" '`진행 방식` 줄의 구현 모델이면 맞다' > "$sandbox/rm-impl-only.md"
sub_literal "$SKILL" '    - 계획 단계: 계획 수립, 계획 검증, ' '    - 계획 단계: 계획 수립, ' > "$sandbox/rm-stage-less.md"
sub_literal "$SKILL" '    - 구현 단계: Task 0, 구현, ' '    - 구현 단계: Task 0, 계획 검증, 구현, ' > "$sandbox/rm-stage-dup.md"
awk '/^## / { f = ($0 == "## 진행 루프") } f && $0 == "### 마무리" { print "### 결과 정리"; print ""; print "결과를 정리한다."; print "" } { print }' "$SKILL" > "$sandbox/rm-stage-new.md"
sub_literal "$SKILL" "${REM_TEXT[1]}" '모델은 벤더, 모델명, effort, 모델 ID를 모두 견준다' > "$sandbox/rm-effort.md"
sub_literal "$SKILL" "${REM_SUB[1]#*|}" '모델이 달라도 기존 경로는 알리기만 하고 이어 간다' > "$sandbox/rm-tell.md"
sub_literal "$SKILL" "${REM_SUB[1]#*|}" '기존 경로는 지금 모델로 이어 갈지 재개 확인에 합쳐 묻는다' > "$sandbox/rm-merge.md"
sub_literal "$SKILL" "${REM_DEEP[4]#*|}" '구현 단계에서도 한 번 승인한 모델이면 다시 묻지 않는다' > "$sandbox/rm-old.md"
sub_literal "$SKILL" "${REM_DEEP[5]#*|}" '계획 단계에서도 바꾸기 전의 모델로 재개하면 묻는다' > "$sandbox/rm-old-plan.md"
sub_literal "$SKILL" "${REM_DEEP[3]#*|}" '뒤의 경우도 다시 묻는다' > "$sandbox/rm-again.md"
sub_literal "$SKILL" "${REM_SUB[4]#*|}" '`진행 방식` 줄이 없으면 같은 모델로 보고 이어 간다' > "$sandbox/rm-norec.md"
sub_literal "$SKILL" "${REM_SUB[7]#*|}" '기존 경로는 지금 모델을 바뀐 모델로 보고 이어 간다' > "$sandbox/rm-unknown.md"
sub_literal "$SKILL" "${REM_SUB[10]#*|}" '`테스트 계획`의 모든 줄을 먼저 실행한다' > "$sandbox/rm-run.md"
sub_literal "$SKILL" "${REM_SUB[11]#*|}" '확인할 수 없는 것이 있으면 이어 가지 않는다' > "$sandbox/rm-block.md"
sub_literal "$SKILL" "${REM_SUB[12]#*|}" '모델이 맞아도 진행 방식과 승인 범위를 다시 묻는다' > "$sandbox/rm-reask.md"
sub_literal "$SKILL" "${REM_SUB[12]#*|}." "${REM_SUB[12]#*|}. 역량이 높은 모델이면 승인 범위를 넓힌다." > "$sandbox/rm-except.md"
add_after '  - 유지할 수 있을 때: ' '  - 모델 등급: 등급이 높은 모델이면 견주지 않는다.' > "$sandbox/rm-extra.md"
drop_row '  - 지금 모델을 읽을 수 없을 때: ' > "$sandbox/rm-less.md"
drop_literal "$SKILL" " ${REM_PTR_BACK#*|}." | P="${REM_PTR_BACK#*|}" awk '{ print } index($0, "  - 번호가 없는 때: ") == 1 { print "    " ENVIRON["P"] "." }' > "$sandbox/rm-back-sub.md"
drop_literal "$SKILL" " ${REM_PTR_4}." | P="$REM_PTR_4" awk '{ print } index($0, "### `--response`") == 1 { print ""; print ENVIRON["P"] "." }' > "$sandbox/rm-step4-out.md"
# 이 절의 위임 경로 항목은 같은 머리가 다른 절에도 있어 절 범위에서만 지우고 옮긴다
awk -v l="$RE_HEAD_DLG" '/^## / { f = ($0 == "## 재평가와 인계"); s = 0 } f && index($0, l) == 1 { s = 1; b = b $0 "\n"; next } s && /^  / { b = b $0 "\n"; next } { s = 0; print } END { printf "%s", b }' \
  "$SKILL" > "$sandbox/rd-out.md"
sub_literal "$SKILL" "${RED_SUB[0]#*|}" '재평가가 `변경`이면 추천한 모델과 방식으로 바꿔 이어 간다' > "$sandbox/rd-self.md"
sub_literal "$SKILL" "${RED_SUB[1]#*|}" '사용자가 모델 변경을 요청하거나 다른 모델로 `--resume`하면 멈춘다' > "$sandbox/rd-stop.md"
sub_literal "$SKILL" "${RED_SUB[2]#*|}" '`지킬 조건`을 보지 않고 묻지 않은 채 위임을 이어 간다' > "$sandbox/rd-nocheck.md"
sub_literal "$SKILL" "${RED_SUB[2]#*|}" '`지킬 조건`을 모두 지킬 수 있으면 알리거나 기록하지 않고 위임을 이어 간다' > "$sandbox/rd-silent.md"
sub_literal "$SKILL" "${RED_SUB[2]#*|}" '`지킬 조건`을 모두 지킬 수 있어도 위임을 이어 갈지 묻는다' > "$sandbox/rd-ask.md"
sub_literal "$SKILL" "${RED_SUB[3]#*|}" '`지킬 조건`을 하나라도 지킬 수 없으면 `중단 조건`의 `결정 필요`로 멈춘다' > "$sandbox/rd-unknown.md"
sub_literal "$SKILL" "${RED_SUB[3]#*|}." "${RED_SUB[3]#*|}. 드래프트 PR 직전이면 멈추지 않는다." > "$sandbox/rd-except.md"
sub_literal "$SKILL" "${RED_SUB[6]#*|}" '`독립 검증`과 `감사 실행`에는 `위임을 멈춘 뒤`가 정한 값을 적는다' > "$sandbox/rd-value.md"
add_after '  - 외부 쓰기: 드래프트 PR 밖의' '  - 모델 변경: 모델이 바뀐다.' > "$sandbox/rd-fifth.md"
add_after '  - 위임할 수 없게 된 조합: ' '  - 새 승인: 모델이 바뀌면 위임 승인을 다시 받는다.' > "$sandbox/rd-extra.md"
drop_literal "$SKILL" " ${RED_PTR}." | P="$RED_PTR" awk '{ print } index($0, "  - 아직 이르지 않은 단계: ") == 1 { print "    " ENVIRON["P"] "." }' > "$sandbox/rd-ptr-out.md"
for v in rm-out rm-impl-only rm-stage-less rm-stage-dup rm-stage-new rm-effort rm-tell rm-merge rm-old rm-old-plan rm-again rm-norec rm-unknown rm-run rm-block \
         rm-reask rm-except rm-extra rm-less rm-back-sub rm-step4-out \
         rd-out rd-self rd-stop rd-nocheck rd-silent rd-ask rd-unknown rd-except rd-value rd-fifth rd-extra rd-ptr-out; do
  variant_differs "$SKILL" "$sandbox/$v.md" "재개 대조 사전 점검: $v"
done

assert_structure check_re_resume "$SKILL"                     pass "재개 대조: 실제 SKILL.md 통과"
assert_structure check_re_resume "$sandbox/rm-out.md"         fail "재개 대조: 항목의 자리 이동 격추"
assert_structure check_re_resume "$sandbox/rm-impl-only.md"   fail "재개 대조: 늘 구현 모델과 견주는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-stage-less.md"  fail "재개 대조: 계획 단계에서 단계 하나를 뺀 사본 격추"
assert_structure check_re_resume "$sandbox/rm-stage-dup.md"   fail "재개 대조: 한 단계를 두 쪽에 넣은 사본 격추"
assert_structure check_re_resume "$sandbox/rm-stage-new.md"   fail "재개 대조: 진행 루프에 단계를 더하고 대조에 넣지 않은 사본 격추"
assert_structure check_re_resume "$sandbox/rm-effort.md"      fail "재개 대조: effort와 모델 ID까지 견주는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-tell.md"        fail "재개 대조: 모델이 달라도 묻지 않고 이어 가는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-merge.md"       fail "재개 대조: 모델 질문을 재개 확인에 합친 사본 격추"
assert_structure check_re_resume "$sandbox/rm-old.md"         fail "재개 대조: 구현 단계에서 바꾸기 전의 모델을 승인된 모델로 보는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-old-plan.md"    fail "재개 대조: 계획 단계에서 바꾸기 전의 모델을 다시 묻는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-again.md"       fail "재개 대조: 이미 정한 모델을 다시 묻는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-norec.md"       fail "재개 대조: 견줄 기록이 없는데 같다고 보는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-unknown.md"     fail "재개 대조: 지금 모델을 모른 채 이어 가는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-run.md"         fail "재개 대조: 테스트를 미리 실행하는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-block.md"       fail "재개 대조: 확인할 수 없는 것으로 막는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-reask.md"       fail "재개 대조: 유지할 수 있는데 다시 묻는 사본 격추"
assert_structure check_re_resume "$sandbox/rm-except.md"      fail "재개 대조: 승인 범위를 넓히는 예외 문장 추가 격추"
assert_structure check_re_resume "$sandbox/rm-extra.md"       fail "재개 대조: 목록 밖 하위 항목 추가 격추"
assert_structure check_re_resume "$sandbox/rm-less.md"        fail "재개 대조: 지금 모델을 읽을 수 없을 때 삭제 격추"
assert_structure check_re_resume "$sandbox/rm-back-sub.md"    fail "재개 대조: 재개와 정리 연결 문장의 다른 항목 이동 격추"
assert_structure check_re_resume "$sandbox/rm-step4-out.md"   fail "재개 대조: --resume 4단계 연결 문장의 다른 절 이동 격추"
drop_cases check_re_resume '재개 대조' "$RE_HEAD_CMP" "${REM_TEXT[@]}" "$REM_PTR_3" "$REM_PTR_4"
md_sub_cases check_re_resume '재개 대조' "${REM_SUB[@]}" "${REM_DEEP[@]}" "$REM_PTR_BACK"

assert_structure check_re_dlg "$SKILL"                     pass "위임 재평가: 실제 SKILL.md 통과"
assert_structure check_re_dlg "$sandbox/rd-out.md"         fail "위임 재평가: 항목의 자리 이동 격추"
assert_structure check_re_dlg "$sandbox/rd-self.md"        fail "위임 재평가: 변경이 필요한데 스스로 바꿔 이어 가는 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-stop.md"        fail "위임 재평가: 사용자가 바꾼 모델을 중단으로 보는 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-nocheck.md"     fail "위임 재평가: 조건을 보지 않고 위임을 유지하는 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-silent.md"      fail "위임 재평가: 바뀐 모델을 알리거나 기록하지 않는 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-ask.md"         fail "위임 재평가: 조건을 지킬 수 있는데 다시 묻는 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-unknown.md"     fail "위임 재평가: 모델을 모른 채 이어 가는 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-except.md"      fail "위임 재평가: 멈추지 않는 예외 문장 추가 격추"
assert_structure check_re_dlg "$sandbox/rd-value.md"       fail "위임 재평가: 사용자가 고른 값을 적지 않는 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-fifth.md"       fail "위임 재평가: 중단 조건을 다섯으로 늘린 사본 격추"
assert_structure check_re_dlg "$sandbox/rd-extra.md"       fail "위임 재평가: 목록 밖 하위 항목 추가 격추"
assert_structure check_re_dlg "$sandbox/rd-ptr-out.md"     fail "위임 재평가: 대조 없이 이어 가는 사본(재개의 연결 문장 이동) 격추"
drop_cases check_re_dlg '위임 재평가' "${RED_TEXT[@]}" "$RED_PTR" '  - 위임의 방식: ' '  - **위임을 멈춘 뒤**: ' "$DS_AFTER_HEAD"
md_sub_cases check_re_dlg '위임 재평가' "${RED_SUB[@]}"

# --- 재평가와 인계: 즉시 수행의 인계와 가리키는 이름 (issue #179) ---------------------------------
#
# 작업 문서가 없는 즉시 수행도 확인할 수 있는 변경과 검증 근거로 넘기고 이어받는다(AC6, D3, D5, D21, D22, D27, D28).
# 문서를 만들지 않으므로 인계 글에 담을 것, 이어받은 변경과 기존 변경의 구분, 확인하지 못한 내용을 닫힌 목록으로 본다.

RE_HEAD_L0H='- **즉시 수행의 인계**: '
REL_TEXT=('작업 문서가 없는 즉시 수행은 확인할 수 있는 변경과 검증 근거로 아래대로 넘기고 이어받는다' '인계를 위해 spec·plan·summary를 쓰지 않는다'
          '문서가 없다는 이유로 위임을 승인받았거나 검증을 통과한 것으로 보지 않는다')
REL_NAMES='인계 글|받을 때|이어받은 변경|확인하지 못한 내용|커밋에서 검증한 결과|같은 대화|인계 글이 없을 때|'
REL_SUB=('  - 인계 글: |대화에 적고 파일을 만들지 않는다' '  - 인계 글: |`인계`의 `넘길 것` 넷에 아래 다섯을 더해 적는다'
         '  - 받을 때: |인계 글을 붙인 `/issue-work <번호>`는 즉시 수행을 명시한 요청으로 본다'
         '  - 받을 때: |시작 선택은 다시 묻지 않고, `## 진행 방식`의 `이미 정한 사항`에 있는 `즉시 수행 명시`의 허용 범위를 지금 환경에서 다시 본다'
         '  - 이어받은 변경: |작업 트리의 미커밋 변경을 아래 둘로 나눈다'
         '  - 이어받은 변경: |`git status`와 `git diff HEAD`를 인계 글의 파일 목록과 완료한 작업에 견줘 보고, 가릴 수 없으면 기존 변경으로 본다'
         '  - 확인하지 못한 내용: |인계 글과 작업 트리가 다른 것과 커밋 없이 검증한 결과다' '  - 확인하지 못한 내용: |확인한 내용과 나눠 사용자에게 알린다'
         '  - 확인하지 못한 내용: |검증 결과는 적힌 명령을 다시 실행해 통과한 뒤에만 근거로 쓴다'
         '  - 커밋에서 검증한 결과: |`### 구현 검증`의 `바뀌었는지의 판별`로 보아 그 커밋 뒤에 바뀐 것이 없으면 다시 실행하지 않고 이어 쓴다'
         '  - 커밋에서 검증한 결과: |바뀌었으면 `무효가 된 결과`로 다룬다'
         '  - 커밋에서 검증한 결과: |이어 쓴 결과가 있으면 PR을 내기 전에 그 명령을 다시 실행해야 한다고 결과 보고에 적는다'
         '  - 같은 대화: |같은 대화에서 모델만 바꿨으면 대화에 남은 결과를 `## 진행 방식`의 `즉시 수행`에 있는 `자체 검증`대로 쓴다'
         '  - 같은 대화: |커밋 없이 검증한 결과도 같다'
         '  - 인계 글이 없을 때: |고른 기록이 없으므로 시작 선택을 받고, 미커밋 변경이 있으면 이 이슈에서 만든 변경인지 함께 묻는다'
         '  - 인계 글이 없을 때: |작업 트리에서 확인되는 변경만 이어받고, 검증 결과는 확인하지 못했다고 알린다'
         '  - 인계 글이 없을 때: |기록을 남기는 방식을 고르면 앞서 파일을 고친 모델은 `인계`의 `summary가 없던 때`를 따른다'
         '  - 커밋에서 검증한 결과: |산출물을 적은 plan이 없으므로, 이 판별이 세지 않는 변경도 그 검증과 관계없다고 확인한 것만 빼고 모두 센다')
REL_DEEP_NOTE='이슈 번호|작업 위치|변경의 구분|고친 모델|검증 기록|'
REL_DEEP_OWN='이 이슈의 변경|기존 변경|'
REL_DEEP=('    - 이슈 번호: |이어받을 명령에 쓸 이슈 번호를 적는다' '    - 작업 위치: |저장소 경로와 브랜치를 적는다'
          '    - 변경의 구분: |이번 작업이 바꾼 파일과 기존 미커밋 변경을 나눠 적는다' '    - 변경의 구분: |한 파일에 두 변경이 함께 있으면 그 파일 안에서 나눠 적는다'
          '    - 고친 모델: |이번 작업의 파일을 고친 모델과 effort를 모두 적는다'
          '    - 검증 기록: |검증마다 명령과 결과, 검증한 커밋을 적고, 커밋 없이 검증했으면 `커밋 없음`을 적는다'
          '    - 이 이슈의 변경: |인계 글에 이번 작업이 바꾼 파일로 적혀 있고 작업 트리와 맞는 변경이다'
          '    - 이 이슈의 변경: |인계 글이 없으면 사용자가 이 이슈에서 만들었다고 확인한 변경이다'
          '    - 이 이슈의 변경: |`즉시 수행`에 있는 `기존 변경`으로 보지 않고 이어서 고친다'
          '    - 기존 변경: |그 밖의 미커밋 변경이며, 인계 글에 기존 변경으로 적힌 것, 인계 글에 없는 것, 인계 글과 다른 것이 든다'
          '    - 기존 변경: |되돌리거나 덮어쓰지 않는다' '    - 기존 변경: |`즉시 수행 명시`의 허용 범위와 `즉시 수행`에 있는 `기존 변경`은 이것만 가리킨다')
REL_SENT=("$RE_HEAD_L0H|3" '  - 인계 글: |2' '  - 받을 때: |2' '  - 이어받은 변경: |2' '  - 확인하지 못한 내용: |3' '  - 커밋에서 검증한 결과: |4' '  - 같은 대화: |2' '  - 인계 글이 없을 때: |3'
          '    - 이슈 번호: |1' '    - 작업 위치: |1' '    - 변경의 구분: |2' '    - 고친 모델: |1' '    - 검증 기록: |1' '    - 이 이슈의 변경: |3' '    - 기존 변경: |3')
# 연결 문장: `즉시 수행 명시`(허용 범위를 정하는 문장 앞), `즉시 수행`의 `기존 변경`. `--resume`의 규칙은 그대로다(D5)
REL_PTR_ASK='인계 글을 붙인 요청은 `## 재평가와 인계`의 `즉시 수행의 인계`를 따른다'
REL_PTR_OWN='  - 기존 변경: |앞 대화에서 이어받은 변경은 `## 재평가와 인계`의 `즉시 수행의 인계`에 있는 `이어받은 변경`대로 가린다'
REL_RESUME='  - 번호를 받은 때: |`active/`에 없는 이슈는 어느 경우든 재개하거나 정리하지 않고 끝낸다'

# check_re_l0 <파일> → 즉시 수행의 인계 항목, 연결 문장 둘과 그 자리, 그대로인 `--resume` 문장 (0건이면 통과)
check_re_l0() {
  local it b
  check_re_place "$1"
  it="$(re_item "$1" "$RE_HEAD_L0H")"
  need_all "$(printf '%s\n' "$it" | head -1)" '즉시 수행의 인계 첫 행' "${REL_TEXT[@]}"
  md_same "$(printf '%s\n' "$it" | md_names)" "$REL_NAMES" '즉시 수행의 인계 하위 목록'
  md_subs "$it" "${REL_SUB[@]}" "${REL_DEEP[@]}"
  md_same "$(printf '%s\n' "$it" | item_block '  - 인계 글: ' | re_deep_names)" "$REL_DEEP_NOTE" '인계 글에 더할 것 목록'
  md_same "$(printf '%s\n' "$it" | item_block '  - 이어받은 변경: ' | re_deep_names)" "$REL_DEEP_OWN" '이어받은 변경 목록'
  re_sents "$it" "${REL_SENT[@]}"
  b="$(md_item "$1" "$MD_HEAD_KNOWN" | item_block "$MDK_L0" | head -1)"
  need_all "$b" '즉시 수행 명시' "$REL_PTR_ASK"
  printf '%s\n' "$b" | A="$REL_PTR_ASK" B="${MDK_L0_TEXT[1]}" awk '{ i = index($0, ENVIRON["A"]); j = index($0, ENVIRON["B"]) } END { if (!(i && j && i < j)) print "즉시 수행 명시의 연결 문장이 허용 범위 문장 앞이 아님" }'
  sent_count "$b" '즉시 수행 명시' 3
  b="$(md_item "$1" "$MD_HEAD_L0")"
  md_subs "$b" "$REL_PTR_OWN"
  re_sents "$b" '  - 기존 변경: |3'
  md_subs "$(md_item "$1" "$MD_HEAD_BACK")" "$REL_RESUME"
}

# 이 절이 백틱으로 가리키는 이름. 절 제목 뒤에 적은 이름은 그 절에서, 절 제목 없이 적은 이름은 이 절에서 찾는다.
# 이 절 밖의 이름을 절 제목 없이 적은 것은 RE_REF_FAR에 있는 절에서 찾고, 이름이 아닌 값·기록 칸·명령은 RE_REF_WORDS에 적는다. 그 밖은 위반이다.
# 다른 절의 연결 문장이 `## 재평가와 인계` 뒤에 적은 이름과 `그 절의` 뒤에 적은 이름도 이 절에서 찾는다
RE_REF_FAR='실행할 수 없는 조합=## 진행 방식|필수 검증=## 진행 방식|중단 조건=## 위임 경로|결정 필요=## 위임 경로|이미 건너뛴 단계=## 위임 경로|바뀌었는지의 판별=### 구현 검증|다시 받는 조건=## 새 이슈 시작 시|즉시 수행 명시=## 진행 방식|즉시 수행=## 진행 방식|'
RE_REF_WORDS='진행 방식|독립 검증|감사 실행|진행 경로|계획 감사|계획 모델|구현 모델|감사 모델|수행 모델|수행 effort|모델 기록|루프 기록|다음 작업|특이 사항|결과|테스트|확인 필요|완료|부분 완료|생략|미정|해당 없음|직접 설정|위임|커밋 없음|-|(-)|--resume|/issue-work <번호>|/issue-work --resume <번호>|git status|git diff HEAD|재평가: <계기>, <유지나 이전 값 → 바꾼 값>, <정한 쪽>|'

# check_re_refs <파일> → 이 절이 가리키는 절 제목과 항목 이름, 다른 절이 가리키는 이 절의 항목 이름이 모두 있음 (0건이면 통과)
check_re_refs() {
  FAR="$RE_REF_FAR" WORDS="$RE_REF_WORDS" awk '
    function bare(s) { gsub(/[*`]/, "", s); return s }
    function known(sec, up, n) { return up == "" ? ((sec, n) in at) : ((sec, up, n) in under) }
    function miss(w) { if (!(w in told)) { told[w] = 1; print "재평가와 인계가 가리키는 이름이 없음: " w } }
    BEGIN { self = "## 재평가와 인계"
      k = split(ENVIRON["FAR"], f, "|"); for (i = 1; i < k; i++) { split(f[i], g, "="); far[g[1]] = g[2] }
      k = split(ENVIRON["WORDS"], f, "|"); for (i = 1; i < k; i++) word[f[i]] = 1 }
    FNR == 1 { pass++ }
    /^##+ / { h = $0; if (/^## /) { h2 = $0; h3 = "" } else h3 = $0; if (pass == 1) head[h] = 1; top = 0; next }
    pass == 1 && /^ *- / && index($0, ": ") {
      match($0, /^ */); d = RLENGTH; n = substr($0, d + 3); n = bare(substr(n, 1, index(n, ": ") - 1))
      while (top && dep[top] >= d) top--
      at[h2, n] = 1; if (h3 != "") at[h3, n] = 1
      for (i = 1; i <= top; i++) { under[h2, nam[i], n] = 1; if (h3 != "") under[h3, nam[i], n] = 1 }
      dep[++top] = d; nam[top] = n; next }
    pass == 2 && h2 == self {
      # 백틱 이름과 그 사이의 글을 번갈아 읽는다. 사이의 글이 `의`나 `에 있는`이면 앞 이름 아래에서 찾는다
      k = split($0, t, "`"); sec = ""; up = ""
      for (i = 2; i < k; i += 2) {
        n = t[i]; j = t[i - 1]; tied = (i > 2 && (j == "의 " || j == "에 있는 "))
        if (n ~ /^##+ /) { if (!(n in head)) miss(n); sec = n; up = ""; continue }
        if (!tied) { sec = ""; up = "" }
        if (sec != "") { if (!known(sec, up, n)) miss(sec " > " up " > " n) }
        else if ((self, n) in at) sec = self
        else if (n in far) { sec = far[n]; if (!known(sec, "", n)) miss(sec " > " n) }
        else if (!(n in word)) miss(n)
        up = n
      }
      next }
    pass == 2 && index($0, "`" self "`") {
      k = split($0, t, "`"); on = 0; up = ""
      for (i = 2; i < k; i += 2) {
        n = t[i]; j = t[i - 1]
        if (n == self) { on = 1; up = ""; continue }
        if (on && (j == "의 " || j == "에 있는 ")) { if (!known(self, up, n)) miss("(" h ") " self " > " up " > " n); up = n }
        else if (on && ((j == "와 " && up != "") || j ~ /그 절의 $/)) { if (!known(self, "", n)) miss("(" h ") " self " > " n); up = n }
        else { up = ""; if (j !~ /^[^.]*$/) on = 0 }
      } }' "$1" "$1"
}

# workflow 템플릿: 진행 루프의 단계 목록 뒤 단락 1개. 계기, 인계, 재개할 때의 대조를 한 문장씩 적고 새 절을 가리킨다
REL_WF_HEAD='재평가와 인계: '
REL_WF=('작업 범위나 위험이 달라지거나, 같은 실패가 되풀이되거나, 도구나 권한이 부족하거나, 사용자가 모델 변경을 요청하면'
        '남은 작업만 보고 진행 방식을 다시 판단하고, 바꿔야 하면 이유와 대안을 보여 준 뒤 사용자 결정을 받는다'
        '완료한 작업, 남은 작업, 유효한 검증 결과, 미해결 사항을 나눠 넘기고' '모델이 바뀌었다는 이유만으로 완료한 작업이나 검증을 다시 하지 않는다'
        '`--resume`은 이어 가기 전에 지금 모델과 실행 환경에서 기존 진행 방식과 승인 범위를 유지할 수 있는지 확인한다'
        '상세는 issue-work SKILL.md `## 재평가와 인계`를 따른다')

# check_re_wf <workflow 템플릿> → 재평가와 인계 단락의 수와 자리, 문구, 문장 수 (0건이면 통과)
check_re_wf() {
  local b p
  b="$(loop_section "$1")"
  printf '%s\n' "$b" | awk -v h="$REL_WF_HEAD" '/^5\. \*\*/ { five = NR } index($0, "감사 자동 호출: ") == 1 { call = NR } index($0, h) == 1 { n++; at = NR }
    END { if (n != 1) print "진행 루프의 재평가와 인계 단락 " n + 0 "개 (기대 1개)"
          else if (!(five && call > five && at > call)) print "재평가와 인계 단락이 단계 목록과 감사 자동 호출 단락 뒤가 아님" }'
  p="$(printf '%s\n' "$b" | awk -v h="$REL_WF_HEAD" 'index($0, h) == 1')"
  need_all "$p" '재평가와 인계 단락' "${REL_WF[@]}"
  sent_count "$p" '재평가와 인계 단락' 4
}

# 변형: 자리 이동, 목록 추가·삭제, 뜻을 바꾼 문장, 예외 문장, 연결 문장의 다른 자리, 가리키는 이름의 원본 변경
move_item "$RE_HEAD_L0H" '## 진행 루프' > "$sandbox/rl-out.md"
sub_literal "$SKILL" "${REL_TEXT[1]}" '인계를 위해 summary를 새로 쓴다' > "$sandbox/rl-doc.md"
sub_literal "$SKILL" "${REL_TEXT[2]}." "${REL_TEXT[2]}. 앞 모델이 통과했다고 적었으면 통과한 것으로 본다." > "$sandbox/rl-except.md"
sub_literal "$SKILL" "${REL_SUB[0]#*|}" '`.ai/99_workspace/`에 파일로 적는다' > "$sandbox/rl-file.md"
drop_row '    - 고친 모델: ' > "$sandbox/rl-nomodel.md"
sub_literal "$SKILL" "${REL_DEEP[4]#*|}" '지금 모델과 effort만 적는다' > "$sandbox/rl-lastmodel.md"
add_after '    - 검증 기록: ' '    - 승인: 새 모델에 커밋과 push를 승인한다고 적는다.' > "$sandbox/rl-approve.md"
sub_literal "$SKILL" "${REL_SUB[2]#*|}" '인계 글을 붙인 `/issue-work --resume <번호>`는 즉시 수행을 명시한 요청으로 본다' > "$sandbox/rl-resume.md"
sub_literal "$SKILL" "${REL_SUB[3]#*|}" '시작 선택과 허용 범위를 다시 보지 않고 이어 간다' > "$sandbox/rl-noscope.md"
sub_literal "$SKILL" "${REL_DEEP[8]#*|}" '`즉시 수행`에 있는 `기존 변경`으로 보고 고치지 않는다' > "$sandbox/rl-asold.md"
sub_literal "$SKILL" "${REL_SUB[5]#*|}" '가릴 수 없으면 이 이슈의 변경으로 본다' > "$sandbox/rl-guess.md"
sub_literal "$SKILL" "${REL_DEEP[10]#*|}" '이어 가는 데 필요하면 덮어쓴다' > "$sandbox/rl-overwrite.md"
sub_literal "$SKILL" "${REL_SUB[8]#*|}" '검증 결과는 인계 글에 통과로 적혀 있으면 통과로 적는다' > "$sandbox/rl-pass.md"
sub_literal "$SKILL" "${REL_SUB[7]#*|}" '확인한 내용과 나누지 않고 알린다' > "$sandbox/rl-mixed.md"
sub_literal "$SKILL" "${REL_SUB[9]#*|}" '커밋이 있어도 모두 다시 실행한다' > "$sandbox/rl-rerun.md"
sub_literal "$SKILL" "${REL_SUB[11]#*|}" '이어 쓴 결과로 PR을 낸다' > "$sandbox/rl-pr.md"
sub_literal "$SKILL" "${REL_SUB[17]#*|}" '이 판별이 세지 않는 변경은 산출물이어도 세지 않는다' > "$sandbox/rl-skipout.md"
sub_literal "$SKILL" "${REL_SUB[17]#*|}" '이 판별이 세지 않는 변경도 그 검증과 관계없는 것까지 모두 센다' > "$sandbox/rl-countall.md"
sub_literal "$SKILL" "${REL_SUB[14]#*|}" '시작 선택을 받지 않고 미커밋 변경을 모두 이 이슈에서 만든 변경으로 본다' > "$sandbox/rl-nonote.md"
drop_row '  - 확인하지 못한 내용: ' > "$sandbox/rl-less.md"
add_after '  - 인계 글이 없을 때: ' '  - 작은 변경: 작은 변경은 확인하지 않고 이어받는다.' > "$sandbox/rl-extra.md"
drop_literal "$SKILL" " ${REL_PTR_ASK}." | A="${MDK_L0_TEXT[1]}." P="$REL_PTR_ASK" awk '{ if (i = index($0, ENVIRON["A"])) $0 = substr($0, 1, i + length(ENVIRON["A"]) - 1) " " ENVIRON["P"] "." substr($0, i + length(ENVIRON["A"])); print }' > "$sandbox/rl-ptr-late.md"
drop_literal "$SKILL" " ${REL_PTR_OWN#*|}." | P="${REL_PTR_OWN#*|}" awk '{ print } index($0, "  - 그대로 두는 것: ") == 1 { print "    " ENVIRON["P"] "." }' > "$sandbox/rl-own-sub.md"
sub_literal "$SKILL" "${REL_RESUME#*|}" '`active/`에 없는 이슈는 인계 글이 있으면 재개한다' > "$sandbox/rl-back.md"
# 가리키는 이름의 원본을 바꾸거나 이 절에 없는 이름을 적은 사본
sub_literal "$SKILL" "$PJ_HEAD" '- **판정한 뒤의 변경**: ' > "$sandbox/rn-item.md"
awk '$0 == "## 감사 자동 호출" { $0 = "## 감사 호출" } { print }' "$SKILL" > "$sandbox/rn-head.md"
move_item '  - 범위 이탈: ' '  - 필수 검증: ' > "$sandbox/rn-under.md"
sub_literal "$SKILL" '- **재개할 때의 대조**: ' '- **재개 대조**: ' > "$sandbox/rn-self.md"
sub_literal "$SKILL" "${REL_SUB[10]#*|}" '바뀌었으면 `낡은 결과`로 다룬다' > "$sandbox/rn-new.md"
sub_literal "$SKILL" '- **실행할 수 없는 조합**: ' '- **빼는 조합**: ' > "$sandbox/rn-far.md"
sub_literal "$SKILL" '`재개할 때의 대조`를 하고 그 결과를' '`재개 점검`을 하고 그 결과를' > "$sandbox/rn-in.md"
sub_literal "$SKILL" '`즉시 수행의 인계`에 있는 `이어받은 변경`대로' '`즉시 수행의 인계`에 있는 `넘겨받은 변경`대로' > "$sandbox/rn-in-sub.md"
for v in rl-out rl-doc rl-except rl-file rl-nomodel rl-lastmodel rl-approve rl-resume rl-noscope rl-asold rl-guess rl-overwrite rl-pass rl-mixed rl-rerun rl-pr rl-skipout rl-countall rl-nonote \
         rl-less rl-extra rl-ptr-late rl-own-sub rl-back rn-item rn-head rn-under rn-self rn-new rn-far rn-in rn-in-sub; do
  variant_differs "$SKILL" "$sandbox/$v.md" "즉시 수행 인계 사전 점검: $v"
done

assert_structure check_re_l0 "$SKILL"                     pass "즉시 수행 인계: 실제 SKILL.md 통과"
assert_structure check_re_l0 "$sandbox/rl-out.md"         fail "즉시 수행 인계: 항목의 자리 이동 격추"
assert_structure check_re_l0 "$sandbox/rl-doc.md"         fail "즉시 수행 인계: 인계를 위해 문서를 만드는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-except.md"      fail "즉시 수행 인계: 앞 모델의 말로 통과시키는 예외 문장 추가 격추"
assert_structure check_re_l0 "$sandbox/rl-file.md"        fail "즉시 수행 인계: 인계 글을 파일로 만드는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-nomodel.md"     fail "즉시 수행 인계: 인계 글에서 고친 모델 삭제 격추"
assert_structure check_re_l0 "$sandbox/rl-lastmodel.md"   fail "즉시 수행 인계: 지금 모델만 적는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-approve.md"     fail "즉시 수행 인계: 인계 글로 승인을 더하는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-resume.md"      fail "즉시 수행 인계: 받는 명령을 --resume으로 바꾼 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-noscope.md"     fail "즉시 수행 인계: 허용 범위를 다시 보지 않는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-asold.md"       fail "즉시 수행 인계: 이어받은 변경을 기존 변경으로 보게 한 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-guess.md"       fail "즉시 수행 인계: 가릴 수 없는 변경을 이 이슈의 변경으로 보는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-overwrite.md"   fail "즉시 수행 인계: 기존 변경을 덮어쓰는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-pass.md"        fail "즉시 수행 인계: 확인하지 못한 결과를 통과로 적는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-mixed.md"       fail "즉시 수행 인계: 확인하지 못한 내용을 나누지 않는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-rerun.md"       fail "즉시 수행 인계: 유효한 결과를 다시 실행하는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-pr.md"          fail "즉시 수행 인계: PR 전에 다시 실행하라는 안내를 뺀 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-skipout.md"      fail "즉시 수행 인계: 세지 않는 변경을 산출물이어도 빼는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-countall.md"     fail "즉시 수행 인계: 관련 없는 변경까지 모두 세는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-nonote.md"      fail "즉시 수행 인계: 인계 글 없이 묻지 않고 이어받는 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-less.md"        fail "즉시 수행 인계: 확인하지 못한 내용 삭제 격추"
assert_structure check_re_l0 "$sandbox/rl-extra.md"       fail "즉시 수행 인계: 목록 밖 하위 항목 추가 격추"
assert_structure check_re_l0 "$sandbox/rl-ptr-late.md"    fail "즉시 수행 인계: 즉시 수행 명시 연결 문장을 허용 범위 뒤로 옮긴 사본 격추"
assert_structure check_re_l0 "$sandbox/rl-own-sub.md"     fail "즉시 수행 인계: 기존 변경 연결 문장의 다른 항목 이동 격추"
assert_structure check_re_l0 "$sandbox/rl-back.md"        fail "즉시 수행 인계: active에 없는 이슈를 재개하는 사본 격추"
drop_cases check_re_l0 '즉시 수행 인계' "$RE_HEAD_L0H" "${REL_TEXT[@]}" "$REL_PTR_ASK"
md_sub_cases check_re_l0 '즉시 수행 인계' "${REL_SUB[@]}" "${REL_DEEP[@]}" "$REL_PTR_OWN" "$REL_RESUME"

assert_structure check_re_refs "$SKILL"                   pass "즉시 수행 인계: 절이 가리키는 이름, 실제 SKILL.md 통과"
assert_structure check_re_refs "$sandbox/rn-item.md"      fail "즉시 수행 인계: 다른 절의 가리키는 항목 이름 변경 격추"
assert_structure check_re_refs "$sandbox/rn-head.md"      fail "즉시 수행 인계: 가리키는 절 제목 변경 격추"
assert_structure check_re_refs "$sandbox/rn-under.md"     fail "즉시 수행 인계: 가리키는 하위 항목의 다른 항목 이동 격추"
assert_structure check_re_refs "$sandbox/rn-self.md"      fail "즉시 수행 인계: 이 절의 가리키는 항목 이름 변경 격추"
assert_structure check_re_refs "$sandbox/rn-new.md"       fail "즉시 수행 인계: 없는 이름을 가리키는 사본 격추"
assert_structure check_re_refs "$sandbox/rn-far.md"       fail "즉시 수행 인계: 절 제목 없이 적은 다른 절의 이름 변경 격추"
assert_structure check_re_refs "$sandbox/rn-in.md"        fail "즉시 수행 인계: 다른 절이 이 절에 없는 항목을 가리키는 사본 격추"
assert_structure check_re_refs "$sandbox/rn-in-sub.md"    fail "즉시 수행 인계: 다른 절이 이 절에 없는 하위 항목을 가리키는 사본 격추"

assert_structure check_re_wf "$WORKFLOW_TPL" pass "즉시 수행 인계: 실제 workflow 템플릿 통과"
tpl_drop_cases check_re_wf '즉시 수행 인계 workflow' "$WORKFLOW_TPL" "$REL_WF_HEAD" "${REL_WF[@]}"
awk -v h="$REL_WF_HEAD" 'index($0, h) == 1 { buf = $0; next } { print } /^## 작업 진행 중$/ && buf != "" { print ""; print buf }' "$WORKFLOW_TPL" > "$sandbox/rw-out.md"
awk -v h="$REL_WF_HEAD" '{ print } index($0, h) == 1 { print ""; print }' "$WORKFLOW_TPL" > "$sandbox/rw-twice.md"
sub_literal "$WORKFLOW_TPL" "${REL_WF[5]}." "${REL_WF[5]}. 급하면 묻지 않고 모델을 바꾼다." > "$sandbox/rw-except.md"
for v in rw-out rw-twice rw-except; do variant_differs "$WORKFLOW_TPL" "$sandbox/$v.md" "즉시 수행 인계 workflow 사전 점검: $v"; done
assert_structure check_re_wf "$sandbox/rw-out.md"    fail "즉시 수행 인계: workflow 단락의 다른 절 이동 격추"
assert_structure check_re_wf "$sandbox/rw-twice.md"  fail "즉시 수행 인계: workflow 단락 중복 격추"
assert_structure check_re_wf "$sandbox/rw-except.md" fail "즉시 수행 인계: workflow 단락에 예외 문장 추가 격추"

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
