#!/usr/bin/env bash
#
# git-qa 회귀 테스트 러너 (외부 의존성 없음, ADR 0001).
#
# 이 스킬은 scripts/ 가 없어 체크리스트 작성 규칙이 SKILL.md 절차 문장과 출력 템플릿에 있다.
# 4단계 자동 테스트 표시 조항(#122)이 제자리에 있는지를 [D] 로 보고,
# 앵커 문구를 지운 사본과 조항을 4단계 밖으로 옮긴 사본이 격추되는지로 검사가 실제로 동작함을 확인한다.
# 앵커는 `## 참조 문서`의 테스트 원칙 항목, 4단계의 local 파일 참조·표시 규칙·읽기 실패 폴백·덮음 판정 기준,
# 템플릿 체크리스트 행의 표시 예시다. 조건·우선순위의 뜻은 판정하지 않는다 (이슈 spec 의 [QD] 몫).
#
# 모두 통과하면 exit 0, 하나라도 실패하면 exit 1.

set -o pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="$HERE/../SKILL.md"
TEMPLATE="$HERE/../templates/qa-checklist-template.md"

pass=0
fail=0

ok() { echo "ok     - $1"; pass=$((pass + 1)); }
ng() { echo "NOT OK - $1"; fail=$((fail + 1)); }

for f in "$SKILL" "$TEMPLATE"; do
  [ -r "$f" ] || { echo "NOT OK - 파일을 찾을 수 없습니다 — $f"; exit 1; }
done

sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT

# check_skill_clause <SKILL.md> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
# 4단계 범위는 `### 4단계` 제목부터 다음 `##`·`###` 제목 전까지다. 코드 블록 안의 `#` 행은 제목으로 보지 않는다.
check_skill_clause() {
  awk '
    /^[[:space:]]*```/ { code = !code }
    !code && /^## / { r = ($0 ~ /^## 참조 문서/); s = 0 }
    !code && /^### / { s = ($0 ~ /^### 4단계/) }
    r && /^  - `\.ai\/10_rules\/testing-principles\.md`·`\.ai\/10_rules\/testing-principles-local\.md` — / { ref++ }
    s && index($0, "testing-principles-local.md") { loc++ }
    s && index($0, "자동 테스트로 덮음(") { mark++ }
    s && index($0, "읽지 못하면 표시 없이") { fb++ }
    s && index($0, "테스트를 찾지 못하면 표시하지 않고") { cov++ }
    END {
      if (ref != 1) print "참조 문서의 테스트 원칙 항목 " ref + 0 "개 (기대 1개)"
      if (!loc) print "4단계에 testing-principles-local.md 참조 없음"
      if (!mark) print "4단계에 자동 테스트로 덮음( 표시 규칙 없음"
      if (!fb) print "4단계에 읽기 실패 폴백 없음"
      if (!cov) print "4단계에 덮음 판정 기준 없음"
    }
  ' "$1"
}

# check_template_clause <템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_template_clause() {
  awk '/^- \[ \] / && index($0, "자동 테스트로 덮음(") { n++ } END { if (!n) print "체크리스트 행에 자동 테스트로 덮음( 예시 없음" }' "$1"
}

# drop_literal <파일> <문자열> → 문자열을 정규식 해석 없이 지운 사본을 표준 출력으로
drop_literal() {
  awk -v s="$2" '{ while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)); print }' "$1"
}

# drop_in_step4 <파일> <문자열> → 4단계 범위에서만 문자열을 지운 사본을 표준 출력으로
# 참조 문서 항목에도 같은 파일명이 있어, 파일 전체에서 지우면 4단계 검사가 아니라 참조 항목 검사가 걸린다.
drop_in_step4() {
  awk -v s="$2" '
    /^[[:space:]]*```/ { code = !code }
    !code && /^(## |### )/ { f = ($0 ~ /^### 4단계/) }
    f { while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)) }
    { print }' "$1"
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

# --- SKILL.md·템플릿 테스트 원칙 조항 (issue #122) ---------------------------------

awk '!index($0, "  - `.ai/10_rules/testing-principles.md`·`.ai/10_rules/testing-principles-local.md` — ")' \
  "$SKILL" > "$sandbox/tc-ref-del.md"
