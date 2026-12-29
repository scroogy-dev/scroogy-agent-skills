#!/usr/bin/env bash
#
# sync-owned.sh — ai-workspace 가 소유한 파일과 구간을 설치본에서 템플릿 최신본으로 맞추고, 폐기한 규칙의 안내도 행을 지운다.
#
# SKILL.md update-3단계와 update-4단계 `#### 폐기한 규칙 행 정리`·`#### 표준 구간 최신화` 가 호출한다. 구간 교체는 같은 입력에
# 같은 결과가 나와야 하고 실패를 보고해야 해서 헬퍼로 둔다 (`.ai/10_rules/architecture.md` "디자인 원칙").
#
# 사용법:
#   sync-owned.sh --dirs <templates 디렉토리> <.ai 디렉토리>
#   sync-owned.sh --context <templates 디렉토리> <.ai 디렉토리>
#   sync-owned.sh --profile <dev|doc> <.ai 디렉토리>
#   sync-owned.sh --drop-rule <규칙 파일 경로> <.ai 디렉토리>
#
# --dirs (update-3):
#   없을 때만 복사: 30_contract·40_domain·50_adr·60_codebase·70_ledger 의 index.md, 40_domain/glossary.md
#   항상 최신본: 70_ledger/ledger-entry-template.md
#   구간 교체: 50_adr/index.md 의 `## 수명 주기`, 70_ledger/index.md 의 머리말과 `## 수명 주기`
# --context (update-4):
#   AI-CONTEXT.md 표준 섹션 4개를 본문 2번째 줄의 SSoT 선언에 맞는 템플릿으로 교체한다.
#   선언이 dev·doc 표준 문구가 아니면 고를 근거가 없어 실패로 보고한다.
# --profile (update-4):
#   AI-CONTEXT.md `## 프로젝트 도메인` 첫 표의 `profile` 행을 명시한 값의 한 행으로 맞춘다.
#   행이 없으면 표 끝에 넣고, 둘 이상이면 첫 행을 그 값으로 바꾸고 나머지를 지운다. 섹션이나 표가 없으면 실패로 보고한다.
# --drop-rule (update-4):
#   AI-CONTEXT.md `## 프로젝트 규칙` 첫 표가 규칙 표일 때 `파일` 칸(백틱·양끝 공백 제외)이 그 경로인 행을 모두 지운다. 경로는 `.ai/10_rules/<이름>.md` 형식이다.
#   규칙 표는 첫 행이 `파일`·`설명`·`사용 시점`(뒤의 확장 열 허용)이나 구버전 `파일`·`설명` 헤더이고 다음 행이 구분선인 표다.
#   안내도·섹션·규칙 표·행이 없으면 출력 없이 성공으로 끝난다. 경로가 든 표 행이 하나도 없으면 아래 구간 규칙의 형식 검사도 하지 않는다.
#   조회·쓰기·원문 출력 가운데 하나라도 실패하면 안내도를 원래 내용으로 두고 실패로 보고한다. 조회 실패를 지울 것이 없는 것으로 보지 않는다.
#
# 구간 규칙:
#   코드 펜스(앞 공백 3칸까지, 백틱·물결 3개 이상)와 HTML 주석 안의 제목은 제목으로 세지 않는다. 제목 앞 공백 3칸까지와 끝 공백은 무시한다.
#   닫히지 않은 코드 펜스·HTML 주석, 같은 제목 둘 이상, 템플릿에 구간 없음, 임시 결과 조립 실패는 실패이며 그 파일을 바꾸지 않는다.
#   없는 섹션은 파일 끝에 템플릿 순서로 추가한다. 템플릿에 없는 `###` 소제목은 원래 순서대로 템플릿 본문 뒤에 남긴다.
#   구간 끝의 빈 줄만 다르면 변경으로 보지 않는다.
#   지원하지 않는 형식: 아래 형식이 있으면 구간 경계를 정할 수 없어 그 파일을 바꾸지 않고 실패 행으로 보고한다.
#     코드 펜스 밖의 행을 보며 여는 행·닫는 행은 펜스 안으로 본다. HTML 주석 안의 행(주석 안 코드 펜스의 행 포함)도 감지해,
#     HTML 주석 안의 제목을 세지 않는 위 규칙과 범위가 다르다. 행은 줄 끝의 CR과 앞 공백 3칸까지를 뺀 뒤 본다.
#     여러 백틱 코드 스팬 속 주석 표식: 백틱 2개 이상으로 연 코드 스팬 안에 `<!--`·`-->`가 있는 행
#     탭 구분 제목: `#` 1~6개 바로 다음이 탭인 행
#     Setext 제목: `-`만 또는 `=`만으로 된 행이고 바로 앞 행이 코드 펜스 밖의 빈 줄(공백·탭만 있는 행 포함)이 아닌 행
#     ## 제목 뒤 # 제목: 첫 `## ` 제목(코드 펜스·HTML 주석 밖)보다 뒤에 있는 `# 제목`이나 `#`뿐인 행
#     줄 번호가 가장 작은 1건만 보고하고, 같은 행에 둘 이상이면 위 목록의 앞 형식을 보고한다.
#
# 출력: 바뀐 대상마다 1행. 경로는 .ai 기준 상대 경로이고 바뀐 내용이 없으면 출력하지 않는다.
#   교체: <경로>[ <구간>]
#   추가: <경로>[ <구간>]
#   삭제: <경로> 규칙 표 행 — <행 원문, 줄 끝의 CR 제외>
#   실패: <경로>[ <구간>] — <사유>
#   --drop-rule 이 `삭제:` 행을 표준 출력에 다 쓰지 못하면 안내도를 되돌리고 `실패:` 행을 표준 오류에 낸다. 앞에 나온 `삭제:` 행은 지워지지 않은 것이다.
# 종료 코드: 0 실패 없음 / 1 실패 1건 이상(다른 대상은 계속 처리) / 2 사용오류

