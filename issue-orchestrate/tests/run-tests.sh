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
# effort 이름은 소문자 낱말로 찾는다. LC_ALL=C 라 조사가 붙은 이름도 찾는다.
EFFORT_RE='none|minimal|low|medium|high|xhigh|max|ultra'

# 대상은 SKILL.md 와 templates/ 의 모든 파일이다. 뒤에 더하는 템플릿도 걸리도록 목록으로 적지 않는다.
name_violations() {
  (
    cd "$1" || { echo '디렉토리 없음'; exit; }
    { echo SKILL.md; find templates -type f; } | while IFS= read -r f; do
      [ -r "$f" ] || { echo "파일 없음: ${f}"; continue; }
      grep -iE "$NAME_RE" "$f" > /dev/null && echo "모델이나 도구 이름: ${f}"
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

# rename_origin <찾을 문자열> <바꿀 문자열> — issue-work 원본의 사본에서 이름을 바꾸고 그 사본을 원본으로 견준다.
rename_origin() {
  cp "$ISSUE_WORK" "$TMP/issue-work.md" && sub_in "$TMP/issue-work.md" '## 진행 방식' "$1" "$2" \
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
  rename_origin '  - 암묵지:' '  - 숨은 지식:'
ISSUE_WORK="$ROOT/../issue-work/SKILL.md"

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