drop_in_step4 "$SKILL" 'testing-principles-local.md' > "$sandbox/tc-loc-del.md"
drop_literal "$SKILL" '자동 테스트로 덮음(' > "$sandbox/tc-mark-del.md"
drop_literal "$SKILL" '읽지 못하면 표시 없이' > "$sandbox/tc-fb-del.md"
drop_literal "$SKILL" '테스트를 찾지 못하면 표시하지 않고' > "$sandbox/tc-cov-del.md"
# 자동 테스트 표시 블록을 4단계 밖(`## 결과 출력` 아래)으로 옮긴다. 블록을 찾지 못하면 사본이 원본과 같아 격추가 실패한다.
awk '
  /^\*\*자동 테스트 표시\*\*/ { h = 1 }
  h && /^---$/ { h = 0 }
  h { held = held $0 "\n"; next }
  { print }
  /^## 결과 출력/ && held != "" { printf "\n%s", held; held = "" }
' "$SKILL" > "$sandbox/tc-moved.md"
drop_literal "$TEMPLATE" '자동 테스트로 덮음(' > "$sandbox/tc-tpl-del.md"

assert_clause check_skill_clause    "$SKILL"                 pass "테스트 원칙 조항: 실제 SKILL.md 통과"
assert_clause check_template_clause "$TEMPLATE"              pass "테스트 원칙 조항: 실제 템플릿 통과"
assert_clause check_skill_clause    "$sandbox/tc-ref-del.md"  fail "테스트 원칙 조항: 참조 문서 항목 삭제 격추"
assert_clause check_skill_clause    "$sandbox/tc-loc-del.md"  fail "테스트 원칙 조항: 4단계 local 참조 삭제 격추"
assert_clause check_skill_clause    "$sandbox/tc-mark-del.md" fail "테스트 원칙 조항: 4단계 표시 규칙 삭제 격추"
assert_clause check_skill_clause    "$sandbox/tc-fb-del.md"   fail "테스트 원칙 조항: 4단계 읽기 실패 폴백 삭제 격추"
assert_clause check_skill_clause    "$sandbox/tc-cov-del.md"  fail "테스트 원칙 조항: 4단계 덮음 판정 기준 삭제 격추"
assert_clause check_skill_clause    "$sandbox/tc-moved.md"    fail "테스트 원칙 조항: 자동 테스트 표시 블록의 4단계 밖 이동 격추"
assert_clause check_template_clause "$sandbox/tc-tpl-del.md"  fail "테스트 원칙 조항: 템플릿 표시 예시 삭제 격추"

# --- 배포 후 확인 묶음 (issue #156) -----------------------------------------------------
#
# 4단계 `**배포 후 확인 묶음**` 규칙(이슈 본문 `## 배포 후 확인` 읽기, 없음·섹션 없음, 조회 실패 행, 조회 명령과 종료 코드 처리),
# 3단계의 배포 후 확인 항목 행, 템플릿 첫 이슈 블록의 `#### 배포 후 확인` 묶음과 그 자리가 계약이다.
# 판정은 issue-0156 plan `테스트 계획` AC11 줄을 옮긴 것이다. 규칙이 spec D3·D7 과 같은 뜻인지는 교차 감사의 [QD] 몫이다.

DEPLOY_PHRASES='이슈 본문의 `## 배포 후 확인`
섹션이 없거나 값이 `없음`이면 그 이슈에는 묶음을 두지 않습니다
`- [ ] 이슈 본문 조회 실패: 이슈 본문의 배포 후 확인을 직접 확인`
gh issue view
--repo
임시 파일
종료 코드가 0이 아니면 조회 실패
GitHub MCP
`github.com`일 때만
MCP로도 읽지 못하면 조회 실패'

