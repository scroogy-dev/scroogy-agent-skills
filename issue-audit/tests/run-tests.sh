#!/usr/bin/env bash
#
# issue-audit 회귀 테스트 러너 (외부 의존성 없음, ADR 0001).
#
# classify-risk.sh 의 기대값은 테스트에 적지 않고 SKILL.md 매트릭스·등급별 처리·2단계 상태·
# 판정·이모지 대응표에서 추출한다 — 표가 SSoT 이고 스크립트가 그것을 옮긴 사본이므로,
# 한쪽만 바뀌면 드리프트가 잡힌다. 이모지도 대응표에서만 합성하고 러너 본문에 리터럴로 적지 않는다.
# next-finding-number.sh 는 SKILL.md 가 서술한 함정(번호 건너뜀·재사용·발견 0건 회차)을
# 반례 fixture 로 재현해 격추 여부를 확인한다.
# check-plan.sh 는 계획 감사(--plan)의 추적성·AC 대조 출력 종류를 이슈 본문·spec·plan 정상 fixture 의 변형으로
# 재현해 격추 여부와 고정 Task 판정·공집합·사용오류를 확인하고, issue-work 템플릿 예시가 앵커와 맞는지 본다.
#
# 모두 통과하면 exit 0, 하나라도 실패하면 exit 1.

set -o pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="$HERE/../SKILL.md"
CLASSIFY="$HERE/../scripts/classify-risk.sh"
NEXTNUM="$HERE/../scripts/next-finding-number.sh"
CHECKPLAN="$HERE/../scripts/check-plan.sh"

pass=0
fail=0

ok() { echo "ok     - $1"; pass=$((pass + 1)); }
ng() { echo "NOT OK - $1"; fail=$((fail + 1)); }

for s in "$CLASSIFY" "$NEXTNUM" "$CHECKPLAN"; do
  [ -x "$s" ] || { echo "NOT OK - 헬퍼 실행 권한 없음 — $s"; exit 1; }
done

# cell <행> <열 번호> → 앞뒤 공백을 제거한 셀 값
cell() {
  printf '%s\n' "$1" | awk -F'|' -v i="$2" '{
    v = $(i + 1)
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
    print v
  }'
}

# --- SKILL.md 이모지 대응표 추출 ----------------------------------------------
#
# "**이모지 대응표**" 볼드 행 다음의 연속된 표 행만 잡는다. 첫 행은 헤더, 둘째는 구분선,
# 나머지가 데이터 행(적합성 4·등급 4·상태 3·판정 3)이다. 기대 출력의 이모지는 이 표에서만
# 합성한다 — 표가 SSoT 이므로 한쪽만 바뀌면 여기서 드리프트가 잡힌다.

emoji_rows() {
  awk '
    /^\*\*이모지 대응표\*\*/ { f = 1; next }
    f && /^\|/ { print; n++; next }
    f && n > 0 { exit }
  ' "$SKILL"
}

erows="$(emoji_rows)"
edata_count="$(($(printf '%s\n' "$erows" | grep -c '^|') - 2))"
if [ "$edata_count" -ne 14 ]; then
  ng "대응표 추출: 데이터 14행 기대, 실제 ${edata_count}행"
  echo "-----"; echo "passed: $pass, failed: $fail"; exit 1
fi
ok "대응표 추출: 데이터 14행(적합성 4·등급 4·상태 3·판정 3)"

# emoji_of <값> → 대응표의 이모지. 값은 적합성·등급·상태·판정에 걸쳐 유일하므로 구분 열은 보지 않는다.
emoji_of() {
  printf '%s\n' "$erows" | awk -F'|' -v want="$1" '
    NR <= 2 { next }
    {
      v = $3; e = $4
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", e)
      if (v == want) { print e; found = 1; exit }
    }
    END { if (!found) exit 1 }
  '
}

# labeled <값> → 헬퍼가 내는 `<이모지> <값>` 기대 문자열
labeled() {
  local e
  e="$(emoji_of "$1")" || return 1
  printf '%s %s\n' "$e" "$1"
}

# --- 매트릭스 6조합 전수 대조 (SKILL.md 표에서 기대값 추출) --------------------

matrix_rows() {
  awk '
    /영향 . 발생확률 매트릭스/ { f = 1; next }
    f && /^\|/ { print; n++; next }
    f && n > 0 { exit }
  ' "$SKILL"
}

rows="$(matrix_rows)"
row_count="$(printf '%s\n' "$rows" | grep -c '^|')"
if [ "$row_count" -ne 5 ]; then
  ng "매트릭스 추출: 표 행 5개 기대, 실제 ${row_count}개"
  echo "-----"; echo "passed: $pass, failed: $fail"; exit 1
fi
ok "매트릭스 추출: 표 행 5개(헤더·구분선·데이터 3행)"

header="$(printf '%s\n' "$rows" | sed -n '1p')"
like1="$(cell "$header" 2)"
like2="$(cell "$header" 3)"

checked=0
for i in 3 4 5; do
  row="$(printf '%s\n' "$rows" | sed -n "${i}p")"
  impact="$(cell "$row" 1)"
  for col in 1 2; do
    case "$col" in
      1) like="$like1" ;;
      2) like="$like2" ;;
    esac
    grade="$(cell "$row" $((col + 1)))"
    if ! want="$(labeled "$grade")"; then
      ng "매트릭스: [$impact × $like] — 대응표에 [$grade] 없음"
      checked=$((checked + 1))
      continue
    fi
    got="$("$CLASSIFY" --impact "$impact" --likelihood "$like" 2>&1)"
    if [ "$got" = "$want" ]; then
      ok "매트릭스: [$impact × $like] → $want"
    else
      ng "매트릭스: [$impact × $like] 기대 [$want], 실제 [$got]"
    fi
    checked=$((checked + 1))
  done
done
[ "$checked" -eq 6 ] && ok "매트릭스: 6조합 전수 대조" || ng "매트릭스: ${checked}조합만 대조(기대 6)"

# git-review 사본과 매트릭스가 갈리지 않았는지 확인한다 — 두 스킬이 같은 표를 복사해 쓰므로
# 한쪽만 고치면 같은 발견에 다른 등급이 붙는다. 사본이 없는 설치본에서는 건너뛴다.
PEER="$HERE/../../git-review/scripts/classify-risk.sh"
if [ -x "$PEER" ]; then
  drift=0
  for i in 3 4 5; do
    row="$(printf '%s\n' "$rows" | sed -n "${i}p")"
    impact="$(cell "$row" 1)"
    for like in "$like1" "$like2"; do
      a="$("$CLASSIFY" --impact "$impact" --likelihood "$like" 2>&1)"
      b="$("$PEER" --impact "$impact" --likelihood "$like" 2>&1)"
      # 두 헬퍼 모두 `<이모지> <등급>` 을 내므로 전체 문자열을 비교한다 — 등급뿐 아니라
      # 등급의 색까지 함께 잡힌다. 같은 발견에 스킬마다 다른 색이 붙으면 신호가 갈린다.
      [ "$a" = "$b" ] || { drift=1; ng "사본 대조: [$impact × $like] issue-audit [$a] vs git-review [$b]"; }
    done
  done
  [ "$drift" -eq 0 ] && ok "사본 대조: git-review classify-risk.sh 와 매트릭스·이모지 일치"
else
  ok "사본 대조: git-review 사본 없음 — 건너뜀 (설치본 단독 실행)"
fi

# --- 등급별 기본 처리 (SKILL.md 표에서 기대값 추출) ---------------------------

treatment_rows() {
  awk '
    /^#### 등급별 기본 처리 기준/ { f = 1; next }
    f && /^\|/ { print; n++; next }
    f && n > 0 { exit }
  ' "$SKILL"
}

trows="$(treatment_rows)"
tcount="$(printf '%s\n' "$trows" | grep -c '^|')"
if [ "$tcount" -ne 6 ]; then
  ng "등급별 처리 추출: 표 행 6개 기대, 실제 ${tcount}개"
else
  ok "등급별 처리 추출: 표 행 6개(헤더·구분선·등급 4행)"
  for i in 3 4 5 6; do
    row="$(printf '%s\n' "$trows" | sed -n "${i}p")"
    level="$(cell "$row" 1)"
    want="$(cell "$row" 2)"
    got="$("$CLASSIFY" --treatment "$level" 2>&1)"
    if [ "$got" = "$want" ]; then
      ok "등급별 처리: $level → 표와 일치"
    else
      ng "등급별 처리: $level 기대 [$want], 실제 [$got]"
    fi
    # --treatment 는 이모지 접두가 붙은 등급도 받는다. 출력은 처리 문구 그대로라 이모지가 붙지 않는다.
    if inp="$(labeled "$level")"; then
      got="$("$CLASSIFY" --treatment "$inp" 2>&1)"
      if [ "$got" = "$want" ]; then
        ok "입력 호환: --treatment 접두 입력 [$level] → 처리 문구"
      else
        ng "입력 호환: --treatment 접두 입력 [$level] 기대 [$want], 실제 [$got]"
      fi
    else
      ng "입력 호환: --treatment 접두 입력 [$level] — 대응표에 없음"
    fi
  done
fi

# --- 1단계 상태 산출 -----------------------------------------------------------
#
# 1단계 상태는 별도 표 없이 항목 판정 값을 그대로 쓴다. 대응표 적합성 4행의 값이
# SKILL.md 판정 기준 표에 실재하는지 먼저 확인하고, 서열 매핑은 아래 케이스로 검사한다.

for j in '충족(PASS)' '미충족(FAIL)' '부분 충족(PARTIAL)' '판정 불가(N/A)'; do
  grep -qF "$j" "$SKILL" && ok "1단계 상태: 판정 값 '$j' 존재" || ng "1단계 상태: 판정 값 '$j' 없음"
done

# assert_compliance <기대 판정> <설명> <판정...>
assert_compliance() {
  local expect="$1" desc="$2"; shift 2
  local want got
  want="$(labeled "$expect")" || { ng "1단계 상태: $desc — 대응표에 [$expect] 없음"; return; }
  got="$("$CLASSIFY" --compliance "$@" 2>&1)"
  if [ "$got" = "$want" ]; then
    ok "1단계 상태: $desc → $want"
  else
    ng "1단계 상태: $desc 기대 [$want], 실제 [$got]"
  fi
}

assert_compliance '충족(PASS)'         '단일 충족'          '충족(PASS)'
assert_compliance '미충족(FAIL)'       '단일 미충족'        '미충족(FAIL)'
assert_compliance '부분 충족(PARTIAL)' '단일 부분 충족'      '부분 충족(PARTIAL)'
assert_compliance '판정 불가(N/A)'     '단일 판정 불가'      '판정 불가(N/A)'
# 판정 불가(N/A)는 서열 최하위라 다른 값이 하나라도 있으면 묻히고, 전부 판정 불가일 때만 나온다.
assert_compliance '충족(PASS)'         '판정 불가가 묻힘'    '충족(PASS)' '충족(PASS)' '판정 불가(N/A)'
assert_compliance '판정 불가(N/A)'     '전부 판정 불가'      '판정 불가(N/A)' '판정 불가(N/A)'
assert_compliance '부분 충족(PARTIAL)' '부분 충족 포함'      '충족(PASS)' '부분 충족(PARTIAL)' '충족(PASS)'
assert_compliance '미충족(FAIL)'       '미충족 포함'         '부분 충족(PARTIAL)' '미충족(FAIL)' '판정 불가(N/A)'
# 최고값 기준임을 확인한다 — 충족이 다수여도 미충족 1건이 상태를 정한다.
assert_compliance '미충족(FAIL)'       '충족 다수 + 미충족 1건' '충족(PASS)' '충족(PASS)' '충족(PASS)' '미충족(FAIL)'

# --- 2단계 상태 산출 -----------------------------------------------------------
#
# 상태 표의 세 번째 행은 "낮음(LOW) 이하 또는 발견 없음"이라 값이 아니라 서술이다.
# 표에서 기대값을 뽑는 대신 세 상태 문자열의 실재만 확인하고, 매핑은 아래 케이스로 검사한다.

for s in '보완 필요(FAIL)' '주의(WARN)' '통과(PASS)'; do
  grep -qF "$s" "$SKILL" && ok "2단계 상태: 상태 값 '$s' 존재" || ng "2단계 상태: 상태 값 '$s' 없음"
done

# assert_status <기대 상태> <설명> [위험도...]
assert_status() {
  local status="$1" desc="$2"; shift 2
  local want got
  want="$(labeled "$status")" || { ng "2단계 상태: $desc — 대응표에 [$status] 없음"; return; }
  got="$("$CLASSIFY" --status "$@" 2>&1)"
  if [ "$got" = "$want" ]; then
    ok "2단계 상태: $desc → $want"
  else
    ng "2단계 상태: $desc 기대 [$want], 실제 [$got]"
  fi
}

assert_status '통과(PASS)'      '발견 없음'
assert_status '통과(PASS)'      '정보만'            '정보(INFO)'
assert_status '통과(PASS)'      '낮음 이하'          '낮음(LOW)' '정보(INFO)'
assert_status '주의(WARN)'      '중간 포함'          '낮음(LOW)' '중간(MEDIUM)'
assert_status '보완 필요(FAIL)' '높음 포함'          '정보(INFO)' '높음(HIGH)' '중간(MEDIUM)'
assert_status '보완 필요(FAIL)' '높음 단독'          '높음(HIGH)'
# 최고값 기준임을 확인한다 — 낮은 등급이 다수여도 상태를 낮추지 않는다.
assert_status '보완 필요(FAIL)' '낮음 다수 + 높음 1건' '낮음(LOW)' '낮음(LOW)' '낮음(LOW)' '높음(HIGH)'

# --- 판정 산출 ----------------------------------------------------------------
#
# SKILL.md 판정 표에서 "최고 상태 → 판정" 매핑을 추출한다. 기대 판정을 러너에 적지 않는다.
# 최고 상태 셀에는 1단계·2단계 값이 ` · ` 로 나열되므로 셀을 나눠 정확 일치로 행을 찾는다
# — 부분 문자열로 찾으면 `충족(PASS)` 가 `부분 충족(PARTIAL)` 셀에도 걸린다.

verdict_rows() {
  awk '
    /^\| *최고 상태 *\| *판정 *\|/ { f = 1 }
    f && /^\|/ { print; n++; next }
    f && n > 0 { exit }
  ' "$SKILL"
}

vrows="$(verdict_rows)"
vrow_count="$(printf '%s\n' "$vrows" | grep -c '^|')"
if [ "$vrow_count" -ne 5 ]; then
  ng "판정: 표 행 5개 기대, 실제 ${vrow_count}개"
else
  ok "판정: 표 행 5개(헤더·구분선·데이터 3행)"
fi

# verdict_for <상태> → 그 상태가 나열된 행의 판정 값
verdict_for() {
  printf '%s\n' "$vrows" | awk -F'|' -v want="$1" '
    NR <= 2 { next }
    {
      s = $2; v = $3
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", s)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
      if (index(" · " s " · ", " · " want " · ") > 0) { print v; found = 1; exit }
    }
    END { if (!found) exit 1 }
  '
}

# assert_verdict <최고 상태> <상태 A> <상태 B> <설명>
# 기대값은 표에서 합성하고, 인자 순서를 뒤집은 호출도 같은 기대값과 대조한다
# — 두 호출의 출력끼리만 비교하면 둘 다 오류로 비어도 통과한다.
assert_verdict() {
  local top="$1" a="$2" b="$3" desc="$4"
  local v want got1 got2
  v="$(verdict_for "$top")" || { ng "판정: $desc — 판정 표에 [$top] 행 없음"; return; }
  want="$(labeled "$v")"    || { ng "판정: $desc — 대응표에 [$v] 없음"; return; }
  got1="$("$CLASSIFY" --verdict "$a" "$b" 2>&1)"
  got2="$("$CLASSIFY" --verdict "$b" "$a" 2>&1)"
  if [ "$got1" = "$want" ] && [ "$got2" = "$want" ]; then
    ok "판정: $desc → $want (순서 무관)"
  else
    ng "판정: $desc 기대 [$want], 실제 [$got1] / 역순 [$got2]"
  fi
}

assert_verdict '충족(PASS)'         '충족(PASS)'         '통과(PASS)'         '충족 + 통과'
assert_verdict '판정 불가(N/A)'     '판정 불가(N/A)'     '통과(PASS)'         '판정 불가 + 통과'
assert_verdict '부분 충족(PARTIAL)' '부분 충족(PARTIAL)' '통과(PASS)'         '부분 충족 + 통과'
assert_verdict '주의(WARN)'         '주의(WARN)'         '충족(PASS)'         '주의 + 충족'
assert_verdict '주의(WARN)'         '판정 불가(N/A)'     '주의(WARN)'         '판정 불가 + 주의'
assert_verdict '미충족(FAIL)'       '미충족(FAIL)'       '통과(PASS)'         '미충족 + 통과'
assert_verdict '보완 필요(FAIL)'    '보완 필요(FAIL)'    '부분 충족(PARTIAL)' '보완 필요 + 부분 충족'

# --- 입력 호환 ----------------------------------------------------------------
#
# 헬퍼 출력(`<이모지> <값>`)을 그대로 되넘길 수 있어야 한다. 접두가 붙은 입력도 대응표에서
# 합성하고, 기대값은 접두 없는 호출의 출력이 아니라 표에서 합성한 값과 비교한다
# — 두 호출이 모두 오류로 비면 서로 같아져 통과하기 때문이다.

# assert_input_compat <설명> <기대 값> <인자...>
assert_input_compat() {
  local desc="$1" expect="$2"; shift 2
  local want got
  want="$(labeled "$expect")" || { ng "입력 호환: $desc — 대응표에 [$expect] 없음"; return; }
  got="$("$CLASSIFY" "$@" 2>&1)"
  if [ "$got" = "$want" ]; then
    ok "입력 호환: $desc → $want"
  else
    ng "입력 호환: $desc 기대 [$want], 실제 [$got]"
  fi
}

assert_input_compat '--compliance 접두 입력' '부분 충족(PARTIAL)' \
  --compliance "$(labeled '부분 충족(PARTIAL)')"
assert_input_compat '--compliance 접두·비접두 혼합' '미충족(FAIL)' \
  --compliance "$(labeled '미충족(FAIL)')" '충족(PASS)' "$(labeled '판정 불가(N/A)')"
assert_input_compat '--status 접두 입력' '주의(WARN)' \
  --status "$(labeled '중간(MEDIUM)')"
assert_input_compat '--status 접두·비접두 혼합' '보완 필요(FAIL)' \
  --status '낮음(LOW)' "$(labeled '높음(HIGH)')" '정보(INFO)'
assert_input_compat '--verdict 접두 입력' '조건부 적합(CONDITIONAL)' \
  --verdict "$(labeled '부분 충족(PARTIAL)')" "$(labeled '주의(WARN)')"
assert_input_compat '--verdict 접두·비접두 혼합' '적합(PASS)' \
  --verdict "$(labeled '판정 불가(N/A)')" '통과(PASS)'

# --- classify-risk 사용오류 ----------------------------------------------------

# 종료 코드와 함께 표준 출력이 비어 있는지도 본다 — 사용오류인데 산출값이 나오면
# 호출자가 그 값을 읽어 쓰므로, 종료 코드만 보는 검사로는 그 경로를 잡지 못한다.
assert_usage_error() {
  local desc="$1" script="$2"; shift 2
  local out rc
  out="$("$script" "$@" 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 2 ]; then
    ng "사용오류: $desc — exit 2 기대, 실제 $rc"
  elif [ -n "$out" ]; then
    ng "사용오류: $desc — 표준 출력에 산출값이 남음 [$out]"
  else
    ok "사용오류: $desc (exit 2)"
  fi
}

assert_usage_error '알 수 없는 영향 축'     "$CLASSIFY" --impact '심각' --likelihood '통상 사용'
assert_usage_error '알 수 없는 발생확률 축' "$CLASSIFY" --impact '기능 저하' --likelihood '가끔'
assert_usage_error '축 인자 누락'           "$CLASSIFY" --impact '기능 저하'
assert_usage_error '발생확률 축 단독'       "$CLASSIFY" --likelihood '통상 사용'
assert_usage_error '인자 없음'              "$CLASSIFY"
assert_usage_error '알 수 없는 옵션'        "$CLASSIFY" --grade '높음(HIGH)'
assert_usage_error '알 수 없는 위험도'      "$CLASSIFY" --treatment '치명적'

assert_usage_error '--compliance 인자 0개'      "$CLASSIFY" --compliance
assert_usage_error '--compliance 알 수 없는 판정' "$CLASSIFY" --compliance '통과(PASS)'
assert_usage_error '--compliance 등급 값 혼입'   "$CLASSIFY" --compliance '충족(PASS)' '높음(HIGH)'
assert_usage_error '--status 알 수 없는 위험도'  "$CLASSIFY" --status '치명적'
assert_usage_error '--status 판정 값 혼입'       "$CLASSIFY" --status '충족(PASS)'
assert_usage_error '--verdict 인자 0개'          "$CLASSIFY" --verdict
assert_usage_error '--verdict 인자 1개'          "$CLASSIFY" --verdict '충족(PASS)'
assert_usage_error '--verdict 인자 3개'          "$CLASSIFY" --verdict '충족(PASS)' '통과(PASS)' '통과(PASS)'
assert_usage_error '--verdict 알 수 없는 상태'   "$CLASSIFY" --verdict '적합' '통과(PASS)'
# 판정의 입력은 1단계 상태 1개와 2단계 상태 1개로 고정이라 같은 단계 2개는 호출 실수다.
assert_usage_error '--verdict 1단계 상태 2개'    "$CLASSIFY" --verdict '충족(PASS)' '미충족(FAIL)'
assert_usage_error '--verdict 2단계 상태 2개'    "$CLASSIFY" --verdict '통과(PASS)' '주의(WARN)'

# 대응표 밖 접두는 걷어내지 않아 뒤의 값 검증에서 미지 값이 된다.
assert_usage_error '--treatment 알 수 없는 이모지 접두'  "$CLASSIFY" --treatment '🔵 중간(MEDIUM)'
assert_usage_error '--compliance 알 수 없는 이모지 접두' "$CLASSIFY" --compliance '🔵 충족(PASS)'
assert_usage_error '--status 알 수 없는 이모지 접두'     "$CLASSIFY" --status '🔵 높음(HIGH)'
assert_usage_error '--verdict 알 수 없는 이모지 접두'    "$CLASSIFY" --verdict '🔵 충족(PASS)' '통과(PASS)'

# 축 옵션의 존재 여부를 값으로 판정하면 빈 문자열이 "옵션 없음"과 같아져 모드 혼용 검사를
# 통과한다. 축 옵션 2종 × 값 형태(빈 값·일반 값) × 값 모드 4종 × 배치(전치·후치)를 전수로 세운다.
# 값 모드를 뒤에 두면 축 옵션이 위치 인자로 흡수되어 개수 위반·미지 값으로 걸린다.
mix_modes=( '--treatment|높음(HIGH)' '--compliance|충족(PASS)' '--status|높음(HIGH)' '--verdict|충족(PASS)|통과(PASS)' )
for pair in '--impact|기능 저하' '--likelihood|통상 사용'; do
  axis="${pair%%|*}"
  for form in '빈 값' '일반 값'; do
    if [ "$form" = '빈 값' ]; then aval=''; else aval="${pair#*|}"; fi
    for m in "${mix_modes[@]}"; do
      IFS='|' read -r -a call <<< "$m"
      assert_usage_error "${call[0]} 혼용: $axis $form 전치" "$CLASSIFY" "$axis" "$aval" "${call[@]}"
      assert_usage_error "${call[0]} 혼용: $axis $form 후치" "$CLASSIFY" "${call[@]}" "$axis" "$aval"
    done
  done
done

# 값 모드끼리도 함께 쓸 수 없다. --treatment 는 값 1개만 받으므로 뒤에 다른 값 모드가 오면
# 플래그가 둘 다 서고, 흡수형 모드 뒤에 --treatment 가 오면 위치 인자로 흡수되어 미지 값이 된다.
for m in "${mix_modes[@]}"; do
  IFS='|' read -r -a call <<< "$m"
  [ "${call[0]}" = '--treatment' ] && continue
  assert_usage_error "값 모드 혼용: --treatment 뒤 ${call[0]}" "$CLASSIFY" --treatment '높음(HIGH)' "${call[@]}"
  assert_usage_error "값 모드 혼용: ${call[0]} 뒤 --treatment" "$CLASSIFY" "${call[@]}" --treatment '높음(HIGH)'
