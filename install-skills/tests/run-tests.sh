#!/usr/bin/env bash
#
# install-skills 회귀 테스트 러너 (외부 의존성 없음, ADR 0001).
#
# 1) verify-install.sh: 픽스처를 임시 디렉토리에 동적으로 만들고 exit code 를
#    기대값과 비교한다.
# 2) SKILL.md 스니펫 스모크: 본문 bash 블록(가드·스캔·헬퍼 탐색)을 추출해
#    픽스처에서 실행한다 — 문서의 실행 지침이 깨지면 여기서 감지된다.
# 3) 삭제 명령 검사: SKILL.md 의 `rm -rf`·`find … -delete` 가 경로 변수를 `${이름:?}` 로 쓰고,
#    변수가 비면 아무것도 지우지 않고 멈추는지 본다.
# 4) 변형 입력 재실행: rm 과 -rf 사이 공백만 다르게 쓴 SKILL.md 사본(한 칸·두 칸·탭·혼합)을 입력으로
#    이 러너 전체를 다시 실행해, 공백 표기가 달라도 전체 통과하는지 본다.
# 모두 통과하면 exit 0, 하나라도 실패하면 exit 1.
#
# 환경변수:
#   INSTALL_SKILLS_TEST_SKILL_MD  검사할 SKILL.md 경로(입력 SKILL.md). 없으면 러너 옆의 ../SKILL.md 를 쓴다.
#   INSTALL_SKILLS_TEST_NESTED    값이 있으면 변형 입력 구역만 건너뛴다. 재실행이 스스로 준다.
#
# 심링크 픽스처는 git 에 커밋하면 취약하므로 런타임에 생성한다.

set -o pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/../scripts/verify-install.sh"

if [ ! -x "$SCRIPT" ]; then
  echo "error: 검증 스크립트가 실행 가능하지 않음 — $SCRIPT" >&2
  exit 1
fi

pass=0
fail=0

# assert_exit <기대코드> <설명> <명령...>
assert_exit() {
  expected="$1"; desc="$2"; shift 2
  "$@" >/dev/null 2>&1
  got=$?
  if [ "$got" -eq "$expected" ]; then
    echo "ok     - $desc (exit $got)"
    pass=$((pass + 1))
  else
    echo "NOT OK - $desc (기대 $expected, 실제 $got)"
    fail=$((fail + 1))
  fi
}

sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT

# 대상 경로 <target> 에 skill <name> 의 정상 설치본을 만든다.
mk_skill() {
  mkdir -p "$1/$2"
  printf -- '---\nname: %s\n---\n예시 본문\n' "$2" > "$1/$2/SKILL.md"
}

# --- 정상 설치 → PASS ---
clean="$sandbox/clean"
mk_skill "$clean" "alpha"
mk_skill "$clean" "beta"
assert_exit 0 "정상 설치 → PASS" \
  "$SCRIPT" --target "$clean" alpha beta

# --- skill 누락 → FAIL ---
assert_exit 1 "누락 skill → FAIL" \
  "$SCRIPT" --target "$clean" alpha gamma

# --- SKILL.md 부재 → FAIL ---
no_md="$sandbox/no-md"
mkdir -p "$no_md/alpha"
assert_exit 1 "SKILL.md 부재 → FAIL" \
  "$SCRIPT" --target "$no_md" alpha

# --- tests/ 잔존 → FAIL ---
with_tests="$sandbox/with-tests"
mk_skill "$with_tests" "alpha"
mkdir -p "$with_tests/alpha/tests"
touch "$with_tests/alpha/tests/run-tests.sh"
assert_exit 1 "tests/ 잔존 → FAIL" \
  "$SCRIPT" --target "$with_tests" alpha

# --- *.test.* 잔존 → FAIL ---
with_testfile="$sandbox/with-testfile"
mk_skill "$with_testfile" "alpha"
touch "$with_testfile/alpha/helper.test.js"
assert_exit 1 "*.test.* 잔존 → FAIL" \
  "$SCRIPT" --target "$with_testfile" alpha

# --- 레거시 실제 디렉토리(비어있지 않음) → FAIL ---
legacy_real="$sandbox/legacy-real"
mkdir -p "$legacy_real"
touch "$legacy_real/leftover-skill-marker"
assert_exit 1 "레거시 실제 디렉토리 잔존 → FAIL" \
  "$SCRIPT" --target "$clean" --legacy-dir "$legacy_real" alpha beta

# --- 레거시 심링크 → PASS ---
legacy_link="$sandbox/legacy-link"
ln -s "$clean" "$legacy_link"
assert_exit 0 "레거시 심링크 → PASS" \
  "$SCRIPT" --target "$clean" --legacy-dir "$legacy_link" alpha beta