# DEPLOY_WANT: 규칙 블록(`deploy_scan`의 `B` 행)의 기대 행. 블록의 행이 이 목록과 개수·순서·글자 모두 같아야 한다.
# 구절은 코드 블록의 명령 형태(주석 처리, 본문 추출 인자)와 폴백 조건을 덮지 못해 닫힌 목록으로 본다(최종 감사 2차 F-7·F-8).
# DEPLOY_PHRASES 는 삭제 변형을 만드는 목록으로 남긴다. SKILL.md 규칙 문장을 고치면 이 목록도 함께 고친다.
DEPLOY_WANT=$(cat <<'EOF'
**배포 후 확인 묶음**: 이슈 본문의 `## 배포 후 확인` 항목을 그 이슈의 `#### 테스트 체크리스트` 다음 `#### 배포 후 확인` 묶음에 체크박스(`- [ ] `)로 옮깁니다. 운영 배포 뒤에 확인할 결과라 변경 내용에서 추론한 테스트 항목과 섞지 않습니다.

- **읽기**: 이슈마다 본문을 임시 파일에 받아 `## 배포 후 확인`을 읽습니다. 명령의 종료 코드가 0이 아니면 조회 실패로 처리합니다. 프로세스 치환으로 넘기면 조회 실패가 빈 본문으로 바뀌어 섹션이 없는 이슈와 가리지 못합니다.

  ```bash
  gh issue view '<이슈 번호>' --repo '<저장소>' --json body -q .body > '<임시 파일>'
  ```

  - 저장소: 이슈 참조가 `소유자/저장소#n`이나 이슈 URL이면 그 저장소, `#n`만 있으면 그 이슈를 참조한 PR의 저장소입니다.
  - 호스트: 이슈 URL이면 그 URL의 호스트를 씁니다. 호스트가 없는 참조(`#n`, `소유자/저장소#n`)는 PR URL에서 읽습니다. `--repo`에는 `[호스트/]소유자/저장소`로 넘깁니다.
  - 인자: 이슈 번호는 앞자리 0을 제거한 값입니다. 저장소와 이슈 번호는 작은따옴표로 감싸고, 값 속 작은따옴표는 그 자리만 `'\''`로 바꿉니다.
  - MCP 폴백: `gh`가 없거나 인증되지 않았으면 대상 저장소가 `github.com`일 때만 GitHub MCP의 이슈 조회 도구에 `owner`·`repo`·이슈 번호를 넘겨 본문을 읽습니다. 다른 호스트이거나 MCP로도 읽지 못하면 조회 실패입니다. `gh`가 있고 인증된 상태에서 명령이 실패하면(이슈 없음 등) 폴백하지 않고 조회 실패입니다. MCP 도구가 호스트를 받지 않아 다른 호스트의 같은 `소유자/저장소`를 읽을 수 있기 때문입니다.
- **없을 때**: 섹션이 없거나 값이 `없음`이면 그 이슈에는 묶음을 두지 않습니다.
- **조회 실패**: 이슈 본문을 읽지 못하면 묶음을 두고 `- [ ] 이슈 본문 조회 실패: 이슈 본문의 배포 후 확인을 직접 확인` 한 행을 적습니다.
EOF
)

# deploy_scan <SKILL.md> → 규칙 블록 행에 표지 `B<TAB>` 를, 4단계 안의 블록 머리 행에 `H4<TAB>`, 파일 전체의 블록 머리 행에 `H<TAB>`,
# 3단계의 항목 행에 `S3<TAB>` 를, 규칙 블록 안 코드 블록의 행(펜스 제외)에 `C<TAB>` 를 붙여 출력한다.
# 블록은 `**배포 후 확인 묶음**` 행부터 다음 굵은 머리 문단·`---`·제목 전까지다.
deploy_scan() {
  awk '
    /^[[:space:]]*```/ { code = !code }
    !code && /^(## |### )/ { st = ($0 ~ /^### 4단계/) ? 4 : (($0 ~ /^### 3단계/) ? 3 : 0); b = 0 }
    !code && (/^---$/ || (/^\*\*/ && !/^\*\*배포 후 확인 묶음\*\*/)) { b = 0 }
    !code && /^\*\*배포 후 확인 묶음\*\*/ { b = 1; print "H\t" $0; if (st == 4) print "H4\t" $0 }
    st == 3 && /^- \*\*배포 후 확인\*\*: / { print "S3\t" $0 }
    b && code && !/^[[:space:]]*```/ { print "C\t" $0 }
    b { print "B\t" $0 }' "$1"
}