done

# 축 모드 자체도 빈 값을 축 값으로 받지 않는다.
assert_usage_error '영향 축 빈 값'      "$CLASSIFY" --impact '' --likelihood '통상 사용'
assert_usage_error '발생확률 축 빈 값'  "$CLASSIFY" --impact '기능 저하' --likelihood ''
assert_usage_error '영향 축 빈 값 단독' "$CLASSIFY" --impact ''

# --- next-finding-number ------------------------------------------------------

sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT

cat > "$sandbox/r1.md" <<'EOF'
# Issue #99 감사 리포트

> 감사 회차: 1차 (이전 리포트: 없음)

| # | 발견 | 등급 |
|---|------|------|
| F-1 | 첫 발견 | 높음(HIGH) |
| F-2 | 둘째 발견 | 낮음(LOW) |
| F-3 | 셋째 발견 | 정보(INFO) |
EOF

# 발견 0건 회차 — 번호가 하나도 없다. 앞 회차의 최대값이 유지되어야 한다.
cat > "$sandbox/r2-empty.md" <<'EOF'
# Issue #99 감사 리포트

> 감사 회차: 2차 (이전 리포트: `issue-99-audit-report-1.md`)

발견 사항 없음.
EOF

# 구버전 이력 — 회차마다 번호를 재사용해 기준선 줄로 마지막 사용·예약 번호를 명시한 회차.
cat > "$sandbox/r3-baseline.md" <<'EOF'
# Issue #99 감사 리포트

> 감사 회차: 3차 (이전 리포트: `issue-99-audit-report-2.md`)
> 번호 기준선: F-12 (구버전 회차들이 F-1~F-12 를 재사용해 마지막 사용 번호를 명시)

| # | 발견 | 등급 |
|---|------|------|
| F-13 | 새 발견 | 중간(MEDIUM) |
EOF

# 원장 번호(K-)가 섞여도 발견 번호로 세지 않는다.
cat > "$sandbox/r4-ledger.md" <<'EOF'
# Issue #99 감사 리포트

### 기등재 참조 항목

- 기등재 K-0042 참조 — 위험도 집계 제외
- 기등재 K-99 승격(이슈 #77) 참조
EOF

assert_next() {
  local want="$1" desc="$2"; shift 2
  local got
  got="$("$NEXTNUM" "$@" 2>&1)"
  if [ "$got" = "$want" ]; then ok "$desc → $want"; else ng "$desc 기대 [$want], 실제 [$got]"; fi
}

assert_next 1  '번호 계승: 인자 없음(초회 감사)'
assert_next 4  '번호 계승: F-1~F-3 다음'                    "$sandbox/r1.md"
assert_next 4  '번호 계승: 발견 0건 회차가 끼어도 유지'      "$sandbox/r1.md" "$sandbox/r2-empty.md"
assert_next 1  '번호 계승: 발견 0건 회차 단독'               "$sandbox/r2-empty.md"
assert_next 14 '번호 계승: 기준선 F-12 + 본문 F-13'          "$sandbox/r3-baseline.md"
assert_next 14 '번호 계승: 전 회차 누적(최대값 기준)'         "$sandbox/r1.md" "$sandbox/r2-empty.md" "$sandbox/r3-baseline.md"
assert_next 1  '번호 계승: 원장 K- 번호는 세지 않음'          "$sandbox/r4-ledger.md"
assert_next 4  '번호 계승: 원장 번호가 섞여도 F- 만 집계'     "$sandbox/r1.md" "$sandbox/r4-ledger.md"

# 파일 순서가 결과를 바꾸지 않는다 — 최대값 기준이라 인자 순서와 무관해야 한다.
a="$("$NEXTNUM" "$sandbox/r1.md" "$sandbox/r3-baseline.md")"
b="$("$NEXTNUM" "$sandbox/r3-baseline.md" "$sandbox/r1.md")"
[ "$a" = "$b" ] && ok "번호 계승: 인자 순서 무관 ($a)" || ng "번호 계승: 인자 순서로 결과가 갈림 [$a] vs [$b]"

# 단어 안의 F-<숫자>(앞 글자가 영숫자·_·-)는 발견 번호가 아니다. UTF-8 의 F-8 을 읽으면 번호가 건너뛴다.
cat > "$sandbox/r5-word.md" <<'EOF'
# Issue #99 계획 감사 리포트

- 로케일: `LC_ALL=en_US.UTF-8`, 인코딩 UTF-8
- 식별자 X_F-3, 경로 조각 X-F-3
EOF

# 발견 번호 자리(표 칸·백틱 안·줄 첫머리)는 단어 안 F-<숫자>와 섞여도 그대로 읽는다.
# 발견 번호를 8 미만으로 두어, UTF-8 의 F-8 을 읽으면 기대값과 달라지게 한다.
cat > "$sandbox/r6-mixed.md" <<'EOF'
# Issue #99 감사 리포트

> 실행 환경: UTF-8

| # | 발견 | 등급 |
|---|------|------|
| F-2 | 표 칸의 발견 | 낮음(LOW) |

- 백틱 안 발견: `F-3`
F-1 줄 첫머리의 발견
EOF

assert_next 1 '번호 계승: 단어 안 F-<숫자>만 있는 리포트' "$sandbox/r5-word.md"
assert_next 4 '번호 계승: 표 칸·백틱·줄 첫머리 번호와 단어 안 F-<숫자> 혼재' "$sandbox/r6-mixed.md"

# 줄 첫머리 번호만 있는 리포트 — 다른 자리의 번호가 최대값을 가리지 않게 단독으로 둔다.
cat > "$sandbox/r8-leading.md" <<'EOF'
# Issue #99 감사 리포트

> 실행 환경: UTF-8
F-1 줄 첫머리의 발견
EOF

assert_next 2 '번호 계승: 줄 첫머리 번호 단독' "$sandbox/r8-leading.md"

# 앞 글자 판정의 영숫자는 ASCII 영문자·숫자다. 한글 바로 뒤의 번호는 로케일과 무관하게 읽는다.
# UTF-8 로케일의 [[:alnum:]] 은 한글을 포함하므로, 로케일을 고정하지 않으면 C 와 결과가 갈린다.
cat > "$sandbox/r7-hangul.md" <<'EOF'
# Issue #99 감사 리포트

- 인코딩 UTF-8, 한글에 붙은 번호: 발견F-3
EOF
has_en_us=0
locale -a 2>/dev/null | grep -iE '^en_US\.utf-?8$' > /dev/null && has_en_us=1
for loc in C en_US.UTF-8; do
  if [ "$loc" != C ] && [ "$has_en_us" -ne 1 ]; then
    ok "번호 계승: 한글 바로 뒤 번호 ($loc 없음, 건너뜀)"; continue
  fi
  got="$(LC_ALL="$loc" "$NEXTNUM" "$sandbox/r7-hangul.md" 2>&1)"
  if [ "$got" = 4 ]; then ok "번호 계승: 한글 바로 뒤 번호 ($loc) → 4"
  else ng "번호 계승: 한글 바로 뒤 번호 ($loc) 기대 [4], 실제 [$got]"; fi
done

# 템플릿 자리표시자를 실제 번호로 오인하지 않는다.
assert_next 1 '번호 계승: 템플릿 자리표시자(F-n) 무시' "$HERE/../templates/issue-audit-report-template.md"

# 경로 오타를 초회 감사로 오인하지 않는다 — 조용히 1을 내면 쌓인 번호를 통째로 재사용한다.
assert_usage_error '읽을 수 없는 경로' "$NEXTNUM" "$sandbox/does-not-exist.md"
assert_usage_error '알 수 없는 옵션'   "$NEXTNUM" --all

# --- 리포트 템플릿 구조 계약 스모크 (issue #94 audit F-1·F-2) ------------------
#
# 3단계 명칭 개편(범위 검증 → 경계 검증)과 제외 목록 대조 필드는 issue-0094 spec 의
# 일회성 [D] 명령으로만 검증되었다 — 이후 템플릿 개정이 구조를 깨도 정규 러너가
# 감지하지 못하므로 여기에 편입한다.
# F-2 보강: 존재 검사만으로는 헤더·필드 중복과 옛 비포함(Out) 필드의 공존이
# 통과한다 — 정확한 개수를 판정하고 옛 표기 재유입을 명칭과 함께 거부한다.
# PR #105 리뷰 보강: 감사 모델 줄의 모델 ID 형식(issue #104)은 spec R3 의 일회성 [D]
# 명령으로만 검증되었다 — 확장 형식·ID 예시·확인 불가 표기 (-)와 구 형식 단독 표기 0건을 판정한다.

REPORT_TPL="$HERE/../templates/issue-audit-report-template.md"

# check_report_structure <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 소속은 직전 헤더(`##`·`###` 모두)로 추적한다 — 필드가 다른 섹션 아래로 옮겨가면 위반이다.
check_report_structure() {
  awk '
    /^##/                                            { sec = $0 }
    /^### 경계 검증$/                                { h++ }
    /^- \*\*스펙 요구사항의 제외 목록 침범 여부\*\*:/ { f1++; if (sec != "### 경계 검증") mis++ }
    /^- \*\*스펙에 없는 추가 구현 여부\*\*:/          { f2++; if (sec != "### 경계 검증") mis++ }
    /범위 검증/                                      { old1++ }
    /비포함 ?\(Out\)/                                { old2++ }
    /^## 종합 의견$/                                 { oh++; if (!ohl) ohl = NR }
    /^<판정>$/                                       { vv++; if (!vl)  vl  = NR }
    /^<details>$/                                    { if (!dl) dl = NR }
    /^<summary>종합 의견 펼치기<\/summary>$/          { sm++; if (!sml) sml = NR }
    /^## 요약$/                                      { if (!sul) sul = NR }
    /^- 1단계 적합성: <이모지> <상태> · /             { s1++ }
    /^- 2단계 위험도: <이모지> <상태> · /             { s2++ }
    /^> 감사 모델:/                                  { mc++; ml = NR
      if (/<벤더, 모델명 \(모델 ID\) /)                  mf++
      if (/예: [^,]+, [^(]+ \([^()-][^()]*\)/)            mex++
      if (/확인 불가면 \(-\)/)                            mu++ }
    { t = $0; gsub(/벤더, 모델명 \(모델 ID\)/, "", t); mold += gsub(/벤더, 모델명/, "", t) }
    /^> 감사 effort:/                                { ef++; if (NR != ml + 1) efmis++ }
    /^---$/                                          { if (!hr) hr = NR }
    /^> 감사 (모델|effort):/                          { if (hr) mout++ }
    /^> 감사 대상 브랜치:/                            { bl = NR }
    /^> 감사 대상 커밋:/                              { cc++; if (NR != bl + 1) cmis++; if (hr) mout++; if (/HEAD의 전체 SHA/) cf++; if (/미커밋 포함: /) cu++ }
    END {
      if (h != 1)  print "경계 검증 헤더 " h + 0 "개 (기대 1개)"
      if (f1 != 1) print "제외 목록 침범 여부 필드 " f1 + 0 "개 (기대 1개)"
      if (f2 != 1) print "무단 확장 확인 필드 " f2 + 0 "개 (기대 1개)"
      if (mis)     print "경계 검증 필드가 섹션 밖: " mis "개"
      if (old1)    print "옛 명칭(범위 검증) 잔존"
      if (old2)    print "옛 표기(비포함(Out)) 잔존"
      if (oh != 1) print "종합 의견 헤더 " oh + 0 "개 (기대 1개)"
      if (vv != 1) print "판정 자리표시자 " vv + 0 "개 (기대 1개)"
      if (sm != 1) print "종합 의견 접기 " sm + 0 "개 (기대 1개)"
      if (s1 != 1) print "요약 1단계 줄 " s1 + 0 "개 (기대 1개)"
      if (s2 != 1) print "요약 2단계 줄 " s2 + 0 "개 (기대 1개)"
      if (ef != 1) print "감사 effort 줄 " ef + 0 "개 (기대 1개)"
      if (efmis)   print "감사 effort 줄이 감사 모델 줄 바로 다음이 아님: " efmis "개"
      if (cc != 1) print "감사 대상 커밋 줄 " cc + 0 "개 (기대 1개)"
      if (cmis)    print "감사 대상 커밋 줄이 감사 대상 브랜치 줄 바로 다음이 아님: " cmis "개"
      if (cf != 1) print "감사 대상 커밋 줄의 HEAD 전체 SHA 안내 " cf + 0 "개 (기대 1개)"
      if (cu != 1) print "감사 대상 커밋 줄의 미커밋 포함 표기 " cu + 0 "개 (기대 1개)"
      if (mc != 1) print "감사 모델 줄 " mc + 0 "개 (기대 1개)"
      if (mf != 1) print "감사 모델 줄 확장 형식(벤더, 모델명 (모델 ID)) " mf + 0 "개 (기대 1개)"
      if (mex != 1) print "감사 모델 줄 모델 ID 병기 예시 " mex + 0 "개 (기대 1개)"
      if (mu != 1) print "감사 모델 줄 확인 불가 표기 (-) " mu + 0 "개 (기대 1개)"
      if (mold)    print "구 형식 단독 표기(벤더, 모델명) 잔존: " mold "개"
      if (!hr)     print "머리말 구분선(---) 없음"
      if (mout)    print "감사 모델·effort·대상 커밋 줄이 머리말(첫 --- 앞) 밖: " mout "개"
      if (!(ohl && vl && dl && sml && sul && ohl < vl && vl < dl && dl < sml && sml < sul))
        print "종합 의견 → 판정 → 접기 시작 → 접기 제목 → 요약 순서 아님"
    }
  ' "$1"
}

# assert_report_structure <파일> <기대: pass|fail> <설명>
assert_report_structure() {
  local out
  out="$(check_report_structure "$1")"
  case "$2" in
    pass) if [ -z "$out" ]; then ok "$3 (위반 0건)"; else ng "$3 (기대 0건, 실제 [$out])"; fi ;;
    fail) if [ -n "$out" ]; then ok "$3 (위반 검출)"; else ng "$3 (기대 >0건, 실제 0건)"; fi ;;
  esac
}

# 반례 fixture 는 실제 템플릿의 awk 변형으로 만든다 (구조 드리프트를 그대로 재현).
awk '{gsub(/경계 검증/, "범위 검증"); print}' "$REPORT_TPL" > "$sandbox/t-old-name.md"
awk '!/^- \*\*스펙 요구사항의 제외 목록 침범 여부\*\*:/' "$REPORT_TPL" > "$sandbox/t-no-excl.md"
awk '!/^- \*\*스펙에 없는 추가 구현 여부\*\*:/' "$REPORT_TPL" > "$sandbox/t-no-extra.md"
# F-2 반례(2차 audit 재현·이웃 변형): 옛 비포함(Out) 필드를 새 필드와 공존시킴 / 경계 헤더 중복.
awk '{print} /^- \*\*스펙 요구사항의 제외 목록 침범 여부\*\*:/{print "- **스펙 비포함(Out) 침범 여부**:"}' \
  "$REPORT_TPL" > "$sandbox/t-old-coexist.md"
awk '{print} /^### 경계 검증$/{print ""; print "### 경계 검증"}' "$REPORT_TPL" > "$sandbox/t-dup-header.md"
# PR #95 리뷰 반례: 필드를 경계 검증 밖으로 이동 — 전체 개수만 세면 통과한다.
awk '!/^- \*\*스펙 요구사항의 제외 목록 침범 여부\*\*:/{print}
     END{print ""; print "- **스펙 요구사항의 제외 목록 침범 여부**:"}' \
  "$REPORT_TPL" > "$sandbox/t-field-outside.md"

# 판정 한 줄·종합 의견 접기 반례(issue #98): 판정이 접기 안으로 들어가거나 사라지면
# 리포트를 열었을 때 적합 여부가 첫 줄에서 읽히지 않는다.
awk '!/^<판정>$/' "$REPORT_TPL" > "$sandbox/t-no-verdict.md"
awk '!/^<summary>종합 의견 펼치기<\/summary>$/' "$REPORT_TPL" > "$sandbox/t-no-fold.md"
awk '!/^<판정>$/{print} /^<summary>종합 의견 펼치기<\/summary>$/{print ""; print "<판정>"}' \
  "$REPORT_TPL" > "$sandbox/t-verdict-inside.md"
awk '{print} /^<판정>$/{print "<판정>"}' "$REPORT_TPL" > "$sandbox/t-dup-verdict.md"
awk '{gsub(/<이모지> <상태> · /, ""); print}' "$REPORT_TPL" > "$sandbox/t-old-summary.md"
# PR #103 리뷰 반례(issue #102 감사 effort 줄): spec R8 의 일회성 [D] 명령으로만 검증되어
# 줄 삭제·중복·이동이 정규 러너를 통과했다 — 개수와 `감사 모델` 바로 다음 위치를 판정한다.
awk '!/^> 감사 effort:/' "$REPORT_TPL" > "$sandbox/t-no-effort.md"
awk '{print} /^> 감사 effort:/{print}' "$REPORT_TPL" > "$sandbox/t-dup-effort.md"
awk '/^> 감사 effort:/{held = $0; next} {print} /^> 감사 회차:/{print held}' \
  "$REPORT_TPL" > "$sandbox/t-effort-moved.md"
# PR #103 3차 리뷰 반례: 두 줄을 함께 옮기면 인접 조건은 그대로 맞는다 — 첫 `---` 이후를 거부한다.
awk '/^> 감사 (모델|effort):/{held[++n] = $0; next} {print} /^---$/ && !d {d = 1; print held[1]; print held[2]}' \
  "$REPORT_TPL" > "$sandbox/t-meta-below-hr.md"
awk '/^> 감사 (모델|effort):/{held[++n] = $0; next} {print} END{print held[1]; print held[2]}' \
  "$REPORT_TPL" > "$sandbox/t-meta-at-end.md"
# PR #105 리뷰 반례(issue #104 모델 ID 형식): 구 형식 되돌림 / (모델 ID) 제거 / 예시 ID 제거 / (-) 안내 제거.
awk '/^> 감사 모델:/{print "> 감사 모델: <벤더, 모델명 — 예: OpenAI, GPT-5.5>  "; next} {print}' \
  "$REPORT_TPL" > "$sandbox/t-model-old.md"
awk '/^> 감사 모델:/{sub(/ \(모델 ID\)/, "")} {print}' "$REPORT_TPL" > "$sandbox/t-model-no-id.md"
awk '/^> 감사 모델:/{sub(/ \(gpt-6-astra\)/, "")} {print}' "$REPORT_TPL" > "$sandbox/t-model-no-ex-id.md"
awk '/^> 감사 모델:/{sub(/\. 모델 ID 확인 불가면 \(-\)/, "")} {print}' "$REPORT_TPL" > "$sandbox/t-model-no-unk.md"
# PR #105 2차 리뷰 반례: 정상 줄 앞에 잘못된 감사 모델 줄을 끼우면 형식 판정은 모두 1개라 통과한다 — 줄 수를 판정한다.
awk '/^> 감사 모델:/{print "> 감사 모델: <임의 값>  "} {print}' "$REPORT_TPL" > "$sandbox/t-model-dup.md"

assert_report_structure "$REPORT_TPL"               pass "리포트 구조: 실제 템플릿 통과"
assert_report_structure "$sandbox/t-old-name.md"    fail "리포트 구조: 옛 명칭(범위 검증) 회귀 격추"
assert_report_structure "$sandbox/t-no-excl.md"     fail "리포트 구조: 제외 목록 대조 필드 소실 격추"
assert_report_structure "$sandbox/t-no-extra.md"    fail "리포트 구조: 무단 확장 확인 필드 소실 격추"
assert_report_structure "$sandbox/t-old-coexist.md" fail "리포트 구조: 옛 비포함(Out) 필드 공존(2차 audit F-2 반례) 격추"
assert_report_structure "$sandbox/t-dup-header.md"  fail "리포트 구조: 경계 검증 헤더 중복 격추"
assert_report_structure "$sandbox/t-field-outside.md" fail "리포트 구조: 침범 여부 필드 섹션 밖 이동(PR #95 리뷰 반례) 격추"
assert_report_structure "$sandbox/t-no-verdict.md"     fail "리포트 구조: 판정 자리표시자 삭제 격추"
assert_report_structure "$sandbox/t-no-fold.md"        fail "리포트 구조: 종합 의견 접기 삭제로 판정 배치 붕괴 격추"
assert_report_structure "$sandbox/t-verdict-inside.md" fail "리포트 구조: 판정 행 접기 안 이동 격추"
assert_report_structure "$sandbox/t-dup-verdict.md"    fail "리포트 구조: 판정 자리표시자 중복 격추"
assert_report_structure "$sandbox/t-old-summary.md"    fail "리포트 구조: 요약 줄 옛 형식 격추"
assert_report_structure "$sandbox/t-no-effort.md"      fail "리포트 구조: 감사 effort 줄 삭제(PR #103 리뷰 반례) 격추"
assert_report_structure "$sandbox/t-dup-effort.md"     fail "리포트 구조: 감사 effort 줄 중복 격추"
assert_report_structure "$sandbox/t-effort-moved.md"   fail "리포트 구조: 감사 effort 줄 감사 모델 뒤 이탈 격추"
assert_report_structure "$sandbox/t-meta-below-hr.md"  fail "리포트 구조: 감사 모델·effort 두 줄 첫 --- 아래 이동(PR #103 3차 리뷰 반례) 격추"
assert_report_structure "$sandbox/t-meta-at-end.md"    fail "리포트 구조: 감사 모델·effort 두 줄 파일 끝 이동(PR #103 3차 리뷰 반례) 격추"
assert_report_structure "$sandbox/t-model-old.md"      fail "리포트 구조: 감사 모델 줄 구 형식 되돌림(PR #105 리뷰 반례) 격추"
assert_report_structure "$sandbox/t-model-no-id.md"    fail "리포트 구조: 감사 모델 줄 (모델 ID) 제거 격추"
assert_report_structure "$sandbox/t-model-no-ex-id.md" fail "리포트 구조: 감사 모델 줄 예시 모델 ID 제거 격추"
assert_report_structure "$sandbox/t-model-no-unk.md"   fail "리포트 구조: 감사 모델 줄 확인 불가 표기 (-) 제거 격추"
assert_report_structure "$sandbox/t-model-dup.md"      fail "리포트 구조: 잘못된 감사 모델 줄 중복(PR #105 2차 리뷰 반례) 격추"
# 감사 대상 커밋 줄(issue #145 최종 감사 1차 F-4) — 루프 기록의 검증 커밋 칸이 이 값을 옮긴다.
awk '!/^> 감사 대상 커밋:/' "$REPORT_TPL" > "$sandbox/t-no-sha.md"
awk '/^> 감사 대상 커밋:/{held = $0; next} {print} END{print held}' "$REPORT_TPL" > "$sandbox/t-sha-end.md"
awk '/^> 감사 대상 커밋:/{sub(/HEAD의 전체 SHA/, "커밋")} {print}' "$REPORT_TPL" > "$sandbox/t-sha-short.md"
awk '/^> 감사 대상 커밋:/{sub(/미커밋 포함: /, "")} {print}' "$REPORT_TPL" > "$sandbox/t-sha-no-dirty.md"
assert_report_structure "$sandbox/t-no-sha.md"       fail "리포트 구조: 감사 대상 커밋 줄 삭제 격추"
assert_report_structure "$sandbox/t-sha-end.md"      fail "리포트 구조: 감사 대상 커밋 줄 파일 끝 이동 격추"
assert_report_structure "$sandbox/t-sha-short.md"    fail "리포트 구조: 감사 대상 커밋 줄의 전체 SHA 안내 제거 격추"
assert_report_structure "$sandbox/t-sha-no-dirty.md" fail "리포트 구조: 감사 대상 커밋 줄의 미커밋 포함 표기 제거 격추"

# --- 문서 변형 도우미 ------------------------------------------------------------

