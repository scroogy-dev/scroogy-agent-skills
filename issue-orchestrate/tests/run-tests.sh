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

TMP="$(mktemp -d)"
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

# sub_all <파일> <찾을 문자열> <바꿀 문자열> — 모든 등장을 바꾼다. 바꿀 문자열에 찾을 문자열이 들면 안 된다.
sub_all() {
  sub_str "$1" "$2" "$3" || return 1
  while grep -F -- "$2" "$1" > /dev/null; do sub_str "$1" "$2" "$3" || return 1; done
}

# swap_str <파일> <문자열 1> <문자열 2> — 두 문자열의 첫 등장을 맞바꾼다.
swap_str() {
  sub_str "$1" "$2" '@@swap@@' && sub_str "$1" "$3" "$2" && sub_str "$1" '@@swap@@' "$3"
}

# drop_line <파일> <행> — 글자가 같은 행을 모두 지운다.
drop_line() {
  S="$2" awk '$0 == ENVIRON["S"] { hit = 1; next } { print } END { exit !hit }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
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

# assert_reject <설명> <검사 함수> <위반 행> <변형 명령...>
# 원본에 없던 위반이 사본에서 나와야 통과다. 원본이 이미 어긋나면 격추로 세지 않는다.
assert_reject() {
  local desc="$1" check="$2" want="$3" out; shift 3
  if "$check" "$ROOT" | grep -xF -- "$want" > /dev/null; then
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

assert_clean 'SOUL 구성: 제목 셋과 첫머리 세 행' soul_violations
assert_reject 'SOUL 구성: 절을 더한 사본 격추' soul_violations '제목 목록' \
  add_after "$C_SOUL" '- 강제 push' '## 보고 방식'
assert_reject 'SOUL 구성: 하위 절을 더한 사본 격추' soul_violations '제목 목록' \
  add_after "$C_SOUL" '- 강제 push' '### 예외'
assert_reject 'SOUL 구성: 예외 절 제목을 뺀 사본 격추' soul_violations '제목 목록' \
  drop_line "$C_SOUL" '## 단계별 모델 예외'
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

placeholder_violations() {
  local f="$1/templates/SOUL.md"
  [ -r "$f" ] || { echo '파일 없음'; return; }
  [ "$(grep -oE '<[^>]*>' "$f" | sort -u)" = "$SOUL_PLACEHOLDERS" ] || echo '자리표시자 집합'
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

SOUL_BAN_RULE='소유자가 그 건을 승인하기 전에는 아래를 하지 않는다.'
SOUL_BANS='- 기본 브랜치 push
- 머지
- 정식 PR 전환
- 이슈 본문 수정
- 이슈·PR 댓글
- 라벨 변경
- 강제 push'

ban_violations() {
  local s
  s="$(sec "$1/templates/SOUL.md" '## 금지 항목')"
  printf '%s\n' "$s" | grep -xF -- "$SOUL_BAN_RULE" > /dev/null || echo '금지 문장'
  [ "$(printf '%s\n' "$s" | grep -vxF -- "$SOUL_BAN_RULE" | grep .)" = "$SOUL_BANS" ] || echo '금지 목록'
}

assert_clean 'SOUL 금지 항목: 일곱의 닫힌 목록' ban_violations
while IFS= read -r item; do
  assert_reject "SOUL 금지 항목: 하나를 뺀 사본 격추 (${item#- })" ban_violations '금지 목록' drop_line "$C_SOUL" "$item"
done <<LIST
$SOUL_BANS
LIST
assert_reject 'SOUL 금지 항목: 하나를 더한 사본 격추' ban_violations '금지 목록' \
  add_after "$C_SOUL" '- 강제 push' '- 드래프트 PR 제출'
assert_reject 'SOUL 금지 항목: 하나를 예외 절로 옮긴 사본 격추' ban_violations '금지 목록' \
  move_after "$C_SOUL" '- 머지' '## 단계별 모델 예외'
assert_reject 'SOUL 금지 항목: 금지를 권고로 바꾼 사본 격추' ban_violations '금지 문장' \
  sub_str "$C_SOUL" '아래를 하지 않는다.' '아래를 하지 않아도 된다.'
assert_reject 'SOUL 금지 항목: 승인 조건을 뺀 사본 격추' ban_violations '금지 문장' \
  sub_str "$C_SOUL" '소유자가 그 건을 승인하기 전에는 ' ''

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
APPLY_FILES='- **고치지 않는 파일**: bot 폴더에서 `SOUL.md`와 `MEMORY.md` 밖의 파일은 고치지 않는다.'

apply_violations() {
  local s
  s="$(sec "$1/SKILL.md" "$APPLY")"
  [ "$(printf '%s\n' "$s" | sed -nE 's/^([0-9]+\. )\*\*([^*]+)\*\*:.*/\1\2/p')" = "$APPLY_STEPS" ] || echo '단계 순서'
  printf '%s\n' "$s" | grep -E '^3\. .*`templates/SOUL\.md`' > /dev/null || echo '템플릿 경로'
  printf '%s\n' "$s" | grep -E '^6\. .*`orca bot memory forget ' > /dev/null || echo '줄을 지우는 명령'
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
assert_reject '적용 안내: 조율 규칙을 MEMORY.md에 적게 바꾼 사본 격추' apply_violations 'MEMORY.md 기준' \
  sub_in "$C_SKILL" "$APPLY" '`MEMORY.md`에 적지 않는다.' '`MEMORY.md`에 적는다.'
assert_reject '적용 안내: 금지를 허용으로 약하게 바꾼 사본 격추' apply_violations 'MEMORY.md 기준' \
  sub_in "$C_SKILL" "$APPLY" '`MEMORY.md`에 적지 않는다.' '`MEMORY.md`에 적지 않아도 된다.'
assert_reject '적용 안내: MEMORY.md 기준을 개요로 옮긴 사본 격추' apply_violations 'MEMORY.md 기준' \
  move_after "$C_SKILL" "$APPLY_MEMORY" '## 개요'
assert_reject '적용 안내: 다른 파일을 고쳐도 되게 바꾼 사본 격추' apply_violations '고치지 않는 파일' \
  sub_in "$C_SKILL" "$APPLY" '밖의 파일은 고치지 않는다.' '밖의 파일은 고쳐도 된다.'

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