# check_deploy_skill <SKILL.md> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_deploy_skill() {
  local sc blk n d
  sc=$(deploy_scan "$1")
  n=$(printf '%s\n' "$sc" | grep -c '^H	')
  [ "$n" -eq 1 ] || echo "배포 후 확인 묶음 규칙 ${n}개 (기대 1개)"
  n=$(printf '%s\n' "$sc" | grep -c '^H4	')
  [ "$n" -eq 1 ] || echo "4단계 안의 배포 후 확인 묶음 규칙 ${n}개 (기대 1개)"
  blk=$(printf '%s\n' "$sc" | sed -n 's/^B	//p')
  d=$(diff <(printf '%s\n' "$DEPLOY_WANT") <(printf '%s\n' "$blk") | grep -E '^[<>]' | tr '\n' ' ')
  [ -z "$d" ] || echo "배포 후 확인 묶음 규칙: 기대 목록과 다름 [$d]"
  n=$(printf '%s\n' "$sc" | grep -c '^S3	')
  [ "$n" -eq 1 ] || echo "3단계 배포 후 확인 항목 행 ${n}개 (기대 1개)"
  # 조회 명령 줄: 규칙 블록 코드 블록 안 `gh issue view` 줄이 정확히 1개이고 그 줄에 `--repo '<저장소>'`가 있다.
  n=$(printf '%s\n' "$sc" | grep -c '^C	.*gh issue view')
  if [ "$n" -ne 1 ]; then
    echo "규칙 코드 블록의 gh issue view 줄 ${n}개 (기대 1개)"
  else
    printf '%s\n' "$sc" | grep '^C	.*gh issue view' | grep -F -- "--repo '<저장소>'" > /dev/null \
      || echo "조회 명령 줄에 --repo '<저장소>' 없음"
  fi
}

# check_deploy_template <템플릿> → 첫 이슈 블록에 `#### 배포 후 확인` 묶음이 1개, `#### 테스트 체크리스트` 뒤에 있고 체크박스 행이 있다
check_deploy_template() {
  awk '
    /^### Issue / { n++ }
    n == 1 && /^#### / { sec = $0; if ($0 == "#### 테스트 체크리스트") tl = NR; if ($0 == "#### 배포 후 확인") { d++; dl = NR } }
    n == 1 && sec == "#### 배포 후 확인" && /^- \[ \] / { rows++ }
    END {
      if (d != 1) print "첫 이슈 블록의 #### 배포 후 확인 묶음 " d + 0 "개 (기대 1개)"
      else {
        if (!tl || dl < tl) print "#### 배포 후 확인 묶음이 #### 테스트 체크리스트 뒤에 있지 않음"
        if (!rows) print "#### 배포 후 확인 묶음에 체크박스 행 없음"
      }
    }' "$1"
}