# 변형 도우미. 값은 환경 변수로 넘긴다 — macOS awk 는 -v 값의 줄바꿈을 받지 않고 백슬래시를 해석한다.
# 문자열을 == 로 견주는 awk 는 LC_ALL=C 로 부른다 — macOS awk 의 == 는 en_US.UTF-8 에서 서로 다른 한글 문자열을 같다고 본다.
# changed 는 변형이 비었거나 원본과 같으면 실패로 남긴다. 원본과 같은 사본은 통과를 기대하는 케이스에서 아무것도 검사하지 않는다.
changed() { if [ ! -s "$2" ] || cmp -s "$1" "$2"; then ng "변형 실패: $3"; fi; }
# swap <입력> <출력> <찾을 문자열> <바꿀 문자열> — 처음 나온 자리 하나만 정규식 해석 없이 바꾼다.
swap() {
  A="$3" B="$4" awk 'BEGIN { a = ENVIRON["A"]; b = ENVIRON["B"] } !d && (i = index($0, a)) { $0 = substr($0, 1, i - 1) b substr($0, i + length(a)); d = 1 } { print }' "$1" > "$2"
  changed "$1" "$2" "$3"
}
# add <입력> <출력> <기준 행> <더할 행> — 행 전체가 같은 첫 기준 행 뒤에 한 행을 더한다.
add() {
  A="$3" B="$4" LC_ALL=C awk 'BEGIN { a = ENVIRON["A"]; b = ENVIRON["B"] } { print } !d && $0 == a { print b; d = 1 }' "$1" > "$2"
  changed "$1" "$2" "$3"
}
# drop <입력> <출력> <지울 행> — 행 전체가 같은 행을 지운다.
drop() {
  A="$3" LC_ALL=C awk 'BEGIN { a = ENVIRON["A"] } $0 != a' "$1" > "$2"
  changed "$1" "$2" "$3"
}

# --- 새 구조 감사 조항 (issue #145) -------------------------------------------------
# 감사 절차와 리포트 템플릿은 감사인이 따르는 문서라 조항 문장이 곧 계약이다. 판정이 갈리는 조항마다 자리와 문구를 적고,
# 실제 파일에는 모두 있는지, 문구 하나를 지운 사본에서는 바로 그 위반이 나오는지 본다.
# 자리는 번호 행·제목으로 자른다. 같은 문구가 다른 자리에 있어도 그 자리의 조항을 대신하지 못한다.
# 기준의 충분성은 판정하지 않는다 (이슈 spec 의 [QD] 몫).

# drop_literal <파일> <문자열> → 문자열을 정규식 해석 없이 지운 사본을 표준 출력으로
drop_literal() {
  S="$2" awk 'BEGIN { s = ENVIRON["S"] } { while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)); print }' "$1"
}

# assert_clause <검사 함수> <파일> <기대: pass|fail> <설명>
assert_clause() {
  local out
  out="$("$1" "$2")"
  case "$3" in
    pass) if [ -z "$out" ]; then ok "$4 (위반 0건)"; else ng "$4 (기대 0건, 실제 [$out])"; fi ;;
    fail) if [ -n "$out" ]; then ok "$4 (위반 검출)"; else ng "$4 (기대 >0건, 실제 0건)"; fi ;;
  esac
}

# 자리@문구. 자리 이름은 audit_parts 가 매긴다.
AUDIT_CLAUSES='관련 skill@최종 감사는 `issue-work` 진행 루프의 **구현 검증** 단계에서
관련 skill@계획 감사(`--plan`)는 **계획 검증** 단계에서 호출합니다
0단계 7항@1단계 DoD 대조에서 실행하는 plan `테스트 계획`의 `[D]` 줄은
입력@지정한 브랜치는 현재 체크아웃한 브랜치여야 한다
0단계 구현 브랜치@`git branch --show-current`
0단계 구현 브랜치@다르면 감사를 시작하지 않고
0단계 구현 브랜치@그 브랜치를 체크아웃한 작업 트리에서 다시 실행하도록 사용자에게 알린다
0단계 구현 브랜치@`--plan`은 구현 브랜치를 입력으로 받지 않아 이 확인을 하지 않는다
0단계 8항@감사를 시작할 때 `git rev-parse HEAD`
0단계 8항@(최종 감사는 구현과 spec·plan, 계획 감사는 spec·plan)
0단계 8항@리포트 머리말 `감사 대상 커밋` 줄에 적는다
0단계 8항@`미커밋 포함: <파일 경로>`
0단계 8항@다시 구하지 않는다
DoD 대조@spec 완료의 정의의 AC마다 충족 여부를 판정한다
DoD 대조@AC마다 가리키는 테스트와 `[D]` 명령을 구현 뒤 트리에서 실제로 실행해 그 결과를 판정 근거로 삼는다
DoD 대조@summary에 통과로 기록되어 있어도 미충족(FAIL) 근거로 쓰고
DoD 대조@`확인` 칸이나 체크박스, summary 기록만 보고 충족으로 판정하지 않는다
DoD 대조@실행하지 못한 `[D]` 줄이 있으면 판정 불가(N/A)로 두고 사유를 적는다
DoD 대조@`[QD]` 줄은 감사인이 채점한다
DoD 대조@`[ND]` 줄은 판정하지 않는다
DoD 대조@`[ND]` 줄만 있는 AC는 판정 불가(N/A)로 둔다
DoD 대조@그 AC의 줄을 모두 합쳐도 AC 문장의 일부만 보면 부분 충족(PARTIAL)이다
DoD 대조@`완료의 정의 항목` 칸에는 spec AC 행의 문장(`AC<n>: ` 뒤부터 행 끝 `(R<n>)` 앞까지)을 고치지 않고 옮긴다
DoD 대조@문장 안의 `|`는 `\|`로 적는다
DoD 대조@감사 뒤에 문장이 바뀐 AC의 판정을 옮기지 않는다
결정 사항 대조@spec `결정 사항`의 결정(D<n>)마다 구현이 그 결정대로인지 판정한다
결정 사항 대조@`결정 사항`이 없는 spec은 DoD 대조만 둔다
판정 기준@요구사항·AC·`결정 사항`의 결정에 결속될 때만으로 한정한다
관점 5@기능(실행 동작·검사 대상 구조)을 바꾸는 구현 Task마다 plan Task의 `테스트 먼저` 단계와 `테스트 계획`을 기준으로 본다
관점 5@테스트 커밋이 구현 커밋보다 앞에 있는지
관점 5@summary Task 블록의 `테스트` 기록이 있는지
관점 5@테스트 커밋으로 돌아가 실패를 다시 실행하지 않는다
관점 5@변경을 되돌리면 실패하는 케이스가 있다는 뜻이다
관점 5@`쓰지 않음(<이유>)`으로 적은 Task는
관점 5@카테고리 `테스트`로 기록한다
계획 시점@issue-work 진행 루프의 계획 검증 단계
계획 입력@`이슈 본문 갱신` 줄
계획 1단계@요구사항 대조 표의 행은 이슈 본문의 포함·제외 항목과 `검토 필요` 항목이다
계획 1단계@`검토 필요` 항목은 하나에 한 행을 두고 판정 불가(N/A)로 적는다
계획 1단계@`없음`이면 행을 두지 않는다
계획 1단계@이슈 본문의 제외 항목이 spec 제외 목록에 있다
계획 1단계@이슈 본문의 제외 항목을 승인 근거 없이 spec 포함 R로 옮겼다
계획 1단계@`(이슈 본문 근거 없음: <출처>)`
계획 대조 기준@3·4·7·8항은 그대로 수행하고
계획 1단계@DoD 대조 표의 행은 spec 완료의 정의의 AC 행이고, 판정은 행 끝의 `(R<n>)`을 기준으로 한다
계획 1단계@`AC 없는 R`은 AC 칸에 `-`를 적은 행으로 더해 미충족(FAIL)으로 둔다
계획 1단계@결정 사항 대조 표는 두지 않는다
계획 관점 1@AC 행의 `(R<n>)`
계획 관점 1@plan `테스트 계획`의 AC 줄
계획 관점 1@`--trace` 9종, `--ac` 5종
계획 관점 1@summary `이슈 본문 갱신` 줄의 값으로 판정한다. 값은 아래 셋이 전부다
계획 관점 1@**비어 있음**(6단계 전): 보강 대기로 리포트에 AC 번호를 적고 위반으로 세지 않는다
계획 관점 1@**`거절 · <AC 번호>`**: 그 번호의 `이슈 본문에 없는 AC`와 그 이슈의 `대조 불가`를 위반으로 세지 않는다. 그 밖의 번호는 위반이다
계획 관점 1@**`갱신 · <AC 번호>`나 `대상 아님`**: 위반이다
계획 관점 1@보강 대기로 보는 AC는 이슈 본문의 AC가 대응하지 않는 R에 붙은 AC다
계획 관점 2@단위 테스트를 먼저 골랐는지
계획 관점 2@`단위로 못 보는 이유` 칸
계획 관점 2@못 보는 항목의 `이유` 칸
계획 관점 2@구현 전이라 테스트를 실행하지 않는다
계획 관점 2@그 AC의 줄을 모두 합쳐도 AC의 일부만 보면 관점 3의 완화로 적고
계획 관점 3@`결정 사항`의 결정이나 `테스트 계획`의 줄이 AC의 오류 상황을 빼거나 성공 조건을 약하게 했다
계획 관점 3@`결정 사항`의 결정이나 `테스트 계획`의 줄이 AC에 없는 결과를 더했다
계획 관점 3@본문의 AC가 이미 대응하는 R에 spec이 더한 AC도 확장이다
계획 관점 4@spec `결정 사항`이나 plan `설계 결정`에 남았어야 할 결정이 빠진 자리
관점 5@spec `결정 사항`에 판정 수단 결정이 있으면 그 결정을 기준으로 본다
관점 5@`기존 판정`으로 정한 AC의 Task는 테스트 커밋을 요구하지 않고
관점 5@변경 전 실패를 본 명령과 결과가 있는지 본다
관점 5@결정보다 테스트가 적다는 것을 발견으로 적지 않는다
관점 5@판정 수단 결정은 spec `결정 사항`의 `판정 수단(사용자 결정)` 행이다
관점 5@그 행에 없는 AC는 지금 기준대로 본다
관점 5@같은 Task의 `새 테스트` AC에는 지금처럼 테스트 커밋을 요구한다
관점 5@테스트 케이스가 아닌 명령인 `기존 판정`은 `변경을 덮는지`에서 테스트 파일을 요구하지 않고 그 명령이 변경 전에 실패한 기록으로 판정한다
계획 관점 2@spec `결정 사항`에 판정 수단 결정이 있으면 그 결정을 기준으로 본다
계획 관점 2@결정대로 적은 줄을 두고 테스트가 적다는 것을 발견으로 적지 않고
계획 관점 2@`기존 판정`으로 정한 AC의 줄은 `층` 항목(단위 먼저, `단위로 못 보는 이유` 칸, 테스트 층 표 대조)을 보지 않는다
계획 관점 2@줄이 결정과 다르면 발견으로 적는다
계획 관점 2@판정 수단 결정은 spec `결정 사항`의 `판정 수단(사용자 결정)` 행이다
계획 관점 2@그 행에 없는 AC는 지금 기준대로 본다
계획 관점 5@판정 수단 결정이나 AC가 요구하지 않는 `테스트 계획` 줄
계획 관점 5@이슈 본문의 포함 항목에 대응하지 않는 AC
계획 관점 5@관점 3이 확장으로 적은 결함은 다시 세지 않는다'

# 옛 구조의 문구. SKILL.md 어디에도 남지 않아야 한다.
AUDIT_OLD='가짜 `[D]`
(회귀 방지 항목)
### R<n>
출처 표기
Task N(교차모델 검증)
요구사항·DoD
요구사항 대조·DoD 대조
(AC 없음:
spec 전제'

# audit_parts <파일> → `<자리>\t<행>` 을 낸다. 자리에 들지 않는 행은 내지 않는다.
audit_parts() {
  awk '
    function put(p) { print p "\t" $0 }
    /^## /      { h2 = $0; h3 = ""; h4 = ""; it = "" }
    /^### /     { h3 = $0; h4 = ""; it = "" }
    /^#### /    { h4 = $0; it = "" }
    /^\*\*[0-9]단계 / { pl = $0; it = "" }
    /^\*\*공통 규칙\*\*/ { pl = ""; it = "" }
    /^[0-9]+\. / { it = $0 }
    /^- \*\*/ && h3 ~ /^### `--plan`/ { it = $0 }
    h2 ~ /^## 관련 skill/ { put("관련 skill") }
    h2 ~ /^## 입력/ && /^\| 구현 브랜치 \|/ { put("입력") }
    h3 ~ /^### 0단계/ && it ~ /^1\. /                                { put("0단계 1항") }
    h3 ~ /^### 0단계/ && it == "" && /^\*\*구현 브랜치 확인\*\*: / { put("0단계 구현 브랜치") }
    h3 ~ /^### 0단계/ && it ~ /^7\. /                                { put("0단계 7항") }
    h3 ~ /^### 0단계/ && it ~ /^8\. /                                { put("0단계 8항") }
    h3 ~ /^### 1단계/ && h4 ~ /^#### 검증 항목/ && it ~ /^1\. \*\*완료의 정의\(DoD\) 대조\*\*/ { put("DoD 대조") }
    h3 ~ /^### 1단계/ && h4 ~ /^#### 검증 항목/ && it ~ /^2\. \*\*결정 사항 대조\*\*/ { put("결정 사항 대조") }
    h3 ~ /^### 1단계/ && h4 ~ /^#### 판정 기준/                      { put("판정 기준") }
    h3 ~ /^### 2단계/ && h4 ~ /^#### 검증 관점/ && it ~ /^5\. \*\*누락된 검증\*\*/ { put("관점 5") }
    h3 ~ /^### `--plan`/ && it ~ /^- \*\*시점\*\*/                   { put("계획 시점") }
    h3 ~ /^### `--plan`/ && it ~ /^- \*\*입력\*\*/                   { put("계획 입력") }
    h3 ~ /^### `--plan`/ && it ~ /^- \*\*대조 기준\*\*/              { put("계획 대조 기준") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*1단계 /                       { put("계획 1단계") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*2단계 / && it ~ /^1\. \*\*추적성\*\*/      { put("계획 관점 1") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*2단계 / && it ~ /^2\. \*\*테스트 계획\*\*/ { put("계획 관점 2") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*2단계 / && it ~ /^3\. \*\*범위\*\*/        { put("계획 관점 3") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*2단계 / && it ~ /^4\. \*\*모호성\*\*/      { put("계획 관점 4") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*2단계 / && it ~ /^5\. \*\*과잉 설계\*\*/   { put("계획 관점 5") }
  ' "$1"
}

# check_audit_clause <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_audit_clause() {
  local parts p w
  parts="$(audit_parts "$1")"
  while IFS='@' read -r p w; do
    printf '%s\n' "$parts" | P="$p" W="$w" LC_ALL=C awk -F'\t' 'BEGIN { p = ENVIRON["P"]; w = ENVIRON["W"] } $1 == p && index($0, w) { f = 1 } END { exit !f }' \
      || echo "${p}에 [${w}] 없음"
  done <<EOF
$AUDIT_CLAUSES
EOF
  while IFS= read -r w; do
    if grep -qF -- "$w" "$1"; then echo "옛 문구 [${w}] 남음"; fi
  done <<EOF
$AUDIT_OLD
EOF
  for w in '**구현 브랜치 확인**: ' '1. **완료의 정의(DoD) 대조**' '2. **결정 사항 대조**' '5. **누락된 검증**' '1. **추적성**' '2. **테스트 계획**' '3. **범위**' '4. **모호성**' '5. **과잉 설계**'; do
    p="$(W="$w" awk 'BEGIN { w = ENVIRON["W"] } index($0, w) == 1 { n++ } END { print n + 0 }' "$1")"
    [ "$p" -eq 1 ] || echo "[${w}] 행 ${p}개 (기대 1개)"
  done
}

assert_clause check_audit_clause "$SKILL" pass '새 구조 감사 조항: 실제 SKILL.md 통과'

# 문구에 `통과`가 든 조항이 있어 케이스 이름에는 문구 대신 번호를 쓴다 (라벨마다 `통과`·`격추` 중 한 낱말만 쓰는 관례).
i=0
while IFS='@' read -r p w; do
  i=$((i + 1))
  drop_literal "$SKILL" "$w" > "$sandbox/au.md"
  out="$(check_audit_clause "$sandbox/au.md")"
  if grep -qF -- "$w" "$SKILL" && grep -qxF -- "${p}에 [${w}] 없음" <<< "$out"; then
    ok "새 구조 감사 조항: ${p} 문구(${i}번) 삭제 격추"
  else
    ng "새 구조 감사 조항: ${p} 문구(${i}번) 삭제 격추 — [${w}]"
  fi
done <<EOF
$AUDIT_CLAUSES
EOF
while IFS= read -r w; do
  { cat "$SKILL"; printf '%s\n' "$w"; } > "$sandbox/au.md"
  out="$(check_audit_clause "$sandbox/au.md")"
  if ! grep -qF -- "$w" "$SKILL" && grep -qxF -- "옛 문구 [${w}] 남음" <<< "$out"; then
    ok "새 구조 감사 조항: 옛 문구 [${w}] 추가 격추"
  else
    ng "새 구조 감사 조항: 옛 문구 [${w}] 추가 격추"
  fi
done <<EOF
$AUDIT_OLD
EOF
# 자리를 옮긴 사본 — 문구는 남아 있어도 그 자리의 조항이 아니다.
awk '/^\*\*구현 브랜치 확인\*\*: / { held = $0; next } /^### 1단계/ && held { print held; print ""; held = "" } { print }' "$SKILL" > "$sandbox/au.md"
changed "$SKILL" "$sandbox/au.md" '구현 브랜치 확인 이동'
assert_clause check_audit_clause "$sandbox/au.md" fail '새 구조 감사 조항: 구현 브랜치 확인을 0단계 수집 항목 뒤로 이동 격추'
awk '/^2\. \*\*결정 사항 대조\*\*/ { held = $0; next } { print } /^#### 검증 관점$/ && held { print held; held = "" }' "$SKILL" > "$sandbox/au.md"
changed "$SKILL" "$sandbox/au.md" '결정 사항 대조 이동'
assert_clause check_audit_clause "$sandbox/au.md" fail '새 구조 감사 조항: 결정 사항 대조의 2단계 이동 격추'
awk '/^2\. \*\*테스트 계획\*\*/ { m = 1 } m && /^3\. \*\*범위\*\*/ { m = 0 } m { held = held $0 "\n"; next } /^4\. \*\*모호성\*\*/ { printf "%s", held } { print }' "$SKILL" > "$sandbox/au.md"
changed "$SKILL" "$sandbox/au.md" '관점 2 이동'
drop_literal "$sandbox/au.md" '2. **테스트 계획** `[QD]`:' > "$sandbox/au2.md"
assert_clause check_audit_clause "$sandbox/au2.md" fail '새 구조 감사 조항: 계획 관점 2의 관점 3 이동 격추'
awk '{ print } /^2\. \*\*결정 사항 대조\*\*/ { print }' "$SKILL" > "$sandbox/au.md"
assert_clause check_audit_clause "$sandbox/au.md" fail '새 구조 감사 조항: 결정 사항 대조 행 중복 격추'

# 리포트 템플릿 1단계. 표는 섹션 제목 바로 아래에 있어야 하고, 주석은 감사 종류별 표 구성을 목록으로 적는다.
# check_audit_report <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_audit_report() {
  LC_ALL=C awk '
    /^## /  { s = ($0 ~ /^## 1단계: 적합성 검증/) }
    !s { next }
    /^<!--/ { c = 1 }
    c { com = com "\n" $0 }
    c && /-->$/ { c = 0; next }
    c { next }
    /^### / { h = $0; n[h]++; if (h == "### 완료의 정의(DoD) 대조") a = NR; if (h == "### 결정 사항 대조") b = NR; if (h == "### 경계 검증") e = NR }
    /^\| / && $0 == "| AC | 완료의 정의 항목 | 판정 | 근거 |" { if (h == "### 완료의 정의(DoD) 대조") t1++; else mis++ }
    /^\| / && $0 == "| D | 결정 | 판정 | 근거 |"              { if (h == "### 결정 사항 대조") t2++; else mis++ }
    /^\| AC1 \|/ && h == "### 완료의 정의(DoD) 대조" { r1++ }
    /^\| D1 \|/ && h == "### 결정 사항 대조"         { r2++ }
    END {
      if (n["### 완료의 정의(DoD) 대조"] != 1) print "완료의 정의(DoD) 대조 섹션 " n["### 완료의 정의(DoD) 대조"] + 0 "개 (기대 1개)"
      if (n["### 결정 사항 대조"] != 1)        print "결정 사항 대조 섹션 " n["### 결정 사항 대조"] + 0 "개 (기대 1개)"
      if (n["### 요구사항 대조"])              print "요구사항 대조 섹션이 주석 밖에 있음"
      if (!(a && b && e && a < b && b < e))    print "DoD 대조, 결정 사항 대조, 경계 검증 순서 아님"
      if (t1 != 1) print "DoD 대조 표 머리 " t1 + 0 "개 (기대 1개)"
      if (t2 != 1) print "결정 사항 대조 표 머리 " t2 + 0 "개 (기대 1개)"
      if (mis)     print "표 머리가 다른 섹션에 있음"
      if (r1 != 1) print "DoD 대조 표의 AC 번호 예시 행 " r1 + 0 "개 (기대 1개)"
      if (r2 != 1) print "결정 사항 대조 표의 D 번호 예시 행 " r2 + 0 "개 (기대 1개)"
      m = split("- 최종 감사: `### 완료의 정의(DoD) 대조`와 `### 결정 사항 대조`를 둔다@`결정 사항`이 없는 spec은 `### 결정 사항 대조`를 두지 않는다@- 계획 감사(`--plan`): `### 요구사항 대조`를 `### 완료의 정의(DoD) 대조` 앞에 더하고 `### 결정 사항 대조`를 두지 않는다@머리는 `| # | 이슈 본문 요구 항목 | 판정 | spec 근거 |`다@행은 이슈 본문의 포함·제외 항목과 `검토 필요` 항목이고@`검토 필요` 항목은 판정 불가(N/A)로 적는다@섹션 제목 `### 완료의 정의(DoD) 대조`는 git-pr이 이름으로 찾으므로 바꾸지 않는다@`완료의 정의 항목` 칸에는 spec AC 행의 문장을 고치지 않고 옮긴다", w, "@")
      for (k = 1; k <= m; k++) if (!index(com, w[k])) print "1단계 주석에 [" w[k] "] 없음"
    }
  ' "$1"
}
assert_clause check_audit_report "$REPORT_TPL" pass '새 구조 감사 조항: 실제 리포트 템플릿 통과'
for w in '| AC | 완료의 정의 항목 | 판정 | 근거 |' '| D | 결정 | 판정 | 근거 |' '### 결정 사항 대조' '### 완료의 정의(DoD) 대조' \
  '`결정 사항`이 없는 spec은 `### 결정 사항 대조`를 두지 않는다' '`### 요구사항 대조`를 `### 완료의 정의(DoD) 대조` 앞에 더하고' \
  '머리는 `| # | 이슈 본문 요구 항목 | 판정 | spec 근거 |`다' '행은 이슈 본문의 포함·제외 항목과 `검토 필요` 항목이고' '`검토 필요` 항목은 판정 불가(N/A)로 적는다' '- 최종 감사: ' '- 계획 감사(`--plan`): ' 'git-pr이 이름으로 찾으므로 바꾸지 않는다' \
  '`완료의 정의 항목` 칸에는 spec AC 행의 문장을 고치지 않고 옮긴다'; do
  drop_literal "$REPORT_TPL" "$w" > "$sandbox/ar.md"
  changed "$REPORT_TPL" "$sandbox/ar.md" "$w"
  assert_clause check_audit_report "$sandbox/ar.md" fail "새 구조 감사 조항: 리포트 템플릿의 [${w}] 삭제 격추"
done
awk '/^### 완료의 정의\(DoD\) 대조$/ { print "### 요구사항 대조"; print ""; print "| # | 요구사항 | 판정 | 근거 |"; print "" } { print }' "$REPORT_TPL" > "$sandbox/ar.md"
assert_clause check_audit_report "$sandbox/ar.md" fail '새 구조 감사 조항: 리포트 템플릿에 옛 요구사항 대조 표 추가 격추'
swap "$REPORT_TPL" "$sandbox/ar.md" '| AC | 완료의 정의 항목 | 판정 | 근거 |' '| # | DoD 항목 | 판정 | 근거 |'
assert_clause check_audit_report "$sandbox/ar.md" fail '새 구조 감사 조항: 리포트 템플릿의 DoD 대조 옛 표 머리 격추'
awk '/^### 결정 사항 대조$/ { m = 1 } m && /^<!--/ { m = 0 } m { held = held $0 "\n"; next } /^### 경계 검증$/ { print; print ""; printf "%s", held; next } { print }' "$REPORT_TPL" > "$sandbox/ar.md"
changed "$REPORT_TPL" "$sandbox/ar.md" '결정 사항 대조 섹션 이동'
assert_clause check_audit_report "$sandbox/ar.md" fail '새 구조 감사 조항: 리포트 템플릿의 결정 사항 대조를 경계 검증 뒤로 이동 격추'

