#!/usr/bin/env bash
#
# ai-workspace 회귀 테스트 러너 (외부 의존성 없음, ADR 0001).
#
# check-context.sh 의 정상 케이스를 fixture 로 따로 두지 않고 `templates/<프로파일>/.ai/AI-CONTEXT.md`
# 를 그대로 쓴다 — 템플릿이 산출물의 SSoT 이므로, 템플릿이 검사를 통과하지 못하면 그 자체가 결함이다.
# `> last updated: YYYY-MM-DD` 자리표시자만 init-1단계의 치환 규칙과 같게 실제 날짜로 바꿔 검사한다.
#
# 같은 저장소의 `.ai/AI-CONTEXT.md` 도 검사해 이 repo 안내도가 표준을 유지하는지 함께 본다
# (파일이 없으면 건너뛴다 — tests/ 는 배포 제외라 통상 저장소 안에서만 실행된다).
#
# update-4 멱등 보강 검사의 `## 프로젝트 규칙` 5개 항목에는 fixtures/update4-idempotent/ 의
# 입력·기대 쌍이 따로 있다. 그쪽은 조치(삽입) 결과까지 보는 [QD] 모의 실행이고,
# 여기서는 그 입력들이 검사 단계에서 실제로 누락으로 잡히는지를 [D] 로 판정한다.
#
# 모두 통과하면 exit 0, 하나라도 실패하면 exit 1.

set -o pipefail

# 문자열을 바이트로 견준다. macOS awk 의 == 는 en_US.UTF-8 에서 서로 다른 한글 문자열을 같다고 보아, 러너 안의 문자열 대조와 소유 구간 검사가 틀린다.
export LC_ALL=C

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="$HERE/../SKILL.md"
CHECK="$HERE/../scripts/check-context.sh"
SYNC="$HERE/../scripts/sync-owned.sh"
TPL_DIR="$HERE/../templates"
FIX="$HERE/fixtures/update4-idempotent"

pass=0
fail=0

ok() { echo "ok     - $1"; pass=$((pass + 1)); }
ng() { echo "NOT OK - $1"; fail=$((fail + 1)); }