# drop_in_deploy <파일> <문자열> → 규칙 블록 안에서만 문자열을 지운 사본을 표준 출력으로
drop_in_deploy() {
  awk -v s="$2" '
    /^[[:space:]]*```/ { code = !code }
    !code && (/^(## |### )/ || /^---$/ || (/^\*\*/ && !/^\*\*배포 후 확인 묶음\*\*/)) { b = 0 }
    !code && /^\*\*배포 후 확인 묶음\*\*/ { b = 1 }
    b { while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)) }
    { print }' "$1"
}

# dq <검사 함수> <원본> <사본> <설명> — 사본이 원본과 같으면 변형이 실패한 것이라 NOT OK 로 센다.
dq() {
  if cmp -s "$2" "$3"; then ng "$4 (사본이 원본과 같음)"; return; fi
  assert_clause "$1" "$3" fail "$4"
}

assert_clause check_deploy_skill    "$SKILL"    pass "배포 후 확인 묶음: 실제 SKILL.md 통과"
assert_clause check_deploy_template "$TEMPLATE" pass "배포 후 확인 묶음: 실제 템플릿 통과"

# SKILL.md: 규칙 블록 삭제, 블록의 `## 결과 출력` 이동, 구절 삭제, 3단계 항목 행 삭제
awk '
  /^[[:space:]]*```/ { code = !code }
  !code && (/^(## |### )/ || /^---$/ || (/^\*\*/ && !/^\*\*배포 후 확인 묶음\*\*/)) { b = 0 }
  !code && /^\*\*배포 후 확인 묶음\*\*/ { b = 1 }
  !b { print }' "$SKILL" > "$sandbox/dq-del.md"
awk '
  /^[[:space:]]*```/ { code = !code }
  !code && (/^(## |### )/ || /^---$/ || (/^\*\*/ && !/^\*\*배포 후 확인 묶음\*\*/)) { b = 0 }
  !code && /^\*\*배포 후 확인 묶음\*\*/ { b = 1 }
  b { held = held $0 "\n"; next }
  { print }
  /^## 결과 출력/ && held != "" { printf "\n%s", held; held = "" }' "$SKILL" > "$sandbox/dq-moved.md"
awk '!/^- \*\*배포 후 확인\*\*: /' "$SKILL" > "$sandbox/dq-s3-del.md"
dq check_deploy_skill "$SKILL" "$sandbox/dq-del.md"    "배포 후 확인 묶음: 규칙 블록 삭제 격추"
dq check_deploy_skill "$SKILL" "$sandbox/dq-moved.md"  "배포 후 확인 묶음: 규칙을 결과 출력으로 옮김 격추"
dq check_deploy_skill "$SKILL" "$sandbox/dq-s3-del.md" "배포 후 확인 묶음: 3단계 항목 행 삭제 격추"
i=0
while IFS= read -r w; do
  i=$((i + 1))
  drop_in_deploy "$SKILL" "$w" > "$sandbox/dq-drop-$i.md"
  dq check_deploy_skill "$SKILL" "$sandbox/dq-drop-$i.md" "배포 후 확인 묶음: 규칙의 [$w] 삭제 격추"
done <<EOF
$DEPLOY_PHRASES
EOF
# 조회 명령 줄에서 `--repo` 인자만 지운다. 규칙 문단의 "`--repo`에는" 구절은 남아 구절 검사만으로는 잡지 못한다.
drop_in_deploy "$SKILL" " --repo '<저장소>'" > "$sandbox/dq-cmd-norepo.md"
dq check_deploy_skill "$SKILL" "$sandbox/dq-cmd-norepo.md" "배포 후 확인 묶음: 조회 명령 줄의 --repo 인자 삭제 격추"
# 닫힌 목록 판정의 반례: 구절은 남지만 명령의 형태나 폴백 조건이 바뀐 변형 (최종 감사 2차 F-7·F-8)
awk '
  /^[[:space:]]*```/ { code = !code }
  !code && (/^(## |### )/ || /^---$/ || (/^\*\*/ && !/^\*\*배포 후 확인 묶음\*\*/)) { b = 0 }
  !code && /^\*\*배포 후 확인 묶음\*\*/ { b = 1 }
  b && code && /gh issue view/ { sub(/gh issue view/, "# gh issue view") }
  { print }' "$SKILL" > "$sandbox/dq-cmd-comment.md"
dq check_deploy_skill "$SKILL" "$sandbox/dq-cmd-comment.md" "배포 후 확인 묶음: 조회 명령 줄 주석 처리 격추"
drop_in_deploy "$SKILL" " --json body -q .body" > "$sandbox/dq-cmd-nojson.md"
dq check_deploy_skill "$SKILL" "$sandbox/dq-cmd-nojson.md" "배포 후 확인 묶음: 조회 명령 줄의 --json body -q .body 삭제 격추"
drop_in_deploy "$SKILL" '`gh`가 없거나 인증되지 않았으면' > "$sandbox/dq-mcp-trigger.md"
dq check_deploy_skill "$SKILL" "$sandbox/dq-mcp-trigger.md" "배포 후 확인 묶음: MCP 폴백 발동 조건 삭제 격추"
drop_in_deploy "$SKILL" '`gh`가 있고 인증된 상태에서 명령이 실패하면(이슈 없음 등) 폴백하지 않고 조회 실패입니다.' > "$sandbox/dq-mcp-nofb.md"
dq check_deploy_skill "$SKILL" "$sandbox/dq-mcp-nofb.md" "배포 후 확인 묶음: MCP 폴백 금지 조건 삭제 격추"

# 템플릿: 묶음 삭제, 묶음을 체크리스트 앞으로 옮김
awk '/^#### 배포 후 확인$/ { d = 1; next } d && /^- \[ \] / { next } { d = 0; print }' "$TEMPLATE" > "$sandbox/dq-tpl-del.md"
awk '
  /^### Issue / { n++ }
  n == 1 && /^#### 배포 후 확인$/ { m = 1 }
  m && (/^$/ || /^### /) { m = 0 }
  m { next }
  { print }' "$TEMPLATE" > "$sandbox/dq-tpl-rest.md"
H="$(awk '/^### Issue / { n++ } n == 1 && /^#### 배포 후 확인$/ { m = 1 } m && (/^$/ || /^### /) { exit } m' "$TEMPLATE")" \
  awk '{ if ($0 == "#### 테스트 체크리스트" && !done) { print ENVIRON["H"]; print ""; done = 1 } print }' "$sandbox/dq-tpl-rest.md" > "$sandbox/dq-tpl-before.md"
dq check_deploy_template "$TEMPLATE" "$sandbox/dq-tpl-del.md"    "배포 후 확인 묶음: 템플릿 묶음 삭제 격추"
dq check_deploy_template "$TEMPLATE" "$sandbox/dq-tpl-before.md" "배포 후 확인 묶음: 템플릿 묶음을 체크리스트 앞으로 옮김 격추"

# --- 이슈 참조 수집과 다른 저장소 이슈 표시 (issue #162) ------------------------------
#
# 1단계가 `소유자/저장소#n`·이슈 URL을 그 저장소 이슈로, `#n`을 PR 저장소 이슈로 수집하고 PR URL을 빼는 행,
# 3단계의 다른 저장소 이슈 표기·제목 조회 문장, 템플릿의 다른 저장소 이슈 예시가 계약이다.
# 수집한 저장소가 4단계 읽기 규칙과 이어지는 뜻은 판정하지 않는다 (이슈 spec 의 [QD] 몫).

# step_rows <SKILL.md> <단계 제목 정규식> → 그 `### ` 단계 범위의 행 (코드 블록 안의 `#` 행은 제목으로 보지 않는다)
step_rows() {
  awk -v re="$2" '
    /^[[:space:]]*```/ { code = !code }
    !code && /^(## |### )/ { f = ($0 ~ re) }
    f' "$1"
}

# 1단계 행: 행 머리와 그 행에 있어야 할 조각
COLLECT_ROWS='  - **다른 저장소 참조**: |그 저장소의 이슈로 수집합니다
  - **다른 저장소 참조**: |`소유자/저장소#n`
  - **다른 저장소 참조**: |이슈 URL
  - **같은 저장소 참조**: |`#n`만 있는 참조는 그 PR의 저장소 이슈로 수집합니다
  - **PR URL 제외**: |`/pull/<n>`
  - **넘기는 곳**: |4단계 `배포 후 확인 묶음`'

# check_collect <SKILL.md> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_collect() {
  local sec head frag line
  sec=$(step_rows "$1" '^### 1단계')
  while IFS='|' read -r head frag; do
    line=$(printf '%s\n' "$sec" | H="$head" awk 'index($0, ENVIRON["H"]) == 1' | head -1)
    if [ -z "$line" ]; then echo "1단계에 [$head] 행 없음"
    else
      case "$line" in *"$frag"*) ;; *) echo "1단계 [$head] 행에 [$frag] 없음" ;; esac
    fi
  done <<ROWS
$COLLECT_ROWS
ROWS
}

DISPLAY_HEAD='- **이슈 제목 및 링크**'
DISPLAY_FRAGS='`소유자/저장소#n`
그 이슈의 저장소에서 읽습니다'

# check_display_skill <SKILL.md> → 3단계 이슈 제목 및 링크 행의 다른 저장소 이슈 표기·조회 문장
check_display_skill() {
  local line frag
  line=$(step_rows "$1" '^### 3단계' | H="$DISPLAY_HEAD" awk 'index($0, ENVIRON["H"]) == 1' | head -1)
  if [ -z "$line" ]; then echo "3단계에 [$DISPLAY_HEAD] 행 없음"; return; fi
  while IFS= read -r frag; do
    case "$line" in *"$frag"*) ;; *) echo "3단계 [$DISPLAY_HEAD] 행에 [$frag] 없음" ;; esac
  done <<FRAGS