# --- 코드 레벨 검증 (issue #145, R27) ------------------------------------------------
# 최종 감사 2단계의 변경 줄 읽기·확인 관점과 발견 기록 규칙의 인용 위치 재확인·실패 시나리오를 본다.
# 자리는 h3·h4 제목과 발견 기록 규칙의 항목 머리로 자르고, 확인 관점 목록은 git-review 의 목록과 같아야 한다.

CODE_CLAUSES='변경 줄 읽기@0단계 5항의 변경 파일마다 diff의 추가·수정 줄과 삭제 줄을 빠짐없이 읽는다
변경 줄 읽기@일부만 골라 읽는 것으로 대신하지 않는다
변경 줄 읽기@지워진 동작
변경 줄 읽기@`감사 대상 커밋`의 파일을 읽는다
변경 줄 읽기@잠금 파일, 생성 파일, 바이너리, 읽기 실패
변경 줄 읽기@합은 변경 파일 수와 같다
변경 줄 읽기@요약의 `코드 레벨 검증` 줄에 적는다
변경 줄 읽기@`--plan`에는 적용하지 않는다
카테고리@발견 0건도 변경 줄 읽기를 마친 뒤에만 적는다
카테고리@**확인 관점**
카테고리@doc 카테고리 세트에는 적용하지 않는다
인용 위치 재확인@기등재 대조 전에 인용한 코드 위치를 다시 읽어 지적이 성립하는지 확인한다
인용 위치 재확인@성립하지 않으면 기록하지 않는다
인용 위치 재확인@제목 끝에 `(확인 필요)`
인용 위치 재확인@삭제 줄
실패 시나리오@버그·보안·성능 발견은
실패 시나리오@어떤 입력·상태에서 어떤 잘못된 결과가 나오는지
실패 시나리오@인용 위치 재확인으로 돌아가'

# code_parts <파일> → `<자리>\t<행>`. 최종 감사 2단계 안의 자리만 낸다.
code_parts() {
  awk '
    function put(p) { print p "\t" $0 }
    /^## /   { h3 = ""; h4 = ""; it = "" }
    /^### /  { h3 = $0; h4 = ""; it = "" }
    /^#### / { h4 = $0; it = "" }
    /^- \*\*/ { it = $0 }
    h3 !~ /^### 2단계: 비판적 검증/ { next }
    h4 == "#### 변경 줄 읽기" { put("변경 줄 읽기") }
    h4 == "#### 카테고리"     { put("카테고리") }
    h4 == "#### 발견 기록 규칙" && it ~ /^- \*\*인용 위치 재확인/ { put("인용 위치 재확인") }
    h4 == "#### 발견 기록 규칙" && it ~ /^- \*\*실패 시나리오/    { put("실패 시나리오") }
  ' "$1"
}

# check_code_level <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_code_level() {
  local parts p w
  parts="$(code_parts "$1")"
  while IFS='@' read -r p w; do
    printf '%s\n' "$parts" | P="$p" W="$w" LC_ALL=C awk -F'\t' 'BEGIN { p = ENVIRON["P"]; w = ENVIRON["W"] } $1 == p && index($0, w) { f = 1 } END { exit !f }' \
      || echo "${p}에 [${w}] 없음"
  done <<EOF
$CODE_CLAUSES
EOF
  w="$(awk '/^#### / { o = o $0 "|" } END { print o }' "$1")"
  case "$w" in *'#### 검증 관점|#### 변경 줄 읽기|#### 카테고리|'*) ;; *) echo '변경 줄 읽기의 자리가 검증 관점과 카테고리 사이가 아님' ;; esac
}

# view_list <파일> → 확인 관점 목록 (`- **버그**:` 부터 빈 줄 앞까지)
view_list() { awk '/^- \*\*버그\*\*:$/ { f = 1 } f && /^$/ { exit } f' "$1"; }

# check_code_report <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_code_report() {
  LC_ALL=C awk '
    /^## / { s = $0 } /^#### / { d = ($0 ~ /^#### F-<번호>: /) } /^### / { d = 0 }
    s == "## 요약" && /^- 코드 레벨 검증: 읽은 파일 N개 \/ 읽지 않은 파일 N개/ { a++ }
    s == "## 요약" && /^  - 읽지 않은 파일: <경로> \(<사유: 잠금 파일 \/ 생성 파일 \/ 바이너리 \/ 읽기 실패>\)/ { b++ }
    d && /^- \*\*실패 시나리오\*\*:/ { c++ }
    END {
      if (a != 1) print "요약의 코드 레벨 검증 줄 " a + 0 "개 (기대 1개)"
      if (b != 1) print "요약의 읽지 않은 파일 줄 " b + 0 "개 (기대 1개)"
      if (c != 1) print "상세 분석의 실패 시나리오 줄 " c + 0 "개 (기대 1개)"
    }
  ' "$1"
}

assert_clause check_code_level "$SKILL" pass '코드 레벨 검증: 실제 SKILL.md 통과'
i=0
while IFS='@' read -r p w; do
  i=$((i + 1))
  drop_literal "$SKILL" "$w" > "$sandbox/cl.md"
  out="$(check_code_level "$sandbox/cl.md")"
  if grep -qF -- "$w" "$SKILL" && grep -qxF -- "${p}에 [${w}] 없음" <<< "$out"; then
    ok "코드 레벨 검증: ${p} 문구(${i}번) 삭제 격추"
  else
    ng "코드 레벨 검증: ${p} 문구(${i}번) 삭제 격추 — [${w}]"
  fi
done <<EOF
$CODE_CLAUSES
EOF
awk '/^#### 변경 줄 읽기$/ { m = 1 } m && /^#### 카테고리$/ { m = 0 } m { held = held $0 "\n"; next } /^### 3단계/ { printf "%s", held } { print }' "$SKILL" > "$sandbox/cl.md"
assert_clause check_code_level "$sandbox/cl.md" fail '코드 레벨 검증: 변경 줄 읽기의 발견 기록 규칙 뒤 이동 격추'
REVIEW_SKILL="$(dirname "$SKILL")/../git-review/SKILL.md"
if [ "$(view_list "$SKILL" | wc -l)" -ge 10 ] && [ "$(view_list "$SKILL")" = "$(view_list "$REVIEW_SKILL")" ]; then
  ok '코드 레벨 검증: 확인 관점 목록이 git-review와 같음 통과'
else
  ng '코드 레벨 검증: 확인 관점 목록이 git-review와 같음 통과'
fi
awk '!/^  - 조건 분기의 빠진 경우/' "$SKILL" > "$sandbox/cl.md"
if [ "$(view_list "$sandbox/cl.md")" != "$(view_list "$REVIEW_SKILL")" ]; then ok '코드 레벨 검증: 확인 관점 한 줄이 빠진 목록 격추'; else ng '코드 레벨 검증: 확인 관점 한 줄이 빠진 목록 격추'; fi
assert_clause check_code_report "$REPORT_TPL" pass '코드 레벨 검증: 실제 리포트 템플릿 통과'
for w in '- 코드 레벨 검증: ' '  - 읽지 않은 파일: ' '- **실패 시나리오**:'; do
  drop_literal "$REPORT_TPL" "$w" > "$sandbox/cr.md"
  changed "$REPORT_TPL" "$sandbox/cr.md" "$w"
  assert_clause check_code_report "$sandbox/cr.md" fail "코드 레벨 검증: 리포트 템플릿의 [${w}] 삭제 격추"
done

# --- SKILL.md 테스트 원칙 조항 (issue #122) ----------------------------------------
# `testing-principles` 파일 쌍을 조건부로 참조하는 조항도 감사인 절차라 문장이 곧 계약이다 (Task별 테스트 배치).
# `## 참조 문서`의 두 파일 항목, 0단계 7항, DoD 대조의 local 파일 참조와 전제 조건 N/A 구절, 관점 2의 local 층 표 참조,
# `--plan` 대조 기준의 7항 수행을 앵커로 판정하고, 앵커마다 지운 사본과 7항을 0단계 밖으로 옮긴 사본을 격추한다.
# DoD 대조 행에는 실행 불가 환경의 `판정 불가(N/A)`가 이미 있어 새 구절은 전제 조건 문구까지 묶어 판정한다.
# 조건·우선순위의 뜻은 판정하지 않는다 (이슈 spec 의 [QD] 몫).

# check_testing_clause <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_testing_clause() {
  awk '
    /^## / { r = ($0 ~ /^## 참조 문서/) }
    /^### / { z = ($0 ~ /^### 0단계/); c = ($0 ~ /^### 1단계/) }
    r && /^  - `\.ai\/10_rules\/testing-principles\.md`·`\.ai\/10_rules\/testing-principles-local\.md` — / { ref++ }
    z && /^7\. / && index($0, "testing-principles-local.md") { s7++ }
    /^[0-9]+\. / || /^#/ { r1 = 0; r2 = 0 }
    c && /^1\. \*\*완료의 정의\(DoD\) 대조\*\*/ { dod++; r1 = 1 }
    /^2\. \*\*테스트 계획\*\*/ { tp++; r2 = 1 }
    r1 { d = d "\n" $0 }
    r2 { t = t "\n" $0 }
    /^- \*\*대조 기준\*\*:/ && index($0, "3·4·7·8항은 그대로 수행") { pl++ }
    END {
      if (ref != 1) print "참조 문서의 테스트 원칙 항목 " ref + 0 "개 (기대 1개)"
      if (s7 != 1) print "0단계 7항 " s7 + 0 "개 (기대 1개)"
      if (dod != 1) print "DoD 대조 행 " dod + 0 "개 (기대 1개)"
      if (tp != 1) print "관점 2 행 " tp + 0 "개 (기대 1개)"
      if (!index(d, "testing-principles-local.md")) print "DoD 대조에 testing-principles-local.md 참조 없음"
      if (!index(d, "전제 조건이 갖춰지지 않으면 판정 불가(N/A)")) print "DoD 대조에 전제 조건 N/A 구절 없음"
      if (!index(t, "`.ai/10_rules/testing-principles-local.md`의 테스트 층 표")) print "관점 2에 local 층 표 참조 없음"
      if (pl != 1) print "--plan 대조 기준의 3·4·7·8항 수행 " pl + 0 "개 (기대 1개)"
    }
  ' "$1"
}

awk '!index($0, "  - `.ai/10_rules/testing-principles.md`·`.ai/10_rules/testing-principles-local.md` — ")' \
  "$SKILL" > "$sandbox/tc-ref-del.md"
awk '!(/^7\. / && index($0, "testing-principles-local.md"))' "$SKILL" > "$sandbox/tc-s7-del.md"
awk '/^7\. / && index($0, "testing-principles-local.md") { held = $0; next } { print } /^### 1단계/ && held { print held; held = "" }' \
  "$SKILL" > "$sandbox/tc-s7-moved.md"
drop_literal "$SKILL" '`.ai/10_rules/testing-principles-local.md`가 있으면 명령은 그 파일의 실행 셸로 실행하고 층 표의 전제 조건을 먼저 확인하며,' \
  > "$sandbox/tc-dod-del.md"
drop_literal "$SKILL" '전제 조건이 갖춰지지 않으면 판정 불가(N/A)로 두고 사유를 적는다' > "$sandbox/tc-dod-no-na.md"
drop_literal "$SKILL" '`.ai/10_rules/testing-principles-local.md`의 테스트 층 표' > "$sandbox/tc-fd-del.md"
drop_literal "$SKILL" '·7·8항' > "$sandbox/tc-plan-no7.md"

assert_clause check_testing_clause "$SKILL"                    pass "테스트 원칙 조항: 실제 SKILL.md 통과"
assert_clause check_testing_clause "$sandbox/tc-ref-del.md"    fail "테스트 원칙 조항: 참조 문서 항목 삭제 격추"
assert_clause check_testing_clause "$sandbox/tc-s7-del.md"     fail "테스트 원칙 조항: 0단계 7항 삭제 격추"
assert_clause check_testing_clause "$sandbox/tc-s7-moved.md"   fail "테스트 원칙 조항: 0단계 7항의 1단계 이동 격추"
assert_clause check_testing_clause "$sandbox/tc-dod-del.md"    fail "테스트 원칙 조항: DoD 대조의 local 참조 삭제 격추"
assert_clause check_testing_clause "$sandbox/tc-dod-no-na.md"  fail "테스트 원칙 조항: DoD 대조의 전제 조건 N/A 구절 삭제 격추"
assert_clause check_testing_clause "$sandbox/tc-fd-del.md"     fail "테스트 원칙 조항: 관점 2의 local 층 표 참조 삭제 격추"
assert_clause check_testing_clause "$sandbox/tc-plan-no7.md"   fail "테스트 원칙 조항: --plan 대조 기준 7항 수행 삭제 격추"

# --- check-plan.sh 새 구조 (issue #145) ------------------------------------------
#
# 이슈 본문·spec·plan 정상 fixture 의 변형으로 출력 종류마다 격추를 확인한다. 케이스 설명에 출력 종류 이름을 그대로 적는다.
# 정상 fixture 는 AC 하나에 R 이 여러 개인 행, 테스트 줄이 여러 개인 AC, 못 보는 항목 표에만 있는 AC, 체크된 AC 를 함께 담는다.
# fail 은 종료 코드 1 과 출력 전체의 일치를 본다. 행 포함만 보면 다른 사유의 동반 출력을 놓친다.

tissue="$sandbox/plan-issue.md"
cat > "$tissue" <<'EOF'
## 목표

가, 나, 다를 한다.

## 범위

### 포함

#### 앞 묶음

- 가를 한다.

#### 뒤 묶음

- 나를 한다.
- 다를 한다.

### 제외

- 라: 불필요(쓰지 않는다)

## 완료의 정의

### 앞 묶음

- [ ] AC1: 가가 된다.

### 뒤 묶음

- [ ] AC2: 나가 `나` 값으로 된다.
- [x] AC3: 다가 된다.

## 정한 것

없음
EOF

tspec="$sandbox/plan-spec.md"
cat > "$tspec" <<'EOF'
# Issue #99 스펙 추적성 fixture

## 요구사항 (Requirements)

### 포함

#### 앞 묶음

- R1: 가를 한다.

#### 뒤 묶음

- R3: 다를 한다. (함께 해소: K-0001)
- R2: 나를 한다.

### 제외

- 라: 불필요(쓰지 않는다)

## 완료의 정의 (Definition of Done)

### 앞 묶음

- [ ] AC1: 가가 된다. (R1)

### 뒤 묶음

- [ ] AC2: 나가 `나` 값으로 된다. (R2, R3)
- [ ] AC3: 다가 된다. (R3)

## 결정 사항 (Decisions)

- D1 순서: 입력 순서를 유지한다. (R7)
- [ ] AC8: 완료의 정의 절 밖의 행은 AC 행이 아니다. (R8)
EOF

tplan="$sandbox/plan-plan.md"
cat > "$tplan" <<'EOF'
# Issue #99 실행계획 추적성 fixture

## 테스트 계획

| AC | 레벨 | 층 | 테스트 | 단위로 못 보는 이유 | 확인 |
|----|------|----|--------|---------------------|------|
| AC1 | [D] | 단위 | a_test: 가 | - |  |
| AC1 | [D] | 통합 | b_test: 가 | 종료 코드는 실행해야 보인다 |  |
| AC2 | [D] | 단위 | a_test: 나 | - |  |

### 테스트로 못 보는 항목

| AC | 레벨 | 누가 보나 | 이유 | 확인 |
|----|------|-----------|------|------|
| AC3 | [ND] | 사용자 | 화면을 눈으로 본다 |  |

## Tasks

### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)

- [ ] 완료
- **목표**: 전제 확인

### Task 1: 본작업

- [ ] 완료
- **목표**: 가 구현
- **대상 요구사항**: R1
- **테스트 먼저**:
  - a_test: 가

### Task 2: 후속 작업

- [ ] 완료
- **목표**: 나와 다 구현
- **대상 요구사항**: R2, R3

### Task N (고정): 마무리

- [ ] 완료
- **목표**: 마무리
EOF

# assert_plan <trace|ac> <pass|fail> <설명> <파일 1> <파일 2> [기대 출력 전체]
assert_plan() {
  local mode="$1" want="$2" desc="$3" a="$4" b="$5" expect="${6:-}"
  local out rc
  out="$("$CHECKPLAN" "--$mode" "$a" "$b" 2>&1)"; rc=$?
  case "$want" in
    pass) if [ "$rc" -eq 0 ] && [ -z "$out" ]; then ok "$desc"; else ng "$desc (기대 exit 0·무출력, 실제 exit $rc [$out])"; fi ;;
    fail) if [ "$rc" -eq 1 ] && [ "$out" = "$expect" ]; then ok "$desc"; else ng "$desc (기대 exit 1·[$expect], 실제 exit $rc [$out])"; fi ;;
  esac
}

# line_of <파일> <문자열> → 문자열이 든 행 번호를 쉼표로 이은 값 (예: `12행, 14행`)
line_of() { A="$2" awk 'BEGIN { a = ENVIRON["A"] } index($0, a) { o = o (o == "" ? "" : ", ") NR "행" } END { print o }' "$1"; }

AC1='- [ ] AC1: 가가 된다. (R1)'
AC3='- [ ] AC3: 다가 된다. (R3)'
T3='| AC3 | [ND] | 사용자 | 화면을 눈으로 본다 |  |'
F2='- **대상 요구사항**: R2, R3'
NO_INC='추적 불가: spec 포함 목록에 R<n> 항목이 없습니다 — 경로를 확인하세요'
NO_TASK='추적 불가: plan 에 ### Task 블록이 없습니다 — 경로를 확인하세요'

assert_plan trace pass '새 구조 추적: AC 하나에 R이 여러 개, AC 하나에 테스트 줄이 여러 개인 문서 통과' "$tspec" "$tplan"
assert_plan ac    pass '새 구조 추적: 본문 AC가 spec과 전부 같은 이슈 통과' "$tissue" "$tspec"

# --trace 출력 종류 9가지
swap "$tspec" "$sandbox/s.md" '- R2: 나를 한다.' $'- R2: 나를 한다.\n- R4: 라를 한다.'
swap "$tplan" "$sandbox/p.md" "$F2" "$F2, R4"
assert_plan trace fail '새 구조 추적: AC 없는 R 격추' "$sandbox/s.md" "$sandbox/p.md" 'AC 없는 R: R4'
swap "$tplan" "$sandbox/p.md" "$F2" '- **대상 요구사항**: R2'
assert_plan trace fail '새 구조 추적: Task 없는 R 격추' "$tspec" "$sandbox/p.md" 'Task 없는 R: R3'
swap "$tspec" "$sandbox/s.md" '(R3)' '(R3, R9)'
assert_plan trace fail '새 구조 추적: 없는 R 참조(AC 행) 격추' "$sandbox/s.md" "$tplan" '없는 R 참조: R9 (AC3)'
swap "$tplan" "$sandbox/p.md" "$F2" "$F2, R9"
assert_plan trace fail '새 구조 추적: 없는 R 참조(Task) 격추' "$tspec" "$sandbox/p.md" '없는 R 참조: R9 (Task 2: 후속 작업)'
drop "$tspec" "$sandbox/s.md" '- R2: 나를 한다.'
assert_plan trace fail '새 구조 추적: 포함에서 지운 요구사항의 없는 R 참조 두 곳 격추' "$sandbox/s.md" "$tplan" \
  $'없는 R 참조: R2 (AC2)\n없는 R 참조: R2 (Task 2: 후속 작업)'
swap "$tplan" "$sandbox/p.md" '### Task N (고정): 마무리' $'### Task 3: 연결 미정\n\n- [ ] 완료\n\n### Task N (고정): 마무리'
assert_plan trace fail '새 구조 추적: 대상 요구사항 없는 일반 Task 격추' "$tspec" "$sandbox/p.md" '대상 요구사항 없는 일반 Task: Task 3: 연결 미정'
awk '!/^- R[0-9]+: /' "$tspec" > "$sandbox/s.md"
assert_plan trace fail '새 구조 추적: 추적 불가(포함 목록 공집합) 격추' "$sandbox/s.md" "$tplan" \
  "$NO_INC"$'\n없는 R 참조: R1 (AC1)\n없는 R 참조: R2 (AC2)\n없는 R 참조: R3 (AC2)\n없는 R 참조: R3 (AC3)\n없는 R 참조: R1 (Task 1: 본작업)\n없는 R 참조: R2 (Task 2: 후속 작업)\n없는 R 참조: R3 (Task 2: 후속 작업)'
awk '/^## Tasks$/ { exit } { print }' "$tplan" > "$sandbox/p.md"
assert_plan trace fail '새 구조 추적: 추적 불가(Task 블록 없음) 격추' "$tspec" "$sandbox/p.md" \
  "$NO_TASK"$'\nTask 없는 R: R1\nTask 없는 R: R3\nTask 없는 R: R2'
swap "$tspec" "$sandbox/s.md" "$AC3" '- [ ] AC3: 다가 된다.'
assert_plan trace fail '새 구조 추적: R 표기 없는 AC 격추' "$sandbox/s.md" "$tplan" "R 표기 없는 AC: AC3 ($(line_of "$sandbox/s.md" 'AC3: '))"
add "$tspec" "$sandbox/s.md" "$AC1" "$AC1"
assert_plan trace fail '새 구조 추적: 중복 AC 격추' "$sandbox/s.md" "$tplan" "중복 AC: AC1 ($(line_of "$sandbox/s.md" 'AC1: '))"
swap "$tspec" "$sandbox/s.md" "$AC3" $'- [ ] AC3: 다가 된다. (R3)\n- [x] AC1: 다른 문장이다. (R1)\n- [ ] AC1: 또 다른 문장이다.'
assert_plan trace fail '새 구조 추적: 묶음과 문장이 다른 중복 AC 세 행과 R 표기 없는 AC 격추' "$sandbox/s.md" "$tplan" \
  "R 표기 없는 AC: AC1 ($(line_of "$sandbox/s.md" '또 다른'))"$'\n'"중복 AC: AC1 ($(line_of "$sandbox/s.md" 'AC1: '))"
drop "$tplan" "$sandbox/p.md" "$T3"
assert_plan trace fail '새 구조 추적: 테스트 계획 없는 AC 격추' "$tspec" "$sandbox/p.md" '테스트 계획 없는 AC: AC3'
add "$tplan" "$sandbox/p.md" "$T3" '| AC9 | [QD] | 교차 감사 | 의미 판단 |  |'
assert_plan trace fail '새 구조 추적: 없는 AC 참조(못 보는 항목 표) 격추' "$tspec" "$sandbox/p.md" '없는 AC 참조: AC9'
add "$tplan" "$sandbox/p.md" '| AC2 | [D] | 단위 | a_test: 나 | - |  |' '| AC9 | [D] | 단위 | a_test: 라 | - |  |'
assert_plan trace fail '새 구조 추적: 없는 AC 참조(테스트 표) 격추' "$tspec" "$sandbox/p.md" '없는 AC 참조: AC9'