set -o pipefail
export LC_ALL=C

usage() { sed -n '3,/^# 종료 코드:/p' "$0" | sed 's/^# \{0,1\}//'; }

# `## 프로젝트 규칙` 표의 헤더. check-context.sh 에 같은 사본이 있다. 행 검사와 행 삭제가 같은 표를 규칙 표로 봐야 하므로 함께 고친다 (tests/run-tests.sh 가 일치를 검사한다).
RULES_HEADER='파일/설명/사용 시점'
RULES_HEADER_LEGACY='파일/설명'

failures=0
serial=0

fail_line() { echo "실패: $1 — $2"; failures=$((failures + 1)); }

# 코드 펜스와 HTML 주석 상태를 한 행씩 추적하는 awk 함수. 호출 전의 `fence_ch`·`in_comment` 가 그 행이 펜스·주석 안인지 알려 준다.
# check-context.sh 에 같은 사본이 있다. 읽기와 쓰기가 같은 범위를 봐야 하므로 함께 고친다 (tests/run-tests.sh 가 일치를 검사한다).
MD_TRACK_AWK='
  function fence_run(s, ch,    n) {
    sub(/^ ? ? ?/, "", s)
    n = 0
    while (substr(s, n + 1, 1) == ch) n++
    fence_rest = substr(s, n + 1)
    return n
  }
  # 인라인 코드 안의 주석 표식은 주석으로 세지 않는다.
  function scan_comment(s,    p) {
    if (!in_comment) gsub(/`[^`]*`/, "", s)
    while (1) {
      if (in_comment) {
        p = index(s, "-->"); if (!p) return
        in_comment = 0; s = substr(s, p + 3)
      } else {
        p = index(s, "<!--"); if (!p) return
        in_comment = 1; s = substr(s, p + 4)
      }
    }
  }
  function md_track(line,    c, n) {
    if (fence_ch) {
      if (fence_run(line, fence_ch) >= fence_len && fence_rest ~ /^[[:space:]]*$/) fence_ch = ""
    } else if (in_comment) {
      scan_comment(line)
    } else if (line ~ /^ ? ? ?(```|~~~)/) {
      c = substr(line, match(line, /[`~]/), 1); n = fence_run(line, c)
      # 정보 문자열에 백틱이 있는 행은 펜스가 아니라 인라인 코드다.
      if (c == "`" && index(fence_rest, "`")) scan_comment(line)
      else { fence_ch = c; fence_len = n }
    } else {
      scan_comment(line)
    }
  }
'

# split_md <파일> <디렉토리> <제목 접두어>
# 파일을 제목 단위 조각으로 나눈다. <디렉토리>/0 은 첫 제목 앞, <디렉토리>/<k> 는 k번째 제목 구간이고
# <디렉토리>/titles 의 k번째 줄이 그 제목이다. 닫히지 않은 펜스·주석이 있으면 사유를 출력하고 1을 돌려준다.
split_md() {
  mkdir -p "$2" || return 1
  OUT_DIR="$2" HEAD="$3" awk "$MD_TRACK_AWK"'
    BEGIN {
      dir = ENVIRON["OUT_DIR"]; head = ENVIRON["HEAD"]
      k = 0; seg = dir "/0"; printf "" > seg
      titles = dir "/titles"; printf "" > titles
    }
    {
      line = $0; sub(/^ ? ? ?/, "", line)
      if (!fence_ch && !in_comment && index(line, head) == 1) {
        close(seg); k++; seg = dir "/" k
        t = line; sub(/[[:space:]]+$/, "", t); print t > titles
      }
      print > seg
      md_track($0)
    }
    END {
      if (fence_ch) { print "닫히지 않은 코드 펜스"; exit 1 }
      if (in_comment) { print "닫히지 않은 HTML 주석"; exit 1 }
    }
  ' "$1"
}

# unsupported_form <파일> — 구간 경계를 해석하지 못하는 형식이 있으면 `<형식 이름> (<줄 번호>행)` 을 출력하고 1을 돌려준다.
# 코드 펜스 밖의 행만 보며(여는 행·닫는 행은 펜스 안) HTML 주석 안의 행도 본다. 행은 줄 끝의 CR과 앞 공백 3칸까지를 뺀 뒤 본다.
# 줄 번호가 가장 작은 1건을 내고, 같은 행에 둘 이상이면 아래 판정 순서의 앞 형식을 낸다.
unsupported_form() {
  awk "$MD_TRACK_AWK"'
    # 행을 왼쪽부터 백틱 열 단위로 훑어 코드 스팬을 찾는다. 백틱 2개 이상으로 연 스팬 안에 주석 표식이 있으면 1.
    # 길이가 다른 백틱 열은 닫는 표식이 아니고, 짝이 없는 백틱 열은 글자로 두고 그 뒤부터 훑는다.
    function tick_span_marker(s,    len, i, j, n, m, body) {
      len = length(s); i = 1
      while (i <= len) {
        if (substr(s, i, 1) != "`") { i++; continue }
        n = 0; while (substr(s, i + n, 1) == "`") n++
        j = i + n; m = 0
        while (j <= len) {
          if (substr(s, j, 1) != "`") { j++; continue }
          m = 0; while (substr(s, j + m, 1) == "`") m++
          if (m == n) break
          j += m; m = 0
        }
        if (m != n) { i += n; continue }
        body = substr(s, i + n, j - i - n)
        if (n >= 2 && (index(body, "<!--") || index(body, "-->"))) return 1
        i = j + n
      }
      return 0
    }
    {
      bf = fence_ch; bc = in_comment
      md_track($0)
      fenced = (bf != "" || fence_ch != "")
      line = $0; sub(/^ ? ? ?/, "", line)
      sub(/\r$/, "", line)
      form = ""
      if (!fenced) {
        # 주석 표식이 없는 행은 스팬 안에도 표식이 없으므로 스팬을 훑지 않는다.
        if ((index(line, "<!--") || index(line, "-->")) && tick_span_marker(line)) form = "여러 백틱 코드 스팬 속 주석 표식"
        else if (line ~ /^##?#?#?#?#?\t/) form = "탭 구분 제목"
        else if (line ~ /^(-+|=+)[[:space:]]*$/ && NR > 1 && !prev_fenced && prev !~ /^[[:space:]]*$/) form = "Setext 제목"
        else if (seen_h2 && (line == "#" || index(line, "# ") == 1)) form = "## 제목 뒤 # 제목"
      }
      if (form != "") { print form " (" NR "행)"; found = 1; exit }
      if (bf == "" && !bc && index(line, "## ") == 1) seen_h2 = 1
      prev = $0; prev_fenced = fenced
    }
    END { exit found }
  ' "$1"
}

# trim_tail <파일> — 끝 빈 줄을 뺀 내용을 출력한다.
trim_tail() {
  awk 'NF { for (i = 1; i <= n; i++) print buf[i]; n = 0; print; next } { buf[++n] = $0 }' "$1"
}

# add_to <결과 파일> <명령>... — 명령 출력을 결과 파일 끝에 잇는다. 끊긴 결과를 설치본에 쓰면 사용자 내용을 잃으므로
# 실패하면 build_failed 를 세우고, 대상을 처리하는 함수가 쓰기 전에 확인한다.
add_to() {
  local dst="$1"
  shift
  { "$@" >> "$dst"; } 2>/dev/null || build_failed=1
}

# take_tmp <결과 파일> — add_to 로 만든 <결과 파일>.tmp 를 결과 파일로 옮긴다.
take_tmp() {
  mv "$1.tmp" "$1" 2>/dev/null || build_failed=1
}

# merge_section <설치본 구간> <템플릿 구간> <작업 디렉토리> — 템플릿 본문 뒤에 템플릿에 없는 `###` 소제목을 이어 출력한다.
merge_section() {
  local inst="$1" tpl="$2" d="$3" k=0 t
  split_md "$inst" "$d/i" '### ' >/dev/null || return 1
  split_md "$tpl" "$d/t" '### ' >/dev/null || return 1
  trim_tail "$tpl" || return 1
  while IFS= read -r t; do
    k=$((k + 1))
    grep -qxF -e "$t" "$d/t/titles" && continue
    echo || return 1
    trim_tail "$d/i/$k" || return 1
  done < "$d/i/titles"
}

# target_problem <경로> — 읽고 덮어쓸 수 없는 설치본이면 사유를 출력한다. 없는 파일은 문제로 보지 않는다.
target_problem() {
  if [ -L "$1" ] && [ ! -e "$1" ]; then echo '끊긴 심볼릭 링크'
  elif [ ! -e "$1" ]; then :
  elif [ ! -f "$1" ]; then echo '일반 파일이 아님'
  elif [ ! -r "$1" ]; then echo '읽을 수 없음'
  fi
}

# write_file <상대 경로> <원본> <대상> — 권한과 심볼릭 링크를 유지하려고 대상을 바꿔치지 않고 내용만 쓴다.
# 쓰기가 일부 진행된 뒤 실패하면 백업으로 되돌린다. 새 파일이었으면 지운다.
# 되돌리지 못하면 임시 디렉토리를 지우지 않고 백업 경로를 실패 행에 적는다.
write_file() {
  local bak=''
  mkdir -p "$(dirname "$3")" 2>/dev/null || { fail_line "$1" '디렉토리를 만들 수 없음'; return 1; }
  if [ -e "$3" ]; then
    serial=$((serial + 1)); bak="$TMP/bak.$serial"
    cp "$3" "$bak" 2>/dev/null || { fail_line "$1" '백업 실패'; return 1; }
  fi
  { cat "$2" > "$3"; } 2>/dev/null && return 0
  if [ -z "$bak" ]; then
    rm -f "$3"
  elif ! cmp -s "$bak" "$3" && ! { cat "$bak" > "$3"; } 2>/dev/null; then
    trap - EXIT
    fail_line "$1" "쓰기 실패, 복구 실패 (백업: ${bak})"
    return 1
  fi
  fail_line "$1" '쓰기 실패'
  return 1
}

# put_segment <설치본 구간> <새 구간> <결과 파일> — 끝 빈 줄만 다르면 설치본을 그대로 잇고 1을, 바꾸면 0을 돌려준다.
put_segment() {
  add_to "$1.trim" trim_tail "$1"
  if cmp -s "$1.trim" "$2"; then
    add_to "$3" cat "$1"
    return 1
  fi
  add_to "$3" cat "$2"
  add_to "$3" echo
}

# sync_sections <상대 경로> <템플릿 파일> <head|nohead> <제목>...
# 대상 구간을 교체하거나 추가한다. 실패가 하나라도 있으면 그 파일을 바꾸지 않고 실패 행만 낸다.
sync_sections() {
  local rel="$1" tpl="$2" head="$3"
  shift 3
  local target="$AI/$rel" why bad=0 k t n seg want last_changed=0
  serial=$((serial + 1))
  local w="$TMP/$serial"
  mkdir -p "$w"
  build_failed=0

  why="$(target_problem "$target")"
  [ -z "$why" ] || { fail_line "$rel" "$why"; return; }
  why="$(unsupported_form "$target")" || { fail_line "$rel" "지원하지 않는 형식: ${why}"; return; }
  [ -r "$tpl" ] || { fail_line "$rel" '템플릿 없음'; return; }
  why="$(split_md "$target" "$w/inst" '## ')" || { fail_line "$rel" "$why"; return; }
  why="$(split_md "$tpl" "$w/tpl" '## ')" || { fail_line "$rel" "템플릿: ${why}"; return; }

  if [ "$head" = head ]; then
    [ -s "$w/inst/titles" ] || { fail_line "$rel 머리말" '`##` 제목이 없어 경계를 정할 수 없음'; bad=1; }
    [ -s "$w/tpl/titles" ] || { fail_line "$rel 머리말" '템플릿에 구간 없음'; bad=1; }
  fi
  for t in "$@"; do
    n="$(grep -cxF -e "$t" "$w/inst/titles")"
    [ "$n" -le 1 ] || { fail_line "$rel $t" "같은 제목이 ${n}개"; bad=1; }
    n="$(grep -cxF -e "$t" "$w/tpl/titles")"
    [ "$n" -eq 1 ] || { fail_line "$rel $t" '템플릿에 구간 없음'; bad=1; }
  done
  [ "$bad" -eq 0 ] || return

  : > "$w/out"; : > "$w/log"
  if [ "$head" = head ]; then
    add_to "$w/new" trim_tail "$w/tpl/0"
    if put_segment "$w/inst/0" "$w/new" "$w/out"; then
      add_to "$w/log" echo "교체: $rel 머리말"
    fi
  else
    add_to "$w/out" cat "$w/inst/0"
  fi

  k=0
  while IFS= read -r seg; do
    k=$((k + 1))
    want=0
    for t in "$@"; do [ "$t" = "$seg" ] && want=1; done
    if [ "$want" -eq 0 ]; then
      add_to "$w/out" cat "$w/inst/$k"
      last_changed=0
      continue
    fi
    n="$(grep -nxF -e "$seg" "$w/tpl/titles" | cut -d: -f1)"
    merge_section "$w/inst/$k" "$w/tpl/$n" "$w/m$k" > "$w/new" || { fail_line "$rel $seg" '소제목을 나눌 수 없음'; return; }
    if put_segment "$w/inst/$k" "$w/new" "$w/out"; then
      add_to "$w/log" echo "교체: $rel $seg"
      last_changed=1
    else
      last_changed=0
    fi
  done < "$w/inst/titles"

  for t in "$@"; do
    grep -qxF -e "$t" "$w/inst/titles" && continue
    n="$(grep -nxF -e "$t" "$w/tpl/titles" | cut -d: -f1)"
    add_to "$w/out.tmp" trim_tail "$w/out"
    [ ! -s "$w/out.tmp" ] || add_to "$w/out.tmp" echo
    add_to "$w/out.tmp" trim_tail "$w/tpl/$n"
    add_to "$w/out.tmp" echo
    take_tmp "$w/out"
    add_to "$w/log" echo "추가: $rel $t"
    last_changed=1
  done

  if [ "$last_changed" -eq 1 ]; then
    add_to "$w/out.tmp" trim_tail "$w/out"
    take_tmp "$w/out"
  fi
  [ "$build_failed" -eq 0 ] || { fail_line "$rel" '임시 결과를 만들 수 없음'; return; }
  [ -s "$w/log" ] || return 0
  write_file "$rel" "$w/out" "$target" && cat "$w/log"
}

# copy_if_missing <상대 경로> — 설치본이 없을 때만 템플릿을 복사한다.
copy_if_missing() {
  local rel="$1" target="$AI/$1" src="$TPL/shared/.ai/$1" why
  why="$(target_problem "$target")"
  [ -z "$why" ] || { fail_line "$rel" "$why"; return; }
  [ ! -e "$target" ] || return 0
  [ -r "$src" ] || { fail_line "$rel" '템플릿 없음'; return; }
  write_file "$rel" "$src" "$target" && echo "추가: $rel"
}

# always_latest <상대 경로> — 설치본을 템플릿과 같게 맞춘다.
always_latest() {
  local rel="$1" target="$AI/$1" src="$TPL/shared/.ai/$1" why verb='교체'
  why="$(target_problem "$target")"
  [ -z "$why" ] || { fail_line "$rel" "$why"; return; }
  [ -r "$src" ] || { fail_line "$rel" '템플릿 없음'; return; }
  [ -e "$target" ] || verb='추가'
  ! cmp -s "$src" "$target" || return 0
  write_file "$rel" "$src" "$target" && echo "${verb}: $rel"
}

run_dirs() {
  local rel
  for rel in 30_contract/index.md 40_domain/index.md 40_domain/glossary.md 50_adr/index.md 60_codebase/index.md 70_ledger/index.md; do
    copy_if_missing "$rel"
  done
  always_latest 70_ledger/ledger-entry-template.md
  # 복사에 실패해 파일이 없으면 위에서 이미 보고했다.
  [ ! -e "$AI/50_adr/index.md" ] || sync_sections 50_adr/index.md "$TPL/shared/.ai/50_adr/index.md" nohead '## 수명 주기'
  [ ! -e "$AI/70_ledger/index.md" ] || sync_sections 70_ledger/index.md "$TPL/shared/.ai/70_ledger/index.md" head '## 수명 주기'
}

# ssot_line <파일> — H1 제목과 뒤 빈 줄을 뺀 본문의 2번째 줄을 출력한다 (check-context.sh 와 같은 기준).
ssot_line() {
  awk 'NR == 1 && /^# / { next } !s && NF { s = NR; next } s && NR == s + 1 { print; exit }' "$1"
}

run_context() {
  local target="$AI/AI-CONTEXT.md" line2 p why
  why="$(target_problem "$target")"
  [ -z "$why" ] || { fail_line AI-CONTEXT.md "$why"; return; }
  [ -e "$target" ] || { fail_line AI-CONTEXT.md '파일 없음'; return; }
  why="$(unsupported_form "$target")" || { fail_line AI-CONTEXT.md "지원하지 않는 형식: ${why}"; return; }
  line2="$(ssot_line "$target")"
  if [ "$line2" = "$(ssot_line "$TPL/doc/.ai/AI-CONTEXT.md" 2>/dev/null)" ]; then p=doc
  elif [ "$line2" = "$(ssot_line "$TPL/dev/.ai/AI-CONTEXT.md" 2>/dev/null)" ]; then p=dev
  else
    fail_line AI-CONTEXT.md '본문 2번째 줄이 표준 SSoT 선언이 아님'
    return
  fi
  sync_sections AI-CONTEXT.md "$TPL/$p/.ai/AI-CONTEXT.md" nohead \
    '## .ai 디렉토리 구조' '## 에이전트 운영 지침' '## Git 정책' '## 이슈 작업 워크플로우'
}

# set_profile_row <구간 파일> <값> <결과 파일> — 첫 표의 `profile` 행을 맞춘 구간을 쓰고 same·replace·add·none 중 하나를 출력한다.
# check-context.sh 의 profile_state 와 같은 범위를 본다. 값이 같은 행은 표기가 달라도 그대로 둔다.
set_profile_row() {
  VALUE="$2" OUT_FILE="$3" awk "$MD_TRACK_AWK"'
    function cell(line, i,    c, v) {
      split(line, c, "|")
      v = c[i]
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
      return v
    }
    BEGIN {
      value = ENVIRON["VALUE"]; dest = ENVIRON["OUT_FILE"]
      row = "| profile | " value " |"
      printf "" > dest
    }
    {
      out = $0; keep = 1
      if (!ended && !fence_ch && !in_comment && $0 ~ /^\|/) {
        table = 1
        if (cell($0, 2) == "profile") {
          rows++
          if (rows > 1) { keep = 0; changed = 1 }
          else if (cell($0, 3) != value) { out = row; changed = 1 }
        }
      } else if (table && !ended) {
        ended = 1
        if (!rows) { print row > dest; added = 1 }
      }
      if (keep) print out > dest
      md_track($0)
    }
    END {
      if (table && !ended && !rows) { print row > dest; added = 1 }
      print (!table ? "none" : added ? "add" : changed ? "replace" : "same")
    }
  ' "$1"
}

run_profile() {
  local rel=AI-CONTEXT.md target="$AI/AI-CONTEXT.md" w="$TMP/profile" why n k=0 sec=0 state verb t
  build_failed=0
  why="$(target_problem "$target")"
  [ -z "$why" ] || { fail_line "$rel profile" "$why"; return; }
  [ -e "$target" ] || { fail_line "$rel profile" '파일 없음'; return; }
  why="$(unsupported_form "$target")" || { fail_line "$rel profile" "지원하지 않는 형식: ${why}"; return; }
  why="$(split_md "$target" "$w" '## ')" || { fail_line "$rel profile" "$why"; return; }
  n="$(grep -cxF -e '## 프로젝트 도메인' "$w/titles")"
  [ "$n" -ge 1 ] || { fail_line "$rel profile" '`## 프로젝트 도메인` 섹션 없음'; return; }
  [ "$n" -eq 1 ] || { fail_line "$rel profile" "같은 제목이 ${n}개"; return; }
  sec="$(grep -nxF -e '## 프로젝트 도메인' "$w/titles" | cut -d: -f1)"
  state="$(set_profile_row "$w/$sec" "$VALUE" "$w/new")" || state=''
  case "$state" in
    same) return 0 ;;
    add) verb='추가' ;;
    replace) verb='교체' ;;
    none) fail_line "$rel profile" '`## 프로젝트 도메인` 표 없음'; return ;;
    *) fail_line "$rel profile" '구간을 고칠 수 없음'; return ;;
  esac
  add_to "$w/out" cat "$w/0"
  while IFS= read -r t; do
    k=$((k + 1))
    if [ "$k" -eq "$sec" ]; then add_to "$w/out" cat "$w/new"; else add_to "$w/out" cat "$w/$k"; fi
  done < "$w/titles"
  [ "$build_failed" -eq 0 ] || { fail_line "$rel profile" '임시 결과를 만들 수 없음'; return; }
  write_file "$rel profile" "$w/out" "$target" && echo "${verb}: $rel profile"
}