$DISPLAY_FRAGS
FRAGS
}

# check_display_template <템플릿> → 다른 저장소 이슈의 블록 제목 행과 배포 대상 요약 표의 관련 이슈 칸
check_display_template() {
  grep -qE '^### Issue [A-Za-z0-9_-]+/[A-Za-z0-9._-]+#[0-9]+ - ' "$1" || echo "### Issue <소유자>/<저장소>#<숫자> 예시 행 없음"
  awk '/^## 배포 대상 요약$/ { s = 1; next } s && /^## / { exit } s && /^\| / { print }' "$1" \
    | awk -F'|' '$4 ~ /[A-Za-z0-9_-]+\/[A-Za-z0-9._-]+#[0-9]+/ { n++ } END { if (!n) print "배포 대상 요약 표의 관련 이슈 칸에 <소유자>/<저장소>#<숫자> 없음" }'
}

assert_clause check_collect          "$SKILL"    pass "이슈 참조 수집: 실제 SKILL.md 통과"
assert_clause check_display_skill    "$SKILL"    pass "다른 저장소 이슈 표시: 실제 SKILL.md 통과"
assert_clause check_display_template "$TEMPLATE" pass "다른 저장소 이슈 표시: 실제 템플릿 통과"

i=0
while IFS='|' read -r head frag; do
  i=$((i + 1))
  H="$head" F="$frag" awk 'index($0, ENVIRON["H"]) == 1 { while ((k = index($0, ENVIRON["F"]))) $0 = substr($0, 1, k - 1) substr($0, k + length(ENVIRON["F"])) } { print }' \
    "$SKILL" > "$sandbox/ir-frag-$i.md"
  dq check_collect "$SKILL" "$sandbox/ir-frag-$i.md" "이슈 참조 수집: [$head] 행의 [$frag] 삭제 격추"