[ -x "$CHECK" ] || { echo "NOT OK - 헬퍼 실행 권한 없음 — $CHECK"; exit 1; }
[ -x "$SYNC" ] || { echo "NOT OK - 헬퍼 실행 권한 없음 — $SYNC"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

TODAY='2026-08-13'

# prepare <원본> <대상> — init-1단계의 last updated 치환과 같은 변환을 적용한다.
prepare() {
  sed "s/^> last updated: YYYY-MM-DD$/> last updated: $TODAY/" "$1" > "$2"
}

# --- 템플릿이 검사를 통과한다 ---------------------------------------------------

tpl_count=0
for p in dev doc; do
  src="$TPL_DIR/$p/.ai/AI-CONTEXT.md"
  if [ ! -r "$src" ]; then
    ng "템플릿 통과($p): 파일을 찾을 수 없습니다 — $src"
    continue
  fi
  prepare "$src" "$TMP/$p.md"
  if "$CHECK" "$TMP/$p.md" >/dev/null 2>&1; then
    ok "템플릿 통과: $p 프로파일"
  else
    ng "템플릿 통과: $p 프로파일 — 누락: $("$CHECK" "$TMP/$p.md" 2>&1 | tr '\n' ' ')"
  fi
  tpl_count=$((tpl_count + 1))
done
[ "$tpl_count" -eq 2 ] && ok "템플릿: 프로파일 2종 검사" || ng "템플릿: ${tpl_count}종만 검사(기대 2)"

# 치환 전 템플릿은 날짜 자리표시자 때문에 첫 줄 검사에 걸려야 한다 — 형식 검사가 실제로 동작한다는 증거다.
if "$CHECK" "$TPL_DIR/dev/.ai/AI-CONTEXT.md" >/dev/null 2>&1; then
  ng "날짜 자리표시자: 치환 전 템플릿이 통과했습니다 — 첫 줄 형식 검사가 동작하지 않습니다"
else
  ok "날짜 자리표시자: 치환 전 템플릿은 첫 줄 검사에 걸림"
fi

# --- doc 템플릿 고유 행 ----------------------------------------------------------
#
# 헬퍼는 dev·doc 두 선언 문구를 모두 인정하므로, 위 템플릿 통과 루프는 doc 템플릿이
# dev 선언·dev 우선순위로 되돌아가도 통과한다 (최종 감사 F-2 반례).
# doc 템플릿이 doc 선언·doc 우선순위·`ssot_dir`·`publish` 행을 갖는지 따로 본다.
# 문서 규약(`document-convention.md`)은 헬퍼가 검사하지 않는 사용자 관리 파일이라(dev의
# `architecture.md`·`coding-convention.md`와 같은 취급) `## 프로젝트 규칙` 표 행과 파일 존재를 여기서 본다.

DOC_TPL="$TMP/doc.md"
SSOT_DOC='> SSoT: 원본 문서. 이 파일은 안내도일 뿐 진실의 원천이 아니다.'

# doc_tpl_violations <파일> [<10_rules 디렉토리>] — 어긋난 항목을 1행씩 출력한다. 무출력이면 통과.
# 본문 2번째 줄은 헬퍼와 같은 계산(H1 제목을 건너뛴 첫 비어 있지 않은 줄의 바로 다음 물리 행)으로 고른다.
# 10_rules 디렉토리를 생략하면 doc 템플릿의 디렉토리를 본다.
doc_tpl_violations() {
  local f="$1" rules="${2:-$TPL_DIR/doc/.ai/10_rules}" start line2 k
  start=$(awk 'NR == 1 && /^# / { next } NF { print NR; exit }' "$f")
  line2=$(sed -n "$((start + 1))p" "$f")
  [ "$line2" = "$SSOT_DOC" ] || echo '본문 두 번째 줄 doc 선언'
  [ "$(grep -c '원본 문서 > 이 repo 안내도 > 상위 워크스페이스 안내도' "$f")" -eq 1 ] || echo 'doc 우선순위 행'
  for k in ssot_dir publish; do
    awk -v key="$k" '
      /^## 프로젝트 도메인[[:space:]]*$/ { f = 1; next } f && /^## / { exit }
      f && /^\|/ { v = $0; sub(/^\|[[:space:]]*/, "", v); sub(/[[:space:]]*\|.*$/, "", v); if (v == key) { found = 1; exit } }
      END { exit !found }' "$f" || echo "프로젝트 도메인 표 $k 행"
  done
  awk '
    /^## 프로젝트 규칙[[:space:]]*$/ { f = 1; next } f && /^## / { exit }
    f && /^\|/ { v = $0; sub(/^\|[[:space:]]*/, "", v); sub(/[[:space:]]*\|.*$/, "", v); if (v == "`.ai/10_rules/document-convention.md`") { found = 1; exit } }
    END { exit !found }' "$f" || echo '프로젝트 규칙 표 문서 규약 행'
  [ -f "$rules/document-convention.md" ] || echo '문서 규약 파일'
}

# assert_doc_tpl_reject <설명> <위반 조각> <변형 명령...>
assert_doc_tpl_reject() {
  local desc="$1" want="$2"; shift 2
  local f="$TMP/doc-case.md" out
  cp "$DOC_TPL" "$f"
  "$@" "$f" || { ng "$desc — 변형 실패"; return; }
  out="$(doc_tpl_violations "$f")"
  if printf '%s\n' "$out" | grep -qF "$want"; then
    ok "$desc"
  else
    ng "$desc — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

d_dev_line()   { sed -i.bak 's/^> SSoT: .*/> SSoT: 소스 코드. 이 파일은 안내도일 뿐 진실의 원천이 아니다./' "$1" && rm -f "$1.bak"; }
d_dev_prio()   { sed -i.bak 's/원본 문서 > 이 repo 안내도 > 상위 워크스페이스 안내도/소스 코드 > 이 repo 안내도 > 상위 워크스페이스 안내도/' "$1" && rm -f "$1.bak"; }
d_no_root()    { sed -i.bak '/^| ssot_dir | /d' "$1" && rm -f "$1.bak"; }
d_no_publish() { sed -i.bak '/^| publish | /d' "$1" && rm -f "$1.bak"; }
d_no_conv()    { sed -i.bak '/^| `\.ai\/10_rules\/document-convention\.md` /d' "$1" && rm -f "$1.bak"; }

if [ -r "$DOC_TPL" ]; then
  out="$(doc_tpl_violations "$DOC_TPL")"
  if [ -z "$out" ]; then
    ok "doc 템플릿 고유 행·문서 규약 통과"
  else
    ng "doc 템플릿 고유 행·문서 규약 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
  assert_doc_tpl_reject 'doc 템플릿 dev 선언 원복 격추'     '본문 두 번째 줄 doc 선언'   d_dev_line
  assert_doc_tpl_reject 'doc 템플릿 dev 우선순위 원복 격추' 'doc 우선순위 행'            d_dev_prio
  assert_doc_tpl_reject 'doc 템플릿 ssot_dir 행 삭제 격추'  '프로젝트 도메인 표 ssot_dir 행' d_no_root
  assert_doc_tpl_reject 'doc 템플릿 publish 행 삭제 격추'   '프로젝트 도메인 표 publish 행'  d_no_publish
  assert_doc_tpl_reject 'doc 템플릿 문서 규약 행 삭제 격추'  '프로젝트 규칙 표 문서 규약 행'  d_no_conv
  mkdir -p "$TMP/rules-empty"
  out="$(doc_tpl_violations "$DOC_TPL" "$TMP/rules-empty")"
  if printf '%s\n' "$out" | grep -qxF '문서 규약 파일'; then
    ok 'doc 템플릿 문서 규약 파일 부재 격추'
  else
    ng "doc 템플릿 문서 규약 파일 부재 격추 — 위반에 '문서 규약 파일' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
else
  ng "doc 템플릿 고유 행: 준비된 doc 템플릿 없음 — $DOC_TPL"
fi

# --- update-1 문서 규약 복사 (SKILL.md 코드 블록 실행) ----------------------------
#
# 문서 규약은 사용자 관리 파일이라 update-1이 doc 프로파일에서만, 없을 때만 복사한다.
# 위 doc 템플릿 검사는 템플릿 쪽만 보므로 SKILL.md의 복사 분기를 지워도 통과한다 (#118 최종 감사 F-1).
# update-1단계 코드 블록을 그대로 꺼내 임시 repo에서 실행하고, 생긴 파일로 판정한다.

U1_BLOCK="$TMP/update1.sh"
CONV='.ai/10_rules/document-convention.md'

# update1_block <SKILL.md> → `### update-1단계` 절의 첫 bash 코드 블록 본문
update1_block() {
  awk '/^### update-1단계/ { f = 1; next }
       f && /^### / { exit }
       f && /^```bash$/ { c = 1; next }
       c && /^```$/ { exit }
       c' "$1"
}

# run_update1 <코드 블록 파일> <프로파일> <작업 디렉토리> — 블록을 그 디렉토리에서 실행한다.
run_update1() {
  (cd "$3" && SKILL_DIR="$HERE/.." PROFILE="$2" bash "$1") >/dev/null 2>&1
}

# update1_violations <코드 블록 파일> — 어긋난 동작을 1행씩 출력한다. 무출력이면 통과.
update1_violations() {
  local w
  w="$(mktemp -d "$TMP/u1.XXXXXX")"; mkdir -p "$w/.ai"
  run_update1 "$1" doc "$w"
  cmp -s "$w/$CONV" "$TPL_DIR/doc/$CONV" || echo 'doc 신규 복사'
  w="$(mktemp -d "$TMP/u1.XXXXXX")"; mkdir -p "$w/.ai/10_rules"; echo '사용자 내용' > "$w/$CONV"
  run_update1 "$1" doc "$w"
  [ "$(cat "$w/$CONV" 2>/dev/null)" = '사용자 내용' ] || echo 'doc 기존 내용 보존'
  w="$(mktemp -d "$TMP/u1.XXXXXX")"; mkdir -p "$w/.ai"
  run_update1 "$1" dev "$w"
  [ ! -e "$w/$CONV" ] || echo 'dev 미복사'
}

# assert_update1_reject <설명> <위반 행> <awk 변형 프로그램> [<위반 함수>] — 변형 대상이 없으면 "변형 실패"로 떨어진다.
# 위반 함수를 생략하면 update1_violations로 판정한다.
assert_update1_reject() {
  local f="$TMP/update1-case.sh" out
  awk "$3" "$U1_BLOCK" > "$f" || { ng "$1 — 변형 실패"; return; }
  out="$("${4:-update1_violations}" "$f")"
  if printf '%s\n' "$out" | grep -qxF "$2"; then
    ok "$1"
  else
    ng "$1 — 위반에 '$2' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

update1_block "$SKILL" > "$U1_BLOCK"
out="$(update1_violations "$U1_BLOCK")"
if [ -z "$out" ]; then
  ok "문서 규약 update-1 복사(doc 신규·기존 보존·dev 미복사) 통과"
else
  ng "문서 규약 update-1 복사(doc 신규·기존 보존·dev 미복사) 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
fi
assert_update1_reject '문서 규약 update-1 doc 분기 삭제 격추' 'doc 신규 복사' \
  '/^# doc 프로파일 전용/ { skip = 1; hit = 1 } skip && /^fi$/ { skip = 0; next } !skip { print } END { exit !hit }'
assert_update1_reject '문서 규약 update-1 보존 조건 삭제 격추' 'doc 기존 내용 보존' \
  'index($0, "[ ! -f .ai/10_rules/document-convention.md ] && \\") { hit = 1; next } { print } END { exit !hit }'
assert_update1_reject '문서 규약 update-1 프로파일 조건 변경 격추' 'dev 미복사' \
  '/^# doc 프로파일 전용/ { d = 1 } d && /^if \[ "\$PROFILE" = "doc" \]; then$/ { sub(/"doc"/, "\"dev\""); d = 0; hit = 1 } { print } END { exit !hit }'

# --- update-1 테스트 원칙 복사 (SKILL.md 코드 블록 실행) --------------------------
#
# 테스트 실행 원칙 쌍은 dev 전용이다 (#122). 공통 파일은 버전 고정이라 update-1이 늘 덮어쓰고,
# local은 사용자 관리라 없을 때만 복사한다. 위 문서 규약 절과 같은 코드 블록 실행으로 판정한다.

TP_COMMON='.ai/10_rules/testing-principles.md'
TP_LOCAL='.ai/10_rules/testing-principles-local.md'

# testing_update1_violations <코드 블록 파일> — 어긋난 동작을 1행씩 출력한다. 무출력이면 통과.
# doc 실행은 문서 규약 파일 생성으로 블록이 실제로 돌았는지 먼저 본다. 실행이 실패하면 미복사 검사가 그대로 통과하기 때문이다.
testing_update1_violations() {
  local w
  w="$(mktemp -d "$TMP/u1.XXXXXX")"; mkdir -p "$w/.ai"
  run_update1 "$1" dev "$w"
  cmp -s "$w/$TP_COMMON" "$TPL_DIR/dev/$TP_COMMON" || echo 'dev 공통 신규 복사'
  cmp -s "$w/$TP_LOCAL" "$TPL_DIR/dev/$TP_LOCAL" || echo 'dev local 신규 복사'
  w="$(mktemp -d "$TMP/u1.XXXXXX")"; mkdir -p "$w/.ai/10_rules"
  echo '구버전' > "$w/$TP_COMMON"; echo '사용자 내용' > "$w/$TP_LOCAL"
  run_update1 "$1" dev "$w"
  cmp -s "$w/$TP_COMMON" "$TPL_DIR/dev/$TP_COMMON" || echo 'dev 공통 덮어쓰기'
  [ "$(cat "$w/$TP_LOCAL" 2>/dev/null)" = '사용자 내용' ] || echo 'dev local 보존'
  w="$(mktemp -d "$TMP/u1.XXXXXX")"; mkdir -p "$w/.ai"
  run_update1 "$1" doc "$w"
  [ -e "$w/$CONV" ] || echo 'doc 실행 실패'
  { [ ! -e "$w/$TP_COMMON" ] && [ ! -e "$w/$TP_LOCAL" ]; } || echo 'doc 미복사'
}

out="$(testing_update1_violations "$U1_BLOCK")"
if [ -z "$out" ]; then
  ok "테스트 원칙 update-1 복사(dev 신규·공통 덮어쓰기·local 보존·doc 미복사) 통과"
else
  ng "테스트 원칙 update-1 복사(dev 신규·공통 덮어쓰기·local 보존·doc 미복사) 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
fi
assert_update1_reject '테스트 원칙 update-1 공통 파일 복사 삭제 격추' 'dev 공통 신규 복사' \
  'index($0, "10_rules/testing-principles.md\" .ai/") { hit = 1; next } { print } END { exit !hit }' \
  testing_update1_violations
assert_update1_reject '테스트 원칙 update-1 local 보존 조건 삭제 격추' 'dev local 보존' \
  'index($0, "[ ! -f .ai/10_rules/testing-principles-local.md ] && \\") { hit = 1; next } { print } END { exit !hit }' \
  testing_update1_violations
assert_update1_reject '테스트 원칙 update-1 공통 파일 덮어쓰기 조건 추가 격추' 'dev 공통 덮어쓰기' \
  'index($0, "10_rules/testing-principles.md\" .ai/") { print "  [ ! -f .ai/10_rules/testing-principles.md ] && \\"; hit = 1 } { print } END { exit !hit }' \
  testing_update1_violations

# --- init 설치: ide-tools 미배포 (SKILL.md 코드 블록 실행) ---------------------------
#
# IDE 도구 우선 규칙(`ide-tools.md`)은 더 배포하지 않는다 (#193). init-1단계 코드 블록을 임시 저장소에서 dev로 실행해
# 파일, 안내도 규칙 섹션, `context-loading.md` 어디에도 이 규칙이 없는지 본다.
# 격추는 템플릿 사본에 셋을 하나씩 되돌리고, 그 위반 하나만 나오는지 본다.

I1_BLOCK="$TMP/init1.sh"

# init1_block <SKILL.md> → `### init-1단계` 절의 첫 bash 코드 블록 본문. 자리표시자 두 줄은 빼고 환경 변수로 넘긴다.
init1_block() {
  awk '/^### init-1단계/ { f = 1; next }
       f && /^### / { exit }
       f && /^```bash$/ { c = 1; next }
       c && /^```$/ { exit }
       c && !/^(SKILL_DIR|PROFILE)=/' "$1"
}

# run_init1 <코드 블록 파일> <스킬 디렉토리> <작업 디렉토리> — 블록을 그 디렉토리에서 dev로 실행한다.
# 블록이 `rm -rf .ai`를 실행한다. 값이 비면 `cd ''`가 성공해 이 저장소의 `.ai/`를 지우므로, 러너의 임시 디렉토리 아래에 실제로 있는 디렉토리일 때만 실행한다.
run_init1() {
  { [ -n "$TMP" ] && [ -d "$TMP" ] && [ -n "$3" ] && [ -d "$3" ]; } || return 1
  case "$3" in "$TMP"/?*) ;; *) return 1 ;; esac
  (cd "$3" && SKILL_DIR="$2" PROFILE=dev bash "$1") >/dev/null 2>&1
}

# init1_ide_violations <스킬 디렉토리> — 어긋난 곳을 1행씩 출력한다. 무출력이면 통과.
# 블록이 실제로 돌았는지 dev 전용 파일과 안내도 규칙 표의 행으로 먼저 본다. 실행이 실패하면 나머지 검사가 그대로 통과하기 때문이다.
init1_ide_violations() {
  local w rules
  w="$(mktemp -d "$TMP/i1.XXXXXX")" || { echo '실행 실패'; return; }
  run_init1 "$I1_BLOCK" "$1" "$w" || { echo '실행 실패'; return; }
  rules="$(awk '/^## 프로젝트 규칙[[:space:]]*$/ { f = 1; next } f && /^## / { exit } f' "$w/.ai/AI-CONTEXT.md" 2>/dev/null)"
  { [ -f "$w/.ai/10_rules/architecture.md" ] && [ -s "$w/.ai/10_rules/context-loading.md" ] \
    && printf '%s\n' "$rules" | grep -F '`.ai/10_rules/architecture.md`' >/dev/null; } || { echo '실행 실패'; return; }
  [ ! -e "$w/.ai/10_rules/ide-tools.md" ] || echo '규칙 파일'
  ! printf '%s\n' "$rules" | grep -F 'ide-tools' >/dev/null || echo '안내도 규칙 섹션'
  ! grep -F 'ide-tools' "$w/.ai/10_rules/context-loading.md" >/dev/null || echo 'context-loading 안내'
}

# assert_init1_reject <설명> <위반 행> <변형 함수> — 변형 함수는 템플릿 사본 디렉토리를 받는다. 위반이 그 1행뿐이어야 한다.
assert_init1_reject() {
  local w out
  w="$(mktemp -d "$TMP/i1s.XXXXXX")" && cp -R "$TPL_DIR" "$w/templates" && "$3" "$w/templates" || { ng "$1 — 변형 실패"; return; }
  out="$(init1_ide_violations "$w")"
  if [ "$out" = "$2" ]; then
    ok "$1"
  else
    ng "$1 — 위반 '$2' 하나 기대, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

i_file() { echo '# IDE 도구 우선 규칙' > "$1/dev/.ai/10_rules/ide-tools.md"; }
i_row()  {
  awk '{ print } /^\| `\.ai\/10_rules\/file-change-policy\.md`/ { print "| `.ai/10_rules/ide-tools.md` | IDE 도구 우선 규칙 | 코드 탐색·수정·실행 전 |"; hit = 1 } END { exit !hit }' \
    "$1/dev/.ai/AI-CONTEXT.md" > "$1/ctx.tmp" && mv "$1/ctx.tmp" "$1/dev/.ai/AI-CONTEXT.md"
}
i_ctx()  {
  awk '{ print } /^- `\.ai\/10_rules\/testing-principles-local\.md`/ { print "- `.ai/10_rules/ide-tools.md` — 테스트·서버 실행과 디버깅에 쓸 도구 확인"; hit = 1 } END { exit !hit }' \
    "$1/shared/.ai/10_rules/context-loading.md" > "$1/ctx.tmp" && mv "$1/ctx.tmp" "$1/shared/.ai/10_rules/context-loading.md"
}

init1_block "$SKILL" > "$I1_BLOCK"
out="$(init1_ide_violations "$HERE/..")"
if [ -z "$out" ]; then
  ok "init 설치: ide-tools 미배포 통과"
else
  ng "init 설치: ide-tools 미배포 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
fi
assert_init1_reject 'init 설치: ide-tools 규칙 파일 배포 격추'       '규칙 파일'            i_file
assert_init1_reject 'init 설치: ide-tools 안내도 행 배포 격추'       '안내도 규칙 섹션'     i_row
assert_init1_reject 'init 설치: ide-tools context-loading 안내 배포 격추' 'context-loading 안내' i_ctx

# --- 이 저장소 안내도 -----------------------------------------------------------

REPO_CTX="$HERE/../../.ai/AI-CONTEXT.md"
if [ -r "$REPO_CTX" ]; then
  if "$CHECK" "$REPO_CTX" >/dev/null 2>&1; then
    ok "저장소 안내도: .ai/AI-CONTEXT.md 통과"
  else
    ng "저장소 안내도: 누락 — $("$CHECK" "$REPO_CTX" 2>&1 | tr '\n' ' ')"
  fi
else
  ok "저장소 안내도: 파일 없음 — 건너뜀"
fi

# --- 항목별 누락 검사 -----------------------------------------------------------
#
# dev 템플릿을 한 곳씩 망가뜨려 각 검사가 실제로 발동하는지 본다.
# 출력 문자열까지 대조해 다른 검사가 대신 걸려 통과처럼 보이는 것을 막는다.

BASE="$TMP/dev.md"

# assert_missing <설명> <출력 조각> <변형 명령...>
assert_missing() {
  local desc="$1" want="$2"; shift 2
  local f="$TMP/case.md" out rc
  cp "$BASE" "$f"
  "$@" "$f" || { ng "$desc — 변형 실패"; return; }
  out="$("$CHECK" "$f" 2>&1)"; rc=$?
  if [ "$rc" -ne 1 ]; then
    ng "$desc — exit 1 기대, 실제 $rc"
  elif printf '%s\n' "$out" | grep -qF "$want"; then
    ok "$desc"
  else
    ng "$desc — 출력에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

m_date()      { sed -i.bak "s/^> last updated: $TODAY$/> last updated: 오늘/" "$1" && rm -f "$1.bak"; }
m_ssot()      { sed -i.bak 's/^> SSoT: .*/> SSoT: 알아서 판단할 것./' "$1" && rm -f "$1.bak"; }
m_no_domain() { sed -i.bak 's/^## 프로젝트 도메인$/## 도메인 정보/' "$1" && rm -f "$1.bak"; }
m_no_kw()     { sed -i.bak 's/^| keywords | .*/| tags | <콤마 나열> |/' "$1" && rm -f "$1.bak"; }
m_no_rules()  { sed -i.bak 's/^## 프로젝트 규칙$/## 규칙 모음/' "$1" && rm -f "$1.bak"; }
m_no_premise() { sed -i.bak '/^> 전제: 상위 디렉토리에/d' "$1" && rm -f "$1.bak"; }
m_no_agent()  { sed -i.bak 's/^## 에이전트 운영 지침$/## 운영/' "$1" && rm -f "$1.bak"; }
m_ctxrow()    { sed -i.bak '/`\.ai\/10_rules\/context-loading\.md`/d' "$1" && rm -f "$1.bak"; }
m_wrrow()     { sed -i.bak '/`\.ai\/10_rules\/writing-principles\.md`/d' "$1" && rm -f "$1.bak"; }
m_tprow()     { grep -qF '`.ai/10_rules/testing-principles.md`' "$1" && sed -i.bak '/`\.ai\/10_rules\/testing-principles\.md`/d' "$1" && rm -f "$1.bak"; }
m_legacy()    { printf '\n## 워크스페이스 위치\n\n| 항목 | 값 |\n|------|----|\n| building | ws |\n' >> "$1"; }
# 5차 audit F-5 반례: 열 수는 3이지만 헤더 이름이 표준과 다른 표.
m_rules_hdr() { sed -i.bak 's/^| 파일 | 설명 | 사용 시점 |$/| foo | bar | baz |/' "$1" && rm -f "$1.bak"; }
m_rules_ord() { sed -i.bak 's/^| 파일 | 설명 | 사용 시점 |$/| 설명 | 파일 | 사용 시점 |/' "$1" && rm -f "$1.bak"; }

# PR #137 리뷰 반례: 규칙 표를 2열(파일·설명) 구버전 표로 줄인다. 헤더가 `파일`·`설명`이면
# 열 확장 보고와 함께 행 검사도 돌아야 하고, 헤더 이름이 다르면 행 검사를 건너뛰어야 한다.
m_rules_2col() {
  awk '
    /^## 프로젝트 규칙[[:space:]]*$/ { f = 1; print; next }
    f && /^## / { f = 0 }
    f && /^\|/ { split($0, c, "|"); print "|" c[2] "|" c[3] "|"; next }
    { print }
  ' "$1" > "$1.2col" && mv "$1.2col" "$1"
}
m_tp_2col()     { m_rules_2col "$1" && m_tprow "$1"; }
m_tp_2col_hdr() { m_tp_2col "$1" && sed -i.bak 's/^| 파일 | 설명 |$/| 항목 | 내용 |/' "$1" && rm -f "$1.bak"; }

# doc 선언 변형. dev 템플릿에서 출발해 "doc 선언이 `ssot_dir`·dev 표준 문구 4곳 검사를 켠다"를 고정한다.
# 유사 문구 변형은 `ssot_dir` 행·doc 문구 4곳이 있는 파일로 만들어 격추 원인을 2번째 줄로 한정한다.
m_doc_noroot() { sed -i.bak 's/^> SSoT: .*/> SSoT: 원본 문서. 이 파일은 안내도일 뿐 진실의 원천이 아니다./' "$1" && rm -f "$1.bak"; }
# PR #115 리뷰 반례: 이전 doc 템플릿(dev 선언·dev 표준 문구)에서 2번째 줄만 바꾸고 update가 `ssot_dir` 행을 보강한 상태.
m_doc_dev_text() {
  m_doc_noroot "$1" || return 1
  awk '{ print } /^\| keywords \| / { print "| ssot_dir | docs/ |" }' "$1" > "$1.root" && mv "$1.root" "$1"
}

# dev 표준 문구 4곳과 doc 템플릿 문구의 짝 (sed 구분자 `|`). D_* 는 dev → doc, R_* 는 doc → dev.
D_PRIO='s|\*\*소스 코드 > 이 repo 안내도 > 상위 워크스페이스 안내도\*\*|**원본 문서 > 이 repo 안내도 > 상위 워크스페이스 안내도**|'
D_TREE='s|# \[5순위\] 소스코드 엔트리포인트·호출 흐름 색인 (index.md로 선택적 참조)|# [5순위] SSoT 색인. 원본 문서(ssot_dir) 파일 지도 (index.md로 선택적 참조)|'
D_ENTRY='s|`60_codebase/index.md`(코드 진입점)|`60_codebase/index.md`(원본 문서 색인)|'
D_RULE='s|코드 상세는 `60_codebase/`|원본 문서 색인은 `60_codebase/`|'
R_PRIO='s|\*\*원본 문서 > 이 repo 안내도 > 상위 워크스페이스 안내도\*\*|**소스 코드 > 이 repo 안내도 > 상위 워크스페이스 안내도**|'
R_TREE='s|# \[5순위\] SSoT 색인\. 원본 문서(ssot_dir) 파일 지도 (index.md로 선택적 참조)|# [5순위] 소스코드 엔트리포인트·호출 흐름 색인 (index.md로 선택적 참조)|'
R_ENTRY='s|`60_codebase/index.md`(원본 문서 색인)|`60_codebase/index.md`(코드 진입점)|'
R_RULE='s|원본 문서 색인은 `60_codebase/`|코드 상세는 `60_codebase/`|'

# 4곳을 모두 doc 템플릿 문구로 바꾼 상태 (doc 전환 완료).
m_doc_root() { m_doc_dev_text "$1" && sed -i.bak -e "$D_PRIO" -e "$D_TREE" -e "$D_ENTRY" -e "$D_RULE" "$1" && rm -f "$1.bak"; }
# 전환 완료 상태에서 한 곳만 dev 표준 문구로 되돌린다. 나머지가 doc 문구라 격추 원인이 그 한 곳으로 한정된다.
m_doc_prio_dev()  { m_doc_root "$1" && sed -i.bak "$R_PRIO"  "$1" && rm -f "$1.bak"; }
m_doc_tree_dev()  { m_doc_root "$1" && sed -i.bak "$R_TREE"  "$1" && rm -f "$1.bak"; }
m_doc_entry_dev() { m_doc_root "$1" && sed -i.bak "$R_ENTRY" "$1" && rm -f "$1.bak"; }
m_doc_rule_dev()  { m_doc_root "$1" && sed -i.bak "$R_RULE"  "$1" && rm -f "$1.bak"; }
# 사용자가 고쳐 쓴 우선순위. dev 표준 문구를 부분 문자열로 품고 있어도 굵게 표시한 구간이 달라 보존 대상이다.
m_doc_prio_custom() { m_doc_root "$1" && sed -i.bak 's/\*\*원본 문서 > 이 repo 안내도/**원본 문서 > 소스 코드 > 이 repo 안내도/' "$1" && rm -f "$1.bak"; }
m_near_with_root() { m_doc_root "$1" && sed -i.bak 's/^> SSoT: .*/> SSoT: 원본 문서./' "$1" && rm -f "$1.bak"; }

# SKILL.md 검사 표가 허용하는 뒤 확장 열(앞 3열의 이름·순서는 그대로).
m_rules_4col() {
  awk '
    /^## 프로젝트 규칙[[:space:]]*$/ { f = 1; print; next }
    f && /^## / { f = 0 }
    f && /^\|/ {
      if ($0 ~ /^\|[-:| ]+\|$/) { print $0 "------|" }
      else if ($0 ~ /^\| 파일 \|/) { print $0 " 비고 |" }
      else { print $0 " <비고> |" }
      next
    }
    { print }
  ' "$1" > "$1.4col" && mv "$1.4col" "$1"
}

# 3차 audit F-8 반례: 앞 3열이 정상인 4열 표에서 필수 경로를 `파일` 셀 밖 확장 열로 옮긴다.
# 행 전체를 부분 문자열로 찾는 검사는 이 입력을 통과시키므로, `파일` 셀 정확 대조만 잡아낸다.
m_row_in_ext() {
  local path="$1" f="$2"
  m_rules_4col "$f" || return 1
  awk -v path="$path" '
    /^\|/ && index($0, "`" path "`") {
      n = split($0, c, "|")
      c[2] = " `.ai/10_rules/custom.md` "
      c[n-1] = " `" path "` "
      out = c[1]
      for (i = 2; i <= n; i++) out = out "|" c[i]
      print out
      next
    }
    { print }
  ' "$f" > "$f.ext" && mv "$f.ext" "$f"
}
m_ctx_in_ext() { m_row_in_ext '.ai/10_rules/context-loading.md' "$1"; }
m_wr_in_ext()  { m_row_in_ext '.ai/10_rules/writing-principles.md' "$1"; }
m_tp_in_ext()  { m_row_in_ext '.ai/10_rules/testing-principles.md' "$1"; }

# `testing-principles.md` 행은 dev 선언일 때만 검사한다 (#122). 행을 지운 같은 입력에서 선언만 바꿔
# 선언과 무관하게 늘 보고하는 구현을 걸러낸다. doc 선언은 doc 전환을 마친 상태라 헬퍼 전체가 통과해야 한다.
m_tp_doc()  { m_doc_root "$1" && m_tprow "$1"; }
m_tp_odd()  { m_tprow "$1" && m_ssot "$1"; }

# 4차 audit F-9 반례: 두 필수 행을 첫 번째 표에서 빼 같은 H2의 두 번째 표로 옮긴다.
# 탐색이 첫 번째 표 블록에서 멈추지 않으면 이 입력이 통과한다.
m_rows_in_2nd() {
  awk '
    /^## 프로젝트 규칙[[:space:]]*$/ { f = 1; print; next }
    f && /^## / { f = 0 }
    f && /^\|/ {
      t = 1
      if (index($0, "`.ai/10_rules/context-loading.md`") || index($0, "`.ai/10_rules/writing-principles.md`")) {
        moved = moved $0 "\n"
        next
      }
      print; next
    }
    f && t {
      print ""
      print "추가 규칙 표:"
      print ""
      print "| 파일 | 설명 | 사용 시점 |"
      print "|------|------|----------|"
      printf "%s", moved
      f = 0; t = 0
    }
    { print }
  ' "$1" > "$1.2nd" && mv "$1.2nd" "$1"
}

# assert_pass <설명> <변형 명령...>
#
# 통과를 기대하는 변형이다. assert_missing 과 짝을 이뤄 "허용하기로 한 입력"이 실제로
# 종료 코드 0인지 고정한다. 허용 범위를 문서에만 적어 두면 이후 보정이 조용히 좁힌다.
assert_pass() {
  local desc="$1"; shift
  local f="$TMP/case.md" out rc
  cp "$BASE" "$f"
  "$@" "$f" || { ng "$desc — 변형 실패"; return; }
  out="$("$CHECK" "$f" 2>&1)"; rc=$?
  if [ "$rc" -eq 0 ]; then
    ok "$desc"
  else
    ng "$desc — exit 0 기대, 실제 $rc ($(printf '%s' "$out" | tr '\n' ' '))"
  fi
}

# assert_not_reported <설명> <보고 기대 조각> <보고 금지 조각> <변형 명령...>
#
# 다른 누락은 보고되지만 특정 항목은 보고되지 않아야 하는 변형이다. 보고 기대 조각으로
# 헬퍼가 실제로 돌았는지를 먼저 확인한다. 실행이 실패해 출력이 비면 보고 금지 검사가 그대로 통과하기 때문이다.
assert_not_reported() {
  local desc="$1" want="$2" deny="$3"; shift 3
  local f="$TMP/case.md" out
  cp "$BASE" "$f"
  "$@" "$f" || { ng "$desc — 변형 실패"; return; }
  out="$("$CHECK" "$f" 2>&1)"
  if ! printf '%s\n' "$out" | grep -qF "$want"; then
    ng "$desc — 출력에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  elif printf '%s\n' "$out" | grep -qF "$deny"; then
    ng "$desc — 출력에 '$deny' 있음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  else
    ok "$desc"
  fi
}

assert_missing '본문 첫 줄 last updated'     "본문 첫 줄"                        m_date
assert_missing '본문 두 번째 줄 SSoT'         "본문 두 번째 줄 SSoT"              m_ssot
assert_missing '프로젝트 도메인 섹션'          "'## 프로젝트 도메인' 섹션"          m_no_domain
assert_missing '프로젝트 도메인 keywords 행'   'keywords` 행'                      m_no_kw
assert_missing '프로젝트 규칙 섹션'            '섹션 부재'                          m_no_rules
assert_missing 'context-loading.md 행'        'context-loading.md` 행'            m_ctxrow
assert_missing 'writing-principles.md 행'     'writing-principles.md` 행'         m_wrrow
assert_missing '에이전트 운영 지침 섹션'        "'## 에이전트 운영 지침' 섹션"       m_no_agent
assert_missing '전제 컨벤션 한 줄'             '전제 컨벤션 한 줄'                  m_no_premise
assert_missing '구버전 워크스페이스 위치 섹션'   "'## 워크스페이스 위치' 섹션"        m_legacy
assert_missing '프로젝트 규칙 표 헤더 이름(5차 audit F-5 반례)' '헤더 이름'          m_rules_hdr
assert_missing '프로젝트 규칙 표 헤더 순서'      '헤더 이름'                          m_rules_ord
assert_missing '2열 구버전 표에서도 testing-principles 행 누락 격추(PR #137 리뷰 반례)' 'testing-principles.md` 행' m_tp_2col
assert_not_reported '2열 표 헤더 이름이 다르면 행 검사 건너뜀' \
  '구버전 표 — 열 확장 대상' 'testing-principles.md` 행' m_tp_2col_hdr
assert_pass    '프로젝트 규칙 표 사용자 확장 열 허용'                                m_rules_4col
assert_missing 'context-loading.md 경로가 확장 열에만 있음(3차 audit F-8 반례)' 'context-loading.md` 행' m_ctx_in_ext
assert_missing 'writing-principles.md 경로가 확장 열에만 있음(3차 audit F-8 반례)' 'writing-principles.md` 행' m_wr_in_ext
assert_missing 'context-loading.md 행이 두 번째 표에만 있음(4차 audit F-9 반례)' 'context-loading.md` 행' m_rows_in_2nd
assert_missing 'writing-principles.md 행이 두 번째 표에만 있음(4차 audit F-9 반례)' 'writing-principles.md` 행' m_rows_in_2nd
assert_missing 'testing-principles 행 누락(dev 선언) 격추'               'testing-principles.md` 행' m_tprow
assert_missing 'testing-principles 행 경로가 확장 열에만 있음(dev 선언) 격추' 'testing-principles.md` 행' m_tp_in_ext
assert_pass    'testing-principles 행 누락이어도 doc 선언이면 무보고 통과'                          m_tp_doc
assert_not_reported 'testing-principles 행 누락이어도 비표준 선언이면 이 행 무보고 통과' \
  '본문 두 번째 줄 SSoT' 'testing-principles.md' m_tp_odd
assert_missing 'SSoT 선언 doc ssot_dir 행 없음 격추' 'ssot_dir` 행'           m_doc_noroot
assert_pass    'SSoT 선언 doc 문구 통과'                                      m_doc_root
assert_missing 'SSoT 선언 doc 전환 전 dev 표준 문구 잔존 격추(PR #115 리뷰 반례)' 'doc 선언의 충돌 우선순위' m_doc_dev_text
assert_missing 'SSoT 선언 doc dev 우선순위만 잔존 격추'          'doc 선언의 충돌 우선순위'                  m_doc_prio_dev
assert_missing 'SSoT 선언 doc 디렉토리 구조 트리 설명만 잔존 격추' "'## .ai 디렉토리 구조' 트리에 dev 표준 설명" m_doc_tree_dev
assert_missing 'SSoT 선언 doc 진입 절차 2번 설명만 잔존 격추'     "'### 진입 절차' 2번에 dev 표준 설명"        m_doc_entry_dev
assert_missing 'SSoT 선언 doc 작성 규칙 설명만 잔존 격추'         "'### 작성 규칙'에 dev 표준 설명"           m_doc_rule_dev
assert_pass    'SSoT 선언 doc 사용자 작성 우선순위 보존'                        m_doc_prio_custom
assert_missing 'SSoT 선언 doc 유사 문구 격추' '본문 두 번째 줄 SSoT'           m_near_with_root

# --- 프로젝트 규칙 표의 행 순서 (#138) ----------------------------------------------
#
# update-4 는 표준 행을 알파벳순 자리에 넣고, 순서가 어긋난 기존 표는 정렬을 권유한다.
# 헬퍼는 섹션 첫 표의 데이터 행이 `파일` 셀 기준 대소문자 무시 알파벳순인지 본다.
# 입력은 날짜를 바꾼 dev·doc 템플릿을 고쳐 만든다. 통과는 순서 항목 무보고, 격추는 순서 항목 보고다.

ORDER_KEY="'## 프로젝트 규칙' 표의 행 순서"
ORD="$TMP/ord"
mkdir -p "$ORD"

# order_case <설명> <순서 보고 기대 yes|no> <입력> [<기대 exit> <기대 출력 행 수>]
# 종료 코드와 출력 행 수를 주면 함께 대조한다. 다른 항목이 같이 걸리거나 어긋난 쌍마다 보고하는 구현을 막는다.
order_case() {
  local desc="$1" want="$2" f="$3" want_rc="${4:-}" want_n="${5:-}" out rc n hit=no
  out="$("$CHECK" "$f" 2>&1)"; rc=$?
  printf '%s\n' "$out" | grep -qF "$ORDER_KEY" && hit=yes
  n="$(printf '%s\n' "$out" | grep -c .)"
  if [ "$hit" != "$want" ]; then
    ng "$desc — 순서 보고 $want 기대, 실제 $hit (exit $rc: $(printf '%s' "$out" | tr '\n' ' '))"
  elif [ -n "$want_rc" ] && { [ "$rc" -ne "$want_rc" ] || [ "$n" -ne "$want_n" ]; }; then
    ng "$desc — exit ${want_rc}·출력 ${want_n}행 기대, 실제 exit ${rc}·${n}행: $(printf '%s' "$out" | tr '\n' ' ')"
  else
    ok "$desc"
  fi
}

# o_swap <파일> — 첫 데이터 행(`architecture.md`)과 다음 행을 맞바꾼다. 바뀐 것이 없으면 종료 코드 1이다.
o_swap() {
  awk '/^\| `\.ai\/10_rules\/architecture\.md`/ { a = $0; next } a != "" { print; print a; a = ""; next } { print }' "$1" > "$1.swap" || return 1
  if cmp -s "$1" "$1.swap"; then rm -f "$1.swap"; return 1; fi
  mv "$1.swap" "$1"
}

# o_has <파일> <문자열> — 변형 결과에 문자열이 없으면 실패로 센다.
# 변형이 헛돌면 무보고를 기대하는 통과 케이스가 원래 입력으로 그대로 통과하기 때문이다.
o_has() { grep -qF -e "$2" "$1" || ng "행 순서: 변형 실패 — $(basename "$1")에 '$2' 없음"; }

cp "$TMP/dev.md" "$ORD/dev-ok.md"
cp "$TMP/doc.md" "$ORD/doc-ok.md"
sed 's#`\.ai/10_rules/coding-convention\.md`#`.ai/10_rules/Coding-convention.md`#' "$TMP/dev.md" > "$ORD/upper-ok.md"
o_has "$ORD/upper-ok.md" '`.ai/10_rules/Coding-convention.md`'
awk '{ print } /^\| `\.ai\/10_rules\/context-loading\.md`/ { print "| `.ai/10_rules/context-loading.md` | 중복 | 중복 |" }' "$TMP/dev.md" > "$ORD/dup-ok.md"
o_has "$ORD/dup-ok.md" '| 중복 | 중복 |'
awk '{ print } /^\| `\.ai\/10_rules\/writing-principles\.md`/ {
  print ""; print "| 파일 | 설명 | 사용 시점 |"; print "|------|------|----------|"; print "| `z.md` | z | z |"; print "| `a.md` | a | a |"
}' "$TMP/dev.md" > "$ORD/second-ok.md"
o_has "$ORD/second-ok.md" '| `a.md` | a | a |'
cp "$TMP/dev.md" "$ORD/swap.md"
o_swap "$ORD/swap.md" || ng '행 순서: 변형 실패 — swap.md 맞바꿈 없음'
cp "$ORD/swap.md" "$ORD/othername.md" && m_rules_hdr "$ORD/othername.md"
cp "$ORD/swap.md" "$ORD/nosection.md" && m_no_rules "$ORD/nosection.md"
o_has "$ORD/nosection.md" '## 규칙 모음'
cp "$ORD/swap.md" "$ORD/2col.md" && m_rules_2col "$ORD/2col.md"
grep -qxF '| 파일 | 설명 |' "$ORD/2col.md" || ng '행 순서: 변형 실패 — 2col.md에 2열 헤더 행 없음'
cp "$ORD/swap.md" "$ORD/4col.md" && m_rules_4col "$ORD/4col.md"
o_has "$ORD/4col.md" '| 파일 | 설명 | 사용 시점 | 비고 |'
sed 's#`\.ai/10_rules/architecture\.md`#`.ai/10_rules/Delta.md`#' "$TMP/dev.md" > "$ORD/upper-ng.md"

order_case '행 순서: 정렬된 dev 템플릿 무보고 통과'                         no  "$ORD/dev-ok.md" 0 0
order_case '행 순서: 정렬된 doc 템플릿 무보고 통과'                         no  "$ORD/doc-ok.md" 0 0
order_case '행 순서: 대소문자만 다른 정렬 표(Coding-convention.md) 무보고 통과' no  "$ORD/upper-ok.md" 0 0
order_case '행 순서: 같은 경로 행 연속 무보고 통과'                          no  "$ORD/dup-ok.md" 0 0
order_case '행 순서: 같은 섹션 둘째 표만 어긋나면 무보고 통과'               no  "$ORD/second-ok.md" 0 0
order_case '행 순서: 헤더 이름이 다른 3열 표의 어긋남 무보고 통과'           no  "$ORD/othername.md"
order_case '행 순서: 섹션 부재면 무보고 통과'                               no  "$ORD/nosection.md"
order_case '행 순서: 두 행 맞바꿈 1행 보고 격추'                            yes "$ORD/swap.md" 1 1
order_case '행 순서: 대소문자 무시로 어긋난 표(Delta.md) 격추'              yes "$ORD/upper-ng.md" 1 1
order_case '행 순서: 헤더가 파일·설명인 2열 표의 어긋남 격추'               yes "$ORD/2col.md"
order_case '행 순서: 확장 열 4열 표의 어긋남 격추'                          yes "$ORD/4col.md" 1 1

# --- 건물 repo SSoT 선언 ----------------------------------------------------------
#
# 헬퍼는 입력 파일 옆 `60_codebase/repository.yaml` 존재로 건물 repo를 판정한다.
# 위 케이스들은 `$TMP/case.md` 옆에 그 파일이 없어야 하므로 repo 구조를 별도 디렉토리에 만든다.

# assert_building <설명> <프로파일 템플릿> <repository.yaml 유무 yes|no> <기대 exit> <건물 보고 기대 yes|no> [<2번째 줄 치환>]
assert_building() {
  local desc="$1" src="$2" yaml="$3" want_rc="$4" want_msg="$5" line2="${6:-}" dir out rc hit=no
  dir="$(mktemp -d "$TMP/bld.XXXXXX")"
  mkdir -p "$dir/.ai/60_codebase"
  [ "$yaml" = yes ] && : > "$dir/.ai/60_codebase/repository.yaml"
  prepare "$src" "$dir/.ai/AI-CONTEXT.md"
  if [ -n "$line2" ]; then
    sed -i.bak "s/^> SSoT: .*/$line2/" "$dir/.ai/AI-CONTEXT.md" && rm -f "$dir/.ai/AI-CONTEXT.md.bak"
  fi
  out="$("$CHECK" "$dir/.ai/AI-CONTEXT.md" 2>&1)"; rc=$?
  printf '%s\n' "$out" | grep -qF '건물 repo 선언' && hit=yes
  if [ "$rc" -eq "$want_rc" ] && [ "$hit" = "$want_msg" ]; then
    ok "$desc"
  else
    ng "$desc — exit $want_rc·건물 보고 $want_msg 기대, 실제 exit $rc·건물 보고 $hit ($(printf '%s' "$out" | tr '\n' ' '))"
  fi
}

assert_building '건물 repo doc 선언 보고 격추'                       "$TPL_DIR/doc/.ai/AI-CONTEXT.md" yes 1 yes
assert_building '건물 repo dev 선언 무보고 통과'                     "$TPL_DIR/dev/.ai/AI-CONTEXT.md" yes 0 no
assert_building '건물 repo 아님(repository.yaml 없음) doc 선언 무보고 통과' "$TPL_DIR/doc/.ai/AI-CONTEXT.md" no 0 no
assert_building '건물 repo 비표준 선언 중복 보고 없음 통과'           "$TPL_DIR/dev/.ai/AI-CONTEXT.md" yes 1 no '> SSoT: 알아서 판단할 것.'

# --- 프로젝트 규칙 표 상태 3분기 --------------------------------------------------
#
# 조치가 상태별로 갈리므로 세 상태가 서로 다른 메시지로 나와야 한다.
# fixtures/update4-idempotent/ 의 입력 파일이 그 상태들의 실제 예시다.

# assert_fixture <케이스> <출력 조각>
assert_fixture() {
  local case_name="$1" want="$2"
  local f="$FIX/$case_name.input.md"
  local out rc
  if [ ! -r "$f" ]; then ng "fixture 상태 판정($case_name): 파일 없음 — $f"; return; fi
  out="$("$CHECK" "$f" 2>&1)"; rc=$?
  if [ "$rc" -ne 1 ]; then
    ng "fixture 상태 판정($case_name) — exit 1 기대, 실제 $rc"
  elif printf '%s\n' "$out" | grep -qF "$want"; then
    ok "fixture 상태 판정($case_name): $want"
  else
    ng "fixture 상태 판정($case_name) — 출력에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

assert_fixture 'no-rules-section' '섹션 부재'
assert_fixture 'no-rules-table'   '섹션은 있고 표 부재'
assert_fixture 'legacy-two-col'   '구버전 표 — 열 확장 대상'
assert_fixture 'missing-rows'     'context-loading.md` 행'
assert_fixture 'missing-rows-doc' 'context-loading.md` 행'
# dev 선언 + doc 프로파일 선택 상태 (#136, K-0018). 기대 파일은 doc 골격 뒤에 dev 전용 표준 행 1개를 넣은 결과다.
assert_fixture 'no-rules-section-mismatch' '섹션 부재'
assert_fixture 'no-rules-table-mismatch'   '섹션은 있고 표 부재'
# 행 순서만 어긋난 4열 표 (#138). 기대 파일은 정렬을 승인해 행 단위로 재정렬한 결과다.
assert_fixture 'unsorted-rows' "표의 행 순서"

# 2열 구버전 표는 열 확장과 함께 표준 행 누락도 보고한다 (PR #137 리뷰). 기대 파일은 표준 행 3개를 넣은 상태라,
# 출력된 항목만 조치하는 절차로 그 결과에 닿으려면 세 행이 모두 보고돼야 한다.
{
  out="$("$CHECK" "$FIX/legacy-two-col.input.md" 2>&1)"
  for row in context-loading writing-principles testing-principles; do
    if printf '%s\n' "$out" | grep -qF "${row}.md\` 행"; then
      ok "fixture 상태 판정(legacy-two-col): ${row}.md 행 누락 보고"
    else
      ng "fixture 상태 판정(legacy-two-col) — ${row}.md 행 누락 보고 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
    fi
  done
}

# 표가 없는 상태에서는 표준 행 검사를 수행하지 않는다 — 같은 결함을 검사하는 행 수만큼 세지 않기 위함이다.
{
  out="$("$CHECK" "$FIX/no-rules-section.input.md" 2>&1)"
  if printf '%s\n' "$out" | grep -qF 'context-loading.md` 행'; then
    ng "선행 조건: 표 부재 상태에서 행 검사가 함께 발동했습니다"
  else
    ok "선행 조건: 표 부재 상태에서는 행 검사를 건너뜀"
  fi
}

# --- 검사 표 행 수 (SKILL.md 대조) -------------------------------------------------
#
# 헬퍼가 다루는 12종 외 2종(디렉토리 구조 관련)은 의도적으로 제외했다.
# SKILL.md 표가 늘면 이 검사가 걸려 제외 범위를 다시 판단하게 한다.

rows="$(awk '
  /^#### 멱등 보강 검사/ { f = 1; next }
  f && /^#### / { exit }
  f && /^\|/ { n++ }
  END { print n + 0 }
' "$SKILL")"
# 헤더·구분선 2행을 뺀 항목 수
items=$((rows - 2))
[ "$items" -eq 14 ] \
  && ok "SKILL.md 멱등 보강 검사 표: ${items}행 (헬퍼 12종 + 트리 관련 2종 제외)" \
  || ng "SKILL.md 멱등 보강 검사 표가 ${items}행입니다 — 헬퍼의 제외 범위를 다시 판단하세요"

# --- 사용오류 ------------------------------------------------------------------

assert_usage_error() {
  local desc="$1"; shift
  "$CHECK" "$@" >/dev/null 2>&1
  case "$?" in
    2) ok "사용오류: $desc (exit 2)" ;;
    *) ng "사용오류: $desc — exit 2 기대, 실제 $?" ;;
  esac
}

assert_usage_error '인자 없음'
assert_usage_error '읽을 수 없는 파일'  "$TMP/absent.md"
assert_usage_error '알 수 없는 옵션'    --bogus dev "$BASE"
assert_usage_error '파일 중복'         "$BASE" "$BASE"

# --- 문서 변형 도구 ---------------------------------------------------------------
#
# 아래 블록들은 원본 사본에 변형 하나를 적용하고 그 규칙의 위반이 나오는지 본다 (context-harvest 러너와 같은 방식).
# 변형 대상 문자열이 없으면 종료 코드 1로 "변형 실패"가 되어, 본문이 바뀌었는데 케이스가 헛도는 것을 막는다.

# sub_str <파일> <찾을 문자열> <바꿀 문자열> — 첫 등장 하나를 바꾼다(고정 문자열 대조).
sub_str() {
  awk -v s="$2" -v r="$3" '
    !done && (i = index($0, s)) { $0 = substr($0, 1, i - 1) r substr($0, i + length(s)); done = 1 }
    { print }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}
cut_str() { sub_str "$1" "$2" ''; }

# drop_line <파일> <문자열> — 문자열을 포함한 행을 모두 지운다.
drop_line() {
  awk -v s="$2" 'index($0, s) { hit = 1; next } { print } END { exit !hit }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# drop_sec <파일> <제목 행> — 제목 행부터 다음 `## ` 전까지 지운다.
drop_sec() {
  awk -v h="$2" '$0 == h { f = 1; hit = 1; next } f && /^## / { f = 0 } !f { print } END { exit !hit }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# --- ADR index 수명 주기 ---------------------------------------------------------
#
# ADR을 쓰거나 고치는 쪽(이슈 작업, context-harvest)은 `50_adr/index.md`의 `## 수명 주기`에서
# 경우별 처리·상태 줄·옮길 때 갱신 규칙을 읽는다 (#121). 라벨 행과 인용 문구는 이슈 spec이 정한 경계다.
# 이 저장소 사본(`.ai/50_adr/index.md`)은 `sync-owned.sh --dirs`로 맞추므로 템플릿과 섹션 본문이 같은지도 본다
# (파일이 없으면 건너뛴다).

ADR_TPL="$TPL_DIR/shared/.ai/50_adr/index.md"
REPO_ADR="$HERE/../../.ai/50_adr/index.md"

# adr_sec <파일> — `## 수명 주기` 다음부터 다음 `## ` 전까지.
adr_sec() { awk '/^## 수명 주기$/ { f = 1; next } f && /^## / { exit } f' "$1"; }

# adr_line <섹션 본문> <라벨> <위반 행> <문자열...> — `- **<라벨>**:` 행이 정확히 1개이고 문자열을 모두 담는지 본다.
adr_line() {
  local s="$1" label="$2" bad="$3" l x; shift 3
  l="$(printf '%s\n' "$s" | grep -E "^- \*\*$label\*\*:")"
  [ "$(printf '%s\n' "$l" | grep -c .)" -eq 1 ] || { echo "$bad"; return; }
  for x in "$@"; do printf '%s' "$l" | grep -qF -- "$x" || { echo "$bad"; return; }; done
}

# adr_superseded_ok <파일> — 파일 목록 `superseded/` 행이 1개이고 새 설명으로 시작하며 옛 설명이 없다.
adr_superseded_ok() {
  [ "$(grep -c '^| `superseded/` |' "$1")" -eq 1 ] \
    && grep -q '^| `superseded/` | 대체·폐기된 결정' "$1" \
    && ! grep -qF '대체된 결정 (대체한 ADR 번호를 문서 내에 명시)' "$1"
}

# adr_violations <템플릿> [<사본>] — 어긋난 항목을 1행씩 출력한다. 무출력이면 통과.
# 표는 섹션 안 유일한 표로 보고, 헤더(`| 경우 |`)를 뺀 `| ` 행이 경우 행이다. 위치는 마지막 열이다.
adr_violations() {
  local t="$1" c="${2:-}" s rows loc
  [ "$(grep -c '^## 수명 주기$' "$t")" -eq 1 ] || echo '섹션 수'
  s="$(adr_sec "$t")"
  rows="$(printf '%s\n' "$s" | grep '^| ' | grep -v '^| 경우 |')"
  loc="$(printf '%s\n' "$rows" | awk -F'|' 'NF > 2 { print $(NF-1) }')"
  { [ "$(printf '%s\n' "$rows" | grep -c '^| ')" -eq 4 ] \
    && [ "$(printf '%s\n' "$loc" | grep -c 'active/')" -eq 2 ] \
    && [ "$(printf '%s\n' "$loc" | grep -c 'superseded/')" -eq 2 ]; } || echo '경우 행'
  adr_line "$s" '일부 변경과 대체의 경계' '경계 행' '결정 항목이 하나라도 유효하면'
  adr_line "$s" '상태 줄' '상태 줄 행' \
    '`- **상태**:`' '`유효`' '`대체(ADR <번호>)`' '`폐기(이슈 #N)`' '상태 줄이 없는 ADR은 `유효`로 봅니다'
  adr_line "$s" '대체·폐기된 ADR 읽기' '읽기 행' '제약으로 쓰지 않고 이력을 확인할 때만 읽습니다'
  adr_line "$s" '옮길 때 index 갱신' 'index 갱신 행' '`superseded/` 행 아래로'
  adr_line "$s" '들어오는 링크 갱신' '링크 갱신 행' \
    '`50_adr/active/<파일>`' '(`.ai/90_issues/archive/` 제외)' '상대 경로 깊이는 링크가 있는 문서 위치에서 다시 계산합니다' '파일명으로'
  printf '%s\n' "$s" | grep -E '^- \*\*들어오는 링크 갱신\*\*:' | grep -qE 'check-ledger-links|K-<번호>' \
    && echo '링크 갱신 원장 표기'
  adr_superseded_ok "$t" || echo 'superseded 설명'
  if [ -n "$c" ]; then
    { [ "$(grep -c '^## 수명 주기$' "$c")" -eq 1 ] && [ "$s" = "$(adr_sec "$c")" ]; } || echo '사본 섹션 불일치'
    adr_superseded_ok "$c" || echo '사본 superseded 설명'
  fi
}

# assert_adr_reject <설명> <위반 행> <변형 명령...> — 템플릿 사본과 사본 자리(템플릿 복제)를 만든 뒤 변형한다.
mkdir -p "$TMP/adr"
C_ADR="$TMP/adr/index.md"
C_ADR_COPY="$TMP/adr/copy.md"
assert_adr_reject() {
  local desc="$1" want="$2" out; shift 2
  cp "$ADR_TPL" "$C_ADR"; cp "$ADR_TPL" "$C_ADR_COPY"
  "$@" || { ng "$desc — 변형 실패"; return; }
  out="$(adr_violations "$C_ADR" "$C_ADR_COPY")"
  if printf '%s\n' "$out" | grep -qxF "$want"; then
    ok "$desc"
  else
    ng "$desc — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

if [ -r "$ADR_TPL" ]; then
  if [ -r "$REPO_ADR" ]; then
    desc='ADR 수명 주기 템플릿 규칙·저장소 사본 일치 통과'; out="$(adr_violations "$ADR_TPL" "$REPO_ADR")"
  else
    desc='ADR 수명 주기 템플릿 규칙(저장소 사본 없음, 대조 건너뜀) 통과'; out="$(adr_violations "$ADR_TPL")"
  fi
  if [ -z "$out" ]; then
    ok "$desc"
  else
    ng "$desc — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
  assert_adr_reject 'ADR 수명 주기 섹션 삭제 격추'           '섹션 수'       drop_sec "$C_ADR" '## 수명 주기'
  assert_adr_reject 'ADR 수명 주기 경우 행 삭제 격추'        '경우 행'       drop_line "$C_ADR" '| 대체 결정 없이 폐기 |'
  assert_adr_reject 'ADR 수명 주기 경계 문구 삭제 격추'      '경계 행'       cut_str "$C_ADR" '결정 항목이 하나라도 유효하면 '
  assert_adr_reject 'ADR 수명 주기 상태 값 변경 격추'        '상태 줄 행'    sub_str "$C_ADR" '`폐기(이슈 #N)` 중' '`폐기` 중'
  assert_adr_reject 'ADR 수명 주기 읽기 규칙 삭제 격추'      '읽기 행'       drop_line "$C_ADR" '- **대체·폐기된 ADR 읽기**:'
  assert_adr_reject 'ADR 수명 주기 index 갱신 행 삭제 격추'  'index 갱신 행' drop_line "$C_ADR" '- **옮길 때 index 갱신**:'
  assert_adr_reject 'ADR 수명 주기 링크 확인 수단 변경 격추' '링크 갱신 행'  sub_str "$C_ADR" '옮긴 ADR 파일명으로' '옮긴 ADR 이름으로'
  assert_adr_reject 'ADR 수명 주기 링크 갱신 원장 표기 원복 격추' '링크 갱신 원장 표기' \
    sub_str "$C_ADR" '`50_adr/active/<파일>`' '`70_ledger/active/K-<번호>-`'
  assert_adr_reject 'ADR 수명 주기 superseded 설명 원복 격추' 'superseded 설명' \
    sub_str "$C_ADR" '대체·폐기된 결정 (상태 줄에 대체한 ADR 번호 또는 폐기 이슈 번호를 적음)' '대체된 결정 (대체한 ADR 번호를 문서 내에 명시)'
  assert_adr_reject 'ADR 수명 주기 사본 섹션 불일치 격추'    '사본 섹션 불일치' \
    sub_str "$C_ADR_COPY" '제자리에서 고칩니다.' '제자리에서 고칩니다. 사본에만 있는 문장입니다.'
  assert_adr_reject 'ADR 수명 주기 사본 superseded 설명 원복 격추' '사본 superseded 설명' \
    sub_str "$C_ADR_COPY" '대체·폐기된 결정 (상태 줄에 대체한 ADR 번호 또는 폐기 이슈 번호를 적음)' '대체된 결정 (대체한 ADR 번호를 문서 내에 명시)'
else
  ng "ADR 수명 주기: 템플릿을 찾을 수 없습니다 — $ADR_TPL"
fi

# --- update-3 ADR 판정 -----------------------------------------------------------
#
# update-3 "기존 파일 정리"는 `50_adr/` 루트 파일을 상태 줄 값으로 나눈다 (#121).
# 본문 키워드 판정은 유효한 ADR(0007·0018 등)도 `superseded/`로 옮기므로 키워드 어휘가 남지 않았는지도 본다.
# 같은 파일의 하위 디렉토리 구조 표에도 `` | `50_adr/` | `` 행이 있어 `**이동 판단 기준:**` 뒤에서만 찾는다.

# u3_adr_violations <SKILL.md> — 어긋난 항목을 1행씩 출력한다. 무출력이면 통과.
u3_adr_violations() {
  local row x
  row="$(awk '/^\*\*이동 판단 기준:\*\*/ { f = 1; next } f && /^#/ { exit } f && /^\| `50_adr\/` \|/' "$1")"
  [ "$(printf '%s\n' "$row" | grep -c .)" -eq 1 ] || echo '판정 행 수'
  for x in '`- **상태**:`' '`대체(ADR <번호>)`' '`폐기(이슈 #N)`' '`superseded/`' '상태 줄이 없으면 `active/`'; do
    printf '%s' "$row" | grep -qF -- "$x" || { echo '판정 행 문구'; break; }
  done
  grep -qE 'deprecated|replaced' "$1" && echo '키워드 어휘'
}

mkdir -p "$TMP/skill"
C_SKILL="$TMP/skill/SKILL.md"

# assert_u3_adr_reject <설명> <위반 행> <변형 명령...>
assert_u3_adr_reject() {
  local desc="$1" want="$2" out; shift 2
  cp "$SKILL" "$C_SKILL"
  "$@" || { ng "$desc — 변형 실패"; return; }
  out="$(u3_adr_violations "$C_SKILL")"
  if printf '%s\n' "$out" | grep -qxF "$want"; then
    ok "$desc"
  else
    ng "$desc — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

out="$(u3_adr_violations "$SKILL")"
if [ -z "$out" ]; then
  ok 'update-3 ADR 판정 상태 줄 기준 통과'
else
  ng "update-3 ADR 판정 상태 줄 기준 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
fi
assert_u3_adr_reject 'update-3 ADR 판정 키워드 판정 원복 격추' '키워드 어휘' \
  sub_str "$C_SKILL" 'ADR의 `- **상태**:` 값이 `대체(ADR <번호>)`·`폐기(이슈 #N)`이면 `superseded/`, `유효`이거나 상태 줄이 없으면 `active/`로 이동' \
  '`superseded`, `deprecated`, `replaced` 등의 키워드가 있으면 `superseded/`, 아니면 `active/`로 이동'
assert_u3_adr_reject 'update-3 ADR 판정 상태 줄 없음 분기 삭제 격추' '판정 행 문구' \
  sub_str "$C_SKILL" '`유효`이거나 상태 줄이 없으면 `active/`' '`유효`이면 `active/`'
assert_u3_adr_reject 'update-3 ADR 판정 행 삭제 격추' '판정 행 수' drop_line "$C_SKILL" '| `50_adr/` | ADR의'

# --- update-3 fixture ------------------------------------------------------------
#
# update-3 "기존 파일 정리"는 AI가 수행하는 절차라 이동 결과는 fixtures/update3-file-cleanup/ 의
# 입력·기대 쌍으로 [QD] 모의 실행한다 (K-0001, #121). 여기서는 README 케이스 표의 `대상 행`이
# SKILL.md 이동 판단 기준 표의 디렉토리와 루트 상주 파일·`legacy/`를 모두 덮는지, 케이스 쌍이 빠짐없는지를 본다.
# 판단 기준 표에 행이 늘면 대상 행 대조가 실패해 fixture를 함께 늘리게 한다.

U3_FIX="$HERE/fixtures/update3-file-cleanup"

# u3_dirs <SKILL.md> — 이동 판단 기준 표의 디렉토리(백틱 안) 목록.
u3_dirs() {
  awk '/^\*\*이동 판단 기준:\*\*/ { f = 1; next } f && /^#/ { exit } f && /^\| `/' "$1" | awk -F'`' '{ print $2 }'
}
# u3_cases <fixture 디렉토리> — README 케이스 표의 케이스명 목록.
u3_cases() { awk -F'`' '/^\| `[a-z0-9-]+` \|/ { print $2 }' "$1/README.md"; }

# u3_cover_violations <SKILL.md> <fixture 디렉토리> — 대상 행 열이 덮지 못한 항목을 1행씩 출력한다.
u3_cover_violations() {
  local dirs cov d
  dirs="$(u3_dirs "$1")"
  [ -n "$dirs" ] || echo '판단 기준 표 추출'
  cov="$(awk -F'|' '/^\| `[a-z0-9-]+` \|/ { print $3 }' "$2/README.md")"
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    printf '%s\n' "$cov" | grep -qF "\`$d\`" || echo "대상 행 미포함 — $d"
  done <<< "$dirs"
  printf '%s\n' "$cov" | grep -qF '루트 상주 파일' || echo '대상 행 미포함 — 루트 상주 파일'
  printf '%s\n' "$cov" | grep -qF '`legacy/`' || echo '대상 행 미포함 — legacy/'
}

# u3_pair_violations <fixture 디렉토리> — 케이스 쌍 누락과 표에 없는 파일을 1행씩 출력한다.
u3_pair_violations() {
  local cases c f
  cases="$(u3_cases "$1")"
  [ -n "$cases" ] || echo '케이스 표 추출'
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    { [ -r "$1/$c.input.md" ] && [ -r "$1/$c.expected.md" ]; } || echo "쌍 없음 — $c"
  done <<< "$cases"
  for f in "$1"/*.input.md "$1"/*.expected.md; do
    [ -e "$f" ] || continue
    c="$(basename "$f")"; c="${c%.input.md}"; c="${c%.expected.md}"
    printf '%s\n' "$cases" | grep -qxF "$c" || echo "표에 없는 파일 — $(basename "$f")"
  done
}

C_U3_FIX="$TMP/u3-fix"

# assert_u3_fix_reject <설명> <위반 행> <변형 명령...> — SKILL.md 사본과 fixture 디렉토리 사본을 만든 뒤 변형한다.
assert_u3_fix_reject() {
  local desc="$1" want="$2" out; shift 2
  cp "$SKILL" "$C_SKILL"; rm -rf "$C_U3_FIX"; cp -R "$U3_FIX" "$C_U3_FIX"
  "$@" || { ng "$desc — 변형 실패"; return; }
  out="$(u3_cover_violations "$C_SKILL" "$C_U3_FIX"; u3_pair_violations "$C_U3_FIX")"
  if printf '%s\n' "$out" | grep -qxF "$want"; then
    ok "$desc"
  else
    ng "$desc — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

if [ -r "$U3_FIX/README.md" ]; then
  out="$(u3_cover_violations "$SKILL" "$U3_FIX")"
  if [ -z "$out" ]; then
    ok 'update-3 fixture 대상 행 대조 통과'
  else
    ng "update-3 fixture 대상 행 대조 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
  out="$(u3_pair_violations "$U3_FIX")"
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    if printf '%s\n' "$out" | grep -qxF "쌍 없음 — $c"; then
      ng "update-3 fixture 쌍: $c — input·expected 중 없는 파일이 있습니다"
    else
      ok "update-3 fixture 쌍: $c 통과"
    fi
  done <<< "$(u3_cases "$U3_FIX")"
  while IFS= read -r l; do
    [ -n "$l" ] && ng "update-3 fixture: $l"
  done <<< "$(printf '%s\n' "$out" | grep -v '^쌍 없음 — ')"
  assert_u3_fix_reject 'update-3 fixture 판단 기준 표 행 추가 격추' '대상 행 미포함 — 60_codebase/' \
    sub_str "$C_SKILL" '| `70_ledger/` | 항목의' '| `60_codebase/` | 격추용 행 |\n| `70_ledger/` | 항목의'
  assert_u3_fix_reject 'update-3 fixture 대상 행 50_adr 제거 격추' '대상 행 미포함 — 50_adr/' \
    sub_str "$C_U3_FIX/README.md" '`50_adr/`·루트 상주 파일' '루트 상주 파일'
  assert_u3_fix_reject 'update-3 fixture expected 파일 누락 격추' '쌍 없음 — adr' rm "$C_U3_FIX/adr.expected.md"
  assert_u3_fix_reject 'update-3 fixture 표에 없는 파일 격추'     '표에 없는 파일 — stray.input.md' \
    cp "$U3_FIX/adr.input.md" "$C_U3_FIX/stray.input.md"
else
  ng "update-3 fixture: README를 찾을 수 없습니다 — $U3_FIX/README.md"
fi

# --- context-loading 제약 문장 ---------------------------------------------------
#
# 1순위 규칙 문서의 "정책·ADR은 코드와 동등한 제약" 문장이 ADR index 수명 주기의 `superseded/` 읽기 규칙과
# 어긋나지 않게 `50_adr/superseded/` 제외를 담는지 본다 (#121). `context-loading.md`는 update-1이 항상 덮어쓰는
# 파일이라 이 저장소 사본(`.ai/10_rules/context-loading.md`)은 템플릿과 바이트 단위로 같아야 한다 (파일이 없으면 건너뛴다).
#
# 테스트 라우팅(#122): "테스트 작성·실행 시" 섹션이 하나 있고 테스트 원칙 두 파일을 순서대로 가리키는
# 항목 2개만 갖는지 본다. 섹션이 "존재하면 읽는다" 안내 아래에 있어야 파일이 없는 doc repo에서 건너뛰므로 그 안내와 SSoT 문장 사이에 있는지도 본다.

CTX_TPL="$TPL_DIR/shared/.ai/10_rules/context-loading.md"
REPO_CTX="$HERE/../../.ai/10_rules/context-loading.md"

# ctx_violations <템플릿> [<사본>] — 어긋난 항목을 1행씩 출력한다. 무출력이면 통과.
ctx_violations() {
  local l s p e
  l="$(grep -F '정책·ADR은 코드와 동등한 제약' "$1")"
  { [ "$(printf '%s\n' "$l" | grep -c .)" -eq 1 ] && printf '%s' "$l" | grep -qF '`50_adr/superseded/`'; } || echo '제약 문장'
  s="$(grep -nE '^## 테스트 작성·실행 시[[:space:]]*$' "$1" | cut -d: -f1)"
  p="$(grep -nF '작업 유형에 따라 아래 문서가 **존재하면** 먼저 읽는다' "$1" | head -1 | cut -d: -f1)"
  e="$(grep -nF '**SSoT는 `AI-CONTEXT.md`' "$1" | head -1 | cut -d: -f1)"
  { [ "$(printf '%s\n' "$s" | grep -c .)" -eq 1 ] && [ -n "$p" ] && [ -n "$e" ] && [ "$s" -gt "$p" ] && [ "$s" -lt "$e" ] \
    && [ "$(awk '/^## 테스트 작성·실행 시[[:space:]]*$/ { f = 1; next } f && /^(## |---)/ { exit } f && /^- / { sub(/ —.*/, ""); print }' "$1")" \
         = "$(printf '%s\n' '- `.ai/10_rules/testing-principles.md`' '- `.ai/10_rules/testing-principles-local.md`')" ]; } \
    || echo '테스트 라우팅'
  [ -z "${2:-}" ] || cmp -s "$1" "$2" || echo '사본 불일치'
}

C_CTX="$TMP/context-loading.md"
C_CTX_COPY="$TMP/context-loading-copy.md"

# assert_ctx_reject <설명> <위반 행> <변형 명령...> — 템플릿 사본과 사본 자리(템플릿 복제)를 만든 뒤 변형한다.
assert_ctx_reject() {
  local desc="$1" want="$2" out; shift 2
  cp "$CTX_TPL" "$C_CTX"; cp "$CTX_TPL" "$C_CTX_COPY"
  "$@" || { ng "$desc — 변형 실패"; return; }
  out="$(ctx_violations "$C_CTX" "$C_CTX_COPY")"
  if printf '%s\n' "$out" | grep -qxF "$want"; then
    ok "$desc"
  else
    ng "$desc — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

if [ -r "$CTX_TPL" ]; then
  if [ -r "$REPO_CTX" ]; then
    desc='context-loading 제약 문장·테스트 라우팅·저장소 사본 일치 통과'; out="$(ctx_violations "$CTX_TPL" "$REPO_CTX")"
  else
    desc='context-loading 제약 문장·테스트 라우팅(저장소 사본 없음, 대조 건너뜀) 통과'; out="$(ctx_violations "$CTX_TPL")"
  fi
  if [ -z "$out" ]; then
    ok "$desc"
  else
    ng "$desc — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
  assert_ctx_reject 'context-loading 제약 superseded 제외 삭제 격추' '제약 문장' \
    cut_str "$C_CTX" ' 단, `50_adr/superseded/`의 ADR은 제약으로 쓰지 않고 이력 확인에만 읽는다.'
  assert_ctx_reject 'context-loading 제약 사본 불일치 격추' '사본 불일치' \
    sub_str "$C_CTX_COPY" '이력 확인에만 읽는다.' '이력 확인에만 읽는다. 사본에만 있는 문장이다.'
  assert_ctx_reject 'context-loading 테스트 라우팅 삭제 격추' '테스트 라우팅' \
    drop_sec "$C_CTX" '## 테스트 작성·실행 시'
else
  ng "context-loading 제약: 템플릿을 찾을 수 없습니다 — $CTX_TPL"
fi

# --- 소유 구간 동기화 ---------------------------------------------------------------

# sync-owned.sh 를 임시 디렉토리에서 실행해 출력·종료 코드·파일 내용을 본다 (#134).
# 검사 함수는 헬퍼 경로를 받아 위반을 1행씩 출력한다. 격추 케이스는 보호 코드를 지운 사본을 같은 함수에 넣어
# 기대한 위반이 나오는지 본다. 지울 코드를 찾지 못하면 변형 실패로 처리한다.

OWN="$TMP/own"
OWN_SHARED="$TPL_DIR/shared/.ai"
OWN_L='> SSoT: 소스 코드. 이 파일은 안내도일 뿐 진실의 원천이 아니다.'
OWN_D='> SSoT: 원본 문서. 이 파일은 안내도일 뿐 진실의 원천이 아니다.'

own_fresh() { rm -rf "$OWN"; mkdir -p "$OWN/.ai"; }
own_sec() { awk -v h="$2" '$0 == h { f = 1; print; next } f && /^## / { exit } f' "$1"; }
own_has() { printf '%s\n' "$1" | grep -qxF -e "$2"; }

# own_ctx <파일> <SSoT 줄> <본문 줄>... — 안내도 입력을 쓴다.
own_ctx() {
  local f="$1" l="$2"; shift 2
  printf '%s\n' '# AI-CONTEXT.md' '' '> last updated: 2026-01-01' "$l" '' "$@" > "$f"
}

# own_ctx_same <파일> <프로파일> — 표준 섹션 4개가 템플릿과 같은지 본다.
own_ctx_same() {
  local s
  for s in '## .ai 디렉토리 구조' '## 에이전트 운영 지침' '## Git 정책' '## 이슈 작업 워크플로우'; do
    [ "$(own_sec "$1" "$s")" = "$(own_sec "$TPL_DIR/$2/.ai/AI-CONTEXT.md" "$s")" ] || return 1
  done
}

own_normal() {
  local h="$1" A="$OWN/.ai" o rc want r
  own_fresh
  mkdir -p "$A/50_adr" "$A/70_ledger"
  r="$OWN/real-entry.md"
  echo '구버전' > "$r"; chmod 600 "$r"
  ln -s "$r" "$A/70_ledger/ledger-entry-template.md"
  # 펜스 3종·정보 문자열의 백틱·인라인 코드·HTML 주석 안의 제목은 제목으로 세지 않는다. 제목 끝 공백은 무시한다.
  printf '%s\n' '# 50_adr 인덱스' '' '## 파일 목록' '' '```' '## 수명 주기' '```' '' '   ~~~' '## 수명 주기' '   ~~~' '' \
    '````' '```' '## 수명 주기' '```' '````' '' '```x```' '' '<!--' '## 수명 주기' '-->' '' '<!-- 한 줄 주석 -->' '`<!--` 는 주석이 아니다' '' > "$OWN/adr-head"
  { cat "$OWN/adr-head"; printf '%s\n' '## 수명 주기  ' '' '옛 문구' '' '## 메모' '' '사용자 메모'; } > "$A/50_adr/index.md"
  printf '%s\n' '# 70_ledger 인덱스' '' '옛 머리말' '' '## 파일 목록' '' '사용자 파일 행' '' '## 항목 목록' '' '| K-0001 | 사용자 행 |' '' '## 수명 주기' '' '옛 문구' > "$A/70_ledger/index.md"
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 프로젝트 목적' '' '사용자 목적' '' '## .ai 디렉토리 구조' '' '옛' '' \
    '## 에이전트 운영 지침' '' '옛' '' '## Git 정책' '' '옛' '' '## 이슈 작업 워크플로우' '' '옛'

  o="$("$h" --dirs "$TPL_DIR" "$A")"; rc=$?
  [ "$rc" -eq 0 ] || echo '--dirs 종료 코드'
  for want in '교체: 70_ledger/ledger-entry-template.md' '교체: 50_adr/index.md ## 수명 주기' \
    '교체: 70_ledger/index.md 머리말' '교체: 70_ledger/index.md ## 수명 주기'; do
    own_has "$o" "$want" || echo "출력 없음 [$want]"
  done
  cmp -s "$r" "$OWN_SHARED/70_ledger/ledger-entry-template.md" || echo '원장 템플릿 불일치'
  [ -L "$A/70_ledger/ledger-entry-template.md" ] || echo '심볼릭 링크 사라짐'
  [ "$(ls -l "$r" | cut -c1-10)" = '-rw-------' ] || echo '권한 바뀜'
  { cat "$OWN/adr-head"; own_sec "$OWN_SHARED/50_adr/index.md" '## 수명 주기'; printf '%s\n' '' '## 메모' '' '사용자 메모'; } > "$OWN/adr-want"
  cmp -s "$OWN/adr-want" "$A/50_adr/index.md" || echo '50_adr 결과 불일치'
  [ "$(awk '/^## /{exit} {print}' "$A/70_ledger/index.md")" = "$(awk '/^## /{exit} {print}' "$OWN_SHARED/70_ledger/index.md")" ] || echo '머리말 불일치'
  [ "$(own_sec "$A/70_ledger/index.md" '## 수명 주기')" = "$(own_sec "$OWN_SHARED/70_ledger/index.md" '## 수명 주기')" ] || echo '70_ledger 수명 주기 불일치'

  o="$("$h" --context "$TPL_DIR" "$A")"; rc=$?
  [ "$rc" -eq 0 ] || echo '--context 종료 코드'
  for want in '.ai 디렉토리 구조' '에이전트 운영 지침' 'Git 정책' '이슈 작업 워크플로우'; do
    own_has "$o" "교체: AI-CONTEXT.md ## $want" || echo "출력 없음 [$want]"
  done
  own_ctx_same "$A/AI-CONTEXT.md" dev || echo '표준 섹션 불일치'

  cp -R "$A" "$OWN/snap"
  o="$("$h" --dirs "$TPL_DIR" "$A"; "$h" --context "$TPL_DIR" "$A")"
  [ -z "$o" ] || echo '재실행 출력'
  diff -r "$OWN/snap" "$A" >/dev/null || echo '재실행 파일 변경'

  # 구간 끝 빈 줄만 다르면 변경으로 보지 않고 파일도 건드리지 않는다.
  awk '/^## 메모$/ { print ""; print "" } { print } END { print ""; print "" }' "$A/50_adr/index.md" > "$OWN/adr-blank"
  cp "$OWN/adr-blank" "$A/50_adr/index.md"
  o="$("$h" --dirs "$TPL_DIR" "$A")"
  [ -z "$o" ] || echo '빈 줄 차이 출력'
  cmp -s "$OWN/adr-blank" "$A/50_adr/index.md" || echo '빈 줄 차이 파일 변경'
}

own_missing() {
  local h="$1" A="$OWN/.ai" o rc rel
  own_fresh
  o="$("$h" --dirs "$TPL_DIR" "$A")"; rc=$?
  [ "$rc" -eq 0 ] || echo '빈 .ai 종료 코드'
  for rel in 30_contract/index.md 40_domain/index.md 40_domain/glossary.md 50_adr/index.md 60_codebase/index.md \
    70_ledger/index.md 70_ledger/ledger-entry-template.md; do
    own_has "$o" "추가: $rel" || echo "추가 행 없음 [$rel]"
    cmp -s "$A/$rel" "$OWN_SHARED/$rel" || echo "복사 불일치 [$rel]"
  done
  [ "$(printf '%s\n' "$o" | grep -c .)" -eq 7 ] || echo '빈 .ai 출력 행 수'

  own_fresh
  mkdir -p "$A/50_adr" "$A/70_ledger"
  printf '%s\n' '# 50_adr 인덱스' '' '## 파일 목록' '' '사용자 행' '' '' > "$A/50_adr/index.md"
  printf '%s\n' '# 70_ledger 인덱스' '' '## 항목 목록' '' '사용자 행' > "$A/70_ledger/index.md"
  o="$("$h" --dirs "$TPL_DIR" "$A")" || echo '섹션 없음 종료 코드'
  own_has "$o" '추가: 50_adr/index.md ## 수명 주기' || echo '50_adr 추가 행 없음'
  own_has "$o" '추가: 70_ledger/index.md ## 수명 주기' || echo '70_ledger 추가 행 없음'
  { printf '%s\n' '# 50_adr 인덱스' '' '## 파일 목록' '' '사용자 행' ''; own_sec "$OWN_SHARED/50_adr/index.md" '## 수명 주기' | awk 'NF { for (i = 1; i <= n; i++) print ""; n = 0; print; next } { n++ }'; } > "$OWN/adr-want"
  cmp -s "$OWN/adr-want" "$A/50_adr/index.md" || echo '파일 끝 추가 결과 불일치'

  # `##` 제목이 없어도 머리말을 교체하지 않는 파일은 끝에 추가한다.
  printf '%s\n' '# 50_adr 인덱스' '' '본문만 있음' > "$A/50_adr/index.md"
  o="$("$h" --dirs "$TPL_DIR" "$A")" || echo '제목 없는 50_adr 종료 코드'
  own_has "$o" '추가: 50_adr/index.md ## 수명 주기' || echo '제목 없는 50_adr 추가 행 없음'

  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 프로젝트 목적' '' '사용자 목적'
  o="$("$h" --context "$TPL_DIR" "$A")" || echo '표준 섹션 없음 종료 코드'
  [ "$(printf '%s\n' "$o" | grep -c '^추가: AI-CONTEXT.md ## ')" -eq 4 ] || echo '표준 섹션 추가 행 수'
  own_ctx_same "$A/AI-CONTEXT.md" dev || echo '추가한 표준 섹션 불일치'
  [ "$(grep '^## ' "$A/AI-CONTEXT.md" | tr '\n' '|')" = '## 프로젝트 목적|## .ai 디렉토리 구조|## 에이전트 운영 지침|## Git 정책|## 이슈 작업 워크플로우|' ] || echo '추가 순서 불일치'
}

own_preserve() {
  local h="$1" A="$OWN/.ai" s
  own_fresh
  mkdir -p "$A/40_domain" "$A/50_adr" "$A/70_ledger"
  echo '사용자 용어' > "$A/40_domain/glossary.md"
  echo '사용자 도메인 index' > "$A/40_domain/index.md"
  printf '%s\n' '# 50_adr 인덱스' '' '사용자 머리말' '' '## 파일 목록' '' '| `active/0001-x.md` | 사용자 행 |' '' '## 수명 주기' '' '옛 문구' '' '## Active ADR' '' '사용자 섹션' > "$A/50_adr/index.md"
  printf '%s\n' '# 70_ledger 인덱스' '' '옛 머리말' '' '## 파일 목록' '' '사용자 파일 행' '' '## 항목 목록' '' '| K-0001 | 사용자 행 |' '' '## 수명 주기' '' '옛 문구' '' '## 메모' '' '사용자 메모' > "$A/70_ledger/index.md"
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 프로젝트 목적' '' '사용자 목적' '' '## Git 정책' '' '옛 표' '' '## 사용자 섹션' '' '사용자 본문'
  cp "$A/50_adr/index.md" "$OWN/adr.before"; cp "$A/70_ledger/index.md" "$OWN/led.before"; cp "$A/AI-CONTEXT.md" "$OWN/ctx.before"
  "$h" --dirs "$TPL_DIR" "$A" >/dev/null || echo '--dirs 종료 코드'
  "$h" --context "$TPL_DIR" "$A" >/dev/null || echo '--context 종료 코드'
  [ "$(cat "$A/40_domain/glossary.md")" = '사용자 용어' ] || echo 'glossary 변경'
  [ "$(cat "$A/40_domain/index.md")" = '사용자 도메인 index' ] || echo 'index 변경'
  s='/^## 수명 주기$/ { s = 1; next } /^## / { s = 0 } !s'
  [ "$(awk "$s" "$OWN/adr.before")" = "$(awk "$s" "$A/50_adr/index.md")" ] || echo '50_adr 구간 밖 변경'
  s='BEGIN { s = 1 } /^## 수명 주기$/ { s = 1; next } /^## / { s = 0 } !s'
  [ "$(awk "$s" "$OWN/led.before")" = "$(awk "$s" "$A/70_ledger/index.md")" ] || echo '70_ledger 구간 밖 변경'
  s='/^## (\.ai 디렉토리 구조|에이전트 운영 지침|Git 정책|이슈 작업 워크플로우)$/ { s = 1; next } /^## / { s = 0 } !s'
  [ "$(awk "$s" "$OWN/ctx.before")" = "$(awk "$s" "$A/AI-CONTEXT.md")" ] || echo 'AI-CONTEXT 구간 밖 변경'
}

# own_fail_one <라벨> <기대 실패 행 접두어> <파일> <모드> <templates> — 종료 코드 1, 실패 행, 파일 무변경을 본다.
own_fail_one() {
  local label="$1" want="$2" f="$3" mode="$4" tpl="$5" h="$6" o rc rel
  rel="${f#"$OWN/.ai/"}"
  cp "$f" "$OWN/before"
  o="$("$h" "$mode" "$tpl" "$OWN/.ai")"; rc=$?
  [ "$rc" -eq 1 ] || echo "$label 종료 코드"
  printf '%s\n' "$o" | grep -qF -- "$want" || echo "$label 실패 행 없음"
  printf '%s\n' "$o" | grep -qE "^(교체|추가): ${rel}( |\$)" && echo "$label 변경 행 출력"
  cmp -s "$OWN/before" "$f" || echo "$label 파일 변경"
}

own_fail() {
  local h="$1" A="$OWN/.ai" T2="$OWN/tpl" o rc i
  own_fresh
  mkdir -p "$A/50_adr" "$A/70_ledger"

  # 한 대상이 실패해도 다른 대상은 계속 처리한다.
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '옛1' '' '## 수명 주기' '' '옛2' > "$A/50_adr/index.md"
  printf '%s\n' '# 70_ledger 인덱스' '' '옛 머리말' '' '## 수명 주기' '' '옛' > "$A/70_ledger/index.md"
  echo '구버전' > "$A/70_ledger/ledger-entry-template.md"
  cp "$A/50_adr/index.md" "$OWN/before"
  o="$("$h" --dirs "$TPL_DIR" "$A")"; rc=$?
  [ "$rc" -eq 1 ] || echo '같은 제목 종료 코드'
  printf '%s\n' "$o" | grep -qF '실패: 50_adr/index.md ## 수명 주기 — 같은 제목이 2개' || echo '같은 제목 실패 행 없음'
  cmp -s "$OWN/before" "$A/50_adr/index.md" || echo '같은 제목 파일 변경'
  own_has "$o" '교체: 70_ledger/index.md 머리말' || echo '실패 뒤 다른 대상 미처리'
  cmp -s "$A/70_ledger/ledger-entry-template.md" "$OWN_SHARED/70_ledger/ledger-entry-template.md" || echo '실패 뒤 원장 템플릿 미처리'

  # 한 파일의 구간 하나가 실패하면 그 파일의 다른 구간도 바꾸지 않는다.
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '옛' > "$A/50_adr/index.md"
  printf '%s\n' '# 70_ledger 인덱스' '' '옛 머리말' '' '## 수명 주기' '' '옛1' '' '## 수명 주기' '' '옛2' > "$A/70_ledger/index.md"
  own_fail_one '부분 실패' '실패: 70_ledger/index.md ## 수명 주기' "$A/70_ledger/index.md" --dirs "$TPL_DIR" "$h"

  printf '%s\n' '# 70_ledger 인덱스' '' '제목 없는 본문' > "$A/70_ledger/index.md"
  own_fail_one '제목 없음' '실패: 70_ledger/index.md 머리말' "$A/70_ledger/index.md" --dirs "$TPL_DIR" "$h"
  cp "$OWN_SHARED/70_ledger/index.md" "$A/70_ledger/index.md"

  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '```' '옛' > "$A/50_adr/index.md"
  own_fail_one '닫히지 않은 펜스' '실패: 50_adr/index.md — 닫히지 않은 코드 펜스' "$A/50_adr/index.md" --dirs "$TPL_DIR" "$h"
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '<!-- 옛' > "$A/50_adr/index.md"
  own_fail_one '닫히지 않은 주석' '실패: 50_adr/index.md — 닫히지 않은 HTML 주석' "$A/50_adr/index.md" --dirs "$TPL_DIR" "$h"

  mkdir -p "$T2"; cp -R "$TPL_DIR/shared" "$T2/shared"; cp -R "$TPL_DIR/dev" "$T2/dev"; cp -R "$TPL_DIR/doc" "$T2/doc"
  awk '/^## 수명 주기$/ { exit } { print }' "$TPL_DIR/shared/.ai/50_adr/index.md" > "$T2/shared/.ai/50_adr/index.md"
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '옛' > "$A/50_adr/index.md"
  own_fail_one '템플릿에 구간 없음' '실패: 50_adr/index.md ## 수명 주기 — 템플릿에 구간 없음' "$A/50_adr/index.md" --dirs "$T2" "$h"

  o="$("$h" --context "$TPL_DIR" "$A")"; rc=$?
  [ "$rc" -eq 1 ] || echo '안내도 없음 종료 코드'
  own_has "$o" '실패: AI-CONTEXT.md — 파일 없음' || echo '안내도 없음 실패 행 없음'

  own_ctx "$A/AI-CONTEXT.md" '> SSoT: 사내 위키.' '## Git 정책' '' '옛'
  own_fail_one '비표준 선언' '실패: AI-CONTEXT.md — 본문 2번째 줄이 표준 SSoT 선언이 아님' "$A/AI-CONTEXT.md" --context "$TPL_DIR" "$h"
  printf '%s\n' '# AI-CONTEXT.md' '' '## Git 정책' '' '옛' > "$A/AI-CONTEXT.md"
  own_fail_one '선언 없음' '실패: AI-CONTEXT.md — 본문 2번째 줄이 표준 SSoT 선언이 아님' "$A/AI-CONTEXT.md" --context "$TPL_DIR" "$h"
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## Git 정책' '' '옛1' '' '## Git 정책' '' '옛2'
  own_fail_one '안내도 같은 제목' '실패: AI-CONTEXT.md ## Git 정책 — 같은 제목이 2개' "$A/AI-CONTEXT.md" --context "$TPL_DIR" "$h"
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## Git 정책' '' '```' '옛'
  own_fail_one '안내도 닫히지 않은 펜스' '실패: AI-CONTEXT.md — 닫히지 않은 코드 펜스' "$A/AI-CONTEXT.md" --context "$TPL_DIR" "$h"
  awk '/^## Git 정책$/ { s = 1; next } /^## / { s = 0 } !s' "$TPL_DIR/dev/.ai/AI-CONTEXT.md" > "$T2/dev/.ai/AI-CONTEXT.md"
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## Git 정책' '' '옛'
  own_fail_one '안내도 템플릿에 구간 없음' '실패: AI-CONTEXT.md ## Git 정책 — 템플릿에 구간 없음' "$A/AI-CONTEXT.md" --context "$T2" "$h"

  # 덮어쓸 수 없는 파일은 실패로 보고하고 다른 대상은 계속 처리한다 (root 는 권한 검사를 받지 않아 건너뛴다).
  if [ "$(id -u)" -ne 0 ]; then
    printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '옛' > "$A/50_adr/index.md"
    chmod 444 "$A/50_adr/index.md"
    echo '구버전' > "$A/70_ledger/ledger-entry-template.md"
    own_fail_one '쓰기 실패' '실패: 50_adr/index.md — 쓰기 실패' "$A/50_adr/index.md" --dirs "$TPL_DIR" "$h"
    chmod 644 "$A/50_adr/index.md"
    cmp -s "$A/70_ledger/ledger-entry-template.md" "$OWN_SHARED/70_ledger/ledger-entry-template.md" || echo '쓰기 실패 뒤 다른 대상 미처리'
  fi

  "$h" >/dev/null 2>&1; [ $? -eq 2 ] || echo '모드 없음 종료 코드'
  "$h" --bogus "$TPL_DIR" "$A" >/dev/null 2>&1; [ $? -eq 2 ] || echo '알 수 없는 모드 종료 코드'
  "$h" --dirs "$TPL_DIR" >/dev/null 2>&1; [ $? -eq 2 ] || echo '인자 부족 종료 코드'
  "$h" --dirs "$OWN/none" "$A" >/dev/null 2>&1; [ $? -eq 2 ] || echo 'templates 없음 종료 코드'
  "$h" --dirs "$TPL_DIR" "$OWN/none" >/dev/null 2>&1; [ $? -eq 2 ] || echo '.ai 없음 종료 코드'
}

own_ssot() {
  local h="$1" A="$OWN/.ai"
  own_fresh
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## .ai 디렉토리 구조' '' '옛' '' '## 에이전트 운영 지침' '' '옛' '' '## Git 정책' '' '옛' '' '## 이슈 작업 워크플로우' '' '옛'
  "$h" --context "$TPL_DIR" "$A" >/dev/null || echo '소스 코드 선언 종료 코드'
  own_ctx_same "$A/AI-CONTEXT.md" dev || echo '소스 코드 선언 템플릿 불일치'

  own_ctx "$A/AI-CONTEXT.md" "$OWN_D" '## .ai 디렉토리 구조' '' '옛' '' '## 에이전트 운영 지침' '' '옛' '' '## Git 정책' '' '옛' '' '## 이슈 작업 워크플로우' '' '옛'
  "$h" --context "$TPL_DIR" "$A" >/dev/null || echo '원본 문서 선언 종료 코드'
  own_ctx_same "$A/AI-CONTEXT.md" doc || echo '원본 문서 선언 템플릿 불일치'

  # 선택 기준은 SSoT 선언이다. 건물 repo 는 doc 프로파일이어도 `소스 코드` 로 선언한다.
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| profile | doc |' '' '## 에이전트 운영 지침' '' '옛'
  "$h" --context "$TPL_DIR" "$A" >/dev/null || echo '건물 repo 조합 종료 코드'
  own_ctx_same "$A/AI-CONTEXT.md" dev || echo '건물 repo 조합 템플릿 불일치'
}

# 앞 공백 3칸까지의 제목은 경계로 세고 사용자 제목의 들여쓰기는 그대로 둔다. 4칸은 들여쓴 코드 블록이라 본문이다.
own_indent() {
  local h="$1" A="$OWN/.ai" I="$OWN/.ai/AI-CONTEXT.md" o
  own_fresh
  own_ctx "$I" "$OWN_L" '## Git 정책' '' '옛 표' '' '    ## 코드 블록 제목' '' \
    '  ## 사용자 섹션' '' '사용자 본문' '' \
    '   ## 이슈 작업 워크플로우' '' '옛' '' '  ### 들여쓴 소제목' '' '소제목 본문'
  o="$("$h" --context "$TPL_DIR" "$A")" || echo '들여쓴 제목 종료 코드'
  own_has "$o" '교체: AI-CONTEXT.md ## 이슈 작업 워크플로우' || echo '들여쓴 표준 제목 출력'
  grep -qxF '  ## 사용자 섹션' "$I" || echo '들여쓴 사용자 섹션 사라짐'
  grep -qxF '사용자 본문' "$I" || echo '들여쓴 사용자 본문 사라짐'
  grep -qxF '  ### 들여쓴 소제목' "$I" || echo '들여쓴 소제목 사라짐'
  grep -qxF '소제목 본문' "$I" || echo '들여쓴 소제목 본문 사라짐'
  grep -qxF '   ## 이슈 작업 워크플로우' "$I" && echo '들여쓴 표준 제목 남음'
  [ "$(grep -cxF '## 이슈 작업 워크플로우' "$I")" -eq 1 ] || echo '표준 제목 개수'
  grep -qxF '    ## 코드 블록 제목' "$I" && echo '4칸 제목을 경계로 셈'

  cp "$I" "$OWN/after"
  o="$("$h" --context "$TPL_DIR" "$A")"
  [ -z "$o" ] || echo '들여쓴 제목 재실행 출력'
  cmp -s "$OWN/after" "$I" || echo '들여쓴 제목 재실행 파일 변경'

  # 들여쓴 제목과 첫 열 제목은 같은 제목이다.
  own_ctx "$I" "$OWN_L" '## Git 정책' '' '옛 표' '' '  ## Git 정책' '' '옛 표'
  own_fail_one '들여쓴 같은 제목' '같은 제목이 2개' "$I" --context "$TPL_DIR" "$h"
}

own_subsec() {
  local h="$1" A="$OWN/.ai" s t
  own_fresh
  mkdir -p "$A/70_ledger"
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 에이전트 운영 지침' '' '옛 문구' '' \
    '### 진입 절차 (질의 → 답변)' '' '옛 절차' '' \
    '### 사용자 지침 1' '' '본문 1' '' '#### 더 깊은 제목' '' '깊은 본문' '' '```' '### 작성 규칙 (이 파일을 손볼 때)' '```' '' \
    '### 작성 규칙 (이 파일을 손볼 때)' '' '옛 규칙' '' \
    '### 사용자 지침 2' '' '본문 2' '' '## 사용자 섹션' '' '사용자 본문'
  "$h" --context "$TPL_DIR" "$A" >/dev/null || echo '안내도 종료 코드'
  s="$(own_sec "$A/AI-CONTEXT.md" '## 에이전트 운영 지침')"
  t="$(own_sec "$TPL_DIR/dev/.ai/AI-CONTEXT.md" '## 에이전트 운영 지침')"
  case "$s" in "$t"*) ;; *) echo '템플릿 본문이 앞에 없음' ;; esac
  own_has "$s" '### 사용자 지침 1' || echo '사용자 소제목 사라짐'
  own_has "$s" '깊은 본문' || echo '사용자 소제목 본문 사라짐'
  [ "$(printf '%s\n' "$s" | grep -n '^### 사용자 지침' | cut -d: -f2 | tr '\n' '|')" = '### 사용자 지침 1|### 사용자 지침 2|' ] || echo '사용자 소제목 순서'
  [ "$(printf '%s\n' "$s" | grep -cxF '### 진입 절차 (질의 → 답변)')" -eq 1 ] || echo '템플릿 소제목 중복'
  # 펜스 안의 같은 제목은 사용자 소제목 본문이라 그대로 남고, 진짜 소제목은 템플릿 것 하나만 남는다.
  [ "$(printf '%s\n' "$s" | grep -cxF '### 작성 규칙 (이 파일을 손볼 때)')" -eq 2 ] || echo '펜스 안 소제목 처리'
  own_has "$s" '옛 절차' && echo '옛 소제목 본문 남음'
  own_has "$s" '옛 규칙' && echo '옛 소제목 본문 남음'
  grep -qxF '사용자 본문' "$A/AI-CONTEXT.md" || echo '사용자 섹션 사라짐'

  # `## 수명 주기` 에도 같은 규칙을 쓴다.
  printf '%s\n' '# 70_ledger 인덱스' '' '## 수명 주기' '' '옛' '' '### 상태별 처리 (같은 결함이 다시 올라왔을 때)' '' '옛 처리' '' '### 사용자 메모' '' '메모 본문' > "$A/70_ledger/index.md"
  "$h" --dirs "$TPL_DIR" "$A" >/dev/null || echo '원장 index 종료 코드'
  s="$(own_sec "$A/70_ledger/index.md" '## 수명 주기')"
  t="$(own_sec "$OWN_SHARED/70_ledger/index.md" '## 수명 주기')"
  case "$s" in "$t"*) ;; *) echo '수명 주기 템플릿 본문이 앞에 없음' ;; esac
  own_has "$s" '### 사용자 메모' || echo '수명 주기 사용자 소제목 사라짐'
  [ "$(printf '%s\n' "$s" | grep -cxF '### 상태별 처리 (같은 결함이 다시 올라왔을 때)')" -eq 1 ] || echo '수명 주기 템플릿 소제목 중복'

  # 소제목을 옮긴 뒤 다시 실행해도 결과가 같다.
  cp -R "$A" "$OWN/snap"
  t="$("$h" --dirs "$TPL_DIR" "$A"; "$h" --context "$TPL_DIR" "$A")"
  [ -z "$t" ] || echo '소제목 재실행 출력'
  diff -r "$OWN/snap" "$A" >/dev/null || echo '소제목 재실행 파일 변경'
}