# --- 레거시 부재 → PASS ---
assert_exit 0 "레거시 부재 → PASS" \
  "$SCRIPT" --target "$clean" --legacy-dir "$sandbox/does-not-exist" alpha beta

# --- 빈 실제 디렉토리 레거시 → PASS (정리 권고 대상 아님) ---
legacy_empty="$sandbox/legacy-empty"
mkdir -p "$legacy_empty"
assert_exit 0 "레거시 빈 실제 디렉토리 → PASS" \
  "$SCRIPT" --target "$clean" --legacy-dir "$legacy_empty" alpha beta

# ============ SKILL.md 스니펫 스모크 테스트 ============

# 입력 SKILL.md: 러너가 검사하는 SKILL.md. INSTALL_SKILLS_TEST_SKILL_MD 에 경로가 있으면 그 파일을 쓴다.
SKILL_MD="${INSTALL_SKILLS_TEST_SKILL_MD:-$HERE/../SKILL.md}"
echo "# 입력 SKILL.md: $SKILL_MD"

# assert_out <기대출력> <설명> <명령...> — exit code 무시, stdout 만 비교
assert_out() {
  expected="$1"; desc="$2"; shift 2
  got="$("$@" 2>/dev/null)"
  if [ "$got" = "$expected" ]; then
    echo "ok     - $desc"
    pass=$((pass + 1))
  else
    echo "NOT OK - $desc (기대 [$expected], 실제 [$got])"
    fail=$((fail + 1))
  fi
}

# SKILL.md 에서 marker 를 포함한 줄부터 코드펜스 종료 직전까지 추출한다.
extract_snippet() {
  awk -v m="$1" 'index($0, m) {on=1} on && /^[[:space:]]*```/ {exit} on {print}' "$SKILL_MD"
}

snip_dir="$sandbox/snippets"
mkdir -p "$snip_dir"
extract_snippet "판별 가드 — */SKILL.md 가 0개면 중단" > "$snip_dir/guard.sh"
extract_snippet "기본: install-skills 자신 제외" > "$snip_dir/scan.sh"
extract_snippet "헬퍼 탐색: 홈 설치본 우선" > "$snip_dir/lookup.sh"

assert_exit 0 "스니펫 추출: 가드" test -s "$snip_dir/guard.sh"
assert_exit 0 "스니펫 추출: 스캔" test -s "$snip_dir/scan.sh"
assert_exit 0 "스니펫 추출: 헬퍼 탐색" test -s "$snip_dir/lookup.sh"

# --- 가드: 비-스킬 디렉토리(0건) → 중단, 단일 스킬 repo(1건) → 통과 ---
non_skill="$sandbox/non-skill"
mkdir -p "$non_skill"
assert_exit 1 "가드: 비-스킬 디렉토리(0건) → 중단" \
  bash -c 'cd "$1" && bash "$2"' _ "$non_skill" "$snip_dir/guard.sh"

single_skill="$sandbox/single-skill"
mk_skill "$single_skill" "solo"
assert_exit 0 "가드: 단일 스킬 repo(1건) → 통과" \
  bash -c 'cd "$1" && bash "$2"' _ "$single_skill" "$snip_dir/guard.sh"

# --- 가드: nullglob 켠 셸에서도 오작동 없이 판정 (source 로 셸 옵션을 유지한 채 실행) ---
assert_exit 1 "가드: nullglob 셸(0건) → 중단" \
  bash -c 'shopt -s nullglob; cd "$1" && . "$2"' _ "$non_skill" "$snip_dir/guard.sh"
assert_exit 0 "가드: nullglob 셸(1건) → 통과" \
  bash -c 'shopt -s nullglob; cd "$1" && . "$2"' _ "$single_skill" "$snip_dir/guard.sh"

# --- 스캔: 기본은 install-skills 자신 제외, self_install=true 면 포함 ---
scan_repo="$sandbox/scan-repo"
mk_skill "$scan_repo" "alpha"
mk_skill "$scan_repo" "install-skills"
assert_out "alpha" "스캔: 기본 — install-skills 자신 제외" \
  bash -c 'cd "$1" && bash "$2"' _ "$scan_repo" "$snip_dir/scan.sh"
assert_out "alpha
install-skills" "스캔: --self — 자기 자신 포함" \
  bash -c 'cd "$1" && self_install=true bash "$2"' _ "$scan_repo" "$snip_dir/scan.sh"