# --ac 출력 종류 5가지. 본문 AC 가 전부·일부·전혀 없는 세 입력을 함께 본다.
drop "$tspec" "$sandbox/s.md" "$AC3"
assert_plan ac fail '새 구조 추적: spec에 없는 AC 격추' "$tissue" "$sandbox/s.md" 'spec에 없는 AC: AC3'
drop "$tissue" "$sandbox/i.md" '- [ ] AC1: 가가 된다.'
assert_plan ac fail '새 구조 추적: 본문에 AC가 일부만 있는 이슈의 이슈 본문에 없는 AC 격추' "$sandbox/i.md" "$tspec" '이슈 본문에 없는 AC: AC1'
swap "$tspec" "$sandbox/s.md" '다가 된다.' '다가 잘 된다.'
assert_plan ac fail '새 구조 추적: 문장 다른 AC 격추' "$tissue" "$sandbox/s.md" '문장 다른 AC: AC3'
LC_ALL=C awk -v a="$AC1" -v b="$AC3" '$0 == a { next } { print } $0 == b { print a }' "$tspec" > "$sandbox/s.md"
assert_plan ac fail '새 구조 추적: 묶음 다른 AC(다른 묶음 아래) 격추' "$tissue" "$sandbox/s.md" '묶음 다른 AC: AC1'
awk '/^## 완료의 정의/ { f = 1 } /^## 결정 사항/ { f = 0 } f && /^### / { next } { print }' "$tspec" > "$sandbox/s-flat.md"
assert_plan ac fail '새 구조 추적: 묶음 다른 AC(spec만 제목 없음) 격추' "$tissue" "$sandbox/s-flat.md" $'묶음 다른 AC: AC1\n묶음 다른 AC: AC2\n묶음 다른 AC: AC3'
awk '/^## 완료의 정의/ { f = 1 } /^## 정한 것/ { f = 0 } f && /^### / { next } { print }' "$tissue" > "$sandbox/i-flat.md"
assert_plan ac fail '새 구조 추적: 묶음 다른 AC(본문만 제목 없음) 격추' "$sandbox/i-flat.md" "$tspec" $'묶음 다른 AC: AC1\n묶음 다른 AC: AC2\n묶음 다른 AC: AC3'
assert_plan ac pass '새 구조 추적: 양쪽 모두 묶음 제목이 없는 이슈 통과' "$sandbox/i-flat.md" "$sandbox/s-flat.md"
swap "$sandbox/s-flat.md" "$sandbox/s.md" '### 제외' '### 제외한 것'
assert_plan ac pass '새 구조 추적: 앞 절의 제목은 묶음 제목이 아님 통과' "$sandbox/i-flat.md" "$sandbox/s.md"
awk '!/AC[0-9]+: /' "$tissue" > "$sandbox/i-none.md"
assert_plan ac fail '새 구조 추적: 대조 불가(본문에 AC가 전혀 없는 이슈) 격추' "$sandbox/i-none.md" "$tspec" '대조 불가: 이슈 본문에 AC 없음'
awk '!/AC[0-9]+: /' "$tspec" > "$sandbox/s.md"
assert_plan ac fail '새 구조 추적: 양쪽에 AC가 없는 이슈의 대조 불가 격추' "$sandbox/i-none.md" "$sandbox/s.md" '대조 불가: 이슈 본문에 AC 없음'
swap "$tissue" "$sandbox/i.md" '- [ ] AC1: 가가 된다.' $'- [ ] AC1: 가가 된다.\n- [ ] AC1: 가가 달리 된다.'
assert_plan ac fail '새 구조 추적: 본문에 번호가 겹치고 문장이 갈린 문장 다른 AC 격추' "$sandbox/i.md" "$tspec" '문장 다른 AC: AC1'

# 숫자 모양 값과 탭(최종 감사 1차 F-1) — 글자 그대로 견준다. 수치로 견주거나 탭을 공백으로 바꾸면 서로 다른 값이 같아진다.
# ac_pair <묶음> <문장> <spec 묶음> <spec 문장> → $sandbox/n-i.md, $sandbox/n-s.md
ac_pair() {
  printf '## 완료의 정의\n\n### %s\n\n- [ ] AC1: %s\n' "$1" "$2" > "$sandbox/n-i.md"
  printf '## 완료의 정의\n\n### %s\n\n- [ ] AC1: %s (R1)\n' "$3" "$4" > "$sandbox/n-s.md"
}
ac_pair 01 '가가 된다.' 1 '가가 된다.'
assert_plan ac fail '새 구조 추적: 앞자리 0만 다른 숫자 묶음의 묶음 다른 AC 격추' "$sandbox/n-i.md" "$sandbox/n-s.md" '묶음 다른 AC: AC1'
ac_pair 1e2 '가가 된다.' 100 '가가 된다.'
assert_plan ac fail '새 구조 추적: 지수 모양 묶음의 묶음 다른 AC 격추' "$sandbox/n-i.md" "$sandbox/n-s.md" '묶음 다른 AC: AC1'
ac_pair 묶음 001 묶음 1
assert_plan ac fail '새 구조 추적: 앞자리 0만 다른 숫자 문장의 문장 다른 AC 격추' "$sandbox/n-i.md" "$sandbox/n-s.md" '문장 다른 AC: AC1'
ac_pair 묶음 $'`가\t나`가 된다.' 묶음 '`가 나`가 된다.'
assert_plan ac fail '새 구조 추적: 코드 안 탭과 공백의 문장 다른 AC 격추' "$sandbox/n-i.md" "$sandbox/n-s.md" '문장 다른 AC: AC1'
ac_pair 01 $'`가\t나`가 된다.' 01 $'`가\t나`가 된다.'
assert_plan ac pass '새 구조 추적: 탭과 숫자 묶음이 같은 문서 통과' "$sandbox/n-i.md" "$sandbox/n-s.md"

# 로케일 — 길이가 같은 한글 문장·제목·표지도 다르다고 봐야 한다. 실행하는 로케일이 무엇이든 결과가 같다.
# assert_locale <설명> <모드> <파일 1> <파일 2> <기대 출력 전체>
assert_locale() {
  local out l
  for l in C C.UTF-8 en_US.UTF-8 ko_KR.UTF-8; do
    out="$(LC_ALL=$l "$CHECKPLAN" "--$2" "$3" "$4" 2>/dev/null)"
    [ "$out" = "$5" ] || { ng "$1 ($l: 기대 [$5], 실제 [$out])"; return; }
  done
  ok "$1"
}
swap "$tspec" "$sandbox/s.md" '다가 된다.' '라가 된다.'
assert_locale '새 구조 추적: 네 로케일의 문장 다른 AC 격추' ac "$tissue" "$sandbox/s.md" '문장 다른 AC: AC3'
LC_ALL=C awk '/^## 완료의 정의/ { f = 1 } f && /^### 앞/ { print "### 옆 묶음"; next } { print }' "$tissue" > "$sandbox/i.md"
assert_locale '새 구조 추적: 네 로케일의 묶음 다른 AC 격추' ac "$sandbox/i.md" "$tspec" '묶음 다른 AC: AC1'
swap "$tspec" "$sandbox/s.md" '- 라: 불필요(쓰지 않는다)' '- R9: 제외 아래의 R 형식 줄'
assert_locale '새 구조 추적: 네 로케일에서 제외 제목을 포함 표지로 읽지 않음 통과' trace "$sandbox/s.md" "$tplan" ''
swap "$tplan" "$sandbox/p.md" '## 테스트 계획' '## 시험 계획'
assert_locale '새 구조 추적: 네 로케일의 테스트 계획 없는 AC 격추' trace "$tspec" "$sandbox/p.md" $'테스트 계획 없는 AC: AC1\n테스트 계획 없는 AC: AC2\n테스트 계획 없는 AC: AC3'

# R 표기의 자리와 모양. 행 끝의 `(R<n>)`·`(R<n>, R<m>)` 만 표기로 읽는다.
swap "$tspec" "$sandbox/s.md" "$AC3" '- [ ] AC3: 다가 (R3) 값으로 된다.'
assert_plan trace fail '새 구조 추적: 문장 가운데의 괄호는 R 표기 없는 AC 격추' "$sandbox/s.md" "$tplan" "R 표기 없는 AC: AC3 ($(line_of "$sandbox/s.md" 'AC3: '))"
swap "$tspec" "$sandbox/s.md" "$AC3" '- [ ] AC3: 다가 된다. `(R3)`'
assert_plan trace fail '새 구조 추적: 인라인 코드 안의 표기는 R 표기 없는 AC 격추' "$sandbox/s.md" "$tplan" "R 표기 없는 AC: AC3 ($(line_of "$sandbox/s.md" 'AC3: '))"
swap "$tspec" "$sandbox/s.md" "$AC3" '- [ ] AC3: 다가 된다. <!-- (R3) -->'
assert_plan trace fail '새 구조 추적: 주석 안의 표기는 R 표기 없는 AC 격추' "$sandbox/s.md" "$tplan" "R 표기 없는 AC: AC3 ($(line_of "$sandbox/s.md" 'AC3: '))"
swap "$tspec" "$sandbox/s.md" "$AC3" '- [x] AC3: 다가 된다. (R3) <!-- 메모 -->'
assert_plan trace pass '새 구조 추적: 체크된 AC와 행 끝 닫힌 주석 통과'           "$sandbox/s.md" "$tplan"
assert_plan ac    pass '새 구조 추적: 체크 여부와 행 끝 닫힌 주석은 문장에서 뺌 통과' "$tissue" "$sandbox/s.md"
swap "$tissue" "$sandbox/i.md" '다가 된다.' '다가 된다. (R3)'
swap "$tspec"  "$sandbox/s.md" "$AC3" '- [ ] AC3: 다가 된다. (R3) (R3)'
assert_plan ac pass '새 구조 추적: 본문 문장 끝의 괄호는 문장이고 spec은 마지막 표기만 뺌 통과' "$sandbox/i.md" "$sandbox/s.md"

# 테스트 계획 표의 자리. `## 테스트 계획` 절 안에서 머리가 맞는 두 표의 행만 읽는다.
swap "$tplan" "$sandbox/p.md" "$T3" $'\n| AC | 메모 |\n|----|------|\n| AC3 | 다른 표 |'
assert_plan trace fail '새 구조 추적: 머리가 다른 표의 행은 세지 않는 테스트 계획 없는 AC 격추' "$tspec" "$sandbox/p.md" '테스트 계획 없는 AC: AC3'
swap "$tplan" "$sandbox/p.md" "$T3" ''
printf '\n## 부록\n\n| AC | 레벨 | 누가 보나 | 이유 | 확인 |\n|----|------|-----------|------|------|\n%s\n' "$T3" >> "$sandbox/p.md"
assert_plan trace fail '새 구조 추적: 절 밖의 표는 세지 않는 테스트 계획 없는 AC 격추' "$tspec" "$sandbox/p.md" '테스트 계획 없는 AC: AC3'
swap "$tplan" "$sandbox/p.md" "$T3" '| AC3, AC1 | [ND] | 사용자 | 한 줄에 둘 |  |'
assert_plan trace fail '새 구조 추적: 한 줄에 AC를 둘 적은 행은 세지 않는 테스트 계획 없는 AC 격추' "$tspec" "$sandbox/p.md" '테스트 계획 없는 AC: AC3'
swap "$tplan" "$sandbox/p.md" "$T3" '| 화면 AC3 | [ND] | 사용자 | 첫 칸이 번호가 아님 |  |'
assert_plan trace fail '새 구조 추적: 첫 칸이 AC 번호가 아닌 행은 세지 않는 테스트 계획 없는 AC 격추' "$tspec" "$sandbox/p.md" '테스트 계획 없는 AC: AC3'
swap "$tplan" "$sandbox/p.md" "$T3" '|AC3<!-- 메모 -->|[ND]|사용자|칸 공백 없음||'
assert_plan trace pass '새 구조 추적: 칸의 공백과 닫힌 주석은 무시 통과' "$tspec" "$sandbox/p.md"
awk '/^### 테스트로 못 보는 항목$/ { exit } { print }' "$tplan" > "$sandbox/p.md"
printf '| AC3 | [D] | 단위 | a_test: 다 | - |  |\n' > "$sandbox/row"
awk -v r="$(cat "$sandbox/row")" '/^\| AC2 / { print; print r; next } { print }' "$sandbox/p.md" > "$sandbox/p2.md"
awk '/^## Tasks$/ { f = 1 } f' "$tplan" >> "$sandbox/p2.md"
assert_plan trace pass '새 구조 추적: 못 보는 항목 표가 없는 plan 통과' "$tspec" "$sandbox/p2.md"

# --- check-plan.sh 새 구조 fixture (issue #145) -----------------------------------
#
# issue-work 템플릿의 예시가 헬퍼의 앵커와 맞는지 본다. 템플릿의 행 모양이나 표 머리가 바뀌면 여기서 드러난다.
# 완결된 예시 산출물(묶지 않은 이슈)은 실제 문서의 주석·구분선·접기가 앵커를 가리지 않는지 본다.

TPL="$HERE/../../issue-work/templates"
assert_plan trace pass '새 구조 fixture: issue-work spec·plan 템플릿 예시의 추적 통과' "$TPL/issue-spec-template.md" "$TPL/issue-plan-template.md"
assert_plan ac fail '새 구조 fixture: 본문 템플릿에 예시가 없는 spec 템플릿의 AC2 격추' "$TPL/issue-body-template.md" "$TPL/issue-spec-template.md" '이슈 본문에 없는 AC: AC2'

nissue="$sandbox/n-issue.md"; nspec="$sandbox/n-spec.md"; nplan="$sandbox/n-plan.md"
cat > "$nissue" <<'EOF'
## 목표

목록을 이름이나 날짜로 정렬해 볼 수 있다.

## 범위

### 포함

- 목록을 이름이나 날짜로 정렬한다.
- 모르는 정렬 값은 오류로 끝난다.

### 제외

- 여러 열 정렬: 보류(쓰는 사람이 없다)

## 완료의 정의

- [ ] AC1: 정렬 값으로 준 열의 순서대로 목록이 나온다.
- [ ] AC2: 모르는 정렬 값을 주면 종료 코드 2로 끝난다.

## 정한 것

- 정한 것: 같은 값은 입력 순서를 유지한다.

## 검토 필요

없음

<details>
<summary>배경</summary>

- 계기: 목록이 길어졌다.

</details>
EOF
cat > "$nspec" <<'EOF'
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

<!--
예시 행은 주석 안에 있다.
- [ ] AC7: 주석 안의 예시 (R7)
-->

- [ ] AC1: 정렬 값으로 준 열의 순서대로 목록이 나온다. (R1)
- [x] AC2: 모르는 정렬 값을 주면 종료 코드 2로 끝난다. (R2)

---

## 결정 사항 (Decisions)

- D1 같은 값의 순서: 입력 순서를 유지한다.

<details>
<summary>버린 대안과 이유</summary>

| 결정 | 버린 대안 | 버린 이유 |
|------|-----------|-----------|
| D1 | 이름으로 다시 정렬 | 값이 바뀐 것처럼 보인다 |

</details>

---

## 변경 이력

| 시점 | 바뀐 것 | 분류 | 계기 |
|------|---------|------|------|
| 회차 2 | AC2 | 구체화 | F-1 |
EOF
cat > "$nplan" <<'EOF'
# Issue #99 실행계획 목록 정렬 옵션

> 스펙: [issue-0099-spec.md](./issue-0099-spec.md)

---

## 계획 종료 게이트 (고정)

- [x] 점검 완료

---

## 설계 결정

- **시스템 구성**: 정렬 함수를 더한다. AC1과 AC2가 쓴다.

---

## 테스트 계획

<!--
| AC | 레벨 | 층 | 테스트 | 단위로 못 보는 이유 | 확인 |
| AC7 | [D] | 단위 | 주석 안의 예시 | - |  |
-->

| AC | 레벨 | 층 | 테스트 | 단위로 못 보는 이유 | 확인 |
|----|------|----|--------|---------------------|------|
| AC1 | [D] | 단위 | sort_test: 이름순, 날짜순 | - | 최종 1차 |
| AC2 | [D] | 통합 | cli_test: 모르는 값 | 종료 코드는 실행해야 보인다 | 최종 1차 |

### 테스트로 못 보는 항목

| AC | 레벨 | 누가 보나 | 이유 | 확인 |
|----|------|-----------|------|------|
| AC2 | [QD] | 교차 감사 | 오류 문구를 읽고 판단한다 |  |

---

## Tasks

> **대상 요구사항 필드**: 일반 Task에는 `- **대상 요구사항**: R<n>` 필드를 둡니다.

### Task 0 (고정): 구현 시작 게이트 (전제·모호점 확인)

- [x] 완료

---

### Task 1: 정렬 함수

- [x] 완료
- **목표**: 정렬 함수를 만든다.
- **대상 요구사항**: R1
- **테스트 먼저**:
  - sort_test: 이름순, 날짜순
  - **실패 확인**: 러너에서 2건 실패를 보고 테스트 커밋을 만든다.

---

### Task 2: 명령 인자

- [x] 완료
- **목표**: 정렬 인자를 읽는다.
- **대상 요구사항**: R2
- **테스트 먼저**: 쓰지 않음(문서만 고친다)

---

### Task 3: 발견을 고침

- [ ] 완료
- **목표**: F-1을 고친다.
- **대상 요구사항**: R1, R2

---

### Task N (고정): 마무리

- [ ] 완료
EOF
assert_plan trace pass '새 구조 fixture: 예시 산출물의 추적 통과'        "$nspec" "$nplan"
assert_plan ac    pass '새 구조 fixture: 예시 산출물의 AC 문장 대조 통과' "$nissue" "$nspec"
drop "$nplan" "$sandbox/p.md" '| AC1 | [D] | 단위 | sort_test: 이름순, 날짜순 | - | 최종 1차 |'
assert_plan trace fail '새 구조 fixture: 예시 plan의 테스트 줄 삭제 격추' "$nspec" "$sandbox/p.md" '테스트 계획 없는 AC: AC1'
swap "$nspec" "$sandbox/s.md" '종료 코드 2로 끝난다. (R2)' '종료 코드 2로 끝난다.'
assert_plan trace fail '새 구조 fixture: 예시 spec의 R 표기 삭제 격추' "$sandbox/s.md" "$nplan" \
  $'AC 없는 R: R2\n'"R 표기 없는 AC: AC2 ($(line_of "$sandbox/s.md" 'AC2: '))"
swap "$nspec" "$sandbox/s.md" '종료 코드 2로' '종료 코드 1로'
assert_plan ac fail '새 구조 fixture: 예시 spec의 AC 문장 변경 격추' "$nissue" "$sandbox/s.md" '문장 다른 AC: AC2'

# 옛 구조 문서는 새 앵커로 읽히지 않고 위반으로 드러나야 한다.
cat > "$sandbox/old-spec.md" <<'EOF'
## 요구사항 (Requirements)

**포함**

- R1: 첫 요구

**제외**

- 둘째: 불필요

## 완료의 정의 (Definition of Done)

### R1: 첫 그룹

- [ ] [D]  조건 (AC1)
EOF
printf '## 완료의 정의\n\n- [ ] AC1: 조건\n' > "$sandbox/old-issue.md"
printf '## Tasks\n\n### Task 1: 본작업\n\n- [ ] 완료\n- **대상 요구사항**: R1\n' > "$sandbox/old-plan.md"
assert_plan trace fail '새 구조 fixture: 굵은 글씨 포함 표지의 옛 spec 격추' "$sandbox/old-spec.md" "$sandbox/old-plan.md" \
  "$NO_INC"$'\n없는 R 참조: R1 (Task 1: 본작업)'
assert_plan ac fail '새 구조 fixture: R 그룹과 출처 표기를 쓴 옛 spec 격추' "$sandbox/old-issue.md" "$sandbox/old-spec.md" 'spec에 없는 AC: AC1'

# --- check-plan.sh 행 읽기 규칙 (--trace) ------------------------------------------
#
# 고정 Task 판정은 헤더 두 가지만이라 일반 Task 제목의 `고정` 단어를 오분류하지 않아야 하고, 일반 Task 에 `(고정)` 을 붙인 우회는 격추해야 한다.
# 코드 펜스·HTML 주석·인라인 코드 안의 앵커는 구조로 세지 않는다. 실제 구조를 지우고 예시에만 남기면 누락이고, 예시에만 있으면 위반이 아니다.

# wrap <입력> <출력> <감쌀 행> <앞에 둘 행들> <뒤에 둘 행들> — 행 전체가 같은 행을 앞뒤 행으로 감싼다.
wrap() {
  A="$3" H="$4" T="$5" LC_ALL=C awk 'BEGIN { a = ENVIRON["A"]; h = ENVIRON["H"]; t = ENVIRON["T"] } $0 == a { print h; print; print t; next } { print }' "$1" > "$2"
  changed "$1" "$2" "$3"
}
NO_T2='대상 요구사항 없는 일반 Task: Task 2: 후속 작업'
NO_F2=$'Task 없는 R: R3\nTask 없는 R: R2\n'"$NO_T2"
NO_AC1=$'AC 없는 R: R1\n없는 AC 참조: AC1'

swap "$tplan" "$sandbox/p.md" '### Task 1: 본작업' '### Task 1: 고정 설정 갱신'
assert_plan trace pass 'trace: 일반 Task 제목의 고정 단어 오분류 없음' "$tspec" "$sandbox/p.md"
drop "$tplan" "$sandbox/p0.md" "$F2"
swap "$sandbox/p0.md" "$sandbox/p.md" '### Task 2: ' '### Task 2 (고정): '
assert_plan trace fail 'trace: 일반 Task 의 (고정) 개서 우회 격추' "$tspec" "$sandbox/p.md" \
  $'Task 없는 R: R3\nTask 없는 R: R2\n대상 요구사항 없는 일반 Task: Task 2 (고정): 후속 작업'
# 고정 Task 의 필드는 참조 집계에 넣지 않는다 — Task 0 이 R2 를 적어도 일반 Task 가 없으면 Task 없는 R 이다.
swap "$tplan" "$sandbox/p0.md" "$F2" '- **대상 요구사항**: R3'
add "$sandbox/p0.md" "$sandbox/p.md" '- **목표**: 전제 확인' '- **대상 요구사항**: R2, R9'
assert_plan trace fail 'trace: 고정 Task 의 필드는 참조로 세지 않음' "$tspec" "$sandbox/p.md" 'Task 없는 R: R2'

# 값 없는 필드 — 라벨만 있고 값에 R<n> 이 없으면(빈 값·`-`·공백) 필드가 없는 것과 같다.
for v in '' ' -' '   '; do
  swap "$tplan" "$sandbox/p.md" '### Task N (고정): 마무리' $'### Task 3: 연결 미정\n\n- **대상 요구사항**:'"$v"$'\n\n### Task N (고정): 마무리'
  assert_plan trace fail "trace: 필드 값이 [${v}]인 일반 Task 격추" "$tspec" "$sandbox/p.md" '대상 요구사항 없는 일반 Task: Task 3: 연결 미정'
done

# 펜스·블록 주석·연속 주석·긴 펜스·물결표 펜스 — 감싼 AC 행·필드·테스트 줄은 세지 않는다.
i=0
for pair in $'```markdown|```' $'~~~markdown|~~~' $'<!--|-->' $'````markdown\n```markdown|```\n````' $'<!--\n앞 메모\n--> <!--|-->'; do
  i=$((i + 1)); h="${pair%%|*}"; t="${pair#*|}"
  wrap "$tspec" "$sandbox/s.md" "$AC1" "$h" "$t"
  assert_plan trace fail "trace: 감싼 AC 행은 세지 않음 ($i) 격추" "$sandbox/s.md" "$tplan" "$NO_AC1"
  wrap "$tplan" "$sandbox/p.md" "$F2" "$h" "$t"
  assert_plan trace fail "trace: 감싼 필드는 연결로 세지 않음 ($i) 격추" "$tspec" "$sandbox/p.md" "$NO_F2"
  wrap "$tplan" "$sandbox/p.md" "$T3" "$h" "$t"
  assert_plan trace fail "trace: 감싼 테스트 줄은 세지 않음 ($i) 격추" "$tspec" "$sandbox/p.md" '테스트 계획 없는 AC: AC3'
  swap "$tspec" "$sandbox/s.md" "$AC1" "$AC1"$'\n\n'"$h"$'\n- [ ] AC9: 유령 (R9)\n'"$t"
  assert_plan trace pass "trace: 감싼 유령 AC 행은 위반이 아님 ($i) 통과" "$sandbox/s.md" "$tplan"
done
# 들여쓴 펜스도 토글해야 그 안의 행이 앵커로 새지 않는다.
swap "$tspec" "$sandbox/s.md" "$AC1" "$AC1"$'\n  ```markdown\n- [ ] AC9: 유령 (R9)\n  ```'
assert_plan trace pass 'trace: 들여쓴 펜스 안의 앵커도 세지 않음' "$sandbox/s.md" "$tplan"
{ printf '<!--\n```markdown\n-->\n'; cat "$tspec"; } > "$sandbox/s.md"
assert_plan trace pass 'trace: 주석 안의 펜스 행은 펜스 상태를 바꾸지 않음' "$sandbox/s.md" "$tplan"
{ printf '```text\n<!--\n```\n'; cat "$tspec"; } > "$sandbox/s.md"
assert_plan trace pass 'trace: 펜스 안의 주석 열기는 주석 상태를 바꾸지 않음' "$sandbox/s.md" "$tplan"
# 두 번째 주석의 AC9 는 무시하고 주석 밖의 실제 위반만 1행 출력해야 한다.
swap "$tspec" "$sandbox/s.md" "$AC3" $'- [ ] AC3: 다가 된다. (R3, R5)\n\n<!--\n앞 메모\n--> <!--\n- [ ] AC9: 유령 (R9)\n-->'
assert_plan trace fail 'trace: 연속 주석 밖의 실제 위반만 격추 (R9 동반 출력 없음)' "$sandbox/s.md" "$tplan" '없는 R 참조: R5 (AC3)'