# own_run_partial <헬퍼> <라벨> <기대 실패 행> <대상 파일> <헬퍼 인자>... — 쓰기 도중 실패에서 종료 코드, 실패 행, 변경 행 없음, 바이트 유지를 본다.
own_run_partial() {
  local h="$1" label="$2" want="$3" f="$4" o rc
  shift 4
  cp "$f" "$OWN/before"
  o="$(PATH="$OWN/bin:$PATH" "$h" "$@")"; rc=$?
  [ "$rc" -eq 1 ] || echo "$label 종료 코드"
  own_has "$o" "$want" || echo "$label 실패 행 없음"
  printf '%s\n' "$o" | grep -qE '^(교체|추가): AI-CONTEXT\.md' && echo "$label 변경 행 출력"
  cmp -s "$OWN/before" "$f" || echo "$label 원본 훼손"
}

# 대상을 먼저 비운 뒤 일부만 쓰고 실패하는 `cat` 을 PATH 앞에 둔다. 복구 쓰기는 OWN_BAK_FAIL 이 있을 때만 실패한다.
own_partial() {
  local h="$1" A="$OWN/.ai" r bak o
  own_fresh
  mkdir -p "$OWN/bin" "$OWN/bin-cp"
  printf '%s\n' '#!/bin/bash' 'case "${1:-}" in' \
    '  */out|*/shared/.ai/50_adr/*|*/shared/.ai/70_ledger/*) /bin/cat "$1" | head -c 16; exit 1 ;;' \
    '  */bak.*) [ -z "${OWN_BAK_FAIL:-}" ] || exit 1; exec /bin/cat "$@" ;;' \
    '  *) exec /bin/cat "$@" ;;' 'esac' > "$OWN/bin/cat"
  printf '%s\n' '#!/bin/bash' 'exit 1' > "$OWN/bin-cp/cp"
  chmod +x "$OWN/bin/cat" "$OWN/bin-cp/cp"

  # --context: 일반 파일의 내용과 권한을 유지한다.
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 에이전트 운영 지침' '' '옛 문구' '' '## 사용자 메모' '' '사용자 내용'
  chmod 640 "$A/AI-CONTEXT.md"
  own_run_partial "$h" '안내도' '실패: AI-CONTEXT.md — 쓰기 실패' "$A/AI-CONTEXT.md" --context "$TPL_DIR" "$A"
  [ "$(ls -l "$A/AI-CONTEXT.md" | cut -c1-10)" = '-rw-r-----' ] || echo '안내도 권한 바뀜'

  # --profile: 같은 쓰기 경로를 쓴다.
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| domain | x |' '' '## 사용자 메모' '' '사용자 내용'
  own_run_partial "$h" 'profile' '실패: AI-CONTEXT.md profile — 쓰기 실패' "$A/AI-CONTEXT.md" --profile dev "$A"

  # 심볼릭 링크는 링크를 유지하고 가리키는 파일을 되돌린다.
  r="$OWN/real.md"
  own_ctx "$r" "$OWN_L" '## 에이전트 운영 지침' '' '옛 문구'
  rm -f "$A/AI-CONTEXT.md"; ln -s "$r" "$A/AI-CONTEXT.md"
  own_run_partial "$h" '링크' '실패: AI-CONTEXT.md — 쓰기 실패' "$r" --context "$TPL_DIR" "$A"
  [ -L "$A/AI-CONTEXT.md" ] || echo '링크 사라짐'

  # 복구까지 실패하면 백업을 남기고 그 경로를 실패 행에 적는다.
  rm -f "$A/AI-CONTEXT.md"
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 에이전트 운영 지침' '' '옛 문구'
  cp "$A/AI-CONTEXT.md" "$OWN/before"
  o="$(OWN_BAK_FAIL=1 PATH="$OWN/bin:$PATH" "$h" --context "$TPL_DIR" "$A")" && echo '복구 실패 종료 코드'
  bak="$(printf '%s\n' "$o" | sed -n 's/^실패: AI-CONTEXT\.md — 쓰기 실패, 복구 실패 (백업: \(.*\))$/\1/p')"
  case "$bak" in
    */bak.*)
      cmp -s "$OWN/before" "$bak" || echo '복구 실패 백업 불일치'
      rm -rf "${bak%/bak.*}"
      ;;
    *) echo '복구 실패 행 없음' ;;
  esac

  # 백업을 만들지 못하면 대상을 건드리지 않는다.
  own_ctx "$A/AI-CONTEXT.md" "$OWN_L" '## 에이전트 운영 지침' '' '옛 문구'
  cp "$A/AI-CONTEXT.md" "$OWN/before"
  o="$(PATH="$OWN/bin-cp:$PATH" "$h" --context "$TPL_DIR" "$A")" && echo '백업 실패 종료 코드'
  own_has "$o" '실패: AI-CONTEXT.md — 백업 실패' || echo '백업 실패 행 없음'
  cmp -s "$OWN/before" "$A/AI-CONTEXT.md" || echo '백업 실패 원본 훼손'

  # --dirs: 있던 파일은 되돌리고, 쓰다 실패한 새 파일은 남기지 않으며, 다른 대상은 계속 처리한다.
  rm -f "$A/AI-CONTEXT.md"
  mkdir -p "$A/70_ledger"
  echo '구버전' > "$A/70_ledger/ledger-entry-template.md"
  cp "$A/70_ledger/ledger-entry-template.md" "$OWN/before"
  o="$(PATH="$OWN/bin:$PATH" "$h" --dirs "$TPL_DIR" "$A")" && echo '디렉토리 종료 코드'
  own_has "$o" '실패: 70_ledger/ledger-entry-template.md — 쓰기 실패' || echo '원장 템플릿 실패 행 없음'
  cmp -s "$OWN/before" "$A/70_ledger/ledger-entry-template.md" || echo '원장 템플릿 원본 훼손'
  own_has "$o" '실패: 50_adr/index.md — 쓰기 실패' || echo '새 파일 실패 행 없음'
  [ ! -e "$A/50_adr/index.md" ] || echo '새 파일 잔존'
  cmp -s "$A/30_contract/index.md" "$OWN_SHARED/30_contract/index.md" || echo '쓰기 실패 뒤 다른 대상 미처리'
}