# --- 헬퍼 탐색: 홈 설치본 우선, 없으면 cwd 폴백 (스니펫 끝의 검증 호출까지 실행) ---
lookup_wrapper="$snip_dir/lookup-wrapper.sh"
cat > "$lookup_wrapper" <<'EOF'
#!/usr/bin/env bash
# T_HOME/T_CWD/T_TARGET/SNIP/EXPECT 는 러너가 env 로 주입한다.
HOME="$T_HOME"
target="$T_TARGET"
skills=(alpha beta)
cd "$T_CWD" || exit 9
. "$SNIP" || exit 4
if [ "$EXPECT" = "home" ]; then
  [ "$verify" = "$HOME/.claude/skills/install-skills/scripts/verify-install.sh" ] || exit 3
else
  [ "$verify" = "install-skills/scripts/verify-install.sh" ] || exit 3
fi
EOF

home_with="$sandbox/home-with"
mkdir -p "$home_with/.claude/skills/install-skills/scripts"
cp "$SCRIPT" "$home_with/.claude/skills/install-skills/scripts/verify-install.sh"
chmod +x "$home_with/.claude/skills/install-skills/scripts/verify-install.sh"

home_without="$sandbox/home-without"
mkdir -p "$home_without"

lookup_cwd="$sandbox/lookup-cwd"
mkdir -p "$lookup_cwd/install-skills/scripts"
cp "$SCRIPT" "$lookup_cwd/install-skills/scripts/verify-install.sh"
chmod +x "$lookup_cwd/install-skills/scripts/verify-install.sh"

assert_exit 0 "헬퍼 탐색: 홈 설치본 우선 선택" \
  env T_HOME="$home_with" T_CWD="$lookup_cwd" T_TARGET="$clean" SNIP="$snip_dir/lookup.sh" EXPECT=home \
  bash "$lookup_wrapper"
assert_exit 0 "헬퍼 탐색: 홈 부재 시 cwd 폴백" \
  env T_HOME="$home_without" T_CWD="$lookup_cwd" T_TARGET="$clean" SNIP="$snip_dir/lookup.sh" EXPECT=cwd \
  bash "$lookup_wrapper"

# ============ 삭제 명령 형태·빈 변수 실행 검사 ============
# SKILL.md 코드 펜스 안의 `rm -rf`·`find … -delete` 구간이 경로 변수를 모두 `${이름:?}`로 쓰는지,
# 변수가 비면 아무것도 지우지 않고 멈추는지 본다. rm·find 는 호출만 기록하는 함수로 바꿔 실행한다.

# record <판정 코드> <설명> <실패 사유> — 0 이면 통과로 센다.
record() {
  if [ "$1" -eq 0 ]; then
    echo "ok     - $2"
    pass=$((pass + 1))
  else
    echo "NOT OK - $2 ($3)"
    fail=$((fail + 1))
  fi
}