# 한 행의 주석·행 중간 주석·인라인 코드. 인라인 코드와 주석은 먼저 시작한 쪽이 이긴다.
# field <설명> <기대: pass|fail> <Task 2 필드를 바꿀 행들>
field() {
  swap "$tplan" "$sandbox/p.md" "$F2" "$3"
  if [ "$2" = 'pass' ]; then assert_plan trace pass "$1" "$tspec" "$sandbox/p.md"; else assert_plan trace fail "$1" "$tspec" "$sandbox/p.md" "$NO_F2"; fi
}
field 'trace: 값이 한 줄 주석뿐인 필드는 연결로 세지 않음'   fail '- **대상 요구사항**: <!-- R2, R3 -->'
field 'trace: 실제 R 뒤의 한 줄 주석 메모는 정상 참조 유지' pass "$F2 <!-- 메모 R9 -->"
field 'trace: 실제 R 뒤에서 시작한 여러 줄 주석은 앞의 참조를 유지' pass "$F2"$' <!--\n다음 줄 설명\n-->'
field 'trace: 값이 여러 줄 주석뿐인 필드는 연결로 세지 않음' fail $'- **대상 요구사항**: <!--\nR2, R3\n-->'
field 'trace: 인라인 코드 안의 <!-- 는 주석을 열지 않음' pass $'`<!--`는 검사할 구분자다.\n\n'"$F2"
field 'trace: 백틱 2개 인라인 코드 안의 백틱 1개·주석 구분자는 본문이 아님' pass $'``<!-- `코드` -->``는 예시다.\n\n'"$F2"
field 'trace: 두 주석에 하나씩 든 백틱 사이의 실제 값은 유지' pass '- **대상 요구사항**: <!-- ` --> R2, R3 <!-- ` -->'
field 'trace: 값이 백틱을 담은 한 줄 주석뿐인 필드는 연결로 세지 않음' fail '- **대상 요구사항**: <!-- `R2` `R3` -->'
field 'trace: 코드 안의 <!-- 뒤에 온 주석 안의 백틱은 글자 (먼저 시작한 쪽이 이김)' pass '- **대상 요구사항**: `<!--` <!-- ` --> R2, R3'
swap "$tplan" "$sandbox/p.md" '- **대상 요구사항**: R1' '- **대상 요구사항**: R1 <!-- `-->`'
assert_plan trace pass 'trace: 주석 안의 백틱으로 감싼 --> 도 주석을 닫아 뒤의 Task 를 건너뛰지 않음' "$tspec" "$sandbox/p.md"
swap "$tspec" "$sandbox/s.md" "$AC1" "$AC1 <!-- \`-->\`"
assert_plan trace fail 'trace: AC 행 뒤 주석을 닫은 다음의 글자는 행 끝이라 표기로 읽지 않음 격추' "$sandbox/s.md" "$tplan" \
  $'AC 없는 R: R1\n'"R 표기 없는 AC: AC1 ($(line_of "$sandbox/s.md" 'AC1: '))"
swap "$tspec" "$sandbox/s.md" "$AC1" "$AC1"$' <!--\n메모\n-->'
assert_plan trace pass 'trace: AC 행 뒤에서 시작한 여러 줄 주석은 앞의 표기를 유지' "$sandbox/s.md" "$tplan"
{ cat "$tspec"; printf '\n백틱 ` 하나 뒤의 <!--\n## 완료의 정의\n- [ ] AC9: 유령 (R9)\n-->\n'; } > "$sandbox/s.md"
assert_plan trace pass 'trace: 짝 없는 백틱은 인라인 코드가 아니라 뒤의 주석 열기가 유효' "$sandbox/s.md" "$tplan"

# 포함 표지 — 표지는 `### 포함`·`### 제외` 제목이고 `#### 포함` 은 표지가 아니다. 표지 행 끝의 닫힌 주석은 표지를 가리지 않는다 (원장 K-0023).
# 포함 목록은 `### 제외` 에서 끝난다. `#### ` 묶음 제목과 굵은 글씨 행은 목록을 끊지 않아, 뒤 묶음의 R 도 연결을 검사받는다.
swap "$tspec" "$sandbox/s.md" '### 포함' '### 포함 <!-- 메모 -->'
assert_plan trace pass 'trace: 포함 표지 행 끝 닫힌 주석 통과' "$sandbox/s.md" "$tplan"
swap "$tspec" "$sandbox/s.md" '- 라: 불필요(쓰지 않는다)' '- R9: 제외 아래의 R 형식 줄'
assert_plan trace pass 'trace: 포함 표지 ### 제외에서 포함 목록 끝남 통과' "$sandbox/s.md" "$tplan"
swap "$tspec" "$sandbox/s.md" '#### 뒤 묶음' '**뒤 묶음**'
assert_plan trace pass 'trace: 굵은 글씨 행은 포함 목록을 끊지 않음 통과' "$sandbox/s.md" "$tplan"
swap "$tspec" "$sandbox/s.md" '### 포함' '#### 포함'
out="$("$CHECKPLAN" --trace "$sandbox/s.md" "$tplan" 2>&1)"; rc=$?
if [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -qxF -- "$NO_INC"; then ok 'trace: 포함 표지 #### 포함 제목 격추'; else ng "trace: 포함 표지 #### 포함 제목 격추 (실제 exit $rc [$out])"; fi

# 사용오류 — 종료 코드 2 와 함께 표준 출력이 비어 있어야 한다 (assert_usage_error 가 함께 본다).
assert_usage_error 'check-plan 인자 누락(--trace 단독)' "$CHECKPLAN" --trace
assert_usage_error 'check-plan 인자 부족(spec 만)'      "$CHECKPLAN" --trace "$tspec"
assert_usage_error 'check-plan 모드 미지정'             "$CHECKPLAN"
assert_usage_error 'check-plan 읽을 수 없는 파일'       "$CHECKPLAN" --trace "$tspec" "$sandbox/does-not-exist.md"
assert_usage_error 'check-plan 알 수 없는 옵션'         "$CHECKPLAN" --all "$tspec" "$tplan"
assert_usage_error 'check-plan 모드 중복'               "$CHECKPLAN" --trace "$tspec" "$tplan" --trace "$tspec" "$tplan"

# --- check-plan.sh 행 읽기 규칙 (--ac) ---------------------------------------------
# 펜스·주석 판정은 --trace 와 같은 파서라 대표 경우만 본다.

awk '/^- \[ \] AC2: / { print "```text"; print; print "```"; next } { print }' "$tissue" > "$sandbox/i-fence.md"
awk '/^- \[ \] AC2: / { print "<!--"; print; print "-->"; next } { print }' "$tissue" > "$sandbox/i-comment.md"
awk '{ printf "%s\r\n", $0 }' "$tissue" > "$sandbox/i-crlf.md"
awk '/^### 앞 묶음$/ { $0 = $0 " <!-- 메모 -->" } { print }' "$tissue" > "$sandbox/i-head.md"
changed "$tissue" "$sandbox/i-head.md" '묶음 제목 주석'
swap "$tspec" "$sandbox/s-fence.md" "$AC1" "$AC1"$'\n\n```markdown\n### 다른 묶음\n- [ ] AC9: 예시 (R9)\n```'
assert_plan ac fail 'AC 대조: 코드 펜스 안의 AC 행 무시 격추'    "$sandbox/i-fence.md"   "$tspec" '이슈 본문에 없는 AC: AC2'
assert_plan ac fail 'AC 대조: 주석 안의 AC 행 무시 격추'         "$sandbox/i-comment.md" "$tspec" '이슈 본문에 없는 AC: AC2'
assert_plan ac pass 'AC 대조: CRLF 줄 끝 본문 통과'              "$sandbox/i-crlf.md"    "$tspec"
assert_plan ac pass 'AC 대조: 묶음 제목 끝 닫힌 주석 무시 통과'  "$sandbox/i-head.md"    "$tspec"
assert_plan ac pass 'AC 대조: 펜스 안의 제목과 AC 행은 세지 않음 통과' "$tissue"         "$sandbox/s-fence.md"

# assert_ac_usage <설명> <인자...> — 종료 코드 2 와 빈 표준 출력을 함께 본다 (assert_usage_error 와 같은 기준).
assert_ac_usage() {
  local desc="$1"; shift
  local out rc
  out="$("$CHECKPLAN" "$@" 2>/dev/null)"; rc=$?
  if [ "$rc" -eq 2 ] && [ -z "$out" ]; then ok "$desc"; else ng "$desc (기대 exit 2·무출력, 실제 exit $rc [$out])"; fi
}
assert_ac_usage 'AC 대조: 모드 중복(--ac 두 번) 격추'        --ac "$tissue" "$tspec" --ac "$tissue" "$tspec"
assert_ac_usage 'AC 대조: 모드 중복(--ac 뒤 --trace) 격추'   --ac "$tissue" "$tspec" --trace "$tspec" "$tplan"
assert_ac_usage 'AC 대조: 모드 중복(--trace 뒤 --ac) 격추'   --trace "$tspec" "$tplan" --ac "$tissue" "$tspec"
assert_ac_usage 'AC 대조: 인자 부족(본문만) 격추'            --ac "$tissue"
assert_ac_usage 'AC 대조: 인자 없음 격추'                    --ac
assert_ac_usage 'AC 대조: 읽을 수 없는 본문 파일 격추'       --ac "$sandbox/does-not-exist.md" "$tspec"
assert_ac_usage 'AC 대조: 읽을 수 없는 spec 파일 격추'       --ac "$tissue" "$sandbox/does-not-exist.md"

# --- --plan 관점 3 범위 (issue #130) -------------------------------------------
# 관점 3 의 AC 대비 완화·확장 점검과 관점 1 의 AC 대조 실행 지시는 감사인 절차라 조항 문장이 곧 계약이다.
# `--plan` 절 안에서 관점 범위를 번호 행으로 자르고(관점 n 행부터 다음 번호 행 앞까지), 앵커 문구마다 지운 사본과
# 관점 3 의 하위 행을 관점 4 로 옮긴 사본을 격추한다. 관점 1 은 본문을 프로세스 치환으로 받는 행을 위반으로 센다.
# 관점 1 에 임시 파일을 지우는 행이 있으면 그 뒤에 --ac 종료 코드를 돌려주는 `(exit "$rc")` 행도 있어야 한다.
# 기준의 충분성은 판정하지 않는다 (이슈 spec 의 [QD] 몫).

# check_scope_clause <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_scope_clause() {
  awk '
    /^### `--plan`$/ { f = 1; next } f && /^### / { f = 0 }
    f && /^[0-9]+\. / { p = 0 }
    f && /^1\. \*\*추적성\*\* / { p = 1 }
    f && /^3\. \*\*범위\*\* / { p = 3; n3++ }
    p == 1 { a1 = a1 "\n" $0 }
    p == 3 { a3 = a3 "\n" $0 }
    END {
      if (n3 != 1) print "관점 3 행 " n3 + 0 "개 (기대 1개)"
      n = split("이슈 AC@완화@확장@발견으로 보고@AC가 없으면@이슈 본문 범위나 3-1 승인에 근거가 있으면", w, "@")
      for (k = 1; k <= n; k++) if (!index(a3, w[k])) print "관점 3에 [" w[k] "] 없음"
      n = split("\"$check_plan\" --ac @대조 불가: 이슈 본문에 AC 없음@발견으로 세지 않는다@조회가 실패하면", v, "@")
      for (k = 1; k <= n; k++) if (!index(a1, v[k])) print "관점 1에 [" v[k] "] 없음"
      if (index(a1, "<(gh issue view")) print "관점 1에 프로세스 치환 조회 행"
      if (index(a1, "rm -f \"$body\"") && !index(a1, "(exit \"$rc\")")) print "관점 1에 임시 파일 정리 뒤 --ac 종료 코드 반환 없음"
    }
  ' "$1"
}

i=0
for w in '이슈 AC' '완화' '확장' '발견으로 보고' 'AC가 없으면' '이슈 본문 범위나 3-1 승인에 근거가 있으면'; do
  i=$((i + 1)); drop_literal "$SKILL" "$w" > "$sandbox/sc-drop-$i.md"
done
awk '{ print } /^3\. \*\*범위\*\* / { print }' "$SKILL" > "$sandbox/sc-dup.md"
awk '/^3\. \*\*범위\*\* / { print; m = 1; next } m && /^4\. / { print; printf "%s", held; m = 0; next } m { held = held $0 "\n"; next } { print }' \
  "$SKILL" > "$sandbox/sc-moved.md"
awk '!index($0, "\"$check_plan\" --ac ")' "$SKILL" > "$sandbox/sc-no-ac-cmd.md"
drop_literal "$SKILL" '대조 불가: 이슈 본문에 AC 없음' > "$sandbox/sc-no-noac.md"
awk '!index($0, "조회가 실패하면")' "$SKILL" > "$sandbox/sc-no-fetchfail.md"
psub='     "$check_plan" --ac <(gh issue view 1 --json body -q .body) spec.md'
awk -v l="$psub" '{ print } index($0, "\"$check_plan\" --ac ") { print l }' "$SKILL" > "$sandbox/sc-psub.md"
awk '!index($0, "(exit \"$rc\")")' "$SKILL" > "$sandbox/sc-no-rc.md"

assert_clause check_scope_clause "$SKILL"                    pass '관점 3 범위: 실제 SKILL.md 통과'
assert_clause check_scope_clause "$sandbox/sc-drop-1.md"     fail '관점 3 범위: 관점 3의 이슈 AC 문구 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-drop-2.md"     fail '관점 3 범위: 관점 3의 완화 문구 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-drop-3.md"     fail '관점 3 범위: 관점 3의 확장 문구 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-drop-4.md"     fail '관점 3 범위: 관점 3의 발견으로 보고 문구 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-drop-5.md"     fail '관점 3 범위: 관점 3의 AC 없는 이슈 처리 문구 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-drop-6.md"     fail '관점 3 범위: 관점 3의 AC 없음 항목 확장 제외 조건 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-dup.md"        fail '관점 3 범위: 관점 3 행 중복 격추'
assert_clause check_scope_clause "$sandbox/sc-moved.md"      fail '관점 3 범위: 관점 3 하위 행의 관점 4 이동 격추'
assert_clause check_scope_clause "$sandbox/sc-no-ac-cmd.md"  fail '관점 3 범위: 관점 1의 --ac 명령 행 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-no-noac.md"    fail '관점 3 범위: 관점 1의 대조 불가 출력 설명 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-no-fetchfail.md" fail '관점 3 범위: 관점 1의 조회 실패 문장 삭제 격추'
assert_clause check_scope_clause "$sandbox/sc-psub.md"       fail '관점 3 범위: 관점 1의 프로세스 치환 조회 행 추가 격추'
assert_clause check_scope_clause "$sandbox/sc-no-rc.md"      fail '관점 3 범위: 관점 1의 임시 파일 정리 뒤 종료 코드 반환 삭제 격추'

# --- doc 카테고리 표 (issue #118) -----------------------------------------------
# SSoT 선언이 `원본 문서`일 때 쓰는 doc 카테고리 세트는 git-review 원본의 사본이고 이름·순서가
# 리포트 템플릿 행과 집계 줄을 정한다. 확정 이름 7개를 리터럴로 두고(스킬 독립성, ADR 0002) 첫 열을
# 전수 대조한다. 행 수만 보면 이름 오기·순서 교환이 통과하므로 두 변형도 격추한다.

DOC_CATEGORIES='내용 정확성
구조 정합
모순·누락
보안·민감정보
가독성·일관성
최신성
근거 검증'

# doc_category_names <파일> → `| doc 카테고리 |` 표의 첫 열을 한 줄씩
doc_category_names() {
  awk '/^\| doc 카테고리 \|/ { f = 1; next }
       f && /^\|[- |]+\|[[:space:]]*$/ { next }
       f && /^\|/ { split($0, a, "|"); gsub(/^ +| +$/, "", a[2]); print a[2]; next }
       f { exit }' "$1"
}

# assert_doc_categories <파일> <기대: pass|fail> <설명>
assert_doc_categories() {
  local got
  got="$(doc_category_names "$1")"
  case "$2" in
    pass) if [ "$got" = "$DOC_CATEGORIES" ]; then ok "$3"; else ng "$3 (실제 [$(printf '%s' "$got" | tr '\n' ',')])"; fi ;;
    fail) if [ "$got" != "$DOC_CATEGORIES" ]; then ok "$3"; else ng "$3 (확정 이름·순서와 같게 읽힘)"; fi ;;
  esac
}

awk 'index($0, "| 최신성 |") != 1' "$SKILL" > "$sandbox/doc-drop-row.md"
awk 'index($0, "| 구조 정합 |") == 1 { $0 = "| 아키텍처 |" substr($0, length("| 구조 정합 |") + 1) } { print }' \
  "$SKILL" > "$sandbox/doc-code-name.md"
awk 'index($0, "| 모순·누락 |") == 1 { held = $0; next }
     index($0, "| 보안·민감정보 |") == 1 { print; print held; next }
     { print }' "$SKILL" > "$sandbox/doc-swap.md"

assert_doc_categories "$SKILL"                     pass 'doc 카테고리 표: 확정 이름·순서 7개 통과'
assert_doc_categories "$sandbox/doc-drop-row.md"   fail 'doc 카테고리 표: 행 삭제 격추'
assert_doc_categories "$sandbox/doc-code-name.md"  fail 'doc 카테고리 표: 행 수 유지 이름 오기(구조 정합→아키텍처) 격추'
assert_doc_categories "$sandbox/doc-swap.md"       fail 'doc 카테고리 표: 행 수 유지 순서 교환(모순·누락↔보안·민감정보) 격추'

# 표 앞의 분기 문장이 선언에 따라 어느 표를 쓸지 정한다. 위 표 검사는 첫 열만 보므로 분기 문장을 지우거나
# 두 조건을 맞바꿔도 통과한다 (#118 최종 감사 F-1). 2단계 집계 줄 안내도 `원본 문서`·`doc 카테고리`를 함께 담아
# 낱말 대조로는 분기 문장 삭제를 놓치므로, 분기 문장을 정확히 1행으로 잡아 두 조건을 대조한다.

# doc_branch_violations <파일> — 어긋난 조건을 1행씩 출력한다. 무출력이면 통과.
doc_branch_violations() {
  local rows
  rows="$(grep -F '이면 아래 doc 카테고리 세트' "$1")"
  [ "$(printf '%s' "$rows" | grep -c .)" -eq 1 ] || { echo '분기 문장 1행'; return; }
  printf '%s\n' "$rows" | grep -qF '`원본 문서`이면 아래 doc 카테고리 세트' || echo 'doc 세트 조건'
  printf '%s\n' "$rows" | grep -qF '`소스 코드`이거나 선언이 없으면 위 표를 ' || echo '코드 표 조건'
}

# assert_doc_branch <파일> <기대: pass|fail> <설명>
assert_doc_branch() {
  local out
  out="$(doc_branch_violations "$1")"
  case "$2" in
    pass) if [ -z "$out" ]; then ok "$3"; else ng "$3 (위반 [$(printf '%s' "$out" | tr '\n' ',')])"; fi ;;
    fail) if [ -n "$out" ]; then ok "$3"; else ng "$3 (분기 문장이 그대로 읽힘)"; fi ;;
  esac
}

awk 'index($0, "이면 아래 doc 카테고리 세트") == 0' "$SKILL" > "$sandbox/doc-branch-drop.md"
awk 'index($0, "이면 아래 doc 카테고리 세트") { gsub(/`원본 문서`/, "@@"); gsub(/`소스 코드`/, "`원본 문서`"); gsub(/@@/, "`소스 코드`") } { print }' \
  "$SKILL" > "$sandbox/doc-branch-swap.md"

assert_doc_branch "$SKILL"                       pass 'doc 카테고리 분기 문장: 원본 문서·소스 코드 두 조건 통과'
assert_doc_branch "$sandbox/doc-branch-drop.md"  fail 'doc 카테고리 분기 문장: 행 삭제 격추'
assert_doc_branch "$sandbox/doc-branch-swap.md"  fail 'doc 카테고리 분기 문장: 두 조건 맞바꿈 격추'

# --- 판정 시점 관점 (issue #156) ---------------------------------------------------
# 계획 감사 관점 2 `테스트 계획`이 운영 배포 뒤에만 판정되는 AC와 줄을 발견으로 적는다(AC5).
# `--plan` 절 안에서 관점 2 범위(관점 2 행부터 다음 번호 행 앞까지)를 자르고, 그 범위의 `판정 시점` 항목 행이
# 정확히 1개이며 앵커 문구를 모두 담는지 본다. 관점 3이나 최종 감사 관점으로 옮긴 항목은 세지 않는다.
# 기준의 충분성은 판정하지 않는다 (이슈 spec 의 [QD] 몫).

TV_PHRASES=('운영 배포 뒤에만 판정되는 AC와 줄을 발견으로 적는다'
            '운영 환경에 배포되어야 볼 수 있거나 운영 데이터·운영 트래픽이 있어야 판정할 수 있다')
# 조건 구절: 옮길 대상과 두 번 세지 않는 범위 (issue-0156 plan `설계 결정` `구절 목록의 기준`)
TV_PHRASES_COND=('그런 AC와 줄은 이슈 본문의 `## 배포 후 확인`으로 옮길 대상이다' '같은 결함을 관점 3의 완화로 두 번 세지 않는다')

# timing_view <파일> → `--plan` 관점 2 범위
timing_view() {
  awk '/^### `--plan`$/ { f = 1; next } f && /^### / { f = 0 }
       f && /^[0-9]+\. / { p = ($0 ~ /^2\. \*\*테스트 계획\*\*/) }
       f && p' "$1"
}

# check_timing_view <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_timing_view() {
  local v n w
  v="$(timing_view "$1")"
  n="$(printf '%s\n' "$v" | grep -c '^   - \*\*판정 시점\*\*: ')"
  [ "$n" -eq 1 ] || echo "관점 2의 판정 시점 항목 ${n}개 (기대 1개)"
  for w in "${TV_PHRASES[@]}" "${TV_PHRASES_COND[@]}"; do
    printf '%s\n' "$v" | grep '^   - \*\*판정 시점\*\*: ' | grep -F -- "$w" > /dev/null || echo "관점 2 판정 시점 항목에 [$w] 없음"
  done
}

# tv_move <앵커 정규식> → 판정 시점 항목 행을 앵커 행 앞으로 옮긴 사본을 표준 출력으로
# 앵커가 항목보다 앞에 있을 수 있어(최종 감사 관점) 항목 행을 먼저 읽어 둔다.
tv_move() {
  H="$(grep '^   - \*\*판정 시점\*\*: ' "$SKILL")" \
    awk -v a="$1" 'BEGIN { h = ENVIRON["H"] } /^   - \*\*판정 시점\*\*: / { next } h != "" && !d && $0 ~ a { print h; d = 1 } { print }' "$SKILL"
}

awk '!/^   - \*\*판정 시점\*\*: /' "$SKILL" > "$sandbox/tv-no-item.md"
changed "$SKILL" "$sandbox/tv-no-item.md" '판정 시점 항목 삭제'
drop_literal "$SKILL" "${TV_PHRASES[0]}" > "$sandbox/tv-drop-1.md"
changed "$SKILL" "$sandbox/tv-drop-1.md" '판정 시점 발견 문구 삭제'
drop_literal "$SKILL" "${TV_PHRASES[1]}" > "$sandbox/tv-drop-2.md"
changed "$SKILL" "$sandbox/tv-drop-2.md" '판정 시점 운영 의존 정의 삭제'
tv_move '^4\. \*\*모호성\*\*' > "$sandbox/tv-to-v3.md"
changed "$SKILL" "$sandbox/tv-to-v3.md" '판정 시점 항목의 관점 3 이동'
tv_move '^5\. \*\*누락된 검증\*\*' > "$sandbox/tv-to-final.md"
changed "$SKILL" "$sandbox/tv-to-final.md" '판정 시점 항목의 최종 감사 관점 이동'