# 임시 결과를 만들다 실패하면 설치본에 쓰지 않는다. 대역은 환경변수로 받은 경로에서만 실패한다.
own_build() {
  local h="$1" A="$OWN/.ai" I="$OWN/.ai/AI-CONTEXT.md" o want='실패: AI-CONTEXT.md — 임시 결과를 만들 수 없음' real_awk
  real_awk="$(command -v awk)"
  own_fresh
  mkdir -p "$OWN/bin"
  printf '%s\n' '#!/bin/bash' 'case "${1:-}" in' \
    '  ${OWN_CAT_FAIL:-/none})' \
    '    if [ -n "${OWN_ONCE:-}" ]; then [ ! -e "$OWN_ONCE" ] || exec /bin/cat "$@"; : > "$OWN_ONCE"; fi' \
    '    /bin/cat "$1" | head -c 16; exit 1 ;;' \
    '  *) exec /bin/cat "$@" ;;' 'esac' > "$OWN/bin/cat"
  printf '%s\n' '#!/bin/bash' 'case "${2:-}" in' '  ${OWN_AWK_FAIL:-/none}) exit 1 ;;' "  *) exec '$real_awk' \"\$@\" ;;" 'esac' > "$OWN/bin/awk"
  printf '%s\n' '#!/bin/bash' 'case "${1:-}" in' '  ${OWN_MV_FAIL:-/none}) exit 1 ;;' '  *) exec /bin/mv "$@" ;;' 'esac' > "$OWN/bin/mv"
  chmod +x "$OWN/bin/cat" "$OWN/bin/awk" "$OWN/bin/mv"

  own_ctx "$I" "$OWN_L" '## 에이전트 운영 지침' '' '옛 문구' '' '### 사용자 지침' '' '사용자 지침 본문' '' '### 사용자 지침 2' '' '둘째 본문' '' '## 사용자 메모' '' '사용자 내용'
  OWN_CAT_FAIL='*/inst/*' own_run_partial "$h" '조립 구간 잇기' "$want" "$I" --context "$TPL_DIR" "$A"
  OWN_CAT_FAIL='*/new' own_run_partial "$h" '조립 교체 구간' "$want" "$I" --context "$TPL_DIR" "$A"
  OWN_AWK_FAIL='*/out' own_run_partial "$h" '조립 끝 정리' "$want" "$I" --context "$TPL_DIR" "$A"
  OWN_MV_FAIL='*/out.tmp' own_run_partial "$h" '조립 이동' "$want" "$I" --context "$TPL_DIR" "$A"
  OWN_AWK_FAIL='*/i/1' own_run_partial "$h" '조립 소제목' '실패: AI-CONTEXT.md ## 에이전트 운영 지침 — 소제목을 나눌 수 없음' "$I" --context "$TPL_DIR" "$A"

  own_ctx "$I" "$OWN_L" '## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| domain | x |' '' '## 사용자 메모' '' '사용자 내용'
  OWN_CAT_FAIL='*/profile/[0-9]*' own_run_partial "$h" '조립 profile' '실패: AI-CONTEXT.md profile — 임시 결과를 만들 수 없음' "$I" --profile dev "$A"

  # --dirs: 한 대상의 조립 실패가 다음 대상으로 이어지지 않는다.
  rm -f "$I"
  mkdir -p "$A/50_adr" "$A/70_ledger"
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '옛 문구' '' '## 메모' '' '사용자 메모' > "$A/50_adr/index.md"
  printf '%s\n' '# 70_ledger 인덱스' '' '옛 머리말' '' '## 항목 목록' '' '사용자 행' '' '## 수명 주기' '' '옛 문구' > "$A/70_ledger/index.md"
  cp "$A/50_adr/index.md" "$OWN/before"
  o="$(OWN_ONCE="$OWN/once" OWN_CAT_FAIL='*/inst/*' PATH="$OWN/bin:$PATH" "$h" --dirs "$TPL_DIR" "$A")" && echo '조립 디렉토리 종료 코드'
  own_has "$o" '실패: 50_adr/index.md — 임시 결과를 만들 수 없음' || echo '조립 디렉토리 실패 행 없음'
  cmp -s "$OWN/before" "$A/50_adr/index.md" || echo '조립 디렉토리 원본 훼손'
  own_has "$o" '교체: 70_ledger/index.md ## 수명 주기' || echo '조립 실패 뒤 다른 대상 미처리'
}