# drop_rule_rows <구간 파일> <규칙 파일 경로> <결과 파일> — 첫 표가 규칙 표이면 `파일` 칸이 그 경로인 행을 뺀 구간을 쓰고, 뺀 행을 줄 끝의 CR까지 그대로 출력한다.
# 헤더와 칸을 견주는 기준은 check-context.sh 와 같다. 코드 펜스와 HTML 주석 안의 행은 표로 보지 않는다.
drop_rule_rows() {
  RULE="$2" OUT_FILE="$3" HEADER="$RULES_HEADER" LEGACY="$RULES_HEADER_LEGACY" awk "$MD_TRACK_AWK"'
    function trim(v) {
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
      return v
    }
    # 앞 세 칸의 이름과 순서를 본다. 그 뒤의 사용자 확장 열은 허용하고, 두 칸이면 구버전 헤더만 인정한다.
    function rules_header(line,    c, n, i, names) {
      n = split(line, c, "|")
      names = trim(c[2])
      for (i = 3; i <= n - 1 && i <= 4; i++) names = names "/" trim(c[i])
      return (n - 2 >= 3 && names == ENVIRON["HEADER"]) || (n - 2 == 2 && names == ENVIRON["LEGACY"])
    }
    # 칸마다 `-` 가 하나 이상이고 `:` 와 공백만 더 있으면 구분선이다. 마지막 `|` 뒤는 칸으로 세지 않는다.
    function delimiter(line,    c, n, i) {
      n = split(line, c, "|")
      if (trim(c[n]) == "") n--
      if (n < 2) return 0
      for (i = 2; i <= n; i++) if (c[i] !~ /-/ || c[i] !~ /^[-:[:space:]]+$/) return 0
      return 1
    }
    BEGIN { rule = ENVIRON["RULE"]; dest = ENVIRON["OUT_FILE"]; printf "" > dest }
    {
      hide = (fence_ch != "" || in_comment)
      gone = 0
      if (!hide && !ended && $0 ~ /^\|/) {
        table++
        if (table == 1) rules = rules_header($0)
        else if (table == 2) rules = (rules && delimiter($0))
        else if (rules) {
          split($0, c, "|")
          v = trim(c[2])
          gsub(/`/, "", v)
          gone = (v == rule)
        }
      } else if (table) ended = 1
      if (gone) print
      else print > dest
      md_track($0)
    }
  ' "$1"
}

# 명령의 실패와 `없음`을 구분한다. grep 은 종료 코드 1만 `없음`이고 2 이상은 실패다.
# 쓰기 전에 할 수 있는 확인과 준비는 모두 쓰기 전에 끝내고, 쓴 뒤에는 준비한 원문을 내보내기만 한다.
run_drop_rule() {
  local what='AI-CONTEXT.md 규칙 표 행' target="$AI/AI-CONTEXT.md" w="$TMP/rule" bak="$TMP/bak.rule" why n k sec rc size_in size_out size_gone
  build_failed=0
  # 검색 권한이 없으면 안내도가 있어도 아래 -e 가 거짓이다.
  [ -x "$AI" ] || { fail_line "$what" '.ai 를 검색할 권한 없음'; return; }
  [ -e "$target" ] || [ -L "$target" ] || return 0
  why="$(target_problem "$target")"
  [ -z "$why" ] || { fail_line "$what" "$why"; return; }
  # 지울 행이 없는 안내도는 지원하지 않는 형식이 있어도 실패로 보고하지 않는다.
  # 두 검색을 파이프로 이으면 앞 검색의 실패가 뒤 검색의 `없음`에 가려지므로 나눠서 본다.
  rc=0
  grep '^|' "$target" > "$TMP/rule-rows" || rc=$?
  [ "$rc" -le 1 ] || { fail_line "$what" '표 행을 검색할 수 없음'; return; }
  rc=0
  grep -F -e "$VALUE" "$TMP/rule-rows" > /dev/null || rc=$?
  [ "$rc" -ne 1 ] || return 0
  [ "$rc" -eq 0 ] || { fail_line "$what" '경로가 든 행을 검색할 수 없음'; return; }
  why="$(unsupported_form "$target")" || { fail_line "$what" "지원하지 않는 형식: ${why:-판정하지 못함}"; return; }
  why="$(split_md "$target" "$w" '## ')" || { fail_line "$what" "${why:-판정하지 못함}"; return; }
  rc=0
  n="$(grep -cxF -e '## 프로젝트 규칙' "$w/titles")" || rc=$?
  { [ "$rc" -le 1 ] && [[ "$n" =~ ^[0-9]+$ ]]; } || { fail_line "$what" '규칙 섹션을 찾을 수 없음'; return; }
  [ "$n" -ge 1 ] || return 0
  [ "$n" -eq 1 ] || { fail_line "$what" "같은 제목이 ${n}개"; return; }
  { sec="$(grep -nxF -e '## 프로젝트 규칙' "$w/titles" | cut -d: -f1)" && [[ "$sec" =~ ^[0-9]+$ ]]; } || { fail_line "$what" '규칙 섹션의 위치를 알 수 없음'; return; }
  drop_rule_rows "$w/$sec" "$VALUE" "$w/new" > "$w/gone" || { fail_line "$what" '구간을 고칠 수 없음'; return; }
  [ -s "$w/gone" ] || return 0
  { n="$(grep -c '' "$w/titles")" && [[ "$n" =~ ^[0-9]+$ ]]; } || { fail_line "$what" '구간 수를 셀 수 없음'; return; }
  for ((k = 0; k <= n; k++)); do
    if [ "$k" -eq "$sec" ]; then add_to "$w/out" cat "$w/new"; else add_to "$w/out" cat "$w/$k"; fi
  done
  # 안내도 끝에 줄바꿈이 없으면 결과에도 붙이지 않는다. 배포 템플릿이 그런 파일이다.
  if [ -n "$(tail -c 1 "$target")" ]; then
    add_to "$w/out.tmp" awk '{ printf "%s%s", nl, $0; nl = "\n" }' "$w/out"
    take_tmp "$w/out"
  fi
  WHAT="$what" add_to "$w/log" awk '{ sub(/\r$/, ""); print "삭제: " ENVIRON["WHAT"] " — " $0 }' "$w/gone"
  cp "$target" "$bak" 2>/dev/null || build_failed=1
  [ "$build_failed" -eq 0 ] || { fail_line "$what" '임시 결과를 만들 수 없음'; return; }
  # 구간이 빠지거나 끝 줄바꿈이 바뀐 결과를 쓰지 않는다. 지운 행은 행마다 줄바꿈 하나를 붙여 두어 안내도 끝에 줄바꿈이 없어도 식이 맞는다.
  size_in="$(wc -c < "$target")" && size_out="$(wc -c < "$w/out")" && size_gone="$(wc -c < "$w/gone")" || size_in=''
  { [ -n "$size_in" ] && [ "$((size_out + size_gone))" -eq "$size_in" ]; } || { fail_line "$what" '결과의 크기가 맞지 않음'; return; }
  write_file "$what" "$w/out" "$target" || return
  { cat "$w/log"; } 2>/dev/null && return 0
  # 표준 출력에 쓰지 못한 때이므로 되돌린 뒤 표준 오류로 알린다.
  if ! { cat "$bak" > "$target"; } 2>/dev/null; then
    trap - EXIT
    fail_line "$what" "출력 실패, 복구 실패 (백업: ${bak})" >&2
    return
  fi
  fail_line "$what" '출력 실패' >&2
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  --dirs|--context|--profile|--drop-rule) mode="$1" ;;
  '') echo 'error: 모드가 필요합니다' >&2; usage >&2; exit 2 ;;
  *) echo "error: 알 수 없는 옵션 — $1" >&2; exit 2 ;;
esac
[ $# -eq 3 ] || { echo 'error: 인자 수가 맞지 않습니다' >&2; usage >&2; exit 2; }
if [ "$mode" = --profile ]; then
  VALUE="$2"
  case "$VALUE" in
    dev|doc) ;;
    *) echo "error: 프로파일은 dev·doc 중 하나입니다 — ${VALUE}" >&2; exit 2 ;;
  esac
elif [ "$mode" = --drop-rule ]; then
  VALUE="$2"
  [[ "$VALUE" =~ ^\.ai/10_rules/[^/]+\.md$ ]] || { echo "error: 규칙 파일 경로는 .ai/10_rules/<이름>.md 형식입니다 — ${VALUE}" >&2; exit 2; }
else
  TPL="$2"
  [ -d "$TPL" ] || { echo "error: templates 디렉토리가 없습니다 — $TPL" >&2; exit 2; }
fi
AI="$3"
[ -d "$AI" ] || { echo "error: .ai 디렉토리가 없습니다 — $AI" >&2; exit 2; }

TMP="$(mktemp -d)" || { echo 'error: 임시 디렉토리를 만들 수 없습니다' >&2; exit 2; }
trap 'rm -rf "$TMP"' EXIT

case "$mode" in
  --dirs) run_dirs ;;
  --context) run_context ;;
  --profile) run_profile ;;
  --drop-rule) run_drop_rule ;;
esac

[ "$failures" -eq 0 ] || exit 1
exit 0