assert_clause check_timing_view "$SKILL"                    pass '판정 시점 관점: 실제 SKILL.md 통과'
assert_clause check_timing_view "$sandbox/tv-no-item.md"    fail '판정 시점 관점: 항목 삭제 격추'
assert_clause check_timing_view "$sandbox/tv-drop-1.md"     fail '판정 시점 관점: 발견 문구 삭제 격추'
assert_clause check_timing_view "$sandbox/tv-drop-2.md"     fail '판정 시점 관점: 운영 의존 정의 삭제 격추'
assert_clause check_timing_view "$sandbox/tv-to-v3.md"      fail '판정 시점 관점: 관점 3 범위 이동 격추'
assert_clause check_timing_view "$sandbox/tv-to-final.md"   fail '판정 시점 관점: 최종 감사 관점 이동 격추'
i=0
for w in "${TV_PHRASES_COND[@]}"; do
  i=$((i + 1))
  drop_literal "$SKILL" "$w" > "$sandbox/tv-cond-$i.md"
  changed "$SKILL" "$sandbox/tv-cond-$i.md" "판정 시점 조건 [$w] 삭제"
  assert_clause check_timing_view "$sandbox/tv-cond-$i.md" fail "판정 시점 관점: 조건 [$w] 삭제 격추"
done

# --- 판정 수단 결정의 감사 기준 (issue #167) ------------------------------------------
# 관점 5와 계획 관점 2는 spec의 `판정 수단(사용자 결정)` 행을 기준으로 보고(AC8), 계획 관점 5는 결정이나 AC가 요구하지 않는
# `테스트 계획` 줄과 포함 항목에 대응하지 않는 AC를 과잉 설계로 본다(AC9). 문구 행은 위 `AUDIT_CLAUSES` 끝에 있고,
# 여기서는 계획 관점 5의 문구를 관점 4 행으로 옮긴 사본을 격추한다.
PO5_PHRASES='판정 수단 결정이나 AC가 요구하지 않는 `테스트 계획` 줄
이슈 본문의 포함 항목에 대응하지 않는 AC
관점 3이 확장으로 적은 결함은 다시 세지 않는다'
cp "$SKILL" "$sandbox/po5.md"
while IFS= read -r w; do
  W="$w" awk 'BEGIN { w = ENVIRON["W"] }
    index($0, "5. **과잉 설계**") == 1 && (i = index($0, w)) { $0 = substr($0, 1, i - 1) substr($0, i + length(w)); moved = 1 }
    { line[NR] = $0 }
    END { for (n = 1; n <= NR; n++) { if (moved && index(line[n], "4. **모호성**") == 1) line[n] = line[n] " " w; print line[n] } }' \
    "$sandbox/po5.md" > "$sandbox/po5-next.md"
  mv "$sandbox/po5-next.md" "$sandbox/po5.md"
done <<EOF
$PO5_PHRASES
EOF
changed "$SKILL" "$sandbox/po5.md" '계획 관점 5 문구 이동'
assert_clause check_audit_clause "$sandbox/po5.md" fail '새 구조 감사 조항: 계획 관점 5 문구의 관점 4 이동 격추'

# --- 스펙 결속 (issue #170) -----------------------------------------------------------
# 두 감사는 2단계 발견마다 결속된 번호나 `없음`을 적는다(AC1·AC2). issue-work `--response`가 이 칸으로 중간(MEDIUM) 발견의
# 기본값을 정하므로, 결속의 뜻과 판단이 서지 않을 때의 처리가 빠지면 같은 발견의 처리 방향이 감사마다 갈린다.
# 문구는 서술어 끝까지 적어 허용으로 약화한 문장을 통과시키지 않는다.

# clause_misses <자리 함수> <자리@문구 목록> <파일> → 그 자리에 없는 문구를 한 줄씩 출력
clause_misses() {
  local parts p w
  parts="$("$1" "$3")"
  while IFS='@' read -r p w; do
    printf '%s\n' "$parts" | P="$p" W="$w" LC_ALL=C awk -F'\t' 'BEGIN { p = ENVIRON["P"]; w = ENVIRON["W"] } $1 == p && index($0, w) { f = 1 } END { exit !f }' \
      || echo "${p}에 [${w}] 없음"
  done <<< "$2"
}

# drop_clauses <검사 함수> <자리@문구 목록> <라벨> → 문구를 하나씩 지운 사본에서 바로 그 위반이 나오는지 본다
drop_clauses() {
  local p w out i=0
  while IFS='@' read -r p w; do
    i=$((i + 1))
    drop_literal "$SKILL" "$w" > "$sandbox/dcl.md"
    out="$("$1" "$sandbox/dcl.md")"
    if grep -qF -- "$w" "$SKILL" && grep -qxF -- "${p}에 [${w}] 없음" <<< "$out"; then
      ok "$3: ${p} 문구(${i}번) 삭제 격추"
    else
      ng "$3: ${p} 문구(${i}번) 삭제 격추 — [${w}]"
    fi
  done <<< "$2"
}

BIND_CLAUSES='스펙 결속@2단계 발견마다 결속된 spec의 R·AC·D 번호나 `없음`을 적는다
스펙 결속@번호가 여러 개면 `, `로 잇는다
스펙 결속@spec 파일 없이 이슈 본문으로 감사하면 본문의 포함 항목, AC, `정한 것`을 결속 대상으로 본다
스펙 결속@본문의 AC는 AC 번호로 적는다
스펙 결속@번호가 없는 포함 항목과 `정한 것`은 이슈 본문의 문장을 인용한다
스펙 결속@인용한 문장은 번호와 같게 본다
스펙 결속@발견을 고치지 않으면 그 번호가 요구한 결과가 성립하지 않거나, 그 결과를 판정할 수 없거나, 그 결정과 어긋나는 경우다
스펙 결속@같은 파일이나 같은 기능을 다룬다는 이유만으로는 결속으로 보지 않는다
스펙 결속@판단이 서지 않으면 `없음` 대신 관련된 번호를 적는다
스펙 결속@영향 축·발생확률 축의 판정과 등급을 바꾸지 않는다
계획 감사@스펙 결속의 대상은 이슈 본문의 포함 항목, AC, `정한 것`이다
계획 감사@AC는 AC 번호로 적는다
계획 감사@포함 항목과 `정한 것`은 그것을 옮긴 spec의 R·D 번호로 적는다
계획 감사@spec에 옮겨지지 않은 항목은 이슈 본문의 문장을 인용한다
계획 감사@결속된 항목이 없으면 `없음`을 적는다'

# bind_parts <파일> → `<자리>\t<행>`
bind_parts() {
  awk '
    function put(p) { print p "\t" $0 }
    /^## /   { h3 = ""; h4 = ""; it = ""; pl = "" }
    /^### /  { h3 = $0; h4 = ""; it = ""; pl = "" }
    /^#### / { h4 = $0; it = "" }
    /^\*\*/  { pl = $0; it = "" }
    /^- \*\*/ || /^[0-9]+\. / { it = $0 }
    h3 ~ /^### 2단계: 비판적 검증/ && h4 == "#### 발견 기록 규칙" && it ~ /^- \*\*스펙 결속\*\*/ { put("스펙 결속") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*2단계 / && it == "" { put("계획 감사") }
  ' "$1"
}

# rule_line <파일> <항목 머리> → 발견 기록 규칙에서 그 항목이 놓인 행 번호 (없으면 빈 값)
rule_line() {
  W="$2" awk 'BEGIN { w = ENVIRON["W"] } /^##/ { f = ($0 == "#### 발견 기록 규칙") } f && index($0, w) == 1 { print NR; exit }' "$1"
}

# rule_order <파일> <항목 머리…> → 발견 기록 규칙의 항목이 적은 순서대로 놓이지 않았으면 위반을 출력
rule_order() {
  local f="$1" prev=0 n h
  shift
  for h in "$@"; do
    n="$(rule_line "$f" "$h")"
    if [ -z "$n" ]; then echo "발견 기록 규칙에 [$h] 항목 없음"; return; fi
    if [ "$n" -le "$prev" ]; then echo "발견 기록 규칙의 [$h] 순서 아님"; return; fi
    prev="$n"
  done
}

# move_rule <항목 머리> <앵커 행 머리> → 발견 기록 규칙의 항목을 앵커 행 앞으로 옮긴 사본을 표준 출력으로
move_rule() {
  W="$1" A="$2" awk 'BEGIN { w = ENVIRON["W"]; a = ENVIRON["A"] }
    { line[NR] = $0 }
    index($0, w) == 1 { m = 1; held = held $0 "\n"; cut[NR] = 1; next }
    m && /^  / { held = held $0 "\n"; cut[NR] = 1; next }
    { m = 0 }
    END { for (n = 1; n <= NR; n++) { if (!d && !cut[n] && index(line[n], a) == 1) { printf "%s", held; d = 1 } if (!cut[n]) print line[n] } }' "$SKILL"
}

# check_binding <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_binding() {
  clause_misses bind_parts "$BIND_CLAUSES" "$1"
  rule_order "$1" '- **기등재 대조' '- **스펙 결속**' '- **발견 번호 계승**'
}

assert_clause check_binding "$SKILL" pass '스펙 결속: 실제 SKILL.md 통과'
drop_clauses check_binding "$BIND_CLAUSES" '스펙 결속'
move_rule '- **스펙 결속**' '- **계보 표기**' > "$sandbox/bd.md"
changed "$SKILL" "$sandbox/bd.md" '스펙 결속 항목의 발견 번호 계승 뒤 이동'
assert_clause check_binding "$sandbox/bd.md" fail '스펙 결속: 항목의 발견 번호 계승 뒤 이동 격추'
move_rule '- **스펙 결속**' '#### 상태 산출' > "$sandbox/bd.md"
changed "$SKILL" "$sandbox/bd.md" '스펙 결속 항목의 3단계 이동'
assert_clause check_binding "$sandbox/bd.md" fail '스펙 결속: 항목의 3단계 이동 격추'
awk '/^스펙 결속의 대상은 / { held = $0; next } /^\*\*결과 기록\*\*/ && held { print held; print "" } { print }' "$SKILL" > "$sandbox/bd.md"
changed "$SKILL" "$sandbox/bd.md" '스펙 결속: 계획 감사 조항의 결과 기록 이동'
assert_clause check_binding "$sandbox/bd.md" fail '스펙 결속: 계획 감사 조항의 결과 기록 이동 격추'

# check_binding_report <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_binding_report() {
  LC_ALL=C awk '
    /^## / { s = $0 } /^### / { h = $0 } /^#### / { h = $0 }
    s !~ /^## 2단계: 비판적 검증/ { next }
    h == "### 발견 사항" && $0 == "| # | 위험도 | 영향 | 발생확률 | 카테고리 | 스펙 결속 | 계보 | 설명 | 관련 파일 |" { t++; cols = gsub(/\|/, "|") }
    h == "### 발견 사항" && /^\|-/ { sep = gsub(/\|/, "|") }
    h == "### 발견 사항" && /^\| F-<번호> / { row = gsub(/\|/, "|") }
    h == "### 발견 사항" && /^<!-- 스펙 결속: 최종 감사는 결속된 R·AC·D 번호나 `없음`, 계획 감사는 결속된 이슈 본문 항목이나 `없음`을 적는다/ { c++; if (index($0, "최종 감사도 spec 파일 없이 이슈 본문으로 감사하면 번호가 없는 항목은 이슈 본문의 문장을 인용한다")) q++ }
    h ~ /^#### F-<번호>: / && /^- \*\*/ { if ($0 ~ /^- \*\*스펙 결속\*\*:/) { d++; dl = ++n } else { ++n; if ($0 ~ /^- \*\*계보\*\*:/) gl = n } }
    END {
      if (t != 1) print "발견 사항 표 머리 " t + 0 "개 (기대 1개)"
      if (cols != sep || cols != row) print "발견 사항 표의 칸 수가 머리·구분선·예시 행에서 다름"
      if (c != 1) print "스펙 결속 값 주석 " c + 0 "개 (기대 1개)"
      if (q != 1) print "스펙 결속 값 주석의 문장 인용 안내 " q + 0 "개 (기대 1개)"
      if (d != 1) print "상세 분석의 스펙 결속 줄 " d + 0 "개 (기대 1개)"
      if (dl + 1 != gl) print "상세 분석의 스펙 결속 줄이 계보 줄 바로 앞이 아님"
    }
  ' "$1"
}

assert_clause check_binding_report "$REPORT_TPL" pass '스펙 결속: 실제 리포트 템플릿 통과'
swap "$REPORT_TPL" "$sandbox/br.md" ' 스펙 결속 | 계보 |' ' 계보 |'
assert_clause check_binding_report "$sandbox/br.md" fail '스펙 결속: 리포트 템플릿의 표 칸 삭제 격추'
awk '!/^<!-- 스펙 결속: /' "$REPORT_TPL" > "$sandbox/br.md"
changed "$REPORT_TPL" "$sandbox/br.md" '스펙 결속 값 주석 삭제'
assert_clause check_binding_report "$sandbox/br.md" fail '스펙 결속: 리포트 템플릿의 값 주석 삭제 격추'
swap "$REPORT_TPL" "$sandbox/br.md" ' 최종 감사도 spec 파일 없이 이슈 본문으로 감사하면 번호가 없는 항목은 이슈 본문의 문장을 인용한다.' ''
assert_clause check_binding_report "$sandbox/br.md" fail '스펙 결속: 리포트 템플릿의 문장 인용 안내 삭제 격추'
awk '!/^- \*\*스펙 결속\*\*:/' "$REPORT_TPL" > "$sandbox/br.md"
changed "$REPORT_TPL" "$sandbox/br.md" '상세 분석의 스펙 결속 줄 삭제'
assert_clause check_binding_report "$sandbox/br.md" fail '스펙 결속: 리포트 템플릿의 상세 줄 삭제 격추'
awk '/^- \*\*스펙 결속\*\*:/ { held = $0; next } { print } /^### 이전 발견 추적$/ { print held }' "$REPORT_TPL" > "$sandbox/br.md"
changed "$REPORT_TPL" "$sandbox/br.md" '상세 분석의 스펙 결속 줄 이동'
assert_clause check_binding_report "$sandbox/br.md" fail '스펙 결속: 리포트 템플릿의 상세 줄 이동 격추'

# --- 변경 전부터 있던 결함 (issue #170) -----------------------------------------------
# 최종 감사는 변경 전부터 있던 결함을 별도 섹션에 적고 건수·상태·판정에 넣지 않는다(AC5). 정의는 git-review 가 원본이라
# 두 파일에 같이 있어야 하는 구절을 대조한다. 스킬마다 어미가 달라 구절은 어미 앞까지 적는다.
# 스펙에 결속된 결함과 이전 발견·원장 항목을 이어받은 결함까지 빼면 이슈가 고치기로 한 결함이 판정에서 사라진다.
PRE_CLAUSES='발견 기록@변경 전에도 같은 결함이 있었고, 이번 변경이 그 결함에 닿는 경로를 새로 만들거나 넓히지 않은 경우다
발견 기록@결함이 있는 줄이 diff의 추가·수정 줄이 아니면 변경 전부터 있던 것으로 본다
발견 기록@변경 전부터 있었는지는 이슈의 구현 diff 전체로 보고, 지난 감사 뒤의 diff로 보지 않는다
발견 기록@`git-review/SKILL.md` `### 변경 전부터 있던 결함`의 사본이다
발견 기록@추가 줄이어도 내용 변경 없이 옮기기만 한 줄은 추가 줄로 보지 않는다
발견 기록@이번 변경이 결함을 드러내거나 악화시키면 일반 발견으로 올린다
발견 기록@어느 쪽인지 판단이 서지 않을 때도 일반 발견으로 올린다
발견 기록@스펙 결속이 `없음`이 아닌 결함은 일반 발견으로 올린다
발견 기록@계보가 `신규`가 아닌 결함(이전 발견의 잔여·재발, 원장 항목의 재제기·재발)도 일반 발견으로 올린다
발견 기록@리포트의 `## 변경 전부터 있던 결함` 섹션에 적고 카테고리 건수·상태·판정 산출에 넣지 않는다
발견 기록@`F-` 번호를 붙이지 않고 발견 사항 표에도 넣지 않는다
발견 기록@헬퍼로 산출하되 텍스트로만 적고 이모지를 붙이지 않는다
상태 산출@변경 전부터 있던 결함은 `--status`에 넘기는 위험도 목록에 넣지 않는다
판정 산출@변경 전부터 있던 결함은 상태 산출에 들어가지 않으므로 판정에도 들어가지 않는다
결과 기록@→ 1단계 → 2단계 → 변경 전부터 있던 결함(최종 감사만)이다
결과 기록@2단계 뒤의 `## 변경 전부터 있던 결함` 섹션에 적고, 없으면 `발견 없음` 한 줄을 둔다
출력 요약@- 변경 전부터 있던 결함: N건 (판정 산출 제외)
출력 요약@`변경 전부터 있던 결함` 줄은 최종 감사에만 둔다
계획 감사 2단계@변경 전부터 있던 결함은 구현 diff로 가리는 규칙이라 계획 감사에 적용하지 않는다
계획 감사 2단계@리포트에 `## 변경 전부터 있던 결함` 섹션과 요약 줄을 두지 않는다
계획 감사 결과 기록@대화창 요약 형식은 `변경 전부터 있던 결함` 줄을 두지 않는 점과 상세 리포트 경로만 다르다'

# git-review 원본과 이 스킬의 사본에 같이 있어야 하는 정의 구절
PRE_DEF='변경 전에도 같은 결함이 있었고, 이번 변경이 그 결함에 닿는 경로를 새로 만들거나 넓히지 않은 경우
결함이 있는 줄이 diff의 추가·수정 줄이 아니면 변경 전부터 있던 것으로
추가 줄이어도 내용 변경 없이 옮기기만 한 줄은 추가 줄로 보지 않
연속한 줄 묶음(블록)이 그대로 다른 위치로 옮겨졌고, diff의 삭제 쪽 블록에도 같은 결함이 있던 경우
추가 줄과 같은 문자열이 같은 diff의 삭제 줄에 있다는 사실은 옮긴 블록 후보를 찾는 단서로만
문자열만 같고 다른 함수·다른 문맥에 새로 쓴 줄은 추가 줄이며
변경 전 파일을 따로 읽지 않
이번 변경이 결함을 드러내거나 악화시키면 일반
어느 쪽인지 판단이 서지 않을 때도 일반
카테고리 건수·상태·판정 산출에 넣지 않
텍스트로만 적고 이모지를 붙이지 않'

# pre_parts <파일> → `<자리>\t<행>`. 출력 요약의 코드 블록에 제목 모양의 행이 있어 코드 블록 안에서는 자리를 바꾸지 않는다.
pre_parts() {
  awk '
    function put(p) { print p "\t" $0 }
    /^```/ { c = !c }
    !c && /^## /   { h2 = $0; h3 = ""; h4 = ""; it = ""; pl = "" }
    !c && /^### /  { h3 = $0; h4 = ""; it = ""; pl = "" }
    !c && /^#### / { h4 = $0; it = "" }
    !c && /^\*\*/  { pl = $0 }
    !c && /^- \*\*/ { it = $0 }
    h3 ~ /^### 2단계: 비판적 검증/ && h4 == "#### 발견 기록 규칙" && it ~ /^- \*\*변경 전부터 있던 결함 \(최종 감사\)\*\*/ { put("발견 기록") }
    h3 == "### 3단계: 결과 기록" && h4 == ""              { put("결과 기록") }
    h3 == "### 3단계: 결과 기록" && h4 == "#### 상태 산출" { put("상태 산출") }
    h3 == "### 3단계: 결과 기록" && h4 == "#### 판정 산출" { put("판정 산출") }
    h2 == "## 출력 요약 형식"                             { put("출력 요약") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*2단계 /            { put("계획 감사 2단계") }
    h3 ~ /^### `--plan`/ && pl ~ /^\*\*결과 기록\*\*/     { put("계획 감사 결과 기록") }
  ' "$1"
}

# check_preexisting <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_preexisting() {
  clause_misses pre_parts "$PRE_CLAUSES" "$1"
  rule_order "$1" '- **기등재 대조' '- **스펙 결속**' '- **변경 전부터 있던 결함 (최종 감사)**' '- **발견 번호 계승**'
}

# move_line <파일> <옮길 행 머리> <앵커 행 머리> → 행 하나를 앵커 행 앞으로 옮긴 사본을 표준 출력으로 (앵커가 뒤에 있을 때)
move_line() {
  W="$2" A="$3" awk 'BEGIN { w = ENVIRON["W"]; a = ENVIRON["A"] } !m && index($0, w) == 1 { held = $0; m = 1; next } m == 1 && index($0, a) == 1 { print held; print ""; m = 2 } { print }' "$1"
}

assert_clause check_preexisting "$SKILL" pass '변경 전 결함: 실제 SKILL.md 통과'
drop_clauses check_preexisting "$PRE_CLAUSES" '변경 전 결함'
for a in '- **스펙 결속**' '- **계보 표기**' '#### 상태 산출'; do
  move_rule '- **변경 전부터 있던 결함 (최종 감사)**' "$a" > "$sandbox/pe.md"
  changed "$SKILL" "$sandbox/pe.md" "변경 전 결함 항목의 [$a] 앞 이동"
  assert_clause check_preexisting "$sandbox/pe.md" fail "변경 전 결함: 항목의 [$a] 앞 이동 격추"
done
while IFS='@' read -r w a; do
  move_line "$SKILL" "$w" "$a" > "$sandbox/pe.md"
  changed "$SKILL" "$sandbox/pe.md" "[$w] 이동"
  assert_clause check_preexisting "$sandbox/pe.md" fail "변경 전 결함: [$w] 행의 [$a] 앞 이동 격추"
done <<'EOF'
변경 전부터 있던 결함은 `--status`에@판정 3종의 의미는
변경 전부터 있던 결함은 상태 산출에@`.ai/10_rules/writing-principles.md`가 있으면
변경 전부터 있던 결함은 구현 diff로@**결과 기록**
EOF

# def_misses <자리 본문> → 정의 구절 가운데 없는 것을 한 줄씩 출력
def_misses() {
  local w
  while IFS= read -r w; do
    case "$1" in *"$w"*) ;; *) echo "정의 구절 [$w] 없음" ;; esac
  done <<< "$PRE_DEF"
}
audit_def() { pre_parts "$1" | LC_ALL=C awk -F'\t' '$1 == "발견 기록"'; }
review_def() { LC_ALL=C awk '/^##/ { f = ($0 == "### 변경 전부터 있던 결함") } f' "$1"; }
check_audit_def() { def_misses "$(audit_def "$1")"; }
check_review_def() {
  local b
  b="$(review_def "$1")"
  def_misses "$b"
  case "$b" in *'issue-audit이 정의를 복사해 사용하므로 한쪽 변경 시 함께 동기화'*) ;; *) echo '동기화 문장 없음' ;; esac
}

assert_clause check_audit_def "$SKILL" pass '변경 전 결함: git-review 정의의 사본 통과'
if [ -f "$REVIEW_SKILL" ]; then
  assert_clause check_review_def "$REVIEW_SKILL" pass '변경 전 결함: git-review 원본의 정의와 동기화 문장 통과'
  drop_literal "$REVIEW_SKILL" 'issue-audit이 정의를 복사해 사용하므로' > "$sandbox/gr.md"
  changed "$REVIEW_SKILL" "$sandbox/gr.md" 'git-review 동기화 문장 삭제'
  assert_clause check_review_def "$sandbox/gr.md" fail '변경 전 결함: git-review 동기화 문장 삭제 격추'
fi
i=0
while IFS= read -r w; do
  i=$((i + 1))
  drop_literal "$SKILL" "$w" > "$sandbox/pd.md"
  changed "$SKILL" "$sandbox/pd.md" "사본의 정의 구절(${i}번) 삭제"
  assert_clause check_audit_def "$sandbox/pd.md" fail "변경 전 결함: 사본의 정의 구절(${i}번) 삭제 격추"
  if [ -f "$REVIEW_SKILL" ]; then
    drop_literal "$REVIEW_SKILL" "$w" > "$sandbox/gr.md"
    changed "$REVIEW_SKILL" "$sandbox/gr.md" "원본의 정의 구절(${i}번) 삭제"
    assert_clause check_review_def "$sandbox/gr.md" fail "변경 전 결함: 원본의 정의 구절(${i}번) 삭제 격추"
  fi
done <<< "$PRE_DEF"

# check_pre_report <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_pre_report() {
  LC_ALL=C awk '
    /^## / { s = $0; o = o $0 "|" }
    s == "## 요약" && $0 == "- 변경 전부터 있던 결함: N건 (판정 산출 제외)" { a++ }
    s == "## 요약" && /^<!-- 최종 감사에만 둡니다\(`--plan`은 이 줄과 맨 뒤의 `## 변경 전부터 있던 결함` 섹션을 삭제\)/ { b++ }
    s == "## 변경 전부터 있던 결함" {
      if (index($0, "카테고리 건수·상태·판정 산출에 넣지 않습니다")) c++
      if (index($0, "이모지를 붙이지 않습니다")) e++
      if (index($0, "없으면 \"발견 없음\" 한 줄만 둡니다")) n++
      if ($0 == "**<등급> <제목>**") t++
      if ($0 == "<summary>근거 펼치기</summary>") g++
      if (/F-</) f++
    }
    END {
      if (o != "## 종합 의견|## 요약|## 1단계: 적합성 검증 (Compliance Check)|## 2단계: 비판적 검증 (Critical Review)|## 변경 전부터 있던 결함|") print "## 제목이 고정한 5개·순서와 다름 [" o "]"
      if (a != 1) print "요약의 변경 전부터 있던 결함 줄 " a + 0 "개 (기대 1개)"
      if (b != 1) print "요약 줄의 --plan 삭제 안내 " b + 0 "개 (기대 1개)"
      if (c != 1) print "섹션의 산출 제외 안내 " c + 0 "개 (기대 1개)"
      if (e != 1) print "섹션의 이모지 미표기 안내 " e + 0 "개 (기대 1개)"
      if (n != 1) print "섹션의 발견 없음 안내 " n + 0 "개 (기대 1개)"
      if (t != 1) print "섹션의 등급·제목 줄 " t + 0 "개 (기대 1개)"
      if (g != 1) print "섹션의 근거 접기 " g + 0 "개 (기대 1개)"
      if (f) print "섹션에 F- 번호 " f "개"
    }
  ' "$1"
}