own_case() {
  local label="$1" out
  out="$("$2" "$SYNC" 2>&1)"
  if [ -z "$out" ]; then
    ok "소유 구간 $label 통과"
  else
    ng "소유 구간 $label — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

# own_kill <라벨> <검사 함수> <기대 위반> <변형 함수> <변형 인자>...
own_kill() {
  local label="$1" fn="$2" want="$3" mut="$TMP/sync-mut.sh" out
  shift 3
  cp "$SYNC" "$mut"
  local op="$1"; shift
  "$op" "$mut" "$@" || { ng "소유 구간 $label — 변형 실패"; return; }
  chmod +x "$mut"
  bash -n "$mut" 2>/dev/null || { ng "소유 구간 $label — 변형 사본 문법 오류"; return; }
  out="$("$fn" "$mut" 2>&1)"
  if printf '%s\n' "$out" | grep -qxF -e "$want"; then
    ok "소유 구간 $label 격추"
  else
    ng "소유 구간 $label — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

own_case '정상' own_normal
own_case '섹션 없음' own_missing
own_case '사용자 섹션 보존' own_preserve
own_case '실패 경로' own_fail
own_case 'SSoT 선언별 템플릿 선택' own_ssot
own_case '소제목 유지' own_subsec
own_case '들여쓴 제목' own_indent
own_case '쓰기 도중 실패' own_partial
own_case '임시 결과 조립 실패' own_build

own_kill '쓰기 도중 복구 제거' own_partial '안내도 원본 훼손' sub_str '! { cat "$bak" > "$3"; } 2>/dev/null' 'false'
own_kill '새 파일 잔여물 삭제 제거' own_partial '새 파일 잔존' sub_str 'rm -f "$3"' ':'
own_kill '복구 실패 시 백업 보존 제거' own_partial '복구 실패 백업 불일치' drop_line 'trap - EXIT'
own_kill '백업 실패 중단 제거' own_partial '백업 실패 종료 코드' drop_line "'백업 실패'"
own_kill '조립 실패 검사 제거' own_build '조립 구간 잇기 원본 훼손' drop_line '임시 결과를 만들 수 없음'
own_kill '조립 실패 표시 제거' own_build '조립 구간 잇기 원본 훼손' sub_str '2>/dev/null || build_failed=1' '2>/dev/null'
own_kill '조립 이동 실패 표시 제거' own_build '조립 이동 종료 코드' sub_str 'mv "$1.tmp" "$1" 2>/dev/null || build_failed=1' 'mv "$1.tmp" "$1" 2>/dev/null'
own_kill '대상별 조립 표시 초기화 제거' own_build '조립 실패 뒤 다른 대상 미처리' sub_str '  build_failed=0' '  build_failed=${build_failed:-0}'
own_kill '소제목 조립 실패 검사 제거' own_build '조립 소제목 원본 훼손' sub_str 'trim_tail "$d/i/$k" || return 1' 'trim_tail "$d/i/$k"'
own_kill '같은 제목 검사 제거' own_fail '같은 제목 종료 코드' drop_line '같은 제목이'
own_kill '소제목 유지 제거' own_subsec '사용자 소제목 사라짐' sub_str 'trim_tail "$d/i/$k"' ':'
own_kill '템플릿 소제목 중복 방지 제거' own_subsec '템플릿 소제목 중복' drop_line 'grep -qxF -e "$t" "$d/t/titles"'
own_kill '템플릿 선택 dev 고정' own_ssot '원본 문서 선언 템플릿 불일치' sub_str 'then p=doc' 'then p=dev'
own_kill '비표준 선언 실패 제거' own_fail '비표준 선언 종료 코드' sub_str "fail_line AI-CONTEXT.md '본문 2번째 줄이 표준 SSoT 선언이 아님'" ':'
own_kill '들여쓴 제목 경계 제거' own_indent '들여쓴 사용자 섹션 사라짐' sub_str 'line = $0; sub(/^ ? ? ?/, "", line)' 'line = $0'
own_kill '제목 앞 공백 3칸 제한 제거' own_indent '4칸 제목을 경계로 셈' sub_str 'line = $0; sub(/^ ? ? ?/, "", line)' 'line = $0; sub(/^ +/, "", line)'
own_kill '들여쓴 제목 정규화 제거' own_indent '들여쓴 표준 제목 남음' sub_str 't = line; sub(' 't = $0; sub('
own_kill '펜스 안 제목 판정 제거' own_normal '--dirs 종료 코드' cut_str '!fence_ch && !in_comment && '
own_kill '인라인 코드 주석 표식 제외 제거' own_normal '--dirs 종료 코드' drop_line 'if (!in_comment) gsub('
own_kill '닫히지 않은 펜스 검사 제거' own_fail '닫히지 않은 펜스 종료 코드' drop_line '닫히지 않은 코드 펜스"; exit 1'
own_kill '닫히지 않은 주석 검사 제거' own_fail '닫히지 않은 주석 종료 코드' drop_line '닫히지 않은 HTML 주석"; exit 1'
own_kill '파일 단위 실패 제거' own_fail '부분 실패 파일 변경' drop_line '[ "$bad" -eq 0 ] || return'
own_kill '제목 없음 실패 제거' own_fail '제목 없음 종료 코드' drop_line '`##` 제목이 없어 경계를 정할 수 없음'

# --- 소유 구간 지원하지 않는 형식 (#160) ----------------------------------------------
#
# 구간 경계를 해석하지 못하는 형식이 대상 파일에 있으면 sync-owned.sh 는 그 파일을 바꾸지 않고
# `실패: <경로>[ <구간>] — 지원하지 않는 형식: <형식 이름> (<줄 번호>행)` 한 행을 내고 종료 코드 1로 끝난다.
# 형식이 없는 파일은 지금과 같게 처리한다.

UF_REL='30_contract/index.md 40_domain/index.md 40_domain/glossary.md 50_adr/index.md 60_codebase/index.md 70_ledger/index.md 70_ledger/ledger-entry-template.md'

# uf_base — 모든 대상이 템플릿과 같아 헬퍼가 아무것도 바꾸지 않는 .ai 를 만든다.
uf_base() {
  local rel
  own_fresh
  for rel in $UF_REL; do
    mkdir -p "$OWN/.ai/$(dirname "$rel")"
    cp "$OWN_SHARED/$rel" "$OWN/.ai/$rel"
  done
  cp "$TPL_DIR/dev/.ai/AI-CONTEXT.md" "$OWN/.ai/AI-CONTEXT.md"
}

uf_name() {
  case "$1" in
    (mb) echo '여러 백틱 코드 스팬 속 주석 표식' ;;
    (tab) echo '탭 구분 제목' ;;
    (setext) echo 'Setext 제목' ;;
    (h1|hash|hashtab) echo '## 제목 뒤 # 제목' ;;
    (mbclose) echo '여러 백틱 코드 스팬 속 주석 표식' ;;
    (seteq) echo 'Setext 제목' ;;
  esac
}

# uf_form <키> — 형식이 든 행을 출력한다. 마지막 행이 형식 행이다.
uf_form() {
  case "$1" in
    (mb) printf '%s\n' '사용 예: ``<!--`` 표기' ;;
    (tab) printf '##\t%s\n' '사용자 섹션' ;;
    (setext) printf '%s\n' '사용자 섹션' '---' ;;
    (h1) printf '%s\n' '# 사용자 섹션' ;;
    (hash) printf '%s\n' '#' ;;
    (mbclose) printf '%s\n' '사용 예: ``-->`` 표기' ;;
    (seteq) printf '%s\n' '사용자 섹션' '===' ;;
    (hashtab) printf '%s\n' '#'; printf '##\t%s\n' '사용자 섹션' ;;
  esac
}

# uf_put <파일> <키> <자리> — 파일 끝에 형식을 붙이고 형식 행의 줄 번호를 출력한다.
# 자리: plain 본문, comment HTML 주석 안, fence HTML 주석 안 코드 펜스 속
uf_put() {
  local f="$1" n
  n=$(( $(wc -l < "$f") ))
  case "$3" in
    (comment) printf '%s\n' '' '<!--' >> "$f"; n=$((n + 2)) ;;
    (fence) printf '%s\n' '' '<!--' '```' >> "$f"; n=$((n + 3)) ;;
    (*) echo >> "$f"; n=$((n + 1)) ;;
  esac
  uf_form "$2" >> "$f"
  n=$((n + $(uf_form "$2" | grep -c '')))
  case "$3" in
    (comment) echo '-->' >> "$f" ;;
    (fence) printf '%s\n' '```' '-->' >> "$f" ;;
  esac
  echo "$n"
}

# uf_run <라벨> <기대 출력> <파일> <헬퍼> <헬퍼 인자>... — 종료 코드 1, 출력이 기대 행 하나와 같음, 파일 바이트 유지를 본다.
uf_run() {
  local label="$1" want="$2" f="$3" h="$4" o rc
  shift 4
  cp "$f" "$OWN/before"
  o="$("$h" "$@")"; rc=$?
  [ "$rc" -eq 1 ] || echo "$label 종료 코드"
  [ "$o" = "$want" ] || echo "$label 출력"
  cmp -s "$OWN/before" "$f" || echo "$label 파일 변경"
}

# uf_same <라벨> <파일> <헬퍼> <헬퍼 인자>... — 무출력, 종료 코드 0, 파일 바이트 유지를 본다.
uf_same() {
  local label="$1" f="$2" h="$3" o rc
  shift 3
  cp "$f" "$OWN/before"
  o="$("$h" "$@")"; rc=$?
  [ "$rc" -eq 0 ] || echo "$label 종료 코드"
  [ -z "$o" ] || echo "$label 출력"
  cmp -s "$OWN/before" "$f" || echo "$label 파일 변경"
}

# uf_insert <파일> <기준 행> <행>... — 기준 행과 같은 첫 행 바로 앞에 행들을 끼워 넣는다.
uf_insert() {
  local f="$1" at="$2"
  shift 2
  printf '%s\n' "$@" > "$OWN/ins"
  awk -v at="$at" -v ins="$OWN/ins" '$0 == at && !done { while ((getline l < ins) > 0) print l; done = 1 } { print }' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
}

# uf_kept <라벨> <파일> <실행 전 사본> <사용자 행>... — 사용자 행이 남고 `## ` 제목 목록이 실행 전과 같은지 본다.
uf_kept() {
  local label="$1" f="$2" before="$3" l
  shift 3
  for l in "$@"; do grep -qxF -e "$l" "$f" || echo "$label 사용자 행 사라짐 [$l]"; done
  [ "$(grep '^## ' "$before" | sort)" = "$(grep '^## ' "$f" | sort)" ] || echo "$label 제목 목록 변화"
}

# 네 형식 × 대상 넷 × 자리(본문, 주석 안, 주석 안 코드 펜스 속, 바꿀 내용이 있는 파일의 본문).
own_unsupported() {
  local h="$1" A="$OWN/.ai" t k p f rel n mode arg
  for t in 50_adr 70_ledger context profile; do
    for k in mb tab setext h1; do
      for p in plain comment fence old; do
        uf_base
        case "$t" in
          (50_adr|70_ledger) f="$A/$t/index.md"; rel="$t/index.md"; mode=--dirs; arg="$TPL_DIR" ;;
          (context) f="$A/AI-CONTEXT.md"; rel='AI-CONTEXT.md'; mode=--context; arg="$TPL_DIR" ;;
          (profile) f="$A/AI-CONTEXT.md"; rel='AI-CONTEXT.md profile'; mode=--profile; arg=dev ;;
        esac
        if [ "$p" = old ]; then
          case "$t" in
            (50_adr) printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '옛 문구' > "$f" ;;
            (70_ledger) printf '%s\n' '# 70_ledger 인덱스' '' '옛 머리말' '' '## 수명 주기' '' '옛 문구' > "$f" ;;
            (context) own_ctx "$f" "$OWN_L" '## Git 정책' '' '옛 문구' ;;
            (profile) own_ctx "$f" "$OWN_L" '## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| profile | doc |' ;;
          esac
          n="$(uf_put "$f" "$k" plain)"
        else
          n="$(uf_put "$f" "$k" "$p")"
        fi
        uf_run "$t $k $p" "실패: $rel — 지원하지 않는 형식: $(uf_name "$k") (${n}행)" "$f" "$h" "$mode" "$arg" "$A"
      done
    done
  done
}

own_unsupported_order() {
  local h="$1" A="$OWN/.ai" T2="$OWN/tpl" f="$OWN/.ai/50_adr/index.md" I="$OWN/.ai/AI-CONTEXT.md" n o rc
  local MB='여러 백틱 코드 스팬 속 주석 표식' H1='## 제목 뒤 # 제목'

  # 형식이 둘이면 줄 번호가 작은 것 하나만 보고한다.
  uf_base
  n=$(( $(wc -l < "$f") ))
  printf '%s\n' '' '# 사용자 섹션' '' '사용 예: ``<!--`` 표기' >> "$f"
  uf_run '두 형식' "실패: 50_adr/index.md — 지원하지 않는 형식: $H1 ($((n + 2))행)" "$f" "$h" --dirs "$TPL_DIR" "$A"

  # 같은 행에 둘이면 목록 앞의 형식을 보고한다.
  uf_base
  printf '\n##\t%s\n' '``<!--`` 사용자 섹션' >> "$f"
  uf_run '같은 행 탭 구분 제목' "실패: 50_adr/index.md — 지원하지 않는 형식: $MB ($((n + 2))행)" "$f" "$h" --dirs "$TPL_DIR" "$A"
  uf_base
  printf '%s\n' '' '# ``<!--`` 사용자 섹션' >> "$f"
  uf_run '같은 행 # 제목' "실패: 50_adr/index.md — 지원하지 않는 형식: $MB ($((n + 2))행)" "$f" "$h" --dirs "$TPL_DIR" "$A"

  # 다른 실패 사유보다 먼저 보고한다.
  own_ctx "$I" '> SSoT: 사내 위키.' '## Git 정책' '' '옛' '' '# 사용자 섹션'
  uf_run '비표준 선언 겹침' "실패: AI-CONTEXT.md — 지원하지 않는 형식: $H1 (10행)" "$I" "$h" --context "$TPL_DIR" "$A"
  own_ctx "$I" "$OWN_L" '## 사용자' '' '# 사용자 섹션'
  uf_run 'profile 섹션 없음 겹침' "실패: AI-CONTEXT.md profile — 지원하지 않는 형식: $H1 (8행)" "$I" "$h" --profile dev "$A"
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '# 사용자 섹션' '' '```' '옛' > "$f"
  uf_run '닫히지 않은 펜스 겹침' "실패: 50_adr/index.md — 지원하지 않는 형식: $H1 (5행)" "$f" "$h" --dirs "$TPL_DIR" "$A"
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '# 사용자 섹션' '' '<!-- 옛' > "$f"
  uf_run '닫히지 않은 주석 겹침' "실패: 50_adr/index.md — 지원하지 않는 형식: $H1 (5행)" "$f" "$h" --dirs "$TPL_DIR" "$A"
  printf '%s\n' '# 50_adr 인덱스' '' '## 수명 주기' '' '옛1' '' '## 수명 주기' '' '옛2' '' '# 사용자 섹션' > "$f"
  uf_run '같은 제목 겹침' "실패: 50_adr/index.md — 지원하지 않는 형식: $H1 (11행)" "$f" "$h" --dirs "$TPL_DIR" "$A"

  uf_base
  mkdir -p "$T2"; cp -R "$TPL_DIR/shared" "$T2/shared"
  rm -f "$T2/shared/.ai/50_adr/index.md"
  printf '%s\n' '' '# 사용자 섹션' >> "$f"
  uf_run '템플릿 없음 겹침' "실패: 50_adr/index.md — 지원하지 않는 형식: $H1 ($((n + 2))행)" "$f" "$h" --dirs "$T2" "$A"

  # --dirs 의 한 대상이 실패해도 다른 대상은 계속 처리한다.
  uf_base
  printf '%s\n' '' '# 사용자 섹션' >> "$f"
  printf '%s\n' '# 70_ledger 인덱스' '' '옛 머리말' '' '## 수명 주기' '' '옛 문구' > "$A/70_ledger/index.md"
  o="$("$h" --dirs "$TPL_DIR" "$A")"; rc=$?
  [ "$rc" -eq 1 ] || echo '다른 대상 종료 코드'
  own_has "$o" "실패: 50_adr/index.md — 지원하지 않는 형식: $H1 ($((n + 2))행)" || echo '다른 대상 실패 행 없음'
  own_has "$o" '교체: 70_ledger/index.md ## 수명 주기' || echo '실패 뒤 다른 대상 미처리'
}

# 원장 K-0026·K-0027 의 재현 입력. 사용자 행이 남고 `## ` 제목 목록이 실행 전과 같아야 한다.
own_ledger_repro() {
  local h="$1" A="$OWN/.ai" I="$OWN/.ai/AI-CONTEXT.md" MBL='사용 예: ``<!--`` 표기' t

  # K-0026: 여러 백틱 코드 스팬 안의 `<!--`
  uf_base
  printf '%s\n' "$MBL" '' '## 사용자 섹션' '' '사용자 본문' '' '-->' >> "$I"
  cp "$I" "$OWN/repro"; "$h" --context "$TPL_DIR" "$A" >/dev/null
  uf_kept 'K-0026 이슈 작업 워크플로우 끝' "$I" "$OWN/repro" '## 사용자 섹션' '사용자 본문'

  uf_base
  uf_insert "$I" '## 이슈 작업 워크플로우' "$MBL" '' '## 사용자 섹션' '' '사용자 본문' ''
  cp "$I" "$OWN/repro"; "$h" --context "$TPL_DIR" "$A" >/dev/null
  uf_kept 'K-0026 Git 정책 끝' "$I" "$OWN/repro" '## 사용자 섹션' '사용자 본문'

  uf_base
  uf_insert "$I" '## .ai 디렉토리 구조' '## 사용자 섹션' '' '사용자 본문' "$MBL" ''
  cp "$I" "$OWN/repro"; "$h" --context "$TPL_DIR" "$A" >/dev/null
  uf_kept 'K-0026 사용자 섹션 끝' "$I" "$OWN/repro" '## 사용자 섹션' '사용자 본문'

  uf_base
  uf_insert "$I" '| 항목 | 값 |' "$MBL" ''
  printf '%s\n' '' '## 사용자 섹션' '' '사용자 본문' >> "$I"
  cp "$I" "$OWN/repro"; "$h" --profile doc "$A" >/dev/null
  uf_kept 'K-0026 profile 표 앞' "$I" "$OWN/repro" '## 사용자 섹션' '사용자 본문'

  # K-0027: 파일 끝 표준 구간 `## 이슈 작업 워크플로우` 뒤의 탭 구분·Setext·`#` 제목
  for t in "$(printf '##\t사용자 섹션')" "$(printf '###\t사용자 소제목')" '# 사용자 섹션'; do
    uf_base
    printf '%s\n' '' "$t" '' '사용자 본문' >> "$I"
    cp "$I" "$OWN/repro"; "$h" --context "$TPL_DIR" "$A" >/dev/null
    uf_kept "K-0027 [$t]" "$I" "$OWN/repro" "$t" '사용자 본문'
  done
  uf_base
  printf '%s\n' '' '사용자 섹션' '---' '' '사용자 본문' >> "$I"
  cp "$I" "$OWN/repro"; "$h" --context "$TPL_DIR" "$A" >/dev/null
  uf_kept 'K-0027 Setext' "$I" "$OWN/repro" '사용자 섹션' '---' '사용자 본문'

  # 비교: `## 사용자 섹션` 은 지금처럼 보존하고 출력이 없다.
  uf_base
  printf '%s\n' '' '## 사용자 섹션' '' '사용자 본문' >> "$I"
  cp "$I" "$OWN/repro"
  uf_same 'K-0027 비교' "$I" "$h" --context "$TPL_DIR" "$A"
  uf_kept 'K-0027 비교' "$I" "$OWN/repro" '## 사용자 섹션' '사용자 본문'
}

# 형식과 닮았지만 형식이 아닌 입력은 지금과 같은 출력·결과 파일이다.
own_unsupported_boundary() {
  local h="$1" A="$OWN/.ai" I="$OWN/.ai/AI-CONTEXT.md" f="$OWN/.ai/50_adr/index.md" B="$TMP/uf-boundary" k
  rm -rf "$B"; mkdir -p "$B"
  printf '%s\n' '`<!--` 표기' > "$B/백틱 하나 스팬"
  printf '%s\n' '``a`` 표기' > "$B/백틱 둘 스팬 표식 없음"
  printf '%s\n' '### 사용자 소제목' '' '본문' '' '## 사용자 섹션 2' '' '본문' > "$B/공백 제목"
  printf '%s\n' '본문' '' '---' '' '본문' '' '===' > "$B/빈 줄 뒤 구분선"
  printf '%s\n' '본문' '   ' '---' '' '본문' "$(printf '\t')" '===' > "$B/공백만 있는 행 뒤 구분선"
  printf '%s\n' '```' '사용 예: ``<!--`` 표기' "$(printf '##\t탭 제목')" '사용자 섹션' '---' '# 사용자 섹션' '```' > "$B/코드 펜스 안 네 형식"
  printf '%s\n' '```' 'x' '```' '---' > "$B/닫는 펜스 다음 구분선"
  printf '%s\n' '~~~ ``<!--``' 'x' '~~~' > "$B/물결 펜스 정보 문자열"
  printf '%s\n' '``a`` <!-- ``b``' '-->' > "$B/두 스팬 사이 주석"
  printf '%s\n' '``<!--```' '-->' > "$B/길이가 다른 백틱 열"
  printf '%s\n' '` `` ` <!-- ` `` `' '-->' > "$B/백틱 하나 스팬 속 백틱 둘"
  for k in "$B"/*; do
    uf_base
    { printf '%s\n' '' '## 사용자 섹션' ''; cat "$k"; } >> "$I"
    uf_same "$(basename "$k") --context" "$I" "$h" --context "$TPL_DIR" "$A"
    uf_same "$(basename "$k") --profile" "$I" "$h" --profile dev "$A"
  done

  uf_base
  { printf '%s\n' '---' ''; cat "$OWN_SHARED/50_adr/index.md"; } > "$f"
  uf_same '파일 첫 행 구분선' "$f" "$h" --dirs "$TPL_DIR" "$A"
  uf_base
  uf_insert "$f" '## 파일 목록' '# 다른 제목' ''
  uf_same '첫 제목 앞 # 제목' "$f" "$h" --dirs "$TPL_DIR" "$A"
}

# 이 저장소 .ai 사본과 dev·doc 템플릿 사본에는 실패 행이 없다.
own_unsupported_real() {
  local h="$1" A="$OWN/.ai" R="$HERE/../../.ai" o p rel
  for p in dev doc; do
    uf_base
    cp "$TPL_DIR/$p/.ai/AI-CONTEXT.md" "$A/AI-CONTEXT.md"
    o="$("$h" --dirs "$TPL_DIR" "$A"; "$h" --context "$TPL_DIR" "$A"; "$h" --profile "$p" "$A")"
    printf '%s\n' "$o" | awk -v p="$p 템플릿" '/^실패:/ { print p " " $0 }'
  done
  [ -f "$R/AI-CONTEXT.md" ] || return 0
  own_fresh
  for rel in AI-CONTEXT.md 50_adr/index.md 70_ledger/index.md 70_ledger/ledger-entry-template.md; do
    [ -f "$R/$rel" ] || continue
    mkdir -p "$A/$(dirname "$rel")"
    cp "$R/$rel" "$A/$rel"
  done
  o="$("$h" --dirs "$TPL_DIR" "$A"; "$h" --context "$TPL_DIR" "$A"; "$h" --profile dev "$A")"
  printf '%s\n' "$o" | awk '/^실패:/ { print "이 저장소 " $0 }'
}

own_case '지원하지 않는 형식' own_unsupported
own_case '지원하지 않는 형식 보고 순서' own_unsupported_order
own_case '원장 재현 입력' own_ledger_repro
own_case '지원하지 않는 형식 경계 밖' own_unsupported_boundary
own_case '실제 파일' own_unsupported_real

own_kill '지원하지 않는 형식 감지 제거(sync_sections)' own_unsupported '50_adr tab plain 종료 코드' drop_line 'fail_line "$rel" "지원하지 않는 형식:'
own_kill '지원하지 않는 형식 감지 제거(run_profile)' own_unsupported 'profile tab plain 종료 코드' drop_line 'fail_line "$rel profile" "지원하지 않는 형식:'
own_kill '지원하지 않는 형식 선행 감지' own_unsupported_order '비표준 선언 겹침 출력' drop_line 'fail_line AI-CONTEXT.md "지원하지 않는 형식:'

# uf_modes <헬퍼> <lf|crlf> <키>... — 키마다 세 모드(--dirs 의 50_adr/index.md, --context·--profile 의 AI-CONTEXT.md)로
# 형식을 붙인 파일을 실행한다. crlf 면 모든 행 끝을 CRLF로 바꾼 사본을 실행하고, 줄 번호는 LF 사본에서 센 값을 쓴다.
uf_modes() {
  local h="$1" eol="$2" A="$OWN/.ai" t k f rel n mode arg
  shift 2
  for t in 50_adr context profile; do
    for k in "$@"; do
      uf_base
      case "$t" in
        (50_adr) f="$A/50_adr/index.md"; rel='50_adr/index.md'; mode=--dirs; arg="$TPL_DIR" ;;
        (context) f="$A/AI-CONTEXT.md"; rel='AI-CONTEXT.md'; mode=--context; arg="$TPL_DIR" ;;
        (profile) f="$A/AI-CONTEXT.md"; rel='AI-CONTEXT.md profile'; mode=--profile; arg=dev ;;
      esac
      n="$(uf_put "$f" "$k" plain)"
      # hashtab 은 `#` 행 뒤에 탭 구분 제목이 오므로 보고할 줄은 마지막 행 바로 앞이다.
      if [ "$k" = hashtab ]; then n=$((n - 1)); fi
      if [ "$eol" = crlf ]; then awk '{ printf "%s\r\n", $0 }' "$f" > "$f.tmp" && mv "$f.tmp" "$f"; fi
      uf_run "$t $k" "실패: $rel — 지원하지 않는 형식: $(uf_name "$k") (${n}행)" "$f" "$h" "$mode" "$arg" "$A"
    done
  done
}

# 형식 입력 일곱과 `#` 행 뒤 탭 구분 제목을 CRLF 사본으로 실행한다 (최종 감사 1차 F-1).
own_unsupported_crlf() { uf_modes "$1" crlf mb tab setext h1 hash mbclose seteq hashtab; }
# 1회차 입력에 없던 양성 변형: `#` 하나뿐인 행, 백틱 둘 스팬 안의 `-->`만, `===` 밑줄 (최종 감사 1차 F-2).
own_unsupported_variant() { uf_modes "$1" lf hash mbclose seteq; }

own_case '지원하지 않는 형식 CRLF' own_unsupported_crlf
own_case '지원하지 않는 형식 변형' own_unsupported_variant

# awk -v 가 역슬래시를 풀므로 `\\r` 로 넘겨 헬퍼 본문의 `\r` 과 대조한다.
own_kill '지원하지 않는 형식 줄 끝 CR 제거' own_unsupported_crlf '50_adr hash 종료 코드' drop_line 'sub(/\\r$/, "", line)'
own_kill '지원하지 않는 형식 닫는 주석 표식 감지 제거' own_unsupported_variant '50_adr mbclose 종료 코드' cut_str ' || index(body, "-->")'
own_kill '지원하지 않는 형식 등호 밑줄 감지 제거' own_unsupported_variant '50_adr seteq 종료 코드' sub_str '(-+|=+)' '(-+)'

# --- 소유 구간 절차 -----------------------------------------------------------------
#
# 헬퍼는 SKILL.md 절차가 호출해야 update 실행에서 동작한다 (#134). 호출과 처리 조항이 정해진 단계 안에 있는지 본다.
# 질의와 완료 보고는 AI가 수행하는 절차라 동작 대신 문구 앵커로 판정한다.

# proc_sec <SKILL.md> <시작 정규식> <끝 정규식> — 시작 행 다음부터 끝 행 전까지.
proc_sec() { awk -v a="$2" -v b="$3" '$0 ~ a { f = 1; next } f && $0 ~ b { exit } f' "$1"; }

# proc_need <구간> <위반 행> <문자열> — 구간에 문자열이 없으면 위반 행을 출력한다.
# 구간이 파이프 버퍼보다 길 수 있어 `printf | grep -q` 대신 here-string으로 넘긴다 (pipefail이 SIGPIPE를 실패로 본다).
proc_need() { grep -qF -e "$3" <<< "$1" || echo "$2"; }

# proc_violations <SKILL.md> — 어긋난 항목을 1행씩 출력한다. 무출력이면 통과.
proc_violations() {
  local f="$1" s
  s="$(proc_sec "$f" '^### 1단계: 프로파일 확인' '^### 2단계')"
  proc_need "$s" '1단계 호출' "\"\$check\" --profile '.ai/AI-CONTEXT.md'"
  proc_need "$s" '1단계 추정 금지' '내용을 보고 추정하지 않습니다'
  proc_need "$s" '1단계 자동 변경 금지' '안내도 값을 자동으로 바꾸지 않습니다'
  proc_need "$s" '1단계 답 반영' '그 값이 update-4 `#### 표준 구간 최신화`에서 반영됩니다'
  proc_need "$s" '1단계 행 정리' '사용자가 고른 값으로 update-4가 행을 하나로 정리합니다'

  s="$(proc_sec "$f" '^#### 하위 디렉토리 구조 생성' '^#### 기존 파일 정리')"
  proc_need "$s" 'update-3 호출' "\"\$sync\" --dirs '<skill 디렉토리>/templates' '.ai'"
  proc_need "$s" 'update-3 실패 처리' '`실패:` 행을 update-5 보고에 싣습니다'
  grep -qF '설치본에 이미 있으면 사용자 작성분이므로 덮어쓰지 않습니다' "$f" && echo 'update-3 옛 조항'

  s="$(proc_sec "$f" '^#### 표준 구간 최신화' '^### update-5단계')"
  proc_need "$s" 'update-4 profile 호출' "\"\$sync\" --profile '<1단계에서 정한 프로파일>' '.ai'"
  proc_need "$s" 'update-4 context 호출' "\"\$sync\" --context '<skill 디렉토리>/templates' '.ai'"
  proc_need "$s" 'update-4 실패 처리' '`실패:` 행을 update-5 보고에 싣습니다'
  # 마지막 소절이어야 위 검사의 조치와 마이그레이션이 끝난 안내도를 교체한다.
  grep -q '^#### ' <<< "$s" && echo 'update-4 소절 위치'
  grep -qF '`## .ai 디렉토리 구조` 바로 다음에 표준 골격' "$f" || echo 'update-4 삽입 규칙'
  grep -qF '다른 사용자 작성분은 보존한다' "$f" && echo 'update-4 옛 보존 조항'

  s="$(proc_sec "$f" '^### update-5단계' '^---$')"
  proc_need "$s" 'update-5 보고' '`sync-owned.sh` 출력의 `교체:`·`추가:`·`실패:` 행'
}

# swap_lines <파일> <행 A> <행 B> — 두 행의 내용을 맞바꾼다. 소절 순서를 바꾼 사본을 만드는 데 쓴다.
swap_lines() {
  awk -v a="$2" -v b="$3" '
    $0 == a { print b; x = 1; next }
    $0 == b { print a; y = 1; next }
    { print }
    END { exit !(x && y) }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# proc_kill <라벨> <기대 위반> <변형 명령...> — SKILL.md 사본을 변형한 뒤 위반을 본다.
proc_kill() {
  local label="$1" want="$2" out
  shift 2
  cp "$SKILL" "$C_SKILL"
  "$@" || { ng "소유 구간 절차 $label — 변형 실패"; return; }
  out="$(proc_violations "$C_SKILL")"
  if printf '%s\n' "$out" | grep -qxF -e "$want"; then
    ok "소유 구간 절차 $label 격추"
  else
    ng "소유 구간 절차 $label — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

out="$(proc_violations "$SKILL")"
if [ -z "$out" ]; then
  ok '소유 구간 절차 앵커 통과'
else
  ng "소유 구간 절차 앵커 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
fi

proc_kill '1단계 호출 제거' '1단계 호출' drop_line "$C_SKILL" '"$check" --profile'
proc_kill '1단계 추정 금지 제거' '1단계 추정 금지' cut_str "$C_SKILL" '프로파일을 안내도나 프로젝트의 내용을 보고 추정하지 않습니다. '
proc_kill '1단계 자동 변경 금지 제거' '1단계 자동 변경 금지' cut_str "$C_SKILL" '인자와 `profile` 값이 달라도 안내도 값을 자동으로 바꾸지 않습니다. '
proc_kill '1단계 답 반영 제거' '1단계 답 반영' cut_str "$C_SKILL" '사용자가 바꾸기로 답하면 그 값이 update-4 `#### 표준 구간 최신화`에서 반영됩니다. '
proc_kill '1단계 행 정리 제거' '1단계 행 정리' cut_str "$C_SKILL" '`profile` 행이 둘 이상이면 사용자가 고른 값으로 update-4가 행을 하나로 정리합니다.'
proc_kill 'update-3 호출 제거' 'update-3 호출' drop_line "$C_SKILL" '"$sync" --dirs'
proc_kill 'update-3 호출 위치 변경' 'update-3 호출' swap_lines "$C_SKILL" '#### 스킬 소유 파일·구간 최신화' '#### 기존 파일 정리'
proc_kill 'update-3 실패 처리 제거' 'update-3 실패 처리' drop_line "$C_SKILL" '`실패:` 행을 update-5 보고에 싣습니다'
proc_kill 'update-3 옛 조항 복원' 'update-3 옛 조항' sub_str "$C_SKILL" '구간 밖의 내용(ADR 파일 목록' '설치본에 이미 있으면 사용자 작성분이므로 덮어쓰지 않습니다. 구간 밖의 내용(ADR 파일 목록'
proc_kill 'update-4 profile 호출 제거' 'update-4 profile 호출' drop_line "$C_SKILL" '"$sync" --profile'
proc_kill 'update-4 context 호출 제거' 'update-4 context 호출' drop_line "$C_SKILL" '"$sync" --context'
proc_kill 'update-4 실패 처리 제거' 'update-4 실패 처리' drop_line "$C_SKILL" '`실패:` 행을 update-5 보고에 싣습니다'
proc_kill 'update-4 소절 위치 변경' 'update-4 소절 위치' swap_lines "$C_SKILL" '#### 구버전 구조 마이그레이션' '#### 표준 구간 최신화'
proc_kill 'update-4 삽입 규칙 제거' 'update-4 삽입 규칙' cut_str "$C_SKILL" '`## .ai 디렉토리 구조` 바로 다음에 표준 골격'
proc_kill 'update-4 옛 보존 조항 복원' 'update-4 옛 보존 조항' sub_str "$C_SKILL" '위 4곳은 표준 섹션 안에 있어' 'dev 표준 문구와 다른 사용자 작성분은 보존한다. 위 4곳은 표준 섹션 안에 있어'
proc_kill 'update-5 보고 제거' 'update-5 보고' drop_line "$C_SKILL" '`sync-owned.sh` 출력의'

# --- 지원하지 않는 형식 문서 (#160) ---------------------------------------------------
#
# 헬퍼 머리 주석과 SKILL.md 가 같은 형식 목록과 그때의 동작(파일을 바꾸지 않음, 실패 보고)을 적는지 본다.
# 기존 문장에도 `바꾸지 않`·`실패` 가 있으므로 새로 쓴 형식 목록 구간만 본다.
#   헬퍼: `# 구간 규칙:` 블록 안의 `#   지원하지 않는 형식` 행과 그 아래 더 깊이 들여쓴(`#     `) 행.
#     블록은 `# 구간 규칙:` 다음 행부터 `#   `로 시작하지 않는 첫 행 앞까지다.
#   SKILL.md: update-3 `#### 스킬 소유 파일·구간 최신화` 안의 `지원하지 않는 형식` 문단 행과, 빈 줄 하나를 사이에 둘 수 있는 그 뒤 목록

UFD_NAMES='여러 백틱 코드 스팬 속 주석 표식
탭 구분 제목
Setext 제목
## 제목 뒤 # 제목'

ufd_helper_sec() {
  awk '/^# 구간 규칙:/ { r = 1; next }
    r && !/^#   / { exit }
    r && !f && /^#   지원하지 않는 형식/ { f = 1; print; next }
    f && /^#     / { print; next }
    f { exit }' "$1"
}

ufd_skill_sec() {
  awk '/^#### 스킬 소유 파일·구간 최신화/ { s = 1; next }
    s && /^#### / { exit }
    s && !f && /^지원하지 않는 형식/ { f = 1; print; next }
    f && !list && !blank && $0 == "" { blank = 1; next }
    f && /^- / { list = 1; print; next }
    f && list && /^  / { print; next }
    f { exit }' "$1"
}

# ufd_violations <sync-owned.sh> <SKILL.md> — 어긋난 항목을 1행씩 출력한다. 무출력이면 통과.
ufd_violations() {
  local h="$1" f="$2" hs ss u4 name
  hs="$(ufd_helper_sec "$h")"
  ss="$(ufd_skill_sec "$f")"
  u4="$(proc_sec "$f" '^#### 표준 구간 최신화' '^### update-5단계')"
  while IFS= read -r name; do
    proc_need "$hs" "헬퍼 머리 주석 형식 이름 없음 [$name]" "$name"
    grep -qF -e "form = \"$name\"" "$h" || echo "헬퍼 실패 행 형식 이름 없음 [$name]"
    proc_need "$ss" "SKILL.md 형식 이름 없음 [$name]" "$name"
    grep -qF -e "$name" <<< "$u4" && echo "update-4 형식 이름 [$name]"
  done <<< "$UFD_NAMES"
  proc_need "$hs" '헬퍼 머리 주석 바꾸지 않음 없음' '바꾸지 않'
  proc_need "$hs" '헬퍼 머리 주석 실패 없음' '실패'
  proc_need "$ss" 'SKILL.md 바꾸지 않음 없음' '바꾸지 않'
  proc_need "$ss" 'SKILL.md 실패 없음' '실패'
  proc_need "$u4" 'update-4 참조 없음' '지원하지 않는 형식'
}

# ufd_kill <라벨> <기대 위반> <helper|skill> <변형 명령> <변형 인자>... — 사본 하나를 변형한 뒤 위반을 본다.
ufd_kill() {
  local label="$1" want="$2" which="$3" h="$TMP/ufd-sync.sh" f="$TMP/ufd-SKILL.md" op out
  shift 3
  cp "$SYNC" "$h"; cp "$SKILL" "$f"
  op="$1"; shift
  if [ "$which" = helper ]; then "$op" "$h" "$@"; else "$op" "$f" "$@"; fi || { ng "지원하지 않는 형식 문서 격추 ($label) — 변형 실패"; return; }
  out="$(ufd_violations "$h" "$f")"
  if printf '%s\n' "$out" | grep -qxF -e "$want"; then
    ok "지원하지 않는 형식 문서 격추 ($label)"
  else
    ng "지원하지 않는 형식 문서 격추 ($label) — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

out="$(ufd_violations "$SYNC" "$SKILL")"
if [ -z "$out" ]; then
  ok '지원하지 않는 형식 문서 통과'
else
  ng "지원하지 않는 형식 문서 통과 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
fi

ufd_kill '헬퍼 머리 주석 형식 이름 제거' '헬퍼 머리 주석 형식 이름 없음 [탭 구분 제목]' helper sub_str '#     탭 구분 제목:' '#     탭 구분:'
ufd_kill '헬퍼 실패 행 형식 이름 제거' '헬퍼 실패 행 형식 이름 없음 [Setext 제목]' helper sub_str 'form = "Setext 제목"' 'form = "Setext"'
ufd_kill 'SKILL.md 형식 이름 제거' 'SKILL.md 형식 이름 없음 [## 제목 뒤 # 제목]' skill sub_str '- `## 제목 뒤 # 제목`:' '- `# 제목`:'
ufd_kill '헬퍼 머리 주석 바꾸지 않음 제거' '헬퍼 머리 주석 바꾸지 않음 없음' helper sub_str '그 파일을 바꾸지 않고 실패 행으로 보고한다' '그 파일을 실패 행으로 보고한다'
ufd_kill '헬퍼 머리 주석 실패 제거' '헬퍼 머리 주석 실패 없음' helper sub_str '그 파일을 바꾸지 않고 실패 행으로 보고한다' '그 파일을 바꾸지 않고 보고한다'
ufd_kill 'SKILL.md 바꾸지 않음 제거' 'SKILL.md 바꾸지 않음 없음' skill sub_str '헬퍼는 그 파일을 바꾸지 않고 `실패:` 행에' '헬퍼는 `실패:` 행에'
ufd_kill 'SKILL.md 실패 제거' 'SKILL.md 실패 없음' skill sub_str '바꾸지 않고 `실패:` 행에 형식 이름' '바꾸지 않고 형식 이름'
ufd_kill 'update-4 참조 제거' 'update-4 참조 없음' skill cut_str '대상 파일에 지원하지 않는 형식이 있을 때의 동작은 update-3 `#### 스킬 소유 파일·구간 최신화`의 목록과 같습니다. '

# ufd_move_out <파일> — 헬퍼 머리 주석의 형식 목록 구간을 `# 구간 규칙:` 블록 밖인 `# 출력:` 블록 끝(`# 종료 코드:` 앞)으로 옮긴다.
ufd_move_out() {
  awk '!f && /^#   지원하지 않는 형식/ { f = 1; sec = $0 "\n"; next }
    f == 1 && /^#     / { sec = sec $0 "\n"; next }
    f == 1 { f = 2 }
    f == 2 && !done && /^# 종료 코드:/ { printf "%s", sec; done = 1 }
    { print }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

ufd_kill '형식 목록 구간을 구간 규칙 블록 밖으로 이동' '헬퍼 머리 주석 바꾸지 않음 없음' helper ufd_move_out

# --- 프로파일 행 ---------------------------------------------------------------------

# `## 프로젝트 도메인` 첫 표의 `profile` 행을 일반 검사, `--profile` 판정, 쓰기가 같은 범위로 보는지 본다 (#134).
# 판정 표는 check-context.sh 머리 주석과 같고 위 조건부터 차례로 적용한다.
# 검사 함수는 check-context.sh 와 sync-owned.sh 경로를 받아 위반을 1행씩 출력한다.

PROF="$TMP/prof"
PROF_IN="$TMP/prof-in"
mkdir -p "$PROF_IN"
sed '/^| profile | /d' "$BASE" > "$PROF_IN/none.md"
sed 's/^| profile | dev |$/| profile | foo |/' "$BASE" > "$PROF_IN/bad.md"
sed 's/^| profile | dev |$/| profile | doc |/' "$BASE" > "$PROF_IN/bld.md"
awk '{ print } $0 == "| profile | dev |" { print "| profile | doc |" }' "$BASE" > "$PROF_IN/dup.md"
awk '{ print } $0 == "| profile | dev |" { print }' "$BASE" > "$PROF_IN/dup-same.md"

# prof_report <라벨> <입력> <기대 행> — 망가뜨린 입력이 일반 검사에 걸리는지 본다.
prof_report() {
  local out rc
  out="$("$CHECK" "$2" 2>&1)"; rc=$?
  if [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -qxF -e "$3"; then
    ok "프로파일 $1 격추"
  else
    ng "프로파일 $1 — exit 1과 '$3' 기대, 실제 exit $rc: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

# prof_doc <파일> [첫 표 끝에 둘 행]... — 안내도 입력을 쓴다.
prof_doc() {
  local f="$1"; shift
  {
    printf '%s\n' '# AI-CONTEXT.md' '' '> last updated: 2026-01-01' "$OWN_L" '' \
      '## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| domain | d |' '| keywords | k |'
    [ $# -eq 0 ] || printf '%s\n' "$@"
    printf '%s\n' '' '> 메모' '' '## 프로젝트 목적' '' '목적'
  } > "$f"
}

prof_fresh() { rm -rf "$PROF"; mkdir -p "$PROF/.ai"; }

# 프로파일과 SSoT 선언은 서로 대조하지 않는다.
prof_combo() {
  "$1" "$PROF_IN/bld.md" >/dev/null 2>&1 || echo 'doc 프로파일과 소스 코드 선언 보고'
  prepare "$TPL_DIR/doc/.ai/AI-CONTEXT.md" "$TMP/prof-doc.md"
  sed -i.bak 's/^| profile | doc |$/| profile | dev |/' "$TMP/prof-doc.md" && rm -f "$TMP/prof-doc.md.bak"
  "$1" "$TMP/prof-doc.md" >/dev/null 2>&1 || echo 'dev 프로파일과 원본 문서 선언 보고'
}

# prof_want <check> <라벨> <기대 출력, 묻는 경우 질의:> <파일> [인자]
prof_want() {
  local c="$1" label="$2" want="$3" o rc code=0
  shift 3
  [ "$want" != '질의:' ] || code=1
  o="$("$c" --profile "$@" 2>&1)"; rc=$?
  [ "$rc" -eq "$code" ] || echo "${label} 종료 코드"
  if [ "$want" = '질의:' ]; then
    [ "$(printf '%s\n' "$o" | wc -l | tr -d ' ')" = 1 ] && printf '%s\n' "$o" | grep -q '^질의: ' || echo "${label} 질의 행"
  else
    [ "$o" = "$want" ] || echo "${label} 출력"
  fi
}

prof_decide() {
  local c="$1" i="$PROF_IN" snap="$TMP/prof-snap"
  rm -rf "$snap"; cp -R "$i" "$snap"
  prof_want "$c" '인자 오류' '질의:' "$BASE" foo
  prof_want "$c" '인자 오류 안내도 없음' '질의:' "$i/absent.md" foo
  prof_want "$c" '인자 빈 값' '질의:' "$BASE" ''
  prof_want "$c" '행 둘 인자 없음' '질의:' "$i/dup.md"
  prof_want "$c" '행 둘 인자 dev' '질의:' "$i/dup.md" dev
  prof_want "$c" '행 둘 인자 doc' '질의:' "$i/dup.md" doc
  prof_want "$c" '같은 값 행 둘 인자 없음' '질의:' "$i/dup-same.md"
  prof_want "$c" '같은 값 행 둘 인자 dev' '질의:' "$i/dup-same.md" dev
  prof_want "$c" '인자 없음 유효 dev' dev "$BASE"
  prof_want "$c" '인자 없음 유효 doc' doc "$i/bld.md"
  prof_want "$c" '인자 없음 행 없음' '질의:' "$i/none.md"
  prof_want "$c" '인자 없음 값 무효' '질의:' "$i/bad.md"
  prof_want "$c" '인자 없음 안내도 없음' '질의:' "$i/absent.md"
  prof_want "$c" '인자 같음 dev' dev "$BASE" dev
  prof_want "$c" '인자 같음 doc' doc "$i/bld.md" doc
  prof_want "$c" '인자 있음 행 없음' doc "$i/none.md" doc
  prof_want "$c" '인자 있음 값 무효' doc "$i/bad.md" doc
  prof_want "$c" '인자 있음 안내도 없음' doc "$i/absent.md" doc
  prof_want "$c" '인자 다름 doc' '질의:' "$BASE" doc
  prof_want "$c" '인자 다름 dev' '질의:' "$i/bld.md" dev
  diff -r "$snap" "$i" >/dev/null || echo '판정이 파일 변경'
  "$c" --profile >/dev/null 2>&1; [ $? -eq 2 ] || echo '경로 없음 종료 코드'
  "$c" --profile "$BASE" dev extra >/dev/null 2>&1; [ $? -eq 2 ] || echo '인자 초과 종료 코드'
}

prof_write() {
  local h="$2" A="$PROF/.ai" I="$PROF/.ai/AI-CONTEXT.md" W="$PROF/want" o rc r
  prof_fresh

  # 추가: 첫 표 끝에 넣고 나머지는 그대로 둔다.
  prof_doc "$I"; prof_doc "$W" '| profile | doc |'
  o="$("$h" --profile doc "$A")"; rc=$?
  [ "$rc" -eq 0 ] || echo '추가 종료 코드'
  [ "$o" = '추가: AI-CONTEXT.md profile' ] || echo '추가 출력'
  cmp -s "$W" "$I" || echo '추가 결과'
  o="$("$h" --profile doc "$A")"
  [ -z "$o" ] || echo '추가 재실행 출력'
  cmp -s "$W" "$I" || echo '추가 재실행 파일 변경'

  # 교체: 값만 바꾼다.
  prof_doc "$W" '| profile | dev |'
  o="$("$h" --profile dev "$A")"; rc=$?
  [ "$rc" -eq 0 ] || echo '교체 종료 코드'
  [ "$o" = '교체: AI-CONTEXT.md profile' ] || echo '교체 출력'
  cmp -s "$W" "$I" || echo '교체 결과'
  o="$("$h" --profile dev "$A")"
  [ -z "$o" ] || echo '교체 재실행 출력'

  # 행 정리: 첫 행 자리에 그 값을 두고 나머지를 지운다.
  prof_doc "$I" '| profile | dev |' '| 메모 | 사용자 행 |' '| profile | doc |'
  prof_doc "$W" '| profile | doc |' '| 메모 | 사용자 행 |'
  o="$("$h" --profile doc "$A")"; rc=$?
  [ "$rc" -eq 0 ] || echo '행 정리 종료 코드'
  [ "$o" = '교체: AI-CONTEXT.md profile' ] || echo '행 정리 출력'
  cmp -s "$W" "$I" || echo '행 정리 결과'
  o="$("$h" --profile doc "$A")"
  [ -z "$o" ] || echo '행 정리 재실행 출력'

  # 첫 행의 값이 이미 같아도 나머지 행을 지운다.
  prof_doc "$I" '| profile | doc |' '| profile | doc |'
  prof_doc "$W" '| profile | doc |'
  o="$("$h" --profile doc "$A")"
  [ "$o" = '교체: AI-CONTEXT.md profile' ] || echo '같은 값 행 정리 출력'
  cmp -s "$W" "$I" || echo '같은 값 행 정리 결과'

  # 값이 같으면 표기가 달라도 그대로 둔다.
  prof_doc "$I" '|profile|  doc  |'
  cp "$I" "$W"
  o="$("$h" --profile doc "$A")"
  [ -z "$o" ] || echo '표기 차이 출력'
  cmp -s "$W" "$I" || echo '표기 차이 파일 변경'

  # 표가 파일 끝에 있어도 표 안에 넣는다.
  printf '%s\n' '## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| domain | d |' > "$I"
  o="$("$h" --profile dev "$A")"
  [ "$o" = '추가: AI-CONTEXT.md profile' ] || echo '파일 끝 표 출력'
  [ "$(tail -1 "$I")" = '| profile | dev |' ] || echo '파일 끝 표 위치'

  # 권한과 심볼릭 링크를 유지한다.
  r="$PROF/real.md"
  prof_doc "$r"; chmod 600 "$r"
  rm -f "$I"; ln -s "$r" "$I"
  "$h" --profile dev "$A" >/dev/null || echo '심볼릭 링크 종료 코드'
  [ -L "$I" ] || echo '심볼릭 링크 사라짐'
  [ "$(ls -l "$r" | cut -c1-10)" = '-rw-------' ] || echo '권한 바뀜'
  grep -qxF '| profile | dev |' "$r" || echo '심볼릭 링크 대상 미반영'
}

# prof_fail_one <helper> <라벨> <기대 사유> — 파일을 그대로 두고 실패 행과 종료 코드 1을 내는지 본다.
prof_fail_one() {
  local h="$1" label="$2" why="$3" A="$PROF/.ai" I="$PROF/.ai/AI-CONTEXT.md" o rc
  cp "$I" "$PROF/before"
  o="$("$h" --profile dev "$A")"; rc=$?
  [ "$rc" -eq 1 ] || echo "${label} 종료 코드"
  [ "$o" = "실패: AI-CONTEXT.md profile — ${why}" ] || echo "${label} 실패 행"
  cmp -s "$PROF/before" "$I" || echo "${label} 파일 변경"
}

prof_write_fail() {
  local h="$2" A="$PROF/.ai" I="$PROF/.ai/AI-CONTEXT.md" o rc
  prof_fresh
  printf '%s\n' '# AI-CONTEXT.md' '' '## 프로젝트 목적' '' '목적' > "$I"
  prof_fail_one "$h" '섹션 없음' '`## 프로젝트 도메인` 섹션 없음'
  printf '%s\n' '# AI-CONTEXT.md' '' '## 프로젝트 도메인' '' '표 없는 본문' '' '## 프로젝트 목적' '' '| 항목 | 값 |' > "$I"
  prof_fail_one "$h" '표 없음' '`## 프로젝트 도메인` 표 없음'
  printf '%s\n' '## 프로젝트 도메인' '' '| 항목 | 값 |' '' '## 프로젝트 도메인' '' '| 항목 | 값 |' > "$I"
  prof_fail_one "$h" '같은 제목' '같은 제목이 2개'
  printf '%s\n' '## 프로젝트 도메인' '' '| 항목 | 값 |' '' '```' '옛' > "$I"
  prof_fail_one "$h" '닫히지 않은 펜스' '닫히지 않은 코드 펜스'
  printf '%s\n' '## 프로젝트 도메인' '' '| 항목 | 값 |' '' '<!-- 옛' > "$I"
  prof_fail_one "$h" '닫히지 않은 주석' '닫히지 않은 HTML 주석'

  rm -f "$I"
  o="$("$h" --profile dev "$A")"; rc=$?
  [ "$rc" -eq 1 ] || echo '안내도 없음 종료 코드'
  [ "$o" = '실패: AI-CONTEXT.md profile — 파일 없음' ] || echo '안내도 없음 실패 행'
  [ ! -e "$I" ] || echo '안내도 없음 파일 생성'

  "$h" --profile foo "$A" >/dev/null 2>&1; [ $? -eq 2 ] || echo '값 오류 종료 코드'
  "$h" --profile dev "$PROF/absent" >/dev/null 2>&1; [ $? -eq 2 ] || echo '디렉토리 없음 종료 코드'
  "$h" --profile dev >/dev/null 2>&1; [ $? -eq 2 ] || echo '인자 부족 종료 코드'
}

# 펜스·주석 안과 둘째 표의 `profile` 행은 세지 않고, 세 경로가 같은 행을 본다.
prof_scope() {
  local c="$1" h="$2" A="$PROF/.ai" I="$PROF/.ai/AI-CONTEXT.md" o rc
  prof_fresh
  printf '%s\n' '# AI-CONTEXT.md' '' '> last updated: 2026-01-01' "$OWN_L" '' \
    '```' '## 프로젝트 도메인' '' '| profile | doc |' '```' '' \
    '## 프로젝트 도메인' '' '<!--' '| profile | foo |' '-->' '' '```' '| profile | doc |' '```' '' \
    '| 항목 | 값 |' '|------|----|' '| domain | d |' '| keywords | k |' \
    '@ROW@' '' '| 둘째 표 | 값 |' '|------|----|' '| profile | doc |' '' '## 프로젝트 목적' '' '목적' > "$PROF/tpl"
  sed '/^@ROW@$/d' "$PROF/tpl" > "$I"
  sed 's/^@ROW@$/| profile | dev |/' "$PROF/tpl" > "$PROF/want"

  o="$("$c" --profile "$I")"; rc=$?
  [ "$rc" -eq 1 ] || echo '범위 판정 행 없음 종료 코드'
  o="$("$c" --profile "$I" dev)"; rc=$?
  [ "$rc" -eq 0 ] && [ "$o" = dev ] || echo '범위 판정 인자 사용'
  o="$("$c" "$I")"
  printf '%s\n' "$o" | grep -qxF "누락: '## 프로젝트 도메인' 표의 \`profile\` 행" || echo '범위 일반 검사 행 없음'

  o="$("$h" --profile dev "$A")"; rc=$?
  [ "$rc" -eq 0 ] || echo '범위 쓰기 종료 코드'
  [ "$o" = '추가: AI-CONTEXT.md profile' ] || echo '범위 쓰기 출력'
  cmp -s "$PROF/want" "$I" || echo '범위 쓰기 결과'

  [ "$("$c" --profile "$I")" = dev ] || echo '범위 쓰기 뒤 판정'
  o="$("$c" "$I")"
  ! printf '%s\n' "$o" | grep -q '`profile`' || echo '범위 쓰기 뒤 일반 검사 보고'
  o="$("$h" --profile dev "$A")"
  [ -z "$o" ] || echo '범위 재실행 출력'
}

# 앞 공백 3칸까지의 제목은 읽기와 쓰기가 같은 경계로 본다.
prof_indent() {
  local c="$1" h="$2" A="$PROF/.ai" I="$PROF/.ai/AI-CONTEXT.md" o rc
  prof_fresh
  printf '%s\n' '# AI-CONTEXT.md' '' '> last updated: 2026-01-01' "$OWN_L" '' \
    '  ## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| profile | doc |' > "$I"
  [ "$("$c" --profile "$I")" = doc ] || echo '들여쓴 도메인 제목 판정'
  o="$("$h" --profile dev "$A")"; rc=$?
  [ "$rc" -eq 0 ] && [ "$o" = '교체: AI-CONTEXT.md profile' ] || echo '들여쓴 도메인 제목 쓰기'
  grep -qxF '| profile | dev |' "$I" || echo '들여쓴 도메인 제목 쓰기 결과'
  grep -qxF '  ## 프로젝트 도메인' "$I" || echo '도메인 제목 들여쓰기 변경'

  printf '%s\n' '# AI-CONTEXT.md' '' '> last updated: 2026-01-01' "$OWN_L" '' \
    '## 프로젝트 도메인' '' '도메인 설명' '' '  ## 프로젝트 목적' '' '| 항목 | 값 |' '|------|----|' '| profile | doc |' > "$I"
  "$c" --profile "$I" >/dev/null && echo '들여쓴 다음 제목 경계 판정'
  "$h" --profile dev "$A" >/dev/null && echo '들여쓴 다음 제목 경계 쓰기'
}

# 일반 검사도 앞 공백 3칸까지의 제목을 같은 섹션으로 본다. 기준이 다르면 update-4 가 있는 섹션을 또 넣는다.
prof_section_indent() {
  local c="$1" I="$PROF/.ai/AI-CONTEXT.md" o p
  local head="# AI-CONTEXT.md" date='> last updated: 2026-01-01'
  local premise='> 전제: 상위 디렉토리에 `.ai/AI-CONTEXT.md`가 있으면'
  local prio='**소스 코드 > 이 repo 안내도 > 상위 워크스페이스 안내도**'
  local residue="누락: doc 선언의 충돌 우선순위 ('### 진입 절차'에 dev 표준 우선순위 잔존 — doc 문구로 교체 대상)"
  prof_fresh

  for p in dev doc; do
    prepare "$TPL_DIR/$p/.ai/AI-CONTEXT.md" "$I"
    sed -i.bak 's/^## /   ## /' "$I" && rm -f "$I.bak"
    o="$("$c" "$I" 2>&1)" || echo "들여쓴 표준 제목 ${p} 보고"
    [ -z "$o" ] || echo "들여쓴 표준 제목 ${p} 출력"
  done

  # 4칸은 들여쓴 코드 블록이라 제목이 아니다.
  prepare "$TPL_DIR/dev/.ai/AI-CONTEXT.md" "$I"
  sed -i.bak 's/^## 프로젝트 도메인$/    ## 프로젝트 도메인/' "$I" && rm -f "$I.bak"
  o="$("$c" "$I" 2>&1)"
  own_has "$o" "누락: '## 프로젝트 도메인' 섹션" || echo '4칸 제목을 섹션으로 셈'

  # 들여쓴 다음 제목에서 섹션이 끝난다.
  printf '%s\n' "$head" '' "$date" "$OWN_D" '' \
    '## 프로젝트 도메인' '' '| 항목 | 값 |' '|------|----|' '| domain | d |' '' '  ## 다음 1' '' '| keywords | k |' '' \
    '## 프로젝트 규칙' '' '  ## 다음 2' '' '| 파일 | 설명 | 사용 시점 |' '' \
    '## 에이전트 운영 지침' '' '  ## 다음 3' '' "$premise" "$prio" > "$I"
  o="$("$c" "$I" 2>&1)"
  own_has "$o" "누락: '## 프로젝트 도메인' 표의 \`keywords\` 행" || echo '들여쓴 경계 도메인'
  own_has "$o" "누락: '## 프로젝트 규칙' 표 (섹션은 있고 표 부재 — 섹션 끝에 3열 표 삽입 대상)" || echo '들여쓴 경계 규칙'
  own_has "$o" "누락: '## 에이전트 운영 지침' 의 전제 컨벤션 한 줄" || echo '들여쓴 경계 운영 지침'
  own_has "$o" "$residue" && echo '들여쓴 경계 잔존 문구'

  # 들여쓴 제목 안의 잔존 문구와 구버전 섹션도 그대로 보고한다.
  printf '%s\n' "$head" '' "$date" "$OWN_D" '' '  ## 에이전트 운영 지침' '' "$prio" '' '  ## 워크스페이스 위치' > "$I"
  o="$("$c" "$I" 2>&1)"
  own_has "$o" "$residue" || echo '들여쓴 제목 잔존 문구 미보고'
  own_has "$o" "구버전: '## 워크스페이스 위치' 섹션 — '## 프로젝트 도메인' 2행 표로 마이그레이션 대상" || echo '들여쓴 구버전 섹션 미보고'
}

# 두 헬퍼의 추적 코드는 사본이다. 달라지면 읽기와 쓰기의 범위가 갈라진다.
prof_tracker() {
  local block="/^MD_TRACK_AWK='/{f=1} f{print} f&&/^'\$/{exit}"
  awk "$block" "$1" > "$TMP/prof-track-c"
  awk "$block" "$2" > "$TMP/prof-track-h"
  [ -s "$TMP/prof-track-c" ] || echo '추적 코드 없음'
  cmp -s "$TMP/prof-track-c" "$TMP/prof-track-h" || echo '추적 코드 불일치'
}

prof_case() {
  local label="$1" out
  out="$("$2" "$CHECK" "$SYNC" 2>&1)"
  if [ -z "$out" ]; then
    ok "프로파일 $label 통과"
  else
    ng "프로파일 $label — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

# prof_kill <라벨> <검사 함수> <기대 위반> <check|sync> <변형 함수> <변형 인자>...
prof_kill() {
  local label="$1" fn="$2" want="$3" which="$4" c="$CHECK" h="$SYNC" mut="$TMP/prof-mut.sh" out
  shift 4
  if [ "$which" = check ]; then cp "$CHECK" "$mut"; c="$mut"; else cp "$SYNC" "$mut"; h="$mut"; fi
  local op="$1"; shift
  "$op" "$mut" "$@" || { ng "프로파일 $label — 변형 실패"; return; }
  chmod +x "$mut"
  bash -n "$mut" 2>/dev/null || { ng "프로파일 $label — 변형 사본 문법 오류"; return; }
  out="$("$fn" "$c" "$h" 2>&1)"
  if printf '%s\n' "$out" | grep -qxF -e "$want"; then
    ok "프로파일 $label 격추"
  else
    ng "프로파일 $label — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

prof_report '행 누락' "$PROF_IN/none.md" "누락: '## 프로젝트 도메인' 표의 \`profile\` 행"
prof_report '행 중복' "$PROF_IN/dup.md" "누락: '## 프로젝트 도메인' 표의 \`profile\` 행 — 2개"
prof_report '값 오류' "$PROF_IN/bad.md" "누락: '## 프로젝트 도메인' 표의 \`profile\` 값 — 실제 [foo]"

prof_case 'SSoT 조합' prof_combo
prof_case '결정' prof_decide
prof_case '쓰기' prof_write
prof_case '쓰기 실패 경로' prof_write_fail
prof_case '범위 일치' prof_scope
prof_case '들여쓴 제목' prof_indent
prof_case '일반 검사 들여쓴 제목' prof_section_indent
prof_case '추적 코드 일치' prof_tracker

prof_kill '행 둘 판정 제거' prof_decide '행 둘 인자 dev 종료 코드' check drop_line '행이 ${state#many }개"; return 1'
prof_kill '인자 다름 질의 제거' prof_decide '인자 다름 doc 종료 코드' check sub_str '[ -z "$value" ] || [ "$value" = "$2" ]' '[ -z "$2" ] || [ "$2" = "$2" ]'
prof_kill '읽기 펜스·주석 제외 제거' prof_scope '범위 판정 행 없음 종료 코드' check sub_str 'visible = (fence_ch == "" && !in_comment)' 'visible = 1'
prof_kill '읽기 첫 표 제한 제거' prof_scope '범위 판정 행 없음 종료 코드' check sub_str '} else if (table) exit' '}'
prof_kill '읽기 들여쓴 제목 제거' prof_indent '들여쓴 도메인 제목 판정' check sub_str 'h = line; sub(/^ ? ? ?/, "", h)' 'h = line'
prof_kill '읽기 들여쓴 경계 제거' prof_indent '들여쓴 다음 제목 경계 판정' check sub_str 'index(h, "## ") == 1' 'index(line, "## ") == 1'
prof_kill '쓰기 들여쓴 제목 제거' prof_indent '들여쓴 도메인 제목 쓰기' sync sub_str 'line = $0; sub(/^ ? ? ?/, "", line)' 'line = $0'

# sub_after <파일> <앵커> <찾을 문자열> <바꿀 문자열> — 앵커 행 뒤 첫 등장 하나를 바꾼다(고정 문자열 대조).
sub_after() {
  awk -v a="$2" -v s="$3" -v r="$4" '
    !done && seen && (i = index($0, s)) { $0 = substr($0, 1, i - 1) r substr($0, i + length(s)); done = 1 }
    index($0, a) { seen = 1 }
    { print }
    END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

SEC_IND='/^ ? ? ?## '
SEC_ONE='/^## '
SEC_END='f && /^ ? ? ?## / { exit }'
SEC_END_ONE='f && /^## / { exit }'
prof_kill '일반 검사 도메인 존재 들여쓰기 제거' prof_section_indent '들여쓴 표준 제목 dev 보고' check sub_str "grep -qE '^ ? ? ?## 프로젝트 도메인" "grep -qE '^## 프로젝트 도메인"
prof_kill '일반 검사 도메인 행 들여쓰기 제거' prof_section_indent '들여쓴 표준 제목 dev 보고' check sub_str "${SEC_IND}프로젝트 도메인" "${SEC_ONE}프로젝트 도메인"
prof_kill '일반 검사 규칙 존재 들여쓰기 제거' prof_section_indent '들여쓴 표준 제목 dev 보고' check sub_str "grep -qE '^ ? ? ?## 프로젝트 규칙" "grep -qE '^## 프로젝트 규칙"
prof_kill '일반 검사 규칙 헤더 들여쓰기 제거' prof_section_indent '들여쓴 표준 제목 dev 보고' check sub_str "${SEC_IND}프로젝트 규칙" "${SEC_ONE}프로젝트 규칙"
prof_kill '일반 검사 규칙 행 들여쓰기 제거' prof_section_indent '들여쓴 표준 제목 dev 보고' check sub_after "-v needle=\"\$row\"" "${SEC_IND}프로젝트 규칙" "${SEC_ONE}프로젝트 규칙"
prof_kill '일반 검사 운영 지침 존재 들여쓰기 제거' prof_section_indent '들여쓴 표준 제목 dev 보고' check sub_str "grep -qE '^ ? ? ?## 에이전트 운영 지침" "grep -qE '^## 에이전트 운영 지침"
prof_kill '일반 검사 운영 지침 본문 들여쓰기 제거' prof_section_indent '들여쓴 표준 제목 dev 보고' check sub_str "${SEC_IND}에이전트 운영 지침" "${SEC_ONE}에이전트 운영 지침"
prof_kill '일반 검사 구버전 섹션 들여쓰기 제거' prof_section_indent '들여쓴 구버전 섹션 미보고' check sub_str "grep -qE '^ ? ? ?## 워크스페이스 위치" "grep -qE '^## 워크스페이스 위치"
prof_kill '일반 검사 잔존 문구 제목 들여쓰기 제거' prof_section_indent '들여쓴 제목 잔존 문구 미보고' check sub_str 'h = $0; sub(/^ ? ? ?/, "", h); ' 'h = $0; '
prof_kill '일반 검사 공백 3칸 제한 제거' prof_section_indent '4칸 제목을 섹션으로 셈' check sub_str "grep -qE '^ ? ? ?## 프로젝트 도메인" "grep -qE '^ *## 프로젝트 도메인"
prof_kill '일반 검사 도메인 경계 들여쓰기 제거' prof_section_indent '들여쓴 경계 도메인' check sub_str "$SEC_END" "$SEC_END_ONE"
prof_kill '일반 검사 규칙 경계 들여쓰기 제거' prof_section_indent '들여쓴 경계 규칙' check sub_after 'rules_header="$(awk' "$SEC_END" "$SEC_END_ONE"
prof_kill '일반 검사 운영 지침 경계 들여쓰기 제거' prof_section_indent '들여쓴 경계 운영 지침' check sub_after 'needle="$PREMISE"' "$SEC_END" "$SEC_END_ONE"
prof_kill '일반 검사 잔존 문구 경계 들여쓰기 제거' prof_section_indent '들여쓴 경계 잔존 문구' check sub_after 'dev_residue() {' "$SEC_END" "$SEC_END_ONE"
prof_kill '쓰기 펜스·주석 제외 제거' prof_scope '범위 쓰기 결과' sync sub_str '!ended && !fence_ch && !in_comment && ' '!ended && '
prof_kill '쓰기 행 정리 제거' prof_write '행 정리 결과' sync sub_str 'if (rows > 1) { keep = 0; changed = 1 }' 'if (rows > 1) { changed = 1 }'
prof_kill '쓰기 값 비교 제거' prof_write '표기 차이 출력' sync sub_str 'else if (cell($0, 3) != value) { out = row; changed = 1 }' 'else { out = row; changed = 1 }'

# --- 폐기한 규칙 정리 (#193) ----------------------------------------------------------
#
# update 는 폐기한 `ide-tools.md` 파일(update-1)과 안내도 규칙 표의 그 행(update-4, `sync-owned.sh --drop-rule`)을 지운다.
# 검사 함수는 SKILL.md 와 sync-owned.sh 경로를 받아 위반을 1행씩 출력한다. 명령은 SKILL.md 코드 블록에서 꺼내 임시 저장소에서 실행한다.
# 격추 케이스는 보호 코드나 절차를 지우거나 뒤집은 사본을 같은 함수에 넣어 기대한 위반이 나오는지 본다.

RET="$TMP/ret"
RET_PATH='.ai/10_rules/ide-tools.md'
RET_OUT='삭제: AI-CONTEXT.md 규칙 표 행 — '
RET_NG='실패: AI-CONTEXT.md 규칙 표 행 — '
RET_USER='| `.ai/10_rules/team-rule.md` | 사용자 규칙 | 배포 전 |'
# 배포된 행 문구 둘(#136, #144)과 사용자가 설명을 고친 행. 고친 행에는 셸·awk 가 바꿀 수 있는 글자를 넣는다.
RET_136='| `.ai/10_rules/ide-tools.md`          | IDE 도구 우선 규칙 (IntelliJ MCP 연결 시 심볼·호출 관계·이름 변경·수정 후 검증은 IDE 도구 먼저, 연결 실패·문서·문자열 검색은 grep, 빈 결과는 grep으로 재확인) | 코드 탐색·수정 전 |'
RET_144='| `.ai/10_rules/ide-tools.md`          | IDE 도구 우선 규칙 (IntelliJ MCP 연결 시 심볼·호출 관계·이름 변경·수정 후 검증과 테스트·커버리지·로컬 서버·디버깅 실행은 IDE 도구 먼저, 표에 없는 작업은 기존 도구, 연결 실패·문서·문자열 검색은 grep, 빈 결과는 grep으로 재확인, `[D]`·회귀 판정은 러너 명령) | 코드 탐색·수정·실행 전 |'
RET_EDIT='| .ai/10_rules/ide-tools.md | 우리 팀은 A&B  100% \n 그대로, $HOME \\ "따옴표" | 늘 |  '

RET_DEV="$TMP/ret-dev.md"
RET_DOC="$TMP/ret-doc.md"
prepare "$TPL_DIR/dev/.ai/AI-CONTEXT.md" "$RET_DEV"
prepare "$TPL_DIR/doc/.ai/AI-CONTEXT.md" "$RET_DOC"

# ret_ctx <안내도 원본> <대상> <행>... — 규칙 표의 file-change-policy.md 행 바로 뒤에 행을 넣는다.
# 배포 템플릿처럼 파일 끝에 줄바꿈을 두지 않는다. 끝에 줄바꿈이 있는 안내도는 ret_drop 의 입력이 본다.
ret_ctx() {
  local src="$1" dst="$2"; shift 2
  ROWS="$(printf '%s\n' "$@")" awk '{ printf "%s%s", nl, $0; nl = "\n" } index($0, "| `.ai/10_rules/file-change-policy.md`") == 1 { printf "\n%s", ENVIRON["ROWS"]; hit = 1 } END { exit !hit }' "$src" > "$dst"
}

# 임시 디렉토리를 만들지 못했으면 RET 이 최상위 바로 아래 경로가 된다. 지우기 전에 확인하고, 부르는 쪽이 반환값을 보지 않으므로 exit 로 끝낸다.
# 검사 함수는 모두 명령 치환 안에서 실행되어 그 검사만 끝나고, 출력이 위반으로 잡힌다.
ret_fresh() {
  { [ -n "$TMP" ] && [ -d "$TMP" ] && [ "$RET" = "$TMP/ret" ]; } || { echo '작업 디렉토리 없음'; exit 1; }
  rm -rf "$RET"; mkdir -p "$RET/.ai/10_rules"
}

# ret_call_block <SKILL.md> → update-4 `#### 폐기한 규칙 행 정리`의 첫 bash 코드 블록. 헬퍼 경로 자리표시자 줄은 빼고 환경 변수로 넘긴다.
ret_call_block() {
  proc_sec "$1" '^#### 폐기한 규칙 행 정리' '^###' \
    | awk '/^```bash$/ { c = 1; next } c && /^```$/ { exit } c && !/^sync=/'
}

# ret_flow <SKILL.md> <헬퍼> <프로파일> — update-1 코드 블록과 update-4 호출을 이어 실행한다. 호출의 출력은 RET_O, 종료 코드는 RET_RC 에 둔다.
# 블록이 `.ai/` 아래 파일을 지운다. 작업 디렉토리가 비면 이 저장소의 파일을 지우므로 임시 디렉토리 아래에 실제로 있을 때만 실행한다.
ret_flow() {
  RET_O=''; RET_RC=127
  { [ -n "$TMP" ] && [ "$RET" = "$TMP/ret" ] && [ -d "$RET/.ai" ]; } || { echo '작업 디렉토리 없음'; return; }
  update1_block "$1" > "$TMP/ret-u1.sh"
  ret_call_block "$1" > "$TMP/ret-u4.sh"
  run_update1 "$TMP/ret-u1.sh" "$3" "$RET"
  [ -s "$RET/.ai/10_rules/context-loading.md" ] || echo 'update-1 실행 실패'
  [ -s "$TMP/ret-u4.sh" ] || return
  RET_O="$(cd "$RET" && sync="$2" bash "$TMP/ret-u4.sh" 2>&1)"; RET_RC=$?
}

# ret_mark <표시한 파일> — `DEL:`로 시작하는 행이 지울 행이다. 입력과 기대 파일, 기대 출력을 만든다.
ret_mark() {
  sed 's/^DEL://' "$1" > "$RET/.ai/AI-CONTEXT.md"
  awk '!/^DEL:/' "$1" > "$RET/want"
  P="$RET_OUT" awk 'sub(/^DEL:/, "") { print ENVIRON["P"] $0 }' "$1" > "$RET/want-out"
}

# ret_drop <라벨> <헬퍼> [<행>...] — 행을 표시한 안내도로 읽어 헬퍼를 실행하고 결과와 두 번째 실행을 본다.
ret_drop() {
  local label="$1" h="$2" I="$RET/.ai/AI-CONTEXT.md" o rc
  shift 2
  ret_fresh
  own_ctx "$RET/marked" "$OWN_L" "$@"
  ret_mark "$RET/marked"
  "$h" --drop-rule "$RET_PATH" "$RET/.ai" > "$RET/out" 2>&1; rc=$?
  [ "$rc" -eq 0 ] || echo "$label 종료 코드"
  cmp -s "$RET/want" "$I" || echo "$label 결과"
  cmp -s "$RET/want-out" "$RET/out" || echo "$label 출력"
  o="$("$h" --drop-rule "$RET_PATH" "$RET/.ai" 2>&1)"; rc=$?
  { [ "$rc" -eq 0 ] && [ -z "$o" ]; } || echo "$label 다시 실행 출력"
  cmp -s "$RET/want" "$I" || echo "$label 다시 실행 변경"
}

# ret_note <안내도> — 배포한 모양이 아닐 때의 `알림:` 행을 만든다. 경로와 `|`가 함께 있는 줄의 번호를 모두 적는다.
ret_note() {
  P="$RET_PATH" awk 'index($0, ENVIRON["P"]) && index($0, "|") { at = at sep NR "행"; sep = ", " }
    END { print "알림: AI-CONTEXT.md 규칙 표 행 — 배포한 표 모양이 아니어서 지우지 않음, 직접 확인하고 지워야 함 (" at ")" }' "$1"
}

# ret_keep <라벨> <헬퍼> <행>... — 배포한 모양이 아닌 안내도로 헬퍼를 실행해 `알림:` 행, 종료 코드 0, 무변경인지 본다.
ret_keep() {
  local label="$1" h="$2" I="$RET/.ai/AI-CONTEXT.md" o rc
  shift 2
  ret_fresh
  own_ctx "$I" "$OWN_L" "$@"
  cp "$I" "$RET/before"
  o="$("$h" --drop-rule "$RET_PATH" "$RET/.ai" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || echo "$label 종료 코드"
  [ "$o" = "$(ret_note "$RET/before")" ] || echo "$label 알림 행"
  cmp -s "$RET/before" "$I" || echo "$label 결과"
}

# 배포된 저장소(AC4): 고른 프로파일·안내도 선언·행 문구와 관계없이 파일과 그 행만 사라진다.
ret_deployed() {
  local combo profile base name row
  for combo in dev/dev doc/dev doc/doc; do
    profile="${combo%/*}"
    base="$RET_DEV"; [ "${combo#*/}" = dev ] || base="$RET_DOC"
    for name in 136 144 edit; do
      row="$RET_136"; [ "$name" != 144 ] || row="$RET_144"; [ "$name" != edit ] || row="$RET_EDIT"
      ret_fresh
      echo '# IDE 도구 우선 규칙' > "$RET/$RET_PATH"
      echo '사용자 규칙' > "$RET/.ai/10_rules/team-rule.md"
      ret_ctx "$base" "$RET/.ai/AI-CONTEXT.md" "$row" "$RET_USER" || echo "$combo $name 입력 준비"
      ret_ctx "$base" "$RET/want" "$RET_USER" || echo "$combo $name 기대 준비"
      ret_flow "$1" "$2" "$profile"
      [ "$RET_RC" -eq 0 ] || echo "$combo $name 종료 코드"
      [ ! -e "$RET/$RET_PATH" ] || echo "$combo $name 규칙 파일 남음"
      [ "$(cat "$RET/.ai/10_rules/team-rule.md" 2>/dev/null)" = '사용자 규칙' ] || echo "$combo $name 사용자 규칙 파일 변경"
      cmp -s "$RET/want" "$RET/.ai/AI-CONTEXT.md" || echo "$combo $name 안내도"
      cp "$RET/.ai/AI-CONTEXT.md" "$RET/once"
      ret_flow "$1" "$2" "$profile"
      { [ "$RET_RC" -eq 0 ] && [ -z "$RET_O" ]; } || echo "$combo $name 다시 실행 출력"
      cmp -s "$RET/once" "$RET/.ai/AI-CONTEXT.md" || echo "$combo $name 다시 실행 변경"
    done
  done
}

# 보존(AC4, D11): 배포한 모양의 표에서는 `파일` 칸이 그 경로인 행만 지운다. 2열 표나 다른 곳에도 경로가 든 표 행이 있는 안내도는 바꾸지 않고 알린다.
ret_preserve() {
  local h="$2" r="$RET_144" I
  local t3='| 파일 | 설명 | 사용 시점 |' s3='|---|---|---|'
  ret_drop '확장 열' "$h" '## 프로젝트 규칙' '' '| 파일 | 설명 | 사용 시점 | 담당 |' '|---|---|---|---|' \
    '| `.ai/10_rules/a.md` | A | 늘 | 가 |' 'DEL:| `.ai/10_rules/ide-tools.md` | IDE | 늘 | 나 |' '| `.ai/10_rules/z.md` | Z | 늘 | 다 |' '' '## 메모' '' '본문'
  ret_keep '2열' "$h" '## 프로젝트 규칙' '' '| 파일 | 설명 |' '|---|---|' \
    '| `.ai/10_rules/a.md` | A |' '| `.ai/10_rules/ide-tools.md` | IDE |' '' '## 메모'
  ret_drop '순서 어긋남' "$h" '## 프로젝트 규칙' '' "$t3" "$s3" \
    '| `.ai/10_rules/z.md` | Z | 늘 |' "DEL:$r" '| `.ai/10_rules/a.md` | A | 늘 |' '' '## 메모'
  ret_drop '같은 행 둘' "$h" '## 프로젝트 규칙' '' "$t3" "$s3" \
    "DEL:$RET_136" '| `.ai/10_rules/a.md` | A | 늘 |' "DEL:$RET_EDIT" '' '## 메모'
  ret_keep '코드 펜스' "$h" '## 프로젝트 규칙' '' '```' "$t3" "$s3" "$r" '```' '' "$t3" "$s3" "$r" '| `.ai/10_rules/z.md` | Z | 늘 |'
  ret_keep 'HTML 주석' "$h" '## 프로젝트 규칙' '' '<!--' "$t3" "$s3" "$r" '-->' '' "$t3" "$s3" "$r" '| `.ai/10_rules/z.md` | Z | 늘 |'
  ret_keep '둘째 표' "$h" '## 프로젝트 규칙' '' "$t3" "$s3" "$r" '' '메모' '' "$t3" "$s3" "$r" '' '## 메모'
  ret_keep '다른 섹션' "$h" '## 앞 섹션' '' "$t3" "$s3" "$r" '' '## 프로젝트 규칙' '' "$t3" "$s3" "$r" '' '## 뒤 섹션' '' "$t3" "$s3" "$r"
  ret_keep '설명 칸' "$h" '## 프로젝트 규칙' '' "$t3" "$s3" \
    '| `.ai/10_rules/a.md` | `.ai/10_rules/ide-tools.md` 참고 | 늘 |' "$r" '| `.ai/10_rules/my-ide-tools.md` | 내 규칙 | 늘 |' '' '`.ai/10_rules/ide-tools.md` 는 본문이다'

  # 권한과 심볼릭 링크를 유지한다.
  ret_fresh
  I="$RET/.ai/AI-CONTEXT.md"
  ret_ctx "$RET_DEV" "$RET/real.md" "$r" "$RET_USER"; ret_ctx "$RET_DEV" "$RET/want" "$RET_USER"
  chmod 600 "$RET/real.md"; ln -s "$RET/real.md" "$I"
  "$h" --drop-rule "$RET_PATH" "$RET/.ai" >/dev/null 2>&1
  [ -L "$I" ] || echo '심볼릭 링크 사라짐'
  [ "$(ls -l "$RET/real.md" | cut -c1-10)" = '-rw-------' ] || echo '권한 바뀜'
  cmp -s "$RET/want" "$RET/real.md" || echo '링크 대상 결과'
}

# ret_same <라벨> <SKILL.md> <헬퍼> <프로파일> — 지금 안내도로 실행해 성공, 무출력, 무변경인지 본다. 안내도가 없으면 생기지 않아야 한다.
ret_same() {
  local I="$RET/.ai/AI-CONTEXT.md"
  rm -f "$RET/before"; [ ! -e "$I" ] || cp "$I" "$RET/before"
  ret_flow "$2" "$3" "$4"
  [ "$RET_RC" -eq 0 ] || echo "$1 종료 코드"
  [ -z "$RET_O" ] || echo "$1 출력"
  if [ -e "$RET/before" ]; then cmp -s "$RET/before" "$I" || echo "$1 변경"; else [ ! -e "$I" ] || echo "$1 파일 생김"; fi
  [ ! -e "$RET/$RET_PATH" ] || echo "$1 규칙 파일 생김"
}

# 지울 것 없음(AC5, D12): 규칙 표에는 없고 다른 섹션의 표에만 경로가 있으면 오류 없이 알리기만 한다.
ret_none() {
  local I="$RET/.ai/AI-CONTEXT.md"
  ret_fresh; cp "$RET_DEV" "$I"; ret_same 'dev 저장소' "$1" "$2" dev
  ret_fresh; cp "$RET_DOC" "$I"; ret_same 'doc 저장소' "$1" "$2" doc
  ret_fresh; ret_same '안내도 없음' "$1" "$2" dev
  ret_fresh; own_ctx "$I" "$OWN_L" '## 메모' '' '| 파일 | 설명 |' '|---|---|' "$RET_136"; cp "$I" "$RET/before"; ret_flow "$1" "$2" dev
  { [ "$RET_RC" -eq 0 ] && [ "$RET_O" = "$(ret_note "$RET/before")" ] && cmp -s "$RET/before" "$I"; } || echo '규칙 섹션 없음'
  ret_fresh; own_ctx "$I" "$OWN_L" '## 프로젝트 규칙' '' '`.ai/10_rules/ide-tools.md` 를 본다' '' '## 메모'; ret_same '규칙 표 없음' "$1" "$2" dev
  ret_fresh; own_ctx "$I" "$OWN_L" '## 프로젝트 규칙' '' '`.ai/10_rules/ide-tools.md` 를 본다' '' '제목' '---' '' '```' '닫히지 않음'; ret_same '행 없는 지원하지 않는 형식' "$1" "$2" dev
}

# 지운 행의 원문(AC10): `삭제:` 행이 입력의 행과 글자까지 같다. 줄 끝의 CR만 뺀다.
ret_raw() {
  local row crlf='NR > 1 { printf "\r\n" } { printf "%s", $0 }'
  for row in "$RET_136" "$RET_144" "$RET_EDIT"; do
    ret_fresh; ret_ctx "$RET_DEV" "$RET/.ai/AI-CONTEXT.md" "$row"
    ret_flow "$1" "$2" dev
    [ "$RET_O" = "$RET_OUT$row" ] || echo "원문 [${row:0:40}]"
  done
  ret_fresh; ret_ctx "$RET_DEV" "$RET/.ai/AI-CONTEXT.md" "$RET_136" "$RET_EDIT"
  ret_flow "$1" "$2" dev
  [ "$RET_O" = "$RET_OUT$RET_136"$'\n'"$RET_OUT$RET_EDIT" ] || echo '두 행 원문'
  ret_fresh; ret_ctx "$RET_DEV" "$RET/lf" "$RET_144" "$RET_USER"; ret_ctx "$RET_DEV" "$RET/lf-want" "$RET_USER"
  awk "$crlf" "$RET/lf" > "$RET/.ai/AI-CONTEXT.md"; awk "$crlf" "$RET/lf-want" > "$RET/want"
  ret_flow "$1" "$2" dev
  [ "$RET_O" = "$RET_OUT$RET_144" ] || echo 'CRLF 원문'
  cmp -s "$RET/want" "$RET/.ai/AI-CONTEXT.md" || echo 'CRLF 결과'
}

# ret_fail_one <라벨> <기대 사유> <헬퍼> — 종료 코드 1, 실패 행 하나, 무변경을 본다.
ret_fail_one() {
  local I="$RET/.ai/AI-CONTEXT.md" o rc
  cp "$I" "$RET/before"
  o="$("$3" --drop-rule "$RET_PATH" "$RET/.ai" 2>&1)"; rc=$?
  [ "$rc" -eq 1 ] || echo "$1 종료 코드"
  [ "$o" = "$RET_NG$2" ] || echo "$1 실패 행"
  cmp -s "$RET/before" "$I" || echo "$1 변경"
}

# 실패(D12): 읽지 못하거나 결과를 만들지 못하거나 쓰지 못하면 바꾸지 않는다. 구간을 나누지 않으므로 다른 모드가 실패로 보는 형식에서도 그 행만 지운다.
ret_fail() {
  local h="$2" I="$RET/.ai/AI-CONTEXT.md" o rc bad d
  local head=('## 프로젝트 규칙' '' '| 파일 | 설명 | 사용 시점 |' '|---|---|---|' "$RET_144" '')
  local marked=("${head[@]}")
  marked[4]="DEL:$RET_144"
  ret_drop '지원하지 않는 형식' "$h" "${marked[@]}" $'##\t메모'
  ret_drop '닫히지 않은 펜스' "$h" "${marked[@]}" '```' '메모'
  ret_drop '닫히지 않은 주석' "$h" "${marked[@]}" '<!-- 메모'
  ret_drop '같은 제목' "$h" "${marked[@]}" '## 프로젝트 규칙' '' '메모'
  if [ "$(id -u)" -ne 0 ]; then
    ret_fresh; own_ctx "$I" "$OWN_L" "${head[@]}"; chmod 444 "$I"; ret_fail_one '쓰기 실패' '쓰기 실패' "$h"
  fi
  ret_fresh; ln -s "$RET/none" "$I"
  o="$("$h" --drop-rule "$RET_PATH" "$RET/.ai" 2>&1)"; rc=$?
  { [ "$rc" -eq 1 ] && [ "$o" = "${RET_NG}끊긴 심볼릭 링크" ]; } || echo '끊긴 링크'

  # cp 대역이 사본을 만든 뒤 결과 파일 자리에 디렉토리를 만들어 결과 파일을 열지 못하게 한다.
  if d="$(ret_tool_dir cp)"; then
    printf '%s\n' '#!/bin/bash' "'$(type -P cp)' \"\$@\" && '$(type -P mkdir)' \"\${2%/*}/rule-out\"" > "$d/bin/cp"
    o="$(ret_tool_run "$h" "$d" 999 999 2>&1)"; rc=$?
    { [ "$rc" -eq 1 ] && [ "$o" = "${RET_NG}임시 결과를 만들 수 없음" ] && cmp -s "$d/in" "$d/.ai/AI-CONTEXT.md"; } || echo '결과 만들기 실패'
  else
    echo '결과 만들기 실패 준비'
  fi

  ret_fresh; ret_ctx "$RET_DEV" "$I" "$RET_144"; cp "$I" "$RET/before"
  for bad in '' 'ide-tools.md' '10_rules/ide-tools.md' '.ai/10_rules/' '.ai/10_rules/.md' '.ai/10_rules/a/b.md' '.ai/10_rules/ide-tools.txt' './.ai/10_rules/ide-tools.md'; do
    "$h" --drop-rule "$bad" "$RET/.ai" >/dev/null 2>&1; [ $? -eq 2 ] || echo "경로 인자 [$bad] 종료 코드"
  done
  "$h" --drop-rule "$RET_PATH" >/dev/null 2>&1; [ $? -eq 2 ] || echo '인자 부족 종료 코드'
  "$h" --drop-rule "$RET_PATH" "$RET/none" >/dev/null 2>&1; [ $? -eq 2 ] || echo '.ai 없음 종료 코드'
  cmp -s "$RET/before" "$I" || echo '사용 오류 변경'
}

# 절차: 삭제 줄은 프로파일 분기 밖에, 헬퍼 호출은 update-4 안의 멱등 보강 검사 앞에 있다.
ret_proc() {
  local f="$1" s
  [ "$(update1_block "$f" | awk '/^if / { d++ } /^fi$/ { d-- } $0 == "rm -f .ai/10_rules/ide-tools.md" { print d + 0 }')" = 0 ] || echo 'update-1 삭제 줄'
  awk -v c="\"\$sync\" --drop-rule '.ai/10_rules/ide-tools.md' '.ai'" '
    /^### update-4단계/ { a = NR } $0 == c { n++; b = NR } /^#### 멱등 보강 검사 \(신규\)/ { e = NR }
    END { exit !(n == 1 && a && e && a < b && b < e) }' "$f" || echo 'update-4 호출 위치'
  s="$(proc_sec "$f" '^#### 폐기한 규칙 행 정리' '^###')"
  proc_need "$s" 'update-4 고친 행' '설명을 고친 행도 지웁니다'
  proc_need "$s" 'update-4 정리 실패 처리' '`실패:` 행을 update-5 보고에 싣습니다'
  s="$(proc_sec "$f" '^### update-5단계' '^---$')"
  proc_need "$s" 'update-5 원문' '`삭제:` 행을 그대로'
  proc_need "$s" 'update-5 알림' '`알림:` 행을 그대로'
}

# 규칙 표 확인(D11, 최종 1차 F-1, 2차 F-7): 헤더나 구분선이 배포한 모양이 아니면 바꾸지 않고, 경로가 든 표 행의 줄 번호를 알린다.
ret_table() {
  local h="$2" r="$RET_144" I="$RET/.ai/AI-CONTEXT.md" rc
  local p='| .ai/10_rules/ide-tools.md | .ai/10_rules/team.md |' a='| `.ai/10_rules/a.md` | A | 늘 |' t3='| 파일 | 설명 | 사용 시점 |' s3='|---|---|---|'
  local crlf='{ printf "%s\r\n", $0 }'
  ret_keep '설명·파일 2열' "$h" '## 프로젝트 규칙' '' '| 설명 | 파일 |' '|---|---|' "$p" '' '## 메모'
  ret_keep '설명·파일 3열' "$h" '## 프로젝트 규칙' '' '| 설명 | 파일 | 사용 시점 |' "$s3" '| .ai/10_rules/ide-tools.md | .ai/10_rules/team.md | 늘 |' '' '## 메모'
  ret_keep '첫 칸이 문서' "$h" '## 프로젝트 규칙' '' '| 문서 | 설명 | 사용 시점 |' "$s3" "$r" "$a"
  ret_keep '셋째 칸 이름 다름' "$h" '## 프로젝트 규칙' '' '| 파일 | 설명 | 때 |' "$s3" "$r" "$a"
  ret_keep '한 칸에 적은 헤더' "$h" '## 프로젝트 규칙' '' '| 파일/설명 |' '|---|' '| .ai/10_rules/ide-tools.md |'
  ret_keep '헤더 없는 행' "$h" '## 프로젝트 규칙' '' "$r" '' '## 메모'
  ret_keep '구분선 없음' "$h" '## 프로젝트 규칙' '' "$t3" "$a" "$r" '' '## 메모'
  ret_keep '구분선 자리에 경로 행' "$h" '## 프로젝트 규칙' '' "$t3" "$r" "$r" '' '## 메모'
  ret_keep '구분선의 빈 칸' "$h" '## 프로젝트 규칙' '' "$t3" '|---||---|' "$r"
  ret_keep '구분선의 다른 글자' "$h" '## 프로젝트 규칙' '' "$t3" '|---|-x-|---|' "$r"
  ret_keep '3열 담당자, 끝 세로줄 없음' "$h" '## 프로젝트 규칙' '' '| 파일 | 설명 | 담당자' "$s3" "$r"
  ret_keep '2열, 끝 세로줄 없음' "$h" '## 프로젝트 규칙' '' '| 파일 | 설명' '|---|---|' '| `.ai/10_rules/ide-tools.md` | IDE |'
  ret_keep '3열, 끝 세로줄 없음' "$h" '## 프로젝트 규칙' '' '| 파일 | 설명 | 사용 시점' "$s3" "$r"
  ret_keep '구분선 칸 수 부족' "$h" '## 프로젝트 규칙' '' "$t3" '|---|' "$r"
  ret_drop '정렬 표시' "$h" '## 프로젝트 규칙' '' "$t3" '|:---|:---:| ---: |' "$a" "DEL:$r" '' '## 메모'

  # CRLF 안내도: 헤더와 구분선 끝의 CR 을 빼고 본다.
  ret_fresh
  own_ctx "$RET/marked" "$OWN_L" '## 프로젝트 규칙' '' "$t3" '|:---|---:|---|' "$a" "DEL:$r" '' '## 메모'
  ret_mark "$RET/marked"
  awk "$crlf" "$RET/want" > "$RET/want-crlf"; awk "$crlf" "$I" > "$RET/in-crlf"; cp "$RET/in-crlf" "$I"
  "$h" --drop-rule "$RET_PATH" "$RET/.ai" > "$RET/out" 2>&1; rc=$?
  { [ "$rc" -eq 0 ] && cmp -s "$RET/want-out" "$RET/out" && cmp -s "$RET/want-crlf" "$I"; } || echo 'CRLF 규칙 표'
}

# 헤더 상수는 안내도 템플릿 헤더의 사본이다. 달라지면 배포한 안내도를 배포한 모양으로 보지 않아 행을 지우지 못한다.
ret_header() {
  local p k
  k="$(sed -n "s/^RULES_HEAD='\(.*\)'$/\1/p" "$2")"
  [ -n "$k" ] || echo 'RULES_HEAD 없음'
  for p in dev doc; do
    [ "$(proc_sec "$TPL_DIR/$p/.ai/AI-CONTEXT.md" '^## 프로젝트 규칙' '^## ' | grep -m 1 '^|')" = "$k" ] || echo "$p 헤더 불일치"
  done
}

# 명령 실패(D12, 최종 1차 F-2·F-3, 2차 F-8): 헬퍼가 부르는 외부 명령을 하나씩, 부른 순서마다 한 번씩 실패시킨다.
# PATH 에는 아래 명령만 둔다. 헬퍼가 목록에 없는 명령을 쓰면 정상 실행이 실패해 드러난다. rm 은 뒷정리라 실패시키지 않는다.
# RET_ONLY 를 주면 그 명령만 본다. 격추 케이스가 실행 시간을 줄이려고 쓴다.
RET_CMDS='cat cmp cp mktemp rm'

# ret_tools <디렉토리> <명령> — PATH 로 쓸 디렉토리를 만든다. <명령> 자리에는 RET_FROM~RET_TO 번째 호출만 종료 코드 2로 끝나는 대역을 둔다.
ret_tools() {
  local c p
  mkdir -p "$1/bin" || return 1
  for c in $RET_CMDS; do
    p="$(type -P "$c")" || return 1
    if [ "$c" = "$2" ]; then
      printf '%s\n' '#!/bin/bash' 'read -r k < "$RET_CNT"; k=$((k + 1)); echo "$k" > "$RET_CNT"' \
        '[ "$k" -lt "$RET_FROM" ] || [ "$k" -gt "$RET_TO" ] || exit 2' "exec '$p' \"\$@\"" > "$1/bin/$c" || return 1
      chmod +x "$1/bin/$c" || return 1
    else
      ln -s "$p" "$1/bin/$c" || return 1
    fi
  done
}

# ret_tool_run <헬퍼> <디렉토리> <처음> <끝> — 대역을 둔 PATH 로 헬퍼를 실행한다. 부른 횟수는 <디렉토리>/cnt 에 남는다.
ret_tool_run() {
  echo 0 > "$2/cnt"
  RET_CNT="$2/cnt" RET_FROM="$3" RET_TO="$4" PATH="$2/bin" "$BASH" "$1" --drop-rule "$RET_PATH" "$2/.ai"
}

# ret_tool_dir <명령> — 대역과 안내도를 갖춘 하위 디렉토리를 만들고 경로를 출력한다. 안내도는 끝에 줄바꿈이 없는 dev 템플릿이다.
ret_tool_dir() {
  local d
  d="$(mktemp -d "$TMP/ret-tool.XXXXXX")" && [ -d "$d" ] || return 1
  mkdir "$d/.ai" && ret_tools "$d" "$1" && ret_ctx "$RET_DEV" "$d/in" "$RET_144" "$RET_USER" \
    && ret_ctx "$RET_DEV" "$d/want" "$RET_USER" && cp "$d/in" "$d/.ai/AI-CONTEXT.md" || return 1
  echo "$d"
}

# ret_cmd_one <헬퍼> <명령> <디렉토리>
ret_cmd_one() {
  local h="$1" c="$2" d="$3" I="$3/.ai/AI-CONTEXT.md" n=0 hit=0 k rc o want=1
  [ "$c" != mktemp ] || want=2
  while :; do
    n=$((n + 1))
    [ "$n" -le 60 ] || { echo "$c 끝나지 않음"; return; }
    cp "$d/in" "$I"
    o="$(ret_tool_run "$h" "$d" "$n" "$n" 2>&1)"; rc=$?
    read -r k < "$d/cnt"
    [ "$k" -ge "$n" ] || break
    hit=$n
    # 어느 호출인지는 괄호 행으로 따로 적는다. 격추 케이스는 앞 행만 견줘 부른 순서가 바뀌어도 흔들리지 않는다.
    [ "$rc" -eq "$want" ] || { echo "$c 종료 코드"; echo "($c ${n}번째: $rc)"; }
    cmp -s "$d/in" "$I" || { echo "$c 안내도 변경"; echo "($c ${n}번째)"; }
    [ "$c" != mktemp ] || continue
    { [ "$(printf '%s\n' "$o" | grep -c '')" -eq 1 ] && [ "${o#"$RET_NG"}" != "$o" ]; } || { echo "$c 실패 행"; echo "($c ${n}번째: $o)"; }
  done
  { [ "$rc" -eq 0 ] && [ "$o" = "$RET_OUT$RET_144" ] && cmp -s "$d/want" "$I"; } || { echo "$c 정상 실행"; echo "($c: $rc $o)"; }
  [ "$hit" -ge 1 ] || echo "$c 실패시키지 못함"
}

ret_cmd_fail() {
  local h="$2" c d dirs=()
  for c in ${RET_ONLY:-$RET_CMDS}; do
    [ "$c" != rm ] || continue
    d="$(ret_tool_dir "$c")" || { echo "$c 준비"; continue; }
    dirs+=("$d")
    ret_cmd_one "$h" "$c" "$d" > "$d/bad" 2>&1 &
  done
  wait
  for d in "${dirs[@]}"; do cat "$d/bad"; done
}

# 공백이 든 임시 경로(최종 2차 F-12): 임시 경로에 공백이 있어도 `명령 실패`가 결과를 읽는다.
# 헬퍼 원본에서는 위반이 없고, 원문 출력의 결과 확인을 뺀 사본에서는 위반이 나와야 한다.
ret_space() {
  local d="$TMP/ret space" mut="$TMP/ret-space-mut" o
  { mkdir -p "$d" && cp "$2" "$mut" \
    && sub_str "$mut" '{ cat "$log"; } 2>/dev/null && return 0' '{ cat "$log"; } 2>/dev/null; return 0'; } || { echo '준비'; return; }
  o="$(TMP="$d"; RET_ONLY=cat; ret_cmd_fail "$1" "$2" 2>&1)"
  [ -z "$o" ] || echo "원본 위반: $o"
  o="$(TMP="$d"; RET_ONLY=cat; ret_cmd_fail "$1" "$mut" 2>&1)"
  printf '%s\n' "$o" | grep -xF -e 'cat 종료 코드' > /dev/null || echo "사본 위반 없음: $o"
}

# .ai 를 검색할 권한이 없으면 안내도가 있어도 없는 것으로 보인다. 관리자 계정은 권한을 받지 않아 건너뛴다.
ret_search() {
  local h="$2" o rc I="$RET/.ai/AI-CONTEXT.md"
  [ "$(id -u)" -ne 0 ] || return
  ret_fresh; ret_ctx "$RET_DEV" "$I" "$RET_144"; cp "$I" "$RET/before"
  chmod 000 "$RET/.ai"
  o="$("$h" --drop-rule "$RET_PATH" "$RET/.ai" 2>&1)"; rc=$?
  chmod 755 "$RET/.ai"
  [ "$rc" -eq 1 ] || echo '검색 권한 종료 코드'
  { [ "$(printf '%s\n' "$o" | grep -c '')" -eq 1 ] && [ "${o#"$RET_NG"}" != "$o" ]; } || echo '검색 권한 실패 행'
  cmp -s "$RET/before" "$I" || echo '검색 권한 변경'
}

# 출력 실패(AC10, 최종 1차 F-3): 원문을 내보내지 못하면 안내도를 되돌린다. 되돌리지도 못하면 원본 사본의 경로를 알린다.
ret_out_fail() {
  local h="$2" I="$RET/.ai/AI-CONTEXT.md" d n rc bak
  ret_fresh; ret_ctx "$RET_DEV" "$I" "$RET_144"; cp "$I" "$RET/before"
  "$h" --drop-rule "$RET_PATH" "$RET/.ai" 2> "$RET/err" 1< /dev/null; rc=$?
  [ "$rc" -eq 1 ] || echo '출력 실패 종료 코드'
  grep -xF -e "${RET_NG}출력 실패" "$RET/err" > /dev/null || echo '출력 실패 행'
  cmp -s "$RET/before" "$I" || echo '출력 실패 변경'

  # 정상 실행의 마지막 cat 이 원문 출력이다. 그때부터 cat 이 모두 실패하면 되돌리기도 실패한다.
  d="$(ret_tool_dir cat)" || { echo '복구 실패 준비'; return; }
  ret_tool_run "$h" "$d" 999 999 > /dev/null 2>&1
  read -r n < "$d/cnt"
  cp "$d/in" "$d/.ai/AI-CONTEXT.md"
  ret_tool_run "$h" "$d" "$n" 999 > /dev/null 2> "$d/err"; rc=$?
  [ "$rc" -eq 1 ] || echo '복구 실패 종료 코드'
  bak="$(sed -n 's/^실패: AI-CONTEXT\.md 규칙 표 행 — 출력 실패, 복구 실패 (백업: \(.*\))$/\1/p' "$d/err")"
  case "$bak" in
    /*/bak.*)
      cmp -s "$d/in" "$bak" || echo '복구 실패 백업 불일치'
      rm -rf "${bak%/bak.*}"
      ;;
    *) echo '복구 실패 행 없음' ;;
  esac
}

# 처리 중 편집(AC4·AC10, 최종 2차 F-9): 처리하는 동안 다른 쪽이 저장한 편집을 덮어쓰지 않는다.
# PATH 의 명령 하나를 안내도를 저장하는 대역으로 바꿔, 시간을 재지 않고 정해진 때에 편집을 넣는다.
ret_race() {
  local h="$2" d o rc name edit save bak
  for name in '다른 행' '대상 행'; do
    d="$(ret_tool_dir cp)" || { echo "$name 준비"; continue; }
    edit='s/file-change-policy\.md/file-change-custom.md/'
    [ "$name" = '다른 행' ] || edit='s/IDE 도구 우선 규칙/IDE 도구 우선 메모/'
    sed "$edit" "$d/in" > "$d/edited"
    save="'$(type -P cat)' '$d/edited' > '$d/.ai/AI-CONTEXT.md'"
    printf '%s\n' '#!/bin/bash' "'$(type -P cp)' \"\$@\" || exit 1" "$save" > "$d/bin/cp"
    o="$(ret_tool_run "$h" "$d" 999 999 2>&1)"; rc=$?
    { [ "$rc" -eq 1 ] && [ "$o" = "${RET_NG}읽은 내용과 지금 안내도가 다름" ]; } || echo "$name 실패 행"
    { ! cmp -s "$d/in" "$d/edited" && cmp -s "$d/edited" "$d/.ai/AI-CONTEXT.md"; } || echo "$name 편집 사라짐"
  done

  # 원문을 출력하는 cat 이 다른 행을 저장하고 실패한다. 안내도는 이미 행을 지운 결과다.
  d="$(ret_tool_dir cat)" || { echo '출력 실패 뒤 준비'; return; }
  sed 's/file-change-policy\.md/file-change-custom.md/' "$d/want" > "$d/edited"
  save="'$(type -P cat)' '$d/edited' > '$d/.ai/AI-CONTEXT.md'"
  printf '%s\n' '#!/bin/bash' "[ \"\${1##*/}\" = rule-log ] || exec '$(type -P cat)' \"\$@\"" "$save" 'exit 1' > "$d/bin/cat"
  o="$(ret_tool_run "$h" "$d" 999 999 2>&1)"; rc=$?
  [ "$rc" -eq 1 ] || echo '출력 실패 뒤 종료 코드'
  { ! cmp -s "$d/want" "$d/edited" && cmp -s "$d/edited" "$d/.ai/AI-CONTEXT.md"; } || echo '출력 실패 뒤 편집 사라짐'
  bak="${o#"${RET_NG}출력 실패, 복구 실패 (백업: "}"; bak="${bak%)}"
  case "$bak" in
    /*/bak.rule)
      cmp -s "$d/in" "$bak" || echo '출력 실패 뒤 백업 불일치'
      rm -rf "${bak%/bak.rule}"
      ;;
    *) echo '출력 실패 뒤 실패 행' ;;
  esac
}

# 마지막 행(AC4, 최종 2차 F-10): 줄바꿈 없이 끝나는 마지막 행이 대상이면 그 앞까지 바이트가 그대로 남는다.
ret_last() {
  local h="$2" I="$RET/.ai/AI-CONTEXT.md" name eol o rc
  for name in LF CRLF; do
    eol=$'\n'; [ "$name" = LF ] || eol=$'\r\n'
    ret_fresh
    own_ctx "$RET/lf" "$OWN_L" '## 프로젝트 규칙' '' '| 파일 | 설명 | 사용 시점 |' '|---|---|---|' '| `.ai/10_rules/a.md` | A | 늘 |'
    EOL="$eol" awk '{ printf "%s%s", $0, ENVIRON["EOL"] }' "$RET/lf" > "$RET/want"
    { cat "$RET/want"; printf '%s' "$RET_144"; } > "$I"
    o="$("$h" --drop-rule "$RET_PATH" "$RET/.ai" 2>&1)"; rc=$?
    { [ "$rc" -eq 0 ] && [ "$o" = "$RET_OUT$RET_144" ]; } || echo "$name 마지막 행 출력"
    cmp -s "$RET/want" "$I" || echo "$name 마지막 행 결과"
  done
}

# ret_update1 <SKILL.md> <프로파일> — update-1 코드 블록만 실행하고 출력을 그대로 낸다. run_update1 은 출력을 버린다.
# 작업 디렉토리는 ret_flow 와 같은 조건으로 확인한다.
ret_update1() {
  { [ -n "$TMP" ] && [ "$RET" = "$TMP/ret" ] && [ -d "$RET/.ai" ]; } || { echo '작업 디렉토리 없음'; return; }
  update1_block "$1" > "$TMP/ret-u1.sh"
  (cd "$RET" && SKILL_DIR="$HERE/.." PROFILE="$2" bash "$TMP/ret-u1.sh") 2>&1
}

# 규칙 파일 삭제 실패(AC4, 최종 1차 F-5): 파일을 지우지 못하면 update-1 이 실패를 알리고, 안내도 행은 update-4 가 그대로 지운다.
# 삭제만 거부되게 하려고 규칙 파일을 모두 갖춘 뒤 10_rules/ 의 쓰기 권한을 뺀다. 관리자 계정은 권한을 받지 않아 그 부분을 건너뛴다.
ret_rm_fail() {
  local p base o have msg='실패: 10_rules/ide-tools.md — 지울 수 없음'
  for p in dev doc; do
    base="$RET_DEV"; [ "$p" = dev ] || base="$RET_DOC"
    for have in 있음 없음; do
      ret_fresh
      [ "$have" = 없음 ] || echo '# IDE 도구 우선 규칙' > "$RET/$RET_PATH"
      o="$(ret_update1 "$1" "$p")"
      case "$o" in *실패:*) echo "$p 파일 $have 실패 행" ;; esac
      [ ! -e "$RET/$RET_PATH" ] || echo "$p 파일 $have 규칙 파일 남음"
      [ -s "$RET/.ai/10_rules/context-loading.md" ] || echo "$p 파일 $have 실행 실패"
    done
    [ "$(id -u)" -ne 0 ] || continue

    echo '# IDE 도구 우선 규칙' > "$RET/$RET_PATH"
    ret_ctx "$base" "$RET/.ai/AI-CONTEXT.md" "$RET_144" "$RET_USER"; ret_ctx "$base" "$RET/want" "$RET_USER"
    chmod 555 "$RET/.ai/10_rules"
    o="$(ret_update1 "$1" "$p")"
    ret_flow "$1" "$2" "$p"
    chmod 755 "$RET/.ai/10_rules"
    [ "$(printf '%s\n' "$o" | grep -cxF -e "$msg")" -eq 1 ] || echo "$p 삭제 거부 실패 행"
    [ -e "$RET/$RET_PATH" ] || echo "$p 삭제 거부 준비"
    [ "$RET_RC" -eq 0 ] || echo "$p 삭제 거부 뒤 update-4 종료 코드"
    [ "$RET_O" = "$RET_OUT$RET_144" ] || echo "$p 삭제 거부 뒤 원문"
    cmp -s "$RET/want" "$RET/.ai/AI-CONTEXT.md" || echo "$p 삭제 거부 뒤 안내도"

    o="$(ret_update1 "$1" "$p")"
    case "$o" in *실패:*) echo "$p 권한 복구 뒤 실패 행" ;; esac
    [ ! -e "$RET/$RET_PATH" ] || echo "$p 권한 복구 뒤 규칙 파일 남음"
  done
  proc_need "$(proc_sec "$1" '^### update-5단계' '^---$')" 'update-5 규칙 파일 삭제 실패' 'update-1 코드 블록 출력의 `실패:` 행'
}

# 행만 남은 저장소(D13, 최종 1차 F-4): 규칙 파일이 처음부터 없어도 안내도의 그 행을 지우고 원문을 낸다.
# 파일과 행이 모두 없는 저장소(AC5)는 ret_none 이 본다.
ret_row_only() {
  local p base
  for p in dev doc; do
    base="$RET_DEV"; [ "$p" = dev ] || base="$RET_DOC"
    ret_fresh
    ret_ctx "$base" "$RET/.ai/AI-CONTEXT.md" "$RET_144" "$RET_USER" || echo "$p 입력 준비"
    ret_ctx "$base" "$RET/want" "$RET_USER" || echo "$p 기대 준비"
    ret_flow "$1" "$2" "$p"
    [ "$RET_RC" -eq 0 ] || echo "$p 종료 코드"
    [ "$RET_O" = "$RET_OUT$RET_144" ] || echo "$p 원문"
    cmp -s "$RET/want" "$RET/.ai/AI-CONTEXT.md" || echo "$p 안내도"
    [ ! -e "$RET/$RET_PATH" ] || echo "$p 규칙 파일 생김"
  done
}

ret_case() {
  local out
  out="$("$2" "$SKILL" "$SYNC" 2>&1)"
  if [ -z "$out" ]; then
    ok "폐기한 규칙 정리: $1 통과"
  else
    ng "폐기한 규칙 정리: $1 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

# ret_kill <라벨> <검사 함수> <기대 위반> <skill|sync> <변형 함수> <변형 인자>...
ret_kill() {
  local label="$1" fn="$2" want="$3" which="$4" f="$SKILL" h="$SYNC" mut="$TMP/ret-mut" op out
  shift 4
  if [ "$which" = skill ]; then cp "$SKILL" "$mut"; f="$mut"; else cp "$SYNC" "$mut"; h="$mut"; fi
  op="$1"; shift
  "$op" "$mut" "$@" || { ng "폐기한 규칙 정리: $label — 변형 실패"; return; }
  if [ "$which" = sync ]; then
    chmod +x "$mut"
    bash -n "$mut" 2>/dev/null || { ng "폐기한 규칙 정리: $label — 변형 사본 문법 오류"; return; }
  fi
  out="$("$fn" "$f" "$h" 2>&1)"
  if printf '%s\n' "$out" | grep -xF -e "$want" >/dev/null; then
    ok "폐기한 규칙 정리: $label 격추"
  else
    ng "폐기한 규칙 정리: $label — 위반에 '$want' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
}

# ret_into_dev <파일> — update-1 의 삭제 줄을 dev 분기 안으로 옮긴다.
ret_into_dev() {
  awk '$0 == "rm -f .ai/10_rules/ide-tools.md" { x = 1; next }
    { print }
    x && !y && /^if \[ "\$PROFILE" = "dev" \]; then$/ { print "  rm -f .ai/10_rules/ide-tools.md"; y = 1 }
    END { exit !y }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# ret_fresh 의 임시 경로 확인: 경로를 확인하지 못하면 `rm`·`mkdir` 를 부르지 않고 끝난다 (#193 최종 1차 F-6).
# 정의만 꺼내 하위 셸에서 실행한다. 두 명령은 인자만 출력하는 함수로 바꾸고 PATH 도 비워 실제로 지우거나 만들지 않는다.
RET_GUARD="$TMP/ret-guard"
ret_fresh_def() { awk '/^ret_fresh\(\) \{/ { f = 1 } f { print } f && (/^\}$/ || /^ret_fresh.*\}$/) { exit }' "$HERE/run-tests.sh"; }

# ret_fresh_probe <정의 파일> <TMP 값> <RET 값> — 부른 명령과 메시지를 출력하고 ret_fresh 의 종료 코드를 돌려준다.
ret_fresh_probe() {
  (
    rm() { echo "rm $*"; }
    mkdir() { echo "mkdir $*"; }
    PATH=/nonexistent
    { [ "$(type -t rm)" = function ] && [ "$(type -t mkdir)" = function ]; } || { echo '대역 없음'; exit 99; }
    . "$1" || { echo '정의 없음'; exit 98; }
    TMP="$2"; RET="$3"
    ret_fresh
  )
}

# ret_guard <정의 파일>
ret_guard() {
  local def="$1" d="$RET_GUARD/dir" name t r o rc
  mkdir -p "$d"
  [ -s "$def" ] || { echo 'ret_fresh 정의 없음'; return; }
  for name in '빈 TMP' '없는 TMP' '다른 RET' '빈 RET'; do
    t="$d"; r="$d/ret"
    case "$name" in
      '빈 TMP') t=''; r='/ret' ;;
      '없는 TMP') t="$RET_GUARD/none"; r="$t/ret" ;;
      '다른 RET') r="$RET_GUARD/other" ;;
      '빈 RET') r='' ;;
    esac
    o="$(ret_fresh_probe "$def" "$t" "$r" 2>&1)"; rc=$?
    [ "$rc" -ne 0 ] || echo "$name 종료 코드"
    [ "$o" = '작업 디렉토리 없음' ] || echo "$name 명령 호출"
  done
  o="$(ret_fresh_probe "$def" "$d" "$d/ret" 2>&1)"; rc=$?
  { [ "$rc" -eq 0 ] && [ "$o" = "rm -rf $d/ret"$'\n'"mkdir -p $d/ret/.ai/10_rules" ]; } || echo '정상 값'
}

mkdir -p "$RET_GUARD"
ret_fresh_def > "$RET_GUARD/def"
out="$(ret_guard "$RET_GUARD/def" 2>&1)"
if [ -z "$out" ]; then
  ok '폐기한 규칙 정리: ret_fresh의 임시 경로 확인 통과'
else
  ng "폐기한 규칙 정리: ret_fresh의 임시 경로 확인 — 위반: $(printf '%s' "$out" | tr '\n' ' ')"
fi
if drop_line "$RET_GUARD/def" '작업 디렉토리 없음'; then
  out="$(ret_guard "$RET_GUARD/def" 2>&1)"
  if printf '%s\n' "$out" | grep -xF -e '빈 TMP 명령 호출' > /dev/null; then
    ok '폐기한 규칙 정리: ret_fresh의 확인 제거 격추'
  else
    ng "폐기한 규칙 정리: ret_fresh의 확인 제거 — 위반에 '빈 TMP 명령 호출' 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
else
  ng '폐기한 규칙 정리: ret_fresh의 확인 제거 — 변형 실패'
fi

ret_case '배포된 저장소' ret_deployed
ret_case '보존' ret_preserve
ret_case '지울 것 없음' ret_none
ret_case '지운 행의 원문' ret_raw
ret_case '실패' ret_fail
ret_case '절차' ret_proc
ret_case '규칙 표 확인' ret_table
ret_case '헤더 상수 사본' ret_header
ret_case '명령 실패' ret_cmd_fail
ret_case '공백이 든 임시 경로' ret_space
ret_case '검색 권한 없음' ret_search
ret_case '출력 실패' ret_out_fail
ret_case '처리 중 편집' ret_race
ret_case '마지막 행' ret_last
ret_case '규칙 파일 삭제 실패' ret_rm_fail
ret_case '행만 남은 저장소' ret_row_only

ret_kill '규칙 파일 삭제 줄 제거' ret_deployed 'dev/dev 136 규칙 파일 남음' skill drop_line 'rm -f .ai/10_rules/ide-tools.md'
ret_kill '규칙 파일 삭제 줄 dev 분기로 이동' ret_deployed 'doc/dev 136 규칙 파일 남음' skill ret_into_dev
ret_kill '삭제 줄 분기 위치' ret_proc 'update-1 삭제 줄' skill ret_into_dev
ret_kill '헬퍼 호출 제거' ret_deployed 'dev/dev 136 안내도' skill drop_line '"$sync" --drop-rule'
ret_kill '헬퍼 호출을 검사 뒤로 이동' ret_proc 'update-4 호출 위치' skill swap_lines '#### 폐기한 규칙 행 정리' '#### 멱등 보강 검사 (신규)'
ret_kill 'update-5 원문 항목 제거' ret_proc 'update-5 원문' skill drop_line '`삭제:` 행을 그대로'
ret_kill 'update-5 알림 항목 제거' ret_proc 'update-5 알림' skill drop_line '`알림:` 행을 그대로'
ret_kill '첫 표 제한 제거' ret_preserve '둘째 표 결과' sync sub_str '3:*) st=4' '3:*) st=1'
ret_kill '칸 비교를 행 전체 검색으로 변경' ret_preserve '설명 칸 결과' sync sub_str '=~ $open"$VALUE"$close' '== *"$VALUE"*'
ret_kill '헤더 확인 제거' ret_table '설명·파일 2열 결과' sync sub_str '"1:$RULES_HEAD"|' "1:'|'*|"
ret_kill '구분선 확인 제거' ret_table '구분선 없음 결과' sync sub_str '[[ "$line" =~ $delim ]] && [ "${line//[^|]/}" = "$bars" ]' 'true'
ret_kill '헤더 상수 한쪽 변경' ret_header 'dev 헤더 불일치' sync sub_str "RULES_HEAD='| 파일" "RULES_HEAD='| 문서"
ret_kill '검색 권한 확인 제거' ret_search '검색 권한 종료 코드' sync drop_line '.ai 를 검색할 권한 없음'
ret_kill '출력 결과 확인 제거' ret_out_fail '출력 실패 종료 코드' sync sub_str '{ cat "$log"; } 2>/dev/null && return 0' '{ cat "$log"; } 2>/dev/null; return 0'
ret_kill '출력 실패 뒤 되돌리기 제거' ret_out_fail '출력 실패 변경' sync sub_str ' || ! { cat "$snap" > "$target"; } 2>/dev/null; then' '; then'
ret_kill '되돌리기 실패 시 원본 사본 보존 제거' ret_out_fail '복구 실패 백업 불일치' sync drop_line 'trap - EXIT'
ret_kill '쓰기 직전 비교 제거' ret_race '다른 행 편집 사라짐' sync drop_line 'cmp -s "$seen" "$target"'
ret_kill '출력 실패 뒤 비교 제거' ret_race '출력 실패 뒤 편집 사라짐' sync sub_str '! cmp -s "$out" "$target" || ' ''
ret_kill '끝 줄바꿈 판정 제거' ret_last 'LF 마지막 행 결과' sync sub_str " && nl=''" ''
ret_kill '결과 만들기 실패 확인 제거' ret_fail '결과 만들기 실패' sync drop_line '임시 결과를 만들 수 없음'
ret_kill '규칙 파일 삭제의 종료 코드 확인 제거' ret_rm_fail 'dev 삭제 거부 실패 행' skill drop_line "echo '실패: 10_rules/ide-tools.md"
ret_kill '없는 규칙 파일을 삭제 실패로 처리' ret_rm_fail 'dev 파일 없음 실패 행' skill sub_str 'rm -f .ai/10_rules/ide-tools.md' 'rm .ai/10_rules/ide-tools.md'
ret_kill 'update-5 규칙 파일 삭제 실패 항목 제거' ret_rm_fail 'update-5 규칙 파일 삭제 실패' skill drop_line 'update-1 코드 블록 출력의 `실패:` 행'
ret_kill '규칙 파일이 있을 때만 헬퍼 호출' ret_row_only 'dev 안내도' skill sub_str '"$sync" --drop-rule' '[ ! -e .ai/10_rules/ide-tools.md ] || "$sync" --drop-rule'

# --- 로케일 회귀 ----------------------------------------------------------------
#
# macOS awk 의 == 는 en_US.UTF-8 에서 길이가 같은 서로 다른 한글 문자열을 같다고 본다.
# 같은 입력을 C.UTF-8 과 en_US.UTF-8 로 한 번씩 헬퍼에 넣어, 표준 출력과 표준 오류를 합친 출력과
# 종료 코드가 같은지 본다. 이 케이스만 헬퍼를 부를 때 로케일을 명시한다.
# en_US.UTF-8 이 없는 머신에서는 비교할 쌍이 없으므로 건너뛴 사실만 남기고 실패로 세지 않는다.
#
# 입력은 날짜를 바꾼 템플릿 사본에서 만든다. 원본 템플릿은 날짜 자리표시자 때문에 두 로케일 모두
# 첫 줄 검사에서 끝나 한글 비교에 닿지 않는다. 경계 입력 둘은 한글 헤더를 같은 길이의 다른 글자로
# 바꿔, 바이트 비교와 en_US.UTF-8 비교의 결과가 갈리는 자리를 직접 지난다.
#   - profile_state 경로(`h == "## 프로젝트 도메인"`): 기본 모드는 섹션을 찾는 grep 이 먼저 걸려
#     이 비교에 닿지 않으므로 `--profile` 모드로 넣는다.
#   - dev_residue 경로(`h == head`): doc 사본의 `## 에이전트 운영 지침` 앞에 같은 길이의 다른 헤더를 두고
#     dev 표준 우선순위 문구를 넣는다.

# grep -q 는 첫 일치에서 끝나 locale 이 SIGPIPE 로 죽고, pipefail 아래에서는 파이프라인이 실패가 된다.
# 그래서 -q 를 쓰지 않고 끝까지 읽은 뒤 출력을 버린다.
has_en_us=0
locale -a 2>/dev/null | grep -iE '^en_US\.utf-?8$' > /dev/null && has_en_us=1

# assert_locale_same <설명> <헬퍼 인자...>
assert_locale_same() {
  local desc="$1"; shift
  local out_c out_en rc_c rc_en
  if [ "$has_en_us" -ne 1 ]; then
    ok "$desc — 건너뜀 (en_US.UTF-8 없음)"
    return
  fi
  out_c="$(LC_ALL=C.UTF-8 "$CHECK" "$@" 2>&1)"; rc_c=$?
  out_en="$(LC_ALL=en_US.UTF-8 "$CHECK" "$@" 2>&1)"; rc_en=$?
  if [ "$rc_c" -eq "$rc_en" ] && [ "$out_c" = "$out_en" ]; then
    ok "$desc"
  else
    ng "$desc (C.UTF-8: rc=$rc_c, 출력: $(printf '%s' "$out_c" | tr '\n' ' ') / en_US.UTF-8: rc=$rc_en, 출력: $(printf '%s' "$out_en" | tr '\n' ' '))"
  fi
}

LOC="$TMP/locale"; mkdir -p "$LOC"
prepare "$TPL_DIR/dev/.ai/AI-CONTEXT.md" "$LOC/dev.md"
prepare "$TPL_DIR/doc/.ai/AI-CONTEXT.md" "$LOC/doc.md"
sed 's/^## 프로젝트 도메인$/## 프로젝트 도매인/' "$LOC/dev.md" > "$LOC/profile-state.md"
prio_dev="$(sed -n "s/^PRIO_DEV='\(.*\)'\$/\1/p" "$CHECK")"
awk -v p="$prio_dev" '$0 == "## 에이전트 운영 지침" { print "## 에이전트 운영 지칩"; print ""; print p; print "" } { print }' \
  "$LOC/doc.md" > "$LOC/dev-residue.md"

# 경계 입력이 실제로 바뀌었는지 먼저 본다. 바뀌지 않으면 비교 경로에 닿지 않아 케이스가 헛돈다.
if cmp -s "$LOC/dev.md" "$LOC/profile-state.md" || [ -z "$prio_dev" ] || cmp -s "$LOC/doc.md" "$LOC/dev-residue.md"; then
  ng '로케일: 경계 입력 준비 — 템플릿 헤더나 PRIO_DEV 를 찾지 못해 입력이 바뀌지 않음'
fi

assert_locale_same '로케일: 정상 dev 사본' "$LOC/dev.md"
assert_locale_same '로케일: 정상 doc 사본' "$LOC/doc.md"
assert_locale_same '로케일: profile_state 경로 (--profile, 프로젝트 도매인)' --profile "$LOC/profile-state.md"
assert_locale_same '로케일: dev_residue 경로 (에이전트 운영 지칩)' "$LOC/dev-residue.md"

# --- 감사 호출 절 (issue #171) ------------------------------------------------------------
#
# dev 템플릿 `testing-principles-local.md`에 issue-work 감사 자동 호출이 읽을 `## 감사 호출` 절을 둔다(AC2, D12, D15).
# 자리는 `## 실행 셸` 뒤, `## 기기 확인` 앞이다. 사이에 `## 로컬 서버` 절이 있으므로 직접 인접이 아니라 상대 순서로 보고,
# `## 로컬 서버` 절이 그대로 남는지도 함께 본다(계획 6차 F-21). 항목은 `호출 명령`·`시간 제한` 둘이고 값은 비워 둔다.
# 예시 줄은 절의 주석 안에 하나만 두고 D15의 명령 전체와 견준다. 도구 이름은 이 예시 줄에서만 본다(D4, 최종 1차 F-6).

AC_TPL="$TPL_DIR/dev/.ai/10_rules/testing-principles-local.md"
AC_ITEMS='호출 명령|시간 제한|'
AC_EMPTY=('- **호출 명령**:' '- **시간 제한**:')
AC_EXAMPLE_HEAD='- 호출 명령: `'
AC_EXAMPLE="- 호출 명령: \`codex exec -C <repo 루트> -s workspace-write -c sandbox_workspace_write.network_access=true -c 'approval_policy=\"never\"' -o <파일> '<호출 문장>' < /dev/null\`"

# audit_call_violations <파일> → 위반을 한 줄씩 출력 (0건이면 통과)
audit_call_violations() {
  local f="$1" n sec l p
  n="$(grep -c '^## 감사 호출$' "$f")"
  [ "$n" -eq 1 ] || echo "## 감사 호출 절 ${n}개 (기대 1개)"
  n="$(grep -c '^## 로컬 서버$' "$f")"
  [ "$n" -eq 1 ] || echo "## 로컬 서버 절 ${n}개 (기대 1개)"
  awk '/^## 실행 셸$/ { a = NR } /^## 감사 호출$/ { b = NR } /^## 기기 확인/ { c = NR }
       END { if (!(a && b && c && a < b && b < c)) print "## 감사 호출 절이 ## 실행 셸 뒤, ## 기기 확인 앞이 아님" }' "$f"
  sec="$(awk '$0 == "## 감사 호출" { s = 1; next } s && /^## / { exit } s' "$f")"
  n="$(printf '%s\n' "$sec" | grep -oE '^- \*\*[^*]+\*\*:' | sed -E 's/^- \*\*//; s/\*\*:$//' | tr '\n' '|')"
  [ "$n" = "$AC_ITEMS" ] || echo "감사 호출 항목 목록 [$n]"
  for p in "${AC_EMPTY[@]}"; do
    printf '%s\n' "$sec" | grep -xF -- "$p" > /dev/null || echo "감사 호출 절에 값이 빈 [$p] 행 없음"
  done
  l="$(printf '%s\n' "$sec" | awk -v h="$AC_EXAMPLE_HEAD" 'index($0, h) == 1')"
  [ "$(printf '%s\n' "$l" | grep -c .)" -eq 1 ] || { echo '감사 호출 절의 예시 줄이 1개가 아님'; return; }
  l="$(printf '%s\n' "$sec" | awk -v h="$AC_EXAMPLE_HEAD" '/<!--/ { c = 1 } c && index($0, h) == 1 { print } /-->/ { c = 0 }')"
  [ -n "$l" ] || { echo '감사 호출 예시 줄이 주석 밖에 있음'; return; }
  [ "$l" = "$AC_EXAMPLE" ] || echo "감사 호출 예시 줄이 D15의 명령과 다름 [$l]"
}

# assert_audit_call <설명> <pass|fail> <파일> → 실제 템플릿 통과, 변형 사본 격추
assert_audit_call() {
  local out
  out="$(audit_call_violations "$3")"
  case "$2" in
    pass) if [ -z "$out" ]; then ok "$1 (위반 0건)"; else ng "$1 (기대 0건, 실제 [$(printf '%s' "$out" | tr '\n' ' ')])"; fi ;;
    fail) if cmp -s "$AC_TPL" "$3"; then ng "$1 (변형이 원본과 같음)"
          elif [ -n "$out" ]; then ok "$1 (위반 검출)"; else ng "$1 (기대 >0건, 실제 0건)"; fi ;;
  esac
}