done <<ROWS
$COLLECT_ROWS
ROWS
i=0
for head in '  - **다른 저장소 참조**: ' '  - **같은 저장소 참조**: ' '  - **PR URL 제외**: ' '  - **넘기는 곳**: '; do
  i=$((i + 1))
  H="$head" awk 'index($0, ENVIRON["H"]) != 1' "$SKILL" > "$sandbox/ir-del-$i.md"
  H="$head" awk 'index($0, ENVIRON["H"]) == 1 && !held { held = $0; next } { print } END { print ""; print held }' \
    "$SKILL" > "$sandbox/ir-moved-$i.md"
  dq check_collect "$SKILL" "$sandbox/ir-del-$i.md"   "이슈 참조 수집: [$head] 행 삭제 격추"
  dq check_collect "$SKILL" "$sandbox/ir-moved-$i.md" "이슈 참조 수집: [$head] 행의 1단계 밖 이동 격추"
done

i=0
while IFS= read -r frag; do
  i=$((i + 1))
  H="$DISPLAY_HEAD" F="$frag" awk 'index($0, ENVIRON["H"]) == 1 { while ((k = index($0, ENVIRON["F"]))) $0 = substr($0, 1, k - 1) substr($0, k + length(ENVIRON["F"])) } { print }' \
    "$SKILL" > "$sandbox/ds-frag-$i.md"
  dq check_display_skill "$SKILL" "$sandbox/ds-frag-$i.md" "다른 저장소 이슈 표시: 3단계 행의 [$frag] 삭제 격추"
done <<FRAGS
$DISPLAY_FRAGS
FRAGS
sed -E 's/^(### Issue )[A-Za-z0-9_-]+\/[A-Za-z0-9._-]+(#[0-9]+ - )/\1\2/' "$TEMPLATE" > "$sandbox/ds-tpl-head.md"
dq check_display_template "$TEMPLATE" "$sandbox/ds-tpl-head.md" "다른 저장소 이슈 표시: 템플릿 블록 제목 예시 되돌리기 격추"
awk '/^## 배포 대상 요약$/ { s = 1 } s && /^## repo/ { s = 0 } s && /^\| / { gsub(/[A-Za-z0-9_-]+\/[A-Za-z0-9._-]+#/, "#") } { print }' \
  "$TEMPLATE" > "$sandbox/ds-tpl-sum.md"
dq check_display_template "$TEMPLATE" "$sandbox/ds-tpl-sum.md" "다른 저장소 이슈 표시: 템플릿 배포 대상 요약 예시 되돌리기 격추"

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