assert_clause check_pre_report "$REPORT_TPL" pass '변경 전 결함: 실제 리포트 템플릿 통과'
for w in '- 변경 전부터 있던 결함: N건 (판정 산출 제외)' '맨 뒤의 `## 변경 전부터 있던 결함` 섹션을 삭제' '카테고리 건수·상태·판정 산출에 넣지 않습니다' '이모지를 붙이지 않습니다' '없으면 "발견 없음" 한 줄만 둡니다' '**<등급> <제목>**' '<summary>근거 펼치기</summary>'; do
  drop_literal "$REPORT_TPL" "$w" > "$sandbox/pr.md"
  changed "$REPORT_TPL" "$sandbox/pr.md" "$w"
  assert_clause check_pre_report "$sandbox/pr.md" fail "변경 전 결함: 리포트 템플릿의 [${w}] 삭제 격추"
done
drop "$REPORT_TPL" "$sandbox/pr.md" '## 변경 전부터 있던 결함'
assert_clause check_pre_report "$sandbox/pr.md" fail '변경 전 결함: 리포트 템플릿의 섹션 제목 삭제 격추'
LC_ALL=C awk '$0 == "## 변경 전부터 있던 결함" { m = 1 } m { held = held $0 "\n"; next } { line[++n] = $0 } END { for (k = 1; k <= n; k++) { if (line[k] ~ /^## 1단계: /) printf "%s", held; print line[k] } }' "$REPORT_TPL" > "$sandbox/pr.md"
changed "$REPORT_TPL" "$sandbox/pr.md" '리포트 템플릿 섹션의 1단계 앞 이동'
assert_clause check_pre_report "$sandbox/pr.md" fail '변경 전 결함: 리포트 템플릿 섹션의 1단계 앞 이동 격추'
move_line "$REPORT_TPL" '- 변경 전부터 있던 결함: N건' '### 발견 사항' > "$sandbox/pr.md"
changed "$REPORT_TPL" "$sandbox/pr.md" '리포트 템플릿 요약 줄의 2단계 이동'
assert_clause check_pre_report "$sandbox/pr.md" fail '변경 전 결함: 리포트 템플릿 요약 줄의 2단계 이동 격추'
swap "$REPORT_TPL" "$sandbox/pr.md" '**<등급> <제목>**' '**F-<번호> <등급> <제목>**'
assert_clause check_pre_report "$sandbox/pr.md" fail '변경 전 결함: 리포트 템플릿 섹션의 F- 번호 부여 격추'

# --- 중간(MEDIUM)의 결속 조건 (issue #170) ---------------------------------------------
# 처리 기준 표가 원본이고 `--treatment`와 issue-work `--response`가 이 조건을 따른다(AC3). 표와 헬퍼 출력의 일치는 위
# `등급별 처리`가 보고, 여기서는 조건의 문구와 묶음 승인을 함께 적은 자리를 본다.
TREAT_MEDIUM='스펙 결속이 `없음`이면 원장(`.ai/70_ledger/`) 이관, 그 밖은 `--response` 승인 게이트에서 사용자 판단'
TREAT_CLAUSES="중간 행@$TREAT_MEDIUM
처리 기준@등급과 스펙 결속은 \`issue-work\` \`--response\` 승인 게이트의 **기본 제시값**을 정할 뿐이며
처리 기준@실행은 여전히 항목별 승인이나 묶음 승인 뒤다
판정 산출@\`issue-work\` \`--response\`의 항목별 승인이나 묶음 승인이 정한다"

# treat_parts <파일> → `<자리>\t<행>`
treat_parts() {
  awk '
    /^##/ { h = $0 }
    h == "#### 등급별 기본 처리 기준" { print "처리 기준\t" $0 }
    h == "#### 등급별 기본 처리 기준" && /^\| 중간\(MEDIUM\) \|/ { print "중간 행\t" $0 }
    h == "#### 판정 산출" { print "판정 산출\t" $0 }
  ' "$1"
}
check_treat() { clause_misses treat_parts "$TREAT_CLAUSES" "$1"; }

assert_clause check_treat "$SKILL" pass '등급별 처리: 중간(MEDIUM)의 결속 조건, 실제 SKILL.md 통과'
drop_clauses check_treat "$TREAT_CLAUSES" '등급별 처리: 중간(MEDIUM)의 결속 조건'
got="$("$CLASSIFY" --treatment '중간(MEDIUM)' 2>&1)"
if [ "$got" = "$TREAT_MEDIUM" ]; then
  ok '등급별 처리: 중간(MEDIUM)의 결속 조건, --treatment 출력'
else
  ng "등급별 처리: 중간(MEDIUM)의 결속 조건, --treatment 출력 [$got]"
fi

# --- 감사 대상 선택과 감사 생략 표시 (issue #178) ---------------------------------------
# 감사는 고른 대상만 받는다(AC13). 수행 여부를 정하는 시점과 감사별 벤더 조건이 issue-work `## 진행 방식`과 어긋나면
# 시작할 때 정한 감사를 다시 묻거나 같은 벤더로 감사하게 된다. 자리는 위 audit_parts 로 자른다.
PICK_CLAUSES='관련 skill@두 감사의 수행 여부는 사용자가 감사마다 따로 정하므로 한쪽만 받는 이슈도 있습니다
관련 skill@issue-work `## 진행 방식`의 시작 선택에서 정하고, 그때 정하지 않은 감사는 해당 검증 단계에서 정합니다
관련 skill@(계획 감사는 "새 이슈 시작 시" 5단계, 최종 감사는 `### 구현 검증`)
관련 skill@최종 감사는 구현 모델과, 계획 감사는 계획 모델과 **다른 벤더 모델**
관련 skill@구현에 여러 벤더가 관여했으면 최종 감사는 그 벤더 모두와 다른 벤더 모델로 합니다
계획 시점@이슈마다 사용자가 수행 여부를 정하며(issue-work `## 진행 방식`의 시작 선택이나 "새 이슈 시작 시" 5단계)
계획 시점@계획 모델(spec·plan을 쓴 모델)과 **다른 벤더** 모델로 **사용자가 직접** 실행한다'
PICK_OLD='계획 감사는 issue-work가 수행 여부를 질의하며'

# 작업 문서가 없거나 감사를 생략한 사실을 통과로 읽지 않는다(AC16). 문서 없는 이슈는 이슈 본문의 AC를 구현에 직접 대조한다.
SKIP_CLAUSES='0단계 1항@파일이 없으면 GitHub Issue 본문을 직접 읽어 스펙으로 사용한다
0단계 1항@본문의 AC를 구현에 직접 대조하고
0단계 1항@결정 사항 대조와 2단계 관점 5의 `순서와 기록` 확인은 하지 않는다
0단계 1항@리포트 `스펙 출처` 줄에 작업 문서가 없다는 사실과 하지 않은 두 가지를 적는다
0단계 1항@1단계의 `줄이 없는 AC` 규칙을 적용하지 않고, 구현에서 확인할 수 없는 AC만 판정 불가(N/A)로 둔다
0단계 1항@문서가 없다는 이유로 충족으로 적지 않는다
DoD 대조@summary의 `생략`과 `확인` 칸의 `자체 검증`·`위임 실행` 기록은 충족 근거로 쓰지 않는다
DoD 대조@감사를 생략한 기록을 감사 통과로 보지 않는다
DoD 대조@이런 기록이 있는 `[D]` 줄도 다시 실행해 판정한다
계획 입력@spec이나 plan이 없으면 감사를 시작하지 않고 없는 파일을 사용자에게 알린다
계획 입력@이때 통과 판정을 내지 않는다'

# check_audit_pick <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_audit_pick() {
  clause_misses audit_parts "$PICK_CLAUSES" "$1"
  if grep -qF -- "$PICK_OLD" "$1"; then echo "옛 문구 [${PICK_OLD}] 남음"; fi
}

# check_audit_skip <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_audit_skip() {
  local w n
  clause_misses audit_parts "$SKIP_CLAUSES" "$1"
  for w in '   - **작업 문서가 없는 이슈**: ' '   - **생략·자체 검증 기록**: '; do
    n="$(W="$w" awk 'BEGIN { w = ENVIRON["W"] } index($0, w) == 1 { n++ } END { print n + 0 }' "$1")"
    [ "$n" -eq 1 ] || echo "[${w}] 행 ${n}개 (기대 1개)"
  done
}

# check_skip_report <파일> → 머리말 `스펙 출처` 줄의 작업 문서 없음 표기 (0건이면 통과)
check_skip_report() {
  LC_ALL=C awk '
    /^---$/ { hr = 1 }
    /^> 스펙 출처: / && !hr { n++; if (index($0, "작업 문서가 없으면 URL 뒤에 \" · 작업 문서 없음(하지 않은 확인: 결정 사항 대조, 관점 5 순서와 기록)\"")) w++ }
    END {
      if (n != 1) print "머리말의 스펙 출처 줄 " n + 0 "개 (기대 1개)"
      if (w != 1) print "스펙 출처 줄의 작업 문서 없음 표기 " w + 0 "개 (기대 1개)"
    }
  ' "$1"
}

assert_clause check_audit_pick "$SKILL" pass '감사 대상 선택: 실제 SKILL.md 통과'
drop_clauses check_audit_pick "$PICK_CLAUSES" '감사 대상 선택'
{ cat "$SKILL"; printf '%s\n' "$PICK_OLD"; } > "$sandbox/pk.md"
assert_clause check_audit_pick "$sandbox/pk.md" fail '감사 대상 선택: 감사마다 issue-work가 묻는다는 옛 문구 추가 격추'
awk '/^  두 감사의 수행 여부는 / { held = $0; next } /^## 참조 문서$/ && held { print; print ""; print held; next } { print }' "$SKILL" > "$sandbox/pk.md"
changed "$SKILL" "$sandbox/pk.md" '감사 대상 선택: 수행 여부 문장 이동'
assert_clause check_audit_pick "$sandbox/pk.md" fail '감사 대상 선택: 수행 여부 문장의 참조 문서 절 이동 격추'

assert_clause check_audit_skip "$SKILL" pass '감사 생략 표시: 실제 SKILL.md 통과'
drop_clauses check_audit_skip "$SKIP_CLAUSES" '감사 생략 표시'
while IFS='@' read -r w a; do
  move_line "$SKILL" "$w" "$a" > "$sandbox/sk.md"
  changed "$SKILL" "$sandbox/sk.md" "감사 생략 표시: [$w] 이동"
  assert_clause check_audit_skip "$sandbox/sk.md" fail "감사 생략 표시: [$w] 행의 [$a] 앞 이동 격추"
done <<'EOF'
   - **작업 문서가 없는 이슈**: @3. `.ai/30_contract/index.md`
   - **생략·자체 검증 기록**: @3. **경계 검증**
EOF

assert_clause check_skip_report "$REPORT_TPL" pass '감사 생략 표시: 실제 리포트 템플릿 통과'
for w in '작업 문서가 없으면' '결정 사항 대조, 관점 5 순서와 기록'; do
  drop_literal "$REPORT_TPL" "$w" > "$sandbox/sr.md"
  changed "$REPORT_TPL" "$sandbox/sr.md" "감사 생략 표시: 리포트 템플릿 [$w] 삭제"
  assert_clause check_skip_report "$sandbox/sr.md" fail "감사 생략 표시: 리포트 템플릿의 [${w}] 삭제 격추"
done
awk '/^> 스펙 출처: / { held = $0; next } /^## 종합 의견$/ { print held; print "" } { print }' "$REPORT_TPL" > "$sandbox/sr.md"
changed "$REPORT_TPL" "$sandbox/sr.md" '감사 생략 표시: 스펙 출처 줄 이동'
assert_clause check_skip_report "$sandbox/sr.md" fail '감사 생략 표시: 리포트 템플릿의 스펙 출처 줄을 머리말 밖으로 이동 격추'


# --- 감사 자동 호출 (issue #171) -------------------------------------------------------
# issue-work에서 감사 실행 방식을 `자동 호출`로 정한 이슈는 구현 AI가 로컬 규칙 파일의 호출 명령으로 다른 벤더 도구를 실행한다(AC3).
# issue-audit은 자동 호출을 판단하지 않으므로 실행 주체 문단과 `--plan` `시점` 항목에 예외 문장만 두고, 사용자가 직접 수행한다는
# 기존 문장은 그대로 둔다. 자리는 위 audit_parts 로 자른다.
AUTO_CLAUSES='관련 skill@두 감사 모두 **사용자가 직접 수동 수행**합니다
관련 skill@issue-work에서 감사 실행 방식을 `자동 호출`로 정한 이슈는 구현 AI가 로컬 규칙 파일의 호출 명령으로 다른 벤더 도구를 실행합니다
관련 skill@자동 호출 여부는 issue-work가 정하고 이 skill은 판단하지 않습니다
계획 시점@**사용자가 직접** 실행한다
계획 시점@구현 AI는 이 모드를 **자동 실행**하지 않고 수행 여부도 판정하지 않는다
계획 시점@issue-work에서 감사 실행 방식을 `자동 호출`로 정한 이슈는 구현 AI가 로컬 규칙 파일의 호출 명령으로 다른 벤더 도구를 실행한다(issue-work `## 감사 자동 호출`)'

# check_audit_auto <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_audit_auto() { clause_misses audit_parts "$AUTO_CLAUSES" "$1"; }

assert_clause check_audit_auto "$SKILL" pass '감사 자동 호출: 실제 SKILL.md 통과'
drop_clauses check_audit_auto "$AUTO_CLAUSES" '감사 자동 호출'
awk '/^  issue-work에서 감사 실행 방식을 `자동 호출`로 / { held = $0; next } /^## 참조 문서$/ && held { print; print ""; print held; next } { print }' "$SKILL" > "$sandbox/ah.md"
changed "$SKILL" "$sandbox/ah.md" '감사 자동 호출: 예외 문장 이동'
assert_clause check_audit_auto "$sandbox/ah.md" fail '감사 자동 호출: 실행 주체 예외 문장의 참조 문서 절 이동 격추'
L='issue-work에서 감사 실행 방식을 `자동 호출`로 정한 이슈는 구현 AI가 로컬 규칙 파일의 호출 명령으로 다른 벤더 도구를 실행한다(issue-work `## 감사 자동 호출`)' \
  awk 'BEGIN { l = ENVIRON["L"] } index($0, "- **시점**: ") == 1 { while ((i = index($0, l))) $0 = substr($0, 1, i - 1) substr($0, i + length(l)) } { print } index($0, "- **입력**: ") == 1 && !d { print "  " l "."; d = 1 }' "$SKILL" > "$sandbox/ah.md"
changed "$SKILL" "$sandbox/ah.md" '감사 자동 호출: 계획 시점 예외 문장 이동'
assert_clause check_audit_auto "$sandbox/ah.md" fail '감사 자동 호출: 계획 시점 예외 문장의 입력 항목 이동 격추'

# --- 위임 본문 갱신 생략 (issue #171) ---------------------------------------------------
# issue-work 위임 경로는 6단계를 묻지 않고 summary `이슈 본문 갱신` 줄에 `생략 · <AC 번호>`를 적는다. `--plan` 관점 1은 이 값을
# `거절 · <AC 번호>`와 같게 다루고, 적힌 번호 밖의 AC는 위반으로 남긴다(AC12). 값 목록(셋이 전부)은 늘리지 않고 `거절` 항목 안에 둔다.
SKIPVAL_CLAUSES='계획 관점 1@값은 아래 셋이 전부다
계획 관점 1@**`거절 · <AC 번호>`**: 그 번호의 `이슈 본문에 없는 AC`와 그 이슈의 `대조 불가`를 위반으로 세지 않는다. 그 밖의 번호는 위반이다
계획 관점 1@issue-work 위임 경로가 6단계를 묻지 않고 적는 `생략 · <AC 번호>`도 `거절 · <AC 번호>`와 같게 다룬다
계획 관점 1@`생략`에 적힌 번호 밖의 AC도 위반이다'

# check_skip_value <파일> → 문구와, `생략` 문장이 `거절` 항목 행에 있는지 (0건이면 통과)
check_skip_value() {
  clause_misses audit_parts "$SKIPVAL_CLAUSES" "$1"
  LC_ALL=C awk 'index($0, "   - **`거절 · <AC 번호>`**: ") == 1 { n++; if (index($0, "`생략 · <AC 번호>`도")) w++ }
    END { if (n != 1 || w != 1) print "거절 항목 행 " n + 0 "개, 그 행의 생략 문장 " w + 0 "개 (기대 1개씩)" }' "$1"
}

assert_clause check_skip_value "$SKILL" pass '위임 본문 갱신 생략: 실제 SKILL.md 통과'
drop_clauses check_skip_value "$SKIPVAL_CLAUSES" '위임 본문 갱신 생략'
L='issue-work 위임 경로가 6단계를 묻지 않고 적는 `생략 · <AC 번호>`도 `거절 · <AC 번호>`와 같게 다룬다' \
  awk 'BEGIN { l = ENVIRON["L"] } { while ((i = index($0, l))) $0 = substr($0, 1, i - 1) substr($0, i + length(l)) } index($0, "   - **`갱신 · <AC 번호>`나 `대상 아님`**") == 1 { $0 = $0 " " l "." } { print }' "$SKILL" > "$sandbox/sv.md"
changed "$SKILL" "$sandbox/sv.md" '위임 본문 갱신 생략: 생략 문장 이동'
assert_clause check_skip_value "$sandbox/sv.md" fail '위임 본문 갱신 생략: 생략 문장의 갱신 항목 이동 격추'

# --- 감사 모델 확인 (issue #179) --------------------------------------------------------
# 감사 모델의 벤더가 작성 모델의 벤더와 겹치면 독립 감사가 아니므로 시작하기 전에 알린다(AC8, D10, D24). 감사 종류마다 읽는 행이 다르고,
# 계획을 쓴 모델이 여럿이면 그 벤더 모두와 견준다. 자리는 아래 vendor_parts 로 자르고, 문단은 문장 수까지 견줘 예외 문장을 잡는다.
VENDOR_HEAD='**감사 모델 확인**: '
VENDOR_CLAUSES='관련 skill@계획에 여러 벤더가 관여했으면 계획 감사도 그 벤더 모두와 다른 벤더 모델로 합니다
계획 입력@계획에 여러 벤더가 관여했으면 `계획 모델` 행에 나열된 벤더 모두와 다른 벤더 모델로 한다(0단계 `감사 모델 확인`)
0단계 감사 모델@최종 감사와 `--plan` 모두 감사를 시작하기 전에 감사 모델의 벤더를 이슈의 summary에 적힌 작성 모델의 벤더와 견준다
0단계 감사 모델@최종 감사는 `모델 기록` 표의 `구현 모델` 행과 Task별 `수행 모델`에 나열된 모든 벤더와, `--plan`은 `계획 모델` 행에 나열된 모든 벤더와 견준다
0단계 감사 모델@하나라도 겹치면 감사를 시작하지 않고, 겹친 벤더와 독립 감사로 쓸 수 없다는 사실을 사용자에게 알린다
0단계 감사 모델@사용자가 그래도 요청할 때만 진행한다
0단계 감사 모델@summary가 없거나 견줄 칸이 비어 있으면 견주지 못했다고 알리고 진행한다'

# vendor_parts <파일> → audit_parts 의 자리에 0단계 `감사 모델 확인` 문단(`구현 브랜치 확인` 뒤, 1항 앞)을 더한다
vendor_parts() {
  audit_parts "$1"
  H="$VENDOR_HEAD" LC_ALL=C awk 'BEGIN { h = ENVIRON["H"] }
    /^##/ { z = ($0 ~ /^### 0단계/); b = 0 }
    /^[0-9]+\. / { z = 0 }
    z && index($0, "**구현 브랜치 확인**: ") == 1 { b = 1 }
    z && b && index($0, h) == 1 { print "0단계 감사 모델\t" $0 }' "$1"
}

# check_audit_vendor <파일> → 문구, 문단 1개, 문장 수 (0건이면 통과)
check_audit_vendor() {
  clause_misses vendor_parts "$VENDOR_CLAUSES" "$1"
  H="$VENDOR_HEAD" LC_ALL=C awk 'BEGIN { h = ENVIRON["H"] } index($0, h) == 1 { n++; s += gsub(/다\./, "") }
    END { if (n != 1 || s != 5) print "감사 모델 확인 문단 " n + 0 "개, 문장 " s + 0 "개 (기대 1개, 5개)" }' "$1"
}

assert_clause check_audit_vendor "$SKILL" pass '감사 모델 확인: 실제 SKILL.md 통과'
drop_clauses check_audit_vendor "$VENDOR_CLAUSES" '감사 모델 확인'
H="$VENDOR_HEAD" awk 'BEGIN { h = ENVIRON["H"] } index($0, h) == 1 { held = $0; next } { print } /^### 1단계: / { print ""; print held }' "$SKILL" > "$sandbox/av.md"
changed "$SKILL" "$sandbox/av.md" '감사 모델 확인: 문단 이동'
assert_clause check_audit_vendor "$sandbox/av.md" fail '감사 모델 확인: 감사를 시작한 뒤(1단계)로 문단 이동 격추'
swap "$SKILL" "$sandbox/av.md" '하나라도 겹치면 감사를 시작하지 않고, 겹친 벤더와' '하나라도 겹치면 리포트에 표시하고 진행하며, 겹친 벤더와'
assert_clause check_audit_vendor "$sandbox/av.md" fail '감사 모델 확인: 겹쳐도 시작하게 한 사본 격추'
swap "$SKILL" "$sandbox/av.md" '`--plan`은 `계획 모델` 행에 나열된 모든 벤더와 견준다' '`--plan`은 `계획 모델` 행의 첫 벤더와 견준다'
assert_clause check_audit_vendor "$sandbox/av.md" fail '감사 모델 확인: 계획 감사에서 첫 벤더만 견주는 사본 격추'
swap "$SKILL" "$sandbox/av.md" '사용자가 그래도 요청할 때만 진행한다.' '사용자가 그래도 요청할 때만 진행한다. 모델이 다르면 벤더가 같아도 진행한다.'
assert_clause check_audit_vendor "$sandbox/av.md" fail '감사 모델 확인: 모델이 다르면 진행하는 예외 문장 추가 격추'

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