ACV="$TMP/audit-call"; mkdir -p "$ACV"
# 절 하나(제목부터 다음 `## ` 전까지)를 지우거나 다른 자리로 옮긴 사본
ac_cut() { awk -v h="$2" '$0 == h { s = 1; next } s && /^## / { s = 0 } !s' "$1"; }
ac_block() { awk -v h="$2" '$0 == h { s = 1 } s && /^## / && $0 != h { exit } s' "$1"; }
ac_cut "$AC_TPL" '## 감사 호출' > "$ACV/no-section.md"
{ ac_cut "$AC_TPL" '## 감사 호출'; echo; ac_block "$AC_TPL" '## 감사 호출'; } > "$ACV/after-device.md"
ac_cut "$AC_TPL" '## 감사 호출' | B="$(ac_block "$AC_TPL" '## 감사 호출')" awk '$0 == "## 실행 셸" { print ENVIRON["B"] } { print }' > "$ACV/before-shell.md"
ac_cut "$AC_TPL" '## 로컬 서버' > "$ACV/no-local-server.md"
sed 's/^- \*\*호출 명령\*\*:$/- **호출 명령**: `my-audit '"'"'<호출 문장>'"'"'`/' "$AC_TPL" > "$ACV/filled.md"
awk '!/^- \*\*시간 제한\*\*:$/' "$AC_TPL" > "$ACV/no-timeout.md"
awk '{ print } /^- \*\*시간 제한\*\*:$/ { print "- **도구 이름**:" }' "$AC_TPL" > "$ACV/extra-item.md"
sed "s/ -c 'approval_policy=\"never\"'//" "$AC_TPL" > "$ACV/no-approval.md"
sed 's| < /dev/null||' "$AC_TPL" > "$ACV/no-stdin.md"
sed "s|'<호출 문장>'|<호출 문장>|" "$AC_TPL" > "$ACV/no-quote.md"
awk -v h="$AC_EXAMPLE_HEAD" 'index($0, h) != 1' "$AC_TPL" > "$ACV/no-example.md"
# 예시 명령의 도구·옵션을 바꾸거나 뺀 사본과 예시 줄을 그 주석이 끝난 뒤로 옮긴 사본(최종 1차 F-6)
sed 's/`codex exec /`echo /' "$AC_TPL" > "$ACV/other-tool.md"
sed 's/ -C <repo 루트>//' "$AC_TPL" > "$ACV/no-workdir.md"
sed 's/ -s workspace-write//' "$AC_TPL" > "$ACV/no-sandbox.md"
sed 's/ -c sandbox_workspace_write\.network_access=true//' "$AC_TPL" > "$ACV/no-network.md"
sed 's/ -o <파일>//' "$AC_TPL" > "$ACV/no-output.md"
awk -v h="$AC_EXAMPLE_HEAD" 'index($0, h) == 1 { l = $0; next } { print } l != "" && $0 == "-->" { print ""; print l; l = "" }' "$AC_TPL" > "$ACV/outside-comment.md"

