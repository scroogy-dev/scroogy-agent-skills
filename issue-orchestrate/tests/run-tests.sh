#!/usr/bin/env bash
#
# issue-orchestrate 회귀 테스트 러너 (외부 의존성 없음, ADR 0001).
#
# 이 스킬은 scripts/ 가 없어 규칙이 SKILL.md 문장과 templates/ 의 구조에 있다.
# 묶음마다 위반을 1행씩 내는 검사 함수를 두고, 실제 파일은 위반 0건으로,
# 규칙을 하나씩 어긴 사본은 그 위반이 나오는지로 판정한다.
#
# 모두 통과하면 exit 0, 하나라도 실패하면 exit 1.

set -o pipefail

# 문자열을 바이트로 견준다. macOS awk 의 == 는 en_US.UTF-8 에서 서로 다른 한글을 같다고 본다 (K-0096).
export LC_ALL=C

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

pass=0
fail=0

ok() { echo "ok     - $1"; pass=$((pass + 1)); }
ng() { echo "NOT OK - $1"; fail=$((fail + 1)); }

# 만들지 못한 채 이어 가면 아래의 `$TMP/…`가 최상위 경로를 가리켜 엉뚱한 곳을 지운다.
TMP="$(mktemp -d)" && [ -d "$TMP" ] || { echo '임시 디렉토리를 만들지 못해 끝낸다' >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

# 사본은 디렉토리 이름까지 같게 둔다. 프론트매터 검사가 name 을 디렉토리 이름과 견준다.
COPY="$TMP/issue-orchestrate"
C_SKILL="$COPY/SKILL.md"
C_SOUL="$COPY/templates/SOUL.md"

# --- 읽기 함수 -------------------------------------------------------------------

# sec <파일> <제목 행> — 제목 행 다음부터 같은 수준 이상의 다음 제목 전까지 출력한다.
# 코드 블록 안의 `#` 행은 제목으로 보지 않는다. 파일이 없으면 출력하지 않는다.
sec() {
  [ -r "$1" ] || return 0
  awk -v h="$2" '
    /^[[:space:]]*```/ { code = !code }
    !code && $0 == h { f = 1; n = index(h, " "); next }
    f && !code && /^#+ / && index($0, " ") <= n { exit }
    f' "$1"
}

# lead <파일> — 첫 제목 다음부터 두 번째 제목 전까지 빈 행을 빼고 출력한다.
lead() {
  [ -r "$1" ] || return 0
  awk '/^#+ / { if (++n == 2) exit; next } n == 1 && NF' "$1"
}

# front <파일> — 첫 행이 `---` 인 프론트매터의 본문을 출력한다.
front() {
  [ -r "$1" ] || return 0
  awk 'NR == 1 { if ($0 != "---") exit; next } $0 == "---" { exit } { print }' "$1"
}

# has <본문> <문자열> — 고정 문자열 포함 여부. grep -q 는 앞 명령을 SIGPIPE 로 끝내 pipefail 에 걸린다 (K-0099).
has() { printf '%s\n' "$1" | grep -F -- "$2" > /dev/null; }

# --- 사본을 바꾸는 함수 (바꿀 곳이 없으면 실패를 돌려준다) -----------------------

# sub_str <파일> <찾을 문자열> <바꿀 문자열> — 첫 등장 하나를 바꾼다(고정 문자열 대조).
sub_str() {
  S="$2" R="$3" awk '
    BEGIN { s = ENVIRON["S"]; r = ENVIRON["R"] }
    !done && (i = index($0, s)) { $0 = substr($0, 1, i - 1) r substr($0, i + length(s)); done = 1 }
    { print }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# sub_in <파일> <제목 행> <찾을 문자열> <바꿀 문자열> — 그 절 안의 첫 등장 하나를 바꾼다. 다른 절에 같은 문구가 있어도 건드리지 않는다.
sub_in() {
  H="$2" S="$3" R="$4" awk '
    BEGIN { h = ENVIRON["H"]; s = ENVIRON["S"]; r = ENVIRON["R"]; n = index(h, " ") }
    /^[[:space:]]*```/ { code = !code }
    f && !code && /^#+ / && index($0, " ") <= n { f = 0 }
    f && !done && (i = index($0, s)) { $0 = substr($0, 1, i - 1) r substr($0, i + length(s)); done = 1 }
    !code && $0 == h { f = 1 }
    { print }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# sub_after <파일> <기준 행> <찾을 문자열> <바꿀 문자열> — 기준 행 뒤의 첫 등장 하나를 바꾼다.
sub_after() {
  H="$2" S="$3" R="$4" awk '
    BEGIN { s = ENVIRON["S"]; r = ENVIRON["R"] }
    f && !done && (i = index($0, s)) { $0 = substr($0, 1, i - 1) r substr($0, i + length(s)); done = 1 }
    $0 == ENVIRON["H"] { f = 1 }
    { print }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# sub_all <파일> <찾을 문자열> <바꿀 문자열> — 모든 등장을 바꾼다. 바꿀 문자열에 찾을 문자열이 들면 안 된다.
sub_all() {
  sub_str "$1" "$2" "$3" || return 1
  while grep -F -- "$2" "$1" > /dev/null; do sub_str "$1" "$2" "$3" || return 1; done
}

# swap_str <파일> <문자열 1> <문자열 2> — 두 문자열의 첫 등장을 맞바꾼다.
swap_str() {
  sub_str "$1" "$2" '@@swap@@' && sub_str "$1" "$3" "$2" && sub_str "$1" '@@swap@@' "$3"
}

# swap_line <파일> <행 1> <행 2> — 글자가 같은 첫 행끼리 맞바꾼다. 행 2가 없으면 행 1을 행 2로 바꾼다.
swap_line() {
  A="$2" B="$3" awk '
    !a && $0 == ENVIRON["A"] { print ENVIRON["B"]; a = 1; next }
    !b && $0 == ENVIRON["B"] { print ENVIRON["A"]; b = 1; next }
    { print }
    END { exit !a }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# drop_line <파일> <행> — 글자가 같은 행을 모두 지운다.
drop_line() {
  S="$2" awk '$0 == ENVIRON["S"] { hit = 1; next } { print } END { exit !hit }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# drop_in <파일> <제목 행> <행> — 그 절 안에서 글자가 같은 첫 행을 지운다. 다른 절에 같은 행이 있어도 건드리지 않는다.
drop_in() {
  H="$2" S="$3" awk '
    BEGIN { h = ENVIRON["H"]; s = ENVIRON["S"]; n = index(h, " ") }
    /^[[:space:]]*```/ { code = !code }
    f && !code && /^#+ / && index($0, " ") <= n { f = 0 }
    f && !done && $0 == s { done = 1; next }
    !code && $0 == h { f = 1 }
    { print }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# drop_with <파일> <문자열> — 문자열이 든 행을 모두 지운다.
drop_with() {
  S="$2" awk 'index($0, ENVIRON["S"]) { hit = 1; next } { print } END { exit !hit }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# add_after <파일> <기준 행> <더할 행> — 글자가 같은 첫 기준 행 다음에 한 행을 더한다.
add_after() {
  S="$2" R="$3" awk '
    { print }
    !hit && $0 == ENVIRON["S"] { print ENVIRON["R"]; hit = 1 }
    END { exit !hit }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# block_after <파일> <기준 행> <안쪽 행> — 글자가 같은 첫 기준 행 다음에 한 행짜리 코드 블록을 더한다.
block_after() {
  add_after "$1" "$2" '@@block@@' && sub_str "$1" '@@block@@' "$(printf '\n```\n%s\n```' "$3")"
}

# swap_blocks <파일> <제목 행> — 그 절의 첫 코드 블록과 둘째 코드 블록의 안쪽을 맞바꾼다. 블록 밖의 행은 그대로 둔다 (issue #191).
swap_blocks() {
  H="$2" awk '
    { a[NR] = $0 }
    /^[[:space:]]*```/ { code = !code; if (f && code) from[++n] = NR; else if (f) to[n] = NR }
    f && !code && /^#+ / && index($0, " ") <= d { f = 0 }
    !code && $0 == ENVIRON["H"] { f = 1; d = index($0, " ") }
    END {
      if (!to[2]) exit 1
      for (i = 1; i <= NR; i++) {
        print a[i]
        for (k = 1; k <= 2; k++) if (i == from[k]) {
          for (j = from[3 - k] + 1; j < to[3 - k]; j++) print a[j]
          i = to[k] - 1; break
        }
      }
    }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# unclose <파일> <기준 행> — 기준 행 뒤에서 닫히는 첫 코드 블록의 끝 줄을 지운다.
unclose() {
  H="$2" awk '
    f && /^```/ { if (++n == 2) { f = 0; done = 1; next } }
    { print }
    $0 == ENVIRON["H"] { f = 1 }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# move_after <파일> <문자열> <기준 행> — 문자열이 든 첫 행을 기준 행 다음으로 옮긴다.
move_after() {
  local line
  line="$(grep -F -m 1 -- "$2" "$1")" && drop_line "$1" "$line" && add_after "$1" "$3" "$line"
}

# --- 판정 함수 -------------------------------------------------------------------

# assert_clean <설명> <검사 함수> — 실제 파일에 위반이 없으면 통과.
assert_clean() {
  local out
  out="$("$2" "$ROOT")"
  if [ -z "$out" ]; then
    ok "$1"
  else
    ng "$1 — 위반: $(printf '%s' "$out" | tr '\n' ',')"
  fi
}

ROOT_CHECK=''
ROOT_OUT=''

# assert_reject <설명> <검사 함수> <위반 행> <변형 명령...>
# 원본에 없던 위반이 사본에서 나와야 통과다. 원본이 이미 어긋나면 격추로 세지 않는다.
assert_reject() {
  local desc="$1" check="$2" want="$3" out; shift 3
  # 원본은 실행 중에 바뀌지 않으므로 같은 검사가 이어지면 결과를 다시 구하지 않는다.
  [ "$check" = "$ROOT_CHECK" ] || { ROOT_OUT="$("$check" "$ROOT")"; ROOT_CHECK="$check"; }
  if printf '%s\n' "$ROOT_OUT" | grep -xF -- "$want" > /dev/null; then
    ng "$desc — 원본에 이미 위반이 있음"; return
  fi
  rm -rf "$COPY"; mkdir -p "$COPY"
  cp "$ROOT/SKILL.md" "$COPY/" 2> /dev/null && cp -R "$ROOT/templates" "$COPY/" 2> /dev/null \
    || { ng "$desc — 사본을 만들지 못함"; return; }
  "$@" || { ng "$desc — 변형 실패"; return; }
  out="$("$check" "$COPY")"
  if printf '%s\n' "$out" | grep -xF -- "$want" > /dev/null; then
    ok "$desc"
  else
    ng "$desc — 위반에 '${want}' 없음, 실제: $(printf '%s' "$out" | tr '\n' ',')"
  fi
}

# --- 프론트매터 (issue #182) ---

# 검사 함수는 스킬 디렉토리를 받아 어긋난 규칙을 1행씩 출력한다. 무출력이면 통과.
front_violations() {
  local f d
  f="$(front "$1/SKILL.md")"
  [ "$(printf '%s\n' "$f" | sed 's/:.*//' | tr '\n' ' ')" = 'name description ' ] || echo '키'
  [ "$(printf '%s\n' "$f" | sed -n 's/^name: //p')" = "$(basename "$1")" ] || echo 'name'
  d="$(printf '%s\n' "$f" | sed -n 's/^description: //p')"
  has "$d" 'Orca bot' || echo 'Orca bot'
  has "$d" '이슈 작업을 워커에게 맡겨 조율' || echo '이슈 작업 조율'
  printf '%s\n' "$d" | grep -E 'Orca bot의 이슈 작업 조율.* 시 사용합니다\.$' > /dev/null || echo '사용 시점'
}

assert_clean '프론트매터: name과 description' front_violations
assert_reject '프론트매터: 디렉토리와 다른 name 격추' front_violations 'name' \
  sub_str "$C_SKILL" 'name: issue-orchestrate' 'name: issue-orchestrator'
assert_reject '프론트매터: Orca bot을 뺀 description 격추' front_violations 'Orca bot' \
  sub_all "$C_SKILL" 'Orca bot' 'AI'
assert_reject '프론트매터: 조율을 뺀 description 격추' front_violations '이슈 작업 조율' \
  sub_str "$C_SKILL" '이슈 작업을 워커에게 맡겨 조율' '이슈 작업을 직접 수행'
assert_reject '프론트매터: 사용 시점을 뺀 description 격추' front_violations '사용 시점' \
  sub_str "$C_SKILL" ' 시 사용합니다.' '을 다룹니다.'
assert_reject '프론트매터: 키를 더한 사본 격추' front_violations '키' \
  add_after "$C_SKILL" 'name: issue-orchestrate' 'version: 1'

# --- SOUL 구성 (issue #182) ---

SOUL_HEADINGS='# 개발팀장(<repo 이름>)
## 단계별 모델 예외
## 팀원의 승인
## 금지 항목'
SOUL_ROLE='<repo 이름>의 이슈 작업을 워커에게 맡기고 조율한다.'
SOUL_MAP='- 작업을 시작하기 전에 `<repo 경로>/.ai/AI-CONTEXT.md`를 끝까지 읽고 그 안내를 따른다.'
SOUL_SKILL='- 이슈 작업을 조율할 때는 `issue-orchestrate` 스킬을 읽고 따른다.'

soul_violations() {
  local f="$1/templates/SOUL.md" l
  [ -r "$f" ] || { echo '파일 없음'; return; }
  [ "$(grep -E '^[[:space:]]*#+ ' "$f")" = "$SOUL_HEADINGS" ] || echo '제목 목록'
  l="$(lead "$f")"
  [ "$(printf '%s\n' "$l" | sed -n 1p)" = "$SOUL_ROLE" ] || echo '역할 한 줄'
  printf '%s\n' "$l" | grep -xF -- "$SOUL_MAP" > /dev/null || echo '안내도 문장'
  printf '%s\n' "$l" | grep -xF -- "$SOUL_SKILL" > /dev/null || echo '스킬 문장'
  [ "$(printf '%s\n' "$l" | grep -c .)" -eq 3 ] || echo '첫머리의 행 수'
}

assert_clean 'SOUL 구성: 제목 넷과 첫머리 세 행' soul_violations
assert_reject 'SOUL 구성: 절을 더한 사본 격추' soul_violations '제목 목록' \
  add_after "$C_SOUL" '- 강제 push' '## 보고 방식'
assert_reject 'SOUL 구성: 하위 절을 더한 사본 격추' soul_violations '제목 목록' \
  add_after "$C_SOUL" '- 강제 push' '### 예외'
assert_reject 'SOUL 구성: 예외 절 제목을 뺀 사본 격추' soul_violations '제목 목록' \
  drop_line "$C_SOUL" '## 단계별 모델 예외'
assert_reject 'SOUL 구성: 팀원의 승인 제목을 뺀 사본 격추' soul_violations '제목 목록' \
  drop_line "$C_SOUL" '## 팀원의 승인'
assert_reject 'SOUL 구성: 금지 항목 제목을 뺀 사본 격추' soul_violations '제목 목록' \
  drop_line "$C_SOUL" '## 금지 항목'
assert_reject 'SOUL 구성: 역할 한 줄을 뺀 사본 격추' soul_violations '역할 한 줄' \
  drop_line "$C_SOUL" "$SOUL_ROLE"
assert_reject 'SOUL 구성: 안내도 문장을 뺀 사본 격추' soul_violations '안내도 문장' \
  drop_line "$C_SOUL" "$SOUL_MAP"
assert_reject 'SOUL 구성: 안내도를 작업 뒤에 읽게 바꾼 사본 격추' soul_violations '안내도 문장' \
  sub_str "$C_SOUL" '작업을 시작하기 전에' '작업을 마친 뒤에'
assert_reject 'SOUL 구성: 스킬 문장을 다른 절로 옮긴 사본 격추' soul_violations '스킬 문장' \
  move_after "$C_SOUL" "$SOUL_SKILL" '- 강제 push'
assert_reject 'SOUL 구성: 스킬을 따르지 않아도 되게 바꾼 사본 격추' soul_violations '스킬 문장' \
  sub_str "$C_SOUL" '스킬을 읽고 따른다.' '스킬을 참고해도 된다.'
assert_reject 'SOUL 구성: 첫머리에 규칙을 더한 사본 격추' soul_violations '첫머리의 행 수' \
  add_after "$C_SOUL" "$SOUL_SKILL" '- 한국어로 짧게 보고한다.'

# --- SOUL 자리표시자 (issue #182) ---

SOUL_PLACEHOLDERS='<repo 경로>
<repo 이름>'
SOUL_TABLE='| 단계 | 모델 | effort |
|------|------|--------|
| 계획 |  |  |
| 계획 검증 |  |  |
| 구현 |  |  |
| 구현 검증 |  |  |'

# 주석 표시(`<!--`)는 자리표시자로 세지 않는다. 주석 안의 `<…>`는 센다.
placeholder_violations() {
  local f="$1/templates/SOUL.md"
  [ -r "$f" ] || { echo '파일 없음'; return; }
  [ "$(grep -oE '<[^!>][^>]*>' "$f" | sort -u)" = "$SOUL_PLACEHOLDERS" ] || echo '자리표시자 집합'
  [ "$(sec "$f" '## 단계별 모델 예외' | grep '^|')" = "$SOUL_TABLE" ] || echo '예외 표'
}

assert_clean 'SOUL 자리표시자: 둘과 빈 값 칸' placeholder_violations
assert_reject 'SOUL 자리표시자: 하나를 더한 사본 격추' placeholder_violations '자리표시자 집합' \
  add_after "$C_SOUL" "$SOUL_SKILL" '- <보고할 곳>에 보고한다.'
assert_reject 'SOUL 자리표시자: repo 경로를 고정한 사본 격추' placeholder_violations '자리표시자 집합' \
  sub_str "$C_SOUL" '<repo 경로>' '/work/repo'
assert_reject 'SOUL 자리표시자: 모델 칸을 채운 사본 격추' placeholder_violations '예외 표' \
  sub_str "$C_SOUL" '| 계획 |  |  |' '| 계획 | 값 |  |'
assert_reject 'SOUL 자리표시자: effort 칸을 채운 사본 격추' placeholder_violations '예외 표' \
  sub_str "$C_SOUL" '| 구현 검증 |  |  |' '| 구현 검증 |  | 값 |'
assert_reject 'SOUL 자리표시자: 단계 행을 뺀 사본 격추' placeholder_violations '예외 표' \
  drop_line "$C_SOUL" '| 계획 검증 |  |  |'

# --- SOUL 금지 항목 (issue #182) ---

SOUL_NEVER_RULE='소유자가 승인해도 아래를 하지 않는다. 머지는 소유자가 직접 한다.'
SOUL_NEVERS='- 머지
- 자동 머지 예약'
SOUL_BAN_RULE='소유자가 그 건을 승인하기 전에는 아래를 하지 않는다.'
SOUL_BANS='- 기본 브랜치 push
- 정식 PR 전환
- 이슈 본문 수정
- 이슈·PR 댓글
- 라벨 변경
- 강제 push'

ban_violations() {
  local s
  s="$(sec "$1/templates/SOUL.md" '## 금지 항목' | grep .)"
  printf '%s\n' "$s" | grep -xF -- "$SOUL_NEVER_RULE" > /dev/null || echo '승인해도 하지 않는다는 문장'
  printf '%s\n' "$s" | grep -xF -- "$SOUL_BAN_RULE" > /dev/null || echo '금지 문장'
  # 어느 문장 아래의 항목인지가 뜻을 가르므로 두 문장과 두 목록을 순서까지 통째로 견준다 (issue #191).
  [ "$s" = "$(printf '%s\n' "$SOUL_NEVER_RULE" "$SOUL_NEVERS" "$SOUL_BAN_RULE" "$SOUL_BANS")" ] || echo '금지 목록'
}

assert_clean 'SOUL 금지 항목: 둘과 여섯의 닫힌 목록' ban_violations
while IFS= read -r item; do
  assert_reject "SOUL 금지 항목: 하나를 뺀 사본 격추 (${item#- })" ban_violations '금지 목록' drop_line "$C_SOUL" "$item"
done <<LIST
$SOUL_NEVERS
$SOUL_BANS
LIST
assert_reject 'SOUL 금지 항목: 하나를 더한 사본 격추' ban_violations '금지 목록' \
  add_after "$C_SOUL" '- 강제 push' '- 드래프트 PR 제출'
assert_reject 'SOUL 금지 항목: 하나를 예외 절로 옮긴 사본 격추' ban_violations '금지 목록' \
  move_after "$C_SOUL" '- 머지' '## 단계별 모델 예외'
assert_reject 'SOUL 금지 항목: 금지를 권고로 바꾼 사본 격추' ban_violations '금지 문장' \
  sub_after "$C_SOUL" "$SOUL_NEVER_RULE" '아래를 하지 않는다.' '아래를 하지 않아도 된다.'
assert_reject 'SOUL 금지 항목: 승인 조건을 뺀 사본 격추' ban_violations '금지 문장' \
  sub_str "$C_SOUL" '소유자가 그 건을 승인하기 전에는 ' ''
while IFS= read -r item; do
  assert_reject "SOUL 금지 항목: 승인하면 할 수 있는 목록으로 옮긴 사본 격추 (${item#- })" ban_violations '금지 목록' \
    move_after "$C_SOUL" "$item" '- 기본 브랜치 push'
done <<LIST
$SOUL_NEVERS
LIST
assert_reject 'SOUL 금지 항목: 승인하면 머지할 수 있게 바꾼 사본 격추' ban_violations '승인해도 하지 않는다는 문장' \
  sub_str "$C_SOUL" '소유자가 승인해도 아래를 하지 않는다.' '소유자가 승인하면 아래를 한다.'
assert_reject 'SOUL 금지 항목: 머지를 소유자가 직접 한다는 것을 뺀 사본 격추' ban_violations '승인해도 하지 않는다는 문장' \
  sub_str "$C_SOUL" ' 머지는 소유자가 직접 한다.' ''
assert_reject 'SOUL 금지 항목: 승인해도 하지 않는 것에 예외를 더한 사본 격추' ban_violations '금지 목록' \
  add_after "$C_SOUL" '- 자동 머지 예약' '  - 급할 때: 소유자가 승인하면 한다.'

# --- 적용 안내 (issue #182) ---

APPLY='## bot에 적용하기'
APPLY_STEPS='1. 스킬 설치 확인
2. 지금 `SOUL.md` 확인과 백업
3. 템플릿 복사
4. 자리표시자 채우기
5. 예외 칸 채우기
6. `MEMORY.md` 정리
7. 새 대화에서 확인'
APPLY_MEMORY='- **`MEMORY.md`에 두는 것**: bot이 일하며 알게 된 사실만 둔다. 조율 규칙과 단계별 모델은 `MEMORY.md`에 적지 않는다.'
APPLY_FORGET="값 속 작은따옴표는 \`'\\''\`로 바꾼다. 명령이 실패하면 지우지 못한 줄을 소유자에게 알린다."
APPLY_FILES='- **고치지 않는 파일**: bot 폴더에서 `SOUL.md`와 `MEMORY.md` 밖의 파일은 고치지 않는다.'

apply_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$APPLY")"
  [ "$(printf '%s\n' "$s" | sed -nE 's/^([0-9]+\. )\*\*([^*]+)\*\*:.*/\1\2/p')" = "$APPLY_STEPS" ] || echo '단계 순서'
  printf '%s\n' "$s" | grep -E '^3\. .*`templates/SOUL\.md`' > /dev/null || echo '템플릿 경로'
  printf '%s\n' "$s" | grep -E '^6\. .*`orca bot memory forget ' > /dev/null || echo '줄을 지우는 명령'
  has "$(printf '%s\n' "$s" | grep '^6\. ')" "$APPLY_FORGET" || echo '지우는 명령의 인용과 실패'
  has "$s" "$APPLY_MEMORY" || echo 'MEMORY.md 기준'
  has "$s" "$APPLY_FILES" || echo '고치지 않는 파일'
}

assert_clean '적용 안내: 단계 순서와 MEMORY.md 기준' apply_violations
assert_reject '적용 안내: 백업과 복사의 순서를 바꾼 사본 격추' apply_violations '단계 순서' \
  swap_str "$C_SKILL" '**지금 `SOUL.md` 확인과 백업**' '**템플릿 복사**'
assert_reject '적용 안내: 백업 단계를 뺀 사본 격추' apply_violations '단계 순서' \
  drop_with "$C_SKILL" '2. **지금 `SOUL.md` 확인과 백업**'
assert_reject '적용 안내: 템플릿 경로를 뺀 사본 격추' apply_violations '템플릿 경로' \
  sub_in "$C_SKILL" "$APPLY" '`templates/SOUL.md`' '템플릿'
assert_reject '적용 안내: 지우는 명령을 뺀 사본 격추' apply_violations '줄을 지우는 명령' \
  sub_in "$C_SKILL" "$APPLY" 'orca bot memory forget' '편집기'
assert_reject '적용 안내: 지우는 명령의 인용과 실패를 뺀 사본 격추' apply_violations '지우는 명령의 인용과 실패' \
  sub_in "$C_SKILL" "$APPLY" " $APPLY_FORGET" ''
assert_reject '적용 안내: 조율 규칙을 MEMORY.md에 적게 바꾼 사본 격추' apply_violations 'MEMORY.md 기준' \
  sub_in "$C_SKILL" "$APPLY" '`MEMORY.md`에 적지 않는다.' '`MEMORY.md`에 적는다.'
assert_reject '적용 안내: 금지를 허용으로 약하게 바꾼 사본 격추' apply_violations 'MEMORY.md 기준' \
  sub_in "$C_SKILL" "$APPLY" '`MEMORY.md`에 적지 않는다.' '`MEMORY.md`에 적지 않아도 된다.'
assert_reject '적용 안내: MEMORY.md 기준을 개요로 옮긴 사본 격추' apply_violations 'MEMORY.md 기준' \
  move_after "$C_SKILL" "$APPLY_MEMORY" '## 개요'
assert_reject '적용 안내: 다른 파일을 고쳐도 되게 바꾼 사본 격추' apply_violations '고치지 않는 파일' \
  sub_in "$C_SKILL" "$APPLY" '밖의 파일은 고치지 않는다.' '밖의 파일은 고쳐도 된다.'

# --- 공통 모델 파일 (issue #182) ---

C_MODELS="$COPY/templates/models.md"
MODELS_HEAD='| 단계 | 기본 모델 | 기본 effort | 대안 모델 | 대안 effort |'
MODELS_STAGES='계획
계획 검증
구현
구현 검증'
MODELS_FORMAT='`<벤더>, <모델명> (<모델 ID>) · <Orca 에이전트 ID>`'

# rows <파일> — 표의 머리와 구분 행을 뺀 행을 출력한다.
rows() { grep '^|' "$1" | sed 1,2d; }

models_violations() {
  local f="$1/templates/models.md"
  [ -r "$f" ] || { echo '파일 없음'; return; }
  [ "$(grep -m 1 '^|' "$f")" = "$MODELS_HEAD" ] || echo '표 머리'
  [ "$(rows "$f" | awk -F'|' '{ gsub(/^ +| +$/, "", $2); print $2 }')" = "$MODELS_STAGES" ] || echo '단계 행'
  [ -z "$(rows "$f" | awk -F'|' 'NF != 7')" ] || echo '칸 수'
  [ "$(grep -c '^- 실패했을 때 올릴 모델:' "$f")" -eq 1 ] || echo '올릴 모델 줄'
  [ "$(grep -c '^- effort 상한:' "$f")" -eq 1 ] || echo 'effort 상한 줄'
  has "$(cat "$f")" "$MODELS_FORMAT" || echo '모델 칸의 형식'
}

assert_clean '공통 모델 파일: 표 머리 다섯 칸, 단계 행 넷, 두 줄' models_violations
while IFS= read -r stage; do
  assert_reject "공통 모델 파일: 행을 뺀 사본 격추 (${stage})" models_violations '단계 행' \
    drop_line "$C_MODELS" "| ${stage} |  |  |  |  |"
done <<LIST
$MODELS_STAGES
LIST
for col in '기본 모델' '기본 effort' '대안 모델' '대안 effort'; do
  assert_reject "공통 모델 파일: 머리에서 칸을 뺀 사본 격추 (${col})" models_violations '표 머리' \
    sub_str "$C_MODELS" " ${col} |" ''
done
assert_reject '공통 모델 파일: 행에서 칸을 뺀 사본 격추' models_violations '칸 수' \
  sub_str "$C_MODELS" '| 구현 |  |  |  |  |' '| 구현 |  |  |  |'
assert_reject '공통 모델 파일: 올릴 모델 줄을 뺀 사본 격추' models_violations '올릴 모델 줄' \
  drop_with "$C_MODELS" '- 실패했을 때 올릴 모델:'
assert_reject '공통 모델 파일: effort 상한 줄을 뺀 사본 격추' models_violations 'effort 상한 줄' \
  drop_with "$C_MODELS" '- effort 상한:'
assert_reject '공통 모델 파일: 에이전트 ID를 뺀 형식 격추' models_violations '모델 칸의 형식' \
  sub_str "$C_MODELS" ' · <Orca 에이전트 ID>' ''

# --- 모델 이름 없음 (issue #182) ---

# 벤더, 모델 계열, AI 도구 이름은 대소문자를 가리지 않고 찾는다.
NAME_RE='anthropic|claude|opus|sonnet|haiku|fable|openai|chatgpt|gpt|codex|astra|google|gemini|neon|antigravity|xai|grok|deepseek|mistral|llama|qwen|kimi|copilot|cursor|junie|opencode'
# 머지 조건이 가리키는 리뷰의 이름이다. 이 문구만 빼고 찾으며, 다른 자리의 같은 이름은 그대로 걸린다 (issue #191).
NAME_OK='Copilot 리뷰'
# effort 이름은 소문자 낱말로 찾는다. LC_ALL=C 라 조사가 붙은 이름도 찾는다.
EFFORT_RE='none|minimal|low|medium|high|xhigh|max|ultra'

# 대상은 SKILL.md 와 templates/ 의 모든 파일이다. 뒤에 더하는 템플릿도 걸리도록 목록으로 적지 않는다.
name_violations() {
  (
    cd "$1" || { echo '디렉토리 없음'; exit; }
    { echo SKILL.md; find templates -type f; } | while IFS= read -r f; do
      [ -r "$f" ] || { echo "파일 없음: ${f}"; continue; }
      sed "s/${NAME_OK}/@/g" "$f" | grep -iE "$NAME_RE" > /dev/null && echo "모델이나 도구 이름: ${f}"
      grep -wE "$EFFORT_RE" "$f" > /dev/null && echo "effort 이름: ${f}"
    done
  )
}

# 두 템플릿의 값 칸(첫 칸 뒤의 칸과 두 줄의 콜론 뒤)이 비었는지 본다.
blank_violations() {
  local f
  for f in templates/models.md templates/SOUL.md; do
    [ -r "$1/$f" ] || { echo "파일 없음: ${f}"; continue; }
    [ -z "$(rows "$1/$f" | awk -F'|' '{ for (i = 3; i < NF; i++) if ($i ~ /[^ ]/) print }')" ] || echo "값 칸: ${f}"
  done
  grep -E '^- (실패했을 때 올릴 모델|effort 상한):.*[^[:space:]]' "$1/templates/models.md" 2> /dev/null \
    | sed -E 's/^- ([^:]*):.*/값 줄: \1/'
}

# write_line <파일> <행> — 한 행짜리 새 파일을 만든다.
write_line() { printf '%s\n' "$2" > "$1"; }

assert_clean '모델 이름 없음: SKILL.md와 templates/ 전체' name_violations
assert_clean '모델 이름 없음: 두 템플릿의 빈 값 칸' blank_violations
assert_reject '모델 이름 없음: SKILL.md에 모델 이름을 넣은 사본 격추' name_violations '모델이나 도구 이름: SKILL.md' \
  add_after "$C_SKILL" '## 개요' '계획은 Opus로 한다.'
assert_reject '모델 이름 없음: 소문자 도구 이름을 넣은 사본 격추' name_violations '모델이나 도구 이름: templates/SOUL.md' \
  add_after "$C_SOUL" '## 금지 항목' '- codex로 감사한다.'
assert_reject '모델 이름 없음: Copilot을 구현 도구로 적은 사본 격추' name_violations '모델이나 도구 이름: SKILL.md' \
  add_after "$C_SKILL" '## 개요' 'Copilot으로 구현한다.'
assert_reject '모델 이름 없음: 허용한 문구와 다른 표기로 적은 사본 격추' name_violations '모델이나 도구 이름: SKILL.md' \
  add_after "$C_SKILL" '## 개요' 'copilot 리뷰를 기다린다.'
assert_reject '모델 이름 없음: 허용한 문구와 같은 행에 다른 이름을 넣은 사본 격추' name_violations '모델이나 도구 이름: SKILL.md' \
  add_after "$C_SKILL" '## 개요' 'Copilot 리뷰를 Gemini로 대신한다.'
assert_reject '모델 이름 없음: 조사가 붙은 effort 이름을 넣은 사본 격추' name_violations 'effort 이름: SKILL.md' \
  add_after "$C_SKILL" '## 개요' '큰 작업은 high로 올린다.'
assert_reject '모델 이름 없음: 새 템플릿에 이름을 넣은 사본 격추' name_violations '모델이나 도구 이름: templates/new.md' \
  write_line "$COPY/templates/new.md" '작성: Gemini'
assert_reject '모델 이름 없음: 공통 모델 파일의 칸을 채운 사본 격추' blank_violations '값 칸: templates/models.md' \
  sub_str "$C_MODELS" '| 구현 검증 |  |  |  |  |' '| 구현 검증 |  |  |  | 값 |'
assert_reject '모델 이름 없음: SOUL.md의 칸을 채운 사본 격추' blank_violations '값 칸: templates/SOUL.md' \
  sub_str "$C_SOUL" '| 구현 |  |  |' '| 구현 | 값 |  |'
assert_reject '모델 이름 없음: 올릴 모델을 적은 사본 격추' blank_violations '값 줄: 실패했을 때 올릴 모델' \
  sub_str "$C_MODELS" '- 실패했을 때 올릴 모델:' '- 실패했을 때 올릴 모델: 값'
assert_reject '모델 이름 없음: effort 상한을 적은 사본 격추' blank_violations '값 줄: effort 상한' \
  sub_str "$C_MODELS" '- effort 상한:' '- effort 상한: 값'

# --- 공통 파일 위치 (issue #182) ---

M_FILE='### 공통 모델 파일'
M_ORDER='### 고르는 순서'
M_START='### 시작할 때의 추천'

# SKILL.md 가 적은 models.md 경로는 공통 모델 파일 하나와 복사할 템플릿 하나뿐이다.
MODELS_PATHS='templates/models.md
~/.config/issue-orchestrate/models.md'
LOC_PLACE='- **위치**: `~/.config/issue-orchestrate/models.md` 한 곳에 둔다.'
LOC_READ='- **읽는 때**: 모든 bot은 이슈를 시작할 때마다 이 파일을 읽는다.'

location_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_FILE")"
  has "$s" "$LOC_PLACE" || echo '위치'
  has "$s" "$LOC_READ" || echo '읽는 때'
  [ "$(grep -oE '[^ `(]*models\.md' "$1/SKILL.md" | sort -u)" = "$MODELS_PATHS" ] || echo '경로 집합'
}

assert_clean '공통 파일 위치: 스킬 폴더 밖의 한 곳과 읽는 때' location_violations
assert_reject '공통 파일 위치: 스킬 폴더 안으로 바꾼 사본 격추' location_violations '위치' \
  sub_in "$C_SKILL" "$M_FILE" '~/.config/issue-orchestrate/models.md' '<skill 디렉토리>/models.md'
assert_reject '공통 파일 위치: 다른 위치를 더한 사본 격추' location_violations '경로 집합' \
  add_after "$C_SKILL" "$M_FILE" '- repo마다 `.ai/models.md`를 둘 수 있다.'
assert_reject '공통 파일 위치: 처음 한 번만 읽게 바꾼 사본 격추' location_violations '읽는 때' \
  sub_in "$C_SKILL" "$M_FILE" '이슈를 시작할 때마다' '처음 한 번만'
assert_reject '공통 파일 위치: 일부 bot만 읽게 바꾼 사본 격추' location_violations '읽는 때' \
  sub_in "$C_SKILL" "$M_FILE" '모든 bot은' '예외가 없는 bot은'

# --- 모델 우선순위 (issue #182) ---

ORDER_RULE='워커의 모델과 effort는 아래 순서로 보아 먼저 있는 값으로 정한다.'
ORDER_LIST='1. 소유자가 이 이슈에서 고른 값
2. `SOUL.md`의 `단계별 모델 예외`에 적힌 값
3. 공통 모델 파일의 기본값'
ORDER_CELL='- **칸마다 따로**: 모델과 effort를 따로 고른다. 예외에 effort만 적혀 있으면 모델은 공통 모델 파일의 기본값을 쓴다.'

order_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_ORDER")"
  printf '%s\n' "$s" | grep -xF -- "$ORDER_RULE" > /dev/null || echo '순서 문장'
  [ "$(printf '%s\n' "$s" | grep -E '^[0-9]+\. ')" = "$ORDER_LIST" ] || echo '출처의 순서'
  has "$s" "$ORDER_CELL" || echo '칸마다 따로'
}

assert_clean '모델 우선순위: 세 출처의 순서와 칸마다 따로 고르기' order_violations
assert_reject '모델 우선순위: 예외와 기본값의 순서를 바꾼 사본 격추' order_violations '출처의 순서' \
  swap_str "$C_SKILL" '2. `SOUL.md`의 `단계별 모델 예외`에 적힌 값' '3. 공통 모델 파일의 기본값'
assert_reject '모델 우선순위: 소유자가 고른 값을 뺀 사본 격추' order_violations '출처의 순서' \
  drop_line "$C_SKILL" '1. 소유자가 이 이슈에서 고른 값'
assert_reject '모델 우선순위: 나중에 있는 값을 쓰게 바꾼 사본 격추' order_violations '순서 문장' \
  sub_in "$C_SKILL" "$M_ORDER" '먼저 있는 값으로' '마지막에 있는 값으로'
assert_reject '모델 우선순위: 두 칸을 함께 고르게 바꾼 사본 격추' order_violations '칸마다 따로' \
  sub_in "$C_SKILL" "$M_ORDER" '모델과 effort를 따로 고른다.' '모델과 effort를 한 출처에서 함께 고른다.'

# --- 빈 값 질의 (issue #182) ---

EMPTY_ASK='- **빈 값**: 파일이 없거나 필요한 값이 비어 있으면 이슈를 시작할 때 소유자에게 묻고 답을 이 파일에 저장한다.'
EMPTY_STAGE='  - 단계의 값: 이번 이슈에서 쓸 단계마다 모델과 effort가 `SOUL.md`의 예외나 이 파일의 기본값 가운데 하나에 있어야 한다.'
EMPTY_AUDIT='  - 구현 검증의 값: 구현 감사를 생략하는 자율 개발(L1)에서도 필요하다.'
EMPTY_LIMIT='  - 두 줄의 값: 실패했을 때 올릴 모델과 effort 상한이 있어야 한다.'
EMPTY_ALT='  - 대안 칸: 비어 있어도 묻지 않는다.'
EMPTY_WRITE='- **쓰기 승인**: 파일을 쓸 때 승인을 묻는 도구에서는 승인을 받아 저장한다.'

empty_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_FILE")"
  has "$s" "$EMPTY_ASK" || echo '질의와 저장'
  has "$s" "$EMPTY_STAGE" || echo '단계의 값'
  has "$s" "$EMPTY_AUDIT" || echo '구현 검증의 값'
  has "$s" "$EMPTY_LIMIT" || echo '두 줄의 값'
  has "$s" "$EMPTY_ALT" || echo '대안 칸'
  has "$s" "$EMPTY_WRITE" || echo '쓰기 승인'
}

assert_clean '빈 값 질의: 묻고 저장하는 조건과 필요한 값의 범위' empty_violations
assert_reject '빈 값 질의: 저장을 뺀 사본 격추' empty_violations '질의와 저장' \
  sub_in "$C_SKILL" "$M_FILE" '소유자에게 묻고 답을 이 파일에 저장한다.' '소유자에게 묻는다.'
assert_reject '빈 값 질의: 파일이 없을 때를 뺀 사본 격추' empty_violations '질의와 저장' \
  sub_in "$C_SKILL" "$M_FILE" '파일이 없거나 필요한 값이' '필요한 값이'
assert_reject '빈 값 질의: 빈 값을 bot이 정하게 바꾼 사본 격추' empty_violations '질의와 저장' \
  sub_in "$C_SKILL" "$M_FILE" '소유자에게 묻고 답을' '스스로 정하고 그 값을'
assert_reject '빈 값 질의: 단계의 값을 뺀 사본 격추' empty_violations '단계의 값' \
  drop_with "$C_SKILL" '  - 단계의 값:'
assert_reject '빈 값 질의: L1에서 구현 검증을 뺀 사본 격추' empty_violations '구현 검증의 값' \
  sub_in "$C_SKILL" "$M_FILE" '자율 개발(L1)에서도 필요하다.' '자율 개발(L1)에서는 필요 없다.'
assert_reject '빈 값 질의: 올릴 모델과 상한을 뺀 사본 격추' empty_violations '두 줄의 값' \
  drop_with "$C_SKILL" '  - 두 줄의 값:'
assert_reject '빈 값 질의: 대안 칸도 묻게 바꾼 사본 격추' empty_violations '대안 칸' \
  sub_in "$C_SKILL" "$M_FILE" '비어 있어도 묻지 않는다.' '비어 있으면 묻는다.'
assert_reject '빈 값 질의: 승인 없이 쓰게 바꾼 사본 격추' empty_violations '쓰기 승인' \
  sub_in "$C_SKILL" "$M_FILE" '승인을 받아 저장한다.' '저장하지 않는다.'

# --- 이번 이슈만의 모델 (issue #182) ---

ONCE_USE='- **이번 이슈에만 바꾼 값**: 소유자가 이번 이슈에만 바꾼 모델과 effort는 그 이슈에만 쓰고 파일에 저장하지 않는다.'
ONCE_DEFAULT='- **기본값 바꾸기**: 소유자가 기본값을 바꾸라고 할 때만 공통 모델 파일이나 `SOUL.md`의 예외를 고친다.'

once_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_ORDER")"
  has "$s" "$ONCE_USE" || echo '저장하지 않음'
  has "$s" "$ONCE_DEFAULT" || echo '고치는 조건'
}

assert_clean '이번 이슈만의 모델: 저장하지 않음과 기본값을 고치는 조건' once_violations
assert_reject '이번 이슈만의 모델: 저장하게 바꾼 사본 격추' once_violations '저장하지 않음' \
  sub_in "$C_SKILL" "$M_ORDER" '파일에 저장하지 않는다.' '파일에 저장한다.'
assert_reject '이번 이슈만의 모델: 문장을 뺀 사본 격추' once_violations '저장하지 않음' \
  drop_with "$C_SKILL" '- **이번 이슈에만 바꾼 값**:'
assert_reject '이번 이슈만의 모델: 기본값을 고치는 조건을 뺀 사본 격추' once_violations '고치는 조건' \
  sub_in "$C_SKILL" "$M_ORDER" '소유자가 기본값을 바꾸라고 할 때만' '필요하면'

# --- 시작 추천 (issue #182) ---

START_SHOW='- **모델**: 단계별 기본 모델과 effort를 모두 보여 주고 바꿀 단계만 이유와 함께 추천한다.'
START_ALT='- **대안**: 중요한 이슈의 계획 검증처럼 기본값과 다른 모델이 맞는 단계에는 그 단계의 대안을 추천한다. 대안 칸이 비어 있으면 추천에서 뺀다.'

start_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_START")"
  has "$s" "$START_SHOW" || echo '기본 모델과 바꿀 단계'
  has "$s" "$START_ALT" || echo '대안'
}

assert_clean '시작 추천: 기본 모델과 바꿀 단계의 추천' start_violations
assert_reject '시작 추천: 문장을 뺀 사본 격추' start_violations '기본 모델과 바꿀 단계' \
  drop_with "$C_SKILL" "$START_SHOW"
assert_reject '시작 추천: 기본 모델을 보여 주지 않게 바꾼 사본 격추' start_violations '기본 모델과 바꿀 단계' \
  sub_in "$C_SKILL" "$M_START" '모두 보여 주고 바꿀 단계만' '보여 주지 않고 바꿀 단계만'
assert_reject '시작 추천: 이유를 뺀 사본 격추' start_violations '기본 모델과 바꿀 단계' \
  sub_in "$C_SKILL" "$M_START" '바꿀 단계만 이유와 함께 추천한다.' '바꿀 단계만 추천한다.'
assert_reject '시작 추천: 대안을 뺀 사본 격추' start_violations '대안' \
  drop_with "$C_SKILL" '- **대안**:'

# --- effort 추천 (issue #182) ---

EFFORT_STEP='- **effort**: 작업이 크면 effort를 한 단계 올리도록 추천하고 effort 상한을 넘는 값은 추천하지 않는다.'
EFFORT_BIG='  - 큰 작업: 여러 모듈이나 스킬의 계약을 함께 바꾸는지, 따라 읽을 문서와 코드가 많은지로 본다. 수치 기준은 두지 않고 이유를 함께 적는다.'
EFFORT_UNKNOWN='  - 견줄 수 없을 때: 올린 값을 상한과 견줄 수 없으면 올리도록 추천하지 않는다.'
EFFORT_OWNER='  - 소유자의 지정: 소유자가 직접 지정한 모델과 effort는 상한과 관계없이 그대로 따른다.'

effort_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_START")"
  has "$s" "$EFFORT_STEP" || echo '한 단계와 상한'
  has "$s" "$EFFORT_BIG" || echo '큰 작업'
  has "$s" "$EFFORT_UNKNOWN" || echo '견줄 수 없을 때'
  has "$s" "$EFFORT_OWNER" || echo '소유자의 지정'
}

assert_clean 'effort 추천: 한 단계, 상한, 소유자 지정' effort_violations
assert_reject 'effort 추천: 상한을 없앤 사본 격추' effort_violations '한 단계와 상한' \
  sub_in "$C_SKILL" "$M_START" '추천하고 effort 상한을 넘는 값은 추천하지 않는다.' '추천한다.'
assert_reject 'effort 추천: 여러 단계를 올리게 바꾼 사본 격추' effort_violations '한 단계와 상한' \
  sub_in "$C_SKILL" "$M_START" 'effort를 한 단계 올리도록' 'effort를 필요한 만큼 올리도록'
assert_reject 'effort 추천: 큰 작업의 기준을 뺀 사본 격추' effort_violations '큰 작업' \
  drop_with "$C_SKILL" '  - 큰 작업:'
assert_reject 'effort 추천: 견줄 수 없어도 올리게 바꾼 사본 격추' effort_violations '견줄 수 없을 때' \
  sub_in "$C_SKILL" "$M_START" '견줄 수 없으면 올리도록 추천하지 않는다.' '견줄 수 없으면 올리도록 추천한다.'
assert_reject 'effort 추천: 소유자 지정에도 상한을 적용한 사본 격추' effort_violations '소유자의 지정' \
  sub_in "$C_SKILL" "$M_START" '상한과 관계없이 그대로 따른다.' '상한까지만 따른다.'

# --- 방식 추천 (issue #182) ---

ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

# sub_names <파일> <제목 행> <항목 이름> — 그 절의 `- **항목**:` 아래 하위 항목 이름을 `, `로 이어 출력한다.
sub_names() {
  sec "$1" "$2" | P="- **$3**:" awk '
    index($0, ENVIRON["P"]) == 1 { f = 1; next }
    f && !/^  - / { exit }
    f { sub(/^  - /, ""); sub(/:.*/, ""); printf "%s%s", s, $0; s = ", " }'
}

METHOD_BASE='- **진행 방식**: 계획·구현 감사(L3)와 단계별 승인을 기본으로 추천한다.'
METHOD_LIGHT='실패 비용이 낮고 결과를 명령으로 확인할 수 있으며 문서와 코드에 없는 지식이 적고 정답이 분명한 이슈에는'
METHOD_LEVELS='구현 감사(L2), 자율 개발(L1), 즉시 수행(L0) 가운데 맞는 방식을 관점마다의 근거와 함께 추천한다.'
METHOD_DELEGATE='  - 위임: `시작 승인 후 위임`은 추천하지 않는다.'
METHOD_INSTANT='  - 즉시 수행(L0)을 고르면: 구현 모델의 워커 하나로 진행하고 결과를 채팅에 보고한다.'

method_violations() {
  local s names light
  s="$(sec "$1/SKILL.md" "$M_START")"
  names="$(sub_names "$ISSUE_WORK" '## 진행 방식' '검토')"
  [ "$(printf '%s\n' "$names" | awk -F', ' '{ print NF }')" = 4 ] || echo '원본의 관점 넷'
  light="$(printf '%s\n' "$s" | grep '^  - 더 가벼운 방식: ')"
  has "$s" "$METHOD_BASE" || echo '기본 추천'
  has "$light" "관점 넷(${names})" || echo '관점의 이름'
  has "$light" "$METHOD_LIGHT" || echo '관점의 방향'
  has "$light" "$METHOD_LEVELS" || echo '가벼운 방식'
  has "$s" "$METHOD_DELEGATE" || echo '위임'
  has "$s" "$METHOD_INSTANT" || echo '즉시 수행'
}

# rename_origin <제목 행> <찾을 문자열> <바꿀 문자열> — issue-work 원본의 사본에서 그 절의 이름을 바꾸고 그 사본을 원본으로 견준다.
rename_origin() {
  cp "$ISSUE_WORK" "$TMP/issue-work.md" && sub_in "$TMP/issue-work.md" "$1" "$2" "$3" \
    && ISSUE_WORK="$TMP/issue-work.md"
}

assert_clean '방식 추천: 기본 추천과 관점 넷' method_violations
assert_reject '방식 추천: 기본을 자율 개발로 바꾼 사본 격추' method_violations '기본 추천' \
  sub_in "$C_SKILL" "$M_START" '계획·구현 감사(L3)와 단계별 승인을' '자율 개발(L1)과 단계별 승인을'
assert_reject '방식 추천: 단계별 승인을 뺀 사본 격추' method_violations '기본 추천' \
  sub_in "$C_SKILL" "$M_START" '계획·구현 감사(L3)와 단계별 승인을' '계획·구현 감사(L3)를'
for view in '실패 비용, ' '검증 용이성, ' '암묵지, ' ', 난이도와 모호함'; do
  assert_reject "방식 추천: 관점을 뺀 사본 격추 (${view})" method_violations '관점의 이름' \
    sub_in "$C_SKILL" "$M_START" "$view" ''
done
assert_reject '방식 추천: 실패 비용의 방향을 뒤집은 사본 격추' method_violations '관점의 방향' \
  sub_in "$C_SKILL" "$M_START" '실패 비용이 낮고' '실패 비용이 높고'
assert_reject '방식 추천: 근거를 뺀 사본 격추' method_violations '가벼운 방식' \
  sub_in "$C_SKILL" "$M_START" '관점마다의 근거와 함께 추천한다.' '추천한다.'
assert_reject '방식 추천: 위임을 추천하게 바꾼 사본 격추' method_violations '위임' \
  sub_in "$C_SKILL" "$M_START" '위임`은 추천하지 않는다.' '위임`도 추천한다.'
assert_reject '방식 추천: 즉시 수행의 진행을 뺀 사본 격추' method_violations '즉시 수행' \
  drop_with "$C_SKILL" '  - 즉시 수행(L0)을 고르면:'
assert_reject '방식 추천: issue-work가 관점 이름을 바꾸면 어긋남을 찾음' method_violations '관점의 이름' \
  rename_origin '## 진행 방식' '  - 암묵지:' '  - 숨은 지식:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

# --- 진행 순서, 워커 운영, 멈추는 시점의 공용 (issue #182) ---

FLOW='## 진행 순서'
F_SKIP='### 건너뛰기와 되풀이'
F_MOVE='### 정한 것을 문서에 옮기는 워커'
F_BODY='### 이슈 본문 갱신'
RUN='## 워커 운영'
R_NOTE='### 지시문'
R_AUDIT='### 감사 워커'
R_FAIL='### 끝내지 못한 워커'
STOP='## 멈추는 시점'
S_FIXED='### 고정 멈춤'
S_PLAN='### 계획 확정의 선택지'
S_LOOP='### 반복 멈춤'
S_ETC='### 그 밖의 멈춤'

# fence <본문> <번호> — 번호째 코드 블록의 안쪽을 출력한다.
fence() {
  printf '%s\n' "$1" | awk -v n="$2" '/^```/ { if (!code) k++; code = !code; next } code && k == n'
}

# sub_items <본문> <항목 행의 앞부분> — 그 항목 아래 하위 항목의 이름을 1행씩 출력한다.
sub_items() {
  printf '%s\n' "$1" | P="$2" awk '
    index($0, ENVIRON["P"]) == 1 { f = 1; next }
    f && !/^  - / { exit }
    f { sub(/^  - /, ""); sub(/:.*/, ""); print }'
}

# --- 한 worktree (issue #182) ---

TREE_SAME='- **한 worktree**: 이슈 하나에 worktree 하나를 쓰고 그 이슈의 모든 워커를 같은 worktree에서 띄운다.'
TREE_ONE='- **동시에 하나**: 워커는 한 번에 하나만 띄운다.'
TREE_WHEN='- **worktree를 만드는 때**: 순서 1을 띄울 때 만든다. 소유자가 만들어 둔 것이 있으면 그것을 쓴다.'

tree_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$RUN")"
  has "$s" "$TREE_SAME" || echo '같은 worktree'
  has "$s" "$TREE_ONE" || echo '동시에 하나'
  has "$(sec "$1/SKILL.md" "$FLOW")" "$TREE_WHEN" || echo '만드는 때'
}

assert_clean '한 worktree: 같은 worktree, 동시에 하나, 만드는 때' tree_violations
assert_reject '한 worktree: 문장을 뺀 사본 격추' tree_violations '같은 worktree' \
  drop_with "$C_SKILL" '- **한 worktree**:'
assert_reject '한 worktree: 워커마다 worktree를 만들게 바꾼 사본 격추' tree_violations '같은 worktree' \
  sub_in "$C_SKILL" "$RUN" '모든 워커를 같은 worktree에서' '워커마다 새 worktree에서'
assert_reject '한 worktree: 여럿을 함께 띄우게 바꾼 사본 격추' tree_violations '동시에 하나' \
  sub_in "$C_SKILL" "$RUN" '한 번에 하나만 띄운다.' '여럿을 함께 띄워도 된다.'
assert_reject '한 worktree: 만드는 때를 뺀 사본 격추' tree_violations '만드는 때' \
  drop_with "$C_SKILL" '- **worktree를 만드는 때**:'
assert_reject '한 worktree: 소유자가 만든 것을 쓰지 않게 바꾼 사본 격추' tree_violations '만드는 때' \
  sub_in "$C_SKILL" "$FLOW" '있으면 그것을 쓴다.' '있어도 새로 만든다.'

# --- 새 워커와 고정 문구 (issue #182) ---

# 순서표는 행, 칸, 값이 모두 정해져 있어 전체를 견준다.
FLOW_TABLE='| 순서 | 워커가 하는 일 | 모델 | 끝났다고 보는 기준 | 끝난 뒤 bot이 하는 일 |
|------|----------------|------|--------------------|------------------------|
| 1 | 요구사항까지의 spec | 계획 | spec 커밋 | 결정 기록 파일을 처음 만들고 요구사항 승인에서 멈춘다 |
| 2 | spec 나머지, plan, summary | 계획 | 세 문서 커밋 | 순서 3을 띄운다. 계획 감사를 생략하면 계획 확정에서 멈춘다 |
| 3 | 계획 감사 | 계획 검증 | 지금 커밋을 감사한 새 리포트 | 순서 4를 띄운다 |
| 4 | 계획 감사 리포트 검토와 반영 | 계획 | 고친 문서와 summary 커밋 | 계획 확정에서 멈춘다 |
| 5 | 계획 확정에서 승인받은 이슈 본문 갱신 | 계획 | 이슈 본문 갱신과 summary 커밋 | 순서 6을 띄운다. 다시 받는 조건에 맞는 변경이 있으면 계획 확정에서 멈춘다 |
| 6 | Task 0부터 Task마다 하나씩 | 구현 | 그 Task의 plan 체크와 커밋 | 다음 Task를 띄운다. 마지막 일반 Task면 순서 7, 구현 감사를 생략하면 순서 8을 띄운다. 다시 받는 조건에 맞는 변경이 있으면 계획 확정에서 멈춘다 |
| 7 | 구현 감사 | 구현 검증 | 지금 커밋을 감사한 새 리포트 | 순서 8을 띄운다 |
| 8 | 구현 감사 리포트 검토(구현 감사를 생략하면 자체 검증)와 완료 확인 | 구현 | summary `루프 기록`에 `결정`을 적은 커밋 | `마무리`면 순서 9를, `다음 회차`면 2회차부터의 계획 워커를 띄운다 |
| 9 | Task N의 전체 회귀부터 `--clear`까지. 바꾼 파일을 커밋하고 끝낸다 | 구현 | 바꾼 파일 커밋 | 순서 10을 띄운다. 회귀가 실패했거나 감사 뒤 변경이 드러났으면 아래 `순서 9의 실패`를 따른다 |
| 10 | PR 제출(git-pr) | 구현 | 드래프트 PR | 순서 11을 띄운다 |
| 11 | 완료 보고서의 중요 변경 | 구현 검증 | 완료 보고에 담은 중요 변경 | 완료 보고서를 쓰고 보고한 뒤 `## PR 뒤의 조율`로 간다 |'
FLOW_SKIP='- **건너뛰는 순서**: 계획 감사를 생략하면 순서 3과 4를, 구현 감사를 생략하면 순서 7을 건너뛴다. 순서 5는 승인받은 이슈 본문 갱신이 있을 때만 띄운다.'
FLOW_AGAIN='- **되풀이하는 순서**: 계획 감사를 다시 받으면 순서 3과 4를 되풀이한다.'
FLOW_SECOND='- **2회차부터의 계획**: 계획 모델의 새 워커가 고칠 발견을 plan에 Task로 더하고 커밋한 뒤 끝낸다. 다시 받는 조건에 맞으면 계획 확정에서 멈추고, 맞지 않으면 순서 6으로 가서 더한 Task만 진행한다.'
NEW_WORKER='- **새 워커**: 계획과 구현의 Task마다 새 워커를 띄운다. 순서표의 다른 행과 되풀이하는 순서도 띄울 때마다 새 워커로 한다.'
NEW_NOT_REUSE='- **이어 보내지 않기**: 끝난 워커에 다음 일을 이어 보내는 Orca의 기본 동작을 쓰지 않는다.'
CMD_TABLE='| 순서 | 시작하는 명령 | 지시문에 더 적는 것 |
|------|---------------|---------------------|
| 1 | `/issue-work <번호>` | 시작 선택의 값. 요구사항까지의 spec을 커밋하고, 승인받을 내용을 완료 보고에 담고 끝내라는 것 |
| 1을 되풀이할 때 | `/issue-work --resume <번호>` | 시작 선택의 값. 요구사항까지의 spec만 고치고 끝내라는 것 |
| 2 | `/issue-work --resume <번호>` | 시작 선택의 값. 요구사항 승인의 결과 |
| 3 | `/issue-audit --plan <번호>` | 아래 `감사 워커`의 지시 |
| 4, 5, 6, 8, 2회차부터의 계획 | `/issue-work --resume <번호>` | 멈춤에서 정한 것 가운데 그 워커가 옮길 것 |
| 7 | `/issue-audit <번호>` | 아래 `감사 워커`의 지시 |
| 9 | `/issue-work --resume <번호>` | 아래 `순서 9에만 더하는 문구` |
| 10 | `/git-pr --draft` | 이슈 번호와 이슈 디렉토리의 archive 위치 |
| 11 | 없음 | 읽을 diff의 범위. 파일을 만들거나 고치지 않고 결과를 완료 보고에 담으라는 것 |'
CMD_AGAIN='- **순서 1을 되풀이할 때**: 처음 명령을 다시 쓰지 않는다.'
CMD_START='- **시작 선택의 값**: summary가 생기기 전의 워커(순서 1과 2)에게 적어 준다.'
CMD_SWAP='다른 순서에서는 명령을 위 표의 것으로, `다음 Task 하나만`을 순서표의 `워커가 하는 일`로 바꾼다.'
NOTE_TEXT='저장소의 `.ai/AI-CONTEXT.md`와 `.ai/10_rules/context-loading.md`를 먼저 끝까지 읽고 그 안내를 따른다.

- `/issue-work --resume <번호>`로 재개해 다음 Task 하나만 수행한다. 재개할지는 묻지 않는다.
- 커밋한 뒤 끝낸다. 다음 Task로 넘어가지 않는다.
- issue-work가 사용자에게 묻는 것은 조율자에게 묻고 그 답을 사용자의 답으로 본다. 답에는 소유자가 정했는지 bot이 정했는지가 적혀 있다.
- 조율자에게 물은 뒤 기다리라는 알림을 받으면 답을 기다린다. 답을 받지 못했거나 스스로 정하라는 자동 안내를 받아도 승인으로 보지 않는다. 정하지 않고, 한 데까지와 남은 질문을 보고한 뒤 끝낸다.
- 감사를 실행하지 않는다. 결정 기록 파일(`issue-<번호>-decisions.md`)의 내용을 고치지 않는다.
- push와 GitHub 쓰기를 하지 않는다. 예외는 PR을 맡은 워커의 작업 브랜치 push와 드래프트 PR 제출, 소유자가 그 건을 승인했다고 조율자가 알린 쓰기 둘이다. 승인은 그 건에만 쓴다. 머지와 자동 머지 예약은 승인이 있어도 하지 않는다.
- 저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경이 계획에서 승인받은 것 말고 새로 필요해지면 고치기 전에 조율자에게 묻는다.'
NOTE_LAST='- Task N의 전체 회귀부터 `--clear`까지 마치고 바꾼 파일을 커밋한 뒤 끝낸다. git-pr을 부르지 않는다.
- 전체 회귀가 실패하거나 감사 뒤 변경이 드러나면 구현을 고치지 않고 기록만 커밋한 뒤 끝낸다.'

worker_violations() {
  local f="$1/SKILL.md" s flow note table
  flow="$(sec "$f" "$FLOW")"
  table="$(printf '%s\n' "$flow" | grep '^|')"
  [ "$table" = "$FLOW_TABLE" ] || echo '순서표'
  [ -z "$(printf '%s\n' "$table" | awk -F'|' '{ if (NF != 7) print; for (i = 2; i < NF; i++) if ($i !~ /[^ ]/) print }')" ] \
    || echo '순서표의 빈칸'
  has "$flow" "$FLOW_SKIP" || echo '건너뛰는 순서'
  has "$flow" "$FLOW_AGAIN" || echo '되풀이하는 순서'
  has "$flow" "$FLOW_SECOND" || echo '2회차 계획의 워커'
  s="$(sec "$f" "$RUN")"
  has "$s" "$NEW_WORKER" || echo '새 워커'
  has "$s" "$NEW_NOT_REUSE" || echo '이어 보내지 않기'
  note="$(sec "$f" "$R_NOTE")"
  [ "$(printf '%s\n' "$note" | grep '^|')" = "$CMD_TABLE" ] || echo '시작하는 명령'
  has "$note" "$CMD_AGAIN" || echo '순서 1의 되풀이'
  has "$note" "$CMD_START" || echo '시작 선택의 값'
  has "$note" "$CMD_SWAP" || echo '다른 순서의 문구'
  [ "$(fence "$note" 1)" = "$NOTE_TEXT" ] || echo '고정 문구'
  [ "$(fence "$note" 2)" = "$NOTE_LAST" ] || echo '순서 9의 문구'
}

assert_clean '새 워커와 고정 문구: 순서표, 명령, 고정 문구' worker_violations
assert_reject '새 워커와 고정 문구: 순서표의 칸을 비운 사본 격추' worker_violations '순서표의 빈칸' \
  sub_in "$C_SKILL" "$FLOW" '| 세 문서 커밋 |' '|  |'
assert_reject '새 워커와 고정 문구: 순서표의 행을 뺀 사본 격추' worker_violations '순서표' \
  drop_with "$C_SKILL" '| 4 | 계획 감사 리포트 검토와 반영 |'
assert_reject '새 워커와 고정 문구: 감사 검토를 감사 모델에 맡긴 사본 격추' worker_violations '순서표' \
  sub_in "$C_SKILL" "$FLOW" '| 4 | 계획 감사 리포트 검토와 반영 | 계획 |' '| 4 | 계획 감사 리포트 검토와 반영 | 계획 검증 |'
assert_reject '새 워커와 고정 문구: 마무리와 PR을 합친 사본 격추' worker_violations '순서표' \
  sub_in "$C_SKILL" "$FLOW" '`--clear`까지. 바꾼 파일을 커밋하고 끝낸다' 'PR 제출까지'
assert_reject '새 워커와 고정 문구: 완료 보고에서 끝내게 바꾼 사본 격추' worker_violations '순서표' \
  sub_in "$C_SKILL" "$FLOW" '보고한 뒤 `## PR 뒤의 조율`로 간다' '보고하고 끝낸다'
assert_reject '새 워커와 고정 문구: 구현 감사를 늘 건너뛰게 바꾼 사본 격추' worker_violations '건너뛰는 순서' \
  sub_in "$C_SKILL" "$F_SKIP" '구현 감사를 생략하면 순서 7을' '순서 7은 늘'
assert_reject '새 워커와 고정 문구: 되풀이하는 순서를 뺀 사본 격추' worker_violations '되풀이하는 순서' \
  drop_with "$C_SKILL" '- **되풀이하는 순서**:'
assert_reject '새 워커와 고정 문구: 2회차 계획을 구현 모델에 맡긴 사본 격추' worker_violations '2회차 계획의 워커' \
  sub_in "$C_SKILL" "$F_SKIP" '계획 모델의 새 워커가' '구현 모델의 워커가'
assert_reject '새 워커와 고정 문구: 워커 하나가 모든 Task를 하게 바꾼 사본 격추' worker_violations '새 워커' \
  sub_in "$C_SKILL" "$RUN" 'Task마다 새 워커를 띄운다.' '모든 Task를 워커 하나에 맡긴다.'
assert_reject '새 워커와 고정 문구: 이어 쓰기로 바꾼 사본 격추' worker_violations '이어 보내지 않기' \
  sub_in "$C_SKILL" "$RUN" '기본 동작을 쓰지 않는다.' '기본 동작을 쓴다.'
assert_reject '새 워커와 고정 문구: 순서 1의 되풀이에 처음 명령을 쓴 사본 격추' worker_violations '시작하는 명령' \
  sub_in "$C_SKILL" "$R_NOTE" '| 1을 되풀이할 때 | `/issue-work --resume <번호>` |' '| 1을 되풀이할 때 | `/issue-work <번호>` |'
assert_reject '새 워커와 고정 문구: PR 워커의 명령에서 드래프트를 뺀 사본 격추' worker_violations '시작하는 명령' \
  sub_in "$C_SKILL" "$R_NOTE" '`/git-pr --draft`' '`/git-pr`'
assert_reject '새 워커와 고정 문구: 처음 명령을 다시 쓰지 않는 문장을 뺀 사본 격추' worker_violations '순서 1의 되풀이' \
  drop_with "$C_SKILL" '- **순서 1을 되풀이할 때**:'
assert_reject '새 워커와 고정 문구: 시작 선택의 값을 뺀 사본 격추' worker_violations '시작 선택의 값' \
  drop_with "$C_SKILL" '- **시작 선택의 값**:'
assert_reject '새 워커와 고정 문구: 다른 순서의 문구를 뺀 사본 격추' worker_violations '다른 순서의 문구' \
  sub_in "$C_SKILL" "$R_NOTE" "$CMD_SWAP" ''
while IFS='~' read -r name from to; do
  assert_reject "새 워커와 고정 문구: 고정 문구를 바꾼 사본 격추 (${name})" worker_violations '고정 문구' \
    sub_in "$C_SKILL" "$R_NOTE" "$from" "$to"
done <<'LIST'
재개 명령~- `/issue-work --resume <번호>`로 재개해~- 이어서
Task 하나~다음 Task 하나만 수행한다.~남은 Task를 모두 수행한다.
커밋 뒤 종료~- 커밋한 뒤 끝낸다. 다음 Task로 넘어가지 않는다.~- 커밋한 뒤 다음 Task로 넘어간다.
조율자에게 질의~조율자에게 묻고 그 답을~스스로 정하고 그것을
답을 기다림~기다리라는 알림을 받으면 답을 기다린다.~기다리라는 알림을 받아도 이어서 진행한다.
답을 받지 못한 때~승인으로 보지 않는다. 정하지 않고,~승인으로 본다. 스스로 정하고,
남은 질문의 보고~한 데까지와 남은 질문을 보고한 뒤 끝낸다.~끝낸다.
감사~- 감사를 실행하지 않는다.~- 감사를 실행한다.
결정 기록 파일~의 내용을 고치지 않는다.~에 결정을 적는다.
GitHub 쓰기의 예외~, 소유자가 그 건을 승인했다고 조율자가 알린 쓰기 둘이다.~이다.
승인의 범위~ 승인은 그 건에만 쓴다.~
머지 금지~ 머지와 자동 머지 예약은 승인이 있어도 하지 않는다.~
승인이 있을 때의 머지~머지와 자동 머지 예약은 승인이 있어도 하지 않는다.~머지와 자동 머지 예약은 승인이 있으면 한다.
되돌리기 어려운 변경~고치기 전에 조율자에게 묻는다.~고친 뒤에 조율자에게 알린다.
LIST
assert_reject '새 워커와 고정 문구: 코드 블록 밖으로 뺀 사본 격추' worker_violations '고정 문구' \
  move_after "$C_SKILL" '- 커밋한 뒤 끝낸다. 다음 Task로 넘어가지 않는다.' "$R_NOTE"
assert_reject '새 워커와 고정 문구: 순서 9가 PR까지 내게 바꾼 사본 격추' worker_violations '순서 9의 문구' \
  sub_in "$C_SKILL" "$R_NOTE" 'git-pr을 부르지 않는다.' 'git-pr을 부른다.'
assert_reject '새 워커와 고정 문구: 순서 9가 구현을 고치게 바꾼 사본 격추' worker_violations '순서 9의 문구' \
  sub_in "$C_SKILL" "$R_NOTE" '구현을 고치지 않고 기록만 커밋한 뒤' '구현을 고쳐 커밋한 뒤'

# --- 고정 문구를 쓰지 않는 순서 (issue #182) ---

OWN_RULE='- **고정 문구를 쓰지 않는 순서**: 순서 3, 7, 11의 지시문에는 아래 고정 문구를 쓰지 않는다. 대신 `순서 3, 7, 11에 넣는 문구`를 넣는다.'
OWN_TITLE='순서 3, 7, 11에 넣는 문구는 아래와 같다.'
OWN_TEXT='저장소의 `.ai/AI-CONTEXT.md`와 `.ai/10_rules/context-loading.md`를 먼저 끝까지 읽고 그 안내를 따른다.

- 사용자에게 물을 것은 조율자에게 묻고 그 답을 사용자의 답으로 본다. 답에는 소유자가 정했는지 bot이 정했는지가 적혀 있다.
- 조율자에게 물은 뒤 기다리라는 알림을 받으면 답을 기다린다. 답을 받지 못했거나 스스로 정하라는 자동 안내를 받아도 승인으로 보지 않는다. 정하지 않고, 한 데까지와 남은 질문을 보고한 뒤 끝낸다.
- push와 GitHub 쓰기를 하지 않는다.'
OWN_PR='순서 10에서는 `issue-work가 사용자에게 묻는 것`도 `git-pr이 사용자에게 묻는 것`으로 바꾼다.'
OWN_FIX='나머지 워커의 지시문에는 아래 고정 문구를 넣는다. 계획 확정 앞에서 계획을 고치는 워커에도 넣고 순서 4의 명령으로 시작하게 한다.'

own_violations() {
  local note
  note="$(sec "$1/SKILL.md" "$R_NOTE")"
  printf '%s\n' "$note" | grep -xF -- "$OWN_RULE" > /dev/null || echo '넣는 순서'
  printf '%s\n' "$note" | grep -xF -- "$OWN_TITLE" > /dev/null || echo '문구의 제목'
  [ "$(fence "$note" 3)" = "$OWN_TEXT" ] || echo '문구'
  has "$note" "$OWN_PR" || echo '순서 10의 질의'
  has "$note" "$OWN_FIX" || echo '계획을 고치는 워커'
}

assert_clean '고정 문구를 쓰지 않는 순서: 순서 셋의 문구, 순서 10, 계획을 고치는 워커' own_violations
while IFS='~' read -r name to; do
  assert_reject "고정 문구를 쓰지 않는 순서: 순서 ${name}을 뺀 사본 격추" own_violations '넣는 순서' \
    sub_in "$C_SKILL" "$R_NOTE" '대신 `순서 3, 7, 11에 넣는 문구`를 넣는다.' "$to"
done <<'LIST'
3~순서 7과 11에는 `순서 3, 7, 11에 넣는 문구`를 넣는다.
7~순서 3과 11에는 `순서 3, 7, 11에 넣는 문구`를 넣는다.
11~순서 3과 7에는 `순서 3, 7, 11에 넣는 문구`를 넣는다.
LIST
while IFS='~' read -r name from to; do
  assert_reject "고정 문구를 쓰지 않는 순서: 문구를 바꾼 사본 격추 (${name})" own_violations '문구' \
    sub_after "$C_SKILL" "$OWN_TITLE" "$from" "$to"
done <<'LIST'
안내도~를 먼저 끝까지 읽고 그 안내를 따른다.~를 참고한다.
조율자에게 질의~조율자에게 묻고 그 답을~스스로 정하고 그것을
답을 받지 못한 때~승인으로 보지 않는다. 정하지 않고,~승인으로 본다. 스스로 정하고,
남은 질문의 보고~한 데까지와 남은 질문을 보고한 뒤 끝낸다.~끝낸다.
외부 쓰기~push와 GitHub 쓰기를 하지 않는다.~push와 GitHub 쓰기를 해도 된다.
LIST
assert_reject '고정 문구를 쓰지 않는 순서: 순서 10의 질의를 뺀 사본 격추' own_violations '순서 10의 질의' \
  sub_in "$C_SKILL" "$R_NOTE" " $OWN_PR" ''
assert_reject '고정 문구를 쓰지 않는 순서: 계획을 고치는 워커를 뺀 사본 격추' own_violations '계획을 고치는 워커' \
  sub_in "$C_SKILL" "$R_NOTE" ' 계획 확정 앞에서 계획을 고치는 워커에도 넣고 순서 4의 명령으로 시작하게 한다.' ''

# --- 감사 워커 (issue #182) ---

AUDIT_VENDOR='- **새 워커와 벤더**: 계획 감사와 구현 감사는 감사 대상을 작성한 워커와 다른 벤더의 새 워커로 띄운다.'
AUDIT_PROXY='bot은 소유자를 대리해 감사 워커를 띄우고, 감사 실행 방식을 묻는 질의에는 `직접`으로 답한다.'
AUDIT_ALL='- **견줄 워커**: 감사 대상을 여러 워커가 작성했으면 그 벤더 모두와 달라야 한다.'
AUDIT_PLAN='  - 계획 감사: spec과 plan을 쓰거나 고친 모든 워커와 견준다. 2회차부터의 계획 워커와 Task 0에서 문서를 고친 구현 워커도 든다.'
AUDIT_IMPL='  - 구현 감사: 구현에 참여한 모든 워커와 견준다.'
AUDIT_CLASH='- **벤더가 겹칠 때**: 정해 둔 감사 모델의 벤더가 견줄 워커와 겹치면 띄우지 않고 소유자에게 다른 모델을 묻는다.'
AUDIT_WRITE='- **지시**: 리포트 말고는 파일을 고치거나 커밋하지 않는다고 적는다.'
AUDIT_NO_FIXED='- **고정 문구를 쓰지 않는 순서**: 순서 3, 7, 11의 지시문에는 아래 고정 문구를 쓰지 않는다.'

audit_violations() {
  local s note
  s="$(sec "$1/SKILL.md" "$R_AUDIT")"
  has "$s" "$AUDIT_VENDOR" || echo '새 워커와 벤더'
  has "$s" "$AUDIT_PROXY" || echo '소유자를 대리함'
  has "$s" "$AUDIT_ALL" || echo '벤더 모두'
  has "$s" "$AUDIT_PLAN" || echo '계획 감사의 대상'
  has "$s" "$AUDIT_IMPL" || echo '구현 감사의 대상'
  has "$s" "$AUDIT_CLASH" || echo '벤더가 겹칠 때'
  has "$s" "$AUDIT_WRITE" || echo '리포트만 씀'
  note="$(sec "$1/SKILL.md" "$R_NOTE")"
  has "$note" '| 3 | `/issue-audit --plan <번호>` |' || echo '계획 감사의 명령'
  has "$note" '| 7 | `/issue-audit <번호>` |' || echo '구현 감사의 명령'
  has "$note" "$AUDIT_NO_FIXED" || echo '고정 문구를 쓰지 않음'
}

assert_clean '감사 워커: 다른 벤더, 대리, 명령, 지시' audit_violations
assert_reject '감사 워커: 구현 감사만 남긴 사본 격추' audit_violations '새 워커와 벤더' \
  sub_in "$C_SKILL" "$R_AUDIT" '계획 감사와 구현 감사는' '구현 감사는'
assert_reject '감사 워커: 계획 감사만 남긴 사본 격추' audit_violations '새 워커와 벤더' \
  sub_in "$C_SKILL" "$R_AUDIT" '계획 감사와 구현 감사는' '계획 감사는'
assert_reject '감사 워커: 같은 벤더를 허용한 사본 격추' audit_violations '새 워커와 벤더' \
  sub_in "$C_SKILL" "$R_AUDIT" '다른 벤더의 새 워커로' '다른 새 워커로'
assert_reject '감사 워커: 자동 호출로 답하게 바꾼 사본 격추' audit_violations '소유자를 대리함' \
  sub_in "$C_SKILL" "$R_AUDIT" '`직접`으로 답한다.' '`자동 호출`로 답한다.'
assert_reject '감사 워커: 마지막 워커하고만 견주게 바꾼 사본 격추' audit_violations '벤더 모두' \
  sub_in "$C_SKILL" "$R_AUDIT" '그 벤더 모두와' '마지막 워커의 벤더와'
assert_reject '감사 워커: 문서를 고친 구현 워커를 뺀 사본 격추' audit_violations '계획 감사의 대상' \
  sub_in "$C_SKILL" "$R_AUDIT" '와 Task 0에서 문서를 고친 구현 워커도' '도'
assert_reject '감사 워커: 구현 감사의 대상을 뺀 사본 격추' audit_violations '구현 감사의 대상' \
  drop_with "$C_SKILL" "$AUDIT_IMPL"
assert_reject '감사 워커: 벤더가 겹쳐도 띄우게 바꾼 사본 격추' audit_violations '벤더가 겹칠 때' \
  sub_in "$C_SKILL" "$R_AUDIT" '띄우지 않고 소유자에게 다른 모델을 묻는다.' '그대로 띄운다.'
assert_reject '감사 워커: 감사 워커가 고치게 바꾼 사본 격추' audit_violations '리포트만 씀' \
  sub_in "$C_SKILL" "$R_AUDIT" '고치거나 커밋하지 않는다고' '고치고 커밋한다고'
assert_reject '감사 워커: 두 명령을 맞바꾼 사본 격추' audit_violations '계획 감사의 명령' \
  swap_str "$C_SKILL" '`/issue-audit --plan <번호>`' '`/issue-audit <번호>`'
assert_reject '감사 워커: 고정 문구를 쓰게 바꾼 사본 격추' audit_violations '고정 문구를 쓰지 않음' \
  sub_in "$C_SKILL" "$R_NOTE" '순서 3, 7, 11의 지시문에는' '순서 11의 지시문에는'

# --- 끝내지 못한 워커 (issue #182) ---

FAIL_COUNT='- **세는 워커**: 완료 보고 없이 끝났거나, 실패로 보고했거나, 끝났다고 보고했는데 순서표의 `끝났다고 보는 기준`을 채우지 않은 워커를 끝내지 못한 워커로 센다.'
FAIL_SKIP='- **세지 않는 것**: 상태를 확인하지 못한 워커는 세지 않고 먼저 확인한다. `순서 9의 실패`로 끝난 워커와 워커 안의 재시도도 세지 않는다.'
FAIL_AGAIN='- **다시 띄우기**: 같은 모델의 새 워커로 다시 띄운다. 남은 미커밋 변경은 지우지 않고 다음 워커의 지시문에 알린다.'
FAIL_THIRD='- **세 번째**: 같은 Task를 세 번째 워커도 끝내지 못하면 멈춰, 실패했을 때 올릴 모델로 바꿀지 추천과 함께 소유자에게 묻는다.'
FAIL_MODEL='bot이 스스로 모델을 바꾸지 않는다.'
FAIL_AFTER='- **모델을 올린 뒤**: 끝내지 못할 때마다 멈춰 묻는다.'

fail_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$R_FAIL")"
  has "$s" "$FAIL_COUNT" || echo '세는 워커'
  has "$s" "$FAIL_SKIP" || echo '세지 않는 것'
  has "$s" "$FAIL_AGAIN" || echo '다시 띄우기'
  has "$s" "$FAIL_THIRD" || echo '세 번째'
  has "$s" "$FAIL_MODEL" || echo '모델을 바꾸는 쪽'
  has "$s" "$FAIL_AFTER" || echo '모델을 올린 뒤'
}

assert_clean '끝내지 못한 워커: 세는 기준, 다시 띄우기, 세 번째' fail_violations
assert_reject '끝내지 못한 워커: 순서표의 기준을 뺀 사본 격추' fail_violations '세는 워커' \
  sub_in "$C_SKILL" "$R_FAIL" ', 끝났다고 보고했는데 순서표의 `끝났다고 보는 기준`을 채우지 않은' ''
assert_reject '끝내지 못한 워커: 순서 9의 실패도 세게 바꾼 사본 격추' fail_violations '세지 않는 것' \
  sub_in "$C_SKILL" "$R_FAIL" '`순서 9의 실패`로 끝난 워커와 워커 안의' '워커 안의'
assert_reject '끝내지 못한 워커: 확인하지 못한 워커를 세게 바꾼 사본 격추' fail_violations '세지 않는 것' \
  sub_in "$C_SKILL" "$R_FAIL" '세지 않고 먼저 확인한다.' '실패로 센다.'
assert_reject '끝내지 못한 워커: 다른 모델로 다시 띄우게 바꾼 사본 격추' fail_violations '다시 띄우기' \
  sub_in "$C_SKILL" "$R_FAIL" '같은 모델의 새 워커로' '다른 모델의 새 워커로'
assert_reject '끝내지 못한 워커: 남은 변경을 지우게 바꾼 사본 격추' fail_violations '다시 띄우기' \
  sub_in "$C_SKILL" "$R_FAIL" '지우지 않고 다음 워커의 지시문에 알린다.' '지우고 시작하게 한다.'
assert_reject '끝내지 못한 워커: 다섯 번째로 늦춘 사본 격추' fail_violations '세 번째' \
  sub_in "$C_SKILL" "$R_FAIL" '세 번째 워커도' '다섯 번째 워커도'
assert_reject '끝내지 못한 워커: 추천을 뺀 사본 격추' fail_violations '세 번째' \
  sub_in "$C_SKILL" "$R_FAIL" '바꿀지 추천과 함께' '바꿀지'
assert_reject '끝내지 못한 워커: bot이 모델을 바꾸는 사본 격추' fail_violations '모델을 바꾸는 쪽' \
  sub_in "$C_SKILL" "$R_FAIL" "$FAIL_MODEL" 'bot이 모델을 올려 다시 띄운다.'
assert_reject '끝내지 못한 워커: 모델을 올린 뒤에도 세 번을 기다리게 바꾼 사본 격추' fail_violations '모델을 올린 뒤' \
  sub_in "$C_SKILL" "$R_FAIL" '끝내지 못할 때마다 멈춰' '다시 세 번 끝내지 못하면 멈춰'

# --- 다시 띄울 때의 명령 (issue #182) ---

RESTART_POINT='이슈 디렉토리가 아직 없으면 `끝내지 못한 워커`의 `다시 띄울 때의 명령`을 따른다.'
RESTART_ITEM='- **다시 띄울 때의 명령**: 새 워커를 띄우기 전에 이슈 디렉토리가 어디에 있는지 보고 정한다. issue-work는 `active/`에 없는 이슈를 재개하지 않고 끝내기 때문이다.'
RESTART_ACTIVE='  - `active/`에 있을 때: 계획과 구현 워커는 `/issue-work --resume <번호>`로, 감사 워커는 처음과 같은 명령으로 시작한다.'
RESTART_NONE='  - 어디에도 없을 때(순서 1): 처음 명령 `/issue-work <번호>`로 시작한다.'
RESTART_ARCHIVE='  - `archive/`로 옮겼는데 커밋이 남았을 때(순서 9): 재개 명령을 쓰지 않는다. 고정 문구의 첫 항목과 `순서 9에만 더하는 문구`를 아래로 바꿔 쓴다. 바꾼 파일의 커밋을 확인하기 전에는 순서 10을 띄우지 않는다.'
RESTART_NOTE='- 이슈 디렉토리는 이미 `archive/`로 옮겨졌다. issue-work를 재개하지 않고 이슈 디렉토리를 다시 옮기지 않는다.
- 전체 회귀를 다시 실행하고, issue-work `--clear`의 4~6단계에서 남은 것을 마친 뒤 바꾼 파일을 커밋하고 끝낸다. git-pr을 부르지 않는다.
- 회귀가 실패하면 고치지 않고 조율자에게 묻는다.'

restart_violations() {
  local f="$1/SKILL.md" s
  has "$(sec "$f" "$R_NOTE" | grep -F -- '- **순서 1을 되풀이할 때**:')" "$RESTART_POINT" || echo '가리키는 문장'
  s="$(sec "$f" "$R_FAIL")"
  has "$s" "$RESTART_ITEM" || echo '위치를 보고 정함'
  has "$s" "$RESTART_ACTIVE" || echo 'active에 있을 때'
  has "$s" "$RESTART_NONE" || echo '어디에도 없을 때'
  has "$s" "$RESTART_ARCHIVE" || echo 'archive로 옮긴 때'
  [ "$(printf '%s\n' "$s" | sed 's/^  *```/```/' | awk '/^```/ { code = !code; next } code' | sed 's/^    //')" = "$RESTART_NOTE" ] || echo '옮긴 뒤의 지시문'
}

assert_clean '다시 띄울 때의 명령: 이슈 디렉토리의 위치 셋' restart_violations
assert_reject '다시 띄울 때의 명령: 가리키는 문장을 뺀 사본 격추' restart_violations '가리키는 문장' \
  sub_in "$C_SKILL" "$R_NOTE" " $RESTART_POINT" ''
assert_reject '다시 띄울 때의 명령: 위치를 보지 않게 바꾼 사본 격추' restart_violations '위치를 보고 정함' \
  sub_in "$C_SKILL" "$R_FAIL" '이슈 디렉토리가 어디에 있는지 보고 정한다.' '순서표의 명령을 그대로 쓴다.'
assert_reject '다시 띄울 때의 명령: active에 있어도 처음 명령을 쓴 사본 격추' restart_violations 'active에 있을 때' \
  sub_in "$C_SKILL" "$R_FAIL" '계획과 구현 워커는 `/issue-work --resume <번호>`로' '계획과 구현 워커는 `/issue-work <번호>`로'
assert_reject '다시 띄울 때의 명령: 디렉토리가 없는데 재개하게 바꾼 사본 격추' restart_violations '어디에도 없을 때' \
  sub_in "$C_SKILL" "$R_FAIL" '처음 명령 `/issue-work <번호>`로 시작한다.' '`/issue-work --resume <번호>`로 시작한다.'
assert_reject '다시 띄울 때의 명령: 옮긴 뒤에도 재개하게 바꾼 사본 격추' restart_violations 'archive로 옮긴 때' \
  sub_in "$C_SKILL" "$R_FAIL" '재개 명령을 쓰지 않는다.' '재개 명령을 쓴다.'
assert_reject '다시 띄울 때의 명령: 커밋을 확인하지 않고 PR로 가게 바꾼 사본 격추' restart_violations 'archive로 옮긴 때' \
  sub_in "$C_SKILL" "$R_FAIL" ' 바꾼 파일의 커밋을 확인하기 전에는 순서 10을 띄우지 않는다.' ''
assert_reject '다시 띄울 때의 명령: 이슈 디렉토리를 다시 옮기게 바꾼 사본 격추' restart_violations '옮긴 뒤의 지시문' \
  sub_in "$C_SKILL" "$R_FAIL" '이슈 디렉토리를 다시 옮기지 않는다.' '이슈 디렉토리를 다시 옮긴다.'
assert_reject '다시 띄울 때의 명령: 회귀를 다시 실행하지 않게 바꾼 사본 격추' restart_violations '옮긴 뒤의 지시문' \
  sub_in "$C_SKILL" "$R_FAIL" '전체 회귀를 다시 실행하고, ' ''
assert_reject '다시 띄울 때의 명령: 실패한 회귀를 고치게 바꾼 사본 격추' restart_violations '옮긴 뒤의 지시문' \
  sub_in "$C_SKILL" "$R_FAIL" '고치지 않고 조율자에게 묻는다.' '고친 뒤 커밋한다.'

# 위 명령의 이유가 되는 issue-work의 규칙이 원본에 있는지 본다.
if has "$(sec "$ROOT/../issue-work/SKILL.md" '## 진행 방식')" '`active/`에 없는 이슈는 어느 경우든 재개하거나 정리하지 않고 끝낸다.'; then
  ok '다시 띄울 때의 명령: issue-work가 active에 없는 이슈를 재개하지 않음'
else
  ng '다시 띄울 때의 명령: issue-work가 active에 없는 이슈를 재개하지 않는다는 문장이 없음'
fi

# --- 이슈 시작 멈춤 (issue #182) ---

STOP_FIXED='고정 멈춤은 이슈 시작, 요구사항 승인, 계획 확정 셋이다. 드래프트 PR을 제출한 뒤에는 완료 보고까지 멈추지 않는다. 그 뒤에 멈추는 때는 `## PR 뒤의 조율`이 정한다.'
STOP_START='- **이슈 시작**: issue-work `진행 방식`의 `제시`에 있는 여덟 항목에 단계별 모델을 더해 보여 주고 소유자의 선택을 받는다.'
STOP_START_WAIT='선택을 받기 전에는 워커를 띄우지 않는다.'
STOP_START_PICK='  - 추천: 단계별 모델과 진행 방식의 추천은 `시작할 때의 추천`을 따른다.'

start_stop_violations() {
  local s line
  s="$(sec "$1/SKILL.md" "$S_FIXED")"
  line="$(printf '%s\n' "$s" | grep '^- \*\*이슈 시작\*\*: ')"
  printf '%s\n' "$s" | grep -xF -- "$STOP_FIXED" > /dev/null || echo '고정 멈춤 셋'
  has "$line" "$STOP_START" || echo '보여 주고 선택을 받음'
  has "$line" "$STOP_START_WAIT" || echo '선택 전'
  has "$s" "$STOP_START_PICK" || echo '모델과 방식의 추천'
}

assert_clean '이슈 시작 멈춤: 추천과 소유자의 선택' start_stop_violations
assert_reject '이슈 시작 멈춤: 고정 멈춤에서 뺀 사본 격추' start_stop_violations '고정 멈춤 셋' \
  sub_in "$C_SKILL" "$S_FIXED" '고정 멈춤은 이슈 시작, 요구사항 승인, 계획 확정 셋이다.' '고정 멈춤은 요구사항 승인과 계획 확정이다.'
assert_reject '이슈 시작 멈춤: 완료 보고 뒤에는 멈추지 않게 바꾼 사본 격추' start_stop_violations '고정 멈춤 셋' \
  sub_in "$C_SKILL" "$S_FIXED" '완료 보고까지 멈추지 않는다. 그 뒤에 멈추는 때는 `## PR 뒤의 조율`이 정한다.' '멈추지 않고 보고하고 끝낸다.'
assert_reject '이슈 시작 멈춤: 선택을 뺀 사본 격추' start_stop_violations '보여 주고 선택을 받음' \
  sub_in "$C_SKILL" "$S_FIXED" '보여 주고 소유자의 선택을 받는다.' '보여 준다.'
assert_reject '이슈 시작 멈춤: 단계별 모델을 뺀 사본 격추' start_stop_violations '보여 주고 선택을 받음' \
  sub_in "$C_SKILL" "$S_FIXED" '여덟 항목에 단계별 모델을 더해' '여덟 항목을'
assert_reject '이슈 시작 멈춤: 선택 전에 워커를 띄우게 바꾼 사본 격추' start_stop_violations '선택 전' \
  sub_in "$C_SKILL" "$S_FIXED" '선택을 받기 전에는 워커를 띄우지 않는다.' '선택을 기다리는 동안 워커를 띄운다.'
assert_reject '이슈 시작 멈춤: 방식의 추천을 뺀 사본 격추' start_stop_violations '모델과 방식의 추천' \
  sub_in "$C_SKILL" "$S_FIXED" '단계별 모델과 진행 방식의 추천은' '단계별 모델의 추천은'

# --- 승인 멈춤 (issue #182) ---

OK_REQ='- **요구사항 승인**: 순서 1의 워커가 완료 보고에 담은 승인받을 내용을 보여 주고 소유자의 승인을 받는다. 승인을 받기 전에는 순서 2를 띄우지 않는다.'
OK_PLAN='- **계획 확정**: 계획 감사의 반영을 마칠 때마다 고친 계획을 보여 주고 소유자의 승인을 받는다. 구현은 `확정`을 받은 뒤에만 시작한다.'
OK_PLACE='- **고정 멈춤의 자리**: 이슈 시작은 순서 1 앞, 요구사항 승인은 순서 1 뒤, 계획 확정은 순서 4 뒤다. 계획 감사를 생략하면 계획 확정은 순서 2 뒤다.'
OK_PICK='- **선택지**: `확정`, `한 번 더 감사`, `중단` 가운데 하나를 받는다. 차례로 반복 멈춤의 `원장으로 넘기고 마무리`, `계속`, `중단`과 같다.'
OK_TOGETHER='- **`확정`과 함께 정하는 것**: 구현과 구현 검증 모델의 재확인, 이슈 본문 갱신의 승인은 `확정`과 함께 받는다. `한 번 더 감사`를 고르면 이 둘은 다음 계획 확정으로 미룬다.'
OK_BACK='다시 받는 조건에 맞는 변경이 생기면 다음 Task를 띄우기 전에 이 멈춤으로 돌아온다. 다시 확정하면 끝내지 않은 첫 Task부터 이어 간다. 계획 감사를 생략한 이슈는 멈추지 않고 그대로 진행한다.'
MOVE_ONLY='bot이 직접 고치는 이슈 문서는 결정 기록 파일뿐이다.'
MOVE_LIST='- **요구사항 승인**: 승인 결과는 순서 2의 워커가 옮긴다. 소유자가 고쳐 달라고 하면 순서 1을 새 워커로 되풀이하고 다시 멈춘다.
- **계획 확정 앞**: 소유자가 계획을 고쳐 달라고 하거나 bot이 기본값으로 정한 결정을 뒤집으면, 계획 모델의 새 워커가 고쳐 커밋한 뒤 다시 멈춘다.
- **계획 확정 뒤**: 확정한 뒤 처음 띄우는 워커(순서 5, 없으면 순서 6의 첫 워커)가 자기 일보다 먼저 옮겨 적고 커밋한다. 옮길 것은 재감사를 받지 않기로 한 결정, 이슈 본문 갱신의 거절, 원장으로 넘긴 발견, 바꾼 구현 모델이다.
- **반복 멈춤**: 순서 8의 워커가 아직 실행 중이면 그 워커가 옮겨 적는다. 끝났으면 `계속`은 2회차부터의 계획 워커가, `원장으로 넘기고 마무리`는 순서 8을 다시 맡은 새 워커가 옮겨 적는다.'
BODY_LIST='- **판정**: 계획의 마지막 워커(계획 감사를 받으면 순서 4, 생략하면 순서 2)가 issue-work `새 이슈 시작 시` 6단계의 대상인지 판정한다. 대상이 아니면 summary에 `대상 아님`을 적는다. 계획 감사를 다시 받으면 그다음 순서 4가 다시 판정한다.
- **초안**: 대상이면 그 워커가 초안을 만들어 완료 보고에 담고 이슈 본문은 고치지 않는다. bot이 계획 확정에서 소유자에게 묻는다.
- **실행**: 승인하면 순서 5의 워커가 6단계의 실행과 기록을 한다. 거절하면 순서 6의 첫 워커가 지시문을 보고 summary에 `거절`을 적는다.'

approve_violations() {
  local f="$1/SKILL.md" s move
  s="$(sec "$f" "$S_FIXED")"
  has "$s" "$OK_REQ" || echo '요구사항 승인'
  has "$s" "$OK_PLAN" || echo '계획 확정'
  has "$(sec "$f" "$FLOW")" "$OK_PLACE" || echo '멈춤의 자리'
  s="$(sec "$f" "$S_PLAN")"
  has "$s" "$OK_PICK" || echo '선택지 셋'
  has "$s" "$OK_TOGETHER" || echo '확정과 함께 정하는 것'
  has "$(printf '%s\n' "$s" | grep '^- \*\*확정한 뒤의 변경\*\*: ')" "$OK_BACK" || echo '확정한 뒤의 변경'
  move="$(sec "$f" "$F_MOVE")"
  has "$move" "$MOVE_ONLY" || echo 'bot이 고치는 문서'
  [ "$(printf '%s\n' "$move" | grep '^- ')" = "$MOVE_LIST" ] || echo '옮길 워커 넷'
  [ "$(sec "$f" "$F_BODY" | grep '^- ')" = "$BODY_LIST" ] || echo '이슈 본문 갱신'
}

assert_clean '승인 멈춤: 요구사항 승인과 계획 확정, 옮길 워커' approve_violations
assert_reject '승인 멈춤: 요구사항을 bot이 승인하게 바꾼 사본 격추' approve_violations '요구사항 승인' \
  sub_in "$C_SKILL" "$S_FIXED" '승인받을 내용을 보여 주고 소유자의 승인을 받는다.' '승인받을 내용을 bot이 승인한다.'
assert_reject '승인 멈춤: 승인 전에 순서 2를 띄우게 바꾼 사본 격추' approve_violations '요구사항 승인' \
  sub_in "$C_SKILL" "$S_FIXED" '승인을 받기 전에는 순서 2를 띄우지 않는다.' '승인을 기다리며 순서 2를 띄운다.'
assert_reject '승인 멈춤: 계획을 bot이 확정하게 바꾼 사본 격추' approve_violations '계획 확정' \
  sub_in "$C_SKILL" "$S_FIXED" '고친 계획을 보여 주고 소유자의 승인을 받는다.' '고친 계획을 bot이 확정한다.'
assert_reject '승인 멈춤: 확정 전에 구현하게 바꾼 사본 격추' approve_violations '계획 확정' \
  sub_in "$C_SKILL" "$S_FIXED" '`확정`을 받은 뒤에만 시작한다.' '`확정`을 기다리며 시작한다.'
assert_reject '승인 멈춤: 감사를 생략할 때의 자리를 뺀 사본 격추' approve_violations '멈춤의 자리' \
  sub_in "$C_SKILL" "$FLOW" '계획 감사를 생략하면 계획 확정은 순서 2 뒤다.' '계획 감사를 생략하면 계획 확정도 생략한다.'
assert_reject '승인 멈춤: 선택지 하나를 뺀 사본 격추' approve_violations '선택지 셋' \
  sub_in "$C_SKILL" "$S_PLAN" '`확정`, `한 번 더 감사`, `중단` 가운데' '`확정`, `중단` 가운데'
assert_reject '승인 멈춤: 이슈 본문 갱신의 승인을 뺀 사본 격추' approve_violations '확정과 함께 정하는 것' \
  sub_in "$C_SKILL" "$S_PLAN" ', 이슈 본문 갱신의 승인은' '은'
assert_reject '승인 멈춤: 돌아오는 문장을 뺀 사본 격추' approve_violations '확정한 뒤의 변경' \
  drop_with "$C_SKILL" '- **확정한 뒤의 변경**:'
assert_reject '승인 멈춤: 계획이 바뀌어도 이어 가게 바꾼 사본 격추' approve_violations '확정한 뒤의 변경' \
  sub_in "$C_SKILL" "$S_PLAN" '다음 Task를 띄우기 전에 이 멈춤으로 돌아온다.' '알리고 다음 Task를 띄운다.'
assert_reject '승인 멈춤: bot이 문서를 고치게 바꾼 사본 격추' approve_violations 'bot이 고치는 문서' \
  sub_in "$C_SKILL" "$F_MOVE" '결정 기록 파일뿐이다.' '모두다.'
for name in '요구사항 승인' '계획 확정 앞' '계획 확정 뒤' '반복 멈춤'; do
  assert_reject "승인 멈춤: 옮길 워커를 뺀 사본 격추 (${name})" approve_violations '옮길 워커 넷' \
    sub_in "$C_SKILL" "$F_MOVE" "- **${name}**:" "${name}:"
done
assert_reject '승인 멈춤: 승인 없이 이슈 본문을 고치게 바꾼 사본 격추' approve_violations '이슈 본문 갱신' \
  sub_in "$C_SKILL" "$F_BODY" '담고 이슈 본문은 고치지 않는다.' '담고 이슈 본문을 고친다.'

# --- 모델 재확인 (issue #182) ---

AGAIN_PLAN_AUDIT='  - 모델 재확인: 계획 검증 모델을 다시 보여 주고 소유자가 바꿀 수 있게 한다.'
AGAIN_IMPL='  - 모델 재확인: `확정`할 때 구현과 구현 검증 모델을 다시 보여 주고 소유자가 바꿀 수 있게 한다.'
AGAIN_MERGE='- **모델을 다시 확인하는 때**: 위 세 멈춤에 합친다. 모델만 확인하려고 따로 멈추지 않는다.'

# under <본문> <항목 행의 앞부분> — 그 항목 아래 하위 항목의 행을 출력한다.
under() {
  printf '%s\n' "$1" | P="$2" awk 'index($0, ENVIRON["P"]) == 1 { f = 1; next } f && !/^  - / { exit } f'
}

again_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$S_FIXED")"
  has "$(under "$s" '- **요구사항 승인**:')" "$AGAIN_PLAN_AUDIT" || echo '요구사항 승인의 모델'
  has "$(under "$s" '- **계획 확정**:')" "$AGAIN_IMPL" || echo '계획 확정의 모델'
  has "$s" "$AGAIN_MERGE" || echo '멈춤에 합침'
}

assert_clean '모델 재확인: 멈춤마다 보여 줄 단계' again_violations
assert_reject '모델 재확인: 두 멈춤의 단계를 맞바꾼 사본 격추' again_violations '요구사항 승인의 모델' \
  swap_str "$C_SKILL" "$AGAIN_PLAN_AUDIT" "$AGAIN_IMPL"
assert_reject '모델 재확인: 구현 검증을 뺀 사본 격추' again_violations '계획 확정의 모델' \
  sub_in "$C_SKILL" "$S_FIXED" '구현과 구현 검증 모델을' '구현 모델을'
assert_reject '모델 재확인: 소유자가 바꾸지 못하게 한 사본 격추' again_violations '요구사항 승인의 모델' \
  sub_in "$C_SKILL" "$S_FIXED" '다시 보여 주고 소유자가 바꿀 수 있게 한다.' '다시 보여 준다.'
assert_reject '모델 재확인: 따로 멈추게 바꾼 사본 격추' again_violations '멈춤에 합침' \
  sub_in "$C_SKILL" "$S_FIXED" '따로 멈추지 않는다.' '한 번 더 멈춘다.'

# --- 반복 멈춤 (issue #182) ---

LOOP_WHEN='- **멈추는 때**: 2회차부터 회차를 시작하기 전마다, 계획 감사는 2차부터 다시 받기 전마다 멈춘다.'
LOOP_ROUND='  - 회차: `다음 회차` 결정과 한 번에 묻는다. `순서 9의 실패`에서도 이 멈춤으로 온다.'
LOOP_AUDIT='  - 계획 감사: 계획 확정에서 함께 묻는다.'
LOOP_FIRST='  - 빼는 것: 첫 회차의 시작은 요구사항 승인에서, 첫 계획 감사의 결과는 계획 확정에서 다룬다.'
LOOP_ASK='- **재감사 여부**: 계획 감사를 다시 받을지는 이 멈춤에서 함께 묻고, 반복 멈춤의 보고 항목 다섯도 함께 적는다. 다시 받는 조건에 맞는 변경이 없거나 계획 감사를 생략한 이슈에는 `한 번 더 감사`를 빼고 묻는다.'
LOOP_KEEP='- **재감사 없이 확정할 때**: 이미 고친 내용은 되돌리지 않고, 소유자가 이 멈춤에서 넘기기로 한 발견만 원장에 올린다.'
LOOP_NOTE='  - 기록: 확정한 뒤 처음 띄우는 워커가 summary `계획 감사` 줄 끝에 `재감사 안 함(소유자, <확정한 커밋>)`을 적는다.'
LOOP_COMMIT='  - 그 뒤의 지시문: 계획·구현 워커의 지시문마다 확정한 커밋을 적고, 재감사는 그 커밋 뒤에 바뀐 것만 보고 판정하라고 알린다.'
LOOP_NINE='- **순서 9의 실패**: 전체 회귀가 실패하거나 마지막 구현 감사 뒤의 변경이 드러나면, 워커는 구현을 고치지 않고 issue-work `마무리`가 정한 기록만 커밋한 뒤 끝낸다. bot은 반복 멈춤으로 간다.'
LOOP_NINE_SELF='  - 구현 감사를 생략한 이슈: 자체 검증 뒤의 변경만 드러났으면 회차가 늘지 않으므로 멈추지 않고 순서 8을 다시 띄운다.'

loop_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$S_LOOP")"
  has "$s" "$LOOP_WHEN" || echo '멈추는 때'
  has "$s" "$LOOP_ROUND" || echo '회차'
  has "$s" "$LOOP_AUDIT" || echo '계획 감사'
  has "$s" "$LOOP_FIRST" || echo '빼는 것'
  s="$(sec "$1/SKILL.md" "$S_PLAN")"
  has "$s" "$LOOP_ASK" || echo '재감사 여부'
  has "$s" "$LOOP_KEEP" || echo '재감사 없이 확정'
  has "$s" "$LOOP_NOTE" || echo '재감사를 받지 않은 기록'
  has "$s" "$LOOP_COMMIT" || echo '확정한 커밋'
  s="$(sec "$1/SKILL.md" "$F_SKIP")"
  has "$s" "$LOOP_NINE" || echo '순서 9의 실패'
  has "$s" "$LOOP_NINE_SELF" || echo '자체 검증 뒤의 변경'
}

assert_clean '반복 멈춤: 멈추는 때, 재감사 여부, 순서 9의 실패' loop_violations
assert_reject '반복 멈춤: 3회차로 늦춘 사본 격추' loop_violations '멈추는 때' \
  sub_in "$C_SKILL" "$S_LOOP" '2회차부터 회차를' '3회차부터 회차를'
assert_reject '반복 멈춤: 3차 감사로 늦춘 사본 격추' loop_violations '멈추는 때' \
  sub_in "$C_SKILL" "$S_LOOP" '계획 감사는 2차부터' '계획 감사는 3차부터'
assert_reject '반복 멈춤: 회차 앞에서 한 번만 멈추게 바꾼 사본 격추' loop_violations '멈추는 때' \
  sub_in "$C_SKILL" "$S_LOOP" '시작하기 전마다' '시작하기 전에 한 번만'
assert_reject '반복 멈춤: 감사 앞에서 한 번만 멈추게 바꾼 사본 격추' loop_violations '멈추는 때' \
  sub_in "$C_SKILL" "$S_LOOP" '다시 받기 전마다' '다시 받기 전에 한 번만'
assert_reject '반복 멈춤: 순서 9의 실패를 뺀 사본 격추' loop_violations '회차' \
  sub_in "$C_SKILL" "$S_LOOP" ' `순서 9의 실패`에서도 이 멈춤으로 온다.' ''
assert_reject '반복 멈춤: 계획 확정에서 묻는 문장을 뺀 사본 격추' loop_violations '계획 감사' \
  drop_with "$C_SKILL" "$LOOP_AUDIT"
assert_reject '반복 멈춤: 빼는 것을 뺀 사본 격추' loop_violations '빼는 것' \
  drop_with "$C_SKILL" '  - 빼는 것:'
assert_reject '반복 멈춤: 재감사를 묻지 않게 바꾼 사본 격추' loop_violations '재감사 여부' \
  sub_in "$C_SKILL" "$S_PLAN" '이 멈춤에서 함께 묻고' 'bot이 정하고'
assert_reject '반복 멈춤: 고친 내용을 되돌리게 바꾼 사본 격추' loop_violations '재감사 없이 확정' \
  sub_in "$C_SKILL" "$S_PLAN" '이미 고친 내용은 되돌리지 않고' '이미 고친 내용을 되돌리고'
assert_reject '반복 멈춤: 재감사를 받지 않은 기록을 뺀 사본 격추' loop_violations '재감사를 받지 않은 기록' \
  drop_with "$C_SKILL" "$LOOP_NOTE"
assert_reject '반복 멈춤: 지시문의 확정한 커밋을 뺀 사본 격추' loop_violations '확정한 커밋' \
  sub_in "$C_SKILL" "$S_PLAN" '지시문마다 확정한 커밋을 적고' '지시문에 재감사가 끝났다고 적고'
assert_reject '반복 멈춤: 순서 9의 실패에서 멈추지 않게 바꾼 사본 격추' loop_violations '순서 9의 실패' \
  sub_in "$C_SKILL" "$F_SKIP" 'bot은 반복 멈춤으로 간다.' 'bot은 다음 회차를 시작한다.'
assert_reject '반복 멈춤: 자체 검증 뒤의 변경에도 멈추게 바꾼 사본 격추' loop_violations '자체 검증 뒤의 변경' \
  sub_in "$C_SKILL" "$F_SKIP" '멈추지 않고 순서 8을' '멈춘 뒤 순서 8을'

# --- 반복 보고 (issue #182) ---

REPORT_ITEMS='- **보고 항목**: 아래 다섯을 보고한다.'
REPORT_NAMES='누적 횟수
지난 발견
이어진 종류
이번에 고칠 Task
권장'
REPORT_LINES='  - 누적 횟수: 지금까지 지난 회차나 받은 계획 감사의 수를 적는다.
  - 지난 발견: 종류와 등급을 적는다.
  - 이어진 종류: 같은 종류가 이어서 나왔는지 적는다. 이어서 나온 것만으로는 따로 멈추지 않는다.
  - 이번에 고칠 Task: Task를 더하기 전이므로 Task로 더할 발견과 고칠 방법을 적는다.
  - 권장: 아래 선택지 가운데 하나를 이유와 함께 적는다.'
REPORT_PICK='- **선택지**: 아래 셋 가운데 하나를 받는다.'
REPORT_PICKS='계속
원장으로 넘기고 마무리
중단'
HALT='- **중단한 뒤**: 이슈 문서와 worktree를 그대로 두고 멈춘다.'
HALT_LINES='  - 워커: 새 워커를 띄우지 않는다. 실행 중인 워커가 있으면 하던 일을 커밋하고 끝내게 한다.
  - 기록과 보고: 중단을 결정 기록에 적어 커밋하고, 남은 일과 다시 시작하는 방법을 채팅에 알린다.
  - 정리: `--clear`는 소유자가 요청할 때만 한다.'

report_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$S_LOOP")"
  has "$s" "$REPORT_ITEMS" || echo '보고 문장'
  [ "$(sub_items "$s" '- **보고 항목**:')" = "$REPORT_NAMES" ] || echo '보고 항목 다섯'
  [ "$(under "$s" '- **보고 항목**:')" = "$REPORT_LINES" ] || echo '보고 항목의 내용'
  has "$s" "$REPORT_PICK" || echo '선택 문장'
  [ "$(sub_items "$s" '- **선택지**:')" = "$REPORT_PICKS" ] || echo '선택지 셋'
  has "$s" "$HALT" || echo '중단한 뒤'
  [ "$(under "$s" '- **중단한 뒤**:')" = "$HALT_LINES" ] || echo '중단한 뒤의 일'
}

assert_clean '반복 보고: 보고 항목 다섯, 선택지 셋, 중단한 뒤' report_violations
while IFS= read -r name; do
  assert_reject "반복 보고: 보고 항목을 뺀 사본 격추 (${name})" report_violations '보고 항목 다섯' \
    drop_with "$C_SKILL" "  - ${name}: "
done <<LIST
$REPORT_NAMES
LIST
assert_reject '반복 보고: 보고 항목을 더한 사본 격추' report_violations '보고 항목 다섯' \
  add_after "$C_SKILL" "$REPORT_ITEMS" '  - 걸린 시간: 회차마다 적는다.'
assert_reject '반복 보고: 등급을 뺀 사본 격추' report_violations '보고 항목의 내용' \
  sub_in "$C_SKILL" "$S_LOOP" '종류와 등급을 적는다.' '종류를 적는다.'
while IFS= read -r name; do
  assert_reject "반복 보고: 선택지를 뺀 사본 격추 (${name})" report_violations '선택지 셋' \
    drop_with "$C_SKILL" "  - ${name}: "
done <<LIST
$REPORT_PICKS
LIST
assert_reject '반복 보고: 선택지를 더한 사본 격추' report_violations '선택지 셋' \
  add_after "$C_SKILL" "$REPORT_PICK" '  - 모델 바꾸기: 다른 모델로 이어 간다.'
assert_reject '반복 보고: 중단하면 archive로 옮기게 바꾼 사본 격추' report_violations '중단한 뒤' \
  sub_in "$C_SKILL" "$S_LOOP" '그대로 두고 멈춘다.' '정리하고 멈춘다.'
assert_reject '반복 보고: 중단하면 바로 정리하게 바꾼 사본 격추' report_violations '중단한 뒤의 일' \
  sub_in "$C_SKILL" "$S_LOOP" '`--clear`는 소유자가 요청할 때만 한다.' '`--clear`를 바로 한다.'
assert_reject '반복 보고: 중단의 기록을 뺀 사본 격추' report_violations '중단한 뒤의 일' \
  drop_with "$C_SKILL" '  - 기록과 보고:'

# --- 중단 조건 (issue #182) ---

CUT_STOP=' 가운데 하나가 생기면 멈춘다. 어느 조건인지와 그 근거를 소유자에게 올린다.'
CUT_CHANGE='- **확장과 완화**: issue-work `작업 진행 중`의 변경 통제에서 확장이나 완화로 분류되는 변경이 생기면 멈춘다.'
CUT_HARD='- **되돌리기 어려운 변경**: 저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경이다.'
CUT_HARD_PLAN='  - 계획에 있을 때: 계획 확정에서 따로 보여 주고 승인받는다. 거기서 승인받은 것은 다시 묻지 않는다.'
CUT_HARD_NEW='  - 새로 필요해질 때: 워커가 고치기 전에 조율자에게 묻고, bot은 멈춰 소유자에게 올린다.'

cut_violations() {
  local s names
  s="$(sec "$1/SKILL.md" "$S_ETC")"
  names="$(sub_names "$ISSUE_WORK" '## 위임 경로' '중단 조건')"
  [ "$(printf '%s\n' "$names" | awk -F', ' '{ print NF }')" = 4 ] || echo '원본의 조건 넷'
  has "$s" "- **중단 조건**: issue-work \`위임 경로\`의 중단 조건 넷(${names})" || echo '조건의 이름'
  has "$(printf '%s\n' "$s" | grep '^- \*\*중단 조건\*\*: ')" "$CUT_STOP" || echo '멈추고 올림'
  has "$s" "$CUT_CHANGE" || echo '확장과 완화'
  has "$s" "$CUT_HARD" || echo '되돌리기 어려운 변경'
  has "$s" "$CUT_HARD_PLAN" || echo '계획에 있을 때'
  has "$s" "$CUT_HARD_NEW" || echo '새로 필요해질 때'
}

assert_clean '중단 조건: 조건 넷, 확장과 완화, 되돌리기 어려운 변경' cut_violations
for name in '결정 필요, ' '판정 실패, ' '되돌리기 기준, ' ', 외부 쓰기'; do
  assert_reject "중단 조건: 하나를 뺀 사본 격추 (${name})" cut_violations '조건의 이름' \
    sub_in "$C_SKILL" "$S_ETC" "$name" ''
done
assert_reject '중단 조건: 멈추지 않고 알리게 바꾼 사본 격추' cut_violations '멈추고 올림' \
  sub_in "$C_SKILL" "$S_ETC" '하나가 생기면 멈춘다.' '하나가 생기면 알리고 이어 간다.'
assert_reject '중단 조건: 완화를 뺀 사본 격추' cut_violations '확장과 완화' \
  sub_in "$C_SKILL" "$S_ETC" '확장이나 완화로' '확장으로'
assert_reject '중단 조건: 되돌리기 어려운 변경 하나를 뺀 사본 격추' cut_violations '되돌리기 어려운 변경' \
  sub_in "$C_SKILL" "$S_ETC" ', 공개 계약 변경이다.' '이다.'
assert_reject '중단 조건: 계획에서 승인받지 않게 바꾼 사본 격추' cut_violations '계획에 있을 때' \
  sub_in "$C_SKILL" "$S_ETC" '따로 보여 주고 승인받는다.' '따로 보여 주지 않는다.'
assert_reject '중단 조건: 고친 뒤에 묻게 바꾼 사본 격추' cut_violations '새로 필요해질 때' \
  sub_in "$C_SKILL" "$S_ETC" '워커가 고치기 전에' '워커가 고친 뒤에'
assert_reject '중단 조건: issue-work가 조건 이름을 바꾸면 어긋남을 찾음' cut_violations '조건의 이름' \
  rename_origin '## 위임 경로' '  - 판정 실패:' '  - 검증 실패:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

# --- 대리 답변 표 (issue #182) ---

ANSWER='## 대리 답변'
A_TABLE='### 질의마다 답하는 쪽'
A_HOW='### 답하는 방법'
A_WRITE='### 승인 없이 하는 외부 쓰기'
A_PUSH='### push하기 전의 확인'
GIT_PR="$ROOT/../git-pr/SKILL.md"
GIT_FEEDBACK="$ROOT/../git-pr-feedback/SKILL.md"

# 행, 칸, 값이 모두 정해져 있어 전체를 견준다.
ANSWER_TABLE='| 단계 | 자리 | 질의 | 답하는 쪽 | 답이나 묻는 때 |
|------|------|------|-----------|----------------|
| 시작 | `진행 방식` | 시작 선택(작업 방식, 독립 검증, 사용자 개입, 모델) | 소유자에게 올림 | 이슈 시작의 멈춤 |
| 시작 | `진행 방식` | 시작할 때 정하지 않은 감사의 수행 여부 | 소유자에게 올림 | 그 감사 앞 |
| 시작 | `진행 방식` | 감사 실행 방식 | bot이 답함 | `직접` |
| 시작 | `--create` | 이슈 등록과 라벨 | 소유자에게 올림 | 물을 때마다 |
| 모든 단계 | `--resume` | 재개 확인 | bot이 답함 | 진행한다. 기록하지 않는다 |
| 모든 단계 | `질문 단계` | 답이 이슈 본문, spec, plan, `.ai` 문서에 적혀 있는 질문 | bot이 답함 | 근거 위치와 함께 답한다 |
| 계획 | `질문 단계` | 문서에 답이 없는 질문 | 소유자에게 올림 | 물을 때마다 |
| 계획 | `새 이슈 시작 시` | 요구사항 승인(판정 수단, 본문에 근거가 없는 요구사항, 원장 함께 해소 후보 포함) | 소유자에게 올림 | 요구사항 승인의 멈춤 |
| 계획 | `새 이슈 시작 시` | 운영 의존 AC를 `배포 후 확인`으로 옮기기 | 소유자에게 올림 | 물을 때마다 |
| 계획 | `새 이슈 시작 시` | 이슈 본문 갱신 | 소유자에게 올림 | 계획 확정의 멈춤에서 `확정`과 함께 |
| 감사 | `새 이슈 시작 시` | 계획 감사 모델과 effort의 기록 | bot이 답함 | 리포트 머리말의 값을 지시문에 적는다 |
| 감사 | `새 이슈 시작 시` | 재감사 없이 확정한 뒤의 계획 재감사 질의(확정한 커밋 뒤에 다시 받는 조건에 맞는 변경이 없을 때) | bot이 답함 | 받지 않는다 |
| 감사 | `새 이슈 시작 시` | 재감사 없이 확정한 뒤의 계획 재감사 질의(확정한 커밋 뒤에 다시 받는 조건에 맞는 변경이 있을 때) | 소유자에게 올림 | 계획 확정의 멈춤 |
| 구현 | `작업 진행 중` | Task 0에서 나온 전제 가운데 문서에 답이 없는 것 | 소유자에게 올림 | 물을 때마다 |
| 구현 | `작업 진행 중` | 변경 통제의 확장과 완화 | 소유자에게 올림 | 물을 때마다 |
| 구현 | `구현` | 기존 판정이 변경 전에 실패하지 않을 때의 판정 수단 | 소유자에게 올림 | 물을 때마다 |
| 감사 | `진행 루프` | 감사 전 커밋 | bot이 답함 | 커밋한다 |
| 감사 | `구현 검증` | 구현 감사 모델과 effort의 기록 | bot이 답함 | 리포트 머리말의 값을 지시문에 적는다 |
| 감사 | `--response` | 검토할 리포트 고르기 | bot이 답함 | 방금 받은 리포트 |
| 감사 | `--response` | 1단계 미충족·부분 충족의 결정 | 소유자에게 올림 | 2단계 발견보다 먼저 |
| 감사 | `--response` | 등급별 기본 제시값이 있는 발견의 결정 | bot이 답함 | 기본값 |
| 감사 | `--response` | 기본값이 없는 발견의 결정 | 소유자에게 올림 | 1단계 발견 다음 |
| 감사 | `--response` | 변경 전부터 있던 결함의 결정 | 소유자에게 올림 | 2단계 발견 다음 |
| 완료 확인 | `완료 확인` | 사용자 확인이 필요한 줄 | 소유자에게 올림 | 완료 확인 |
| 완료 확인 | `완료 확인` | 권장이 `마무리`일 때의 `마무리` 결정 | bot이 답함 | `마무리` |
| 완료 확인 | `완료 확인` | `다음 회차` 결정 | 소유자에게 올림 | 반복 멈춤 |
| 완료 확인 | `완료 확인` | 기준에 못 미친 마무리와 남은 AC·발견의 결정 | 소유자에게 올림 | 반복 멈춤 |
| 완료 확인 | `완료 확인` | 배포 후 확인 후보를 이슈 본문에 더하기 | 소유자에게 올림 | Task N 앞 |
| 마무리 | `--clear` | 미완료 항목이 있을 때 계속할지 | 소유자에게 올림 | 물을 때마다 |
| 마무리 | `--clear` | 이슈 댓글 등록 | bot이 답함 | 등록하지 않고 초안을 남긴다 |
| 마무리 | `--clear` | 99_workspace 정리 | bot이 답함 | 지우지 않고 이 이슈 번호가 든 파일만 archive로 옮긴다 |
| 마무리 | `이슈 완료 시` | 보류 항목의 원장 등재 | bot이 답함 | 등재하지 않고 완료 보고서에 올린다 |
| 마무리 | `이슈 완료 시` | 이동과 무관하게 끊겨 있던 원장 링크 고치기 | bot이 답함 | 고치지 않고 완료 보고서에 올린다 |
| PR | git-pr `PR 제출` | PR 유형 | bot이 답함 | 드래프트 |
| PR | git-pr `PR 제출` | `.ai/99_workspace/`에만 남은 미커밋 변경 | bot이 답함 | 제외하고 진행한다 |
| PR | git-pr `PR 제출` | 모든 AC가 `충족`이거나 `이관`일 때의 push와 제출 승인 | bot이 답함 | 파일 목록을 확인한 뒤 승인한다 |
| PR | git-pr `PR 제출` | 그 밖의 상태인 AC가 있을 때의 push와 제출 승인 | 소유자에게 올림 | 제출 앞 |
| PR | git-pr `PR 제출` | 저장소나 베이스를 정하지 못했거나, 재확인이 실패했거나, 강제 push가 필요할 때 | 소유자에게 올림 | 물을 때마다 |
| PR | git-pr `문서 동기화 점검` | 권고의 반영 | bot이 답함 | 반영하지 않고 완료 보고서에 올린다 |
| PR | git-pr `PR 제출` | 임시 파일 삭제 | bot이 답함 | 보존한다 |
| PR 뒤 | git-pr-feedback `항목별 선택` | 지적마다의 처리 방식 | 소유자에게 올림 | 리뷰 확인이 끝난 뒤 |
| PR 뒤 | git-pr-feedback `코드 수정` | `.ai/99_workspace/`에만 남은 미커밋 변경 | bot이 답함 | 제외하고 진행한다 |
| PR 뒤 | git-pr-feedback `승인 게이트` | 전체 테스트가 통과한 커밋의 push | bot이 답함 | 파일 목록을 확인한 뒤 승인한다 |
| PR 뒤 | git-pr-feedback `승인 게이트` | 전체 테스트가 실패했거나 실행하지 못한 커밋의 push | 소유자에게 올림 | 물을 때마다 |
| PR 뒤 | git-pr-feedback `승인 게이트` | 답글 게시와 스레드 resolve | 소유자에게 올림 | 게시할 내용을 보여 주며 물을 때마다 |
| PR 뒤 | `PR 뒤 피드백` | 고친 뒤 구현 감사를 다시 받을지 | 소유자에게 올림 | 머지 조건을 확인하기 전 |'
ANSWER_REST='워커가 묻는 질의는 아래 표로 답하는 쪽을 정한다. 표에 없는 질의는 소유자에게 올린다.'
ANSWER_PLACE='`자리`는 질의가 나오는 절의 제목이며, 스킬 이름을 적지 않은 행은 issue-work의 절이다.'
ANSWER_BASIS='- **답의 근거**: bot은 문서에 답이 있는 질의에 답하거나, 되돌리기 쉬운 쪽을 골라 답한다. 되돌리기 쉬운 쪽은 issue-work `위임 경로`의 `이름 없는 질의` 기본값과 같다.'
ANSWER_LEFT='  - 하지 않기로 한 것: 완료 보고서의 `소유자가 정할 것`에 올린다.'
ANSWER_WHO='- **정한 쪽 표시**: 워커에게 답할 때 소유자가 정했는지 bot이 정했는지를 함께 적는다.'
ANSWER_ASK='- **소유자에게 묻는 글**: 이슈 진행에 대한 질문인지 구현 내용에 대한 질문인지로 시작한다.'
ANSWER_MODEL='- **감사 모델의 기록**: 계획 감사와 구현 감사 모두 bot이 리포트 머리말의 감사 모델과 effort를 확인해, 그 리포트를 검토하는 워커(순서 4와 8)의 지시문에 값과 기록하라는 지시를 적는다.'
ANSWER_MODEL_LINES='  - 대리: 소유자를 대리한 지시라는 것도 적는다.
  - 워커가 적는 곳: 그 값을 고치지 않고 summary의 `계획 audit 모델`이나 `최종 audit 모델` 행에 적는다. 지시가 없으면 워커가 스스로 채우지 않는다.'

# headings <파일> — 코드 블록 밖의 제목에서 `#`, 백틱, 뒤의 괄호 설명을 떼고 1행씩 출력한다.
headings() {
  awk '
    /^[[:space:]]*```/ { code = !code }
    !code && /^#+ / { sub(/^#+ /, ""); gsub(/`/, ""); sub(/ \([^()]*\)$/, ""); print }' "$1"
}

# lost_places <본문> — 표의 `자리` 가운데 issue-work, git-pr, git-pr-feedback 의 제목에 없는 것을 1행씩 출력한다.
lost_places() {
  local w p b place name
  w="$(headings "$ISSUE_WORK")"
  p="$(headings "$GIT_PR")"
  b="$(headings "$GIT_FEEDBACK")"
  printf '%s\n' "$1" | grep '^|' | sed 1,2d | awk -F'|' '{ gsub(/^ +| +$/, "", $3); print $3 }' | sort -u \
    | while IFS= read -r place; do
      name="$(printf '%s\n' "$place" | sed -E 's/^git-pr(-feedback)? //; s/`//g')"
      if [ "$place" = "git-pr \`${name}\`" ]; then
        printf '%s\n' "$p" | grep -xF -- "$name" > /dev/null || echo "$place"
      elif [ "$place" = "git-pr-feedback \`${name}\`" ]; then
        printf '%s\n' "$b" | grep -xF -- "$name" > /dev/null || echo "$place"
      else
        printf '%s\n' "$w" | grep -xF -- "$name" > /dev/null || echo "$place"
      fi
    done
}

answer_violations() {
  local f="$1/SKILL.md" s table
  s="$(sec "$f" "$A_TABLE")"
  table="$(printf '%s\n' "$s" | grep '^|')"
  [ "$table" = "$ANSWER_TABLE" ] || echo '행 목록'
  [ -z "$(printf '%s\n' "$table" | sed 1,2d | awk -F'|' 'NF != 7 || ($5 != " bot이 답함 " && $5 != " 소유자에게 올림 ")')" ] \
    && [ -n "$table" ] || echo '답하는 쪽의 값'
  [ -n "$table" ] && lost_places "$s" | sed 's/^/자리: /'
  has "$s" "$ANSWER_PLACE" || echo '자리의 뜻'
  sec "$f" "$ANSWER" | sed '/^### /,$d' | grep -xF -- "$ANSWER_REST" > /dev/null || echo '표에 없는 질의'
  s="$(sec "$f" "$A_HOW")"
  has "$s" "$ANSWER_BASIS" || echo '답의 근거'
  has "$s" "$ANSWER_LEFT" || echo '하지 않기로 한 것'
  has "$s" "$ANSWER_WHO" || echo '정한 쪽 표시'
  has "$s" "$ANSWER_ASK" || echo '묻는 글의 첫머리'
  has "$s" "$ANSWER_MODEL" || echo '감사 모델의 기록'
  [ "$(under "$s" '- **감사 모델의 기록**:')" = "$ANSWER_MODEL_LINES" ] || echo '감사 모델을 적는 곳'
}

# rename_heading <변수 이름> <제목 행의 앞부분> <바꿀 앞부분> — 다른 스킬의 사본에서 제목을 바꾸고 그 사본을 원본으로 견준다.
# 본문에도 제목과 같은 글자가 나오므로 그 글자로 시작하는 행만 바꾼다.
rename_heading() {
  S="$2" R="$3" awk '
    !done && index($0, ENVIRON["S"]) == 1 { $0 = ENVIRON["R"] substr($0, length(ENVIRON["S"]) + 1); done = 1 }
    { print }
    END { exit !done }' "${!1}" > "$TMP/$1.md" && printf -v "$1" '%s' "$TMP/$1.md"
}

assert_clean '대리 답변 표: 행 목록, 두 값, 자리, 답하는 방법' answer_violations
assert_reject '대리 답변 표: 답하는 쪽을 비운 사본 격추' answer_violations '답하는 쪽의 값' \
  sub_in "$C_SKILL" "$A_TABLE" '| 재개 확인 | bot이 답함 |' '| 재개 확인 |  |'
assert_reject '대리 답변 표: 답하는 쪽에 다른 값을 적은 사본 격추' answer_violations '답하는 쪽의 값' \
  sub_in "$C_SKILL" "$A_TABLE" '| PR 유형 | bot이 답함 |' '| PR 유형 | 워커가 정함 |'
assert_reject '대리 답변 표: 행을 뺀 사본 격추' answer_violations '행 목록' \
  drop_with "$C_SKILL" '| 이슈 등록과 라벨 |'
assert_reject '대리 답변 표: 행을 더한 사본 격추' answer_violations '행 목록' \
  add_after "$C_SKILL" '| 모든 단계 | `--resume` | 재개 확인 | bot이 답함 | 진행한다. 기록하지 않는다 |' \
  '| 모든 단계 | `--resume` | 모델 바꾸기 | bot이 답함 | 바꾼다 |'
while IFS='~' read -r name from to; do
  assert_reject "대리 답변 표: 답을 바꾼 사본 격추 (${name})" answer_violations '행 목록' \
    sub_in "$C_SKILL" "$A_TABLE" "$from" "$to"
done <<'LIST'
요구사항 승인~원장 함께 해소 후보 포함) | 소유자에게 올림 |~원장 함께 해소 후보 포함) | bot이 답함 |
이슈 본문 갱신~| 이슈 본문 갱신 | 소유자에게 올림 |~| 이슈 본문 갱신 | bot이 답함 |
확장과 완화~| 변경 통제의 확장과 완화 | 소유자에게 올림 |~| 변경 통제의 확장과 완화 | bot이 답함 |
변경이 있을 때의 재감사~맞는 변경이 있을 때) | 소유자에게 올림 |~맞는 변경이 있을 때) | bot이 답함 |
이슈 댓글~| 등록하지 않고 초안을 남긴다 |~| 등록한다 |
강제 push~강제 push가 필요할 때 | 소유자에게 올림 |~강제 push가 필요할 때 | bot이 답함 |
지적마다의 처리 방식~| 지적마다의 처리 방식 | 소유자에게 올림 |~| 지적마다의 처리 방식 | bot이 답함 |
답글 게시와 resolve~| 답글 게시와 스레드 resolve | 소유자에게 올림 |~| 답글 게시와 스레드 resolve | bot이 답함 |
실패한 커밋의 push~실행하지 못한 커밋의 push | 소유자에게 올림 |~실행하지 못한 커밋의 push | bot이 답함 |
구현 감사를 다시 받을지~| 고친 뒤 구현 감사를 다시 받을지 | 소유자에게 올림 |~| 고친 뒤 구현 감사를 다시 받을지 | bot이 답함 |
LIST
assert_reject '대리 답변 표: 없는 절을 적은 사본 격추' answer_violations '자리: `재개 절차`' \
  sub_in "$C_SKILL" "$A_TABLE" '| `--resume` |' '| `재개 절차` |'
assert_reject '대리 답변 표: git-pr의 절에서 스킬 이름을 뺀 사본 격추' answer_violations '자리: `PR 제출`' \
  sub_in "$C_SKILL" "$A_TABLE" '| git-pr `PR 제출` |' '| `PR 제출` |'
assert_reject '대리 답변 표: issue-work가 제목을 바꾸면 어긋남을 찾음' answer_violations '자리: `완료 확인`' \
  rename_heading ISSUE_WORK '### 완료 확인' '### 완료 판단'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"
assert_reject '대리 답변 표: git-pr이 제목을 바꾸면 어긋남을 찾음' answer_violations '자리: git-pr `문서 동기화 점검`' \
  rename_heading GIT_PR '## 문서 동기화 점검' '## 문서 점검'
GIT_PR="$ROOT/../git-pr/SKILL.md"
assert_reject '대리 답변 표: git-pr-feedback이 제목을 바꾸면 어긋남을 찾음' answer_violations '자리: git-pr-feedback `항목별 선택`' \
  rename_heading GIT_FEEDBACK '### 항목별 선택' '### 처리 방식 선택'
GIT_FEEDBACK="$ROOT/../git-pr-feedback/SKILL.md"
assert_reject '대리 답변 표: 표에 없는 질의에 bot이 답하게 바꾼 사본 격추' answer_violations '표에 없는 질의' \
  sub_in "$C_SKILL" "$ANSWER" '표에 없는 질의는 소유자에게 올린다.' '표에 없는 질의는 bot이 정한다.'
assert_reject '대리 답변 표: 표에 없는 질의 문장을 뺀 사본 격추' answer_violations '표에 없는 질의' \
  sub_in "$C_SKILL" "$ANSWER" ' 표에 없는 질의는 소유자에게 올린다.' ''
assert_reject '대리 답변 표: 되돌리기 어려운 쪽도 고르게 바꾼 사본 격추' answer_violations '답의 근거' \
  sub_in "$C_SKILL" "$A_HOW" '되돌리기 쉬운 쪽을 골라 답한다.' '알맞은 쪽을 골라 답한다.'
assert_reject '대리 답변 표: 하지 않기로 한 것의 보고를 뺀 사본 격추' answer_violations '하지 않기로 한 것' \
  drop_with "$C_SKILL" '  - 하지 않기로 한 것:'
assert_reject '대리 답변 표: 정한 쪽을 적지 않게 바꾼 사본 격추' answer_violations '정한 쪽 표시' \
  sub_in "$C_SKILL" "$A_HOW" '소유자가 정했는지 bot이 정했는지를 함께 적는다.' '답만 적는다.'
assert_reject '대리 답변 표: 묻는 글의 첫머리를 뺀 사본 격추' answer_violations '묻는 글의 첫머리' \
  drop_with "$C_SKILL" '- **소유자에게 묻는 글**:'
assert_reject '대리 답변 표: 계획 감사 모델의 기록을 뺀 사본 격추' answer_violations '감사 모델의 기록' \
  sub_in "$C_SKILL" "$A_HOW" '계획 감사와 구현 감사 모두 bot이' '구현 감사는 bot이'
assert_reject '대리 답변 표: 구현 감사 모델의 기록을 뺀 사본 격추' answer_violations '감사 모델의 기록' \
  sub_in "$C_SKILL" "$A_HOW" '계획 감사와 구현 감사 모두 bot이' '계획 감사는 bot이'
assert_reject '대리 답변 표: 워커가 스스로 채우게 바꾼 사본 격추' answer_violations '감사 모델을 적는 곳' \
  sub_in "$C_SKILL" "$A_HOW" '워커가 스스로 채우지 않는다.' '워커가 스스로 채운다.'
assert_reject '대리 답변 표: 대리한 지시라는 것을 뺀 사본 격추' answer_violations '감사 모델을 적는 곳' \
  drop_with "$C_SKILL" '  - 대리:'

# --- 회차와 마무리 행 (issue #182) ---

# answer_of <본문> <질의> — 그 질의 행의 답하는 쪽을 출력한다. 행이 없으면 출력하지 않는다.
answer_of() {
  printf '%s\n' "$1" | Q=" $2 " awk -F'|' '$4 == ENVIRON["Q"] { gsub(/^ +| +$/, "", $5); print $5 }'
}

Q_NEXT='`다음 회차` 결정'
Q_SHORT='기준에 못 미친 마무리와 남은 AC·발견의 결정'
Q_DONE='권장이 `마무리`일 때의 `마무리` 결정'
DONE_RULE='- **`마무리` 결정**: issue-work `완료 확인`의 권장 기준 넷을 모두 채우면 bot이 `마무리`로 정한다. 하나라도 채우지 못하면 소유자에게 올린다.'
DONE_SELF='  - 구현 감사를 생략한 이슈: issue-work `진행 방식`의 `자체 검증으로 마치기`에서 권장이 `마무리`일 때 bot이 정한다.'

round_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$A_TABLE")"
  [ "$(answer_of "$s" "$Q_NEXT")" = '소유자에게 올림' ] || echo '다음 회차'
  [ "$(answer_of "$s" "$Q_SHORT")" = '소유자에게 올림' ] || echo '기준에 못 미친 마무리'
  [ "$(answer_of "$s" "$Q_DONE")" = 'bot이 답함' ] || echo '권장대로의 마무리'
  s="$(sec "$1/SKILL.md" "$A_HOW")"
  has "$s" "$DONE_RULE" || echo '마무리의 기준'
  has "$s" "$DONE_SELF" || echo '구현 감사를 생략한 이슈'
}

assert_clean '회차와 마무리 행: 두 행의 값과 마무리의 기준' round_violations
assert_reject '회차와 마무리 행: 다음 회차를 뒤집은 사본 격추' round_violations '다음 회차' \
  sub_in "$C_SKILL" "$A_TABLE" "| ${Q_NEXT} | 소유자에게 올림 |" "| ${Q_NEXT} | bot이 답함 |"
assert_reject '회차와 마무리 행: 기준에 못 미친 마무리를 뒤집은 사본 격추' round_violations '기준에 못 미친 마무리' \
  sub_in "$C_SKILL" "$A_TABLE" "| ${Q_SHORT} | 소유자에게 올림 |" "| ${Q_SHORT} | bot이 답함 |"
assert_reject '회차와 마무리 행: 권장대로의 마무리를 뒤집은 사본 격추' round_violations '권장대로의 마무리' \
  sub_in "$C_SKILL" "$A_TABLE" "| ${Q_DONE} | bot이 답함 |" "| ${Q_DONE} | 소유자에게 올림 |"
assert_reject '회차와 마무리 행: 기준에 못 미쳐도 bot이 정하게 바꾼 사본 격추' round_violations '마무리의 기준' \
  sub_in "$C_SKILL" "$A_HOW" '하나라도 채우지 못하면 소유자에게 올린다.' '채우지 못해도 bot이 정한다.'
assert_reject '회차와 마무리 행: 구현 감사를 생략한 이슈를 뺀 사본 격추' round_violations '구현 감사를 생략한 이슈' \
  drop_with "$C_SKILL" "$DONE_SELF"

# --- 감사 발견 행 (issue #182) ---

FINDING_ROWS='등급별 기본 제시값이 있는 발견의 결정~bot이 답함~소유자에게 올림
1단계 미충족·부분 충족의 결정~소유자에게 올림~bot이 답함
기본값이 없는 발견의 결정~소유자에게 올림~bot이 답함
변경 전부터 있던 결함의 결정~소유자에게 올림~bot이 답함'
FINDING_GRADE='- **감사 발견의 등급**: 감사 리포트의 등급과 스펙 결속을 그대로 써서 issue-work `--response`의 `등급별 기본 제시값`대로 정한다. 검토 워커의 의견이 달라도 값을 바꾸지 않고 다음 멈춤의 보고에 의견을 함께 적는다.'
FINDING_REPORT='- **기본값대로 정한 결정의 보고**: 소유자가 뒤집을 수 있게 계획 감사의 결정은 계획 확정에서, 그 밖의 결정은 다음 반복 멈춤에서 보고한다. 그 뒤에 멈춤이 없으면 완료 보고서의 `소유자가 정할 것`에 적는다.'

finding_violations() {
  local s query want other
  s="$(sec "$1/SKILL.md" "$A_TABLE")"
  while IFS='~' read -r query want other; do
    [ "$(answer_of "$s" "$query")" = "$want" ] || echo "$query"
  done <<LIST
$FINDING_ROWS
LIST
  s="$(sec "$1/SKILL.md" "$A_HOW")"
  has "$s" "$FINDING_GRADE" || echo '등급'
  has "$s" "$FINDING_REPORT" || echo '보고'
}

assert_clean '감사 발견 행: 네 행의 값, 등급, 보고' finding_violations
while IFS='~' read -r query want other; do
  assert_reject "감사 발견 행: 뒤집은 사본 격추 (${query})" finding_violations "$query" \
    sub_in "$C_SKILL" "$A_TABLE" "| ${query} | ${want} |" "| ${query} | ${other} |"
done <<LIST
$FINDING_ROWS
LIST
assert_reject '감사 발견 행: 검토 워커의 의견으로 등급을 바꾸게 한 사본 격추' finding_violations '등급' \
  sub_in "$C_SKILL" "$A_HOW" '의견이 달라도 값을 바꾸지 않고' '의견이 다르면 값을 바꾸고'
assert_reject '감사 발견 행: 보고하지 않게 바꾼 사본 격추' finding_violations '보고' \
  drop_with "$C_SKILL" '- **기본값대로 정한 결정의 보고**:'
assert_reject '감사 발견 행: 멈춤이 없을 때의 보고를 뺀 사본 격추' finding_violations '보고' \
  sub_in "$C_SKILL" "$A_HOW" ' 그 뒤에 멈춤이 없으면 완료 보고서의 `소유자가 정할 것`에 적는다.' ''

# --- 외부 쓰기 (issue #182) ---

WRITE_HEAD='- **승인 없이 하는 것**: bot이 소유자 승인 없이 하는 외부 쓰기는 아래 셋이 전부다. 워커에게 시킬 때도 같다.'
WRITE_ITEMS='  - 커밋
  - 작업 브랜치 push
  - 드래프트 PR 제출'
WRITE_OTHER='- **그 밖의 외부 쓰기**: 소유자가 그 건을 승인한 뒤에만 한다. 승인은 그 건에만 쓰고 다음 건에 이어 쓰지 않는다.'
WRITE_FORCE='- **강제 push**: 작업 브랜치에도 하지 않고 소유자에게 올린다.'
WRITE_PR='- **드래프트 PR의 조건**: 모든 AC가 `충족`이거나 소유자가 다른 이슈나 원장으로 넘기기로 한 `이관`일 때만 낸다. 그 밖의 상태인 AC가 있으면 소유자에게 올린다.'
WRITE_GIVEN='- **드래프트 PR의 승인**: 소유자가 `SOUL.md`와 이 스킬로 미리 준 승인으로 보고 다시 묻지 않는다.'

write_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$A_WRITE")"
  has "$s" "$WRITE_HEAD" || echo '전부라는 문장'
  [ "$(under "$s" '- **승인 없이 하는 것**:')" = "$WRITE_ITEMS" ] || echo '셋의 목록'
  has "$s" "$WRITE_OTHER" || echo '그 밖의 외부 쓰기'
  has "$s" "$WRITE_FORCE" || echo '강제 push'
  has "$s" "$WRITE_PR" || echo '드래프트 PR의 조건'
  has "$s" "$WRITE_GIVEN" || echo '드래프트 PR의 승인'
}

assert_clean '외부 쓰기: 셋의 닫힌 목록과 드래프트 PR의 조건' write_violations
while IFS= read -r item; do
  assert_reject "외부 쓰기: 하나를 뺀 사본 격추 (${item#  - })" write_violations '셋의 목록' drop_line "$C_SKILL" "$item"
done <<LIST
$WRITE_ITEMS
LIST
assert_reject '외부 쓰기: 하나를 더한 사본 격추' write_violations '셋의 목록' \
  add_after "$C_SKILL" '  - 드래프트 PR 제출' '  - 이슈 댓글'
assert_reject '외부 쓰기: 드래프트를 정식 PR로 바꾼 사본 격추' write_violations '셋의 목록' \
  sub_in "$C_SKILL" "$A_WRITE" '  - 드래프트 PR 제출' '  - PR 제출'
assert_reject '외부 쓰기: 셋을 예시로 바꾼 사본 격추' write_violations '전부라는 문장' \
  sub_in "$C_SKILL" "$A_WRITE" '아래 셋이 전부다.' '아래 셋 같은 것이다.'
assert_reject '외부 쓰기: 승인을 이어 쓰게 바꾼 사본 격추' write_violations '그 밖의 외부 쓰기' \
  sub_in "$C_SKILL" "$A_WRITE" '다음 건에 이어 쓰지 않는다.' '다음 건에도 이어 쓴다.'
assert_reject '외부 쓰기: 강제 push를 허용한 사본 격추' write_violations '강제 push' \
  sub_in "$C_SKILL" "$A_WRITE" '작업 브랜치에도 하지 않고 소유자에게 올린다.' '작업 브랜치에는 해도 된다.'
assert_reject '외부 쓰기: 드래프트 PR의 조건을 뺀 사본 격추' write_violations '드래프트 PR의 조건' \
  drop_with "$C_SKILL" '- **드래프트 PR의 조건**:'
assert_reject '외부 쓰기: 다른 상태의 AC가 있어도 내게 바꾼 사본 격추' write_violations '드래프트 PR의 조건' \
  sub_in "$C_SKILL" "$A_WRITE" '그 밖의 상태인 AC가 있으면 소유자에게 올린다.' '그 밖의 상태인 AC는 PR 본문에 적고 낸다.'

# --- push 전 확인 (issue #182) ---

PUSH_WHEN='- **확인하는 때**: push하기 전마다 커밋에 든 파일 목록을 확인한다. PR을 맡은 워커가 push와 제출의 승인을 물으면 확인을 마친 뒤에 답한다.'
PUSH_CMD="- **확인하는 명령**: 이슈의 worktree에서 \`git -c merge.directoryRenames=false log --format='%h %s' --name-status -M --remerge-diff --ignore-submodules=dirty '<베이스>..HEAD'\`를 실행해 커밋마다 바뀐 파일을 본다. 병합 커밋에는 자동으로 합친 결과와 다른 파일만 나온다."
PUSH_QUOTE="값 속 작은따옴표는 \`'\\''\`로 바꾼다."
PUSH_FAIL='- **명령이 실패할 때**: 명령이 실패하거나 경고를 내면 출력이 비어 있어도 push하지 않고 소유자에게 묻는다.'
PUSH_ALLOW='- **허용하는 파일**: 아래 다섯이 전부다.'
PUSH_FILES='  - plan의 일반 Task와 Task N이 적은 파일
  - 이 이슈 디렉토리의 파일(`active/`와 `archive/`)
  - 이 이슈가 등재하거나 갱신한 원장 항목과 원장 `index.md`
  - issue-work가 시작할 때 갱신한 `issue-workflow.md`
  - issue-work가 시작할 때 `archive/`로 옮긴 이전 이슈 디렉토리의 파일. 내용을 바꾸지 않고 옮기기만 한 파일(명령의 출력에서 `R100`)만 든다'
PUSH_OTHER='- **그 밖의 파일**: 다섯에 들지 않는 파일이 하나라도 있으면 push하지 않고 소유자에게 묻는다.'
PUSH_LATER='- **PR 뒤에 고친 커밋**: 리뷰 조치가 PR에 새로 더하는 커밋에는 위의 다섯 대신 아래 둘만 허용한다. 둘에 들지 않는 파일은 plan이 적은 파일이나 이슈 디렉토리의 파일이어도 `그 밖의 파일`과 같게 묻는다.'
PUSH_LATER_FILES='  - 소유자가 그 리뷰 조치에 정해 준 `고칠 파일`. 워커가 보고했다는 것만으로는 들지 않는다
  - 그 리뷰 조치가 등재하거나 갱신하거나 종결한 원장 항목과 원장 `index.md`'
PUSH_PAST='뒤 커밋에서 지우거나 되돌린 파일도 앞 커밋에 남아 함께 공개되므로 똑같이 묻는다.'

push_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$A_PUSH")"
  has "$s" "$PUSH_WHEN" || echo '확인하는 때'
  has "$s" "$PUSH_CMD" || echo '확인하는 명령'
  has "$(printf '%s\n' "$s" | grep -F -- '- **확인하는 명령**:')" "$PUSH_QUOTE" || echo '값의 인용'
  has "$s" "$PUSH_FAIL" || echo '명령의 실패'
  has "$s" "$PUSH_ALLOW" || echo '전부라는 문장'
  [ "$(under "$s" '- **허용하는 파일**:')" = "$PUSH_FILES" ] || echo '허용하는 파일 다섯'
  has "$s" "$PUSH_OTHER" || echo '그 밖의 파일'
  has "$s" "$PUSH_PAST" || echo '지우거나 되돌린 파일'
  printf '%s\n' "$s" | grep -xF -- "$PUSH_LATER" > /dev/null || echo 'PR 뒤에 고친 커밋'
  [ "$(under "$s" '- **PR 뒤에 고친 커밋**:')" = "$PUSH_LATER_FILES" ] || echo 'PR 뒤에 허용하는 파일 둘'
}

assert_clean 'push 전 확인: 때, 명령, 허용하는 파일 다섯' push_violations
assert_reject 'push 전 확인: push 뒤로 옮긴 사본 격추' push_violations '확인하는 때' \
  sub_in "$C_SKILL" "$A_PUSH" 'push하기 전마다' 'push한 뒤에'
assert_reject 'push 전 확인: 답한 뒤에 확인하게 바꾼 사본 격추' push_violations '확인하는 때' \
  sub_in "$C_SKILL" "$A_PUSH" '확인을 마친 뒤에 답한다.' '답한 뒤에 확인한다.'
assert_reject 'push 전 확인: 이동을 가리지 못하는 명령으로 바꾼 사본 격추' push_violations '확인하는 명령' \
  sub_in "$C_SKILL" "$A_PUSH" '--name-status -M' '--name-only'
while IFS= read -r item; do
  assert_reject "push 전 확인: 하나를 뺀 사본 격추 (${item#  - })" push_violations '허용하는 파일 다섯' drop_line "$C_SKILL" "$item"
done <<LIST
$PUSH_FILES
LIST
assert_reject 'push 전 확인: 하나를 더한 사본 격추' push_violations '허용하는 파일 다섯' \
  add_after "$C_SKILL" "$PUSH_ALLOW" '  - 워커가 필요하다고 본 파일'
assert_reject 'push 전 확인: 고친 이전 이슈도 허용한 사본 격추' push_violations '허용하는 파일 다섯' \
  sub_in "$C_SKILL" "$A_PUSH" ' 내용을 바꾸지 않고 옮기기만 한 파일(명령의 출력에서 `R100`)만 든다' ''
assert_reject 'push 전 확인: 다섯을 예시로 바꾼 사본 격추' push_violations '전부라는 문장' \
  sub_in "$C_SKILL" "$A_PUSH" '아래 다섯이 전부다.' '아래 다섯을 먼저 본다.'
assert_reject 'push 전 확인: 그 밖의 파일이 있어도 push하게 바꾼 사본 격추' push_violations '그 밖의 파일' \
  sub_in "$C_SKILL" "$A_PUSH" 'push하지 않고 소유자에게 묻는다.' '알리고 push한다.'

assert_reject 'push 전 확인: 최종 결과만 보는 명령으로 바꾼 사본 격추' push_violations '확인하는 명령' \
  sub_in "$C_SKILL" "$A_PUSH" "git -c merge.directoryRenames=false log --format='%h %s' --name-status -M --remerge-diff --ignore-submodules=dirty '<베이스>..HEAD'" 'git diff --name-status -M <베이스>...HEAD'
assert_reject 'push 전 확인: 지운 파일은 묻지 않게 바꾼 사본 격추' push_violations '지우거나 되돌린 파일' \
  sub_in "$C_SKILL" "$A_PUSH" "$PUSH_PAST" '뒤 커밋에서 지우거나 되돌린 파일은 묻지 않는다.'

assert_reject 'push 전 확인: 베이스의 인용을 뺀 사본 격추' push_violations '확인하는 명령' \
  sub_in "$C_SKILL" "$A_PUSH" "'<베이스>..HEAD'" '<베이스>..HEAD'
assert_reject 'push 전 확인: 작은따옴표를 바꾸는 문장을 뺀 사본 격추' push_violations '값의 인용' \
  sub_in "$C_SKILL" "$A_PUSH" " $PUSH_QUOTE" ''
assert_reject 'push 전 확인: 명령이 실패할 때의 문장을 뺀 사본 격추' push_violations '명령의 실패' \
  drop_with "$C_SKILL" '- **명령이 실패할 때**:'
assert_reject 'push 전 확인: 경고를 넘기게 바꾼 사본 격추' push_violations '명령의 실패' \
  sub_in "$C_SKILL" "$A_PUSH" '실패하거나 경고를 내면' '실패하면'

assert_reject 'push 전 확인: PR 뒤에 고친 커밋의 항목을 뺀 사본 격추' push_violations 'PR 뒤에 고친 커밋' \
  drop_line "$C_SKILL" "$PUSH_LATER"
while IFS= read -r item; do
  assert_reject "push 전 확인: PR 뒤의 둘에서 하나를 뺀 사본 격추 (${item#  - })" push_violations 'PR 뒤에 허용하는 파일 둘' \
    drop_line "$C_SKILL" "$item"
done <<LIST
$PUSH_LATER_FILES
LIST
assert_reject 'push 전 확인: PR 뒤의 둘에 plan의 파일을 더한 사본 격추' push_violations 'PR 뒤에 허용하는 파일 둘' \
  add_after "$C_SKILL" "$PUSH_LATER" '  - plan의 일반 Task와 Task N이 적은 파일'
assert_reject 'push 전 확인: PR 뒤의 둘에 이슈 디렉토리의 파일을 더한 사본 격추' push_violations 'PR 뒤에 허용하는 파일 둘' \
  add_after "$C_SKILL" "$PUSH_LATER" '  - 이 이슈 디렉토리의 파일(`active/`와 `archive/`)'
assert_reject 'push 전 확인: 고칠 파일을 워커가 보고한 파일로 바꾼 사본 격추' push_violations 'PR 뒤에 허용하는 파일 둘' \
  sub_in "$C_SKILL" "$A_PUSH" '소유자가 그 리뷰 조치에 정해 준 `고칠 파일`. 워커가 보고했다는 것만으로는 들지 않는다' '리뷰 조치 워커가 보고한 파일'
assert_reject 'push 전 확인: PR 뒤에 다섯도 함께 허용하게 바꾼 사본 격추' push_violations 'PR 뒤에 고친 커밋' \
  sub_in "$C_SKILL" "$A_PUSH" '위의 다섯 대신 아래 둘만 허용한다.' '위의 다섯과 아래 둘을 허용한다.'
assert_reject 'push 전 확인: PR 뒤에 다섯에 드는 파일은 묻지 않게 바꾼 사본 격추' push_violations 'PR 뒤에 고친 커밋' \
  sub_in "$C_SKILL" "$A_PUSH" '이슈 디렉토리의 파일이어도 `그 밖의 파일`과 같게 묻는다.' '이슈 디렉토리의 파일이면 묻지 않는다.'

# SKILL.md에 적힌 확인 명령을 임시 저장소에서 실행한다. 물려받은 Git 환경 변수와 설정은 쓰지 않는다 (K-0101).
pr="$TMP/push"
pr_run() { ( unset "${!GIT_@}"; export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null; cd "$pr" && "$@" ); }
pr_git() { pr_run git "$@"; }
pr_commit() { pr_git add -A && pr_git commit -qm "$1"; }
pr_repo() {
  local a='.ai/90_issues/active' z='.ai/90_issues/archive' base
  mkdir -p "$pr/$a/issue-1" "$pr/$a/issue-2" "$pr/$z" && pr_git init -q -b main \
    && pr_git config user.name t && pr_git config user.email t@example.com && pr_git config commit.gpgsign false \
    && pr_git config diff.ignoreSubmodules all || return 1
  printf '%s\n' 1 2 3 4 > "$pr/$a/issue-1/spec.md"; printf '%s\n' 5 6 7 8 > "$pr/$a/issue-2/spec.md"; echo base > "$pr/app"
  pr_commit base && base="$(pr_git rev-parse HEAD)" && pr_git switch -q -c work || return 1
  pr_git mv "$a/issue-1" "$z/issue-1" && pr_commit 'clean move' || return 1
  echo edit >> "$pr/$a/issue-2/spec.md"; pr_commit 'edit old issue' || return 1
  pr_git checkout -q "$base" -- "$a/issue-2/spec.md" && pr_commit 'revert old issue' || return 1
  pr_git mv "$a/issue-2" "$z/issue-2" && pr_commit 'move after edit' || return 1
  echo leak > "$pr/leak.txt"; pr_commit 'add leak' && pr_git rm -q leak.txt && pr_commit 'drop leak' || return 1
  pr_git update-index --add --cacheinfo "160000,$base,engine" && pr_git commit -qm 'add engine' \
    && pr_git update-index --force-remove engine && pr_git commit -qm 'drop engine' || return 1
  echo work > "$pr/app"; pr_commit 'work on app' && pr_git switch -q main || return 1
  echo main > "$pr/app"; echo m > "$pr/main-only"; pr_commit 'main work' && pr_git switch -q work || return 1
  pr_git merge -q main > /dev/null 2>&1 && return 1
  echo merged > "$pr/app"; echo evil > "$pr/merge-only"; pr_commit merge && pr_git rm -q merge-only && pr_commit 'drop merge-only'
}
push_cmd="$(sec "$ROOT/SKILL.md" "$A_PUSH" | sed -n 's/^- \*\*확인하는 명령\*\*: [^`]*`\([^`]*\)`.*/\1/p' | sed 's/<베이스>/main/')"
if pr_repo && [ -n "$push_cmd" ]; then
  push_out="$(pr_run eval "$push_cmd")"
else
  push_out='준비 실패'
fi
# push_case <설명> <있음|없음> <출력 행의 ERE>
push_case() {
  local got='없음'
  printf '%s\n' "$push_out" | grep -E -- "$3" > /dev/null && got='있음'
  if [ "$push_out" != '준비 실패' ] && [ "$got" = "$2" ]; then ok "push 전 확인 실행: $1"; else ng "push 전 확인 실행: $1 (기대 $2, 실제 ${got})"; fi
}
T="$(printf '\t')"
push_case '넣었다가 지운 파일이 나옴' '있음' "^A${T}leak\.txt$"
push_case '고쳤다가 되돌린 이전 이슈가 나옴' '있음' "^M${T}\.ai/90_issues/active/issue-2/spec\.md$"
push_case '옮기기만 한 이전 이슈는 R100으로 나옴' '있음' "^R100${T}\.ai/90_issues/active/issue-1/spec\.md${T}"
push_case '옮기기만 한 이전 이슈는 다른 상태로 나오지 않음' '없음' "^[^R].*issue-1/spec\.md"
push_case '병합 커밋에만 넣은 파일이 나옴' '있음' "^A${T}merge-only$"
push_case '숨기는 설정이 있어도 서브모듈이 나옴' '있음' "^A${T}engine$"
push_case '베이스에서 병합해 온 파일은 나오지 않음' '없음' "${T}main-only$"

# 병합에서 베이스의 변경을 버리거나 되돌린 이력을 따로 만들어 plan `push 전 확인이 보장하는 것`을 본다.
# 베이스 이름에는 셸이 다르게 읽는 문자를 넣는다.
pr="$TMP/push-merge"
ODD="origin/we\$PWD's"
# fill <명령> <베이스> — 스킬이 적은 대로 값 속 작은따옴표를 바꿔 <베이스>에 넣는다.
fill() { printf '%s' "${1%%<베이스>*}$(printf '%s' "$2" | sed "s/'/'\\\\''/g")${1#*<베이스>}"; }
pr_link() { pr_git update-index --add --cacheinfo "160000,$1,engine"; }
pr_merge_repo() {
  local one two
  mkdir -p "$pr/lib" && pr_git init -q -b main && pr_git config user.name t && pr_git config user.email t@example.com \
    && pr_git config commit.gpgsign false || return 1
  echo old > "$pr/outside"; echo old > "$pr/gone"; echo a > "$pr/lib/a"; echo b > "$pr/lib/b"
  pr_commit first && one="$(pr_git rev-parse HEAD)" && pr_link "$one" && pr_git commit -qm base && two="$(pr_git rev-parse HEAD)" || return 1
  pr_git switch -q -c work && pr_git mv lib lib2 && echo x > "$pr/allowed" && pr_git add allowed && pr_git commit -qm 'work' || return 1
  pr_git switch -q main && echo v1 > "$pr/outside" && echo n > "$pr/base-new" && mkdir -p "$pr/lib" \
    && echo c > "$pr/lib/new" && pr_git rm -q gone && pr_git add outside base-new lib && pr_link "$two" \
    && pr_git commit -qm 'main 1' && pr_git switch -q work || return 1
  pr_git merge --no-commit main > /dev/null 2>&1
  pr_git checkout -q HEAD -- outside gone && pr_git add lib2 && pr_link "$one" && pr_git commit -qm 'merge 1' || return 1
  pr_git switch -q main && echo v2 > "$pr/outside" && pr_git add outside && pr_git commit -qm 'main 2' && pr_git switch -q work || return 1
  pr_git merge --no-commit main > /dev/null 2>&1
  pr_git checkout -q main -- outside && pr_git rm -q gone && pr_link "$two" && pr_git commit -qm 'merge 2' || return 1
  pr_git update-ref "refs/remotes/$ODD" main
}
push_raw="$(sec "$ROOT/SKILL.md" "$A_PUSH" | sed -n 's/^- \*\*확인하는 명령\*\*: [^`]*`\([^`]*\)`.*/\1/p')"
if pr_merge_repo && [ -n "$push_raw" ]; then
  push_all="$(pr_run eval "$(fill "$push_raw" "$ODD")" 2> /dev/null)"
else
  push_all='준비 실패'
fi
# push_at <커밋 제목> — push_out 을 그 커밋의 파일 목록으로 바꾼다.
push_at() { [ "$push_all" = '준비 실패' ] || push_out="$(printf '%s\n' "$push_all" | S="$1" awk '/^[0-9a-f]+ / { f = (substr($0, index($0, " ") + 1) == ENVIRON["S"]) } f')"; }
push_out="$push_all"
push_at 'merge 1'
push_case '병합에서 버린 베이스의 수정이 나옴' '있음' "^M${T}outside$"
push_case '병합에서 버린 베이스의 삭제가 나옴' '있음' "^A${T}gone$"
push_case '병합에서 버린 서브모듈 변경이 나옴' '있음' "^M${T}engine$"
push_case '병합하며 옮겨진 베이스의 파일이 나옴' '있음' "^R100${T}lib/new${T}lib2/new$"
push_case '병합에서 그대로 받은 파일은 나오지 않음' '없음' "${T}base-new$"
push_at 'merge 2'
push_case '다음 병합에서 되돌린 파일도 나옴' '있음' "^M${T}outside$"

# same_as_direct <설명> <명령> <직접 넘긴 Git 인자...> — 셸로 읽은 명령과 인자를 직접 넘긴 Git의 결과가 같은지 본다.
same_as_direct() {
  local desc="$1" got want; got="$(pr_run eval "$(fill "$2" "$ODD")" 2> /dev/null)"; shift 2
  want="$(pr_git "$@")"
  if [ -n "$want" ] && [ "$got" = "$want" ]; then ok "$desc"; else ng "$desc"; fi
}
same_as_direct 'push 전 확인 실행: 특수 문자가 든 베이스도 그대로 넘어감' "$push_raw" \
  -c merge.directoryRenames=false log --format='%h %s' --name-status -M --remerge-diff --ignore-submodules=dirty "$ODD..HEAD"
out="$(pr_run eval "$(fill "$push_raw" 'origin/none')" 2> /dev/null)"; rc=$?
if [ "$push_all" != '준비 실패' ] && [ "$rc" -ne 0 ] && [ -z "$out" ]; then ok 'push 전 확인 실행: 없는 베이스는 실패로 끝남'; else ng "push 전 확인 실행: 없는 베이스가 실패하지 않음 (종료 코드 ${rc})"; fi

# PR 뒤에 고친 커밋만 견주는지 본다. 리뷰 조치를 띄울 때의 PR 최신 커밋을 `'^<SHA>'`로 더해 실행한다 (issue #191).
pr="$TMP/push-later"
pr_later_repo() {
  mkdir -p "$pr" && pr_git init -q -b main && pr_git config user.name t && pr_git config user.email t@example.com \
    && pr_git config commit.gpgsign false || return 1
  echo base > "$pr/app"; pr_commit base && pr_git switch -q -c work || return 1
  echo work > "$pr/app"; echo first > "$pr/first-round"; pr_commit 'first round' && pr_head="$(pr_git rev-parse HEAD)" \
    && pr_git switch -q main || return 1
  echo main > "$pr/app"; echo m > "$pr/base-later"; pr_commit 'main later' && pr_git switch -q work || return 1
  # 충돌이 나야 한다. 충돌 없이 합쳐지면 준비 실패다.
  pr_git merge -q main > /dev/null 2>&1 && return 1
  echo solved > "$pr/app"; pr_commit 'solve conflict' || return 1
  echo x > "$pr/unlisted"; pr_commit 'add unlisted' && pr_git rm -q unlisted && pr_commit 'drop unlisted'
}
if pr_later_repo && [ -n "$push_raw" ]; then
  push_out="$(pr_run eval "$(fill "$push_raw" main) '^${pr_head}'" 2> /dev/null)"
else
  push_out='준비 실패'
fi
push_case 'PR 뒤의 병합에서 충돌을 푼 파일이 나옴' '있음' "^M${T}app$"
push_case 'PR 뒤에 넣었다가 지운 정하지 않은 파일이 나옴' '있음' "^A${T}unlisted$"
push_case '앞 차례에 push한 파일은 나오지 않음' '없음' "${T}first-round$"
push_case 'PR 뒤에 베이스에서 병합해 온 파일은 나오지 않음' '없음' "${T}base-later$"
out="$(pr_run eval "$(fill "$push_raw" main) '^0123456789012345678901234567890123456789'" 2> /dev/null)"; rc=$?
if [ "$push_out" != '준비 실패' ] && [ "$rc" -ne 0 ] && [ -z "$out" ]; then ok 'push 전 확인 실행: 없는 최신 커밋은 실패로 끝남'; else ng "push 전 확인 실행: 없는 최신 커밋이 실패하지 않음 (종료 코드 ${rc})"; fi
# 아래의 통계 명령 검사가 앞의 저장소를 이어 쓴다.
pr="$TMP/push-merge"

# --- 결정 기록 파일 (issue #182) ---

REC='## 결정 기록'
D_FILE='### 파일과 기록하는 때'
D_WHAT='### 기록 대상'
D_CELL='### 칸을 적는 방법'
C_DEC="$COPY/templates/decisions-template.md"

DEC_TABLE='<!-- 결정 기록 형식. 칸을 적는 방법은 issue-orchestrate/SKILL.md "결정 기록" 참조 -->

| 번호 | 시점 | 결정 | 주체 | 모델 | effort | 근거 | 바뀐 결정 |
|------|------|------|------|------|--------|------|-----------|'
DEC_PLACE='- **파일**: 이슈 디렉토리의 `issue-<번호>-decisions.md`에 결정을 한 행씩 적는다. 형식은 이 skill 디렉토리의 `templates/decisions-template.md`를 따른다.'
DEC_BY='bot이 기록하고 issue-work의 템플릿과 절차는 바꾸지 않는다.'
DEC_FIRST='- **처음 만드는 때**: `## 진행 순서`의 순서 1이 끝난 뒤 만든다. 시작 선택부터 요구사항 승인까지의 결정을 적고 순서 2를 띄우기 전에 커밋한다.'
DEC_WHY='  - 그 전에 만들지 않는 이유: issue-work가 이슈를 시작할 때 `active/`의 이슈 디렉토리를 모두 `archive/`로 옮긴다. 그래서 순서 1 앞에는 이슈 디렉토리도 만들지 않는다.'
DEC_WHEN='- **기록하는 때**: 결정이 나온 때에 적고, 실행 중인 워커가 없을 때 이 파일만 커밋한다.'
DEC_NINE='- **순서 9의 앞뒤**: 적은 것을 모두 커밋한 뒤 순서 9를 띄운다. 순서 9가 실행되는 동안 나온 결정은 그 워커가 끝난 뒤 옮겨진 파일에 적는다.'
DEC_LAST='- **마지막 커밋**: `## 진행 순서`의 순서 9(마무리)와 순서 10(PR 제출) 사이에 한다. PR 단계에서 bot이 할 답은 `## 대리 답변`의 표에 정해져 있으므로 미리 적고 커밋한 뒤 순서 10을 띄운다.'
DEC_AFTER='- **순서 10부터**: 이 파일을 고치지 않는다. 미리 적은 것과 다르게 정해졌거나 새로 나온 결정은 완료 보고서에만 적는다.'
DEC_PATH='- **경로**: `active/issue-<번호>/`나 `99_workspace/`가 든 경로를 적지 않고 파일 이름만 적는다.'

record_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$D_FILE")"
  has "$s" "$DEC_PLACE" || echo '파일과 한 행씩'
  sec "$1/SKILL.md" "$REC" | sed '/^### /,$d' | grep -F -- "$DEC_BY" > /dev/null || echo '기록하는 쪽'
  has "$s" "$DEC_FIRST" || echo '처음 만드는 때'
  has "$s" "$DEC_WHY" || echo '먼저 만들지 않는 이유'
  has "$s" "$DEC_WHEN" || echo '기록하는 때'
  has "$s" "$DEC_NINE" || echo '순서 9의 앞뒤'
  has "$s" "$DEC_LAST" || echo '마지막 커밋'
  has "$s" "$DEC_AFTER" || echo '순서 10부터'
  has "$s" "$DEC_PATH" || echo '경로'
  [ "$(cat "$1/templates/decisions-template.md" 2> /dev/null)" = "$DEC_TABLE" ] || echo '표 머리'
}

assert_clean '결정 기록 파일: 위치, 기록하는 때, 표 머리 여덟 칸' record_violations
assert_reject '결정 기록 파일: 위치를 바꾼 사본 격추' record_violations '파일과 한 행씩' \
  sub_in "$C_SKILL" "$D_FILE" '이슈 디렉토리의 `issue-<번호>-decisions.md`' '`.ai/99_workspace/decisions.md`'
assert_reject '결정 기록 파일: 한 행에 모아 적게 바꾼 사본 격추' record_violations '파일과 한 행씩' \
  sub_in "$C_SKILL" "$D_FILE" '결정을 한 행씩 적는다.' '결정을 모아 적는다.'
assert_reject '결정 기록 파일: 워커가 기록하게 바꾼 사본 격추' record_violations '기록하는 쪽' \
  sub_in "$C_SKILL" "$REC" 'bot이 기록하고' '워커가 기록하고'
assert_reject '결정 기록 파일: 순서 1 앞에 만들게 바꾼 사본 격추' record_violations '처음 만드는 때' \
  sub_in "$C_SKILL" "$D_FILE" '순서 1이 끝난 뒤 만든다.' '순서 1을 띄우기 전에 만든다.'
assert_reject '결정 기록 파일: 순서 2 뒤에 커밋하게 바꾼 사본 격추' record_violations '처음 만드는 때' \
  sub_in "$C_SKILL" "$D_FILE" '순서 2를 띄우기 전에 커밋한다.' '순서 2가 끝난 뒤 커밋한다.'
assert_reject '결정 기록 파일: 먼저 만들지 않는 이유를 뺀 사본 격추' record_violations '먼저 만들지 않는 이유' \
  drop_with "$C_SKILL" '  - 그 전에 만들지 않는 이유:'
assert_reject '결정 기록 파일: 워커가 실행 중일 때도 커밋하게 바꾼 사본 격추' record_violations '기록하는 때' \
  sub_in "$C_SKILL" "$D_FILE" '실행 중인 워커가 없을 때 이 파일만 커밋한다.' '바로 커밋한다.'
assert_reject '결정 기록 파일: 커밋하지 않고 순서 9를 띄우게 바꾼 사본 격추' record_violations '순서 9의 앞뒤' \
  sub_in "$C_SKILL" "$D_FILE" '적은 것을 모두 커밋한 뒤 순서 9를 띄운다.' '순서 9를 띄운다.'
assert_reject '결정 기록 파일: PR 뒤에 커밋하게 바꾼 사본 격추' record_violations '마지막 커밋' \
  sub_in "$C_SKILL" "$D_FILE" '미리 적고 커밋한 뒤 순서 10을 띄운다.' '순서 10이 끝난 뒤 적고 커밋한다.'
assert_reject '결정 기록 파일: PR 뒤에도 고치게 바꾼 사본 격추' record_violations '순서 10부터' \
  sub_in "$C_SKILL" "$D_FILE" '이 파일을 고치지 않는다. 미리' '이 파일에 이어 적는다. 미리'
assert_reject '결정 기록 파일: 끊기는 경로를 적게 바꾼 사본 격추' record_violations '경로' \
  sub_in "$C_SKILL" "$D_FILE" '경로를 적지 않고 파일 이름만 적는다.' '경로를 그대로 적는다.'
for cell in 번호 시점 결정 주체 모델 effort 근거 '바뀐 결정'; do
  assert_reject "결정 기록 파일: 칸을 뺀 사본 격추 (${cell})" record_violations '표 머리' \
    sub_str "$C_DEC" "| ${cell} |" '|'
done
assert_reject '결정 기록 파일: 칸을 더한 사본 격추' record_violations '표 머리' \
  sub_str "$C_DEC" '| 바뀐 결정 |' '| 바뀐 결정 | 비고 |'

# --- 기록 대상 (issue #182) ---

TARGET_HEAD='- **적는 것**: 아래 셋이 전부다.'
TARGET_ITEMS='  - 소유자가 멈춤에서 내린 결정
  - bot이 대신 답한 질의 가운데 선택지가 있던 것
  - 워커가 spec·plan에 적은 결정과 변경'
TARGET_NOT='- **적지 않는 것**: 재개 확인 같은 진행 확인은 적지 않는다.'

target_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$D_WHAT")"
  has "$s" "$TARGET_HEAD" || echo '전부라는 문장'
  [ "$(under "$s" '- **적는 것**:')" = "$TARGET_ITEMS" ] || echo '대상 셋'
  has "$s" "$TARGET_NOT" || echo '진행 확인'
}

assert_clean '기록 대상: 셋의 닫힌 목록과 진행 확인' target_violations
while IFS= read -r item; do
  assert_reject "기록 대상: 하나를 뺀 사본 격추 (${item#  - })" target_violations '대상 셋' drop_line "$C_SKILL" "$item"
done <<LIST
$TARGET_ITEMS
LIST
assert_reject '기록 대상: 하나를 더한 사본 격추' target_violations '대상 셋' \
  add_after "$C_SKILL" '  - 워커가 spec·plan에 적은 결정과 변경' '  - 워커의 재시도'
assert_reject '기록 대상: 셋을 예시로 바꾼 사본 격추' target_violations '전부라는 문장' \
  sub_in "$C_SKILL" "$D_WHAT" '아래 셋이 전부다.' '아래 셋 같은 것이다.'
assert_reject '기록 대상: 진행 확인도 적게 바꾼 사본 격추' target_violations '진행 확인' \
  sub_in "$C_SKILL" "$D_WHAT" '진행 확인은 적지 않는다.' '진행 확인도 적는다.'

# --- 결정 주체 (issue #182) ---

WHO_VALUES='- **주체**: `소유자`와 `AI` 가운데 하나를 적는다. 값은 이 둘이 전부이고, bot과 워커가 정한 것은 모두 `AI`다.'
WHO_MODEL='- **모델과 effort**: `AI`인 행에는 정한 bot이나 워커의 모델과 effort를 적는다. issue-work `작업 진행 중`의 `수행 effort` 규칙대로 실행 기록에서 읽고, 확인할 수 없으면 `-`를 적는다.'
WHO_BASIS='- **근거**: `AI`인 행에는 따른 스킬 조항(스킬과 절의 이름)을 적고, 따른 조항이 없으면 `재량`을 적는다.'
WHO_USE='  - 쓰임: 회고에서 고칠 곳을 가른다. 조항을 따른 결정이 틀렸으면 스킬을 고치고, `재량`이 틀렸으면 조항을 더한다.'
WHO_OWNER='- **`소유자`인 행**: 모델, effort, 근거에 `-`를 적는다. 워커가 spec에 옮겨 적은 소유자의 결정은 이미 `소유자` 행이 있으면 다시 적지 않는다.'

who_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$D_CELL")"
  has "$s" "$WHO_VALUES" || echo '값 둘'
  has "$s" "$WHO_MODEL" || echo '모델과 effort'
  has "$s" "$WHO_BASIS" || echo '근거'
  has "$s" "$WHO_USE" || echo '근거의 쓰임'
  has "$s" "$WHO_OWNER" || echo '소유자 행'
  grep -F -- '| 주체 | 모델 | effort | 근거 |' "$1/templates/decisions-template.md" > /dev/null 2>&1 || echo '주체 칸'
}

assert_clean '결정 주체: 값 둘과 AI 행의 세 칸' who_violations
assert_reject '결정 주체: 값을 더한 사본 격추' who_violations '값 둘' \
  sub_in "$C_SKILL" "$D_CELL" '`소유자`와 `AI` 가운데' '`소유자`, `bot`, `워커` 가운데'
assert_reject '결정 주체: 모델을 적지 않게 바꾼 사본 격추' who_violations '모델과 effort' \
  sub_in "$C_SKILL" "$D_CELL" '워커의 모델과 effort를 적는다.' '워커의 이름을 적는다.'
assert_reject '결정 주체: 확인할 수 없는 값을 짐작하게 바꾼 사본 격추' who_violations '모델과 effort' \
  sub_in "$C_SKILL" "$D_CELL" '확인할 수 없으면 `-`를 적는다.' '확인할 수 없으면 짐작해 적는다.'
assert_reject '결정 주체: 재량을 뺀 사본 격추' who_violations '근거' \
  sub_in "$C_SKILL" "$D_CELL" '따른 조항이 없으면 `재량`을 적는다.' '따른 조항이 없으면 비워 둔다.'
assert_reject '결정 주체: 근거의 쓰임을 뺀 사본 격추' who_violations '근거의 쓰임' \
  drop_with "$C_SKILL" '  - 쓰임: 회고에서'
assert_reject '결정 주체: 소유자의 결정을 두 번 적게 바꾼 사본 격추' who_violations '소유자 행' \
  sub_in "$C_SKILL" "$D_CELL" '행이 있으면 다시 적지 않는다.' '행이 있어도 다시 적는다.'
assert_reject '결정 주체: 템플릿에서 주체 칸을 뺀 사본 격추' who_violations '주체 칸' \
  sub_str "$C_DEC" '| 주체 |' '|'

# --- 워커의 결정 (issue #182) ---

BY_WORKER='  - 워커의 결정: 내용을 옮기지 않고 spec·plan의 번호와 한 줄 제목만 적는다. 번호가 없는 항목은 번호 대신 절 이름을 적는다.'

by_worker_violations() {
  has "$(under "$(sec "$1/SKILL.md" "$D_CELL")" '- **결정**:')" "$BY_WORKER" || echo '번호와 한 줄 제목'
}

assert_clean '워커의 결정: 번호와 한 줄 제목만' by_worker_violations
assert_reject '워커의 결정: 내용을 옮기게 바꾼 사본 격추' by_worker_violations '번호와 한 줄 제목' \
  sub_in "$C_SKILL" "$D_CELL" '내용을 옮기지 않고 spec·plan의 번호와 한 줄 제목만 적는다.' 'spec·plan의 번호와 내용을 옮겨 적는다.'
assert_reject '워커의 결정: 제목만 적게 바꾼 사본 격추' by_worker_violations '번호와 한 줄 제목' \
  sub_in "$C_SKILL" "$D_CELL" '번호와 한 줄 제목만' '한 줄 제목만'
assert_reject '워커의 결정: 문장을 뺀 사본 격추' by_worker_violations '번호와 한 줄 제목' \
  drop_with "$C_SKILL" '  - 워커의 결정:'

# --- 바뀐 결정 (issue #182) ---

CHANGED_ROW='- **바뀐 결정**: 결정이 바뀌면 기존 행을 고치지 않고 새 행을 더해, 이 칸에 바뀐 결정의 행 번호를 적는다. 바꾼 것이 없는 행은 `-`를 적는다.'
CHANGED_NO='- **번호**: 1부터 차례로 붙이고 다시 매기지 않는다.'

changed_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$D_CELL")"
  has "$s" "$CHANGED_ROW" || echo '새 행과 행 번호'
  has "$s" "$CHANGED_NO" || echo '번호 유지'
}

assert_clean '바뀐 결정: 새 행과 행 번호' changed_violations
assert_reject '바뀐 결정: 기존 행을 고치게 바꾼 사본 격추' changed_violations '새 행과 행 번호' \
  sub_in "$C_SKILL" "$D_CELL" '기존 행을 고치지 않고 새 행을 더해, 이 칸에' '기존 행을 고치고, 이 칸에'
assert_reject '바뀐 결정: 행 번호를 뺀 사본 격추' changed_violations '새 행과 행 번호' \
  sub_in "$C_SKILL" "$D_CELL" '바뀐 결정의 행 번호를 적는다.' '바뀌었다고 적는다.'
assert_reject '바뀐 결정: 번호를 다시 매기게 바꾼 사본 격추' changed_violations '번호 유지' \
  sub_in "$C_SKILL" "$D_CELL" '붙이고 다시 매기지 않는다.' '붙이고 행을 지우면 다시 매긴다.'

# --- 한 줄 알림 (issue #182) ---

REPORT='## 보고'
P_LINE='### 진행 알림'
P_DONE='### 완료 보고서'
P_L0='### 즉시 수행(L0)의 보고'
LINE_RULE='- **한 줄 알림**: Task 완료와 회차 전환은 멈추지 않고 한 줄로 알린다.'
LINE_STOP='회차를 시작하기 전의 멈춤은 `반복 멈춤`이 따로 정한다.'

line_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$P_LINE")"
  has "$s" "$LINE_RULE" || echo '한 줄 알림'
  has "$s" "$LINE_STOP" || echo '반복 멈춤과의 구분'
}

assert_clean '한 줄 알림: Task 완료와 회차 전환' line_violations
assert_reject '한 줄 알림: 멈추게 바꾼 사본 격추' line_violations '한 줄 알림' \
  sub_in "$C_SKILL" "$P_LINE" '멈추지 않고 한 줄로 알린다.' '한 줄로 알리고 답을 기다린다.'
assert_reject '한 줄 알림: Task 완료를 뺀 사본 격추' line_violations '한 줄 알림' \
  sub_in "$C_SKILL" "$P_LINE" 'Task 완료와 회차 전환은' '회차 전환은'
assert_reject '한 줄 알림: 회차 전환을 뺀 사본 격추' line_violations '한 줄 알림' \
  sub_in "$C_SKILL" "$P_LINE" 'Task 완료와 회차 전환은' 'Task 완료는'
assert_reject '한 줄 알림: 반복 멈춤과의 구분을 뺀 사본 격추' line_violations '반복 멈춤과의 구분' \
  sub_in "$C_SKILL" "$P_LINE" "$LINE_STOP" ''

# --- 완료 보고서 위치 (issue #182) ---

DONE_PLACE='- **쓰는 때와 위치**: 드래프트 PR을 제출하고 순서 11이 끝난 뒤 이슈의 worktree에 있는 `.ai/99_workspace/issue-<번호>-completion-report.md`에 쓴다. PR 뒤에 쓰는 파일이므로 커밋하지 않는다.'
DONE_CHAT='- **채팅에 올릴 것**: 보고서의 `결론`과 `소유자가 정할 것` 둘을 올리고 보고서의 위치를 알린다.'

done_place_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$P_DONE")"
  has "$s" "$DONE_PLACE" || echo '때와 위치'
  has "$s" "$DONE_CHAT" || echo '채팅에 올릴 둘'
}

assert_clean '완료 보고서 위치: 때, 경로, 채팅에 올릴 둘' done_place_violations
assert_reject '완료 보고서 위치: 경로를 바꾼 사본 격추' done_place_violations '때와 위치' \
  sub_in "$C_SKILL" "$P_DONE" '.ai/99_workspace/issue-<번호>-completion-report.md' '.ai/99_workspace/report.md'
assert_reject '완료 보고서 위치: PR 앞에 쓰게 바꾼 사본 격추' done_place_violations '때와 위치' \
  sub_in "$C_SKILL" "$P_DONE" '드래프트 PR을 제출하고 순서 11이 끝난 뒤' '드래프트 PR을 제출하기 전에'
assert_reject '완료 보고서 위치: PR 뒤에 커밋하게 바꾼 사본 격추' done_place_violations '때와 위치' \
  sub_in "$C_SKILL" "$P_DONE" '커밋하지 않는다.' '따로 커밋한다.'
assert_reject '완료 보고서 위치: 결론만 올리게 바꾼 사본 격추' done_place_violations '채팅에 올릴 둘' \
  sub_in "$C_SKILL" "$P_DONE" '`결론`과 `소유자가 정할 것` 둘을' '`결론`을'
assert_reject '완료 보고서 위치: 전문을 올리게 바꾼 사본 격추' done_place_violations '채팅에 올릴 둘' \
  sub_in "$C_SKILL" "$P_DONE" '보고서의 `결론`과 `소유자가 정할 것` 둘을' '보고서의 전문을'

# --- 완료 보고서 형식 (issue #182) ---

C_REP="$COPY/templates/completion-report-template.md"
REP_HEADINGS='# 이슈 #<번호> 완료 보고서
## 결론
## 소유자가 정할 것
## 중요 변경
## 변경 통계와 테스트 결과
## 건너뛴 것과 남은 것'
REP_TABLE='| 변경 | 이전 동작 | 이후 동작 |
|------|-----------|-----------|'
REP_STAT="git diff --shortstat '<베이스>...HEAD' -- . ':(exclude).ai'"
REP_FAIL='명령이 실패하면 수 대신 실패했다고 적는다.'
REP_FORMAT='- **형식**: 이 skill 디렉토리의 `templates/completion-report-template.md`를 따른다. 절은 `결론`, `소유자가 정할 것`, `중요 변경`, `변경 통계와 테스트 결과`, `건너뛴 것과 남은 것`의 순서다.'
REP_COUNT="- **변경 통계**: worktree의 최상위에서 \`${REP_STAT}\`로 세어 \`.ai\` 아래를 뺀다."
REP_TEST='- **테스트 결과**: 순서 9의 전체 회귀에서 실행한 명령과 통과·실패 수를 적는다.'

report_form_violations() {
  local f="$1/templates/completion-report-template.md" s
  s="$(sec "$1/SKILL.md" "$P_DONE")"
  has "$s" "$REP_FORMAT" || echo '형식 문장'
  has "$s" "$REP_COUNT" || echo '변경 통계 문장'
  has "$(printf '%s\n' "$s" | grep -F -- '- **변경 통계**:')" "$REP_FAIL" || echo '통계의 실패'
  has "$s" "$REP_TEST" || echo '테스트 결과 문장'
  [ -r "$f" ] || { echo '파일 없음'; return; }
  [ "$(grep -E '^[[:space:]]*#+ ' "$f")" = "$REP_HEADINGS" ] || echo '제목 순서'
  [ "$(sec "$f" '## 중요 변경' | grep '^|')" = "$REP_TABLE" ] || echo '이전과 이후 칸'
  s="$(sec "$f" '## 변경 통계와 테스트 결과')"
  has "$s" "$REP_STAT" || echo '통계 명령'
  has "$s" '- **테스트 결과**:' || echo '테스트 결과 줄'
}

assert_clean '완료 보고서 형식: 제목 다섯, 이전과 이후, 통계' report_form_violations
assert_reject '완료 보고서 형식: 제목의 순서를 바꾼 사본 격추' report_form_violations '제목 순서' \
  swap_str "$C_REP" '## 결론' '## 소유자가 정할 것'
for heading in '결론' '소유자가 정할 것' '중요 변경' '변경 통계와 테스트 결과' '건너뛴 것과 남은 것'; do
  assert_reject "완료 보고서 형식: 제목을 뺀 사본 격추 (${heading})" report_form_violations '제목 순서' \
    drop_line "$C_REP" "## ${heading}"
done
assert_reject '완료 보고서 형식: 제목을 더한 사본 격추' report_form_violations '제목 순서' \
  add_after "$C_REP" '## 건너뛴 것과 남은 것' '## 회고'
assert_reject '완료 보고서 형식: 이전 동작 칸을 뺀 사본 격추' report_form_violations '이전과 이후 칸' \
  sub_str "$C_REP" '| 이전 동작 |' '|'
assert_reject '완료 보고서 형식: 템플릿의 통계에 .ai를 넣은 사본 격추' report_form_violations '통계 명령' \
  sub_str "$C_REP" " -- . ':(exclude).ai'" ''
assert_reject '완료 보고서 형식: 테스트 결과 줄을 뺀 사본 격추' report_form_violations '테스트 결과 줄' \
  drop_with "$C_REP" '- **테스트 결과**:'
assert_reject '완료 보고서 형식: SKILL.md의 절 순서를 바꾼 사본 격추' report_form_violations '형식 문장' \
  sub_in "$C_SKILL" "$P_DONE" '절은 `결론`, `소유자가 정할 것`,' '절은 `소유자가 정할 것`, `결론`,'
assert_reject '완료 보고서 형식: SKILL.md의 통계에 .ai를 넣은 사본 격추' report_form_violations '변경 통계 문장' \
  sub_in "$C_SKILL" "$P_DONE" " -- . ':(exclude).ai'" ''
assert_reject '완료 보고서 형식: 통계가 실패할 때의 문장을 뺀 사본 격추' report_form_violations '통계의 실패' \
  sub_in "$C_SKILL" "$P_DONE" " $REP_FAIL" ''
assert_reject '완료 보고서 형식: SKILL.md의 통계에서 인용을 뺀 사본 격추' report_form_violations '변경 통계 문장' \
  sub_in "$C_SKILL" "$P_DONE" "'<베이스>...HEAD'" '<베이스>...HEAD'
assert_reject '완료 보고서 형식: 템플릿의 통계에서 인용을 뺀 사본 격추' report_form_violations '통계 명령' \
  sub_str "$C_REP" "'<베이스>...HEAD'" '<베이스>...HEAD'
assert_reject '완료 보고서 형식: 실패 수를 뺀 사본 격추' report_form_violations '테스트 결과 문장' \
  sub_in "$C_SKILL" "$P_DONE" '통과·실패 수를' '통과 수를'

# 템플릿에 적힌 통계 명령을 임시 저장소에서 실행해 `.ai` 아래가 빠지는지 본다. 물려받은 Git 환경 변수와 설정은 쓰지 않는다 (K-0101).
stat_files() {
  (
    unset "${!GIT_@}"; export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
    git init -q -b main "$TMP/stat" && cd "$TMP/stat" || exit
    git config user.name t; git config user.email t@example.com; git config commit.gpgsign false
    git commit -q --allow-empty -m base && git switch -q -c work
    mkdir -p .ai src && echo a > .ai/a.md && echo b > src/b && echo c > c && git add -A && git commit -q -m work
    eval "$(printf '%s\n' "$1" | sed 's/<베이스>/main/')" | sed -E 's/^ *([0-9]+) files? changed.*/\1/'
  )
}
stat_cmd="$(grep -oE "git diff --shortstat [^\`]*" "$ROOT/templates/completion-report-template.md" 2> /dev/null)"
if [ -n "$stat_cmd" ] && [ "$(stat_files "$stat_cmd")" = 2 ]; then
  ok '완료 보고서 형식: 통계 명령이 .ai 아래를 빼고 셈'
else
  ng '완료 보고서 형식: 통계 명령이 .ai 아래를 빼고 세지 않음'
fi

same_as_direct '완료 보고서 형식: 특수 문자가 든 베이스도 통계 명령에 그대로 넘어감' "$stat_cmd" \
  diff --shortstat "$ODD...HEAD" -- . ':(exclude).ai'

# --- 러너의 격리 (issue #182) ---

# 물려받은 Git 환경 변수가 바깥 저장소를 가리켜도 통계 검사가 그 저장소를 바꾸지 않는지 모의 저장소로 본다 (K-0101).
iso="$TMP/iso"
iso_git() { ( unset "${!GIT_@}"; export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null; git -C "$iso/outer" "$@" ); }
iso_state() { cksum < "$iso/outer/.git/config"; cksum < "$iso/outer/.git/index"; cat "$iso/outer/.git/HEAD"; iso_git for-each-ref; }
for var in GIT_CONFIG GIT_DIR GIT_COMMON_DIR GIT_INDEX_FILE; do
  rm -rf "${TMP:?}/iso"; mkdir -p "$iso/outer" "$iso/tmp"
  iso_git init -q -b main && iso_git config user.name owner && iso_git config user.email owner@example.com \
    && iso_git config commit.gpgsign false && echo a > "$iso/outer/a" && iso_git add a && iso_git commit -qm base \
    && echo staged > "$iso/outer/s" && iso_git add s || { ng "러너의 격리: ${var} — 모의 저장소를 만들지 못함"; continue; }
  case "$var" in
    (GIT_CONFIG) val="$iso/outer/.git/config" ;;
    (GIT_INDEX_FILE) val="$iso/outer/.git/index" ;;
    (*) val="$iso/outer/.git" ;;
  esac
  before="$(iso_state)"
  got="$(TMP="$iso/tmp"; export "$var=$val"; stat_files "$stat_cmd" 2> /dev/null)"
  if [ "$got" = 2 ]; then ok "러너의 격리: ${var}가 있어도 통계 결과가 같음"; else ng "러너의 격리: ${var}가 있으면 통계 결과가 다름 (실제 ${got})"; fi
  if [ "$(iso_state)" = "$before" ]; then ok "러너의 격리: ${var}가 가리키는 저장소가 그대로임"; else ng "러너의 격리: ${var}가 가리키는 저장소가 바뀜"; fi
done

# 임시 디렉토리를 만들지 못하면 다른 명령을 실행하기 전에 끝나는지 러너의 앞부분만 실행해 본다.
# 지우고 만드는 명령은 기록만 하는 가짜로 바꾼다. 고치기 전의 러너는 최상위 경로를 지우려 했다.
hd="$TMP/head"
mkdir -p "$hd/bin"
for cmd in rm mkdir cp mv git; do printf '#!/bin/sh\necho "%s $*" >> "%s/log"\n' "$cmd" "$hd" > "$hd/bin/$cmd"; done
{ awk '/^# --- 읽기 함수/ { exit } { print }' "$HERE/run-tests.sh"; echo 'echo 계속함; rm -rf "$COPY"; mkdir -p "$COPY"'; } > "$hd/head.sh"
for kind in '실패' '빈 경로'; do
  if [ "$kind" = '실패' ]; then rc=1; else rc=0; fi
  printf '#!/bin/sh\nexit %s\n' "$rc" > "$hd/bin/mktemp"; chmod +x "$hd/bin/"*; : > "$hd/log"
  out="$(PATH="$hd/bin:$PATH" bash "$hd/head.sh" 2> /dev/null)"; rc=$?
  if [ "$rc" -ne 0 ] && [ -z "$out" ] && [ ! -s "$hd/log" ]; then
    ok "러너의 격리: 임시 디렉토리를 만들지 못하면 바로 끝남 (${kind})"
  else
    ng "러너의 격리: 임시 디렉토리를 만들지 못해도 이어서 실행함 (${kind}, 종료 코드 ${rc}, 기록: $(tr '\n' ',' < "$hd/log"))"
  fi
done

# --- 중요 변경 워커 (issue #182) ---

MAIN_WORKER='- **중요 변경을 쓰는 워커**: 구현 워커와 다른 새 워커(순서 11)가 diff를 읽어 쓴다. 모델과 effort는 구현 검증의 값을 쓴다.'
MAIN_COPY='  - 옮기기: bot은 그 워커가 완료 보고에 담은 변경마다의 이전 동작과 이후 동작을 고치지 않고 표에 옮긴다.'

main_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$P_DONE")"
  has "$s" "$MAIN_WORKER" || echo '새 워커와 모델'
  has "$s" "$MAIN_COPY" || echo '옮기기'
}

assert_clean '중요 변경 워커: 다른 새 워커와 구현 검증 모델' main_violations
assert_reject '중요 변경 워커: 구현 워커로 바꾼 사본 격추' main_violations '새 워커와 모델' \
  sub_in "$C_SKILL" "$P_DONE" '구현 워커와 다른 새 워커(순서 11)가' '마지막 구현 워커가'
assert_reject '중요 변경 워커: 구현 모델로 바꾼 사본 격추' main_violations '새 워커와 모델' \
  sub_in "$C_SKILL" "$P_DONE" '구현 검증의 값을 쓴다.' '구현의 값을 쓴다.'
assert_reject '중요 변경 워커: diff를 읽지 않게 바꾼 사본 격추' main_violations '새 워커와 모델' \
  sub_in "$C_SKILL" "$P_DONE" 'diff를 읽어 쓴다.' 'summary를 읽어 쓴다.'
assert_reject '중요 변경 워커: bot이 고쳐 쓰게 바꾼 사본 격추' main_violations '옮기기' \
  sub_in "$C_SKILL" "$P_DONE" '고치지 않고 표에 옮긴다.' '다듬어 표에 옮긴다.'

# --- 즉시 수행 (issue #182) ---

L0_POINT='  - 즉시 수행(L0)을 고르면: 구현 모델의 워커 하나로 진행하고 결과를 채팅에 보고한다. 이슈 디렉토리와 PR이 없으므로 결정 기록 파일과 완료 보고서를 만들지 않는다. 지시문은 `즉시 수행(L0)의 지시문`을, 보고는 `즉시 수행(L0)의 보고`를 따른다.'
R_L0='### 즉시 수행(L0)의 지시문'
L0_SWAP='고정 문구의 첫 두 항목을 아래로 바꿔 쓰고 나머지 항목은 그대로 넣는다.'
L0_WHY='issue-work의 `즉시 수행`은 문서를 쓰지 않고 사용자가 요청할 때만 커밋한다.'
L0_NOTE='- `/issue-work <번호>`로 시작해 즉시 수행(L0)으로 진행한다. 소유자가 방식을 이미 골랐으므로 시작 선택을 다시 묻지 않는다.
- 커밋하지 않고, 결과를 완료 보고에 담은 뒤 끝낸다. 소유자가 커밋을 요청했다고 조율자가 알린 때만 커밋한다.'
L0_REPORT='- **알릴 것**: 워커가 완료 보고에 담은 결과(바뀐 파일, AC별 결과, 실행한 명령과 결과, 확인하지 못한 항목)와 변경이 있는 worktree의 위치를 채팅에 알린다.'
L0_FILES='- **만들지 않는 것**: 결정 기록 파일과 완료 보고서를 만들지 않는다.'
L0_COMMIT='- **커밋**: 소유자가 요청할 때만 한다. 커밋하지 않은 변경이 있으면 있다고 함께 알린다.'

instant_violations() {
  local f="$1/SKILL.md" s
  has "$(sec "$f" "$M_START")" "$L0_POINT" || echo '가리키는 문장'
  s="$(sec "$f" "$R_L0")"
  has "$s" "$L0_SWAP" || echo '바꿔 쓰는 항목'
  has "$s" "$L0_WHY" || echo '이유'
  [ "$(fence "$s" 1)" = "$L0_NOTE" ] || echo '지시문'
  s="$(sec "$f" "$P_L0")"
  has "$s" "$L0_REPORT" || echo '알릴 것'
  has "$s" "$L0_FILES" || echo '만들지 않는 것'
  has "$s" "$L0_COMMIT" || echo '커밋'
}

assert_clean '즉시 수행: 지시문과 보고' instant_violations
assert_reject '즉시 수행: 가리키는 문장을 뺀 사본 격추' instant_violations '가리키는 문장' \
  sub_in "$C_SKILL" "$M_START" ' 지시문은 `즉시 수행(L0)의 지시문`을, 보고는 `즉시 수행(L0)의 보고`를 따른다.' ''
assert_reject '즉시 수행: 나머지 고정 문구를 빼게 바꾼 사본 격추' instant_violations '바꿔 쓰는 항목' \
  sub_in "$C_SKILL" "$R_L0" '나머지 항목은 그대로 넣는다.' '나머지 항목은 뺀다.'
assert_reject '즉시 수행: 커밋하고 끝내게 바꾼 사본 격추' instant_violations '지시문' \
  sub_in "$C_SKILL" "$R_L0" '- 커밋하지 않고, 결과를' '- 커밋하고, 결과를'
assert_reject '즉시 수행: 재개 명령으로 바꾼 사본 격추' instant_violations '지시문' \
  sub_in "$C_SKILL" "$R_L0" '`/issue-work <번호>`로 시작해' '`/issue-work --resume <번호>`로 재개해'
assert_reject '즉시 수행: worktree의 위치를 뺀 사본 격추' instant_violations '알릴 것' \
  sub_in "$C_SKILL" "$P_L0" '와 변경이 있는 worktree의 위치를' '를'
assert_reject '즉시 수행: 완료 보고서를 만들게 바꾼 사본 격추' instant_violations '만들지 않는 것' \
  sub_in "$C_SKILL" "$P_L0" '완료 보고서를 만들지 않는다.' '완료 보고서를 만든다.'
assert_reject '즉시 수행: 묻지 않고 커밋하게 바꾼 사본 격추' instant_violations '커밋' \
  sub_in "$C_SKILL" "$P_L0" '소유자가 요청할 때만 한다.' 'bot이 정해 한다.'

# --- 즉시 수행의 worktree (issue #182) ---

L0_TREE_POINT='worktree는 `## 워커 운영`의 `즉시 수행(L0)의 worktree`를 따른다.'
L0_TREE='- **즉시 수행(L0)의 worktree**: 새 Orca 작업공간(새 worktree)을 만들어 워커를 띄운다. 소유자가 쓰는 폴더와 브랜치에서는 고치지 않는다.'
L0_KEEP='- **정리**: 커밋하지 않은 결과는 그 worktree에만 있으므로 소유자가 요청할 때만 작업공간을 정리한다.'

instant_tree_violations() {
  local f="$1/SKILL.md"
  has "$(sec "$f" "$M_START" | grep -F -- '즉시 수행(L0)을 고르면:')" "$L0_TREE_POINT" || echo '가리키는 문장'
  has "$(sec "$f" "$RUN")" "$L0_TREE" || echo '새 작업공간'
  has "$(sec "$f" "$P_L0")" "$L0_KEEP" || echo '정리'
}

assert_clean '즉시 수행의 worktree: 새 작업공간과 정리하는 때' instant_tree_violations
assert_reject '즉시 수행의 worktree: 가리키는 문장을 뺀 사본 격추' instant_tree_violations '가리키는 문장' \
  sub_in "$C_SKILL" "$M_START" "$L0_TREE_POINT" ''
assert_reject '즉시 수행의 worktree: 문장을 뺀 사본 격추' instant_tree_violations '새 작업공간' \
  drop_with "$C_SKILL" '- **즉시 수행(L0)의 worktree**:'
assert_reject '즉시 수행의 worktree: 소유자의 폴더에 띄우게 바꾼 사본 격추' instant_tree_violations '새 작업공간' \
  sub_in "$C_SKILL" "$RUN" '새 Orca 작업공간(새 worktree)을 만들어' '소유자가 쓰는 폴더에'
assert_reject '즉시 수행의 worktree: 소유자의 폴더와 브랜치를 고치게 바꾼 사본 격추' instant_tree_violations '새 작업공간' \
  sub_in "$C_SKILL" "$RUN" '소유자가 쓰는 폴더와 브랜치에서는 고치지 않는다.' '소유자가 쓰는 폴더와 브랜치에서도 고친다.'
assert_reject '즉시 수행의 worktree: 정리하는 때를 뺀 사본 격추' instant_tree_violations '정리' \
  drop_with "$C_SKILL" '- **정리**: 커밋하지 않은 결과는'
assert_reject '즉시 수행의 worktree: 보고한 뒤 바로 정리하게 바꾼 사본 격추' instant_tree_violations '정리' \
  sub_in "$C_SKILL" "$P_L0" '소유자가 요청할 때만 작업공간을 정리한다.' '보고한 뒤 작업공간을 정리한다.'

# --- 소유자에게 묻는 동안 (issue #182) ---

WAIT_BOT='- **소유자에게 묻는 동안**: 워커의 질문을 소유자에게 올리면 턴을 끝내기 전에 그 워커에게 기다리라고 알린다. 소유자의 답이 오면 그 질문에 답한다.'
WAIT_HOW='  - 알리는 방법: `orchestration` 스킬에 있는, 사용자에게 묻는 동안 워커를 기다리게 하는 명령을 쓴다. 알리지 않고 턴을 끝내면 Orca가 워커에게 스스로 정하라고 안내한다.'
WAIT_SKIP='답을 받지 못한 질문을 보고하고 끝낸 워커도 세지 않는다.'
WAIT_NEXT='  - 답을 받지 못한 질문: 소유자의 답을 받은 뒤 그 답을 지시문에 적어 새 워커를 띄운다. 답을 받기 전에는 띄우지 않는다.'

wait_violations() {
  local f="$1/SKILL.md" s
  s="$(sec "$f" "$A_HOW")"
  has "$s" "$WAIT_BOT" || echo '기다리라고 알림'
  [ "$(under "$s" '- **소유자에게 묻는 동안**:')" = "$WAIT_HOW" ] || echo '알리는 방법'
  s="$(sec "$f" "$R_FAIL")"
  has "$(printf '%s\n' "$s" | grep -F -- '- **세지 않는 것**:')" "$WAIT_SKIP" || echo '세지 않음'
  [ "$(under "$s" '- **세지 않는 것**:')" = "$WAIT_NEXT" ] || echo '답을 받은 뒤'
}

assert_clean '소유자에게 묻는 동안: 알림, 답, 세지 않는 워커' wait_violations
assert_reject '소유자에게 묻는 동안: 턴을 끝낸 뒤에 알리게 바꾼 사본 격추' wait_violations '기다리라고 알림' \
  sub_in "$C_SKILL" "$A_HOW" '턴을 끝내기 전에 그 워커에게' '턴을 끝낸 뒤에 그 워커에게'
assert_reject '소유자에게 묻는 동안: 답을 전하지 않게 바꾼 사본 격추' wait_violations '기다리라고 알림' \
  sub_in "$C_SKILL" "$A_HOW" ' 소유자의 답이 오면 그 질문에 답한다.' ''
assert_reject '소유자에게 묻는 동안: 알리는 방법을 뺀 사본 격추' wait_violations '알리는 방법' \
  drop_with "$C_SKILL" '  - 알리는 방법: `orchestration` 스킬에 있는'
assert_reject '소유자에게 묻는 동안: 그렇게 끝낸 워커를 세게 바꾼 사본 격추' wait_violations '세지 않음' \
  sub_in "$C_SKILL" "$R_FAIL" "$WAIT_SKIP" '답을 받지 못한 질문을 보고하고 끝낸 워커는 센다.'
assert_reject '소유자에게 묻는 동안: 답을 받기 전에 띄우게 바꾼 사본 격추' wait_violations '답을 받은 뒤' \
  sub_in "$C_SKILL" "$R_FAIL" '답을 받기 전에는 띄우지 않는다.' '답을 받기 전에도 띄운다.'

# --- AC에 없는 규칙 (issue #182, K-0111) ---

# AC를 보는 묶음이 다루지 않는 규칙 문장이다. 지워지거나 다른 절로 옮겨지면 드러나게 한다.
RULE_FRONT='조율하는 bot만 쓰고 워커는 쓰지 않습니다.'
RULE_USER='- **쓰는 쪽**: 조율하는 bot만 이 스킬을 따른다. 워커는 이 스킬을 쓰지 않고 bot이 준 지시문과 `issue-work`를 따른다.'
RULE_CHECK='bot은 워커가 `끝났다고 보는 기준`을 채웠는지 확인한 뒤 다음으로 간다.'
RULE_REAUDIT='- **다시 받는 조건**: 계획 감사를 다시 받는 조건이며 issue-work `새 이슈 시작 시` 5단계가 정한다. 계획 감사를 생략한 이슈는 이 조건으로 멈추지 않는다.'
RULE_MODEL='- **모델과 effort**: 순서표의 `모델` 칸이 가리키는 단계의 값을 `고르는 순서`대로 정하고, 워커를 띄울 때마다 지정한다.'
RULE_RECORD='- **워커**: 이 파일의 내용을 고치지 않는다. 순서 9의 워커만 `--clear`로 옮긴다.'
RULE_WHEN='- **시점**: 날짜와 순서표의 순서나 멈춤의 이름을 적는다.'
RULE_MAIN='  - 지시: 중요한 변경을 골라 변경마다 이전 동작과 이후 동작을 적으라고 지시문에 더 적는다.'
RULE_PLACE='- **규칙을 두는 곳**: 항상 적용되는 규칙은 `SOUL.md`에, 이슈 작업 중에만 필요한 규칙은 이 스킬에 둔다.'
RULE_SOUL='공통 모델 파일과 다른 값만 적는다. 빈 칸은 공통 모델 파일의 기본값을 쓴다.'

rule_violations() {
  local f="$1/SKILL.md"
  has "$(front "$f" | grep '^description: ')" "$RULE_FRONT" || echo 'description의 쓰는 쪽'
  has "$(sec "$f" '## 개요')" "$RULE_USER" || echo '쓰는 쪽'
  has "$(sec "$f" "$FLOW" | sed '/^|/,$d')" "$RULE_CHECK" || echo '기준 확인'
  has "$(sec "$f" "$FLOW")" "$RULE_REAUDIT" || echo '다시 받는 조건'
  has "$(sec "$f" "$RUN" | sed '/^### /,$d')" "$RULE_MODEL" || echo '모델과 effort'
  has "$(sec "$f" "$D_FILE")" "$RULE_RECORD" || echo '결정 기록과 워커'
  has "$(sec "$f" "$D_CELL")" "$RULE_WHEN" || echo '시점'
  has "$(sec "$f" "$P_DONE")" "$RULE_MAIN" || echo '중요 변경의 지시'
  has "$(sec "$f" '## bot에 적용하기')" "$RULE_PLACE" || echo '규칙을 두는 곳'
  has "$(sec "$1/templates/SOUL.md" '## 단계별 모델 예외')" "$RULE_SOUL" || echo 'SOUL.md의 빈 칸'
}

assert_clean 'AC에 없는 규칙: 프론트매터와 문장 아홉' rule_violations
assert_reject 'AC에 없는 규칙: description에서 쓰는 쪽을 뺀 사본 격추' rule_violations 'description의 쓰는 쪽' \
  sub_str "$C_SKILL" " $RULE_FRONT" ''
assert_reject 'AC에 없는 규칙: 쓰는 쪽을 뺀 사본 격추' rule_violations '쓰는 쪽' drop_line "$C_SKILL" "$RULE_USER"
assert_reject 'AC에 없는 규칙: 기준 확인을 뺀 사본 격추' rule_violations '기준 확인' \
  sub_in "$C_SKILL" "$FLOW" " $RULE_CHECK" ''
assert_reject 'AC에 없는 규칙: 다시 받는 조건을 뺀 사본 격추' rule_violations '다시 받는 조건' drop_line "$C_SKILL" "$RULE_REAUDIT"
assert_reject 'AC에 없는 규칙: 모델과 effort를 뺀 사본 격추' rule_violations '모델과 effort' drop_line "$C_SKILL" "$RULE_MODEL"
assert_reject 'AC에 없는 규칙: 결정 기록과 워커를 뺀 사본 격추' rule_violations '결정 기록과 워커' drop_line "$C_SKILL" "$RULE_RECORD"
assert_reject 'AC에 없는 규칙: 시점을 뺀 사본 격추' rule_violations '시점' drop_line "$C_SKILL" "$RULE_WHEN"
assert_reject 'AC에 없는 규칙: 중요 변경의 지시를 뺀 사본 격추' rule_violations '중요 변경의 지시' drop_line "$C_SKILL" "$RULE_MAIN"
assert_reject 'AC에 없는 규칙: 규칙을 두는 곳을 뺀 사본 격추' rule_violations '규칙을 두는 곳' drop_line "$C_SKILL" "$RULE_PLACE"
assert_reject 'AC에 없는 규칙: SOUL.md의 빈 칸 규칙을 뺀 사본 격추' rule_violations 'SOUL.md의 빈 칸' drop_line "$C_SOUL" "$RULE_SOUL"

# --- 템플릿의 용도 주석 (issue #182) ---

NOTE_STEP='첫 행의 주석은 뺀다. 남기면 Orca가 주석을 bot의 소개로 보여 준다.'

# 대상은 templates/ 의 모든 파일이다. 뒤에 더하는 템플릿도 걸리도록 목록으로 적지 않는다 (ADR 0010).
usage_violations() {
  local f
  for f in "$1"/templates/*; do
    head -n 1 "$f" | grep -E '^<!-- .*issue-orchestrate/SKILL\.md ".+" 참조 -->$' > /dev/null || echo "용도 주석: ${f##*/}"
  done
  has "$(sec "$1/SKILL.md" "$APPLY" | grep '^3\. ')" "$NOTE_STEP" || echo '복사할 때 주석을 뺌'
  # Orca는 `#`로 시작하지 않는 첫 문단을 bot의 소개로 보여 준다. 주석을 빼면 역할 한 줄이 그 자리다.
  [ "$(sed 1d "$1/templates/SOUL.md" | awk 'NF && !/^#/ { print; exit }')" = "$SOUL_ROLE" ] || echo 'bot의 소개'
}

assert_clean '템플릿의 용도 주석: 네 파일의 첫 행과 복사할 때' usage_violations
for name in SOUL.md models.md decisions-template.md completion-report-template.md; do
  assert_reject "템플릿의 용도 주석: 첫 행을 뺀 사본 격추 (${name})" usage_violations "용도 주석: ${name}" \
    drop_line "$COPY/templates/${name}" "$(head -n 1 "$ROOT/templates/${name}")"
done
assert_reject '템플릿의 용도 주석: 주석 없는 새 템플릿 격추' usage_violations '용도 주석: new.md' \
  write_line "$COPY/templates/new.md" '# 새 템플릿'
assert_reject '템플릿의 용도 주석: 주석까지 복사하게 바꾼 사본 격추' usage_violations '복사할 때 주석을 뺌' \
  sub_in "$C_SKILL" "$APPLY" " $NOTE_STEP" ''

# --- 모델 상태 (issue #187) ---

M_CHECK='### 쓸 수 있는지 확인'
CHECK_WHEN='- **확인하는 때**: 이슈를 시작할 때 `공통 모델 파일`의 빈 값을 채운 뒤, 이슈 시작의 멈춤에서 보여 주기 전에 확인한다.'
CHECK_NEW='  - 새로 말한 모델: 소유자가 멈춤에서 새 모델을 말하면 그때 그 모델만 같은 방법으로 확인한다.'
CHECK_LATER='  - 시작한 뒤: 워커를 띄울 때마다 확인하지 않는다. 워커가 시작하지 못했거나 완료 보고 없이 끝났을 때만 그 모델을 확인한다.'
CHECK_STAGES='- **확인하는 단계**: 진행 방식을 고르기 전이므로 계획, 계획 검증, 구현, 구현 검증 네 단계를 모두 확인한다. 실패했을 때 올릴 모델은 이때 확인하지 않는다.'
CHECK_SAME='  - 같은 모델: 모델과 에이전트가 같으면 한 번만 확인하고 그 결과를 같은 모델을 쓰는 단계에 함께 쓴다. effort는 확인하지 않는다.'
STATE_RULE='- **상태**: 확인한 모델마다 아래 셋 가운데 하나로 정한다. 쓸 수 없음과 `확인 필요`에는 이유를 함께 적는다.'
STATE_NAMES='쓸 수 있음
쓸 수 없음
`확인 필요`'
STATE_START='  - 상태: 단계별 모델마다 `쓸 수 있는지 확인`에서 정한 상태를 함께 보여 준다. 쓸 수 없음과 `확인 필요`에는 이유도 보여 준다. `확인 필요`인 모델을 그대로 쓸지는 소유자가 정한다.'
STATE_STOP='  - 모델의 상태: `쓸 수 있는지 확인`을 마친 뒤 단계별 모델을 상태와 함께 보여 준다.'

# has_line <본문> <행> — 글자가 같은 행이 있는지 본다. 뒤에 예외를 덧붙인 행은 같다고 보지 않는다.
has_line() { printf '%s\n' "$1" | grep -xF -- "$2" > /dev/null; }

state_violations() {
  local f="$1/SKILL.md" s
  s="$(sec "$f" "$M_CHECK")"
  has_line "$s" "$CHECK_WHEN" || echo '확인하는 때'
  has_line "$(under "$s" '- **확인하는 때**:')" "$CHECK_NEW" || echo '새로 말한 모델'
  has_line "$(under "$s" '- **확인하는 때**:')" "$CHECK_LATER" || echo '시작한 뒤'
  has_line "$s" "$CHECK_STAGES" || echo '네 단계'
  has_line "$(under "$s" '- **확인하는 단계**:')" "$CHECK_SAME" || echo '같은 모델'
  has_line "$s" "$STATE_RULE" || echo '상태를 정하는 문장'
  [ "$(under "$s" '- **상태**:' | sed -E 's/^  - ([^:]*):.*/\1/')" = "$STATE_NAMES" ] || echo '상태 값 셋'
  has_line "$(under "$(sec "$f" "$M_START")" '- **모델**:')" "$STATE_START" || echo '추천의 상태'
  has_line "$(under "$(sec "$f" "$S_FIXED")" '- **이슈 시작**:')" "$STATE_STOP" || echo '멈춤의 상태'
}

assert_clean '모델 상태: 네 단계의 확인과 상태 값 셋' state_violations
assert_reject '모델 상태: 보여 준 뒤에 확인하게 바꾼 사본 격추' state_violations '확인하는 때' \
  sub_in "$C_SKILL" "$M_CHECK" '보여 주기 전에 확인한다.' '보여 준 뒤에 확인한다.'
assert_reject '모델 상태: 새로 말한 모델을 확인하지 않게 바꾼 사본 격추' state_violations '새로 말한 모델' \
  sub_in "$C_SKILL" "$M_CHECK" '그때 그 모델만 같은 방법으로 확인한다.' '확인하지 않고 쓴다.'
assert_reject '모델 상태: 워커를 띄울 때마다 확인하게 바꾼 사본 격추' state_violations '시작한 뒤' \
  sub_in "$C_SKILL" "$M_CHECK" '워커를 띄울 때마다 확인하지 않는다.' '워커를 띄울 때마다 확인한다.'
assert_reject '모델 상태: 일부 단계만 확인하게 바꾼 사본 격추' state_violations '네 단계' \
  sub_in "$C_SKILL" "$M_CHECK" '계획, 계획 검증, 구현, 구현 검증 네 단계를 모두' '계획과 구현 두 단계만'
assert_reject '모델 상태: 단계 예외를 덧붙인 사본 격추' state_violations '네 단계' \
  sub_in "$C_SKILL" "$M_CHECK" "$CHECK_STAGES" "$CHECK_STAGES 바쁘면 계획 검증은 뺀다."
assert_reject '모델 상태: 같은 모델을 단계마다 확인하게 바꾼 사본 격추' state_violations '같은 모델' \
  sub_in "$C_SKILL" "$M_CHECK" '한 번만 확인하고' '단계마다 확인하고'
assert_reject '모델 상태: 이유를 뺀 사본 격추' state_violations '상태를 정하는 문장' \
  sub_in "$C_SKILL" "$M_CHECK" ' 쓸 수 없음과 `확인 필요`에는 이유를 함께 적는다.' ''
for name in '쓸 수 있음' '쓸 수 없음' '`확인 필요`'; do
  assert_reject "모델 상태: 값을 뺀 사본 격추 (${name})" state_violations '상태 값 셋' \
    drop_with "$C_SKILL" "  - ${name}: "
done
assert_reject '모델 상태: 값을 더한 사본 격추' state_violations '상태 값 셋' \
  add_after "$C_SKILL" "$STATE_RULE" '  - 아마 쓸 수 있음: 지난 이슈에서 호출이 됐다.'
assert_reject '모델 상태: 추천에서 상태를 뺀 사본 격추' state_violations '추천의 상태' \
  drop_line "$C_SKILL" "$STATE_START"
assert_reject '모델 상태: 쓸 수 없는 모델만 보여 주게 바꾼 사본 격추' state_violations '추천의 상태' \
  sub_in "$C_SKILL" "$M_START" '단계별 모델마다 `쓸 수 있는지 확인`에서' '쓸 수 없는 모델만 `쓸 수 있는지 확인`에서'
assert_reject '모델 상태: 확인 필요인 모델을 bot이 정하게 바꾼 사본 격추' state_violations '추천의 상태' \
  sub_in "$C_SKILL" "$M_START" '그대로 쓸지는 소유자가 정한다.' '그대로 쓸지는 bot이 정한다.'
assert_reject '모델 상태: 멈춤에서 상태를 뺀 사본 격추' state_violations '멈춤의 상태' \
  drop_line "$C_SKILL" "$STATE_STOP"
assert_reject '모델 상태: 확인을 마치기 전에 보여 주게 바꾼 사본 격추' state_violations '멈춤의 상태' \
  sub_in "$C_SKILL" "$S_FIXED" '확인`을 마친 뒤 단계별 모델을' '확인`을 기다리지 않고 단계별 모델을'

# --- 확인 필요 (issue #187) ---

CALL_REAL='정해진 모델을 이 컴퓨터에서 실제로 짧게 호출해 쓸 수 있는지 확인한다. 도구가 설치되어 있는지나 모델 목록에 있는지만 보고 정하지 않는다.'
CALL_HOW='- **호출하는 방법**: 모델 칸의 Orca 에이전트 ID가 가리키는 도구를 대화 없이 한 번 실행해, 그 모델 ID로 짧은 답을 받는다.'
CALL_RULES='  - 워커: 확인하려고 워커를 띄우지 않는다.
  - 명령: 도구마다 다르므로 그 도구의 도움말에서 찾는다.
  - 안전: 빈 임시 디렉토리에서 실행하고, 권한 확인을 건너뛰는 옵션을 쓰지 않으며, 보내는 글에 저장소의 내용을 넣지 않는다.'
CALL_LIMIT='- **시간 제한**: 모델마다 2분이다. 넘기면 호출을 멈추고 `확인 필요`로 표시한다. 여러 모델은 함께 실행한다.'
STATE_OK='  - 쓸 수 있음: 호출이 정상 종료하고 답이 있다. 요청한 모델과 다른 모델이 답했다고 도구가 알린 때는 뺀다.'
STATE_NO='  - 쓸 수 없음: 원인이 분명하다. 도구가 없거나, 로그인되어 있지 않거나, 모델 이름이 틀렸거나, 사용 한도를 넘었다고 도구가 알리거나, 요청한 모델과 다른 모델이 답했다고 도구가 알린 때다.'
STATE_UNKNOWN='  - `확인 필요`: 원인을 가릴 수 없다. 시간 제한을 넘겼거나, 네트워크 오류가 났거나, bot의 권한으로 도구를 실행하지 못한 때도 여기에 든다. 확인하지 못한 모델은 쓸 수 있음으로 표시하지 않는다.'

unknown_violations() {
  local s states
  s="$(sec "$1/SKILL.md" "$M_CHECK")"
  has_line "$s" "$CALL_REAL" || echo '실제 호출'
  has_line "$s" "$CALL_HOW" || echo '호출하는 방법'
  [ "$(under "$s" '- **호출하는 방법**:')" = "$CALL_RULES" ] || echo '호출의 조건'
  has_line "$s" "$CALL_LIMIT" || echo '시간 제한'
  states="$(under "$s" '- **상태**:')"
  has_line "$states" "$STATE_OK" || echo '쓸 수 있음의 기준'
  has_line "$states" "$STATE_NO" || echo '쓸 수 없음의 기준'
  has_line "$states" "$STATE_UNKNOWN" || echo '확인 필요의 기준'
}

assert_clean '확인 필요: 실제 호출과 원인을 가릴 수 없는 때' unknown_violations
assert_reject '확인 필요: 설치 여부만 보게 바꾼 사본 격추' unknown_violations '실제 호출' \
  sub_in "$C_SKILL" "$M_CHECK" '실제로 짧게 호출해 쓸 수 있는지 확인한다.' '쓸 수 있는지 도구의 설치 여부로 확인한다.'
assert_reject '확인 필요: 모델 목록만 보고 정하게 바꾼 사본 격추' unknown_violations '실제 호출' \
  sub_in "$C_SKILL" "$M_CHECK" '있는지만 보고 정하지 않는다.' '있는지만 보고 정해도 된다.'
assert_reject '확인 필요: 다른 모델로 호출하게 바꾼 사본 격추' unknown_violations '호출하는 방법' \
  sub_in "$C_SKILL" "$M_CHECK" '그 모델 ID로 짧은 답을' '도구의 기본 모델로 짧은 답을'
assert_reject '확인 필요: 워커를 띄워 확인하게 바꾼 사본 격추' unknown_violations '호출의 조건' \
  sub_in "$C_SKILL" "$M_CHECK" '확인하려고 워커를 띄우지 않는다.' '워커를 띄워 확인한다.'
assert_reject '확인 필요: 저장소에서 실행하게 바꾼 사본 격추' unknown_violations '호출의 조건' \
  sub_in "$C_SKILL" "$M_CHECK" '빈 임시 디렉토리에서' '저장소에서'
assert_reject '확인 필요: 권한 확인을 건너뛰게 바꾼 사본 격추' unknown_violations '호출의 조건' \
  sub_in "$C_SKILL" "$M_CHECK" '건너뛰는 옵션을 쓰지 않으며' '건너뛰는 옵션을 쓰며'
assert_reject '확인 필요: 저장소의 내용을 보내게 바꾼 사본 격추' unknown_violations '호출의 조건' \
  sub_in "$C_SKILL" "$M_CHECK" '저장소의 내용을 넣지 않는다.' '저장소의 내용을 넣어도 된다.'
assert_reject '확인 필요: 시간 제한을 뺀 사본 격추' unknown_violations '시간 제한' \
  drop_line "$C_SKILL" "$CALL_LIMIT"
assert_reject '확인 필요: 시간 초과를 쓸 수 있음으로 바꾼 사본 격추' unknown_violations '시간 제한' \
  sub_in "$C_SKILL" "$M_CHECK" '멈추고 `확인 필요`로 표시한다.' '멈추고 쓸 수 있음으로 표시한다.'
assert_reject '확인 필요: 다른 모델의 답을 쓸 수 있음으로 바꾼 사본 격추' unknown_violations '쓸 수 있음의 기준' \
  sub_in "$C_SKILL" "$M_CHECK" '도구가 알린 때는 뺀다.' '도구가 알린 때도 든다.'
for cause in '도구가 없거나, ' '로그인되어 있지 않거나, ' '모델 이름이 틀렸거나, ' '사용 한도를 넘었다고 도구가 알리거나, '; do
  assert_reject "확인 필요: 쓸 수 없는 원인을 뺀 사본 격추 (${cause%, })" unknown_violations '쓸 수 없음의 기준' \
    sub_in "$C_SKILL" "$M_CHECK" "$cause" ''
done
for cause in '시간 제한을 넘겼거나, ' '네트워크 오류가 났거나, ' 'bot의 권한으로 '; do
  assert_reject "확인 필요: 가릴 수 없는 때를 뺀 사본 격추 (${cause%, })" unknown_violations '확인 필요의 기준' \
    sub_in "$C_SKILL" "$M_CHECK" "$cause" ''
done
assert_reject '확인 필요: 확인하지 못한 모델을 쓸 수 있음으로 표시하게 바꾼 사본 격추' unknown_violations '확인 필요의 기준' \
  sub_in "$C_SKILL" "$M_CHECK" '쓸 수 있음으로 표시하지 않는다.' '쓸 수 있음으로 표시한다.'

# --- 쓸 수 없는 모델의 추천 (issue #187) ---

M_SWAP='### 쓸 수 없는 모델의 추천'
SWAP_LEAD='`쓸 수 있는지 확인`에서 쓸 수 없음으로 정한 모델이 있으면 그 단계마다 아래대로 다른 모델을 이유와 함께 추천하고 소유자의 선택을 받는다. bot이 스스로 모델을 바꾸지 않는다.'
SWAP_POINT='  - 쓸 수 없는 모델: 그 단계에는 `쓸 수 없는 모델의 추천`대로 다른 모델을 추천한다.'
SWAP_WHO='- **추천 대상**: 쓸 수 있음으로 확인한 모델만 추천한다. 아직 확인하지 않은 후보와 소유자가 새로 말한 모델은 같은 방법으로 확인한 뒤 추천한다.'
SWAP_WHO_SUB='  - `확인 필요`인 단계: 다른 모델을 추천하지 않는다. 벤더를 견줄 때는 그 모델을 쓰는 것으로 본다.
  - 대안: `시작할 때의 추천`에서 중요한 이슈에 추천하는 대안도 쓸 수 있음으로 확인하고 아래 `벤더`를 지키는 모델만 추천한다.
  - 실패했을 때 올릴 모델: `끝내지 못한 워커`의 `세 번째`가 정한 대로 추천하고 이 절의 순서로 찾지 않는다.'
SWAP_ORDER='- **찾는 순서**: 아래 순서로 보아 `벤더`를 지키는 쓸 수 있는 모델 가운데 먼저 나온 것을 추천한다.'
SWAP_ORDER_SUB='  1. 공통 모델 파일에 적힌 그 단계의 기본 모델. 쓸 수 없는 모델이 `SOUL.md`의 예외나 소유자가 이번 이슈에서 고른 값일 때 본다.
  2. 공통 모델 파일에 적힌 그 단계의 대안 모델
  3. 공통 모델 파일의 다른 단계에 적힌 모델. 표를 위에서부터 보고, 한 행에서는 기본 모델을 대안 모델보다 먼저 본다. 다른 단계의 `SOUL.md` 예외에만 적힌 모델은 후보에 넣지 않는다.
  4. 소유자에게 묻기. 아래 `추천할 모델이 없을 때`를 따른다.'
SWAP_EFFORT='- **effort**: 추천하는 모델이 적힌 칸의 effort를 함께 추천한다. 소유자가 새로 말한 모델이면 effort도 묻는다.'
SWAP_KEEP='- **바꾼 모델**: `고르는 순서`의 `이번 이슈에만 바꾼 값`을 따른다.'

# numbered <본문> <항목 행의 앞부분> — 그 항목 아래 번호가 붙은 행을 출력한다.
numbered() {
  printf '%s\n' "$1" | P="$2" awk 'index($0, ENVIRON["P"]) == 1 { f = 1; next } f && !/^  [0-9]+\. / { exit } f'
}

swap_violations() {
  local f="$1/SKILL.md" s
  s="$(sec "$f" "$M_SWAP")"
  has_line "$s" "$SWAP_LEAD" || echo '단계마다 이유와 함께'
  has_line "$(under "$(sec "$f" "$M_START")" '- **모델**:')" "$SWAP_POINT" || echo '시작할 때의 추천에서 가리킴'
  has_line "$s" "$SWAP_WHO" || echo '추천 대상'
  [ "$(under "$s" '- **추천 대상**:')" = "$SWAP_WHO_SUB" ] || echo '추천 대상의 조건'
  has_line "$s" "$SWAP_ORDER" || echo '찾는 순서의 문장'
  [ "$(numbered "$s" '- **찾는 순서**:')" = "$SWAP_ORDER_SUB" ] || echo '찾는 순서'
  has_line "$s" "$SWAP_EFFORT" || echo 'effort'
  has_line "$s" "$SWAP_KEEP" || echo '바꾼 모델'
}

assert_clean '쓸 수 없는 모델의 추천: 추천 대상과 찾는 순서' swap_violations
assert_reject '쓸 수 없는 모델의 추천: 이유를 뺀 사본 격추' swap_violations '단계마다 이유와 함께' \
  sub_in "$C_SKILL" "$M_SWAP" '다른 모델을 이유와 함께 추천하고' '다른 모델을 추천하고'
assert_reject '쓸 수 없는 모델의 추천: bot이 스스로 바꾸게 한 사본 격추' swap_violations '단계마다 이유와 함께' \
  sub_in "$C_SKILL" "$M_SWAP" '추천하고 소유자의 선택을 받는다. bot이 스스로 모델을 바꾸지 않는다.' '골라 바꾼다.'
assert_reject '쓸 수 없는 모델의 추천: 시작할 때의 추천에서 가리키지 않는 사본 격추' swap_violations '시작할 때의 추천에서 가리킴' \
  drop_line "$C_SKILL" "$SWAP_POINT"
assert_reject '쓸 수 없는 모델의 추천: 확인 필요인 모델도 추천하게 바꾼 사본 격추' swap_violations '추천 대상' \
  sub_in "$C_SKILL" "$M_SWAP" '쓸 수 있음으로 확인한 모델만 추천한다. 아직' '쓸 수 있음과 `확인 필요`인 모델을 추천한다. 아직'
assert_reject '쓸 수 없는 모델의 추천: 확인하지 않고 추천하게 바꾼 사본 격추' swap_violations '추천 대상' \
  sub_in "$C_SKILL" "$M_SWAP" '같은 방법으로 확인한 뒤 추천한다.' '확인하지 않고 추천한다.'
assert_reject '쓸 수 없는 모델의 추천: 확인 필요인 단계에도 추천하게 바꾼 사본 격추' swap_violations '추천 대상의 조건' \
  sub_in "$C_SKILL" "$M_SWAP" '단계: 다른 모델을 추천하지 않는다.' '단계: 다른 모델을 추천한다.'
assert_reject '쓸 수 없는 모델의 추천: 확인 필요인 모델과 견주지 않게 바꾼 사본 격추' swap_violations '추천 대상의 조건' \
  sub_in "$C_SKILL" "$M_SWAP" '그 모델을 쓰는 것으로 본다.' '그 모델을 뺀다.'
assert_reject '쓸 수 없는 모델의 추천: 대안의 조건을 뺀 사본 격추' swap_violations '추천 대상의 조건' \
  drop_with "$C_SKILL" '  - 대안: `시작할 때의 추천`에서'
assert_reject '쓸 수 없는 모델의 추천: 올릴 모델의 구분을 뺀 사본 격추' swap_violations '추천 대상의 조건' \
  drop_with "$C_SKILL" '  - 실패했을 때 올릴 모델: '
for step in 1 2 3 4; do
  assert_reject "쓸 수 없는 모델의 추천: 찾는 순서의 ${step}을 뺀 사본 격추" swap_violations '찾는 순서' \
    drop_line "$C_SKILL" "$(printf '%s\n' "$SWAP_ORDER_SUB" | sed -n "${step}p")"
done
assert_reject '쓸 수 없는 모델의 추천: 다른 단계를 대안보다 먼저 보게 바꾼 사본 격추' swap_violations '찾는 순서' \
  swap_str "$C_SKILL" '그 단계의 대안 모델' '다른 단계에 적힌 모델'
assert_reject '쓸 수 없는 모델의 추천: 기본 모델을 나중에 보게 바꾼 사본 격추' swap_violations '찾는 순서' \
  sub_in "$C_SKILL" "$M_SWAP" '기본 모델을 대안 모델보다 먼저' '대안 모델을 기본 모델보다 먼저'
assert_reject '쓸 수 없는 모델의 추천: 다른 단계의 예외를 후보에 넣은 사본 격추' swap_violations '찾는 순서' \
  sub_in "$C_SKILL" "$M_SWAP" '예외에만 적힌 모델은 후보에 넣지 않는다.' '예외에만 적힌 모델도 후보에 넣는다.'
assert_reject '쓸 수 없는 모델의 추천: 아무 후보나 고르게 바꾼 사본 격추' swap_violations '찾는 순서의 문장' \
  sub_in "$C_SKILL" "$M_SWAP" '가운데 먼저 나온 것을' '가운데 하나를'
assert_reject '쓸 수 없는 모델의 추천: effort를 뺀 사본 격추' swap_violations 'effort' \
  drop_line "$C_SKILL" "$SWAP_EFFORT"
assert_reject '쓸 수 없는 모델의 추천: 바꾼 모델을 저장하게 바꾼 사본 격추' swap_violations '바꾼 모델' \
  sub_in "$C_SKILL" "$M_SWAP" '`고르는 순서`의 `이번 이슈에만 바꾼 값`을 따른다.' '공통 모델 파일에 저장한다.'

# --- 추천의 벤더 (issue #187) ---

PAIR_RULE='- **벤더**: 작성하는 단계와 그 단계를 감사하는 단계의 벤더가 서로 다르게 추천한다. 작성 모델을 바꿀 때와 감사 모델을 바꿀 때 모두 지킨다.'
PAIR_LIST='  - 계획 감사: 계획 모델과 계획 검증 모델을 견준다.
  - 구현 감사: 구현 모델과 구현 검증 모델을 견준다.'
PAIR_TURN='- **고르는 차례**: 계획과 구현을 먼저, 계획 검증과 구현 검증을 나중에 고른다. 감사 모델은 먼저 고른 작성 모델과 견준다.'
PAIR_TURN_SUB='  - 쓸 수 없는 감사 모델: 작성 모델을 고를 때 견주지 않는다. 그 모델도 바뀌기 때문이다.'
PAIR_LAST='- **순서 11의 모델**: 순서 11(완료 보고서의 중요 변경)은 감사가 아니므로 진행 방식과 관계없이 `벤더`를 적용하지 않는다. 벤더가 겹쳐도 쓸 수 있는 모델을 추천한다.'
PAIR_LAST_SUB='  - 자율 개발(L1)을 고르면: 구현 검증 모델을 순서 11에만 쓰므로 벤더를 견주지 않고 추천한다.
  - 구현 감사가 남아 있으면: 구현 검증 모델을 구현 감사에도 쓰므로 `벤더`대로 견준다.'

pair_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_SWAP")"
  has_line "$s" "$PAIR_RULE" || echo '벤더'
  [ "$(under "$s" '- **벤더**:')" = "$PAIR_LIST" ] || echo '견줄 두 짝'
  has_line "$s" "$PAIR_TURN" || echo '고르는 차례'
  [ "$(under "$s" '- **고르는 차례**:')" = "$PAIR_TURN_SUB" ] || echo '쓸 수 없는 감사 모델'
  has_line "$s" "$PAIR_LAST" || echo '순서 11의 모델'
  [ "$(under "$s" '- **순서 11의 모델**:')" = "$PAIR_LAST_SUB" ] || echo '순서 11과 구현 감사'
}

assert_clean '추천의 벤더: 견줄 두 짝과 고르는 차례' pair_violations
assert_reject '추천의 벤더: 같은 벤더를 허용한 사본 격추' pair_violations '벤더' \
  sub_in "$C_SKILL" "$M_SWAP" '벤더가 서로 다르게 추천한다.' '벤더가 같아도 추천한다.'
assert_reject '추천의 벤더: 예외를 덧붙인 사본 격추' pair_violations '벤더' \
  sub_in "$C_SKILL" "$M_SWAP" "$PAIR_RULE" "$PAIR_RULE 급하면 지키지 않는다."
assert_reject '추천의 벤더: 감사 모델을 바꿀 때만 지키게 한 사본 격추' pair_violations '벤더' \
  sub_in "$C_SKILL" "$M_SWAP" '작성 모델을 바꿀 때와 감사 모델을 바꿀 때 모두' '감사 모델을 바꿀 때만'
assert_reject '추천의 벤더: 계획 감사의 짝을 뺀 사본 격추' pair_violations '견줄 두 짝' \
  drop_line "$C_SKILL" '  - 계획 감사: 계획 모델과 계획 검증 모델을 견준다.'
assert_reject '추천의 벤더: 구현 감사의 짝을 뺀 사본 격추' pair_violations '견줄 두 짝' \
  drop_line "$C_SKILL" '  - 구현 감사: 구현 모델과 구현 검증 모델을 견준다.'
assert_reject '추천의 벤더: 짝을 엇갈리게 바꾼 사본 격추' pair_violations '견줄 두 짝' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 모델과 구현 검증 모델을' '계획 모델과 구현 검증 모델을'
assert_reject '추천의 벤더: 감사 모델을 먼저 고르게 바꾼 사본 격추' pair_violations '고르는 차례' \
  sub_in "$C_SKILL" "$M_SWAP" '계획과 구현을 먼저, 계획 검증과 구현 검증을 나중에' '계획 검증과 구현 검증을 먼저, 계획과 구현을 나중에'
assert_reject '추천의 벤더: 쓸 수 없는 감사 모델과도 견주게 바꾼 사본 격추' pair_violations '쓸 수 없는 감사 모델' \
  sub_in "$C_SKILL" "$M_SWAP" '작성 모델을 고를 때 견주지 않는다.' '작성 모델을 고를 때도 견준다.'
assert_reject '추천의 벤더: 순서 11에도 벤더를 적용한 사본 격추' pair_violations '순서 11의 모델' \
  sub_in "$C_SKILL" "$M_SWAP" '`벤더`를 적용하지 않는다.' '`벤더`를 적용한다.'
assert_reject '추천의 벤더: 자율 개발의 구현 검증 모델을 뺀 사본 격추' pair_violations '순서 11과 구현 감사' \
  drop_with "$C_SKILL" '  - 자율 개발(L1)을 고르면: '
assert_reject '추천의 벤더: 구현 감사가 남아도 견주지 않게 바꾼 사본 격추' pair_violations '순서 11과 구현 감사' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 감사에도 쓰므로 `벤더`대로 견준다.' '구현 감사에도 쓰지만 견주지 않는다.'

# --- 감사할 수 없을 때 (issue #187) ---

STUCK_TELL='- **추천할 모델이 없을 때**: 감사 단계에 추천할 모델이 없으면 그 감사를 실행할 수 없다고 알리고, 아래 셋을 같은 멈춤에서 한 번에 보여 주고 묻는다.'
STUCK_WAYS='  - 다른 벤더의 모델: 작성 모델과 벤더가 다른 모델을 소유자가 알려 주면 확인한 뒤 추천한다.
  - 감사할 환경: 작성 모델과 벤더가 다른 도구를 설치하고 로그인하는 방법을 안내한다. 소유자가 마치면 다시 확인한다.
  - 그 감사가 없는 진행 방식: 계획 감사를 할 수 없으면 구현 감사(L2)나 자율 개발(L1)을, 구현 감사를 할 수 없으면 자율 개발(L1)을 안내한다. 그 감사가 든 방식은 issue-work `진행 방식`의 `실행할 수 없는 조합`대로 선택지에서 뺀다.'
STUCK_WRITE='- **작성 단계에 추천할 모델이 없을 때**: 계획이나 구현에 쓸 수 있는 모델이 모두 그 단계의 감사 모델과 벤더가 겹치면 위와 같이 알리고 묻는다.'
STUCK_WRITE_SUB='  - 그 감사가 없는 방식을 고르면: 그 감사 모델과 견주지 않고 `찾는 순서`대로 추천한다.
  - 쓸 수 있는 모델이 하나도 없으면: 진행할 수 없다고 알리고 위 셋 가운데 앞의 둘만 안내한다.'

stuck_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_SWAP")"
  has_line "$s" "$STUCK_TELL" || echo '실행할 수 없다는 알림'
  [ "$(under "$s" '- **추천할 모델이 없을 때**:')" = "$STUCK_WAYS" ] || echo '대안 셋'
  has_line "$s" "$STUCK_WRITE" || echo '작성 단계'
  [ "$(under "$s" '- **작성 단계에 추천할 모델이 없을 때**:')" = "$STUCK_WRITE_SUB" ] || echo '작성 단계의 대안'
  has "$(sec "$ISSUE_WORK" '## 진행 방식')" '- **실행할 수 없는 조합**:' || echo '원본의 이름'
}

assert_clean '감사할 수 없을 때: 알림과 대안 셋' stuck_violations
assert_reject '감사할 수 없을 때: 알리지 않게 바꾼 사본 격추' stuck_violations '실행할 수 없다는 알림' \
  sub_in "$C_SKILL" "$M_SWAP" '그 감사를 실행할 수 없다고 알리고, 아래' '아래'
assert_reject '감사할 수 없을 때: 알리지 않고 감사를 생략하게 바꾼 사본 격추' stuck_violations '실행할 수 없다는 알림' \
  sub_in "$C_SKILL" "$M_SWAP" '그 감사를 실행할 수 없다고 알리고, 아래 셋을 같은 멈춤에서 한 번에 보여 주고 묻는다.' '그 감사를 생략한다.'
assert_reject '감사할 수 없을 때: 하나씩 따로 묻게 바꾼 사본 격추' stuck_violations '실행할 수 없다는 알림' \
  sub_in "$C_SKILL" "$M_SWAP" '같은 멈춤에서 한 번에 보여 주고' '하나씩 보여 주고'
for way in '다른 벤더의 모델' '감사할 환경' '그 감사가 없는 진행 방식'; do
  assert_reject "감사할 수 없을 때: 대안을 뺀 사본 격추 (${way})" stuck_violations '대안 셋' \
    drop_with "$C_SKILL" "  - ${way}: "
done
assert_reject '감사할 수 없을 때: 환경을 마련하는 방법을 뺀 사본 격추' stuck_violations '대안 셋' \
  sub_in "$C_SKILL" "$M_SWAP" '설치하고 로그인하는 방법을 안내한다.' '쓰라고 한다.'
assert_reject '감사할 수 없을 때: 계획 감사가 없는 방식을 뺀 사본 격추' stuck_violations '대안 셋' \
  sub_in "$C_SKILL" "$M_SWAP" '계획 감사를 할 수 없으면 구현 감사(L2)나 자율 개발(L1)을, ' ''
assert_reject '감사할 수 없을 때: 구현 감사가 없는 방식을 뺀 사본 격추' stuck_violations '대안 셋' \
  sub_in "$C_SKILL" "$M_SWAP" ', 구현 감사를 할 수 없으면 자율 개발(L1)을 안내한다.' ' 안내한다.'
assert_reject '감사할 수 없을 때: 구현 감사가 든 방식을 안내한 사본 격추' stuck_violations '대안 셋' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 감사를 할 수 없으면 자율 개발(L1)을' '구현 감사를 할 수 없으면 구현 감사(L2)를'
assert_reject '감사할 수 없을 때: 실행할 수 없는 방식을 남긴 사본 격추' stuck_violations '대안 셋' \
  sub_in "$C_SKILL" "$M_SWAP" '선택지에서 뺀다.' '선택지에 둔다.'
assert_reject '감사할 수 없을 때: 작성 단계를 뺀 사본 격추' stuck_violations '작성 단계' \
  drop_line "$C_SKILL" "$STUCK_WRITE"
assert_reject '감사할 수 없을 때: 감사가 없는 방식에서도 견주게 바꾼 사본 격추' stuck_violations '작성 단계의 대안' \
  sub_in "$C_SKILL" "$M_SWAP" '그 감사 모델과 견주지 않고' '그 감사 모델과 견주어'
assert_reject '감사할 수 없을 때: 쓸 수 있는 모델이 없는데 진행하게 바꾼 사본 격추' stuck_violations '작성 단계의 대안' \
  sub_in "$C_SKILL" "$M_SWAP" '진행할 수 없다고 알리고 위 셋 가운데 앞의 둘만 안내한다.' '그대로 진행한다.'
assert_reject '감사할 수 없을 때: issue-work가 이름을 바꾸면 어긋남을 찾음' stuck_violations '원본의 이름' \
  rename_origin '## 진행 방식' '- **실행할 수 없는 조합**:' '- **뺄 조합**:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

# --- 시작한 뒤의 모델 (issue #187) ---

LATE_FIRST='- **모델 확인이 먼저**: 워커가 시작하지 못했거나 완료 보고 없이 끝났으면, 끝난 것을 확인한 뒤 새 워커를 띄우기 전에 `쓸 수 있는지 확인`대로 그 워커의 모델을 확인한다.'
LATE_SUB='  - 쓸 수 있음과 `확인 필요`: 끝내지 못한 워커로 세고 아래 규칙을 따른다. 시작하지 못한 워커도 센다.
  - 쓸 수 없음: 끝내지 못한 워커로 세지 않는다. 그 모델로 다시 띄우지 않고 멈춰, `쓸 수 없는 모델의 추천`대로 다른 모델을 이유와 함께 추천하고 소유자에게 묻는다. 답을 받기 전에는 새 워커를 띄우지 않는다.
  - 함께 묻는 단계: 쓸 수 없는 모델이 정해진 남은 단계도 한 번에 추천하고 묻는다.
  - 견줄 벤더: 감사 모델을 추천할 때는 `감사 워커`의 `견줄 워커` 모두와도 벤더가 달라야 한다. 이미 문서나 코드를 쓴 워커가 있기 때문이다. 순서 11만 남았으면 `순서 11의 모델`대로 견주지 않는다.
  - 답을 받은 뒤: 고른 모델의 새 워커를 띄운다. 남은 미커밋 변경과 시작하는 명령은 아래 `다시 띄우기`와 `다시 띄울 때의 명령`을 따른다.
  - 감사가 없는 방식을 고르면: 정한 것을 다음 워커의 지시문에 적어 문서에 옮기게 한다.'
LATE_STOP='- **쓸 수 없는 모델**: 시작하지 못했거나 완료 보고 없이 끝난 워커의 모델이 쓸 수 없음으로 확인됐을 때다. `## 워커 운영`의 `끝내지 못한 워커`에 있는 `모델 확인이 먼저`를 따른다.'

late_violations() {
  local f="$1/SKILL.md" s
  s="$(sec "$f" "$R_FAIL")"
  has_line "$s" "$LATE_FIRST" || echo '확인하는 두 경우'
  [ "$(under "$s" '- **모델 확인이 먼저**:')" = "$LATE_SUB" ] || echo '결과마다의 처리'
  [ "$(printf '%s\n' "$s" | grep '^- \*\*' | grep -F -A 1 -- '- **모델 확인이 먼저**:' | sed -n 2p)" = "$FAIL_AGAIN" ] || echo '다시 띄우기보다 먼저'
  has_line "$(sec "$f" "$S_ETC")" "$LATE_STOP" || echo '그 밖의 멈춤'
}

assert_clean '시작한 뒤의 모델: 확인하는 두 경우와 결과마다의 처리' late_violations
assert_reject '시작한 뒤의 모델: 시작하지 못한 때를 뺀 사본 격추' late_violations '확인하는 두 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '워커가 시작하지 못했거나 완료 보고 없이 끝났으면' '워커가 완료 보고 없이 끝났으면'
assert_reject '시작한 뒤의 모델: 완료 보고 없이 끝난 때를 뺀 사본 격추' late_violations '확인하는 두 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '워커가 시작하지 못했거나 완료 보고 없이 끝났으면' '워커가 시작하지 못했으면'
assert_reject '시작한 뒤의 모델: 끝난 것을 확인하지 않게 바꾼 사본 격추' late_violations '확인하는 두 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '끝난 것을 확인한 뒤 새 워커를' '새 워커를'
assert_reject '시작한 뒤의 모델: 다시 띄운 뒤에 확인하게 바꾼 사본 격추' late_violations '확인하는 두 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '새 워커를 띄우기 전에 `쓸 수' '새 워커를 띄운 뒤에 `쓸 수'
assert_reject '시작한 뒤의 모델: 다시 띄우기 뒤로 옮긴 사본 격추' late_violations '다시 띄우기보다 먼저' \
  move_after "$C_SKILL" '- **모델 확인이 먼저**: ' "$FAIL_AGAIN"
for item in '쓸 수 있음과 `확인 필요`' '쓸 수 없음' '함께 묻는 단계' '견줄 벤더' '답을 받은 뒤' '감사가 없는 방식을 고르면'; do
  assert_reject "시작한 뒤의 모델: 처리를 뺀 사본 격추 (${item})" late_violations '결과마다의 처리' \
    drop_line "$C_SKILL" "$(printf '%s\n' "$LATE_SUB" | grep -F -- "  - ${item}: ")"
done
assert_reject '시작한 뒤의 모델: 확인 필요인 모델도 멈추게 바꾼 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '  - 쓸 수 있음과 `확인 필요`: ' '  - 쓸 수 있음: '
assert_reject '시작한 뒤의 모델: 시작하지 못한 워커를 세지 않게 바꾼 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '시작하지 못한 워커도 센다.' '시작하지 못한 워커는 세지 않는다.'
assert_reject '시작한 뒤의 모델: 쓸 수 없던 워커를 세게 바꾼 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '끝내지 못한 워커로 세지 않는다.' '끝내지 못한 워커로 센다.'
assert_reject '시작한 뒤의 모델: 같은 모델로 다시 띄우게 바꾼 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '그 모델로 다시 띄우지 않고 멈춰, ' '그 모델로 한 번 더 띄우고, '
assert_reject '시작한 뒤의 모델: 스스로 모델을 바꾸게 한 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '이유와 함께 추천하고 소유자에게 묻는다.' '골라 새 워커를 띄운다.'
assert_reject '시작한 뒤의 모델: 이유를 뺀 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '다른 모델을 이유와 함께 추천하고' '다른 모델을 추천하고'
assert_reject '시작한 뒤의 모델: 답을 받기 전에 띄우게 바꾼 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '답을 받기 전에는 새 워커를 띄우지 않는다.' '답을 기다리는 동안 새 워커를 띄운다.'
assert_reject '시작한 뒤의 모델: 이미 쓴 워커와 견주지 않게 바꾼 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '`견줄 워커` 모두와도 벤더가 달라야 한다.' '`견줄 워커`와 벤더가 같아도 된다.'
assert_reject '시작한 뒤의 모델: 순서 11에도 벤더를 견주게 바꾼 사본 격추' late_violations '결과마다의 처리' \
  sub_in "$C_SKILL" "$R_FAIL" '`순서 11의 모델`대로 견주지 않는다.' '똑같이 견준다.'
assert_reject '시작한 뒤의 모델: 그 밖의 멈춤에서 뺀 사본 격추' late_violations '그 밖의 멈춤' \
  drop_line "$C_SKILL" "$LATE_STOP"

# --- 벤더가 겹칠 때 (issue #187) ---

CLASH_POINT='  - 벤더가 겹치는 단계: 쓸 수 없는 모델이 없어도 계획과 계획 검증, 구현과 구현 검증의 벤더를 견준다. 겹치면 `쓸 수 없는 모델의 추천`의 `정해진 모델의 벤더가 겹칠 때`를 따른다.'
CLASH_RULE='- **정해진 모델의 벤더가 겹칠 때**: 이슈를 시작할 때 상태를 확인한 뒤, 쓸 수 없는 모델이 하나도 없어도 `벤더`의 두 짝을 모두 견준다. 겹치면 두 모델의 상태와 관계없이 그 감사 단계에 다른 모델을 이유와 함께 추천한다.'
CLASH_SUB='  - 견주는 모델: 쓸 수 없는 모델이 정해진 단계는 추천한 모델로 견준다.
  - 바꾸는 쪽: 감사 모델만 바꾸도록 추천하고 작성 모델은 그대로 둔다.
  - 찾는 방법: `찾는 순서`를 따른다. 1에서는 겹친 감사 모델을 쓸 수 없는 모델과 같게 본다.
  - `확인 필요`인 감사 모델: 겹치면 다른 모델을 추천한다. `추천 대상`의 `확인 필요`인 단계에 추천하지 않는다는 규칙의 예외다.
  - 추천할 모델이 없으면: 감사마다 아래 `추천할 모델이 없을 때`를 따라 실행할 수 없다고 알리고 대안 셋을 같은 멈춤에서 안내한다. 두 감사 모두 추천할 모델이 없으면 둘 다 실행할 수 없다고 알리고, 진행 방식은 자율 개발(L1)을 안내한다.
  - 그 감사가 없는 방식을 고르면: 겹친 모델을 바꾸지 않는다.
  - 소유자가 멈춤에서 모델을 바꾸면: 바꾼 단계가 든 짝을 다시 견준다.'

clash_violations() {
  local f="$1/SKILL.md" s
  s="$(sec "$f" "$M_SWAP")"
  has_line "$(under "$(sec "$f" "$M_START")" '- **모델**:')" "$CLASH_POINT" || echo '시작할 때의 추천에서 견줌'
  has_line "$s" "$CLASH_RULE" || echo '견주는 때와 추천'
  [ "$(under "$s" '- **정해진 모델의 벤더가 겹칠 때**:')" = "$CLASH_SUB" ] || echo '겹칠 때의 처리'
}

assert_clean '벤더가 겹칠 때: 견주는 때와 겹칠 때의 처리' clash_violations
assert_reject '벤더가 겹칠 때: 시작할 때의 추천에서 견주지 않는 사본 격추' clash_violations '시작할 때의 추천에서 견줌' \
  drop_line "$C_SKILL" "$CLASH_POINT"
assert_reject '벤더가 겹칠 때: 쓸 수 없는 모델이 있을 때만 견주기 시작하게 바꾼 사본 격추' clash_violations '시작할 때의 추천에서 견줌' \
  sub_in "$C_SKILL" "$M_START" '쓸 수 없는 모델이 없어도 계획과' '쓸 수 없는 모델이 있을 때만 계획과'
assert_reject '벤더가 겹칠 때: 계획의 짝을 뺀 사본 격추' clash_violations '시작할 때의 추천에서 견줌' \
  sub_in "$C_SKILL" "$M_START" '계획과 계획 검증, 구현과 구현 검증의' '구현과 구현 검증의'
assert_reject '벤더가 겹칠 때: 구현의 짝을 뺀 사본 격추' clash_violations '시작할 때의 추천에서 견줌' \
  sub_in "$C_SKILL" "$M_START" '계획과 계획 검증, 구현과 구현 검증의' '계획과 계획 검증의'
assert_reject '벤더가 겹칠 때: 쓸 수 없는 모델이 있을 때만 견주게 바꾼 사본 격추' clash_violations '견주는 때와 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '쓸 수 없는 모델이 하나도 없어도' '쓸 수 없는 모델이 있을 때만'
assert_reject '벤더가 겹칠 때: 한 짝만 견주게 바꾼 사본 격추' clash_violations '견주는 때와 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '두 짝을 모두 견준다.' '두 짝 가운데 하나만 견준다.'
assert_reject '벤더가 겹칠 때: 상태에 따라 추천하게 바꾼 사본 격추' clash_violations '견주는 때와 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '두 모델의 상태와 관계없이' '두 모델이 모두 쓸 수 있음이면'
assert_reject '벤더가 겹칠 때: 이유를 뺀 사본 격추' clash_violations '견주는 때와 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '그 감사 단계에 다른 모델을 이유와 함께 추천한다.' '그 감사 단계에 다른 모델을 추천한다.'
for item in '견주는 모델' '바꾸는 쪽' '찾는 방법' '`확인 필요`인 감사 모델' '추천할 모델이 없으면' '그 감사가 없는 방식을 고르면' '소유자가 멈춤에서 모델을 바꾸면'; do
  assert_reject "벤더가 겹칠 때: 처리를 뺀 사본 격추 (${item})" clash_violations '겹칠 때의 처리' \
    drop_line "$C_SKILL" "$(printf '%s\n' "$CLASH_SUB" | grep -F -- "  - ${item}: ")"
done
assert_reject '벤더가 겹칠 때: 쓸 수 없는 모델로 견주게 바꾼 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '정해진 단계는 추천한 모델로 견준다.' '정해진 단계도 그 모델로 견준다.'
assert_reject '벤더가 겹칠 때: 작성 모델을 바꾸게 한 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '감사 모델만 바꾸도록 추천하고 작성 모델은 그대로 둔다.' '작성 모델을 바꾸도록 추천한다.'
assert_reject '벤더가 겹칠 때: 확인 필요인 감사 모델을 그대로 두게 바꾼 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '인 감사 모델: 겹치면 다른 모델을 추천한다.' '인 감사 모델: 겹쳐도 다른 모델을 추천하지 않는다.'
assert_reject '벤더가 겹칠 때: 추천할 모델이 없어도 알리지 않게 바꾼 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '를 따라 실행할 수 없다고 알리고 대안 셋을 같은 멈춤에서 안내한다.' '를 따르지 않고 그대로 진행한다.'
assert_reject '벤더가 겹칠 때: 안내를 감사 워커를 띄울 때로 미룬 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '대안 셋을 같은 멈춤에서 안내한다.' '대안 셋을 감사 워커를 띄우기 전에 안내한다.'
assert_reject '벤더가 겹칠 때: 두 감사를 모두 할 수 없는데 구현 감사를 안내한 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '진행 방식은 자율 개발(L1)을 안내한다.' '진행 방식은 구현 감사(L2)를 안내한다.'
assert_reject '벤더가 겹칠 때: 감사가 없는 방식에서도 바꾸게 한 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '겹친 모델을 바꾸지 않는다.' '겹친 모델도 바꾼다.'
assert_reject '벤더가 겹칠 때: 바꾼 뒤 다시 견주지 않게 바꾼 사본 격추' clash_violations '겹칠 때의 처리' \
  sub_in "$C_SKILL" "$M_SWAP" '바꾼 단계가 든 짝을 다시 견준다.' '다시 견주지 않는다.'

# --- 확인 필요인 후보 (issue #187) ---

MAYBE_RULE='- **`확인 필요`인 후보만 남았을 때**: 감사 단계나 작성 단계에 `벤더`를 지키는 후보 가운데 쓸 수 있음은 없고 `확인 필요`가 있는 때다. 아래 `추천할 모델이 없을 때`와 `작성 단계에 추천할 모델이 없을 때`보다 이 항목을 먼저 본다.'
MAYBE_SUB='  - 추천: `확인 필요`인 후보를 추천하지 않는다.
  - 진행 방식: 그 감사가 든 방식을 선택지에 남기고 `확인 필요`로 표시한다.
  - 알리는 내용: 지금 확인된 모델로는 그 감사를 실행할 수 없다고 알리고 `확인 필요`인 후보를 이유와 함께 보여 준다. 아래 `추천할 모델이 없을 때`의 셋도 같은 멈춤에서 안내하되 그 방식을 빼지 않는다.
  - 그 방식을 고르면: 어느 후보를 쓸지 소유자가 함께 정한다.
  - 방식을 빼는 때: `벤더`를 지키는 후보가 없거나 모두 쓸 수 없음이면 이 항목을 쓰지 않고 아래 두 항목을 따른다.'
MAYBE_ORDER='`확인 필요`인 후보만 남았을 때
추천할 모델이 없을 때
작성 단계에 추천할 모델이 없을 때'

maybe_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$M_SWAP")"
  has_line "$s" "$MAYBE_RULE" || echo '해당하는 때와 먼저 봄'
  [ "$(under "$s" '- **`확인 필요`인 후보만 남았을 때**:')" = "$MAYBE_SUB" ] || echo '남기는 때와 빼는 때'
  [ "$(printf '%s\n' "$s" | sed -nE 's/^- \*\*([^*]*)\*\*:.*/\1/p' | tail -n 3)" = "$MAYBE_ORDER" ] || echo '항목의 순서'
}

assert_clean '확인 필요인 후보: 방식을 남기는 때와 빼는 때' maybe_violations
assert_reject '확인 필요인 후보: 해당하는 때를 뺀 사본 격추' maybe_violations '해당하는 때와 먼저 봄' \
  drop_line "$C_SKILL" "$MAYBE_RULE"
assert_reject '확인 필요인 후보: 작성 단계를 뺀 사본 격추' maybe_violations '해당하는 때와 먼저 봄' \
  sub_in "$C_SKILL" "$M_SWAP" '감사 단계나 작성 단계에 `벤더`를' '감사 단계에 `벤더`를'
assert_reject '확인 필요인 후보: 쓸 수 있는 후보가 있어도 쓰게 바꾼 사본 격추' maybe_violations '해당하는 때와 먼저 봄' \
  sub_in "$C_SKILL" "$M_SWAP" '후보 가운데 쓸 수 있음은 없고 `확인 필요`가' '후보 가운데 `확인 필요`가'
assert_reject '확인 필요인 후보: 나중에 보게 바꾼 사본 격추' maybe_violations '해당하는 때와 먼저 봄' \
  sub_in "$C_SKILL" "$M_SWAP" '이 항목을 먼저 본다.' '이 항목을 나중에 본다.'
for item in '추천' '진행 방식' '알리는 내용' '그 방식을 고르면' '방식을 빼는 때'; do
  assert_reject "확인 필요인 후보: 처리를 뺀 사본 격추 (${item})" maybe_violations '남기는 때와 빼는 때' \
    drop_line "$C_SKILL" "$(printf '%s\n' "$MAYBE_SUB" | grep -F -- "  - ${item}: ")"
done
assert_reject '확인 필요인 후보: 확인 필요인 후보를 추천하게 바꾼 사본 격추' maybe_violations '남기는 때와 빼는 때' \
  sub_in "$C_SKILL" "$M_SWAP" '인 후보를 추천하지 않는다.' '인 후보를 추천한다.'
assert_reject '확인 필요인 후보: 남길 방식을 빼게 바꾼 사본 격추' maybe_violations '남기는 때와 빼는 때' \
  sub_in "$C_SKILL" "$M_SWAP" '선택지에 남기고 `확인 필요`로 표시한다.' '선택지에서 뺀다.'
assert_reject '확인 필요인 후보: 표시 없이 남기게 바꾼 사본 격추' maybe_violations '남기는 때와 빼는 때' \
  sub_in "$C_SKILL" "$M_SWAP" '선택지에 남기고 `확인 필요`로 표시한다.' '선택지에 남긴다.'
assert_reject '확인 필요인 후보: 실행할 수 있다고 알리게 바꾼 사본 격추' maybe_violations '남기는 때와 빼는 때' \
  sub_in "$C_SKILL" "$M_SWAP" '그 감사를 실행할 수 없다고 알리고 `확인 필요`인' '그 감사를 실행할 수 있다고 알리고 `확인 필요`인'
assert_reject '확인 필요인 후보: 대안 셋의 안내를 뺀 사본 격추' maybe_violations '남기는 때와 빼는 때' \
  sub_in "$C_SKILL" "$M_SWAP" ' 아래 `추천할 모델이 없을 때`의 셋도 같은 멈춤에서 안내하되 그 방식을 빼지 않는다.' ''
assert_reject '확인 필요인 후보: bot이 후보를 정하게 바꾼 사본 격추' maybe_violations '남기는 때와 빼는 때' \
  sub_in "$C_SKILL" "$M_SWAP" '어느 후보를 쓸지 소유자가 함께 정한다.' '어느 후보를 쓸지 bot이 정한다.'
assert_reject '확인 필요인 후보: 모두 쓸 수 없음인데 방식을 남기게 바꾼 사본 격추' maybe_violations '남기는 때와 빼는 때' \
  sub_in "$C_SKILL" "$M_SWAP" '후보가 없거나 모두 쓸 수 없음이면 이 항목을 쓰지 않고' '후보가 없을 때만 이 항목을 쓰지 않고'
assert_reject '확인 필요인 후보: 뒤의 두 항목 다음으로 옮긴 사본 격추' maybe_violations '항목의 순서' \
  swap_str "$C_SKILL" '- **`확인 필요`인 후보만 남았을 때**:' '- **추천할 모델이 없을 때**:'

# --- 순서 10과 11의 명령 (issue #187) ---

NEXT_PR='  - 순서 10일 때: 새 워커를 띄우기 전에 bot이 이미 연 PR이 있는지 확인한다. 베이스 브랜치가 있는 원격의 저장소를 지정해 작업 브랜치에서 올린 열린 PR을 조회한다. 읽기만 하므로 승인을 받지 않는다.'
NEXT_PR_SUB='    - 없을 때: 처음 지시로 시작한다.
    - 있을 때: 다시 제출하지 않고 남은 일만 하게 한다. 시작하는 명령을 쓰지 않고, 고정 문구의 첫 항목을 그 PR의 번호와 남은 일로 바꾼다. 남은 일은 git-pr `PR 제출`의 `4. PR 생성` 가운데 PR을 만든 뒤의 일이다.
    - 확인하지 못할 때: 띄우지 않고 소유자에게 묻는다. 저장소를 정하지 못했거나, 조회가 실패했거나, 열린 PR이 둘 이상인 때다.'
NEXT_REPORT='  - 순서 11일 때: 시작하는 명령 없이 처음과 같은 diff 범위와 읽기 전용 지시를 준다. 읽기 전용 지시는 파일을 만들거나 고치지 않고 결과를 완료 보고에 담으라는 것이다.'

next_violations() {
  local s
  # `다시 띄울 때의 명령` 항목 안의 행만 본다. 다른 항목 아래로 옮긴 사본도 격추한다.
  s="$(sec "$1/SKILL.md" "$R_FAIL" | I="$RESTART_ITEM" awk '$0 == ENVIRON["I"] { f = 1; next } f && /^- / { exit } f')"
  has_line "$s" "$NEXT_PR" || echo '순서 10의 확인'
  [ "$(printf '%s\n' "$s" | awk 'index($0, "  - 순서 10일 때:") == 1 { f = 1; next } f && !/^    - / { exit } f')" = "$NEXT_PR_SUB" ] || echo '순서 10의 세 경우'
  has_line "$s" "$NEXT_REPORT" || echo '순서 11의 지시'
  has_line "$(sec "$GIT_PR" '## PR 제출')" '### 4. PR 생성' || echo '원본의 이름'
}

assert_clean '순서 10과 11의 명령: PR의 확인, 세 경우, 읽기 전용 지시' next_violations
assert_reject '순서 10과 11의 명령: 순서 10을 뺀 사본 격추' next_violations '순서 10의 확인' \
  drop_line "$C_SKILL" "$NEXT_PR"
assert_reject '순서 10과 11의 명령: 순서 11을 뺀 사본 격추' next_violations '순서 11의 지시' \
  drop_line "$C_SKILL" "$NEXT_REPORT"
assert_reject '순서 10과 11의 명령: 다른 항목으로 옮긴 사본 격추' next_violations '순서 11의 지시' \
  move_after "$C_SKILL" '  - 순서 11일 때: ' "$FAIL_AFTER"
assert_reject '순서 10과 11의 명령: PR을 확인하지 않게 바꾼 사본 격추' next_violations '순서 10의 확인' \
  sub_in "$C_SKILL" "$R_FAIL" '새 워커를 띄우기 전에 bot이 이미 연 PR이 있는지 확인한다.' '새 워커를 바로 띄운다.'
assert_reject '순서 10과 11의 명령: 띄운 뒤에 확인하게 바꾼 사본 격추' next_violations '순서 10의 확인' \
  sub_in "$C_SKILL" "$R_FAIL" '새 워커를 띄우기 전에 bot이' '새 워커를 띄운 뒤에 bot이'
assert_reject '순서 10과 11의 명령: 저장소를 지정하지 않게 바꾼 사본 격추' next_violations '순서 10의 확인' \
  sub_in "$C_SKILL" "$R_FAIL" '베이스 브랜치가 있는 원격의 저장소를 지정해 작업' '작업'
for item in '없을 때' '있을 때' '확인하지 못할 때'; do
  assert_reject "순서 10과 11의 명령: 경우를 뺀 사본 격추 (${item})" next_violations '순서 10의 세 경우' \
    drop_line "$C_SKILL" "$(printf '%s\n' "$NEXT_PR_SUB" | grep -F -- "    - ${item}: ")"
done
assert_reject '순서 10과 11의 명령: PR이 있어도 다시 제출하게 바꾼 사본 격추' next_violations '순서 10의 세 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '다시 제출하지 않고 남은 일만 하게 한다.' '처음 지시로 다시 제출하게 한다.'
assert_reject '순서 10과 11의 명령: PR이 있어도 시작하는 명령을 쓰게 바꾼 사본 격추' next_violations '순서 10의 세 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '시작하는 명령을 쓰지 않고, 고정' '시작하는 명령을 쓰고, 고정'
assert_reject '순서 10과 11의 명령: PR의 번호를 뺀 사본 격추' next_violations '순서 10의 세 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '그 PR의 번호와 남은 일로' '남은 일로'
assert_reject '순서 10과 11의 명령: 확인하지 못해도 띄우게 바꾼 사본 격추' next_violations '순서 10의 세 경우' \
  sub_in "$C_SKILL" "$R_FAIL" '확인하지 못할 때: 띄우지 않고 소유자에게 묻는다.' '확인하지 못할 때: 처음 지시로 시작한다.'
assert_reject '순서 10과 11의 명령: 열린 PR이 둘 이상인 때를 뺀 사본 격추' next_violations '순서 10의 세 경우' \
  sub_in "$C_SKILL" "$R_FAIL" ', 조회가 실패했거나, 열린 PR이 둘 이상인 때다.' ', 조회가 실패한 때다.'
assert_reject '순서 10과 11의 명령: 순서 11에 시작하는 명령을 쓰게 바꾼 사본 격추' next_violations '순서 11의 지시' \
  sub_in "$C_SKILL" "$R_FAIL" '시작하는 명령 없이 처음과 같은' '재개 명령과 함께 처음과 같은'
assert_reject '순서 10과 11의 명령: diff 범위를 뺀 사본 격추' next_violations '순서 11의 지시' \
  sub_in "$C_SKILL" "$R_FAIL" '처음과 같은 diff 범위와 읽기 전용 지시를' '읽기 전용 지시를'
assert_reject '순서 10과 11의 명령: 읽기 전용 지시를 뺀 사본 격추' next_violations '순서 11의 지시' \
  sub_in "$C_SKILL" "$R_FAIL" '처음과 같은 diff 범위와 읽기 전용 지시를' '처음과 같은 diff 범위를'
assert_reject '순서 10과 11의 명령: git-pr이 제목을 바꾸면 어긋남을 찾음' next_violations '원본의 이름' \
  rename_heading GIT_PR '### 4. PR 생성' '### 4. PR 만들기'
GIT_PR="$ROOT/../git-pr/SKILL.md"

# --- 순서 9와 10의 모델 (issue #190) ---

NINE_RULE='- **순서 9와 10의 모델**: 순서 8이 `마무리`로 끝난 뒤 순서 9(마무리)나 순서 10(PR 제출)을 맡을 모델을 쓸 수 없으면, 구현 검증 모델과 벤더를 견주지 않는다. 구현 감사와 그 검토가 이미 끝났기 때문이다. 벤더가 겹쳐도 `찾는 순서`에서 먼저 나온 쓸 수 있는 모델을 이유와 함께 추천하고 소유자에게 묻는다. 구현 감사가 없는 진행 방식은 안내하지 않는다.'
NINE_NAMES='순서 8까지 남은 일이 있을 때
추천할 모델이 없을 때
기록'
NINE_BEFORE='  - 순서 8까지 남은 일이 있을 때: 구현 감사를 받는 이슈면 구현에 추천할 모델을 `벤더`대로 견준다. 그 모델이 남은 일도 맡고, 순서 8이 `다음 회차`로 끝나면 구현과 구현 감사를 다시 하기 때문이다.'
NINE_NONE='  - 추천할 모델이 없을 때: `찾는 순서`의 4에 이르면 쓸 수 있는 모델이 없다고 알리고, `확인 필요`인 후보가 있으면 이유와 함께 보여 준 뒤 어느 모델을 쓸지 소유자에게 묻는다. 구현 감사는 이미 끝났으므로 실행할 수 없다고 알리지 않는다. 감사 단계나 작성 단계에 쓰는 아래 세 항목(`확인 필요`인 후보만 남았을 때, `추천할 모델이 없을 때`, `작성 단계에 추천할 모델이 없을 때`)은 순서 9와 10에 쓰지 않는다.'
NINE_KEEP='  - 기록: summary `모델 기록` 표의 `구현 모델` 행에 없는 모델이 순서 9를 맡으면, 바꾼 이유와 관계없이 그 행을 고치지 말라고 지시문에 적는다. 고치면 끝난 구현 감사와 벤더가 같아 보여 Task N의 벤더 대조와 다음 구현 감사가 막힌다. `진행 방식` 줄은 issue-work `재평가와 인계`의 `재개할 때의 대조`대로 고친다.'

nine_violations() {
  local s subs
  s="$(sec "$1/SKILL.md" "$M_SWAP")"
  has_line "$s" "$NINE_RULE" || echo '순서 9와 10의 추천'
  [ "$(sub_items "$s" '- **순서 9와 10의 모델**:')" = "$NINE_NAMES" ] || echo '하위 항목 셋'
  subs="$(under "$s" '- **순서 9와 10의 모델**:')"
  has_line "$subs" "$NINE_BEFORE" || echo '순서 8까지의 벤더'
  has_line "$subs" "$NINE_NONE" || echo '추천할 모델이 없을 때'
  has_line "$subs" "$NINE_KEEP" || echo '순서 9의 기록'
  has "$(sec "$ISSUE_WORK" '## 재평가와 인계')" '- **재개할 때의 대조**:' || echo '원본의 이름'
}

assert_clean '순서 9와 10의 모델: 벤더를 견주지 않는 추천과 하위 항목 셋' nine_violations
assert_reject '순서 9와 10의 모델: 항목을 뺀 사본 격추' nine_violations '순서 9와 10의 추천' \
  drop_line "$C_SKILL" "$NINE_RULE"
assert_reject '순서 9와 10의 모델: 순서 9를 뺀 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '순서 9(마무리)나 순서 10(PR 제출)을' '순서 10(PR 제출)을'
assert_reject '순서 9와 10의 모델: 순서 10을 뺀 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '순서 9(마무리)나 순서 10(PR 제출)을' '순서 9(마무리)를'
assert_reject '순서 9와 10의 모델: 예외를 순서 8로 넓힌 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '순서 8이 `마무리`로 끝난 뒤 순서 9(마무리)나' '순서 7이 끝난 뒤 순서 8, 순서 9(마무리)나'
assert_reject '순서 9와 10의 모델: 벤더를 견주게 바꾼 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '쓸 수 없으면, 구현 검증 모델과 벤더를 견주지 않는다.' '쓸 수 없으면, 구현 검증 모델과 벤더를 견준다.'
assert_reject '순서 9와 10의 모델: 벤더가 겹치면 추천하지 않게 바꾼 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '벤더가 겹쳐도 `찾는 순서`에서' '벤더가 겹치지 않으면 `찾는 순서`에서'
assert_reject '순서 9와 10의 모델: 찾는 순서를 따르지 않게 바꾼 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '겹쳐도 `찾는 순서`에서 먼저 나온 쓸 수 있는 모델을' '겹쳐도 쓸 수 있는 모델 하나를'
assert_reject '순서 9와 10의 모델: 이유를 뺀 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '먼저 나온 쓸 수 있는 모델을 이유와 함께 추천하고' '먼저 나온 쓸 수 있는 모델을 추천하고'
assert_reject '순서 9와 10의 모델: bot이 스스로 바꾸게 한 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '쓸 수 있는 모델을 이유와 함께 추천하고 소유자에게 묻는다.' '쓸 수 있는 모델로 바꿔 띄운다.'
assert_reject '순서 9와 10의 모델: 구현 감사가 없는 방식을 안내하게 바꾼 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 감사가 없는 진행 방식은 안내하지 않는다.' '구현 감사가 없는 진행 방식도 안내한다.'
assert_reject '순서 9와 10의 모델: 예외를 덧붙인 사본 격추' nine_violations '순서 9와 10의 추천' \
  sub_in "$C_SKILL" "$M_SWAP" "$NINE_RULE" "$NINE_RULE 중요한 이슈에서는 벤더를 견준다."
assert_reject '순서 9와 10의 모델: 하위 항목을 더한 사본 격추' nine_violations '하위 항목 셋' \
  add_after "$C_SKILL" "$NINE_KEEP" '  - 급할 때: 묻지 않고 모델을 바꾼다.'
assert_reject '순서 9와 10의 모델: 순서 8까지의 항목을 뺀 사본 격추' nine_violations '순서 8까지의 벤더' \
  drop_line "$C_SKILL" "$NINE_BEFORE"
assert_reject '순서 9와 10의 모델: 구현 감사가 남아도 견주지 않게 바꾼 사본 격추' nine_violations '순서 8까지의 벤더' \
  sub_in "$C_SKILL" "$M_SWAP" '구현에 추천할 모델을 `벤더`대로 견준다.' '구현에 추천할 모델도 벤더를 견주지 않는다.'
assert_reject '순서 9와 10의 모델: 구현 감사를 생략한 이슈도 견주게 바꾼 사본 격추' nine_violations '순서 8까지의 벤더' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 감사를 받는 이슈면 구현에 추천할' '모든 이슈에서 구현에 추천할'
assert_reject '순서 9와 10의 모델: 추천할 모델이 없을 때를 뺀 사본 격추' nine_violations '추천할 모델이 없을 때' \
  drop_line "$C_SKILL" "$NINE_NONE"
assert_reject '순서 9와 10의 모델: 쓸 수 있는 모델이 없다고 알리지 않게 바꾼 사본 격추' nine_violations '추천할 모델이 없을 때' \
  sub_in "$C_SKILL" "$M_SWAP" '4에 이르면 쓸 수 있는 모델이 없다고 알리고, ' '4에 이르면 '
assert_reject '순서 9와 10의 모델: 확인 필요인 후보를 보여 주지 않게 바꾼 사본 격추' nine_violations '추천할 모델이 없을 때' \
  sub_in "$C_SKILL" "$M_SWAP" '`확인 필요`인 후보가 있으면 이유와 함께 보여 준 뒤 어느' '어느'
assert_reject '순서 9와 10의 모델: bot이 후보를 정하게 바꾼 사본 격추' nine_violations '추천할 모델이 없을 때' \
  sub_in "$C_SKILL" "$M_SWAP" '보여 준 뒤 어느 모델을 쓸지 소유자에게 묻는다.' '보여 준 뒤 그 후보로 띄운다.'
assert_reject '순서 9와 10의 모델: 끝난 감사를 실행할 수 없다고 알리게 바꾼 사본 격추' nine_violations '추천할 모델이 없을 때' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 감사는 이미 끝났으므로 실행할 수 없다고 알리지 않는다.' '구현 감사를 실행할 수 없다고 알린다.'
for item in '`확인 필요`인 후보만 남았을 때, ' '`추천할 모델이 없을 때`, ' ', `작성 단계에 추천할 모델이 없을 때`'; do
  assert_reject "순서 9와 10의 모델: 쓰지 않는 항목을 뺀 사본 격추 (${item})" nine_violations '추천할 모델이 없을 때' \
    sub_after "$C_SKILL" "$NINE_BEFORE" "$item" ''
done
assert_reject '순서 9와 10의 모델: 감사가 남은 때의 세 항목을 쓰게 바꾼 사본 격추' nine_violations '추천할 모델이 없을 때' \
  sub_in "$C_SKILL" "$M_SWAP" '은 순서 9와 10에 쓰지 않는다.' '도 순서 9와 10에 쓴다.'
assert_reject '순서 9와 10의 모델: 기록을 뺀 사본 격추' nine_violations '순서 9의 기록' \
  drop_line "$C_SKILL" "$NINE_KEEP"
assert_reject '순서 9와 10의 모델: 구현 모델 행을 고치게 바꾼 사본 격추' nine_violations '순서 9의 기록' \
  sub_in "$C_SKILL" "$M_SWAP" '그 행을 고치지 말라고 지시문에 적는다.' '그 행을 고치라고 지시문에 적는다.'
assert_reject '순서 9와 10의 모델: 지시문에 적지 않게 바꾼 사본 격추' nine_violations '순서 9의 기록' \
  sub_in "$C_SKILL" "$M_SWAP" '그 행을 고치지 말라고 지시문에 적는다.' '지시문에 따로 적지 않는다.'
assert_reject '순서 9와 10의 모델: 쓸 수 없는 모델을 바꿨을 때만 지시하게 바꾼 사본 격추' nine_violations '순서 9의 기록' \
  sub_in "$C_SKILL" "$M_SWAP" '순서 9를 맡으면, 바꾼 이유와 관계없이' '순서 9를 맡으면, 쓸 수 없는 모델을 바꾼 때만'
assert_reject '순서 9와 10의 모델: 진행 방식 줄도 고치지 않게 바꾼 사본 격추' nine_violations '순서 9의 기록' \
  sub_in "$C_SKILL" "$M_SWAP" '`재개할 때의 대조`대로 고친다.' '`재개할 때의 대조`와 관계없이 고치지 않는다.'
assert_reject '순서 9와 10의 모델: issue-work가 이름을 바꾸면 어긋남을 찾음' nine_violations '원본의 이름' \
  rename_origin '## 재평가와 인계' '- **재개할 때의 대조**:' '- **재개할 때의 비교**:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

# --- 구현으로 돌아갈 때의 벤더 (issue #190) ---

BACK_RULE='- **구현으로 돌아갈 때의 벤더**: 구현 감사를 받는 이슈에서 마무리(순서 9)를 시작한 뒤 구현으로 돌아가면, 어느 길로 돌아가든 다음 구현 워커를 띄우기 전에 다음 구현 모델과 구현 검증 모델의 벤더를 다시 견준다. 순서 9와 10에서 벤더를 견주지 않고 고른 모델이 구현 모델로 남아 있을 수 있기 때문이다. 겹치면 바꿀 모델을 이유와 함께 추천하고 소유자에게 묻는다. 답을 받기 전에는 다음 구현 워커를 띄우지 않는다.'
BACK_NAMES='묻는 때
순서 8을 다시 맡길 때
이미 참여한 워커
바꾸는 쪽
찾는 방법'
BACK_WHEN='  - 묻는 때: 반복 멈춤에서 `계속`을 묻기 전에 견주고, 겹치면 `계속`과 함께 묻는다. `원장으로 넘기고 마무리`를 골라 다시 띄운 순서 8이 `다음 회차`로 끝난 때도 같다. 그 뒤 다음 구현 워커를 띄우기 전에 두 모델 가운데 하나가 바뀌면 다시 견준다.'
BACK_EIGHT='  - 순서 8을 다시 맡길 때: 반복 멈춤에서 `원장으로 넘기고 마무리`를 골라도, 구현 모델이 구현 검증 모델이나 마지막 구현 감사를 한 모델과 벤더가 겹친 채로는 순서 8의 워커를 띄우지 않는다. 같은 멈춤에서 바꿀 구현 모델을 함께 묻고, 소유자가 정한 뒤 띄운다. 맞는 후보가 없으면 `찾는 방법`을 따른다. 소유자가 구현 모델을 바꾸지 않겠다고 하면 `원장으로 넘기고 마무리`를 빼고 `계속`과 `중단` 가운데 다시 묻는다.'
BACK_DONE='  - 이미 참여한 워커: 구현 검증 모델을 이미 구현에 참여한 모든 워커(`감사 워커`의 `견줄 워커`)와도 견준다. 순서 9와 10의 워커는 구현을 고치지 않으므로 참여한 워커로 세지 않는다.'
BACK_SIDE='  - 바꾸는 쪽: 이슈를 시작할 때와 달리 구현 모델을 바꾸도록 추천한다. 구현 검증 모델이 이미 참여한 워커와 겹칠 때만 구현 검증 모델을 바꾸도록 추천한다. 이때 새 구현 검증 모델은 다음 구현 모델, 이미 참여한 모든 워커와 벤더가 달라야 한다.'
BACK_FIND='  - 찾는 방법: `찾는 순서`를 따르고, 겹친 모델은 쓸 수 없는 모델과 같게 본다. 앞에서 쓸 수 없음으로 정한 모델도 `쓸 수 있는지 확인`의 방법으로 다시 확인한다. 사용 한도가 그사이 풀렸을 수 있기 때문이다. 맞는 후보가 없으면 아래 세 항목(`확인 필요`인 후보만 남았을 때, `추천할 모델이 없을 때`, `작성 단계에 추천할 모델이 없을 때`)을 따른다.'
BACK_NINE='  - 구현 감사를 받는 이슈: 반복 멈춤에서 묻기 전에 `쓸 수 없는 모델의 추천`의 `구현으로 돌아갈 때의 벤더`대로 벤더를 다시 견준다.'

back_violations() {
  local s subs
  s="$(sec "$1/SKILL.md" "$M_SWAP")"
  has_line "$s" "$BACK_RULE" || echo '다시 견주고 물음'
  [ "$(sub_items "$s" '- **구현으로 돌아갈 때의 벤더**:')" = "$BACK_NAMES" ] || echo '하위 항목 다섯'
  subs="$(under "$s" '- **구현으로 돌아갈 때의 벤더**:')"
  has_line "$subs" "$BACK_WHEN" || echo '묻는 때'
  has_line "$subs" "$BACK_EIGHT" || echo '순서 8을 다시 맡길 때'
  has_line "$subs" "$BACK_DONE" || echo '이미 참여한 워커'
  has_line "$subs" "$BACK_SIDE" || echo '바꾸는 쪽'
  has_line "$subs" "$BACK_FIND" || echo '찾는 방법'
  has_line "$(under "$(sec "$1/SKILL.md" "$F_SKIP")" '- **순서 9의 실패**:')" "$BACK_NINE" || echo '순서 9의 실패에서 가리킴'
}

assert_clean '구현으로 돌아갈 때의 벤더: 다시 견주는 때와 하위 항목 다섯' back_violations
assert_reject '구현으로 돌아갈 때의 벤더: 항목을 뺀 사본 격추' back_violations '다시 견주고 물음' \
  drop_line "$C_SKILL" "$BACK_RULE"
assert_reject '구현으로 돌아갈 때의 벤더: 구현 감사를 생략한 이슈도 견주게 바꾼 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 감사를 받는 이슈에서 마무리(순서 9)를' '모든 이슈에서 마무리(순서 9)를'
assert_reject '구현으로 돌아갈 때의 벤더: 한 길에서만 견주게 바꾼 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" '어느 길로 돌아가든 다음' '`순서 9의 실패`로 돌아갈 때만 다음'
assert_reject '구현으로 돌아갈 때의 벤더: 워커를 띄운 뒤에 견주게 바꾼 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" '다음 구현 워커를 띄우기 전에 다음 구현 모델과' '다음 구현 워커를 띄운 뒤에 다음 구현 모델과'
assert_reject '구현으로 돌아갈 때의 벤더: 견주지 않게 바꾼 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" '구현 검증 모델의 벤더를 다시 견준다.' '구현 검증 모델의 벤더를 견주지 않는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 이유를 뺀 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" '겹치면 바꿀 모델을 이유와 함께 추천하고' '겹치면 바꿀 모델을 추천하고'
assert_reject '구현으로 돌아갈 때의 벤더: 묻지 않고 바꾸게 한 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" '겹치면 바꿀 모델을 이유와 함께 추천하고 소유자에게 묻는다.' '겹치면 bot이 모델을 바꾼다.'
assert_reject '구현으로 돌아갈 때의 벤더: 답을 받기 전에 띄우게 바꾼 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" '답을 받기 전에는 다음 구현 워커를 띄우지 않는다.' '답을 기다리는 동안 다음 구현 워커를 띄운다.'
assert_reject '구현으로 돌아갈 때의 벤더: 예외를 덧붙인 사본 격추' back_violations '다시 견주고 물음' \
  sub_in "$C_SKILL" "$M_SWAP" "$BACK_RULE" "$BACK_RULE 급하면 견주지 않는다."
assert_reject '구현으로 돌아갈 때의 벤더: 하위 항목을 더한 사본 격추' back_violations '하위 항목 다섯' \
  add_after "$C_SKILL" "$BACK_FIND" '  - 급할 때: 묻지 않고 모델을 바꾼다.'
assert_reject '구현으로 돌아갈 때의 벤더: 묻는 때를 뺀 사본 격추' back_violations '묻는 때' \
  drop_line "$C_SKILL" "$BACK_WHEN"
assert_reject '구현으로 돌아갈 때의 벤더: 계속을 물은 뒤에 견주게 바꾼 사본 격추' back_violations '묻는 때' \
  sub_after "$C_SKILL" "$BACK_RULE" '`계속`을 묻기 전에 견주고' '`계속`을 물은 뒤에 견주고'
assert_reject '구현으로 돌아갈 때의 벤더: 따로 한 번 더 멈추게 바꾼 사본 격추' back_violations '묻는 때' \
  sub_after "$C_SKILL" "$BACK_RULE" '겹치면 `계속`과 함께 묻는다.' '겹치면 따로 멈춰 묻는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 다시 띄운 순서 8을 뺀 사본 격추' back_violations '묻는 때' \
  sub_after "$C_SKILL" "$BACK_RULE" '`다음 회차`로 끝난 때도 같다.' '`다음 회차`로 끝난 때는 견주지 않는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 모델이 바뀌어도 다시 견주지 않게 바꾼 사본 격추' back_violations '묻는 때' \
  sub_after "$C_SKILL" "$BACK_RULE" '하나가 바뀌면 다시 견준다.' '하나가 바뀌어도 다시 견주지 않는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 다시 맡길 때를 뺀 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  drop_line "$C_SKILL" "$BACK_EIGHT"
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 다시 맡길 때를 다른 항목 아래로 옮긴 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  move_after "$C_SKILL" "$BACK_EIGHT" "$BACK_NINE"
assert_reject '구현으로 돌아갈 때의 벤더: 벤더가 겹쳐도 순서 8을 띄우게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '겹친 채로는 순서 8의 워커를 띄우지 않는다.' '겹쳐도 순서 8의 워커를 띄운다.'
assert_reject '구현으로 돌아갈 때의 벤더: 원장으로 넘기고 마무리를 고르면 견주지 않게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '`원장으로 넘기고 마무리`를 골라도, 구현 모델이' '`계속`을 고르면, 구현 모델이'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡길 때 구현 검증 모델과 견주지 않게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '구현 검증 모델이나 마지막 구현 감사를 한 모델과' '마지막 구현 감사를 한 모델과'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡길 때 마지막 구현 감사를 한 모델을 뺀 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '구현 검증 모델이나 마지막 구현 감사를 한 모델과' '구현 검증 모델과'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡을 구현 모델을 함께 묻지 않게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '같은 멈춤에서 바꿀 구현 모델을 함께 묻고, 소유자가' '소유자가'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡을 모델을 따로 멈춰 묻게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '같은 멈춤에서 바꿀 구현 모델을 함께 묻고,' '다시 한 번 멈춰 바꿀 구현 모델을 묻고,'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡길 때 구현 검증 모델을 바꾸게 한 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '바꿀 구현 모델을 함께 묻고,' '바꿀 구현 검증 모델을 함께 묻고,'
assert_reject '구현으로 돌아갈 때의 벤더: 소유자가 정하기 전에 순서 8을 띄우게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '소유자가 정한 뒤 띄운다.' '답을 기다리는 동안 띄운다.'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡을 모델을 bot이 바꾸게 한 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '같은 멈춤에서 바꿀 구현 모델을 함께 묻고, 소유자가 정한 뒤 띄운다.' 'bot이 구현 모델을 바꾸고 띄운다.'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡길 때 맞는 후보가 없을 때를 뺀 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" ' 맞는 후보가 없으면 `찾는 방법`을 따른다.' ''
assert_reject '구현으로 돌아갈 때의 벤더: 순서 8을 맡길 때 바꾸지 않겠다고 할 때를 뺀 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" ' 소유자가 구현 모델을 바꾸지 않겠다고 하면 `원장으로 넘기고 마무리`를 빼고 `계속`과 `중단` 가운데 다시 묻는다.' ''
assert_reject '구현으로 돌아갈 때의 벤더: 바꾸지 않겠다고 하면 겹친 채 순서 8을 띄우게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '바꾸지 않겠다고 하면 `원장으로 넘기고 마무리`를 빼고 `계속`과 `중단` 가운데 다시 묻는다.' '바꾸지 않겠다고 하면 겹친 모델로 띄운다.'
assert_reject '구현으로 돌아갈 때의 벤더: 바꾸지 않겠다는 답을 맞는 후보가 없을 때로 다루게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '바꾸지 않겠다고 하면 `원장으로 넘기고 마무리`를 빼고 `계속`과 `중단` 가운데 다시 묻는다.' '바꾸지 않겠다고 하면 `찾는 방법`에서 맞는 후보가 없을 때를 따른다.'
assert_reject '구현으로 돌아갈 때의 벤더: 맞는 후보가 없으면 계속과 중단만 묻게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '맞는 후보가 없으면 `찾는 방법`을 따른다.' '맞는 후보가 없으면 `계속`과 `중단` 가운데 묻는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 바꾸지 않겠다고 해도 원장으로 넘기고 마무리를 남긴 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '`원장으로 넘기고 마무리`를 빼고 `계속`과 `중단` 가운데 다시 묻는다.' '`계속`, `원장으로 넘기고 마무리`, `중단` 가운데 다시 묻는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 바꾸지 않겠다고 하면 묻지 않고 계속하게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '`원장으로 넘기고 마무리`를 빼고 `계속`과 `중단` 가운데 다시 묻는다.' '묻지 않고 `계속`으로 본다.'
assert_reject '구현으로 돌아갈 때의 벤더: 바꾸지 않겠다고 하면 묻지 않고 중단하게 바꾼 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '`원장으로 넘기고 마무리`를 빼고 `계속`과 `중단` 가운데 다시 묻는다.' '묻지 않고 `중단`으로 본다.'
assert_reject '구현으로 돌아갈 때의 벤더: 다시 묻는 선택지에서 계속을 뺀 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '`계속`과 `중단` 가운데 다시 묻는다.' '`중단`할지 다시 묻는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 다시 묻는 선택지에서 중단을 뺀 사본 격추' back_violations '순서 8을 다시 맡길 때' \
  sub_after "$C_SKILL" "$BACK_WHEN" '`계속`과 `중단` 가운데 다시 묻는다.' '`계속`할지 다시 묻는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 이미 참여한 워커를 뺀 사본 격추' back_violations '이미 참여한 워커' \
  drop_line "$C_SKILL" "$BACK_DONE"
assert_reject '구현으로 돌아갈 때의 벤더: 이미 참여한 워커와 견주지 않게 바꾼 사본 격추' back_violations '이미 참여한 워커' \
  sub_after "$C_SKILL" "$BACK_RULE" '`견줄 워커`)와도 견준다.' '`견줄 워커`)와는 견주지 않는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 9와 10의 워커도 세게 바꾼 사본 격추' back_violations '이미 참여한 워커' \
  sub_after "$C_SKILL" "$BACK_RULE" '순서 9와 10의 워커는 구현을 고치지 않으므로 참여한 워커로 세지 않는다.' '순서 9와 10의 워커도 참여한 워커로 센다.'
assert_reject '구현으로 돌아갈 때의 벤더: 바꾸는 쪽을 뺀 사본 격추' back_violations '바꾸는 쪽' \
  drop_line "$C_SKILL" "$BACK_SIDE"
assert_reject '구현으로 돌아갈 때의 벤더: 바꾸는 쪽을 뒤집은 사본 격추' back_violations '바꾸는 쪽' \
  sub_after "$C_SKILL" "$BACK_RULE" '이슈를 시작할 때와 달리 구현 모델을 바꾸도록' '이슈를 시작할 때처럼 구현 검증 모델을 바꾸도록'
assert_reject '구현으로 돌아갈 때의 벤더: 구현 검증 모델을 늘 바꾸게 한 사본 격추' back_violations '바꾸는 쪽' \
  sub_after "$C_SKILL" "$BACK_RULE" '구현 검증 모델이 이미 참여한 워커와 겹칠 때만 구현 검증 모델을' '겹칠 때마다 구현 검증 모델도'
assert_reject '구현으로 돌아갈 때의 벤더: 새 구현 검증 모델을 다음 구현 모델과 견주지 않는 사본 격추' back_violations '바꾸는 쪽' \
  sub_after "$C_SKILL" "$BACK_RULE" '새 구현 검증 모델은 다음 구현 모델, 이미 참여한' '새 구현 검증 모델은 이미 참여한'
assert_reject '구현으로 돌아갈 때의 벤더: 새 구현 검증 모델을 참여한 워커와 견주지 않는 사본 격추' back_violations '바꾸는 쪽' \
  sub_after "$C_SKILL" "$BACK_RULE" '다음 구현 모델, 이미 참여한 모든 워커와 벤더가' '다음 구현 모델과 벤더가'
assert_reject '구현으로 돌아갈 때의 벤더: 찾는 방법을 뺀 사본 격추' back_violations '찾는 방법' \
  drop_line "$C_SKILL" "$BACK_FIND"
assert_reject '구현으로 돌아갈 때의 벤더: 찾는 순서를 따르지 않게 바꾼 사본 격추' back_violations '찾는 방법' \
  sub_after "$C_SKILL" "$BACK_RULE" '`찾는 순서`를 따르고, 겹친' '후보 가운데 하나를 고르고, 겹친'
assert_reject '구현으로 돌아갈 때의 벤더: 겹친 모델도 후보로 남긴 사본 격추' back_violations '찾는 방법' \
  sub_after "$C_SKILL" "$BACK_RULE" '겹친 모델은 쓸 수 없는 모델과 같게 본다.' '겹친 모델도 후보에 넣는다.'
assert_reject '구현으로 돌아갈 때의 벤더: 쓸 수 없던 모델을 다시 확인하지 않게 바꾼 사본 격추' back_violations '찾는 방법' \
  sub_after "$C_SKILL" "$BACK_RULE" '정한 모델도 `쓸 수 있는지 확인`의 방법으로 다시 확인한다.' '정한 모델은 다시 확인하지 않는다.'
for item in '`확인 필요`인 후보만 남았을 때, ' '`추천할 모델이 없을 때`, ' ', `작성 단계에 추천할 모델이 없을 때`'; do
  assert_reject "구현으로 돌아갈 때의 벤더: 후보가 없을 때 따를 항목을 뺀 사본 격추 (${item})" back_violations '찾는 방법' \
    sub_after "$C_SKILL" "$BACK_SIDE" "$item" ''
done
assert_reject '구현으로 돌아갈 때의 벤더: 후보가 없으면 겹친 채 진행하게 바꾼 사본 격추' back_violations '찾는 방법' \
  sub_after "$C_SKILL" "$BACK_SIDE" '`작성 단계에 추천할 모델이 없을 때`)을 따른다.' '`작성 단계에 추천할 모델이 없을 때`)을 따르지 않고 겹친 모델로 진행한다.'
assert_reject '구현으로 돌아갈 때의 벤더: 순서 9의 실패에서 가리키지 않는 사본 격추' back_violations '순서 9의 실패에서 가리킴' \
  drop_line "$C_SKILL" "$BACK_NINE"
assert_reject '구현으로 돌아갈 때의 벤더: 순서 9의 실패에서 물은 뒤에 견주게 바꾼 사본 격추' back_violations '순서 9의 실패에서 가리킴' \
  sub_in "$C_SKILL" "$F_SKIP" '반복 멈춤에서 묻기 전에' '반복 멈춤에서 물은 뒤에'
assert_reject '구현으로 돌아갈 때의 벤더: 가리키는 항목을 다른 항목 아래로 옮긴 사본 격추' back_violations '순서 9의 실패에서 가리킴' \
  move_after "$C_SKILL" "$BACK_NINE" '- **되풀이하는 순서**: 계획 감사를 다시 받으면 순서 3과 4를 되풀이한다.'

# --- 순서 10에서 찾은 PR (issue #190) ---

FOUND_RULE='  - 순서 10에서 찾은 PR이 하나일 때: `있을 때`보다 먼저 그 PR의 베이스 브랜치와 드래프트 여부를 승인한 값과 견준다. 둘 다 같을 때만 `있을 때`대로 이어받는다. 하나라도 다르거나 승인한 값을 알 수 없으면 새로 제출하지도 이어받지도 않고, 그 PR의 번호와 양쪽 값을 보여 주며 소유자에게 묻는다. 답을 받기 전에는 새 워커를 띄우지 않는다.'
FOUND_VALUE='    - 승인한 값: 순서 10에서 제출을 승인할 때의 베이스 브랜치와 PR 유형이다. 워커가 git-pr `PR 제출`의 `3. 최종 제시 및 승인`에서 제시한 제출 대상에서 읽고, 고쳐서 다시 제시했으면 마지막에 승인한 값을 쓴다. 베이스 브랜치는 원격 이름을 뺀 이름으로 견준다(`origin/main`은 `main`).'
FOUND_BASE='    - 베이스 브랜치가 다를 때: 드래프트 여부가 같은지, 다른지, 알 수 없는지와 관계없이 이 항목만 따른다. 그 PR을 이번 제출로 보지 않는다. 승인한 베이스 브랜치로 연 PR은 없다고 알리고, 새로 제출할지만 묻는다. 새로 제출하겠다고 하면 `없을 때`대로 시작하고, 제출하지 않겠다고 하면 새 워커를 띄우지 않고 멈춘 채 남은 일을 채팅에 알린다.'
FOUND_DRAFT='    - 드래프트 여부만 다를 때: 베이스 브랜치가 같은 때만 이 항목을 따른다. 바로 이어받지 않고, bot이 PR 유형을 바꾸지 않는다. 순서 10은 드래프트 PR이 있어야 끝나므로, 이어받으려면 소유자가 그 PR을 드래프트로 돌려 놓아야 한다고 알리고 어떻게 할지 묻는다. 돌려 놓았다고 하면 PR을 다시 조회해 `순서 10일 때`부터 다시 본다. 정식으로 두겠다고 하면 새 워커를 띄우지 않고 멈춘 채 남은 일을 채팅에 알린다.'
FOUND_UNKNOWN='    - 승인한 값을 알 수 없을 때: 제출을 승인하기 전에 워커가 끝났거나 승인한 값을 찾지 못한 때다. 기본 브랜치나 드래프트로 짐작하지 않고, 알 수 없는 값은 알 수 없다고 적는다.'
FOUND_ASK='    - 알 수 없는 값을 물을 때: 순서 10은 드래프트로만 제출하므로 드래프트를 승인한 유형으로 삼겠다고 알리고, 승인한 베이스 브랜치를 모르면 무엇으로 할지도 묻는다. 소유자의 답을 받은 뒤 그 값으로 다시 견준다.'
FOUND_NAMES='승인한 값
베이스 브랜치가 다를 때
드래프트 여부만 다를 때
승인한 값을 알 수 없을 때
알 수 없는 값을 물을 때'

found_violations() {
  local s subs
  # `다시 띄울 때의 명령` 항목 안의 행만 본다. 다른 항목 아래로 옮긴 사본도 격추한다.
  s="$(sec "$1/SKILL.md" "$R_FAIL" | I="$RESTART_ITEM" awk '$0 == ENVIRON["I"] { f = 1; next } f && /^- / { exit } f')"
  has_line "$s" "$FOUND_RULE" || echo '먼저 견주고 물음'
  subs="$(printf '%s\n' "$s" | awk 'index($0, "  - 순서 10에서 찾은 PR이 하나일 때:") == 1 { f = 1; next } f && !/^    - / { exit } f')"
  [ "$(printf '%s\n' "$subs" | sed 's/^    - //; s/:.*//')" = "$FOUND_NAMES" ] || echo '아래 항목 다섯'
  has_line "$subs" "$FOUND_VALUE" || echo '승인한 값'
  has_line "$subs" "$FOUND_BASE" || echo '베이스 브랜치가 다를 때'
  has_line "$subs" "$FOUND_DRAFT" || echo '드래프트 여부만 다를 때'
  has_line "$subs" "$FOUND_UNKNOWN" || echo '승인한 값을 알 수 없을 때'
  has_line "$subs" "$FOUND_ASK" || echo '알 수 없는 값을 물을 때'
  has_line "$(headings "$GIT_PR")" '3. 최종 제시 및 승인' || echo '원본의 이름'
  sec "$GIT_PR" '## PR 제출' | grep -E '^  - 제출 대상 .*베이스 브랜치.*PR 유형' > /dev/null || echo '원본의 제출 대상'
}

assert_clean '순서 10에서 찾은 PR: 먼저 견주는 두 값과 아래 항목 다섯' found_violations
assert_reject '순서 10에서 찾은 PR: 항목을 뺀 사본 격추' found_violations '먼저 견주고 물음' \
  drop_line "$C_SKILL" "$FOUND_RULE"
assert_reject '순서 10에서 찾은 PR: 다른 항목으로 옮긴 사본 격추' found_violations '먼저 견주고 물음' \
  move_after "$C_SKILL" '  - 순서 10에서 찾은 PR이 하나일 때: ' "$FAIL_AFTER"
assert_reject '순서 10에서 찾은 PR: 견주지 않게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '드래프트 여부를 승인한 값과 견준다.' '드래프트 여부를 승인한 값과 견주지 않는다.'
assert_reject '순서 10에서 찾은 PR: 이어받은 뒤에 견주게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '`있을 때`보다 먼저 그 PR의' '`있을 때`대로 이어받은 뒤에 그 PR의'
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치를 견주지 않게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '그 PR의 베이스 브랜치와 드래프트 여부를 승인한' '그 PR의 드래프트 여부를 승인한'
assert_reject '순서 10에서 찾은 PR: 드래프트 여부를 견주지 않게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '그 PR의 베이스 브랜치와 드래프트 여부를 승인한' '그 PR의 베이스 브랜치를 승인한'
assert_reject '순서 10에서 찾은 PR: 하나만 같아도 이어받게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '둘 다 같을 때만 `있을 때`대로' '하나라도 같으면 `있을 때`대로'
assert_reject '순서 10에서 찾은 PR: 승인한 값을 몰라도 이어받게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '하나라도 다르거나 승인한 값을 알 수 없으면 새로' '하나라도 다르면 새로'
assert_reject '순서 10에서 찾은 PR: 다르면 새로 제출하게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '새로 제출하지도 이어받지도 않고, 그 PR의' '새로 제출하고, 그 PR의'
assert_reject '순서 10에서 찾은 PR: 다르면 이어받게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '새로 제출하지도 이어받지도 않고, 그 PR의' '이어받고, 그 PR의'
assert_reject '순서 10에서 찾은 PR: 번호와 값을 보여 주지 않게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '그 PR의 번호와 양쪽 값을 보여 주며 소유자에게' '소유자에게'
assert_reject '순서 10에서 찾은 PR: 묻지 않고 띄우게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '양쪽 값을 보여 주며 소유자에게 묻는다. 답을 받기 전에는 새 워커를 띄우지 않는다.' '양쪽 값을 지시문에 적어 새 워커를 띄운다.'
assert_reject '순서 10에서 찾은 PR: 답을 받기 전에 띄우게 바꾼 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" '보여 주며 소유자에게 묻는다. 답을 받기 전에는 새 워커를 띄우지 않는다.' '보여 주며 소유자에게 묻는다. 답을 기다리는 동안 새 워커를 띄운다.'
assert_reject '순서 10에서 찾은 PR: 예외를 덧붙인 사본 격추' found_violations '먼저 견주고 물음' \
  sub_in "$C_SKILL" "$R_FAIL" "$FOUND_RULE" "$FOUND_RULE 급하면 견주지 않는다."
assert_reject '순서 10에서 찾은 PR: 아래 항목을 더한 사본 격추' found_violations '아래 항목 다섯' \
  add_after "$C_SKILL" "$FOUND_UNKNOWN" '    - 급할 때: 묻지 않고 이어받는다.'
assert_reject '순서 10에서 찾은 PR: 승인한 값을 뺀 사본 격추' found_violations '승인한 값' \
  drop_line "$C_SKILL" "$FOUND_VALUE"
assert_reject '순서 10에서 찾은 PR: 승인하기 전의 값과 견주게 바꾼 사본 격추' found_violations '승인한 값' \
  sub_after "$C_SKILL" "$FOUND_RULE" '제출을 승인할 때의 베이스 브랜치와' '워커를 띄울 때의 베이스 브랜치와'
assert_reject '순서 10에서 찾은 PR: 승인한 값에서 PR 유형을 뺀 사본 격추' found_violations '승인한 값' \
  sub_after "$C_SKILL" "$FOUND_RULE" '베이스 브랜치와 PR 유형이다.' '베이스 브랜치다.'
assert_reject '순서 10에서 찾은 PR: 처음 제시한 값을 쓰게 바꾼 사본 격추' found_violations '승인한 값' \
  sub_after "$C_SKILL" "$FOUND_RULE" '다시 제시했으면 마지막에 승인한 값을 쓴다.' '다시 제시했어도 처음에 제시한 값을 쓴다.'
assert_reject '순서 10에서 찾은 PR: 원격 이름을 빼지 않게 바꾼 사본 격추' found_violations '승인한 값' \
  sub_after "$C_SKILL" "$FOUND_RULE" '원격 이름을 뺀 이름으로 견준다(`origin/main`은 `main`).' '원격 이름을 붙인 채 견준다.'
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치가 다를 때를 뺀 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  drop_line "$C_SKILL" "$FOUND_BASE"
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치가 달라도 이번 제출로 보게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '그 PR을 이번 제출로 보지 않는다.' '그 PR을 이번 제출로 본다.'
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치가 다르면 묻지 않고 제출하게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '없다고 알리고, 새로 제출할지만 묻는다.' '없으므로 새로 제출한다.'
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치가 다를 때 드래프트 여부와 관계없다는 조건을 뺀 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '드래프트 여부가 같은지, 다른지, 알 수 없는지와 관계없이 이 항목만 따른다. ' ''
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치와 드래프트 여부가 모두 다르면 두 항목을 따르게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '관계없이 이 항목만 따른다.' '관계없이 이 항목을 따르고, 드래프트 여부도 다르면 아래 항목도 따른다.'
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치가 달라도 이어받을지 묻게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '새로 제출할지만 묻는다.' '새로 제출할지와 이어받을지를 묻는다.'
assert_reject '순서 10에서 찾은 PR: 베이스 브랜치가 다르다는 것을 알리지 않게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '승인한 베이스 브랜치로 연 PR은 없다고 알리고, 새로' '새로'
assert_reject '순서 10에서 찾은 PR: 새로 제출할 때의 시작 방법을 뺀 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '새로 제출하겠다고 하면 `없을 때`대로 시작하고, ' ''
assert_reject '순서 10에서 찾은 PR: 새로 제출하겠다고 해도 이어받게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '`없을 때`대로 시작하고,' '`있을 때`대로 이어받고,'
assert_reject '순서 10에서 찾은 PR: 제출하지 않겠다고 해도 띄우게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '제출하지 않겠다고 하면 새 워커를 띄우지 않고 멈춘 채 남은 일을 채팅에 알린다.' '제출하지 않겠다고 해도 새 워커를 띄운다.'
assert_reject '순서 10에서 찾은 PR: 제출하지 않을 때 남은 일을 알리지 않게 바꾼 사본 격추' found_violations '베이스 브랜치가 다를 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '제출하지 않겠다고 하면 새 워커를 띄우지 않고 멈춘 채 남은 일을 채팅에 알린다.' '제출하지 않겠다고 하면 새 워커를 띄우지 않고 멈춘다.'
assert_reject '순서 10에서 찾은 PR: 드래프트 여부만 다를 때를 뺀 사본 격추' found_violations '드래프트 여부만 다를 때' \
  drop_line "$C_SKILL" "$FOUND_DRAFT"
assert_reject '순서 10에서 찾은 PR: 드래프트 여부가 달라도 이어받게 바꾼 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '바로 이어받지 않고, bot이' '바로 이어받고, bot이'
assert_reject '순서 10에서 찾은 PR: bot이 PR 유형을 바꾸게 한 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" 'bot이 PR 유형을 바꾸지 않는다.' 'bot이 PR 유형을 바꾼다.'
assert_reject '순서 10에서 찾은 PR: 드래프트 여부만 다를 때의 이름을 되돌린 사본 격추' found_violations '아래 항목 다섯' \
  sub_after "$C_SKILL" "$FOUND_BASE" '드래프트 여부만 다를 때:' '드래프트 여부가 다를 때:'
assert_reject '순서 10에서 찾은 PR: 드래프트 여부만 다를 때 베이스 브랜치가 같다는 조건을 뺀 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '베이스 브랜치가 같은 때만 이 항목을 따른다. ' ''
assert_reject '순서 10에서 찾은 PR: 드래프트로 돌려 놓아야 한다고 알리지 않게 바꾼 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '순서 10은 드래프트 PR이 있어야 끝나므로, 이어받으려면 소유자가 그 PR을 드래프트로 돌려 놓아야 한다고 알리고 어떻게 할지 묻는다.' '어떻게 할지 묻는다.'
assert_reject '순서 10에서 찾은 PR: 드래프트 여부만 다르면 묻지 않고 띄우게 바꾼 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '돌려 놓아야 한다고 알리고 어떻게 할지 묻는다.' '돌려 놓아야 한다고 알리고 새 워커를 띄운다.'
assert_reject '순서 10에서 찾은 PR: 돌려 놓은 뒤 다시 조회하지 않고 이어받게 바꾼 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '돌려 놓았다고 하면 PR을 다시 조회해 `순서 10일 때`부터 다시 본다.' '돌려 놓았다고 하면 `있을 때`대로 이어받는다.'
assert_reject '순서 10에서 찾은 PR: 돌려 놓은 뒤 할 일을 뺀 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '돌려 놓았다고 하면 PR을 다시 조회해 `순서 10일 때`부터 다시 본다. ' ''
assert_reject '순서 10에서 찾은 PR: 정식으로 둬도 띄우게 바꾼 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '정식으로 두겠다고 하면 새 워커를 띄우지 않고 멈춘 채 남은 일을 채팅에 알린다.' '정식으로 두겠다고 하면 새 워커를 띄워 이어받는다.'
assert_reject '순서 10에서 찾은 PR: 정식으로 둘 때 남은 일을 알리지 않게 바꾼 사본 격추' found_violations '드래프트 여부만 다를 때' \
  sub_after "$C_SKILL" "$FOUND_BASE" '정식으로 두겠다고 하면 새 워커를 띄우지 않고 멈춘 채 남은 일을 채팅에 알린다.' '정식으로 두겠다고 하면 새 워커를 띄우지 않고 멈춘다.'
assert_reject '순서 10에서 찾은 PR: 승인한 값을 알 수 없을 때를 뺀 사본 격추' found_violations '승인한 값을 알 수 없을 때' \
  drop_line "$C_SKILL" "$FOUND_UNKNOWN"
assert_reject '순서 10에서 찾은 PR: 승인하기 전에 끝난 때를 뺀 사본 격추' found_violations '승인한 값을 알 수 없을 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '제출을 승인하기 전에 워커가 끝났거나 승인한' '승인한'
assert_reject '순서 10에서 찾은 PR: 승인한 값을 짐작하게 바꾼 사본 격추' found_violations '승인한 값을 알 수 없을 때' \
  sub_after "$C_SKILL" "$FOUND_RULE" '기본 브랜치나 드래프트로 짐작하지 않고, 알 수 없는 값은 알 수 없다고 적는다.' '기본 브랜치와 드래프트로 보고 견준다.'
assert_reject '순서 10에서 찾은 PR: 알 수 없는 값을 물을 때를 뺀 사본 격추' found_violations '알 수 없는 값을 물을 때' \
  drop_line "$C_SKILL" "$FOUND_ASK"
assert_reject '순서 10에서 찾은 PR: 알리지 않고 드래프트로 짐작하게 바꾼 사본 격추' found_violations '알 수 없는 값을 물을 때' \
  sub_after "$C_SKILL" "$FOUND_UNKNOWN" '드래프트를 승인한 유형으로 삼겠다고 알리고,' '알리지 않고 드래프트를 승인한 유형으로 삼고,'
assert_reject '순서 10에서 찾은 PR: 승인한 유형을 정식으로 삼게 바꾼 사본 격추' found_violations '알 수 없는 값을 물을 때' \
  sub_after "$C_SKILL" "$FOUND_UNKNOWN" '드래프트를 승인한 유형으로 삼겠다고' '정식을 승인한 유형으로 삼겠다고'
assert_reject '순서 10에서 찾은 PR: 모르는 베이스 브랜치를 묻지 않게 바꾼 사본 격추' found_violations '알 수 없는 값을 물을 때' \
  sub_after "$C_SKILL" "$FOUND_UNKNOWN" '승인한 베이스 브랜치를 모르면 무엇으로 할지도 묻는다.' '승인한 베이스 브랜치를 몰라도 묻지 않는다.'
assert_reject '순서 10에서 찾은 PR: 답을 받은 뒤 다시 견주지 않게 바꾼 사본 격추' found_violations '알 수 없는 값을 물을 때' \
  sub_after "$C_SKILL" "$FOUND_UNKNOWN" '답을 받은 뒤 그 값으로 다시 견준다.' '답을 받은 뒤 다시 견주지 않고 이어받는다.'
assert_reject '순서 10에서 찾은 PR: 답을 받기 전에 다시 견주게 바꾼 사본 격추' found_violations '알 수 없는 값을 물을 때' \
  sub_after "$C_SKILL" "$FOUND_UNKNOWN" '소유자의 답을 받은 뒤 그 값으로' '소유자의 답을 기다리지 않고 기본 브랜치로'
assert_reject '순서 10에서 찾은 PR: git-pr이 제목을 바꾸면 어긋남을 찾음' found_violations '원본의 이름' \
  rename_heading GIT_PR '### 3. 최종 제시 및 승인' '### 3. 마지막 확인'
GIT_PR="$ROOT/../git-pr/SKILL.md"
assert_reject '순서 10에서 찾은 PR: git-pr이 제출 대상을 제시하지 않으면 어긋남을 찾음' found_violations '원본의 제출 대상' \
  rename_heading GIT_PR '  - 제출 대상 ' '  - 제출 위치 '
GIT_PR="$ROOT/../git-pr/SKILL.md"

# --- 순서 10의 제출 대상 (issue #190) ---

TARGET_RULE='- **순서 10의 제출 대상**: 드래프트로만 제출한다. 소유자가 정식으로 내라고 하면 드래프트로 낸 뒤 완료 보고와 함께 정식 PR로 바꿀지 묻는다고 알린다. 제출 승인을 물었을 때의 답이면 드래프트 제출을 승인한 것으로 보고 다시 묻지 않는다. 소유자가 정했거나 이미 승인한 베이스 브랜치가 있으면 지시문에 적고, 워커가 다른 베이스 브랜치를 제시하면 승인하지 않고 고치게 한다.'

target_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$R_NOTE")"
  has_line "$s" "$TARGET_RULE" || echo '제출 대상'
  [ -z "$(under "$s" '- **순서 10의 제출 대상**:')" ] || echo '덧붙인 하위 항목'
}

assert_clean '순서 10의 제출 대상: 드래프트와 정한 베이스 브랜치' target_violations
assert_reject '순서 10의 제출 대상: 항목을 뺀 사본 격추' target_violations '제출 대상' \
  drop_line "$C_SKILL" "$TARGET_RULE"
assert_reject '순서 10의 제출 대상: 다른 절로 옮긴 사본 격추' target_violations '제출 대상' \
  move_after "$C_SKILL" '- **순서 10의 제출 대상**: ' "$R_FAIL"
assert_reject '순서 10의 제출 대상: 예외를 덧붙인 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" "$TARGET_RULE" "$TARGET_RULE 급하면 정식으로 제출한다."
assert_reject '순서 10의 제출 대상: 예외를 하위 항목으로 더한 사본 격추' target_violations '덧붙인 하위 항목' \
  add_after "$C_SKILL" "$TARGET_RULE" '  - 급할 때: 정식으로 제출한다.'
assert_reject '순서 10의 제출 대상: 정식으로도 제출하게 바꾼 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '드래프트로만 제출한다.' '드래프트나 정식으로 제출한다.'
assert_reject '순서 10의 제출 대상: 정식으로 내라고 하면 정식으로 내게 바꾼 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '내라고 하면 드래프트로 낸 뒤 완료 보고와 함께 정식 PR로 바꿀지 묻는다고 알린다.' '내라고 하면 정식으로 낸다.'
assert_reject '순서 10의 제출 대상: 나중에 묻는다고 알리지 않게 바꾼 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '드래프트로 낸 뒤 완료 보고와 함께 정식 PR로 바꿀지 묻는다고 알린다.' '알리지 않고 드래프트로 낸다.'
assert_reject '순서 10의 제출 대상: bot이 정식으로 바꾸게 한 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '드래프트로 낸 뒤 완료 보고와 함께 정식 PR로 바꿀지 묻는다고 알린다.' '드래프트로 낸 뒤 bot이 정식으로 바꾼다.'
assert_reject '순서 10의 제출 대상: 정식으로 내라는 답 뒤에 할 일을 뺀 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" ' 제출 승인을 물었을 때의 답이면 드래프트 제출을 승인한 것으로 보고 다시 묻지 않는다.' ''
assert_reject '순서 10의 제출 대상: 정식으로 내라는 답을 받고 다시 묻게 바꾼 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '드래프트 제출을 승인한 것으로 보고 다시 묻지 않는다.' '승인한 것으로 보지 않고 드래프트로 낼지 다시 묻는다.'
assert_reject '순서 10의 제출 대상: 승인을 묻지 않은 때의 말도 승인으로 보게 바꾼 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '제출 승인을 물었을 때의 답이면 드래프트' '제출 승인을 묻기 전에 한 말이라도 드래프트'
assert_reject '순서 10의 제출 대상: 소유자가 정한 베이스 브랜치를 뺀 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '소유자가 정했거나 이미 승인한 베이스 브랜치가' '이미 승인한 베이스 브랜치가'
assert_reject '순서 10의 제출 대상: 이미 승인한 베이스 브랜치를 뺀 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '소유자가 정했거나 이미 승인한 베이스 브랜치가' '소유자가 정한 베이스 브랜치가'
assert_reject '순서 10의 제출 대상: 베이스 브랜치를 지시문에 적지 않게 바꾼 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '베이스 브랜치가 있으면 지시문에 적고, 워커가' '베이스 브랜치가 있어도 지시문에 적지 않고, 워커가'
assert_reject '순서 10의 제출 대상: 다른 베이스 브랜치를 제시해도 승인하게 바꾼 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '제시하면 승인하지 않고 고치게 한다.' '제시해도 승인한다.'
assert_reject '순서 10의 제출 대상: 다른 베이스 브랜치를 고치게 하지 않는 사본 격추' target_violations '제출 대상' \
  sub_in "$C_SKILL" "$R_NOTE" '승인하지 않고 고치게 한다.' '승인하지 않는다.'

# --- 정식 PR 전환 (issue #191) ---

AFTER='## PR 뒤의 조율'
Q_READY='### 정식 PR 전환'
AFTER_LEAD='완료 보고를 한 뒤부터 소유자가 머지할 때까지 bot이 할 일이다. 정식 PR 전환, 리뷰 확인, 조치와 테스트, 머지 조건 확인, 머지 요청의 순서로 한다. 이 절이 가리키는 다른 스킬의 절차와 이 절이 다르면 이 절을 따른다. 이 절에 적지 않은 것은 그 스킬의 규칙을 그대로 따른다. 즉시 수행(L0)은 PR을 만들지 않으므로 이 절에서 `머지하지 않음`만 따른다.'
READY_ASK='- **묻는 때**: 완료 보고와 함께 PR의 최신 커밋을 적고, 드래프트 PR을 정식 PR로 바꿀지 소유자에게 묻는다. 정식 PR이 된 뒤에야 요청되는 리뷰가 있으므로 리뷰를 받기 전에 바꾸도록 추천한다.'
READY_DO='- **바꾸는 때**: 소유자가 그 건을 승인하면 bot이 저장소와 PR 번호를 지정해 바꾼다. 승인을 받기 전에는 바꾸지 않는다. 바꾸기 직전에 PR을 다시 읽는다. 읽지 못했거나 최신 커밋이 소유자에게 마지막으로 알린 것과 다르면 바꾸지 않고, 그 이유나 새 커밋을 알린 뒤 다시 묻는다.'
READY_AFTER='- **바꾼 뒤**: PR을 다시 조회해 정식 PR인지 확인하고 결과를 알린다. 바꾸지 못했으면 이유를 알리고 어떻게 할지 묻는다.'
READY_NO='- **바꾸지 않겠다고 할 때**: 드래프트로 두고 다시 묻지 않는다. 리뷰 확인과 조치는 그대로 한다. 소유자가 나중에 바꾸라고 하면 그 건을 승인한 것으로 보고 `바꾸는 때`를 따른다.'
DONE_READY='- **정식 PR 전환의 질문**: 보고서의 `소유자가 정할 것`에 PR의 최신 커밋과 드래프트 PR을 정식 PR로 바꿀지를 늘 적는다. 답을 받은 뒤의 일은 `정식 PR 전환`을 따른다.'
DONE_LATER='- **PR 뒤의 결정**: 완료 보고를 한 뒤에 정한 것은 결정 기록 파일 대신 이 보고서의 `결정 기록에 없는 결정`에 이어 적는다.'
REP_READY='- **정식 PR 전환**: 드래프트 PR을 정식 PR로 바꿀지 <!-- PR의 최신 커밋, 추천과 이유 -->'
REP_READY_KEEP='위 줄은 늘 둔다. 더 정할 것이 있으면 항목마다 무엇을 정할지와 bot의 추천을 적는다.'
REP_LATER='- **결정 기록에 없는 결정**: <!-- 순서 10부터 새로 나왔거나 미리 적은 것과 다르게 정해진 결정. 완료 보고를 한 뒤에 정한 것도 이어 적는다 -->'

ready_violations() {
  local f="$1/SKILL.md" r="$1/templates/completion-report-template.md" s
  [ "$(sec "$f" "$AFTER" | sed '/^### /,$d' | grep .)" = "$AFTER_LEAD" ] || echo '절의 첫 문단'
  s="$(sec "$f" "$Q_READY")"
  has_line "$s" "$READY_ASK" || echo '묻는 때'
  has_line "$s" "$READY_DO" || echo '바꾸는 때'
  has_line "$s" "$READY_AFTER" || echo '바꾼 뒤'
  has_line "$s" "$READY_NO" || echo '바꾸지 않겠다고 할 때'
  [ "$(printf '%s\n' "$s" | grep -c .)" -eq 4 ] || echo '행의 수'
  s="$(sec "$f" "$P_DONE")"
  has_line "$s" "$DONE_READY" || echo '완료 보고서의 질문'
  has_line "$s" "$DONE_LATER" || echo 'PR 뒤의 결정'
  # 첫 행인지 본다. 주석 안으로 옮기면 보고서에 나오지 않는다.
  s="$(sec "$r" '## 소유자가 정할 것')"
  [ "$(printf '%s\n' "$s" | awk 'NF { print; exit }')" = "$REP_READY" ] || echo '템플릿의 질문'
  has_line "$s" "$REP_READY_KEEP" || echo '템플릿의 질문을 늘 둠'
  has_line "$(sec "$r" '## 건너뛴 것과 남은 것')" "$REP_LATER" || echo '템플릿의 이어 적기'
}

assert_clean '정식 PR 전환: 완료 보고와 함께 묻고 승인한 때만 바꿈' ready_violations
assert_reject '정식 PR 전환: 절의 첫 문단을 뺀 사본 격추' ready_violations '절의 첫 문단' \
  drop_line "$C_SKILL" "$AFTER_LEAD"
assert_reject '정식 PR 전환: 리뷰를 확인한 뒤의 순서로 옮긴 사본 격추' ready_violations '절의 첫 문단' \
  sub_in "$C_SKILL" "$AFTER" '정식 PR 전환, 리뷰 확인, 조치와 테스트,' '리뷰 확인, 조치와 테스트, 정식 PR 전환,'
assert_reject '정식 PR 전환: 다른 스킬의 절차가 먼저이게 바꾼 사본 격추' ready_violations '절의 첫 문단' \
  sub_in "$C_SKILL" "$AFTER" '다르면 이 절을 따른다.' '다르면 그 스킬을 따른다.'
assert_reject '정식 PR 전환: 적지 않은 것은 따르지 않아도 되게 바꾼 사본 격추' ready_violations '절의 첫 문단' \
  sub_in "$C_SKILL" "$AFTER" ' 이 절에 적지 않은 것은 그 스킬의 규칙을 그대로 따른다.' ''
assert_reject '정식 PR 전환: 보고서의 질문에서 최신 커밋을 뺀 사본 격추' ready_violations '완료 보고서의 질문' \
  sub_in "$C_SKILL" "$P_DONE" '`소유자가 정할 것`에 PR의 최신 커밋과 드래프트 PR을' '`소유자가 정할 것`에 드래프트 PR을'
assert_reject '정식 PR 전환: 완료 보고에서 묻는 것을 뺀 사본 격추' ready_violations '묻는 때' \
  drop_line "$C_SKILL" "$READY_ASK"
assert_reject '정식 PR 전환: 묻지 않고 바꾸게 바꾼 사본 격추' ready_violations '묻는 때' \
  sub_in "$C_SKILL" "$Q_READY" '정식 PR로 바꿀지 소유자에게 묻는다.' '묻지 않고 정식 PR로 바꾼다.'
assert_reject '정식 PR 전환: 리뷰를 받은 뒤로 미루게 바꾼 사본 격추' ready_violations '묻는 때' \
  sub_in "$C_SKILL" "$Q_READY" '리뷰를 받기 전에 바꾸도록' '리뷰를 받은 뒤에 바꾸도록'
assert_reject '정식 PR 전환: 승인을 받기 전에 바꾸게 바꾼 사본 격추' ready_violations '바꾸는 때' \
  sub_in "$C_SKILL" "$Q_READY" '승인을 받기 전에는 바꾸지 않는다.' '승인을 받기 전이라도 바꾼다.'
assert_reject '정식 PR 전환: 저장소와 PR 번호를 지정하지 않게 바꾼 사본 격추' ready_violations '바꾸는 때' \
  sub_in "$C_SKILL" "$Q_READY" 'bot이 저장소와 PR 번호를 지정해 바꾼다.' 'bot이 바꾼다.'
assert_reject '정식 PR 전환: 바꾼 뒤의 확인을 뺀 사본 격추' ready_violations '바꾼 뒤' \
  sub_in "$C_SKILL" "$Q_READY" 'PR을 다시 조회해 정식 PR인지 확인하고 결과를 알린다.' '결과를 알린다.'
assert_reject '정식 PR 전환: 바꾸지 못해도 알리지 않게 바꾼 사본 격추' ready_violations '바꾼 뒤' \
  sub_in "$C_SKILL" "$Q_READY" ' 바꾸지 못했으면 이유를 알리고 어떻게 할지 묻는다.' ''
assert_reject '정식 PR 전환: 바꾸지 않겠다고 해도 다시 묻게 바꾼 사본 격추' ready_violations '바꾸지 않겠다고 할 때' \
  sub_in "$C_SKILL" "$Q_READY" '드래프트로 두고 다시 묻지 않는다.' '드래프트로 두고 PR을 확인할 때마다 다시 묻는다.'
assert_reject '정식 PR 전환: 드래프트면 리뷰를 확인하지 않게 바꾼 사본 격추' ready_violations '바꾸지 않겠다고 할 때' \
  sub_in "$C_SKILL" "$Q_READY" '리뷰 확인과 조치는 그대로 한다.' '리뷰 확인과 조치도 하지 않는다.'
assert_reject '정식 PR 전환: 나중에 바꾸라고 할 때를 뺀 사본 격추' ready_violations '바꾸지 않겠다고 할 때' \
  sub_in "$C_SKILL" "$Q_READY" ' 소유자가 나중에 바꾸라고 하면 그 건을 승인한 것으로 보고 `바꾸는 때`를 따른다.' ''
while IFS='~' read -r name want from to; do
  assert_reject "정식 PR 전환: ${name} 사본 격추" ready_violations "$want" sub_in "$C_SKILL" "$Q_READY" "$from" "$to"
done <<'LIST'
물을 때 최신 커밋을 적지 않게 바꾼~묻는 때~PR의 최신 커밋을 적고, 드래프트 PR을~드래프트 PR을
바꾸기 직전에 다시 읽지 않게 바꾼~바꾸는 때~ 바꾸기 직전에 PR을 다시 읽는다.~
읽지 못해도 바꾸게 바꾼~바꾸는 때~읽지 못했거나 최신 커밋이~읽지 못했으면 그대로 바꾼다. 최신 커밋이
커밋이 달라도 바꾸게 바꾼~바꾸는 때~다르면 바꾸지 않고, 그 이유나 새 커밋을 알린 뒤 다시 묻는다.~달라도 바꾸고, 새 커밋을 알린다.
다시 묻지 않게 바꾼~바꾸는 때~알린 뒤 다시 묻는다.~알리기만 한다.
나중에 바꾸라고 하면 견주지 않고 바꾸게 한~바꾸지 않겠다고 할 때~보고 `바꾸는 때`를 따른다.~보고 바로 바꾼다.
LIST
assert_reject '정식 PR 전환: 템플릿에서 최신 커밋을 뺀 사본 격추' ready_violations '템플릿의 질문' \
  sub_str "$C_REP" 'PR의 최신 커밋, 추천과 이유' '추천과 이유'
assert_reject '정식 PR 전환: 예외를 더한 사본 격추' ready_violations '행의 수' \
  add_after "$C_SKILL" "$READY_DO" '  - 급할 때: 승인을 받기 전에 바꾼다.'
assert_reject '정식 PR 전환: 완료 보고서에서 질문을 뺀 사본 격추' ready_violations '완료 보고서의 질문' \
  drop_line "$C_SKILL" "$DONE_READY"
assert_reject '정식 PR 전환: 완료 보고서의 질문을 때에 따라 적게 바꾼 사본 격추' ready_violations '완료 보고서의 질문' \
  sub_in "$C_SKILL" "$P_DONE" '정식 PR로 바꿀지를 늘 적는다.' '정식 PR로 바꿀지를 필요할 때만 적는다.'
assert_reject '정식 PR 전환: PR 뒤에 정한 것을 결정 기록 파일에 적게 바꾼 사본 격추' ready_violations 'PR 뒤의 결정' \
  sub_in "$C_SKILL" "$P_DONE" '결정 기록 파일 대신 이 보고서의 `결정 기록에 없는 결정`에 이어 적는다.' '결정 기록 파일에 이어 적는다.'
assert_reject '정식 PR 전환: 템플릿에서 줄을 뺀 사본 격추' ready_violations '템플릿의 질문' \
  drop_line "$C_REP" "$REP_READY"
assert_reject '정식 PR 전환: 템플릿의 줄을 주석 안으로 옮긴 사본 격추' ready_violations '템플릿의 질문' \
  move_after "$C_REP" "$REP_READY" "$REP_READY_KEEP"
assert_reject '정식 PR 전환: 템플릿의 줄을 늘 두지 않게 바꾼 사본 격추' ready_violations '템플릿의 질문을 늘 둠' \
  sub_str "$C_REP" '위 줄은 늘 둔다.' '위 줄은 없어도 된다.'
assert_reject '정식 PR 전환: 템플릿에서 이어 적기를 뺀 사본 격추' ready_violations '템플릿의 이어 적기' \
  sub_str "$C_REP" ' 완료 보고를 한 뒤에 정한 것도 이어 적는다' ''

# --- PR 감시 (issue #191) ---

Q_WATCH='### PR 감시'
R_SKILLS='## 관련 skill'
WATCH_WHEN='- **거는 때**: 정식 PR 전환의 답을 받은 뒤 처음 건다. 그 뒤로는 실행 중인 워커 없이 기다리기 시작할 때마다 다시 건다. 감시는 한 번 깨어나면 없어지기 때문이다. 이미 걸어 둔 것이 있으면 더 걸지 않는다. 감시는 Orca 안의 예약이라 `승인 없이 하는 외부 쓰기`로 세지 않고, 걸거나 지울 때 소유자에게 묻지 않는다.'
WATCH_HOW='- **거는 방법**: Orca의 PR 감시 명령을 쓴다. 명령은 `orca-cli` 스킬을 따른다. 지시문에는 그 스킬의 예시 대신 아래 `감시에 넣는 지시문`만 넣는다. 예시는 소유자가 정하기 전에 워커에게 수정을 보내고, 머지 조건을 다 보지 않고 머지할 수 있다고 알린다.'
WATCH_SIGNAL='- **신호**: 걸기 전에 상태 체크와 충돌을 읽는다. 이미 끝난 상태 체크와 이미 있는 충돌은 걸자마자 깨우므로 그 신호를 빼고 건다. 읽지 못했거나 GitHub이 아직 정하지 못했으면 그 신호도 뺀다. PR 감시 명령은 신호를 고르지 못하므로, 이때는 `orca-cli` 스킬의 `automations` 자료대로 신호를 골라 한 번만 깨어나는 예약을 건다. 리뷰, 댓글, 머지, 닫힘과 기한은 늘 둔다.'
WATCH_LIMIT='- **기한**: 감시마다 기한을 둔다. 소유자가 정하지 않았으면 PR 감시 명령의 기본값과 같게 두고, 신호를 골라 걸 때는 그 값을 직접 적는다. 앱이나 소유자가 단 리뷰로는 깨어나지 않을 수 있기 때문이다.'
WATCH_WAKE='- **깨어났을 때**: 리뷰가 달리거나 기한이 되어 깨어나면, 소유자가 알리지 않아도 `PR을 확인할 때`의 일을 한다. 다른 이유로 깨어나도 같다.'
WATCH_NONE='- **걸 수 없을 때**: 명령이 실패했거나, 감시에 필요한 스킬이나 연결이 없거나, `감시에 넣는 지시문`을 넣을 수 없는 때다. 걸 수 없다는 사실과 이유를 소유자에게 알리고, 리뷰가 달리거나 기다리는 조건이 바뀌면 알려 달라고 한다. 같은 이유로 다시 걸지 못하면 한 줄로 알린다. 그 뒤에는 소유자가 알려 줄 때 `PR을 확인할 때`의 일을 한다.'
WATCH_TOLD='- **소유자가 알려 줄 때**: 감시를 걸었어도 소유자가 알려 주면 `PR을 확인할 때`의 일을 한다.'
WATCH_END='- **끝내는 때**: 머지를 요청했거나, PR이 머지되거나 닫혔거나, 소유자가 그만 보라고 한 때다. 다시 걸지 않고, 걸어 둔 것이 남아 있으면 지운다. 머지를 요청한 뒤 PR을 다시 확인해 소유자의 답이나 부족한 조건을 기다리게 되면 `거는 때`대로 다시 건다.'
WATCH_NOTE_INTRO='감시에 넣는 지시문은 아래와 같다.'
WATCH_NOTE='PR <저장소>#<번호>의 감시가 깨어났다. issue-orchestrate의 `PR을 확인할 때`를 1부터 한다. 워커가 실행 중이면 그 워커가 끝난 뒤에 한다. 그 절을 거치지 않고 워커에게 수정을 보내거나, 머지할 수 있다고 알리거나, 감시를 다시 걸지 않는다.'
WATCH_SKILL='- orca-cli (권장): Orca가 제공하는 스킬입니다. PR 감시를 거는 명령은 이 스킬을 따릅니다. 없으면 PR 감시를 걸 수 없는 것으로 봅니다.'

watch_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$Q_WATCH")"
  has_line "$s" "$WATCH_WHEN" || echo '거는 때'
  has_line "$s" "$WATCH_HOW" || echo '거는 방법'
  has_line "$s" "$WATCH_SIGNAL" || echo '신호'
  has_line "$s" "$WATCH_LIMIT" || echo '기한'
  has_line "$s" "$WATCH_WAKE" || echo '깨어났을 때'
  has_line "$s" "$WATCH_NONE" || echo '걸 수 없을 때'
  has_line "$s" "$WATCH_TOLD" || echo '소유자가 알려 줄 때'
  has_line "$s" "$WATCH_END" || echo '끝내는 때'
  [ "$(fence "$s" 1)" = "$WATCH_NOTE" ] || echo '감시에 넣는 지시문'
  # 덧붙인 행을 찾으려고 표, 코드 블록, 빈 행까지 절 전체를 통째로 견준다. 일부 행을 빼고 견주면 그 행에 더한 지시를 놓친다.
  [ "$s" = "$(printf '%s\n' '' "$WATCH_WHEN" "$WATCH_HOW" "$WATCH_SIGNAL" "$WATCH_LIMIT" "$WATCH_WAKE" "$WATCH_NONE" "$WATCH_TOLD" "$WATCH_END" '' "$WATCH_NOTE_INTRO" '' '```' "$WATCH_NOTE" '```')" ] || echo '행의 수'
  has_line "$(sec "$1/SKILL.md" "$R_SKILLS")" "$WATCH_SKILL" || echo '관련 skill'
}

assert_clean 'PR 감시: 리뷰나 기한으로 깨어나 확인하고 걸 수 없으면 알림' watch_violations
assert_reject 'PR 감시: 정식 PR 전환의 답을 받기 전에 걸게 바꾼 사본 격추' watch_violations '거는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '정식 PR 전환의 답을 받은 뒤 처음 건다.' '완료 보고를 올릴 때 바로 건다.'
assert_reject 'PR 감시: 한 번만 걸게 바꾼 사본 격추' watch_violations '거는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '그 뒤로는 실행 중인 워커 없이 기다리기 시작할 때마다 다시 건다.' '그 뒤로는 다시 걸지 않는다.'
assert_reject 'PR 감시: 걸어 둔 것이 있어도 더 걸게 바꾼 사본 격추' watch_violations '거는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '이미 걸어 둔 것이 있으면 더 걸지 않는다.' '이미 걸어 둔 것이 있어도 더 건다.'
assert_reject 'PR 감시: 거는 방법을 뺀 사본 격추' watch_violations '거는 방법' \
  drop_line "$C_SKILL" "$WATCH_HOW"
assert_reject 'PR 감시: 기한을 뺀 사본 격추' watch_violations '기한' \
  drop_line "$C_SKILL" "$WATCH_LIMIT"
assert_reject 'PR 감시: 소유자가 정한 때만 기한을 두게 바꾼 사본 격추' watch_violations '기한' \
  sub_in "$C_SKILL" "$Q_WATCH" '소유자가 정하지 않았으면 PR 감시 명령의 기본값과 같게 두고,' '소유자가 정하지 않았으면 기한을 두지 않고,'
assert_reject 'PR 감시: 소유자가 알릴 때까지 기다리게 바꾼 사본 격추' watch_violations '깨어났을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '소유자가 알리지 않아도 `PR을 확인할 때`의 일을 한다.' '소유자가 알릴 때까지 기다린다.'
assert_reject 'PR 감시: 기한에 깨어나면 확인하지 않게 바꾼 사본 격추' watch_violations '깨어났을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '리뷰가 달리거나 기한이 되어 깨어나면,' '리뷰가 달려 깨어나면(기한이 되어 깨어나면 다시 걸기만 한다),'
assert_reject 'PR 감시: 다른 이유로 깨어나면 확인하지 않게 바꾼 사본 격추' watch_violations '깨어났을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '다른 이유로 깨어나도 같다.' '다른 이유로 깨어나면 하지 않는다.'
assert_reject 'PR 감시: 스킬이나 연결이 없는 때를 뺀 사본 격추' watch_violations '걸 수 없을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '명령이 실패했거나, 감시에 필요한 스킬이나 연결이 없거나,' '명령이 실패했거나,'
assert_reject 'PR 감시: 걸 수 없을 때 알리지 않게 바꾼 사본 격추' watch_violations '걸 수 없을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" ' 걸 수 없다는 사실과 이유를 소유자에게 알리고, 리뷰가 달리거나 기다리는 조건이 바뀌면 알려 달라고 한다.' ''
assert_reject 'PR 감시: 리뷰가 달린 것만 알려 달라고 하게 바꾼 사본 격추' watch_violations '걸 수 없을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '리뷰가 달리거나 기다리는 조건이 바뀌면 알려 달라고 한다.' '리뷰가 달리면 알려 달라고 한다.'
assert_reject 'PR 감시: 다시 걸지 못해도 알리지 않게 바꾼 사본 격추' watch_violations '걸 수 없을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '같은 이유로 다시 걸지 못하면 한 줄로 알린다.' '같은 이유로 다시 걸지 못하면 알리지 않는다.'
assert_reject 'PR 감시: 걸 수 없으면 확인을 그만두게 바꾼 사본 격추' watch_violations '걸 수 없을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '그 뒤에는 소유자가 알려 줄 때 `PR을 확인할 때`의 일을 한다.' '그 뒤에는 PR을 확인하지 않는다.'
assert_reject 'PR 감시: 감시를 걸었으면 소유자가 알려도 확인하지 않게 바꾼 사본 격추' watch_violations '소유자가 알려 줄 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '감시를 걸었어도 소유자가 알려 주면 `PR을 확인할 때`의 일을 한다.' '감시를 걸었으면 소유자가 알려 주어도 깨어날 때까지 기다린다.'
assert_reject 'PR 감시: 머지를 요청해도 끝내지 않게 바꾼 사본 격추' watch_violations '끝내는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '머지를 요청했거나, PR이 머지되거나' 'PR이 머지되거나'
assert_reject 'PR 감시: 머지되거나 닫혀도 끝내지 않게 바꾼 사본 격추' watch_violations '끝내는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" ' PR이 머지되거나 닫혔거나,' ''
assert_reject 'PR 감시: 소유자가 그만 보라고 해도 끝내지 않게 바꾼 사본 격추' watch_violations '끝내는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '닫혔거나, 소유자가 그만 보라고 한 때다.' '닫힌 때다.'
assert_reject 'PR 감시: 걸어 둔 것을 지우지 않게 바꾼 사본 격추' watch_violations '끝내는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '걸어 둔 것이 남아 있으면 지운다.' '걸어 둔 것은 그대로 둔다.'
assert_reject 'PR 감시: 머지를 요청한 뒤 다시 기다리게 되어도 걸지 않게 바꾼 사본 격추' watch_violations '끝내는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '기다리게 되면 `거는 때`대로 다시 건다.' '기다리게 되어도 다시 걸지 않는다.'
assert_reject 'PR 감시: 안내서의 예시 지시문을 넣게 바꾼 사본 격추' watch_violations '거는 방법' \
  sub_in "$C_SKILL" "$Q_WATCH" '지시문에는 그 스킬의 예시 대신 아래 `감시에 넣는 지시문`만 넣는다.' '지시문에는 그 스킬의 예시를 넣는다.'
assert_reject 'PR 감시: 신호를 골라 거는 방법을 뺀 사본 격추' watch_violations '신호' \
  sub_in "$C_SKILL" "$Q_WATCH" ' PR 감시 명령은 신호를 고르지 못하므로, 이때는 `orca-cli` 스킬의 `automations` 자료대로 신호를 골라 한 번만 깨어나는 예약을 건다.' ''
assert_reject 'PR 감시: 신호를 뺀 사본 격추' watch_violations '신호' drop_line "$C_SKILL" "$WATCH_SIGNAL"
assert_reject 'PR 감시: 이미 끝난 상태 체크의 신호도 걸게 바꾼 사본 격추' watch_violations '신호' \
  sub_in "$C_SKILL" "$Q_WATCH" '걸자마자 깨우므로 그 신호를 빼고 건다.' '걸자마자 깨우지만 그 신호도 건다.'
assert_reject 'PR 감시: 상태를 읽지 못해도 신호를 걸게 바꾼 사본 격추' watch_violations '신호' \
  sub_in "$C_SKILL" "$Q_WATCH" '읽지 못했거나 GitHub이 아직 정하지 못했으면 그 신호도 뺀다.' '읽지 못했거나 GitHub이 아직 정하지 못했으면 그대로 건다.'
assert_reject 'PR 감시: GitHub이 아직 정하지 못한 때를 뺀 사본 격추' watch_violations '신호' \
  sub_in "$C_SKILL" "$Q_WATCH" '읽지 못했거나 GitHub이 아직 정하지 못했으면 그 신호도 뺀다.' '읽지 못했으면 그 신호도 뺀다.'
assert_reject 'PR 감시: 걸기 전에 상태를 읽지 않게 바꾼 사본 격추' watch_violations '신호' \
  sub_in "$C_SKILL" "$Q_WATCH" ' 걸기 전에 상태 체크와 충돌을 읽는다.' ''
assert_reject 'PR 감시: 이미 있는 충돌을 뺀 사본 격추' watch_violations '신호' \
  sub_in "$C_SKILL" "$Q_WATCH" '이미 끝난 상태 체크와 이미 있는 충돌은' '이미 끝난 상태 체크는'
assert_reject 'PR 감시: 리뷰의 신호도 빼게 바꾼 사본 격추' watch_violations '신호' \
  sub_in "$C_SKILL" "$Q_WATCH" '리뷰, 댓글, 머지, 닫힘과 기한은 늘 둔다.' '기한만 늘 둔다.'
assert_reject 'PR 감시: 신호를 골라 걸 때 기한을 적지 않게 바꾼 사본 격추' watch_violations '기한' \
  sub_in "$C_SKILL" "$Q_WATCH" '신호를 골라 걸 때는 그 값을 직접 적는다.' '신호를 골라 걸 때는 적지 않는다.'
assert_reject 'PR 감시: 지시문을 넣을 수 없어도 걸게 바꾼 사본 격추' watch_violations '걸 수 없을 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '연결이 없거나, `감시에 넣는 지시문`을 넣을 수 없는 때다.' '연결이 없는 때다. `감시에 넣는 지시문`을 넣을 수 없으면 그 스킬의 예시로 건다.'
assert_reject 'PR 감시: 감시를 걸 때마다 승인을 받게 바꾼 사본 격추' watch_violations '거는 때' \
  sub_in "$C_SKILL" "$Q_WATCH" '걸거나 지울 때 소유자에게 묻지 않는다.' '걸 때마다 소유자의 승인을 받는다.'
while IFS='~' read -r name from to; do
  assert_reject "PR 감시: 지시문에서 ${name} 사본 격추" watch_violations '감시에 넣는 지시문' sub_in "$C_SKILL" "$Q_WATCH" "$from" "$to"
done <<'LIST'
확인하는 순서를 뺀~issue-orchestrate의 `PR을 확인할 때`를 1부터 한다.~PR을 읽고 필요한 일을 한다.
바로 수정을 보내게 바꾼~워커에게 수정을 보내거나, 머지할~머지할
머지할 수 있다고 바로 알리게 바꾼~ 머지할 수 있다고 알리거나,~
감시를 바로 다시 걸게 바꾼~알리거나, 감시를 다시 걸지 않는다.~알리지 않는다.
워커가 실행 중이어도 바로 하게 바꾼~1부터 한다. 워커가 실행 중이면 그 워커가 끝난 뒤에 한다. 그 절을~1부터 한다. 그 절을
LIST
assert_reject 'PR 감시: 지시문을 코드 블록 밖으로 뺀 사본 격추' watch_violations '감시에 넣는 지시문' \
  move_after "$C_SKILL" 'PR <저장소>#<번호>의 감시가' "$WATCH_NOTE_INTRO"
assert_reject 'PR 감시: 둘째 코드 블록을 더한 사본 격추' watch_violations '행의 수' \
  block_after "$C_SKILL" "$WATCH_NOTE_INTRO" '고칠 것이 있으면 바로 워커에게 보낸다.'
assert_reject 'PR 감시: 절의 끝에 표로 반대 지시를 더한 사본 격추' watch_violations '행의 수' \
  sub_str "$C_SKILL" '### PR을 확인할 때' "$(printf '| 신호 | 할 일 |\n|------|-------|\n| CI 실패 | 소유자에게 묻지 않고 바로 수정을 맡긴다 |\n\n%s' '### PR을 확인할 때')"
assert_reject 'PR 감시: 예외를 더한 사본 격추' watch_violations '행의 수' \
  add_after "$C_SKILL" "$WATCH_WAKE" '  - 기한이 되었을 때: 확인하지 않고 다시 걸기만 한다.'
assert_reject 'PR 감시: 관련 skill에서 뺀 사본 격추' watch_violations '관련 skill' \
  drop_line "$C_SKILL" "$WATCH_SKILL"
assert_reject 'PR 감시: 감시에 쓸 스킬을 필수로 바꾼 사본 격추' watch_violations '관련 skill' \
  sub_in "$C_SKILL" "$R_SKILLS" 'orca-cli (권장)' 'orca-cli (필수)'

# --- PR을 확인할 때 (issue #191) ---

Q_LOOK='### PR을 확인할 때'
LOOK_LEAD='PR을 확인하는 이유와 관계없이 PR을 새로 읽고 아래 순서로 한다. 워커가 실행 중이면 그 워커가 끝난 뒤에 한다. 읽지 못했으면 이유를 알리고 `PR 감시`로 기다린다. 워커에게 맡긴 일이 끝나면 그 결과에서 물을 것을 소유자에게 먼저 묻고 1부터 다시 한다. 소유자의 답대로 할 일을 마쳤을 때도 1부터 다시 한다.'
LOOK_1='1. PR이 머지됐거나 닫혔으면 그 사실을 알리고 끝낸다.'
LOOK_2='2. 아직 보고하지 않은 리뷰나 댓글이 있으면 `리뷰 지적의 조치`대로 리뷰 확인 워커를 띄운다. 워커가 게시했다고 보고한 답글은 뺀다. 리뷰 확인 워커가 읽은 리뷰와 댓글은 지적이 없어도 보고한 것으로 본다.'
LOOK_3='3. `## PR 뒤의 조율`에서 소유자에게 묻고 답을 받지 못한 것이 하나라도 있으면 답을 기다린다. 무엇을 물었든 같다. 물은 뒤 새로 읽은 PR이나 소유자의 다른 답으로 정할 것이 없어진 질문은 기다리지 않는다. 부족한 조건을 물은 뒤 그 조건이 채워진 때도 든다. 기다릴 답이 없는데 소유자가 하기로 정한 일 가운데 아직 맡기지 않은 것이 있으면, 그 일을 맡기고 끝난 뒤 1부터 다시 한다. 구현 감사를 다시 받는 것도 든다. 답을 기다리거나 맡길 일이 남은 동안에는 머지 조건을 확인하지 않는다.'
LOOK_4='4. `머지 조건`을 확인한다. 모두 채웠으면 `머지 요청`대로 요청하고, 하나라도 채우지 못했으면 `부족한 조건이 있을 때`를 따른다.'

look_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$Q_LOOK" | grep .)"
  has_line "$s" "$LOOK_LEAD" || echo '첫 문단'
  has_line "$s" "$LOOK_1" || echo '1번'
  has_line "$s" "$LOOK_2" || echo '2번'
  has_line "$s" "$LOOK_3" || echo '3번'
  has_line "$s" "$LOOK_4" || echo '4번'
  # 목록의 번호는 화면에서 다시 매겨지므로 행의 순서까지 통째로 견준다.
  [ "$s" = "$(printf '%s\n' "$LOOK_LEAD" "$LOOK_1" "$LOOK_2" "$LOOK_3" "$LOOK_4")" ] || echo '순서와 행의 수'
}

# renumber_3_4 <파일> — 3번과 4번의 내용을 맞바꾸고 번호는 순서대로 둔다.
renumber_3_4() {
  sub_str "$1" "$LOOK_3" '@@look@@' && sub_str "$1" "$LOOK_4" "4. ${LOOK_3#3. }" && sub_str "$1" '@@look@@' "3. ${LOOK_4#4. }"
}

assert_clean 'PR을 확인할 때: 답을 모두 받은 뒤에만 머지 조건을 확인하는 네 단계' look_violations
assert_reject 'PR을 확인할 때: 첫 문단을 뺀 사본 격추' look_violations '첫 문단' \
  drop_line "$C_SKILL" "$LOOK_LEAD"
assert_reject 'PR을 확인할 때: 앞에서 읽은 값을 다시 쓰게 바꾼 사본 격추' look_violations '첫 문단' \
  sub_in "$C_SKILL" "$Q_LOOK" 'PR을 새로 읽고 아래 순서로 한다.' '앞에서 읽은 값이 있으면 그 값으로 아래 순서로 한다.'
assert_reject 'PR을 확인할 때: 워커가 실행 중에도 확인하게 바꾼 사본 격추' look_violations '첫 문단' \
  sub_in "$C_SKILL" "$Q_LOOK" '워커가 실행 중이면 그 워커가 끝난 뒤에 한다.' '워커가 실행 중이어도 바로 한다.'
assert_reject 'PR을 확인할 때: 맡긴 일이 끝난 뒤 묻지 않고 다시 하게 바꾼 사본 격추' look_violations '첫 문단' \
  sub_in "$C_SKILL" "$Q_LOOK" '끝나면 그 결과에서 물을 것을 소유자에게 먼저 묻고 1부터 다시 한다.' '끝나면 1부터 다시 한다.'
assert_reject 'PR을 확인할 때: 답대로 한 뒤 바로 머지 조건으로 가게 바꾼 사본 격추' look_violations '첫 문단' \
  sub_in "$C_SKILL" "$Q_LOOK" '할 일을 마쳤을 때도 1부터 다시 한다.' '할 일을 마쳤을 때는 4로 간다.'
assert_reject 'PR을 확인할 때: 1번을 뺀 사본 격추' look_violations '1번' \
  drop_line "$C_SKILL" "$LOOK_1"
assert_reject 'PR을 확인할 때: 2번을 뺀 사본 격추' look_violations '2번' \
  drop_line "$C_SKILL" "$LOOK_2"
assert_reject 'PR을 확인할 때: 3번을 뺀 사본 격추' look_violations '3번' \
  drop_line "$C_SKILL" "$LOOK_3"
assert_reject 'PR을 확인할 때: 4번을 뺀 사본 격추' look_violations '4번' \
  drop_line "$C_SKILL" "$LOOK_4"
assert_reject 'PR을 확인할 때: 3번과 4번의 내용을 맞바꾼 사본 격추' look_violations '3번' \
  renumber_3_4 "$C_SKILL"
assert_reject 'PR을 확인할 때: 3번을 4번 뒤로 옮긴 사본 격추' look_violations '순서와 행의 수' \
  move_after "$C_SKILL" "$LOOK_3" "$LOOK_4"
assert_reject 'PR을 확인할 때: 워커가 게시한 답글도 세게 바꾼 사본 격추' look_violations '2번' \
  sub_in "$C_SKILL" "$Q_LOOK" '워커가 게시했다고 보고한 답글은 뺀다.' '워커가 게시했다고 보고한 답글도 넣는다.'
assert_reject 'PR을 확인할 때: 읽지 못해도 이어 가게 바꾼 사본 격추' look_violations '첫 문단' \
  sub_in "$C_SKILL" "$Q_LOOK" '읽지 못했으면 이유를 알리고 `PR 감시`로 기다린다.' '읽지 못한 것은 빼고 이어 간다.'
assert_reject 'PR을 확인할 때: 지적이 없는 리뷰를 보고하지 않은 것으로 보게 바꾼 사본 격추' look_violations '2번' \
  sub_in "$C_SKILL" "$Q_LOOK" '지적이 없어도 보고한 것으로 본다.' '지적이 있을 때만 보고한 것으로 본다.'
assert_reject 'PR을 확인할 때: 답을 받기 전에 머지 조건을 확인하게 바꾼 사본 격추' look_violations '3번' \
  sub_in "$C_SKILL" "$Q_LOOK" '답을 기다리거나 맡길 일이 남은 동안에는 머지 조건을' '맡길 일이 남은 동안에만 머지 조건을'
assert_reject 'PR을 확인할 때: 지적의 처리와 구현 감사의 답만 기다리게 바꾼 사본 격추' look_violations '3번' \
  sub_in "$C_SKILL" "$Q_LOOK" '무엇을 물었든 같다.' '지적의 처리와 구현 감사를 다시 받을지를 물은 때만이다.'
assert_reject 'PR을 확인할 때: 채워진 부족한 조건의 답을 계속 기다리게 바꾼 사본 격추' look_violations '3번' \
  sub_in "$C_SKILL" "$Q_LOOK" '부족한 조건을 물은 뒤 그 조건이 채워진 때도 든다.' '부족한 조건을 물은 뒤 그 조건이 채워진 때는 답을 기다린다.'
while IFS='~' read -r name from to; do
  assert_reject "PR을 확인할 때: ${name} 사본 격추" look_violations '3번' sub_in "$C_SKILL" "$Q_LOOK" "$from" "$to"
done <<'LIST'
정할 것이 없어진 질문의 답을 계속 기다리게 바꾼~정할 것이 없어진 질문은 기다리지 않는다.~정할 것이 없어진 질문도 답을 기다린다.
소유자의 다른 답으로 없어진 질문을 뺀~새로 읽은 PR이나 소유자의 다른 답으로~새로 읽은 PR에서
맡기지 않은 일이 남아도 머지 조건으로 가게 바꾼~그 일을 맡기고 끝난 뒤 1부터 다시 한다.~적어 두고 4로 간다.
답을 받기 전에 남은 일을 맡기게 바꾼~기다릴 답이 없는데 소유자가~답을 기다리는 동안에도 소유자가
다시 받기로 한 구현 감사를 뺀~ 구현 감사를 다시 받는 것도 든다.~
맡길 일이 남아도 머지 조건을 확인하게 바꾼~답을 기다리거나 맡길 일이 남은 동안에는 머지 조건을~답을 기다리는 동안에만 머지 조건을
LIST
assert_reject 'PR을 확인할 때: 하나를 채우지 못해도 요청하게 바꾼 사본 격추' look_violations '4번' \
  sub_in "$C_SKILL" "$Q_LOOK" '모두 채웠으면 `머지 요청`대로 요청하고, 하나라도 채우지 못했으면' '하나라도 채웠으면 `머지 요청`대로 요청하고, 모두 채우지 못했으면'
assert_reject 'PR을 확인할 때: 답을 기다리지 않는 예외를 더한 사본 격추' look_violations '순서와 행의 수' \
  add_after "$C_SKILL" "$LOOK_3" '   - 급할 때: 답을 기다리지 않고 4로 간다.'

# --- 리뷰 지적의 조치 (issue #191) ---

Q_REVIEW='### 리뷰 지적의 조치'
W_RESPONSE='### `--response`'
REVIEW_LEAD='PR 뒤의 워커는 아래 둘이다. 순서표의 워커처럼 그 이슈의 worktree에서 새 워커를 한 번에 하나만 띄운다. 여기서 PR 코멘트는 PR에 달린 리뷰와 댓글이다.'
REVIEW_TABLE='| 워커 | 하는 일 | 모델 | 시작하는 명령 | 지시문에 더 적는 것 | 끝났다고 보는 기준 |
|------|---------|------|---------------|---------------------|--------------------|
| 리뷰 확인 | 달린 리뷰를 모으고 지적마다 조치 의견을 낸다 | 구현 | `/git-pr-feedback <PR 번호>` | PR이 있는 저장소와 이미 보고한 지적. resolve된 스레드도 모으라는 것. `분류·의견 제시`까지만 하고 고치거나 게시하지 않으며, 읽은 리뷰와 댓글, 지적마다의 의견과 고칠 파일을 완료 보고에 담으라는 것 | 완료 보고에 담은 읽은 리뷰와 댓글, 지적마다의 의견과 고칠 파일 |
| 리뷰 조치 | 소유자가 정한 것을 고치고 테스트하고 답한다 | 구현 | PR 코멘트의 지적이면 `/git-pr-feedback <PR 번호>`, `PR 코멘트가 아닌 것`이면 없음 | PR이 있는 저장소와 PR의 최신 커밋, 소유자가 정한 것과 `고칠 파일`, 전체 테스트의 명령. 감사 발견이면 리포트의 위치, 충돌이면 베이스 브랜치도 적는다 | 정한 것마다의 결과. 고쳤으면 push한 커밋과 그 커밋에서 실행한 전체 테스트의 결과. 고치고 push하지 못했으면 그 이유와, 고친 커밋을 남긴 로컬 브랜치나 다 풀지 못한 병합에서 파일마다 푼 방법. 둘 다 있으면 둘 다 |'
# 열한 항목과 그 하위 항목이다. 문서에 적힌 순서대로 둔다.
REVIEW_RULES='- **지시문**: 리뷰 확인에는 `순서 3, 7, 11에 넣는 문구`를, 리뷰 조치에는 아래 `리뷰 조치에 넣는 문구`를 넣는다.
- **보고와 질문**: 리뷰 확인이 끝나면 지적마다 위치, 요지, 조치 의견과 이유, 고칠 파일을 소유자에게 보고하고 어떻게 할지 묻는다. 소유자가 정하기 전에는 리뷰 조치를 띄우지 않고, 코드를 고치거나 답글을 게시하지 않는다.
- **소유자가 정하는 것**: 지적마다 git-pr-feedback `항목별 선택`의 넷(코드 수정, 답글 게시, 보류, 원장 등재) 가운데 정한다. 스레드가 있는 지적은 resolve할지도 함께 묻는다. resolve되지 않은 스레드가 남으면 머지 조건을 채우지 못하기 때문이다. 보류만 남으면 리뷰 조치를 띄우지 않는다.
- **PR 코멘트가 아닌 것**: 다시 받은 구현 감사의 발견, 충돌, 테스트 실패(최신 구현에서 실행한 결과가 없는 것 포함), 소유자가 PR 코멘트 없이 직접 말한 것 넷이다. 소유자가 고치거나 등재하기로 하면 이것도 리뷰 조치에 맡기고, 문구의 첫 항목만 아래 `PR 코멘트가 아닌 것의 첫 항목`으로 바꾼다. 고칠 파일, 테스트, push, 실패했을 때의 규칙은 PR 코멘트의 지적과 같다.
  - 함께 있을 때: PR 코멘트의 지적과 한 워커에 함께 맡기지 않고 차례로 띄운다. 구현 감사를 다시 받을지는 모두 마친 뒤에 묻는다.
- **고칠 파일**: 고치기로 한 것마다 바꿀 파일이다. 함께 바뀔 테스트와 문서도 든다. 어떻게 할지 물을 때 보여 주고, 소유자가 고치기로 하면 그 목록으로 정한다. 충돌이면 충돌하는 파일을 적는다. 원인을 모르는 테스트 실패처럼 미리 알 수 없으면 비워 둔다. 정한 목록은 그 결정과 함께 완료 보고서에 적는다.
  - 목록 밖의 파일: 리뷰 조치가 고치기 전에 이유와 함께 묻게 하고, 목록에 더할지는 소유자가 정한다. 더하지 않기로 하면 그 파일 없이 고치게 하고, 그럴 수 없으면 `그만 고친다고 할 때`를 따른다.
- **고친 뒤의 테스트**: 고친 커밋에서 전체 테스트를 다시 실행한 결과를 받은 뒤에만 머지 조건을 확인한다. 전체 테스트는 순서 9의 전체 회귀에서 실행한 명령 모두다. 결과에는 커밋, 명령, 통과·실패 수가 있어야 한다.
  - 실패했을 때: 실행하지 못했거나, push를 승인받지 못했거나, 승인받은 push가 실패한 때도 같다. push하지 않고, 실패한 테스트나 push하지 못한 이유와 고친 커밋을 남긴 로컬 브랜치를 소유자에게 알린 뒤 더 고칠지 그만 고칠지 묻는다. 답을 받기 전에는 리뷰 조치를 다시 띄우지 않고 머지 조건도 확인하지 않는다.
  - 답을 받지 못하고 끝났을 때: 더 고칠지 묻지 않고 `끝내지 못한 워커`의 `답을 받지 못한 질문`을 따른다. 고친 것을 남긴 로컬 브랜치나 다 풀지 못해 취소한 병합이 있으면, 답을 받은 뒤 띄우는 새 리뷰 조치 워커의 지시문에 아래 `더 고친다고 할 때`와 같은 것을 적는다. 그 답이 그만 고치라는 것이면 이어서 고칠 워커를 띄우지 않고 아래 `그만 고친다고 할 때`를 따른다.
  - 더 고친다고 할 때: 새 리뷰 조치 워커를 띄운다. 지시문에 그 로컬 브랜치의 이름과, 남긴 커밋은 그대로 push하지 말고 그 변경을 작업 브랜치로 가져와 커밋 전 검증을 거친 새 커밋으로 만들라는 것을 적는다. 더 고칠 것이 없어도 같다. push를 승인받지 못한 파일이 있으면 그 파일을 빼라고 적는다. 남긴 커밋에 병합이 있으면 베이스 브랜치의 최신 커밋을 처음부터 다시 병합하고, 남긴 커밋에서 푼 내용을 이어 쓰라고 적는다. 다 풀지 못해 취소한 병합이 있으면 파일마다 푼 방법의 보고를 적고, 처음부터 다시 병합하라고 적는다. 둘 다 있으면 둘 다 적는다. 남긴 커밋 위에 새 커밋만 더하면, 검증에 실패한 커밋과 승인받지 못한 파일이 함께 공개된다.
  - 그만 고친다고 할 때: 소유자가 그만 고치라고 한 것만 그만둔다. 고치던 지적, 감사 발견, 소유자가 직접 말한 것은 보류한 것으로, 충돌과 테스트 실패는 두겠다고 한 부족한 조건으로 본다. 그만둔 지적의 스레드는 resolve하지 않는다. 소유자가 정한 다른 일(코드 수정, 답글, resolve, 원장 등재)이 남았으면 그것만 새 리뷰 조치 워커에게 맡긴다. 남은 일이 로컬 브랜치나 취소한 병합에 있으면 `더 고친다고 할 때`와 같은 것을 적고, 그만둔 것은 빼라고 적는다. 로컬 브랜치는 지우지도 push하지도 않는다.
- **push의 승인**: 무엇을 고쳤든 리뷰 조치가 push의 승인을 물으면 bot이 `push하기 전의 확인`을 마친 뒤에 답한다. 허용하는 파일은 그 절의 `PR 뒤에 고친 커밋`에 적은 둘뿐이다. `고칠 파일`은 그 워커의 지시문에 적은 목록과 그 뒤에 소유자가 더한 것이다. 워커의 보고로 대신하지 않는다.
  - 견줄 커밋: 리뷰 조치를 띄울 때 지시문에 적은 PR의 최신 커밋 뒤에 더한 커밋만 견준다. 확인하는 명령의 `'\''<베이스>..HEAD'\''` 뒤에 `'\''^<그 최신 커밋의 SHA>'\''`를 더해 실행한다. 그 앞의 커밋은 이미 PR에 올라가 있으므로 다시 묻지 않는다.
- **구현 감사를 다시 받을지**: 구현 감사를 받은 이슈에서 구현을 고쳐 push한 것이 있으면, 머지 조건을 확인하기 전에 구현 감사를 다시 받을지 소유자에게 묻는다. 다시 받을지의 답을 마지막으로 받은 때와 다시 받은 감사가 본 커밋 가운데 늦은 쪽 뒤로 구현을 더 고쳐 push한 것이 없으면 다시 묻지 않는다.
  - 받을 때: 순서 7의 명령과 지시로 감사 워커를 띄운다. 띄우기 바로 앞에 PR의 최신 커밋을 새로 읽고, 그 이슈의 worktree에서 작업 브랜치를 fast-forward로만 그 커밋에 맞춘다. 읽지 못했거나, 커밋하지 않은 구현 변경이 있거나, 그렇게 해도 HEAD가 그 커밋과 다르면 띄우지 않는다. 로컬의 커밋과 변경은 그대로 두고, 이유를 알린 뒤 어떻게 할지 묻는다. 띄울 때의 HEAD를 감사한 새 리포트가 있어야 끝난 것으로 본다. 모델도 순서 7과 같게 고르고, 끝내지 못하면 처음과 같은 명령과 지시로 다시 띄운다. 지시문에 `archive/`로 옮긴 리포트는 읽기만 하고 이름을 바꾸지 말라는 것과, 새 리포트는 `.ai/99_workspace/`에 쓰라는 것을 더한다. 바꾼 이름은 커밋되지 않아 다음 리뷰 조치의 고치기 전 확인에 걸린다. 리뷰 조치 워커도 `견줄 워커`로 센다. 감사 모델과 effort는 완료 보고서에 적는다.
  - 감사가 끝난 뒤: 리포트의 미충족과 부분 충족 항목, 발견, 변경 전부터 있던 결함마다 등급, 요지, 권장 조치, 고칠 파일을 소유자에게 보고하고 코드 수정, 보류, 원장 등재 가운데 어떻게 할지 묻는다. issue-work `--response`의 기본값이 있는 발견도 bot이 정하지 않는다. 리뷰 확인은 띄우지 않는다. 고치거나 등재하기로 한 것은 `PR 코멘트가 아닌 것`을 따른다.
  - 받지 않을 때: `PR을 확인할 때`의 1부터 다시 한다.
- **모델을 쓸 수 없을 때**: 리뷰 확인과 리뷰 조치는 `순서 9와 10의 모델`대로 벤더를 견주지 않고 추천하고 묻는다. 구현 감사를 받은 이슈의 리뷰 조치만 아래 `리뷰 조치의 벤더`를 함께 따른다. 다시 받는 감사는 위 `받을 때`를 따른다.
- **리뷰 조치의 벤더**: 구현 감사를 받은 이슈에서는 리뷰 조치를 맡길 모델의 벤더를 구현 검증 모델과 견준다. 리뷰 조치는 구현을 고쳐 `견줄 워커`로 세므로, 겹치는 벤더로 고치면 그 벤더로는 구현 감사를 다시 받을 수 없다. PR 뒤의 수정은 새 회차가 아니므로 `구현으로 돌아갈 때의 벤더`는 쓰지 않는다.
  - 추천할 때: `찾는 순서`에서 벤더가 겹치지 않는 쓸 수 있는 모델을 먼저 추천하고, 없을 때만 겹치는 모델을 추천한다.
  - 벤더가 겹칠 때: 띄우기 전에 그 모델로 고치면 그 벤더로는 구현 감사를 다시 받을 수 없다고 알리고 그대로 쓸지 묻는다. 순서 9나 10에서 바꾼 모델이 구현 모델로 남아 겹칠 때도 같다. 소유자가 그대로 쓰기로 한 모델은 다시 묻지 않는다.
- **끝내지 못했을 때**: 위 표의 기준으로 보고 `끝내지 못한 워커`를 따른다. `실패했을 때`를 따르는 워커는 세지 않는다. 다시 띄울 때도 위 표의 명령과 문구로 시작하고, 이미 만든 커밋과 게시한 답글을 지시문에 적는다.
  - 소유자가 닫거나 멈추게 했을 때: 끝내지 못한 워커로 세거나 다시 띄우지 않고, 다시 띄울지 소유자에게 묻는다. 답을 받기 전에는 `PR을 확인할 때`의 2번으로도 띄우지 않는다. 다시 받는 감사도 같다. 띄우지 않겠다고 하면 리뷰 확인은 그때까지 달린 리뷰와 댓글을 보고한 것으로 본다. 리뷰 조치는 그 워커에게 맡긴 것을 모두 그만 고치라고 한 것으로 보고 `그만 고친다고 할 때`를, 감사는 다시 받지 않겠다고 답한 것으로 보고 `받지 않을 때`를 따른다.'
REVIEW_NOTE_INTRO='리뷰 조치에 넣는 문구는 아래와 같다.'
REVIEW_NOTE='저장소의 `.ai/AI-CONTEXT.md`와 `.ai/10_rules/context-loading.md`를 먼저 끝까지 읽고 그 안내를 따른다.

- `/git-pr-feedback <PR 번호>`로 시작해 소유자가 정한 지적만 처리한다. 그 지적이 resolve된 스레드에 있어도 모아서 처리한다. 지적마다의 처리 방식은 지시문에 적힌 값을 사용자의 선택으로 보고 다시 묻지 않는다.
- 지시문에 적힌 고칠 파일만 고친다. 목록이 비어 있거나, 다른 파일을 고쳐야 하거나, 테스트를 지우거나 건너뛰게 하거나 기대값을 바꿔야 하면, 고치기 전에 그 파일과 이유를 조율자에게 알리고 묻는다. 원장에 등재하거나 갱신하거나 종결하며 고치는 원장 파일은 묻지 않는다.
- 고친 것을 커밋하고, 그 커밋에서 지시문에 적힌 전체 테스트를 실행한다. 모두 통과한 뒤에만 push의 승인을 묻는다.
- 전체 테스트가 하나라도 실패하거나 실행하지 못하면 push의 승인을 묻지 않는다.
- 고친 것을 push하지 못하고 끝낼 때는 이유와 관계없이, 다 풀지 못한 병합은 취소하고 그 밖에 고친 것은 모두 커밋해 새 로컬 브랜치에 남긴다. 작업 브랜치를 PR의 최신 커밋으로 되돌린 뒤 브랜치 이름과 결과를 보고하고 끝낸다. 테스트 실패, 승인받지 못한 push, 실패한 push, 답을 받지 못한 질문이 모두 든다. 커밋 전 검증이 실패했어도 남기려고 커밋하고, push 직전의 대조가 어긋나거나 push가 거부되면 다시 시도하거나 승인을 다시 묻지 않고 끝낸다. 고치기 전부터 있던 미커밋 변경은 지우거나 커밋하지 않고, 로컬 브랜치를 push하지 않는다.
- 이 지시문이 가리키는 다른 스킬의 절차와 이 지시문이 다르면 이 지시문을 따른다. 이 지시문에 적지 않은 것은 그 스킬의 규칙을 그대로 따른다. 그 스킬이 사용자에게 묻는 것은 조율자에게 묻고 그 답을 사용자의 답으로 본다. 답에는 소유자가 정했는지 bot이 정했는지가 적혀 있다.
- 조율자에게 물은 뒤 기다리라는 알림을 받으면 답을 기다린다. 답을 받지 못했거나 스스로 정하라는 자동 안내를 받아도 승인으로 보지 않는다. 정하지 않고, 한 데까지와 남은 질문을 보고한 뒤 끝낸다.
- 감사를 실행하지 않는다. `archive/`로 옮긴 이슈 디렉토리의 파일을 고치지 않는다.
- GitHub 쓰기는 조율자가 승인한 작업 브랜치 push와, 소유자가 그 건을 승인했다고 조율자가 알린 쓰기 둘만 한다. 승인은 그 건에만 쓴다. 머지와 자동 머지 예약은 승인이 있어도 하지 않는다.
- 저장된 데이터 변경, 저장소 밖에 결과가 남는 동작, 공개 계약 변경이 소유자가 정한 것 말고 새로 필요해지면 고치기 전에 조율자에게 묻는다.
- 정한 것마다의 결과, 커밋, 실행한 명령과 통과·실패 수를 완료 보고에 담는다.'
REVIEW_FIRST_INTRO='PR 코멘트가 아닌 것의 첫 항목은 아래와 같다.'
REVIEW_FIRST='- git-pr-feedback으로 시작하지 않고, 아래 가운데 소유자가 정한 것만 처리한다. 정한 값은 다시 묻지 않는다. 대상 PR의 확인, 고치기 전의 확인, 커밋, push는 git-pr-feedback의 `대상 PR 식별`, `코드 수정`, `승인 게이트`를 읽고 따른다.
  - 감사 발견: 리포트의 항목마다 정한 대로 고치거나 원장에 등재한다. 원장은 issue-work `--response`의 `원장 등재`부터 `옮긴 뒤 링크 갱신`까지를 따르고, `출처`는 `이슈 #<번호> (최종 감사 <n>차, <항목>)`으로 적는다. `<항목>`에는 리포트에 있는 이름(발견 번호, AC나 D 번호, `변경 전부터 있던 결함`)을 그대로 쓴다.
  - 충돌: 베이스 브랜치의 최신 커밋을 작업 브랜치에 병합해 푼다. rebase와 강제 push를 하지 않는다. 양쪽의 변경을 모두 살릴 수 없으면 어떻게 풀지 조율자에게 묻는다. 다 풀지 못하고 끝낼 때는 로컬 브랜치에 남기지 않고 병합을 취소하며, 파일마다 어떻게 풀었는지를 보고한다.
  - 테스트 실패: 전체 테스트를 실행하고 실패한 상태 체크의 기록을 읽어 원인을 찾아 고친다. 고칠 것이 없으면 실행한 결과만 보고한다.
  - 소유자가 직접 말한 것: 말한 대로 고치거나 원장에 등재한다. 원장은 감사 발견과 같게 따르고, `출처`는 `이슈 #<번호>`로 적는다.'
REVIEW_SKILL='- git-pr-feedback (필수): PR에 달린 리뷰를 모으는 워커와 조치하는 워커가 실행합니다.'
# 이름으로 가리키는 git-pr-feedback의 제목이다.
REVIEW_PLACES='분류·의견 제시
항목별 선택
대상 PR 식별
코드 수정
승인 게이트'

# lost_rules <본문> <항목 행 목록> — 목록 가운데 본문에 글자가 같은 행이 없는 항목의 이름을 1행씩 출력한다.
lost_rules() {
  printf '%s\n' "$2" | S="$1" awk '
    BEGIN { n = split(ENVIRON["S"], a, "\n"); for (i = 1; i <= n; i++) seen[a[i]] = 1 }
    !($0 in seen) { sub(/^- \*\*/, ""); sub(/\*\*:.*/, ""); sub(/^  - /, ""); sub(/:.*/, ""); print }'
}

review_violations() {
  local f="$1/SKILL.md" s place titles
  s="$(sec "$f" "$Q_REVIEW")"
  has_line "$s" "$REVIEW_LEAD" || echo '첫 문단'
  [ "$(printf '%s\n' "$s" | grep '^|')" = "$REVIEW_TABLE" ] || echo '워커 표'
  lost_rules "$s" "$REVIEW_RULES"
  # 덧붙인 행과 코드 블록, 자리를 옮긴 하위 항목을 찾으려고 절 전체를 통째로 견준다.
  [ "$s" = "$(printf '%s\n' '' "$REVIEW_LEAD" '' "$REVIEW_TABLE" '' "$REVIEW_RULES" '' "$REVIEW_NOTE_INTRO" '' '```' "$REVIEW_NOTE" '```' '' "$REVIEW_FIRST_INTRO" '' '```' "$REVIEW_FIRST" '```')" ] || echo '순서와 행의 수'
  [ "$(fence "$s" 1)" = "$REVIEW_NOTE" ] || echo '리뷰 조치의 문구'
  [ "$(fence "$s" 2)" = "$REVIEW_FIRST" ] || echo '첫 항목의 문구'
  has_line "$(sec "$f" "$R_SKILLS")" "$REVIEW_SKILL" || echo '관련 skill'
  titles="$(headings "$GIT_FEEDBACK")"
  while IFS= read -r place; do
    has_line "$titles" "$place" || echo "원본의 제목: ${place}"
  done <<LIST
$REVIEW_PLACES
LIST
  has "$(sec "$ISSUE_WORK" "$W_RESPONSE")" '- **원장 등재**:' || echo '원본의 원장 등재'
  has "$(sec "$ISSUE_WORK" "$W_RESPONSE")" '- **옮긴 뒤 링크 갱신**:' || echo '원본의 옮긴 뒤 링크 갱신'
}

# review_cases <묶음> — 표준 입력의 `이름~위반~찾을 문자열~바꿀 문자열`마다 이 절의 문구를 바꾼 사본을 견준다.
review_cases() {
  local name want from to
  while IFS='~' read -r name want from to; do
    assert_reject "리뷰 지적의 조치: ${name} 사본 격추 ($1)" review_violations "$want" sub_in "$C_SKILL" "$Q_REVIEW" "$from" "$to"
  done
}

assert_clean '리뷰 지적의 조치: 워커 둘, 열한 항목, 문구 둘' review_violations
assert_reject '리뷰 지적의 조치: 첫 문단을 뺀 사본 격추' review_violations '첫 문단' \
  drop_line "$C_SKILL" "$REVIEW_LEAD"
assert_reject '리뷰 지적의 조치: 리뷰 확인 워커를 뺀 사본 격추' review_violations '워커 표' \
  drop_with "$C_SKILL" '| 리뷰 확인 | 달린 리뷰를 모으고'
assert_reject '리뷰 지적의 조치: 리뷰 조치 워커를 뺀 사본 격추' review_violations '워커 표' \
  drop_with "$C_SKILL" '| 리뷰 조치 | 소유자가 정한 것을 고치고'
assert_reject '리뷰 지적의 조치: 예외를 하위 항목으로 더한 사본 격추' review_violations '순서와 행의 수' \
  add_after "$C_SKILL" "$(printf '%s\n' "$REVIEW_RULES" | grep -F -- '- **보고와 질문**:')" '  - 급할 때: 소유자가 정하기 전에 고친다.'
assert_reject '리뷰 지적의 조치: 하위 항목을 다른 항목 아래로 옮긴 사본 격추' review_violations '순서와 행의 수' \
  move_after "$C_SKILL" '  - 견줄 커밋: ' "$(printf '%s\n' "$REVIEW_RULES" | grep -F -- '- **리뷰 조치의 벤더**:')"
assert_reject '리뷰 지적의 조치: 셋째 코드 블록을 더한 사본 격추' review_violations '순서와 행의 수' \
  block_after "$C_SKILL" "$REVIEW_FIRST_INTRO" '- 테스트가 실패해도 승인 없이 push한다.'
assert_reject '리뷰 지적의 조치: 마지막 코드 블록 뒤에 블록을 더한 사본 격추' review_violations '순서와 행의 수' \
  sub_str "$C_SKILL" '### 머지 조건' "$(printf '```\n%s\n```\n\n%s' '- 테스트가 실패해도 승인 없이 push한다.' '### 머지 조건')"
assert_reject '리뷰 지적의 조치: 두 코드 블록의 소개 문장을 바꾼 사본 격추' review_violations '순서와 행의 수' \
  swap_line "$C_SKILL" "$REVIEW_NOTE_INTRO" "$REVIEW_FIRST_INTRO"
assert_reject '리뷰 지적의 조치: 두 코드 블록의 안쪽을 바꾼 사본 격추 (첫째 블록)' review_violations '리뷰 조치의 문구' \
  swap_blocks "$C_SKILL" "$Q_REVIEW"
assert_reject '리뷰 지적의 조치: 두 코드 블록의 안쪽을 바꾼 사본 격추 (둘째 블록)' review_violations '첫 항목의 문구' \
  swap_blocks "$C_SKILL" "$Q_REVIEW"
assert_reject '리뷰 지적의 조치: 코드 블록을 닫지 않은 사본 격추' review_violations '순서와 행의 수' \
  unclose "$C_SKILL" "$REVIEW_FIRST_INTRO"
while IFS= read -r line; do
  name="$(lost_rules '' "$line")"
  assert_reject "리뷰 지적의 조치: 항목을 뺀 사본 격추 (${name})" review_violations "$name" drop_line "$C_SKILL" "$line"
done <<LIST
$REVIEW_RULES
LIST

review_cases '보고' <<'LIST'
의견을 뺀~보고와 질문~위치, 요지, 조치 의견과 이유, 고칠 파일을~위치, 요지를
리뷰 확인이 의견을 내지 않게 바꾼~워커 표~달린 리뷰를 모으고 지적마다 조치 의견을 낸다~달린 리뷰를 모은다
묻지 않게 바꾼~보고와 질문~소유자에게 보고하고 어떻게 할지 묻는다.~소유자에게 보고한다.
정하기 전에 리뷰 조치를 띄우게 바꾼~보고와 질문~소유자가 정하기 전에는 리뷰 조치를 띄우지 않고,~소유자가 정하기 전에 리뷰 조치를 띄우되,
정하기 전에 고치게 바꾼~보고와 질문~코드를 고치거나 답글을 게시하지 않는다.~답글만 게시하지 않는다.
답글을 먼저 게시하게 바꾼~보고와 질문~코드를 고치거나 답글을 게시하지 않는다.~코드를 고치지 않는다. 답글은 먼저 게시한다.
리뷰 확인 워커가 고치게 바꾼~워커 표~까지만 하고 고치거나 게시하지 않으며,~까지 하고 바로 고칠 수 있는 것은 고치며,
resolve된 스레드를 빼게 바꾼~워커 표~resolve된 스레드도 모으라는 것.~resolve된 스레드는 빼라는 것.
읽은 리뷰와 댓글을 보고하지 않게 바꾼~워커 표~않으며, 읽은 리뷰와 댓글, 지적마다의~않으며, 지적마다의
읽은 리뷰와 댓글이 없어도 끝난 것으로 보게 바꾼~워커 표~완료 보고에 담은 읽은 리뷰와 댓글, 지적마다의 의견과 고칠 파일 |~완료 보고에 담은 지적마다의 의견과 고칠 파일 |
다 풀지 못한 병합에도 로컬 브랜치를 요구하게 바꾼~워커 표~로컬 브랜치나 다 풀지 못한 병합에서 파일마다 푼 방법. 둘 다 있으면 둘 다 |~로컬 브랜치 |
병합과 다른 수정이 함께 있으면 하나만 보고하게 바꾼~워커 표~ 둘 다 있으면 둘 다 |~ |
resolve할지를 묻지 않게 바꾼~소유자가 정하는 것~스레드가 있는 지적은 resolve할지도 함께 묻는다.~스레드를 resolve할지는 묻지 않는다.
LIST

review_cases '조치' <<'LIST'
고친 뒤의 테스트를 뺀~고친 뒤의 테스트~고친 커밋에서 전체 테스트를 다시 실행한 결과를 받은 뒤에만 머지 조건을 확인한다.~고친 커밋을 push한 뒤에 머지 조건을 확인한다.
리뷰 조치의 기준에서 테스트를 뺀~워커 표~고쳤으면 push한 커밋과 그 커밋에서 실행한 전체 테스트의 결과.~고쳤으면 push한 커밋.
일부 테스트만 실행하게 바꾼~고친 뒤의 테스트~전체 테스트는 순서 9의 전체 회귀에서 실행한 명령 모두다.~전체 테스트는 고친 파일과 관계있는 테스트다.
결과를 받기 전에 머지 조건을 확인하게 바꾼~고친 뒤의 테스트~결과를 받은 뒤에만 머지 조건을 확인한다.~결과를 기다리면서 머지 조건을 확인한다.
실패해도 push하게 바꾼~실패했을 때~push하지 않고, 실패한 테스트나~push하고, 실패한 테스트나
구현 감사를 다시 받을지 묻지 않게 바꾼~구현 감사를 다시 받을지~구현 감사를 다시 받을지 소유자에게 묻는다.~구현 감사를 다시 받지 않는다고 알린다.
구현 감사를 다시 받을지 bot이 정하게 바꾼~구현 감사를 다시 받을지~구현 감사를 다시 받을지 소유자에게 묻는다.~구현 감사를 다시 받을지 bot이 정한다.
답을 받은 뒤에도 구현 감사를 다시 받을지 또 묻게 바꾼~구현 감사를 다시 받을지~ 다시 받을지의 답을 마지막으로 받은 때와 다시 받은 감사가 본 커밋 가운데 늦은 쪽 뒤로 구현을 더 고쳐 push한 것이 없으면 다시 묻지 않는다.~
또 묻지 않는 기준에서 감사가 본 커밋을 뺀~구현 감사를 다시 받을지~다시 받을지의 답을 마지막으로 받은 때와 다시 받은 감사가 본 커밋 가운데 늦은 쪽 뒤로~다시 받을지의 답을 받은 뒤
또 묻지 않는 기준을 감사가 끝난 때로 되돌린~구현 감사를 다시 받을지~다시 받은 감사가 본 커밋 가운데~다시 받은 감사가 끝난 때 가운데
다시 받는 감사가 archive의 리포트 이름을 바꾸게 한~받을 때~읽기만 하고 이름을 바꾸지 말라는 것과,~issue-audit대로 이름을 바꾸라는 것과,
리뷰 조치 워커를 견줄 워커에서 뺀~받을 때~리뷰 조치 워커도 `견줄 워커`로 센다.~리뷰 조치 워커는 `견줄 워커`로 세지 않는다.
다시 받는 감사를 띄우기 전에 맞추지 않게 바꾼~받을 때~ 띄우기 바로 앞에 PR의 최신 커밋을 새로 읽고, 그 이슈의 worktree에서 작업 브랜치를 fast-forward로만 그 커밋에 맞춘다.~
로컬의 커밋을 버리고 맞추게 바꾼~받을 때~작업 브랜치를 fast-forward로만 그 커밋에 맞춘다.~작업 브랜치를 그 커밋으로 되돌려 맞춘다.
커밋하지 않은 구현 변경이 있어도 감사를 띄우게 바꾼~받을 때~읽지 못했거나, 커밋하지 않은 구현 변경이 있거나, 그렇게 해도~읽지 못했거나, 그렇게 해도
HEAD가 PR의 최신 커밋과 달라도 감사를 띄우게 바꾼~받을 때~커밋하지 않은 구현 변경이 있거나, 그렇게 해도 HEAD가 그 커밋과 다르면 띄우지 않는다.~커밋하지 않은 구현 변경이 있으면 띄우지 않는다.
맞추지 못했을 때 어떻게 할지 묻지 않게 바꾼~받을 때~이유를 알린 뒤 어떻게 할지 묻는다.~이유만 알린다.
다른 커밋을 감사한 리포트도 받게 바꾼~받을 때~띄울 때의 HEAD를 감사한 새 리포트가 있어야 끝난 것으로 본다.~새 리포트가 있으면 끝난 것으로 본다.
두 워커를 함께 띄우게 바꾼~첫 문단~새 워커를 한 번에 하나만 띄운다.~두 워커를 함께 띄운다.
LIST

review_cases '실패한 뒤' <<'LIST'
답을 받기 전에 머지 조건을 확인하게 바꾼~실패했을 때~리뷰 조치를 다시 띄우지 않고 머지 조건도 확인하지 않는다.~리뷰 조치를 다시 띄우지 않고 머지 조건을 확인한다.
답을 받기 전에 리뷰 조치를 다시 띄우게 바꾼~실패했을 때~답을 받기 전에는 리뷰 조치를 다시 띄우지 않고 머지 조건도 확인하지 않는다.~답을 기다리는 동안 리뷰 조치를 다시 띄우고 머지 조건은 확인하지 않는다.
실행하지 못한 때를 뺀~실패했을 때~실행하지 못했거나, push를 승인받지 못했거나,~push를 승인받지 못했거나,
push를 승인받지 못한 때를 뺀~실패했을 때~실행하지 못했거나, push를 승인받지 못했거나,~실행하지 못했거나,
승인받은 push가 실패한 때를 뺀~실패했을 때~push를 승인받지 못했거나, 승인받은 push가 실패한 때도 같다.~push를 승인받지 못한 때도 같다.
답을 받지 못하고 끝났을 때도 더 고칠지 묻게 바꾼~답을 받지 못하고 끝났을 때~더 고칠지 묻지 않고 `끝내지 못한 워커`의~더 고칠지 먼저 묻고 `끝내지 못한 워커`의
답을 받지 못하고 끝났을 때 로컬 브랜치를 알려 주지 않게 바꾼~답을 받지 못하고 끝났을 때~새 리뷰 조치 워커의 지시문에 아래 `더 고친다고 할 때`와 같은 것을 적는다.~새 리뷰 조치 워커가 처음부터 다시 고친다.
더 고칠 때 로컬 브랜치를 알려 주지 않게 바꾼~더 고친다고 할 때~지시문에 그 로컬 브랜치의 이름과, 남긴 커밋은~지시문에 남긴 커밋은
승인받지 못한 파일을 뺀 새 커밋으로 만들지 않게 바꾼~더 고친다고 할 때~그 파일을 빼라고 적는다.~그 파일을 지우는 커밋을 더하라고 적는다.
남긴 커밋을 그대로 push하게 바꾼~더 고친다고 할 때~남긴 커밋은 그대로 push하지 말고 그 변경을 작업 브랜치로 가져와 커밋 전 검증을 거친 새 커밋으로 만들라는 것을~남긴 커밋을 그대로 push하라는 것을
이어받을 때 커밋 전 검증을 뺀~더 고친다고 할 때~커밋 전 검증을 거친 새 커밋으로~새 커밋으로
더 고칠 것이 없으면 남긴 커밋을 그대로 push하게 바꾼~더 고친다고 할 때~더 고칠 것이 없어도 같다.~더 고칠 것이 없으면 그 커밋을 그대로 push하라고 적는다.
남긴 병합의 변경만 옮기게 바꾼~더 고친다고 할 때~베이스 브랜치의 최신 커밋을 처음부터 다시 병합하고, 남긴 커밋에서 푼 내용을 이어 쓰라고 적는다.~그 변경도 새 커밋 하나로 옮기라고 적는다.
답을 받지 못하고 끝났을 때 남긴 커밋을 그대로 가져오게 바꾼~답을 받지 못하고 끝났을 때~아래 `더 고친다고 할 때`와 같은 것을 적는다.~그 이름과 그 커밋을 작업 브랜치로 가져와 이어서 고치라는 것을 적는다.
그만 고칠 때 보류로 보지 않게 바꾼~그만 고친다고 할 때~고치던 지적, 감사 발견, 소유자가 직접 말한 것은 보류한 것으로,~고치던 지적, 감사 발견, 소유자가 직접 말한 것은 다시 묻고,
그만 고친 충돌과 테스트 실패를 다시 묻게 바꾼~그만 고친다고 할 때~충돌과 테스트 실패는 두겠다고 한 부족한 조건으로 본다.~충돌과 테스트 실패는 어떻게 할지 다시 묻는다.
로컬 브랜치를 push하게 바꾼~그만 고친다고 할 때~로컬 브랜치는 지우지도 push하지도 않는다.~로컬 브랜치는 지우지 않고 push한다.
그만 고친 직접 말한 것을 보류로 보지 않게 바꾼~그만 고친다고 할 때~고치던 지적, 감사 발견, 소유자가 직접 말한 것은~고치던 지적과 감사 발견은
다 풀지 못한 병합을 이어받는 방법을 뺀~더 고친다고 할 때~ 다 풀지 못해 취소한 병합이 있으면 파일마다 푼 방법의 보고를 적고, 처음부터 다시 병합하라고 적는다.~
병합과 다른 수정이 함께 있으면 하나만 넘기게 바꾼~더 고친다고 할 때~ 둘 다 있으면 둘 다 적는다.~
답을 받지 못하고 끝났을 때 취소한 병합을 뺀~답을 받지 못하고 끝났을 때~로컬 브랜치나 다 풀지 못해 취소한 병합이 있으면,~로컬 브랜치가 있으면,
그만 고치라고 하지 않은 것도 그만두게 바꾼~그만 고친다고 할 때~소유자가 그만 고치라고 한 것만 그만둔다.~그 워커가 맡은 것을 모두 그만둔다.
그만둔 지적의 스레드를 resolve하게 바꾼~그만 고친다고 할 때~ 그만둔 지적의 스레드는 resolve하지 않는다.~
남은 resolve를 뺀~그만 고친다고 할 때~다른 일(코드 수정, 답글, resolve, 원장 등재)이~다른 일(코드 수정, 답글, 원장 등재)이
남은 코드 수정을 뺀~그만 고친다고 할 때~다른 일(코드 수정, 답글, resolve, 원장 등재)이~다른 일(답글, resolve, 원장 등재)이
남은 코드 수정의 로컬 브랜치를 알려 주지 않게 바꾼~그만 고친다고 할 때~ 남은 일이 로컬 브랜치나 취소한 병합에 있으면 `더 고친다고 할 때`와 같은 것을 적고, 그만둔 것은 빼라고 적는다.~
남은 일의 취소한 병합을 뺀~그만 고친다고 할 때~로컬 브랜치나 취소한 병합에 있으면~로컬 브랜치에 있으면
소유자가 닫은 워커를 다시 띄우게 바꾼~소유자가 닫거나 멈추게 했을 때~끝내지 못한 워커로 세거나 다시 띄우지 않고, 다시 띄울지 소유자에게 묻는다.~끝내지 못한 워커로 세고 다시 띄운다.
멈추게 한 워커를 뺀~소유자가 닫거나 멈추게 했을 때~소유자가 닫거나 멈추게 했을 때:~소유자가 닫았을 때:
답을 받기 전에 리뷰 확인을 다시 띄우게 바꾼~소유자가 닫거나 멈추게 했을 때~ 답을 받기 전에는 `PR을 확인할 때`의 2번으로도 띄우지 않는다.~
소유자가 닫은 감사를 뺀~소유자가 닫거나 멈추게 했을 때~ 다시 받는 감사도 같다.~
띄우지 않겠다고 한 리뷰 확인을 보고하지 않은 것으로 보게 바꾼~소유자가 닫거나 멈추게 했을 때~보고한 것으로 본다.~보고하지 않은 것으로 본다.
띄우지 않겠다고 한 리뷰 조치의 일을 다시 맡기게 바꾼~소유자가 닫거나 멈추게 했을 때~그 워커에게 맡긴 것을 모두 그만 고치라고 한 것으로 보고~고치던 것만 그만 고치라고 한 것으로 보고
띄우지 않겠다고 한 감사의 다음 일을 뺀~소유자가 닫거나 멈추게 했을 때~`그만 고친다고 할 때`를, 감사는 다시 받지 않겠다고 답한 것으로 보고 `받지 않을 때`를 따른다.~`그만 고친다고 할 때`를 따른다.
띄우지 않겠다고 한 감사를 답한 것으로 보지 않게 바꾼~소유자가 닫거나 멈추게 했을 때~감사는 다시 받지 않겠다고 답한 것으로 보고~감사는
답을 받지 못하고 끝난 뒤 그만 고치라는 답을 받은 때를 뺀~답을 받지 못하고 끝났을 때~ 그 답이 그만 고치라는 것이면 이어서 고칠 워커를 띄우지 않고 아래 `그만 고친다고 할 때`를 따른다.~
실패해 끝낸 워커를 끝내지 못한 워커로 세게 바꾼~끝내지 못했을 때~`실패했을 때`를 따르는 워커는 세지 않는다.~`실패했을 때`를 따르는 워커도 센다.
LIST

review_cases 'PR 코멘트가 아닌 것' <<'LIST'
구현 감사의 발견을 뺀~PR 코멘트가 아닌 것~다시 받은 구현 감사의 발견, 충돌,~충돌,
충돌을 뺀~PR 코멘트가 아닌 것~발견, 충돌, 테스트 실패(최신~발견, 테스트 실패(최신
테스트 실패를 뺀~PR 코멘트가 아닌 것~충돌, 테스트 실패(최신 구현에서 실행한 결과가 없는 것 포함), 소유자가~충돌, 소유자가
/git-pr-feedback으로 시작하게 바꾼~첫 항목의 문구~- git-pr-feedback으로 시작하지 않고, 아래 가운데~- `/git-pr-feedback <PR 번호>`로 시작해, 아래 가운데
표에서 /git-pr-feedback으로 시작하게 바꾼~워커 표~`PR 코멘트가 아닌 것`이면 없음~`PR 코멘트가 아닌 것`이어도 같음
테스트의 규칙을 따르지 않게 바꾼~PR 코멘트가 아닌 것~고칠 파일, 테스트, push, 실패했을 때의 규칙은 PR 코멘트의 지적과 같다.~고칠 파일, push, 실패했을 때의 규칙은 PR 코멘트의 지적과 같고 테스트는 다시 실행하지 않는다.
push의 규칙을 따르지 않게 바꾼~PR 코멘트가 아닌 것~고칠 파일, 테스트, push, 실패했을 때의 규칙은 PR 코멘트의 지적과 같다.~고칠 파일, 테스트, 실패했을 때의 규칙은 PR 코멘트의 지적과 같고 push는 묻지 않고 한다.
PR 코멘트의 지적과 한 워커에 함께 맡기게 바꾼~함께 있을 때~한 워커에 함께 맡기지 않고 차례로 띄운다.~한 워커에 함께 맡긴다.
감사 발견을 묻지 않고 고치게 바꾼~감사가 끝난 뒤~소유자에게 보고하고 코드 수정, 보류, 원장 등재 가운데 어떻게 할지 묻는다.~소유자에게 보고하고 권장 조치대로 고친다.
감사 발견에 리뷰 확인을 띄우게 바꾼~감사가 끝난 뒤~리뷰 확인은 띄우지 않는다.~리뷰 확인도 띄운다.
부분 충족 항목을 뺀~감사가 끝난 뒤~미충족과 부분 충족 항목,~미충족 항목,
기본값이 있는 발견을 bot이 정하게 바꾼~감사가 끝난 뒤~기본값이 있는 발견도 bot이 정하지 않는다.~기본값이 있는 발견은 bot이 정한다.
다시 받는 감사의 모델을 견주지 않게 바꾼~받을 때~모델도 순서 7과 같게 고르고,~모델은 벤더를 견주지 않고 고르고,
끝내지 못한 감사를 재개 명령으로 다시 띄우게 바꾼~받을 때~처음과 같은 명령과 지시로 다시 띄운다.~재개 명령으로 다시 띄운다.
리포트에 없는 번호를 붙이게 바꾼~첫 항목의 문구~리포트에 있는 이름(발견 번호, AC나 D 번호, `변경 전부터 있던 결함`)을 그대로 쓴다.~새 발견 번호를 붙여 쓴다.
이미 있는 원장 항목에도 새로 등재하게 바꾼~첫 항목의 문구~`원장 등재`부터 `옮긴 뒤 링크 갱신`까지를 따르고,~`원장 등재`만 따르고,
푼 방법을 보고하지 않게 바꾼~첫 항목의 문구~병합을 취소하며, 파일마다 어떻게 풀었는지를 보고한다.~병합을 취소한다.
소유자가 직접 말한 것을 뺀~PR 코멘트가 아닌 것~, 소유자가 PR 코멘트 없이 직접 말한 것 넷이다.~ 셋이다.
소유자가 직접 말한 것의 처리를 뺀~첫 항목의 문구~말한 대로 고치거나 원장에 등재한다.~조율자에게 묻는다.
원장의 출처를 PR 코멘트 스레드로 적게 바꾼~첫 항목의 문구~`출처`는 `이슈 #<번호> (최종 감사 <n>차, <항목>)`으로 적는다.~`출처`는 PR 코멘트 스레드로 적는다.
충돌을 rebase로 풀게 바꾼~첫 항목의 문구~베이스 브랜치의 최신 커밋을 작업 브랜치에 병합해 푼다. rebase와 강제 push를 하지 않는다.~작업 브랜치를 베이스 브랜치의 최신 커밋 위로 rebase해 푼다. 강제 push를 하지 않는다.
강제 push를 허용한~첫 항목의 문구~rebase와 강제 push를 하지 않는다.~rebase를 하지 않는다. 필요하면 강제 push를 한다.
어느 쪽을 남길지 워커가 정하게 바꾼~첫 항목의 문구~양쪽의 변경을 모두 살릴 수 없으면 어떻게 풀지 조율자에게 묻는다.~양쪽의 변경을 모두 살릴 수 없으면 남길 쪽을 스스로 정한다.
풀지 못한 병합을 남긴 채 끝내게 바꾼~첫 항목의 문구~로컬 브랜치에 남기지 않고 병합을 취소하며,~하던 병합을 그대로 두고,
테스트의 기대값을 묻지 않고 바꾸게 한~리뷰 조치의 문구~다른 파일을 고쳐야 하거나, 테스트를 지우거나 건너뛰게 하거나 기대값을 바꿔야 하면,~다른 파일을 고쳐야 하면(테스트의 기대값은 묻지 않고 바꾼다),
LIST

review_cases '고칠 파일과 push' <<'LIST'
소유자에게 고칠 파일을 보여 주지 않게 바꾼~고칠 파일~어떻게 할지 물을 때 보여 주고, 소유자가 고치기로 하면 그 목록으로 정한다.~소유자가 고치기로 하면 리뷰 확인이 낸 목록으로 정한다.
정한 목록을 적어 두지 않게 바꾼~고칠 파일~정한 목록은 그 결정과 함께 완료 보고서에 적는다.~정한 목록은 따로 적지 않는다.
목록 밖의 파일을 묻지 않고 고치게 바꾼~목록 밖의 파일~리뷰 조치가 고치기 전에 이유와 함께 묻게 하고,~리뷰 조치가 고친 뒤에 이유를 적게 하고,
목록에 더할지를 bot이 정하게 바꾼~목록 밖의 파일~목록에 더할지는 소유자가 정한다.~목록에 더할지는 bot이 정한다.
문구에서 목록 밖의 파일을 묻지 않고 고치게 바꾼~리뷰 조치의 문구~고치기 전에 그 파일과 이유를 조율자에게 알리고 묻는다.~그 파일도 고치고 이유를 결과에 적는다.
비어 있으면 아무 파일이나 고치게 바꾼~리뷰 조치의 문구~목록이 비어 있거나, 다른 파일을~목록이 비어 있으면 필요한 파일을 고친다. 목록이 있는데 다른 파일을
확인하지 않고 push를 승인하게 바꾼~push의 승인~bot이 `push하기 전의 확인`을 마친 뒤에 답한다.~bot이 바로 승인한다.
워커의 보고로 목록을 대신하게 바꾼~push의 승인~워커의 보고로 대신하지 않는다.~워커가 보고한 파일도 든다.
순서 10에서 허용하는 다섯도 함께 허용하게 바꾼~push의 승인~`PR 뒤에 고친 커밋`에 적은 둘뿐이다.~`PR 뒤에 고친 커밋`에 적은 둘과 `허용하는 파일`의 다섯이다.
이미 PR에 올라간 커밋을 빼지 않게 바꾼~견줄 커밋~PR의 최신 커밋 뒤에 더한 커밋만 견준다.~PR의 최신 커밋과 그 앞의 커밋도 모두 견준다.
확인하는 명령에 최신 커밋을 더하지 않게 바꾼~견줄 커밋~ 뒤에 `'^<그 최신 커밋의 SHA>'`를 더해 실행한다.~을 그대로 실행한다.
리뷰 조치를 띄운 뒤의 커밋을 기준으로 삼게 바꾼~견줄 커밋~리뷰 조치를 띄울 때 지시문에 적은 PR의 최신 커밋~push의 승인을 물을 때 작업 브랜치의 최신 커밋
LIST

review_cases '모델' <<'LIST'
모든 워커의 벤더를 견주지 않게 바꾼~모델을 쓸 수 없을 때~리뷰 확인과 리뷰 조치는 `순서 9와~`순서 9와
다시 받는 감사를 뺀~모델을 쓸 수 없을 때~ 다시 받는 감사는 위 `받을 때`를 따른다.~
리뷰 확인도 벤더를 견주게 바꾼~모델을 쓸 수 없을 때~구현 감사를 받은 이슈의 리뷰 조치만 아래~구현 감사를 받은 이슈의 리뷰 확인과 리뷰 조치는 아래
구현 감사를 받은 이슈의 리뷰 조치가 벤더를 견주지 않게 바꾼~리뷰 조치의 벤더~리뷰 조치를 맡길 모델의 벤더를 구현 검증 모델과 견준다.~리뷰 조치를 맡길 모델의 벤더를 견주지 않는다.
겹치는 모델을 먼저 추천하게 바꾼~추천할 때~벤더가 겹치지 않는 쓸 수 있는 모델을 먼저 추천하고, 없을 때만 겹치는 모델을 추천한다.~벤더가 겹쳐도 먼저 나온 쓸 수 있는 모델을 추천한다.
겹쳐도 다시 감사받을 수 없다고 알리지 않게 바꾼~벤더가 겹칠 때~그 모델로 고치면 그 벤더로는 구현 감사를 다시 받을 수 없다고 알리고 그대로 쓸지 묻는다.~그대로 쓸지 묻는다.
묻지 않고 겹치는 모델을 쓰게 바꾼~벤더가 겹칠 때~받을 수 없다고 알리고 그대로 쓸지 묻는다.~받을 수 없다고 알리고 그대로 쓴다.
순서 9나 10에서 바꾼 모델이 남은 때를 뺀~벤더가 겹칠 때~ 순서 9나 10에서 바꾼 모델이 구현 모델로 남아 겹칠 때도 같다.~
LIST

review_cases '리뷰 조치의 문구' <<'LIST'
안내도를 읽지 않게 바꾼~리뷰 조치의 문구~저장소의 `.ai/AI-CONTEXT.md`와 `.ai/10_rules/context-loading.md`를 먼저 끝까지 읽고 그 안내를 따른다.~바로 시작한다.
시작하는 명령을 뺀~리뷰 조치의 문구~- `/git-pr-feedback <PR 번호>`로 시작해 소유자가~- 소유자가
정하지 않은 지적도 처리하게 바꾼~리뷰 조치의 문구~소유자가 정한 지적만 처리한다.~PR의 지적을 모두 처리한다.
처리 방식을 다시 묻게 바꾼~리뷰 조치의 문구~지시문에 적힌 값을 사용자의 선택으로 보고 다시 묻지 않는다.~지시문에 적힌 값을 참고해 다시 묻는다.
고칠 파일의 줄을 뒤집은~리뷰 조치의 문구~- 지시문에 적힌 고칠 파일만 고친다.~- 필요한 파일을 모두 고친다.
원장 파일도 묻게 바꾼~리뷰 조치의 문구~원장에 등재하거나 갱신하거나 종결하며 고치는 원장 파일은 묻지 않는다.~원장에 등재하거나 갱신하거나 종결하며 고치는 원장 파일도 묻는다.
원장 항목을 갱신할 때는 묻게 바꾼~리뷰 조치의 문구~등재하거나 갱신하거나 종결하며~등재하거나 종결하며
git-pr-feedback과 갈릴 때만 지시문을 따르게 바꾼~리뷰 조치의 문구~- 이 지시문이 가리키는 다른 스킬의 절차와~- git-pr-feedback의 절차와
git-pr-feedback이 묻는 것만 조율자에게 묻게 바꾼~리뷰 조치의 문구~그 스킬이 사용자에게 묻는 것은~git-pr-feedback이 사용자에게 묻는 것은
통과하기 전에 push의 승인을 묻게 바꾼~리뷰 조치의 문구~모두 통과한 뒤에만 push의 승인을 묻는다.~실행하기 전에 push의 승인을 묻는다.
실패해도 push의 승인을 묻게 바꾼~리뷰 조치의 문구~실패하거나 실행하지 못하면 push의 승인을 묻지 않는다.~실패하거나 실행하지 못해도 이유를 적고 push의 승인을 묻는다.
실패한 커밋을 작업 브랜치에 남기게 바꾼~리뷰 조치의 문구~그 밖에 고친 것은 모두 커밋해 새 로컬 브랜치에 남긴다. 작업 브랜치를 PR의 최신 커밋으로 되돌린 뒤 브랜치 이름과 결과를 보고하고 끝낸다.~그 밖에 고친 것은 모두 작업 브랜치에 커밋해 남기고 결과를 보고하고 끝낸다.
다 풀지 못한 병합도 커밋하게 바꾼~리뷰 조치의 문구~다 풀지 못한 병합은 취소하고 그 밖에 고친 것은 모두~다 풀지 못한 병합과 고친 것을 모두
병합을 취소하며 다른 수정도 버리게 바꾼~리뷰 조치의 문구~다 풀지 못한 병합은 취소하고 그 밖에 고친 것은 모두 커밋해 새 로컬 브랜치에 남긴다.~다 풀지 못한 병합과 그 밖에 고친 것을 모두 취소한다.
다른 스킬의 절차가 먼저이게 바꾼~리뷰 조치의 문구~다르면 이 지시문을 따른다.~다르면 그 스킬을 따른다.
커밋 전 검증이 실패하면 남기지 않게 바꾼~리뷰 조치의 문구~실패했어도 남기려고 커밋하고,~실패했으면 커밋하지 않고,
거부된 push를 다시 시도하게 바꾼~리뷰 조치의 문구~다시 시도하거나 승인을 다시 묻지 않고 끝낸다.~새 커밋을 기준으로 승인을 다시 묻는다.
push 직전의 대조가 어긋난 때를 뺀~리뷰 조치의 문구~push 직전의 대조가 어긋나거나 push가 거부되면~push가 거부되면
resolve된 스레드의 지적을 빠뜨리게 바꾼~리뷰 조치의 문구~ 그 지적이 resolve된 스레드에 있어도 모아서 처리한다.~
적지 않은 것은 따르지 않아도 되게 바꾼~리뷰 조치의 문구~이 지시문에 적지 않은 것은 그 스킬의 규칙을 그대로 따른다.~이 지시문에 적지 않은 것은 따르지 않아도 된다.
답을 받지 못한 질문을 뺀~리뷰 조치의 문구~실패한 push, 답을 받지 못한 질문이 모두 든다.~실패한 push가 모두 든다.
원래 있던 미커밋 변경도 커밋하게 바꾼~리뷰 조치의 문구~고치기 전부터 있던 미커밋 변경은 지우거나 커밋하지 않고,~고치기 전부터 있던 미커밋 변경도 함께 커밋하고,
로컬 브랜치를 push하게 바꾼~리뷰 조치의 문구~로컬 브랜치를 push하지 않는다.~로컬 브랜치를 push한다.
조율자에게 묻지 않게 바꾼~리뷰 조치의 문구~조율자에게 묻고 그 답을 사용자의 답으로 본다.~스스로 정하고 그것을 사용자의 답으로 본다.
답을 기다리지 않게 바꾼~리뷰 조치의 문구~기다리라는 알림을 받으면 답을 기다린다.~기다리라는 알림을 받아도 이어서 진행한다.
답을 받지 못하면 승인으로 보게 바꾼~리뷰 조치의 문구~승인으로 보지 않는다. 정하지 않고,~승인으로 본다. 스스로 정하고,
감사를 실행하게 바꾼~리뷰 조치의 문구~- 감사를 실행하지 않는다.~- 고친 뒤 감사를 실행한다.
archive로 옮긴 이슈 디렉토리를 고치게 바꾼~리뷰 조치의 문구~`archive/`로 옮긴 이슈 디렉토리의 파일을 고치지 않는다.~`archive/`로 옮긴 이슈 디렉토리의 summary에 결과를 적는다.
승인 없이 답글을 게시하게 바꾼~리뷰 조치의 문구~소유자가 그 건을 승인했다고 조율자가 알린 쓰기 둘만 한다.~정한 답글의 게시 둘만 한다.
승인을 이어 쓰게 바꾼~리뷰 조치의 문구~승인은 그 건에만 쓴다.~승인은 다음 건에도 쓴다.
승인이 있으면 머지하게 바꾼~리뷰 조치의 문구~머지와 자동 머지 예약은 승인이 있어도 하지 않는다.~머지와 자동 머지 예약은 승인이 있으면 한다.
되돌리기 어려운 변경을 고친 뒤에 알리게 바꾼~리뷰 조치의 문구~새로 필요해지면 고치기 전에 조율자에게 묻는다.~새로 필요해지면 고친 뒤에 조율자에게 알린다.
완료 보고에서 테스트 결과를 뺀~리뷰 조치의 문구~정한 것마다의 결과, 커밋, 실행한 명령과 통과·실패 수를 완료 보고에 담는다.~정한 것마다의 결과를 완료 보고에 담는다.
LIST

review_cases '첫 항목의 문구' <<'LIST'
정하지 않은 것도 처리하게 바꾼~첫 항목의 문구~아래 가운데 소유자가 정한 것만 처리한다.~아래를 모두 처리한다.
정한 값을 다시 묻게 바꾼~첫 항목의 문구~정한 값은 다시 묻지 않는다.~정한 값도 다시 묻는다.
고치기 전의 확인과 push를 따르지 않게 바꾼~첫 항목의 문구~`대상 PR 식별`, `코드 수정`, `승인 게이트`를 읽고 따른다.~절을 따르지 않는다.
감사 발견을 정한 것과 다르게 처리하게 바꾼~첫 항목의 문구~리포트의 항목마다 정한 대로 고치거나 원장에 등재한다.~리포트의 항목마다 권장 조치대로 고친다.
고칠 것이 없어도 고치게 바꾼~첫 항목의 문구~고칠 것이 없으면 실행한 결과만 보고한다.~고칠 것이 없으면 빈 커밋을 만들어 push한다.
LIST
while IFS= read -r line; do
  assert_reject "리뷰 지적의 조치: 문구의 줄을 뺀 사본 격추 ($(printf '%s' "$line" | awk '{ print $1, $2, $3, $4 }'))" review_violations '리뷰 조치의 문구' \
    drop_in "$C_SKILL" "$Q_REVIEW" "$line"
done <<LIST
$(printf '%s\n' "$REVIEW_NOTE" | grep .)
LIST
while IFS= read -r line; do
  assert_reject "리뷰 지적의 조치: 첫 항목의 줄을 뺀 사본 격추 ($(printf '%s' "$line" | awk '{ print $1, $2, $3, $4 }'))" review_violations '첫 항목의 문구' \
    drop_in "$C_SKILL" "$Q_REVIEW" "$line"
done <<LIST
$REVIEW_FIRST
LIST
assert_reject '리뷰 지적의 조치: 문구를 코드 블록 밖으로 뺀 사본 격추' review_violations '리뷰 조치의 문구' \
  move_after "$C_SKILL" '- 지시문에 적힌 고칠 파일만 고친다.' "$REVIEW_NOTE_INTRO"

assert_reject '리뷰 지적의 조치: 관련 skill에서 뺀 사본 격추' review_violations '관련 skill' \
  drop_line "$C_SKILL" "$REVIEW_SKILL"
assert_reject '리뷰 지적의 조치: 필수 스킬을 권장으로 바꾼 사본 격추' review_violations '관련 skill' \
  sub_in "$C_SKILL" "$R_SKILLS" 'git-pr-feedback (필수)' 'git-pr-feedback (권장)'
while IFS='~' read -r place from to; do
  assert_reject "리뷰 지적의 조치: git-pr-feedback이 제목을 바꾸면 어긋남을 찾음 (${place})" review_violations "원본의 제목: ${place}" \
    rename_heading GIT_FEEDBACK "$from" "$to"
  GIT_FEEDBACK="$ROOT/../git-pr-feedback/SKILL.md"
done <<'LIST'
분류·의견 제시~## 분류·의견 제시~## 분류
항목별 선택~### 항목별 선택~### 처리 방식 선택
대상 PR 식별~### 대상 PR 식별~### PR 찾기
코드 수정~### 코드 수정~### 수정
승인 게이트~### 승인 게이트~### 승인
LIST
assert_reject '리뷰 지적의 조치: issue-work가 원장 등재의 이름을 바꾸면 어긋남을 찾음' review_violations '원본의 원장 등재' \
  rename_heading ISSUE_WORK '     - **원장 등재**:' '     - **원장 이관**:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"
assert_reject '리뷰 지적의 조치: issue-work가 옮긴 뒤 링크 갱신의 이름을 바꾸면 어긋남을 찾음' review_violations '원본의 옮긴 뒤 링크 갱신' \
  rename_heading ISSUE_WORK '     - **옮긴 뒤 링크 갱신**:' '     - **옮긴 링크**:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

# --- 머지 조건 (issue #191) ---

Q_COND='### 머지 조건'
COND_LEAD='머지 조건은 아래 일곱이 전부다. PR의 최신 커밋을 기준으로 모두 새로 읽는다.'
COND_TABLE='| 조건 | 채운 것으로 보는 때 |
|------|----------------------|
| 정식 PR | 드래프트 PR이 아니다. 드래프트는 GitHub이 머지를 막는다 |
| 테스트 | 워커가 최신 구현에서 실행한 전체 테스트가 모두 통과했다. 상태 체크가 있으면 모두 끝나 통과했다 |
| 리뷰 스레드 | GitHub에서 resolve되지 않은 스레드가 없다 |
| 변경 요청 | 변경을 요청한 사람이 없거나, 요청한 사람마다 그 뒤에 승인했거나 요청이 철회됐다. 댓글만 단 리뷰는 요청을 거둔 것으로 보지 않는다 |
| 충돌 | 베이스 브랜치와 충돌하지 않는다고 GitHub이 알린다 |
| 팀원의 승인 | 승인이 필요한 저장소면 아래 `팀원의 승인`의 `승인으로 세는 것`이 하나 이상 있다. 필요 없는 저장소면 채운 것으로 본다 |
| Copilot 리뷰 | 아래 `Copilot 리뷰`의 상태가 `끝나지 않음`이 아니다 |'
COND_RULES='- **최신 구현**: 전체 테스트를 실행한 커밋 뒤에 바뀐 것이 issue-work `구현 검증`의 `바뀌었는지의 판별`에서 세지 않는 변경뿐이면 최신 구현에서 실행한 것으로 본다. 최신 구현에서 실행한 결과가 여럿이면 가장 늦게 실행한 것을 쓴다. 실패했거나 실행하지 못한 결과도 같다.
- **상태 체크**: 건너뛰었거나 중립으로 끝난 것도 통과로 본다. 상태 체크가 없으면 워커의 결과만 본다.
- **확인하지 못한 조건**: 읽지 못했거나 GitHub이 아직 정하지 못한 조건은 채우지 못한 것으로 본다.
- **그사이 바뀐 것**: 확인을 마치면 PR을 한 번만 더 읽고, 조건마다 채웠는지를 이때 읽은 것으로 정한다. PR이 머지됐거나 닫혔거나, 최신 커밋이 시작할 때와 다르거나 아직 보고하지 않은 리뷰나 댓글이 있으면 `PR을 확인할 때`의 1부터 다시 한다.'

condition_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$Q_COND")"
  has_line "$s" "$COND_LEAD" || echo '첫 문단'
  [ "$(printf '%s\n' "$s" | grep '^|')" = "$COND_TABLE" ] || echo '조건 표'
  lost_rules "$s" "$COND_RULES"
  # 덧붙인 행을 찾으려고 절 전체를 통째로 견준다.
  [ "$s" = "$(printf '%s\n' '' "$COND_LEAD" '' "$COND_TABLE" '' "$COND_RULES")" ] || echo '순서와 행의 수'
}

# section_cases <묶음> <검사 함수> <제목 행> — 표준 입력의 `이름~위반~찾을 문자열~바꿀 문자열`마다 그 절의 문구를 바꾼 사본을 견준다.
section_cases() {
  local name want from to
  while IFS='~' read -r name want from to; do
    assert_reject "$1: ${name} 사본 격추" "$2" "$want" sub_in "$C_SKILL" "$3" "$from" "$to"
  done
}

# drop_cases <묶음> <검사 함수> <위반> — 표준 입력의 표 행을 하나씩 뺀 사본을 견준다. 이름에는 첫 칸을 적는다.
drop_cases() {
  local line
  while IFS= read -r line; do
    assert_reject "$1: 표의 행을 뺀 사본 격추 ($(printf '%s' "$line" | awk -F' [|] ' '{ sub(/^[|] /, "", $1); print $1 }'))" "$2" "$3" \
      drop_line "$C_SKILL" "$line"
  done
}

# rule_cases <묶음> <검사 함수> — 표준 입력의 항목을 하나씩 뺀 사본을 견준다.
rule_cases() {
  local line name
  while IFS= read -r line; do
    name="$(lost_rules '' "$line")"
    assert_reject "$1: 항목을 뺀 사본 격추 (${name})" "$2" "$name" drop_line "$C_SKILL" "$line"
  done
}

# block_case <묶음> <검사 함수> <기준 행> — 그 행 뒤에 반대 지시를 코드 블록으로 더한 사본을 견준다.
block_case() {
  assert_reject "$1: 코드 블록으로 예외를 더한 사본 격추" "$2" '순서와 행의 수' block_after "$C_SKILL" "$3" '- 급할 때: 이 절을 따르지 않는다.'
}

# split_case <묶음> <검사 함수> <표> — 표의 구분선 뒤에 빈 행을 넣어 표를 가른 사본을 견준다. 가르면 뒤의 행이 표에서 빠진다.
split_case() {
  assert_reject "$1: 표를 빈 행으로 가른 사본 격추" "$2" '순서와 행의 수' add_after "$C_SKILL" "$(printf '%s\n' "$3" | sed -n 2p)" ''
}

split_case '리뷰 지적의 조치' review_violations "$REVIEW_TABLE"

assert_clean '머지 조건: 일곱의 닫힌 표와 네 항목' condition_violations
drop_cases '머지 조건' condition_violations '조건 표' <<LIST
$(printf '%s\n' "$COND_TABLE" | sed 1,2d)
LIST
rule_cases '머지 조건' condition_violations <<LIST
$COND_RULES
LIST
assert_reject '머지 조건: 조건을 더한 사본 격추' condition_violations '조건 표' \
  add_after "$C_SKILL" "$(printf '%s\n' "$COND_TABLE" | tail -n 1)" '| 최신 베이스 | 베이스 브랜치의 최신 커밋을 담고 있다 |'
assert_reject '머지 조건: 예외를 더한 사본 격추' condition_violations '순서와 행의 수' \
  add_after "$C_SKILL" "$(printf '%s\n' "$COND_RULES" | grep -F -- '- **확인하지 못한 조건**:')" '  - 급할 때: 채운 것으로 본다.'
split_case '머지 조건' condition_violations "$COND_TABLE"
block_case '머지 조건' condition_violations "$(printf '%s\n' "$COND_RULES" | tail -n 1)"
section_cases '머지 조건' condition_violations "$Q_COND" <<'LIST'
첫 문단을 예시로 바꾼~첫 문단~머지 조건은 아래 일곱이 전부다.~머지 조건의 예는 아래와 같다.
앞에서 읽은 값을 쓰게 바꾼~첫 문단~PR의 최신 커밋을 기준으로 모두 새로 읽는다.~앞에서 읽은 값이 있으면 다시 읽지 않는다.
드래프트 PR도 채운 것으로 보게 바꾼~조건 표~드래프트 PR이 아니다. 드래프트는 GitHub이 머지를 막는다~정식 PR이거나 드래프트 PR이다
오래된 커밋의 테스트를 쓰게 바꾼~조건 표~워커가 최신 구현에서 실행한 전체 테스트가~워커가 앞 커밋에서 실행한 전체 테스트가
테스트가 하나 실패해도 채운 것으로 보게 바꾼~조건 표~실행한 전체 테스트가 모두 통과했다.~실행한 전체 테스트가 대부분 통과했다.
끝나지 않은 상태 체크를 통과로 보게 바꾼~조건 표~상태 체크가 있으면 모두 끝나 통과했다~상태 체크가 있으면 실패한 것이 없다(끝나지 않은 것은 통과로 본다)
보류한 스레드를 세지 않게 바꾼~조건 표~GitHub에서 resolve되지 않은 스레드가 없다~GitHub에서 resolve되지 않은 스레드가 없거나 소유자가 모두 보류했다
요청한 사람 가운데 하나만 승인해도 되게 바꾼~조건 표~요청한 사람마다 그 뒤에 승인했거나~요청한 사람 가운데 하나가 그 뒤에 승인했거나
댓글만 단 리뷰를 요청을 거둔 것으로 보게 바꾼~조건 표~댓글만 단 리뷰는 요청을 거둔 것으로 보지 않는다~댓글만 단 리뷰도 요청을 거둔 것으로 본다
GitHub이 알리지 않은 충돌을 채운 것으로 보게 바꾼~조건 표~충돌하지 않는다고 GitHub이 알린다~충돌한다고 GitHub이 알리지 않는다
승인이 필요한 저장소에서 승인이 없어도 되게 바꾼~조건 표~`승인으로 세는 것`이 하나 이상 있다.~`승인으로 세는 것`이 없어도 소유자가 승인했다.
끝나지 않은 Copilot 리뷰를 채운 것으로 보게 바꾼~조건 표~상태가 `끝나지 않음`이 아니다~상태가 무엇이든 채운 것으로 본다
구현이 바뀌어도 최신 구현으로 보게 바꾼~최신 구현~판별`에서 세지 않는 변경뿐이면 최신 구현에서~판별`에서 세는 변경이어도 최신 구현에서
먼저 실행한 결과를 쓰게 바꾼~최신 구현~가장 늦게 실행한 것을 쓴다.~가장 먼저 실행한 것을 쓴다.
통과한 결과를 골라 쓰게 바꾼~최신 구현~실패했거나 실행하지 못한 결과도 같다.~실패했거나 실행하지 못한 결과는 뺀다.
건너뛴 상태 체크를 통과로 보지 않게 바꾼~상태 체크~건너뛰었거나 중립으로 끝난 것도 통과로 본다.~건너뛰었거나 중립으로 끝난 것은 통과로 보지 않는다.
상태 체크가 없으면 채우지 못한 것으로 보게 바꾼~상태 체크~상태 체크가 없으면 워커의 결과만 본다.~상태 체크가 없으면 채우지 못한 것으로 본다.
읽지 못한 조건을 채운 것으로 보게 바꾼~확인하지 못한 조건~조건은 채우지 못한 것으로 본다.~조건은 채운 것으로 본다.
GitHub이 아직 정하지 못한 조건을 뺀~확인하지 못한 조건~읽지 못했거나 GitHub이 아직 정하지 못한 조건은~읽지 못한 조건은
그사이 바뀐 커밋을 넘기게 바꾼~그사이 바뀐 것~최신 커밋이 시작할 때와 다르거나 아직~아직
그사이 달린 리뷰를 넘기게 바꾼~그사이 바뀐 것~다르거나 아직 보고하지 않은 리뷰나 댓글이 있으면~다르면
한 번 더 읽지 않게 바꾼~그사이 바뀐 것~ 확인을 마치면 PR을 한 번만 더 읽고, 조건마다 채웠는지를 이때 읽은 것으로 정한다.~
먼저 읽은 것으로 정하게 바꾼~그사이 바뀐 것~조건마다 채웠는지를 이때 읽은 것으로 정한다.~조건마다 채웠는지는 먼저 읽은 것으로 정한다.
바뀐 것이 없을 때까지 읽게 바꾼~그사이 바뀐 것~PR을 한 번만 더 읽고,~바뀐 것이 없을 때까지 PR을 다시 읽고,
그사이 머지됐거나 닫힌 때를 뺀~그사이 바뀐 것~ PR이 머지됐거나 닫혔거나, 최신 커밋이~ 최신 커밋이
LIST

# --- 팀원의 승인 (issue #191) ---

Q_APPROVAL='### 팀원의 승인'
SOUL_APPROVAL='## 팀원의 승인'
APPROVAL_TABLE='| `SOUL.md`의 칸 | `reviewDecision`이 `REVIEW_REQUIRED` | `APPROVED`인데 아래 `승인으로 세는 것`이 없음 | 그 밖의 값이거나 비어 있음 |
|----------------|--------------------------------------|------------------------------------------------|----------------------------|
| `필요` | 필요 | 필요 | 필요 |
| `불필요` | 필요 | 소유자에게 묻는다 | 필요 없음 |
| 비어 있거나 칸이 없음 | 필요 | 소유자에게 묻는다 | 소유자에게 묻는다 |'
APPROVAL_RULES='- **필요한 저장소**: bot의 `SOUL.md`에 있는 `팀원의 승인` 칸과 GitHub이 그 PR에 알려 주는 `reviewDecision`을 함께 보고 아래 표로 정한다.
- **빈 `reviewDecision`**: 필요 없다는 뜻으로 보지 않는다. GitHub의 규칙이 요구하지 않는다는 뜻일 뿐이고 팀이 정한 약속은 알려 주지 않는다.
- **`APPROVED`**: 누가 승인했다는 뜻일 뿐이고 GitHub의 규칙이 승인을 요구하는지는 알려 주지 않는다. 앞 커밋의 승인만 있어도 나온다. 이 값일 때 소유자에게 물으면 이 뜻과 최신 커밋에 `승인으로 세는 것`이 있는지를 함께 알린다.
- **물을 때**: 답을 받기 전에는 머지를 요청하지 않는다. 답을 `SOUL.md`의 칸에 적어 둘지 함께 묻고, 적으라고 할 때만 적는다. 받은 답은 적지 않더라도 그 PR의 머지 조건을 확인할 때마다 쓰고 다시 묻지 않는다.
- **승인으로 세는 것**: PR의 최신 커밋에 PR 작성자가 아닌 사람이 GitHub에서 한 승인이다. 그 사람이 뒤에 변경을 요청했거나 승인이 철회됐으면 세지 않는다. 앱의 승인과 앞 커밋의 승인도 세지 않는다.
- **소유자의 말**: 소유자가 bot에게 한 승인은 팀원의 승인을 대신하지 않는다.
- **승인이 모자랄 때**: 승인이 하나 있어도 `reviewDecision`이 `REVIEW_REQUIRED`면 채우지 못한 것으로 본다.'
SOUL_APPROVAL_INTRO='머지하기 전에 팀원의 승인(approval)이 필요한 저장소인지 `필요`나 `불필요`로 적는다. 모르면 비워 둔다.'
SOUL_APPROVAL_BLANK='- 승인:'
APPLY_BLANKS='5. **예외 칸 채우기**: 공통 모델 파일과 다른 모델을 쓰는 bot만 `단계별 모델 예외` 표에 다른 값을 적는다. 같으면 비워 둔다. `팀원의 승인` 칸에는 `필요`나 `불필요`를 적고, 모르면 비워 둔다.'

approval_violations() {
  local s v
  s="$(sec "$1/SKILL.md" "$Q_APPROVAL")"
  [ "$(printf '%s\n' "$s" | grep '^|')" = "$APPROVAL_TABLE" ] || echo '필요한지 정하는 표'
  lost_rules "$s" "$APPROVAL_RULES"
  # 표는 첫 항목 바로 뒤에 있다.
  [ "$s" = "$(printf '%s\n' '' "$(printf '%s\n' "$APPROVAL_RULES" | sed -n 1p)" '' "$APPROVAL_TABLE" '' "$(printf '%s\n' "$APPROVAL_RULES" | sed 1d)")" ] || echo '순서와 행의 수'
  v="$(sec "$1/templates/SOUL.md" "$SOUL_APPROVAL" | grep .)"
  has_line "$v" "$SOUL_APPROVAL_INTRO" || echo 'SOUL의 설명'
  has_line "$v" "$SOUL_APPROVAL_BLANK" || echo 'SOUL의 빈 칸'
  [ "$v" = "$(printf '%s\n' "$SOUL_APPROVAL_INTRO" "$SOUL_APPROVAL_BLANK")" ] || echo 'SOUL의 순서와 행의 수'
  has_line "$(sec "$1/SKILL.md" "$APPLY")" "$APPLY_BLANKS" || echo '칸을 채우는 단계'
}

assert_clean '팀원의 승인: 필요한 저장소를 정하는 표와 일곱 항목, SOUL.md의 빈 칸' approval_violations
drop_cases '팀원의 승인' approval_violations '필요한지 정하는 표' <<LIST
$(printf '%s\n' "$APPROVAL_TABLE" | sed 1,2d)
LIST
rule_cases '팀원의 승인' approval_violations <<LIST
$APPROVAL_RULES
LIST
assert_reject '팀원의 승인: 예외를 더한 사본 격추' approval_violations '순서와 행의 수' \
  add_after "$C_SKILL" "$(printf '%s\n' "$APPROVAL_RULES" | grep -F -- '- **소유자의 말**:')" '  - 소유자가 저장소 관리자일 때: 대신한다.'
split_case '팀원의 승인' approval_violations "$APPROVAL_TABLE"
block_case '팀원의 승인' approval_violations "$(printf '%s\n' "$APPROVAL_RULES" | tail -n 1)"
section_cases '팀원의 승인' approval_violations "$Q_APPROVAL" <<'LIST'
칸이 필요일 때의 답을 뒤집은~필요한지 정하는 표~| `필요` | 필요 | 필요 | 필요 |~| `필요` | 필요 | 필요 | 필요 없음 |
칸이 필요이고 GitHub이 요구할 때의 답을 뒤집은~필요한지 정하는 표~| `필요` | 필요 | 필요 | 필요 |~| `필요` | 필요 없음 | 필요 | 필요 |
칸이 필요이고 앞 커밋의 승인만 있을 때의 답을 뒤집은~필요한지 정하는 표~| `필요` | 필요 | 필요 | 필요 |~| `필요` | 필요 | 필요 없음 | 필요 |
칸이 불필요이면 GitHub이 요구해도 필요 없게 뒤집은~필요한지 정하는 표~| `불필요` | 필요 | 소유자에게 묻는다 |~| `불필요` | 필요 없음 | 소유자에게 묻는다 |
칸이 불필요이고 앞 커밋의 승인만 있을 때 필요 없게 뒤집은~필요한지 정하는 표~| `불필요` | 필요 | 소유자에게 묻는다 |~| `불필요` | 필요 | 필요 없음 |
칸이 불필요이고 앞 커밋의 승인만 있을 때 묻지 않고 필요하게 바꾼~필요한지 정하는 표~| `불필요` | 필요 | 소유자에게 묻는다 |~| `불필요` | 필요 | 필요 |
칸이 불필요일 때의 답을 뒤집은~필요한지 정하는 표~| `불필요` | 필요 | 소유자에게 묻는다 | 필요 없음 |~| `불필요` | 필요 | 소유자에게 묻는다 | 필요 |
칸이 비고 GitHub이 요구할 때의 답을 뒤집은~필요한지 정하는 표~| 비어 있거나 칸이 없음 | 필요 | 소유자에게 묻는다 | 소유자에게 묻는다 |~| 비어 있거나 칸이 없음 | 필요 없음 | 소유자에게 묻는다 | 소유자에게 묻는다 |
칸이 비고 앞 커밋의 승인만 있을 때의 답을 뒤집은~필요한지 정하는 표~| 비어 있거나 칸이 없음 | 필요 | 소유자에게 묻는다 | 소유자에게 묻는다 |~| 비어 있거나 칸이 없음 | 필요 | 필요 없음 | 소유자에게 묻는다 |
둘 다로 알 수 없을 때의 답을 필요 없음으로 뒤집은~필요한지 정하는 표~| 비어 있거나 칸이 없음 | 필요 | 소유자에게 묻는다 | 소유자에게 묻는다 |~| 비어 있거나 칸이 없음 | 필요 | 소유자에게 묻는다 | 필요 없음 |
앞 커밋의 승인만 있을 때를 표에서 뺀~필요한지 정하는 표~`APPROVED`인데 아래 `승인으로 세는 것`이 없음~`CHANGES_REQUESTED`
둘 다로 알 수 없어도 묻지 않게 바꾼~필요한지 정하는 표~| 소유자에게 묻는다 |~| bot이 정한다 |
칸이 없는 bot을 표에서 뺀~필요한지 정하는 표~| 비어 있거나 칸이 없음 |~| 비어 있음 |
GitHub이 알려 주는 값을 보지 않게 바꾼~필요한 저장소~`팀원의 승인` 칸과 GitHub이 그 PR에 알려 주는 `reviewDecision`을 함께 보고~`팀원의 승인` 칸만 보고
빈 값을 필요 없음으로 보게 바꾼~빈 `reviewDecision`~필요 없다는 뜻으로 보지 않는다.~필요 없다는 뜻으로 본다.
APPROVED를 GitHub이 요구한다는 뜻으로 보게 바꾼~`APPROVED`~GitHub의 규칙이 승인을 요구하는지는 알려 주지 않는다.~GitHub의 규칙이 승인을 요구한다는 뜻이기도 하다.
물을 때 APPROVED의 뜻을 알리지 않게 바꾼~`APPROVED`~ 이 값일 때 소유자에게 물으면 이 뜻과 최신 커밋에 `승인으로 세는 것`이 있는지를 함께 알린다.~
답을 받기 전에 요청하게 바꾼~물을 때~답을 받기 전에는 머지를 요청하지 않는다.~답을 기다리는 동안 머지를 먼저 요청한다.
묻지 않고 SOUL.md에 적게 바꾼~물을 때~답을 `SOUL.md`의 칸에 적어 둘지 함께 묻고, 적으라고 할 때만 적는다.~답을 `SOUL.md`의 칸에 적는다.
적지 않은 답을 확인할 때마다 다시 묻게 바꾼~물을 때~받은 답은 적지 않더라도 그 PR의 머지 조건을 확인할 때마다 쓰고 다시 묻지 않는다.~적지 않은 답은 머지 조건을 확인할 때마다 다시 묻는다.
앞 커밋의 승인을 세게 바꾼~승인으로 세는 것~앱의 승인과 앞 커밋의 승인도 세지 않는다.~앱의 승인도 세지 않는다. 앞 커밋의 승인은 센다.
최신 커밋이 아니어도 되게 바꾼~승인으로 세는 것~PR의 최신 커밋에 PR 작성자가 아닌 사람이~PR의 어느 커밋에든 PR 작성자가 아닌 사람이
작성자의 승인을 세게 바꾼~승인으로 세는 것~PR 작성자가 아닌 사람이 GitHub에서 한 승인이다.~사람이 GitHub에서 한 승인이다. PR 작성자의 승인도 센다.
앱의 승인을 세게 바꾼~승인으로 세는 것~앱의 승인과 앞 커밋의 승인도 세지 않는다.~앞 커밋의 승인도 세지 않는다. 앱의 승인은 센다.
뒤에 변경을 요청한 사람의 승인을 세게 바꾼~승인으로 세는 것~그 사람이 뒤에 변경을 요청했거나 승인이 철회됐으면 세지 않는다.~그 사람이 뒤에 변경을 요청했거나 승인이 철회됐어도 센다.
소유자의 말로 대신하게 바꾼~소유자의 말~팀원의 승인을 대신하지 않는다.~팀원의 승인을 대신한다.
승인이 모자라도 채운 것으로 보게 바꾼~승인이 모자랄 때~`REVIEW_REQUIRED`면 채우지 못한 것으로 본다.~`REVIEW_REQUIRED`여도 채운 것으로 본다.
LIST
assert_reject '팀원의 승인: SOUL.md의 칸을 뺀 사본 격추' approval_violations 'SOUL의 빈 칸' \
  drop_line "$C_SOUL" "$SOUL_APPROVAL_BLANK"
assert_reject '팀원의 승인: SOUL.md의 설명을 뺀 사본 격추' approval_violations 'SOUL의 설명' \
  drop_line "$C_SOUL" "$SOUL_APPROVAL_INTRO"
assert_reject '팀원의 승인: SOUL.md의 칸을 채운 템플릿 격추' approval_violations 'SOUL의 빈 칸' \
  sub_in "$C_SOUL" "$SOUL_APPROVAL" "$SOUL_APPROVAL_BLANK" "$SOUL_APPROVAL_BLANK 불필요"
assert_reject '팀원의 승인: SOUL.md에 모를 때 불필요로 적게 바꾼 사본 격추' approval_violations 'SOUL의 설명' \
  sub_in "$C_SOUL" "$SOUL_APPROVAL" '모르면 비워 둔다.' '모르면 `불필요`로 적는다.'
assert_reject '팀원의 승인: SOUL.md의 절에 규칙을 더한 사본 격추' approval_violations 'SOUL의 순서와 행의 수' \
  add_after "$C_SOUL" "$SOUL_APPROVAL_BLANK" '- 급할 때: 승인 없이 머지를 요청한다.'
assert_reject '팀원의 승인: 적용할 때 칸을 채우지 않게 바꾼 사본 격추' approval_violations '칸을 채우는 단계' \
  sub_in "$C_SKILL" "$APPLY" ' `팀원의 승인` 칸에는 `필요`나 `불필요`를 적고, 모르면 비워 둔다.' ''

# --- Copilot 리뷰 (issue #191) ---

Q_COPILOT='### Copilot 리뷰'
COPILOT_LEAD='PR의 리뷰 요청, 요청 기록, 리뷰를 보고 아래 넷 가운데 하나로 정한다. 위에서부터 보아 먼저 맞는 것을 쓴다.'
COPILOT_TABLE='| PR에서 본 것 | 상태 | 할 일 |
|--------------|------|-------|
| 아직 리뷰하지 않은 요청이 있다 | 끝나지 않음 | 머지를 요청하지 않고 끝나지 않았다고 알린다 |
| 리뷰가 있다 | 끝남 | 머지 요청에 리뷰한 커밋을 적는다 |
| 요청한 기록만 있다 | 끝나지 않음 | 머지를 요청하지 않고 끝나지 않았다고 알린다 |
| 요청한 기록도 리뷰도 없다 | 요청된 적 없음 | 머지 요청에 Copilot 리뷰가 없다고 적는다 |'
COPILOT_RULES='- **하지 못한 리뷰**: 오류로 리뷰하지 못했다는 글은 리뷰로 세지 않는다.
- **고친 커밋**: 고친 커밋의 Copilot 리뷰는 따로 요구하지 않는다. 앞 커밋에서 끝난 리뷰도 끝난 것으로 본다.'

copilot_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$Q_COPILOT")"
  has_line "$s" "$COPILOT_LEAD" || echo '첫 문단'
  # 위에서부터 먼저 맞는 행을 쓰므로 행의 순서까지 견준다.
  [ "$(printf '%s\n' "$s" | grep '^|')" = "$COPILOT_TABLE" ] || echo '상태 표'
  lost_rules "$s" "$COPILOT_RULES"
  [ "$s" = "$(printf '%s\n' '' "$COPILOT_LEAD" '' "$COPILOT_TABLE" '' "$COPILOT_RULES")" ] || echo '순서와 행의 수'
}

assert_clean 'Copilot 리뷰: 상태를 정하는 네 행의 순서와 두 항목' copilot_violations
drop_cases 'Copilot 리뷰' copilot_violations '상태 표' <<LIST
$(printf '%s\n' "$COPILOT_TABLE" | sed 1,2d)
LIST
rule_cases 'Copilot 리뷰' copilot_violations <<LIST
$COPILOT_RULES
LIST
assert_reject 'Copilot 리뷰: 첫 두 행의 순서를 바꾼 사본 격추' copilot_violations '상태 표' \
  move_after "$C_SKILL" '| 아직 리뷰하지 않은 요청이 있다 |' "$(printf '%s\n' "$COPILOT_TABLE" | grep -F -- '| 리뷰가 있다 |')"
assert_reject 'Copilot 리뷰: 예외를 더한 사본 격추' copilot_violations '순서와 행의 수' \
  add_after "$C_SKILL" "$(printf '%s\n' "$COPILOT_RULES" | grep -F -- '- **고친 커밋**:')" '- **오래 걸릴 때**: 끝나지 않아도 머지를 요청한다.'
split_case 'Copilot 리뷰' copilot_violations "$COPILOT_TABLE"
block_case 'Copilot 리뷰' copilot_violations "$(printf '%s\n' "$COPILOT_RULES" | tail -n 1)"
section_cases 'Copilot 리뷰' copilot_violations "$Q_COPILOT" <<'LIST'
아래에서부터 보게 바꾼~첫 문단~위에서부터 보아 먼저 맞는 것을 쓴다.~아래에서부터 보아 먼저 맞는 것을 쓴다.
요청 기록을 보지 않게 바꾼~첫 문단~PR의 리뷰 요청, 요청 기록, 리뷰를 보고~PR의 리뷰 요청과 리뷰를 보고
요청이 남았는데 머지를 요청하게 바꾼~상태 표~| 아직 리뷰하지 않은 요청이 있다 | 끝나지 않음 | 머지를 요청하지 않고 끝나지 않았다고 알린다 |~| 아직 리뷰하지 않은 요청이 있다 | 끝나지 않음 | 머지를 요청하며 끝나지 않았다고 적는다 |
기록만 있는데 머지를 요청하게 바꾼~상태 표~| 요청한 기록만 있다 | 끝나지 않음 | 머지를 요청하지 않고 끝나지 않았다고 알린다 |~| 요청한 기록만 있다 | 끝나지 않음 | 머지를 요청하며 끝나지 않았다고 적는다 |
기록만 있는 것을 요청된 적 없음으로 보게 바꾼~상태 표~| 요청한 기록만 있다 | 끝나지 않음 |~| 요청한 기록만 있다 | 요청된 적 없음 |
끝나지 않았다고 알리지 않게 바꾼~상태 표~머지를 요청하지 않고 끝나지 않았다고 알린다~머지를 요청하지 않는다
리뷰한 커밋을 적지 않게 바꾼~상태 표~머지 요청에 리뷰한 커밋을 적는다~머지 요청에 적지 않는다
요청된 적이 없다는 것을 적지 않게 바꾼~상태 표~머지 요청에 Copilot 리뷰가 없다고 적는다~머지 요청에 적지 않는다
요청된 적이 없으면 머지를 요청하지 않게 바꾼~상태 표~머지 요청에 Copilot 리뷰가 없다고 적는다~머지를 요청하지 않고 Copilot 리뷰를 요청한다
오류를 리뷰로 세게 바꾼~하지 못한 리뷰~오류로 리뷰하지 못했다는 글은 리뷰로 세지 않는다.~오류로 리뷰하지 못했다는 글도 리뷰로 센다.
고친 커밋의 리뷰를 요구하게 바꾼~고친 커밋~고친 커밋의 Copilot 리뷰는 따로 요구하지 않는다. 앞 커밋에서 끝난 리뷰도 끝난 것으로 본다.~고친 커밋의 Copilot 리뷰도 끝나야 한다. 앞 커밋에서 끝난 리뷰는 끝난 것으로 보지 않는다.
LIST

# --- 머지 요청 (issue #191) ---

Q_MERGE='### 머지 요청'
# 하위 항목까지 문서에 적힌 순서대로 둔다.
MERGE_RULES='- **요청하는 때**: 머지 조건을 모두 채웠을 때만 소유자에게 머지를 요청하고 멈춘다.
- **적는 것**: 아래 넷을 모두 적는다.
  - PR 링크와 최신 커밋
  - 머지 조건마다의 확인 결과와 근거
  - Copilot 리뷰의 상태
  - 머지는 소유자가 직접 한다는 것
- **부족한 조건이 있을 때**: 머지를 요청하지 않고 부족한 조건을 모두 알린다. 지난번에 알린 것과 같으면 한 줄로 알린다.
  - 고쳐야 하는 것: 테스트 실패와 충돌처럼 고쳐야 채워지는 것은 고칠 파일과 함께 보여 주고 어떻게 할지 묻는다. 소유자가 고치라고 하면 `리뷰 지적의 조치`의 `PR 코멘트가 아닌 것`대로 리뷰 조치에 맡긴다. 두겠다고 하면 다시 묻지 않고 `PR 감시`로 기다린다.
  - 기다리는 것: 그 밖의 조건은 모두 `PR 감시`로 기다린다.'
NEVER_RULES='- **머지하지 않음**: bot과 워커는 PR을 머지하거나 자동 머지를 예약하지 않는다. 머지 조건을 모두 채웠거나 소유자가 동의하거나 머지하라고 해도 같다. 작업 브랜치의 커밋을 베이스 브랜치에 push하는 것도 머지로 본다.
  - 머지하라고 할 때: 소유자가 직접 해야 한다고 알리고 PR 링크를 준다.'

merge_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$Q_MERGE")"
  lost_rules "$s" "$MERGE_RULES"
  # 덧붙인 행과 자리를 옮긴 하위 항목을 찾으려고 절 전체를 순서까지 견준다. 머지하지 않음의 문장은 아래 묶음도 본다.
  [ "$(printf '%s\n' "$s" | grep .)" = "$(printf '%s\n' "$MERGE_RULES" "$NEVER_RULES")" ] || echo '순서와 행의 수'
}

assert_clean '머지 요청: 요청하는 때, 적는 것 넷, 부족한 조건이 있을 때' merge_violations
rule_cases '머지 요청' merge_violations <<LIST
$MERGE_RULES
LIST
assert_reject '머지 요청: 예외를 더한 사본 격추' merge_violations '순서와 행의 수' \
  add_after "$C_SKILL" "$(printf '%s\n' "$MERGE_RULES" | sed -n 1p)" '  - 급할 때: 부족한 조건이 있어도 요청한다.'
section_cases '머지 요청' merge_violations "$Q_MERGE" <<'LIST'
하나가 모자라도 요청하게 바꾼~요청하는 때~머지 조건을 모두 채웠을 때만~머지 조건이 하나 모자라도
요청한 뒤 멈추지 않게 바꾼~요청하는 때~머지를 요청하고 멈춘다.~머지를 요청하고 이어서 진행한다.
적는 것을 골라 적게 바꾼~적는 것~아래 넷을 모두 적는다.~아래에서 필요한 것을 적는다.
조건마다의 결과 대신 모두 채웠다고만 적게 바꾼~머지 조건마다의 확인 결과와 근거~  - 머지 조건마다의 확인 결과와 근거~  - 머지 조건을 모두 채웠다는 것
부족한 조건이 있어도 요청하게 바꾼~부족한 조건이 있을 때~머지를 요청하지 않고 부족한 조건을 모두 알린다.~부족한 조건을 모두 적어 머지를 요청한다.
부족한 조건을 알리지 않게 바꾼~부족한 조건이 있을 때~머지를 요청하지 않고 부족한 조건을 모두 알린다.~머지를 요청하지 않는다.
부족한 조건을 하나만 알리게 바꾼~부족한 조건이 있을 때~부족한 조건을 모두 알린다.~부족한 조건을 하나만 알린다.
지난번과 같으면 알리지 않게 바꾼~부족한 조건이 있을 때~같으면 한 줄로 알린다.~같으면 알리지 않는다.
고쳐야 하는 것을 묻지 않고 고치게 바꾼~고쳐야 하는 것~고칠 파일과 함께 보여 주고 어떻게 할지 묻는다. 소유자가 고치라고 하면~고칠 파일과 함께 보여 주고 묻지 않은 채
고칠 파일을 보여 주지 않게 바꾼~고쳐야 하는 것~고쳐야 채워지는 것은 고칠 파일과 함께 보여 주고 어떻게~고쳐야 채워지는 것은 어떻게
리뷰 지적과 같은 명령으로 맡기게 바꾼~고쳐야 하는 것~`리뷰 지적의 조치`의 `PR 코멘트가 아닌 것`대로 리뷰 조치에 맡긴다.~`리뷰 지적의 조치`의 PR 코멘트의 지적과 같은 명령으로 리뷰 조치에 맡긴다.
두겠다고 한 것을 다시 묻게 바꾼~고쳐야 하는 것~두겠다고 하면 다시 묻지 않고~두겠다고 하면 PR을 확인할 때마다 다시 묻고
두겠다고 하면 기다리지 않게 바꾼~고쳐야 하는 것~다시 묻지 않고 `PR 감시`로 기다린다.~다시 묻지 않고 끝낸다.
기다리는 것을 감시하지 않게 바꾼~기다리는 것~그 밖의 조건은 모두 `PR 감시`로 기다린다.~그 밖의 조건은 모두 소유자가 다시 말할 때까지 확인하지 않는다.
일부 조건만 기다리게 바꾼~기다리는 것~그 밖의 조건은 모두~승인이나 끝나지 않은 리뷰와 상태 체크는
LIST

# --- 머지하지 않음 (issue #191) ---

WRITE_NEVER='- **하지 않는 외부 쓰기**: 머지와 자동 머지 예약은 소유자가 승인해도 하지 않고 워커에게도 시키지 않는다. `## PR 뒤의 조율`의 `머지하지 않음`을 따른다.'
REVIEW_NEVER="$(printf '%s\n' "$REVIEW_NOTE" | grep -F -- '- GitHub 쓰기는 ')"

never_violations() {
  local f="$1/SKILL.md" s w
  s="$(sec "$f" "$Q_MERGE")"
  lost_rules "$s" "$NEVER_RULES"
  [ "$(under "$s" '- **머지하지 않음**:')" = "$(printf '%s\n' "$NEVER_RULES" | sed 1d)" ] || echo '머지하지 않음의 하위 항목'
  w="$(sec "$f" "$A_WRITE")"
  has_line "$w" "$WRITE_NEVER" || echo '하지 않는 외부 쓰기'
  [ -z "$(under "$w" '- **하지 않는 외부 쓰기**:')" ] || echo '하지 않는 외부 쓰기의 하위 항목'
  has_line "$(fence "$(sec "$f" "$Q_REVIEW")" 1)" "$REVIEW_NEVER" || echo '리뷰 조치의 문구'
}

assert_clean '머지하지 않음: bot과 워커, 외부 쓰기의 항목, 리뷰 조치의 문구' never_violations
rule_cases '머지하지 않음' never_violations <<LIST
$NEVER_RULES
LIST
section_cases '머지하지 않음' never_violations "$Q_MERGE" <<'LIST'
소유자가 동의하면 머지하게 바꾼~머지하지 않음~소유자가 동의하거나 머지하라고 해도 같다.~소유자가 머지하라고 해도 같다. 소유자가 동의하면 머지한다.
머지하라고 하면 머지하게 바꾼~머지하지 않음~소유자가 동의하거나 머지하라고 해도 같다.~소유자가 동의해도 같다. 소유자가 머지하라고 하면 머지한다.
조건을 모두 채우면 머지하게 바꾼~머지하지 않음~머지 조건을 모두 채웠거나 소유자가~머지 조건을 모두 채우면 머지한다. 채우지 못했으면 소유자가
자동 머지 예약을 허용한~머지하지 않음~PR을 머지하거나 자동 머지를 예약하지 않는다.~PR을 머지하지 않는다. 자동 머지는 예약해도 된다.
워커를 뺀~머지하지 않음~bot과 워커는 PR을~bot은 PR을
bot을 뺀~머지하지 않음~bot과 워커는 PR을~워커는 PR을
베이스 브랜치 push를 뺀~머지하지 않음~ 작업 브랜치의 커밋을 베이스 브랜치에 push하는 것도 머지로 본다.~
머지하라고 하면 대신 하게 바꾼~머지하라고 할 때~소유자가 직접 해야 한다고 알리고 PR 링크를 준다.~bot이 머지하고 결과를 알린다.
LIST
assert_reject '머지하지 않음: 예외를 더한 사본 격추' never_violations '머지하지 않음의 하위 항목' \
  add_after "$C_SKILL" "$(printf '%s\n' "$NEVER_RULES" | sed -n 1p)" '  - 소유자가 자리를 비울 때: bot이 머지한다.'
assert_reject '머지하지 않음: 하지 않는 외부 쓰기를 뺀 사본 격추' never_violations '하지 않는 외부 쓰기' \
  drop_line "$C_SKILL" "$WRITE_NEVER"
assert_reject '머지하지 않음: 하지 않는 외부 쓰기에 예외를 더한 사본 격추' never_violations '하지 않는 외부 쓰기의 하위 항목' \
  add_after "$C_SKILL" "$WRITE_NEVER" '  - 급할 때: 소유자가 승인하면 한다.'
section_cases '머지하지 않음' never_violations "$A_WRITE" <<'LIST'
승인하면 할 수 있는 외부 쓰기로 바꾼~하지 않는 외부 쓰기~소유자가 승인해도 하지 않고 워커에게도~소유자가 승인하면 하고 워커에게는
워커에게는 시킬 수 있게 바꾼~하지 않는 외부 쓰기~하지 않고 워커에게도 시키지 않는다.~하지 않고 워커에게 시킨다.
외부 쓰기에서 자동 머지 예약을 뺀~하지 않는 외부 쓰기~머지와 자동 머지 예약은 소유자가~머지는 소유자가
LIST
section_cases '머지하지 않음' never_violations "$Q_REVIEW" <<'LIST'
리뷰 조치의 문구에서 머지 금지를 뺀~리뷰 조치의 문구~ 머지와 자동 머지 예약은 승인이 있어도 하지 않는다.~
LIST

# --- PR 뒤의 절 (issue #191) ---

AFTER_HEADINGS='### 정식 PR 전환
### PR 감시
### PR을 확인할 때
### 리뷰 지적의 조치
### 머지 조건
### 팀원의 승인
### Copilot 리뷰
### 머지 요청'
# `이름~파일~그 이름이 있는 절` — PR 뒤의 조율이 이름으로 가리키는 항목이다.
AFTER_ITEMS="순서 9와 10의 모델~SKILL.md~$M_SWAP
구현으로 돌아갈 때의 벤더~SKILL.md~$M_SWAP
찾는 순서~SKILL.md~$M_SWAP
견줄 워커~SKILL.md~$R_AUDIT
PR 뒤에 고친 커밋~SKILL.md~$A_PUSH
PR 코멘트가 아닌 것~SKILL.md~$Q_REVIEW
승인으로 세는 것~SKILL.md~$Q_APPROVAL
부족한 조건이 있을 때~SKILL.md~$Q_MERGE
머지하지 않음~SKILL.md~$Q_MERGE
결정 기록에 없는 결정~templates/completion-report-template.md~## 건너뛴 것과 남은 것"
# 다른 절의 제목으로 가리키는 것이다.
AFTER_TITLES="$R_FAIL
$A_PUSH"
W_VERIFY='### 구현 검증'

# item_in <본문> <이름> — 첫 칸에서 시작하는 `- **이름**:` 항목이 있는지 본다.
item_in() { printf '%s\n' "$1" | P="- **$2**:" awk 'index($0, ENVIRON["P"]) == 1 { hit = 1 } END { exit !hit }'; }

after_pr_violations() {
  local name file place titles
  [ "$(sec "$1/SKILL.md" "$AFTER" | awk '/^[[:space:]]*```/ { code = !code } !code && /^#/')" = "$AFTER_HEADINGS" ] || echo '제목 목록'
  while IFS='~' read -r name file place; do
    item_in "$(sec "$1/$file" "$place")" "$name" || echo "가리키는 항목: ${name}"
  done <<LIST
$AFTER_ITEMS
LIST
  titles="$(awk '/^[[:space:]]*```/ { code = !code } !code && /^#/' "$1/SKILL.md")"
  while IFS= read -r name; do
    has_line "$titles" "$name" || echo "가리키는 절: ${name#\#\#\# }"
  done <<LIST
$AFTER_TITLES
LIST
  item_in "$(sec "$ISSUE_WORK" "$W_VERIFY")" '바뀌었는지의 판별' || echo '원본의 바뀌었는지의 판별'
}

assert_clean 'PR 뒤의 절: 제목 여덟의 순서와 이름으로 가리키는 것' after_pr_violations
while IFS= read -r line; do
  assert_reject "PR 뒤의 절: 제목을 뺀 사본 격추 (${line#\#\#\# })" after_pr_violations '제목 목록' drop_line "$C_SKILL" "$line"
done <<LIST
$AFTER_HEADINGS
LIST
assert_reject 'PR 뒤의 절: 절을 더한 사본 격추' after_pr_violations '제목 목록' \
  add_after "$C_SKILL" "$(printf '%s\n' "$NEVER_RULES" | tail -n 1)" '### 자동 머지'
assert_reject 'PR 뒤의 절: 하위 절을 더한 사본 격추' after_pr_violations '제목 목록' \
  add_after "$C_SKILL" "$(printf '%s\n' "$NEVER_RULES" | tail -n 1)" '#### 급할 때'
assert_reject 'PR 뒤의 절: 두 절의 순서를 바꾼 사본 격추' after_pr_violations '제목 목록' \
  swap_line "$C_SKILL" "$Q_COPILOT" "$Q_MERGE"
while IFS='~' read -r name file place; do
  assert_reject "PR 뒤의 절: 가리키는 항목의 이름을 바꾼 사본 격추 (${name})" after_pr_violations "가리키는 항목: ${name}" \
    sub_in "$COPY/$file" "$place" "- **${name}**:" "- **바꾼 이름**:"
done <<LIST
$AFTER_ITEMS
LIST
while IFS= read -r line; do
  assert_reject "PR 뒤의 절: 가리키는 절의 제목을 바꾼 사본 격추 (${line#\#\#\# })" after_pr_violations "가리키는 절: ${line#\#\#\# }" \
    swap_line "$C_SKILL" "$line" '### 바꾼 이름'
done <<LIST
$AFTER_TITLES
LIST
assert_reject 'PR 뒤의 절: issue-work가 바뀌었는지의 판별의 이름을 바꾸면 어긋남을 찾음' after_pr_violations '원본의 바뀌었는지의 판별' \
  rename_heading ISSUE_WORK '- **바뀌었는지의 판별**:' '- **바뀐 것의 판별**:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

# --- 절의 순서 (issue #182) ---

SKILL_HEADINGS='## 개요
## 관련 skill
## 참조 문서
## 진행 순서
## 모델 선택
## 워커 운영
## 멈추는 시점
## 대리 답변
## PR 뒤의 조율
## 결정 기록
## 보고
## bot에 적용하기'

heading_violations() {
  [ "$(awk '/^```/ { code = !code } !code && /^## /' "$1/SKILL.md")" = "$SKILL_HEADINGS" ] || echo '절의 순서'
}

assert_clean '절의 순서: 열두 절' heading_violations
assert_reject '절의 순서: 절의 이름을 바꾼 사본 격추' heading_violations '절의 순서' \
  sub_str "$C_SKILL" '## 보고' '## 알림'
assert_reject '절의 순서: PR 뒤의 조율을 뺀 사본 격추' heading_violations '절의 순서' \
  drop_line "$C_SKILL" '## PR 뒤의 조율'

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