# delete_segments <파일> — 코드 펜스 안의 삭제 명령 구간을 "<종류>\t<줄>\t<판정>\t<구간>" 으로 출력한다.
# 종류는 rm(rm -rf, rm 과 -rf 사이는 공백·탭 한 칸 이상)·find(find … -delete), 판정은 ok·bad·syntax.
# 명령 경계는 줄 시작·`#` 뒤·`&&`·`;`·`|` 뒤이고, 구간은 다음 `&&`·`;`·`|` 직전이나 줄 끝까지다.
# 판정은 허용 목록이다: 모든 `$` 토큰이 `${이름:?}` 이고 그런 토큰이 1개 이상이면 변수 형태 통과, 아니면 bad.
# 변수 형태를 통과하면 `${이름:?}` 를 뺀 나머지 글자가 영문자·숫자·`_`·`.`·`/`·`*`·`-`·따옴표·공백·탭만일 때 ok,
# 그 밖의 글자(리디렉션·백틱·`\`·괄호 등)가 있으면 syntax 다. 빈 변수 실행은 ok 구간만 eval 한다.
delete_segments() {
  awk '
    function verdict(s,   i, t, good, r) {
      good = 0
      for (i = 1; i <= length(s); i++) {
        if (substr(s, i, 1) != "$") continue
        t = substr(s, i)
        if (match(t, /^[$][{][A-Za-z_][A-Za-z0-9_]*:[?][}]/)) { good++; i += RLENGTH - 1 }
        else return "bad"
      }
      if (!good) return "bad"
      r = s
      gsub(/[$][{][A-Za-z_][A-Za-z0-9_]*:[?][}]/, "", r)
      if (r ~ /[^A-Za-z0-9_.\/*'\''"[:blank:]-]/) return "syntax"
      return "ok"
    }
    /^[[:space:]]*```/ { fence = !fence; next }
    !fence { next }
    {
      n = split($0, part, /&&|;|[|]/)
      for (k = 1; k <= n; k++) {
        m = 1; cand[1] = part[k]; rest = part[k]
        while ((h = index(rest, "#")) > 0) { rest = substr(rest, h + 1); cand[++m] = rest }
        for (c = 1; c <= m; c++) {
          s = cand[c]; sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s)
          if (s ~ /^rm[[:space:]]+-rf([[:space:]]|$)/) kind = "rm"
          else if (s ~ /^find[[:space:]]/ && index(s, "-delete") > 0) kind = "find"
          else continue
          print kind "\t" NR "\t" verdict(s) "\t" s
        }
      }
    }
  ' "$1"
}

# del_run <작업 디렉토리> <호출 기록 파일> <구간> [이름=값 ...] — 구간을 eval 하고 종료 코드를 돌려준다.
del_run() {
  run_dir="$1"; run_log="$2"; run_seg="$3"; shift 3
  : > "$run_log"
  (cd "$run_dir" && env "$@" bash -c '
    __log=$1; __seg=$2
    rm() { echo rm >> "$__log"; }
    find() { echo find >> "$__log"; }
    eval "$__seg"' _ "$run_log" "$run_seg") </dev/null >/dev/null 2>&1
}

# shape_count <구간 목록 파일> <종류> — 그 종류의 "<구간 수> <위반 수>" 를 출력한다.
shape_count() {
  awk -F'\t' -v k="$2" '$1 == k { t++; if ($3 != "ok") b++ } END { print t + 0, b + 0 }' "$1"
}

# copy_lines <원본> <사본> <방식> <줄 번호...> — 지정한 줄만 방식대로 바꾼 사본을 만든다.
# 방식: redirect(줄 끝에 리디렉션), fix-s(${s:?} 를 alpha 로).
copy_lines() {
  cl_src="$1"; cl_dst="$2"; cl_mode="$3"; shift 3
  awk -v mode="$cl_mode" -v lines="$*" '
    BEGIN { n = split(lines, a, " "); for (i = 1; i <= n; i++) want[a[i]] = 1 }
    (FNR in want) {
      if (mode == "redirect") $0 = $0 " > should-not-create"
      else if (mode == "fix-s") sub(/[$][{]s:[?][}]/, "alpha")
    }
    { print }' "$cl_src" > "$cl_dst"
}

# changed_lines <원본> <사본> — 같은 줄 번호끼리 비교해 내용이 다른 줄 수를 출력한다(줄 수를 바꾸지 않는 사본 전용).
changed_lines() {
  awk 'NR == FNR { a[FNR] = $0; next } a[FNR] != $0 { c++ } END { print c + 0 }' "$1" "$2"
}

# --- fixture: 같은 추출·판정을 거쳐 위반으로 잡히는지 본다 (목록 들여쓰기 코드 펜스 포함) ---
fixture_dir="$sandbox/delete-fixtures"
mkdir -p "$fixture_dir"
fixture_no=0
# fixture_verdict <명령 한 줄> — 그 명령만 담은 코드 펜스를 만들고 "<종류> <판정>" 을 출력한다.
fixture_verdict() {
  fixture_no=$((fixture_no + 1))
  f="$fixture_dir/f$fixture_no.md"
  printf '1. 예시\n   ```bash\n   %s\n   ```\n' "$1" > "$f"
  delete_segments "$f" | awk -F'\t' '{ print $1, $3 }'
}

for cmd in \
  'rm -rf <target-skills-dir>/*' \
  "find \"\$target/\$s\" -name '*.test.*' -delete"; do
  got=$(fixture_verdict "$cmd")
  case "$cmd" in (find*) want='find bad' ;; (*) want='rm bad' ;; esac
  [ "$got" = "$want" ]
  record $? "형태 검사: 빈 값으로 실행할 수 없는 형태 fixture → 위반 검출 ($cmd)" "기대 [$want], 실제 [$got]"
done

for cmd in \
  'rm -rf "$target/$s"' \
  'rm -rf "$target/$s/tests"' \
  'rm -rf "${target}/x"' \
  'rm -rf "${target:?}/$s"' \
  'rm -rf "${target?}"/*'; do
  got=$(fixture_verdict "$cmd")
  [ "$got" = 'rm bad' ]
  record $? "형태 검사: 옛 형태 fixture → 위반 검출 ($cmd)" "기대 [rm bad], 실제 [$got]"
done

# 공백 변형: rm 과 -rf 사이가 여러 칸이거나 탭이어도 같은 rm -rf 명령으로 본다 (spec D7).
tab=$(printf '\t')
for cmd in \
  'rm  -rf "$target/$s"' \
  "rm${tab}-rf \"\$target/\$s\""; do
  got=$(fixture_verdict "$cmd")
  shown=$(printf '%s' "$cmd" | sed "s/${tab}/<탭>/g")
  [ "$got" = 'rm bad' ]
  record $? "형태 검사: 공백 변형 fixture → 위반 검출 ($shown)" "기대 [rm bad], 실제 [$got]"
done

# 허용하지 않는 구문: 변수 형태는 맞아도 리디렉션·명령 치환이 섞이면 실행 전에 구문 위반으로 거른다.
# shellcheck disable=SC2016 # 백틱을 펼치지 않고 그대로 fixture 에 넣는다
for cmd in \
  'rm -rf "${target:?}" > out' \
  'rm -rf "${target:?}/`echo x`"'; do
  got=$(fixture_verdict "$cmd")
  [ "$got" = 'rm syntax' ]
  record $? "형태 검사: 허용하지 않는 구문 fixture → 구문 위반 검출 ($cmd)" "기대 [rm syntax], 실제 [$got]"
done

# --- 빈 변수 실행: 형태를 통과한 구간만 실행한다. 형태 위반 구간과 추출 0건은 실패로 센다 ---
# empty_var_run <구간 목록 파일> <작업 디렉토리> <호출 기록 파일>
#   구간별 결과를 "<판정 코드>\t<설명>\t<실패 사유>" 로 출력한다(판정 코드 0 이면 통과).
empty_var_run() {
  evr_segs="$1"; evr_dir="$2"; evr_log="$3"
  if [ ! -s "$evr_segs" ]; then
    printf '1\t%s\t%s\n' "빈 변수 실행: SKILL.md 삭제 구간 추출" "구간 0건"
  fi
  while IFS="$(printf '\t')" read -r kind line verdict seg; do
    if [ "$kind" = rm ]; then where="SKILL.md:${line} rm -rf"; else where="SKILL.md:${line} find -delete"; fi
    if [ "$verdict" != ok ]; then
      printf '1\t%s\t%s\n' "빈 변수 실행: $where" "형태 위반($verdict)이라 실행하지 않음: $seg"
      continue
    fi
    vars=$(printf '%s\n' "$seg" | grep -oE '[$][{][A-Za-z_][A-Za-z0-9_]*:[?][}]' \
      | sed 's/^[$][{]//; s/:[?][}]$//' | sort -u)
    for v in $vars; do
      assigns=""
      for w in $vars; do
        if [ "$w" = "$v" ]; then assigns="$assigns $w="; else assigns="$assigns $w=x"; fi
      done
      # shellcheck disable=SC2086 # 이름=값 목록을 단어로 나눠 env 인자로 넘긴다
      del_run "$evr_dir" "$evr_log" "$seg" $assigns
      rc=$?
      calls=$(wc -l < "$evr_log" | tr -d ' ')
      [ "$rc" -ne 0 ] && [ "$calls" -eq 0 ]
      printf '%s\t%s\t%s\n' "$?" "빈 변수 실행: $where $v 빈 값 → 중단, 삭제 호출 0회" "종료 코드 $rc, 호출 ${calls}회"
    done
    assigns=""
    for w in $vars; do assigns="$assigns $w=x"; done
    # shellcheck disable=SC2086
    del_run "$evr_dir" "$evr_log" "$seg" $assigns
    calls=$(wc -l < "$evr_log" | tr -d ' ')
    [ "$calls" -eq 1 ]
    printf '%s\t%s\t%s\n' "$?" "빈 변수 실행: $where 변수 모두 채움 → 삭제 호출 1회" "호출 ${calls}회"
  done < "$evr_segs"
}

# --- 구간별 경로 변수: 삭제 예시의 경로 변수가 빠지면(고정 문자열로 바뀌는 등) 실패한다 (spec D8) ---
# 삭제 예시를 더하거나 빼면 기대값도 함께 고친다.
del_vars_want='rm:target
rm:s target
rm:s target
find:s target'

# seg_vars_match <구간 목록 파일> — 구간마다 "<종류>:<변수 이름(정렬, 공백 구분)>" 을 출력하고 기대값과 같으면 0.
# 변수 이름은 형태와 관계없이 `$이름`·`${이름…}` 을 모두 센다.
seg_vars_match() {
  svm_got=$(while IFS="$(printf '\t')" read -r kind line verdict seg; do
    names=$(printf '%s\n' "$seg" | grep -oE '[$][{]?[A-Za-z_][A-Za-z0-9_]*' \
      | sed 's/^[$][{]*//' | sort -u | tr '\n' ' ' | sed 's/ $//')
    printf '%s:%s\n' "$kind" "$names"
  done < "$1")
  printf '%s\n' "$svm_got"
  [ "$svm_got" = "$del_vars_want" ]
}

# delete_checks <SKILL.md> — SKILL.md 를 입력으로 받는 삭제 명령 검사(형태 검사 집계, 빈 변수 실행,
# 구문 위반 사본, 경로 변수 기대값, s 고정 사본)를 돌려 검사마다 record 한다. 사본은 모두 입력 SKILL.md 로 만든다.
delete_checks() {
  dc_md="$1"
  dc_dir=$(mktemp -d "$sandbox/checks.XXXXXX")
  seg_file="$dc_dir/delete-segments.tsv"
  delete_segments "$dc_md" > "$seg_file"

  for kind in rm find; do
    if [ "$kind" = rm ]; then label='rm -rf'; min=3; else label='find'; min=1; fi
    counts=$(shape_count "$seg_file" "$kind")
    total=${counts% *}; bad=${counts#* }
    [ "$total" -ge "$min" ] && [ "$bad" -eq 0 ]
    record $? "삭제 명령 형태($label): SKILL.md 구간 ${min}개 이상, 위반 0건" "구간 ${total}개, 위반 ${bad}건"
    awk -F'\t' -v k="$kind" '$1 == k && $3 != "ok" { print "  # 위반(" $3 ") SKILL.md:" $2 ": " $4 }' "$seg_file"
  done

  run_dir="$dc_dir/delete-run"
  mkdir -p "$run_dir"
  run_result="$dc_dir/delete-run-result.tsv"
  empty_var_run "$seg_file" "$run_dir" "$dc_dir/delete-run.log" > "$run_result"
  while IFS="$(printf '\t')" read -r code desc why; do
    record "$code" "$desc" "$why"
  done < "$run_result"

  # 사본의 대상 행은 문자열로 찾지 않고 구간 목록의 rm 구간 순서로 고른다(첫 번째가 2단계, 두 번째가 5단계).
  # 이 순서는 경로 변수 기대값 검사가 고정한다. 입력과 다른 줄 수가 1이 아니면 그 사본을 쓰는 검사를 실패로 센다.
  dc_rm1=$(awk -F'\t' '$1 == "rm" { n++; if (n == 1) print $2 }' "$seg_file")
  dc_rm2=$(awk -F'\t' '$1 == "rm" { n++; if (n == 2) print $2 }' "$seg_file")

  # --- 구문 위반 사본: 2단계 rm -rf 끝에 리디렉션을 붙인 사본에 같은 집계·실행 함수를 돌린다 ---
  # 사본의 구간별 결과는 개별 테스트로 세지 않고 아래 두 검사로만 판정한다.
  syntax_name1="형태 검사 집계: 구문 위반 사본 → rm -rf 위반 1건"
  syntax_name2="빈 변수 실행: 구문 위반 사본 → 실패 1건, should-not-create 생성 0개"
  syntax_md="$dc_dir/skill-syntax.md"
  # shellcheck disable=SC2086 # 빈 줄 번호는 인자 없이 넘겨 사본이 입력과 같아지게 한다
  copy_lines "$dc_md" "$syntax_md" redirect $dc_rm1
  syntax_changed=$(changed_lines "$dc_md" "$syntax_md")
  if [ "$syntax_changed" -ne 1 ]; then
    record 1 "$syntax_name1" "사본 변형 ${syntax_changed}줄"
    record 1 "$syntax_name2" "사본 변형 ${syntax_changed}줄"
  else
    syntax_segs="$dc_dir/syntax-segments.tsv"
    delete_segments "$syntax_md" > "$syntax_segs"

    s_counts=$(shape_count "$syntax_segs" rm)
    s_bad=${s_counts#* }
    [ "$s_bad" -eq 1 ]
    record $? "$syntax_name1" "위반 ${s_bad}건"

    syntax_dir="$dc_dir/delete-run-syntax"
    mkdir -p "$syntax_dir"
    s_fail=$(empty_var_run "$syntax_segs" "$syntax_dir" "$dc_dir/delete-run-syntax.log" \
      | awk -F'\t' '$1 != 0' | wc -l | tr -d ' ')
    s_made=$(find "$syntax_dir" -name should-not-create | wc -l | tr -d ' ')
    [ "$s_fail" -eq 1 ] && [ "$s_made" -eq 0 ]
    record $? "$syntax_name2" "실패 ${s_fail}건, should-not-create ${s_made}개"
  fi

  v_got=$(seg_vars_match "$seg_file")
  record $? "삭제 명령 변수: SKILL.md 구간별 경로 변수 = 기대값" "실제 [$(printf '%s' "$v_got" | tr '\n' ',')]"

  fixed_name="삭제 명령 변수: 5단계 s 고정 문자열 사본 → 불일치 검출"
  fixed_md="$dc_dir/skill-fixed-s.md"
  # shellcheck disable=SC2086
  copy_lines "$dc_md" "$fixed_md" fix-s $dc_rm2
  fixed_changed=$(changed_lines "$dc_md" "$fixed_md")
  if [ "$fixed_changed" -ne 1 ]; then
    record 1 "$fixed_name" "사본 변형 ${fixed_changed}줄"
  else
    fixed_segs="$dc_dir/fixed-s-segments.tsv"
    delete_segments "$fixed_md" > "$fixed_segs"
    v_got=$(seg_vars_match "$fixed_segs")
    [ $? -ne 0 ]
    record $? "$fixed_name" "실제 [$(printf '%s' "$v_got" | tr '\n' ',')]"
  fi
}

delete_checks "$SKILL_MD"

# ============ 변형 입력: rm 과 -rf 사이 공백만 다른 SKILL.md 를 입력으로 러너 전체 재실행 (spec D7) ============
# 입력 SKILL.md 의 rm 구간 줄을 네 가지 공백 표기로 맞춘 사본을 만들고, 사본마다 러너 전체를 다시 실행한다.
# 재실행(INSTALL_SKILLS_TEST_NESTED 에 값이 있음)은 이 구역만 건너뛴다. 재실행이 다시 재실행하지 않게 하기 위해서다.

# variant_sep(표기, rm 구간 줄 순서) — rm 과 -rf 사이에 둘 공백을 돌려주는 awk 함수.
# 표기: one(한 칸), two(두 칸), tab(탭 한 칸), mixed(rm 구간 줄 순서대로 두 칸, 탭, 한 칸을 되풀이).
variant_sep_awk='
  function variant_sep(mode, i) {
    if (mode == "one") return " "
    if (mode == "two") return "  "
    if (mode == "tab") return "\t"
    i = i % 3
    if (i == 1) return "  "
    if (i == 2) return "\t"
    return " "
  }'

# rm_seg_lines <SKILL.md> — 구간 목록의 rm 구간 줄 번호를 오름차순으로 한 줄에 출력한다.
rm_seg_lines() {
  delete_segments "$1" | awk -F'\t' '$1 == "rm" { print $2 }' | sort -un | tr '\n' ' '
}

# variant_copy <입력> <사본> <표기> — 입력 구간 목록의 rm 구간 줄마다 rm 과 -rf 사이 공백을 모두 지정 표기로 맞춘다.
# 바꾸지 않고 맞추므로 입력이 어떤 표기를 쓰든 사본의 내용이 같다. 공백 범위는 delete_segments 와 같다.
variant_copy() {
  awk -v mode="$3" -v lines="$(rm_seg_lines "$1")" "$variant_sep_awk"'
    BEGIN { n = split(lines, a, " "); for (i = 1; i <= n; i++) order[a[i]] = i }
    (FNR in order) { gsub(/rm[[:space:]]+-rf/, "rm" variant_sep(mode, order[FNR]) "-rf") }
    { print }' "$1" > "$2"
}

# variant_check <입력> <사본> <표기> — 사본이 입력과 공백 표기만 다르고 지정 표기를 쓰는지 본다.
# 어긴 이유를 1행씩 출력하고, 지키면 아무것도 출력하지 않는다. 입력과 다른 줄 수는 세지 않고 사본의 최종 상태로 본다.
#   1. rm 과 -rf 사이 공백을 한 칸으로 줄이면 입력과 사본이 같다.
#   2. 사본의 구간 목록이 입력의 구간 목록과 종류·줄 번호가 같고 rm 구간이 1개 이상이다.
#   3. 사본의 rm 구간이 모두 rm, 그 줄에 지정한 표기, -rf 순서로 시작한다.
variant_check() {
  vk_dir=$(mktemp -d "$sandbox/variant-check.XXXXXX")
  awk '{ gsub(/rm[[:space:]]+-rf/, "rm -rf"); print }' "$1" > "$vk_dir/in.norm"
  awk '{ gsub(/rm[[:space:]]+-rf/, "rm -rf"); print }' "$2" > "$vk_dir/copy.norm"
  cmp -s "$vk_dir/in.norm" "$vk_dir/copy.norm" || echo "공백 표기 밖의 차이 있음"

  delete_segments "$1" > "$vk_dir/in.segs"
  delete_segments "$2" > "$vk_dir/copy.segs"
  [ "$(cut -f1,2 "$vk_dir/in.segs")" = "$(cut -f1,2 "$vk_dir/copy.segs")" ] \
    || echo "구간 목록의 종류·줄 번호가 입력과 다름"
  vk_rm=$(awk -F'\t' '$1 == "rm" { n++ } END { print n + 0 }' "$vk_dir/copy.segs")
  [ "$vk_rm" -ge 1 ] || echo "rm 구간 0개"

  # 구간 글자에 탭이 들 수 있어 세 번째 탭 뒤를 끝까지 읽는다(-F"\t" 의 $4 는 탭 표기 구간을 rm 에서 자른다).
  awk -v mode="$3" -v lines="$(rm_seg_lines "$1")" "$variant_sep_awk"'
    BEGIN { n = split(lines, a, " "); for (i = 1; i <= n; i++) order[a[i]] = i }
    {
      seg = $0
      for (t = 1; t <= 3; t++) {
        p = index(seg, "\t")
        if (t == 1) kind = substr(seg, 1, p - 1)
        if (t == 2) line = substr(seg, 1, p - 1)
        seg = substr(seg, p + 1)
      }
      if (kind != "rm") next
      if (!(line in order)) { print "SKILL.md:" line " 입력에 없는 rm 구간"; next }
      want = "rm" variant_sep(mode, order[line]) "-rf"
      tail = substr(seg, length(want) + 1, 1)
      if (substr(seg, 1, length(want)) != want || (tail != "" && tail !~ /[[:space:]]/))
        print "SKILL.md:" line " rm 구간이 지정 표기로 시작하지 않음"
    }' "$vk_dir/copy.segs"
}

if [ -z "${INSTALL_SKILLS_TEST_NESTED:-}" ]; then
  vi_dir="$sandbox/variant-input"
  mkdir -p "$vi_dir"
  for vi_mode in one two tab mixed; do
    variant_copy "$SKILL_MD" "$vi_dir/skill-$vi_mode.md" "$vi_mode"
  done

  # --- 확인 함수의 반례: 표기가 다른 사본과 rm 구간이 빠진 사본에서 이유가 나와야 한다 ---
  vi_why=$(variant_check "$SKILL_MD" "$vi_dir/skill-two.md" tab)
  [ -n "$vi_why" ]
  record $? "변형 입력 확인: 표기가 다른 사본 → 불일치 검출" "이유 없음"

  vi_rm1=$(rm_seg_lines "$vi_dir/skill-two.md" | awk '{ print $1 }')
  awk -v n="$vi_rm1" 'FNR == n { sub(/rm  -rf/, "echo") } { print }' \
    "$vi_dir/skill-two.md" > "$vi_dir/skill-two-no-rm.md"
  vi_why=$(variant_check "$SKILL_MD" "$vi_dir/skill-two-no-rm.md" two)
  [ -n "$vi_why" ]
  record $? "변형 입력 확인: rm 구간이 빠진 사본 → 불일치 검출" "이유 없음"

  # --- 재실행: 사본 확인을 통과한 사본을 입력으로 러너 전체를 다시 실행한다 ---
  for vi_mode in one two tab mixed; do
    case "$vi_mode" in
      (one) vi_label='한 칸' ;;
      (two) vi_label='두 칸' ;;
      (tab) vi_label='탭' ;;
      (*)   vi_label='혼합' ;;
    esac
    vi_name="변형 입력($vi_label): 러너 전체 통과"
    vi_copy="$vi_dir/skill-$vi_mode.md"
    vi_why=$(variant_check "$SKILL_MD" "$vi_copy" "$vi_mode" | tr '\n' ',' | sed 's/,$//')
    if [ -n "$vi_why" ]; then
      record 1 "$vi_name" "사본 확인 실패: $vi_why"
      continue
    fi
    vi_out="$vi_dir/rerun-$vi_mode.out"
    INSTALL_SKILLS_TEST_SKILL_MD="$vi_copy" INSTALL_SKILLS_TEST_NESTED=1 \
      bash "${BASH_SOURCE[0]}" > "$vi_out" 2>&1
    vi_rc=$?
    vi_input=$(grep -cFx "# 입력 SKILL.md: $vi_copy" "$vi_out")
    vi_last=$(tail -n 1 "$vi_out")
    vi_last_ok=1
    if printf '%s\n' "$vi_last" | grep -E '^passed: [1-9][0-9]*, failed: 0$' > /dev/null; then vi_last_ok=0; fi
    [ "$vi_rc" -eq 0 ] && [ "$vi_input" -ge 1 ] && [ "$vi_last_ok" -eq 0 ]
    record $? "$vi_name" "종료 코드 $vi_rc, 입력 줄 ${vi_input}건, 마지막 줄 [$vi_last], $(grep '^NOT OK' "$vi_out" | tr '\n' ',' | sed 's/,$//')"
  done
fi

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