assert_audit_call '감사 호출 절: 실제 템플릿 통과' pass "$AC_TPL"
assert_audit_call '감사 호출 절: 절 삭제 격추' fail "$ACV/no-section.md"
assert_audit_call '감사 호출 절: 기기 확인 뒤 이동 격추' fail "$ACV/after-device.md"
assert_audit_call '감사 호출 절: 실행 셸 앞 이동 격추' fail "$ACV/before-shell.md"
assert_audit_call '감사 호출 절: 로컬 서버 절 삭제 격추' fail "$ACV/no-local-server.md"
assert_audit_call '감사 호출 절: 호출 명령 값 채움 격추' fail "$ACV/filled.md"
assert_audit_call '감사 호출 절: 시간 제한 항목 삭제 격추' fail "$ACV/no-timeout.md"
assert_audit_call '감사 호출 절: 목록 밖 항목 추가 격추' fail "$ACV/extra-item.md"
assert_audit_call '감사 호출 절: 예시의 승인 요청 끄는 옵션 삭제 격추' fail "$ACV/no-approval.md"
assert_audit_call '감사 호출 절: 예시의 표준 입력 닫기 삭제 격추' fail "$ACV/no-stdin.md"
assert_audit_call '감사 호출 절: 예시 자리표시자의 작은따옴표 삭제 격추' fail "$ACV/no-quote.md"
assert_audit_call '감사 호출 절: 예시 줄 삭제 격추' fail "$ACV/no-example.md"
assert_audit_call '감사 호출 절: 예시의 실행 도구를 echo로 바꿈 격추' fail "$ACV/other-tool.md"
assert_audit_call '감사 호출 절: 예시의 작업 디렉토리 옵션 삭제 격추' fail "$ACV/no-workdir.md"
assert_audit_call '감사 호출 절: 예시의 샌드박스 옵션 삭제 격추' fail "$ACV/no-sandbox.md"
assert_audit_call '감사 호출 절: 예시의 네트워크 설정 삭제 격추' fail "$ACV/no-network.md"
assert_audit_call '감사 호출 절: 예시의 출력 옵션 삭제 격추' fail "$ACV/no-output.md"
assert_audit_call '감사 호출 절: 예시 줄을 주석 밖으로 이동 격추' fail "$ACV/outside-comment.md"

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
