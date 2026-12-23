#!/usr/bin/env bash
#
# git-pr 회귀 테스트 러너 (git 외 외부 의존성 없음, ADR 0001).
#
# validate-title.sh 의 기대값은 SKILL.md "PR 제목" 예시 블록에서 추출한다 — 문서가 SSoT 이고
# 스크립트가 그것을 옮긴 사본이므로, 한쪽만 바뀌면 여기서 드리프트가 잡힌다.
# verify-submit.sh 는 임시 저장소를 만들어 실제 git 동작으로 검증한다.
# check-ledger-links.sh 는 임시 `.ai` 트리를 만들어 끊긴 원장 링크 판정을 검증한다.
#
# 모두 통과하면 exit 0, 하나라도 실패하면 exit 1.

set -o pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="$HERE/../SKILL.md"
TITLE="$HERE/../scripts/validate-title.sh"
SUBMIT="$HERE/../scripts/verify-submit.sh"
LEDGER="$HERE/../scripts/check-ledger-links.sh"

pass=0
fail=0

ok() { echo "ok     - $1"; pass=$((pass + 1)); }
ng() { echo "NOT OK - $1"; fail=$((fail + 1)); }

for s in "$TITLE" "$SUBMIT" "$LEDGER"; do
  [ -x "$s" ] || { echo "NOT OK - 헬퍼 실행 권한 없음 — $s"; exit 1; }
done

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --- SKILL.md 예시 블록이 그대로 통과한다 --------------------------------------
#
# "## PR 제목" 아래 배포 유형 소절의 코드 블록에서 주석·빈 줄을 뺀 제목 줄만 모은다.
# 소절 앞 첫 코드 블록은 형식 정의(`<type>(<scope>): …`)라 예시가 아니므로 수집 대상이 아니다.

titles() {
  awk '
    /^## PR 제목$/ { p = 1; next }
    p && /^### / { s = 1; next }
    s && /^## / { exit }
    s && /^```/ { b = !b; next }
    s && b && $0 !~ /^#/ && NF { print }
  ' "$SKILL"
}

t_count=0
while IFS= read -r line; do
  [ -n "$line" ] || continue
  if "$TITLE" --title "$line" >/dev/null 2>&1; then
    ok "SKILL.md 예시 통과: $line"
  else
    ng "SKILL.md 예시 통과: $line — 문서 예시가 헬퍼 규격을 벗어납니다"
  fi
  t_count=$((t_count + 1))
done <<EOF
$(titles)
EOF
[ "$t_count" -ge 5 ] && ok "예시: ${t_count}건 대조" || ng "예시: ${t_count}건만 추출(기대 5건 이상)"
# 다른 저장소 이슈 예시 (issue #162): 문서 예시가 `<소유자>/<저장소>#<숫자>` 토큰을 1건 이상 보여야 헬퍼 규격과의 어긋남이 여기서 잡힌다.
x_count=$(titles | grep -cE '[( ][A-Za-z0-9_-]+/[A-Za-z0-9._-]+#[0-9]+[,)]')
[ "$x_count" -ge 1 ] && ok "예시: 다른 저장소 이슈 ${x_count}건" || ng "예시: 다른 저장소 이슈 예시 없음(기대 1건 이상)"

# --- 제목 규격 ----------------------------------------------------------------

assert_title_ok() {
  local desc="$1"; shift
  if "$TITLE" "$@" >/dev/null 2>&1; then ok "$desc"; else ng "$desc — 통과 기대, 실제 거부"; fi
}

assert_title_ng() {
  local desc="$1"; shift
  "$TITLE" "$@" >/dev/null 2>&1
  case "$?" in
    1) ok "$desc" ;;
    *) ng "$desc — exit 1 기대, 실제 $?" ;;
  esac
}

assert_title_ok '적용 범위 + 단일 이슈'  --title 'feat(order): 주문 생성 API 성능 개선 (#123)'
assert_title_ok '적용 범위 없음'         --title 'feat: 3월 1차 배포 (#123, #124)'
assert_title_ok '파괴적 변경 표시'        --title 'feat(api)!: 응답 구조 변경 (#123)'
assert_title_ok '이슈 3개 나열'          --title 'chore: 배포 (#1, #22, #333)'

assert_title_ng '이슈 번호 없음'          --title 'feat(order): 주문 생성 API 성능 개선'
assert_title_ng '괄호 없는 이슈 번호'      --title 'feat(order): 주문 생성 API 성능 개선 #123'
assert_title_ng '이슈 번호가 말미가 아님'  --title 'feat(order): (#123) 주문 생성 API 성능 개선'
assert_title_ng '쉼표 뒤 공백 없음'        --title 'feat: 배포 (#123,#124)'
assert_title_ng '허용되지 않은 타입'       --title 'build: 배포 (#123)'
assert_title_ng '콜론 없음'               --title 'feat 주문 생성 API 성능 개선 (#123)'
assert_title_ng '제목 설명 없음'           --title 'feat: (#123)'
assert_title_ng '빈 제목'                 --title ''

# 다른 저장소 이슈 (issue #162): 토큰은 `#<숫자>` 또는 `<소유자>/<저장소>#<숫자>`. 호스트·URL·저장소 없는 소유자는 거부한다.
assert_title_ok '다른 저장소 이슈 단독'          --title 'feat(order): 주문 연동 (acme/orders#42)'
assert_title_ok '같은 저장소 뒤 다른 저장소 이슈'  --title 'feat: 4월 1차 배포 (#123, acme/orders#42)'
assert_title_ok '다른 저장소 뒤 같은 저장소 이슈'  --title 'feat: 4월 1차 배포 (acme/orders#42, #123)'
assert_title_ok '소유자 이름의 _'                --title 'feat: 주문 연동 (alice_acme/orders#42)'
assert_title_ok '같은 저장소 뒤 소유자 이름의 _'   --title 'feat: 4월 1차 배포 (#123, alice_acme/orders#42)'
assert_title_ok '저장소 이름의 . _ -'            --title 'fix: 연동 수정 (my-org/my.repo_v2-x#7)'
assert_title_ng '저장소 없는 소유자'             --title 'feat: 주문 연동 (acme#42)'
assert_title_ng '다른 저장소 이슈 번호 없음'      --title 'feat: 주문 연동 (acme/orders#)'
assert_title_ng '다른 저장소 이슈 # 없음'        --title 'feat: 주문 연동 (acme/orders/42)'
assert_title_ng '이슈 URL'                     --title 'feat: 주문 연동 (https://github.com/acme/orders/issues/42)'
assert_title_ng '호스트 포함'                   --title 'feat: 주문 연동 (github.com/acme/orders#42)'
assert_title_ng '다른 저장소 쉼표 뒤 공백 없음'   --title 'feat: 주문 연동 (acme/orders#42,#43)'
assert_title_ng '다른 저장소 이슈만 있고 설명 없음' --title 'feat: (acme/orders#42)'

printf '%s\n' 'feat(order): 주문 생성 API 성능 개선 (#123)' > "$TMP/title.md"
assert_title_ok '파일 모드'               "$TMP/title.md"

# 말미 개행이 없는 파일도 같은 한 줄이다.
printf '%s' 'feat: 개행 없는 제목 (#123)' > "$TMP/title-nonl.md"
assert_title_ok '파일 모드: 말미 개행 없음' "$TMP/title-nonl.md"

# 5차 audit F-4 반례: 검증은 첫 줄, 제출은 `cat` 전체라 둘째 줄이 검증을 건너뛴다.
printf '%s\n%s\n' 'feat: 정상 제목 (#123)' '승인되지 않은 둘째 줄' > "$TMP/title-multi.md"
assert_title_ng '파일 모드: 여러 줄 제목(5차 audit F-4 반례)' "$TMP/title-multi.md"
assert_title_ng '인자 모드: 여러 줄 제목(5차 audit F-4 반례)' \
  --title "$(printf '%s\n%s' 'feat: 정상 제목 (#123)' '승인되지 않은 둘째 줄')"
multi_out="$("$TITLE" "$TMP/title-multi.md" 2>&1)"
printf '%s\n' "$multi_out" | grep -q '여러 줄입니다' \
  && ok '여러 줄 제목: 사유 출력' \
  || ng "여러 줄 제목: 사유가 출력되지 않음 — [$multi_out]"

# CR 이 섞인 제목 — 화면에는 한 줄로 보이나 제출 문자열에는 그대로 실린다.
assert_title_ng '인자 모드: CR 포함' --title "$(printf 'feat: 제목\r 뒷부분 (#123)')"

assert_title_usage() {
  local desc="$1"; shift
  "$TITLE" "$@" >/dev/null 2>&1
  case "$?" in
    2) ok "사용오류(제목): $desc (exit 2)" ;;
    *) ng "사용오류(제목): $desc — exit 2 기대, 실제 $?" ;;
  esac
}

assert_title_usage '인자 없음'
assert_title_usage '읽을 수 없는 파일'  "$TMP/absent.md"
assert_title_usage '모드 혼용'         --title 'feat: x (#1)' "$TMP/title.md"
assert_title_usage '알 수 없는 옵션'    --strict --title 'feat: x (#1)'

# 사용법 출력 (issue #162): 머리 주석 전체를 내고 주석 밖 코드 행을 내지 않는다.
help_out="$("$TITLE" --help 2>&1)"; help_rc=$?
[ "$help_rc" -eq 0 ] && ok '제목 헬퍼 사용법: 종료 코드 0' || ng "제목 헬퍼 사용법: 종료 코드 0 기대, 실제 $help_rc"
printf '%s\n' "$help_out" | grep -q '^종료 코드: ' \
  && ok '제목 헬퍼 사용법: 종료 코드 설명 행 출력' || ng "제목 헬퍼 사용법: '종료 코드: ' 행 없음"
printf '%s\n' "$help_out" | grep -qE '^(set -o pipefail|usage\(\)|TYPES=|ISSUES=)' \
  && ng '제목 헬퍼 사용법: 주석 밖 코드 행 출력' || ok '제목 헬퍼 사용법: 주석 밖 코드 행 없음'

# --- 원격 URL 정규화 -----------------------------------------------------------

# assert_normalize <기대> <URL>
assert_normalize() {
  local want="$1" url="$2" got
  got="$("$SUBMIT" --normalize "$url" 2>&1)"
  if [ "$got" = "$want" ]; then ok "정규화: $url → $want"; else ng "정규화: $url 기대 [$want], 실제 [$got]"; fi
}

assert_normalize 'github.com/owner/repo' 'https://github.com/owner/repo.git'
assert_normalize 'github.com/owner/repo' 'https://github.com/owner/repo'
assert_normalize 'github.com/owner/repo' 'https://user@github.com/owner/repo.git'
assert_normalize 'github.com/owner/repo' 'git@github.com:owner/repo.git'
assert_normalize 'github.com/owner/repo' 'ssh://git@github.com/owner/repo.git'
assert_normalize 'example.com/owner/repo' 'ssh://git@example.com:2222/owner/repo.git'
assert_normalize 'example.com/group/sub/repo' 'https://example.com/group/sub/repo.git'
assert_normalize 'github.com/owner/repo' 'https://github.com/owner/repo/'

# 대소문자가 다른 저장소는 같다고 판정하지 않는다 — 안전 측(제출 중단)으로 남긴다.
a="$("$SUBMIT" --normalize 'https://github.com/Owner/Repo.git')"
b="$("$SUBMIT" --normalize 'https://github.com/owner/repo.git')"
[ "$a" != "$b" ] && ok "정규화: 대소문자 차이를 동일로 뭉개지 않음" || ng "정규화: 대소문자 차이가 사라짐"

# 정규화 실패는 exit 1 (사용오류가 아니라 판정 결과다)
"$SUBMIT" --normalize 'not-a-url' >/dev/null 2>&1
[ $? -eq 1 ] && ok "정규화: 파싱 불가 URL → exit 1" || ng "정규화: 파싱 불가 URL — exit 1 기대"

"$SUBMIT" --normalize 'https://github.com/owner' >/dev/null 2>&1
[ $? -eq 1 ] && ok "정규화: 소유자만 있는 경로 → exit 1" || ng "정규화: 소유자만 있는 경로 — exit 1 기대"

"$SUBMIT" --normalize 'https://github.com/owner/repo' --branch main >/dev/null 2>&1
[ $? -eq 2 ] && ok "사용오류: --normalize 모드 혼용 (exit 2)" || ng "사용오류: --normalize 모드 혼용 — exit 2 기대"

# --- head 대조 (임시 저장소) ---------------------------------------------------

if ! command -v git >/dev/null 2>&1; then
  ng "head 대조: git 을 찾을 수 없어 검사를 수행하지 못했습니다"
  echo "-----"; echo "passed: $pass, failed: $fail"; exit 1
fi

git init -q --bare "$TMP/origin.git"
git init -q "$TMP/work"
(
  cd "$TMP/work" || exit 1
  git config user.email 'test@example.com'
  git config user.name 'test'
  git config commit.gpgsign false
  echo a > a.txt
  git add a.txt
  git commit -q -m 'init'
  git branch -M main
  git remote add origin "$TMP/origin.git"
  git push -q origin main
  git checkout -q -b feature/main
  echo b > b.txt
  git add b.txt
  git commit -q -m 'second'
  git push -q origin feature/main
) >/dev/null 2>&1 || { ng "head 대조: 임시 저장소 준비 실패"; echo "-----"; echo "passed: $pass, failed: $fail"; exit 1; }

cd "$TMP/work" || exit 1
main_sha="$(git rev-parse refs/heads/main)"
feat_sha="$(git rev-parse refs/heads/feature/main)"
other_sha="$feat_sha"

# 전제 확인: 짧은 이름으로 조회하면 tail 패턴이 두 브랜치에 걸린다.
# 헬퍼가 완전 ref 를 강제하는 이유가 유효한지 여기서 회귀 검증한다.
short_lines="$(git ls-remote --heads origin main | grep -c .)"
[ "$short_lines" -eq 2 ] \
  && ok "전제: 짧은 이름 'main' 조회는 ${short_lines}행(refs/heads/feature/main 포함)" \
  || ng "전제: 짧은 이름 조회가 ${short_lines}행 — tail 패턴 가정이 깨졌습니다"

full_lines="$(git ls-remote --heads origin refs/heads/main | grep -c .)"
[ "$full_lines" -eq 1 ] && ok "전제: 완전 ref 조회는 1행" || ng "전제: 완전 ref 조회가 ${full_lines}행"

assert_submit_ok() {
  local desc="$1"; shift
  if "$SUBMIT" "$@" >/dev/null 2>&1; then ok "$desc"; else ng "$desc — 통과 기대, 실제 거부"; fi
}

assert_submit_ng() {
  local desc="$1"; shift
  "$SUBMIT" "$@" >/dev/null 2>&1
  case "$?" in
    1) ok "$desc" ;;
    *) ng "$desc — exit 1 기대, 실제 $?" ;;
  esac
}

assert_submit_ok '로컬 head 일치'         --branch main --expect "$main_sha"
assert_submit_ok '로컬 head 축약 SHA'      --branch main --expect "${main_sha:0:8}"
assert_submit_ng '로컬 head 불일치'        --branch main --expect "$other_sha"
assert_submit_ng '로컬 브랜치 없음'        --branch absent --expect "$main_sha"

assert_submit_ok '원격 head 일치'          --remote origin --branch main --expect "$main_sha"
assert_submit_ok '원격 head 슬래시 브랜치'  --remote origin --branch feature/main --expect "$feat_sha"
assert_submit_ng '원격 head 불일치'        --remote origin --branch main --expect "$other_sha"
assert_submit_ng '원격 브랜치 없음'        --remote origin --branch absent --expect "$main_sha"
assert_submit_ng '원격 조회 실패'          --remote nosuch --branch main --expect "$main_sha"

# 로컬이 앞선 상태에서 원격 대조가 통과하지 않아야 한다 — 낡은 커밋으로 PR 이 만들어지는 경로다.
echo c > c.txt
git add c.txt
git commit -q -m 'third'
ahead_sha="$(git rev-parse refs/heads/feature/main)"
assert_submit_ok '로컬 head 갱신 반영'      --branch feature/main --expect "$ahead_sha"
assert_submit_ng '원격이 로컬보다 뒤처짐'    --remote origin --branch feature/main --expect "$ahead_sha"

assert_submit_usage() {
  local desc="$1"; shift
  "$SUBMIT" "$@" >/dev/null 2>&1
  case "$?" in
    2) ok "사용오류(제출): $desc (exit 2)" ;;
    *) ng "사용오류(제출): $desc — exit 2 기대, 실제 $?" ;;
  esac
}

assert_submit_usage '인자 없음'
assert_submit_usage '--expect 누락'      --branch main
assert_submit_usage '--branch 누락'      --expect "$main_sha"
assert_submit_usage 'SHA 형식 아님'      --branch main --expect 'not-a-sha'
assert_submit_usage 'SHA 너무 짧음'      --branch main --expect 'abc123'
assert_submit_usage '알 수 없는 인자'     --branch main --expect "$main_sha" --force
assert_submit_usage '--branch 값 누락'    --branch

# --- 자격 증명 비노출 (issue #161) ---------------------------------------------------
#
# 정규화에 실패한 URL 과 알 수 없는 인자는 원문 대신 종류·위치와 기대 형식만 적어야 한다.
# 자격 증명 자리에 러너 고유 문자열을 넣고, 표준 출력과 표준 오류를 합친 출력에 그 문자열이 0회인지 본다.
# 경로가 한 단계뿐인 URL 은 `소유자/저장소` 2단을 못 채워 정규화에 실패한다.

CRED='s3cr3t-token-161'
CRED_URL="https://user:${CRED}@github.com/owner"
FMT='(기대 형식: https://호스트/소유자/저장소, ssh://…, git@호스트:소유자/저장소)'

# assert_no_cred <설명> <기대 종료 코드> <기대 행(빈 값이면 행 검사 생략)> <명령...>
assert_no_cred() {
  local desc="$1" want_rc="$2" want_line="$3" out rc
  shift 3
  out="$("$@" 2>&1)"; rc=$?
  if [ "$rc" -ne "$want_rc" ]; then
    ng "$desc — exit $want_rc 기대, 실제 $rc"
  elif printf '%s\n' "$out" | grep -F "$CRED" >/dev/null; then
    ng "$desc — 출력에 자격 증명이 나옴"
  elif [ -n "$want_line" ] && ! printf '%s\n' "$out" | grep -qxF -- "$want_line"; then
    ng "$desc — 기대 행 [$want_line] 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  else
    ok "$desc"
  fi
}

assert_no_cred '비노출: --normalize 입력 정규화 실패' 1 "위반: --normalize 입력을 정규화할 수 없습니다 $FMT" \
  "$SUBMIT" --normalize "$CRED_URL"
assert_no_cred '비노출: 알 수 없는 인자(URL)는 위치만 적음' 2 'error: 알 수 없는 인자가 3번째에 있습니다 (값은 적지 않습니다)' \
  "$SUBMIT" --branch main "$CRED_URL"
assert_no_cred '비노출: 옵션 이름 형식이 아닌 --x=값 인자는 위치만 적음' 2 'error: 알 수 없는 인자가 1번째에 있습니다 (값은 적지 않습니다)' \
  "$SUBMIT" "--token=$CRED" --branch main
assert_no_cred '알 수 없는 옵션 이름은 이름을 적음' 2 'error: 알 수 없는 옵션입니다 — --force' \
  "$SUBMIT" --branch main --expect "$main_sha" --force

# --help 는 머리 주석의 마지막 행(종료 코드 설명)까지 내고 주석 밖의 코드 행은 내지 않는다.
help_out="$("$SUBMIT" --help 2>&1)"
printf '%s\n' "$help_out" | grep -q '^종료 코드: ' \
  && ok "--help: 종료 코드 설명 행까지 출력" \
  || ng "--help: 종료 코드 설명 행이 없음"
printf '%s\n' "$help_out" | grep -qF 'set -o pipefail' \
  && ng "--help: 주석 밖의 'set -o pipefail' 행까지 출력" \
  || ok "--help: 주석 밖의 코드 행은 출력하지 않음"

# --- 원격 URL 대조 (issue #161) ------------------------------------------------------
#
# `--remote <원격> --repo <호스트/소유자/저장소>` 는 push 전에 fetch URL 과 push URL 전부를 승인한 대상 저장소와 대조한다.
# `git push` 는 push URL 전부로 나가므로 push URL 이 정확히 1개이고 그 정규화 결과가 대상과 같아야 통과한다.
# 이 모드는 URL 설정만 읽고 원격에 접속하지 않으므로 https 원격을 그대로 써도 네트워크를 타지 않는다.

TARGET='github.com/owner/repo'

# assert_repo <설명> <기대 종료 코드> <기대 행(0 이면 무출력 확인, 빈 값이면 행 검사 생략)> <인자...>
assert_repo() {
  local desc="$1" want_rc="$2" want_line="$3" out rc
  shift 3
  out="$("$SUBMIT" "$@" 2>&1)"; rc=$?
  if [ "$rc" -ne "$want_rc" ]; then
    ng "원격 URL 대조: $desc — exit $want_rc 기대, 실제 $rc ($(printf '%s' "$out" | tr '\n' ' '))"
  elif [ "$want_rc" -eq 0 ] && [ -n "$out" ]; then
    ng "원격 URL 대조: $desc — 무출력 기대, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  elif [ -n "$want_line" ] && ! printf '%s\n' "$out" | grep -qxF -- "$want_line"; then
    ng "원격 URL 대조: $desc — 기대 행 [$want_line] 없음, 실제: $(printf '%s' "$out" | tr '\n' ' ')"
  else
    ok "원격 URL 대조: $desc"
  fi
}

git remote add same 'https://github.com/owner/repo.git'
assert_repo 'fetch·push URL 이 대상과 같고 push URL 1개면 통과' 0 '' --remote same --repo "$TARGET"

git remote add twopush 'https://github.com/owner/repo.git'
git remote set-url --push --add twopush 'https://github.com/owner/repo.git'
git remote set-url --push --add twopush 'git@github.com:owner/repo.git'
assert_repo 'push URL 2개는 같은 저장소여도 거부' 1 '위반: push URL 이 2개입니다 — 정확히 1개일 때만 진행합니다' \
  --remote twopush --repo "$TARGET"

git remote add otherpush 'https://github.com/owner/repo.git'
git remote set-url --push otherpush 'https://github.com/owner/other.git'
assert_repo '다른 저장소 push URL 거부' 1 "위반: push URL 이 승인한 대상 저장소와 다릅니다 — 승인 [$TARGET] 실제 [github.com/owner/other]" \
  --remote otherpush --repo "$TARGET"

git remote add otherfetch 'https://github.com/owner/other.git'
git remote set-url --push otherfetch 'https://github.com/owner/repo.git'
assert_repo '다른 저장소 fetch URL 거부' 1 "위반: fetch URL 이 승인한 대상 저장소와 다릅니다 — 승인 [$TARGET] 실제 [github.com/owner/other]" \
  --remote otherfetch --repo "$TARGET"

assert_repo '없는 원격 거부' 1 '위반: 원격을 찾을 수 없습니다 — nosuch' --remote nosuch --repo "$TARGET"

git remote add credfetch "$CRED_URL"
git remote set-url --push credfetch 'https://github.com/owner/repo.git'
assert_no_cred '비노출: 원격 URL 대조의 fetch URL 정규화 실패' 1 "위반: fetch URL 을 정규화할 수 없습니다 $FMT" \
  "$SUBMIT" --remote credfetch --repo "$TARGET"

git remote add credpush 'https://github.com/owner/repo.git'
git remote set-url --push credpush "$CRED_URL"
assert_no_cred '비노출: 원격 URL 대조의 push URL 정규화 실패' 1 "위반: push URL 을 정규화할 수 없습니다 $FMT" \
  "$SUBMIT" --remote credpush --repo "$TARGET"

assert_repo '사용오류: --branch 와 함께 씀'    2 '' --remote same --repo "$TARGET" --branch main
assert_repo '사용오류: --expect 와 함께 씀'    2 '' --remote same --repo "$TARGET" --expect "$main_sha"
assert_repo '사용오류: --normalize 와 함께 씀' 2 '' --repo "$TARGET" --normalize 'https://github.com/owner/repo.git'
assert_repo '사용오류: --remote 누락'          2 '' --repo "$TARGET"
assert_repo '사용오류: 빈 --remote'            2 '' --remote '' --repo "$TARGET"
assert_repo '사용오류: 빈 --repo'              2 '' --remote same --repo ''

# git 부재는 사용오류(종료 코드 2)다 (spec D9, 최종 감사 1차 F-2). 검사가 빠지면 `git remote get-url` 이 실패해
# `원격을 찾을 수 없습니다` 위반(종료 코드 1)으로 떨어진다. 빈 디렉토리만 든 PATH 로 git 을 숨긴다.
# 헬퍼 shebang 이 env 로 bash 를 찾으므로 $BASH 절대 경로로 부른다. 헬퍼는 git 확인 전까지 셸 내장 명령만 쓴다.
mkdir -p "$TMP/empty-path"
nogit_err="$(PATH="$TMP/empty-path" "$BASH" "$SUBMIT" --remote same --repo "$TARGET" 2>&1 >/dev/null)"; nogit_rc=$?
if [ "$nogit_rc" -eq 2 ] && printf '%s\n' "$nogit_err" | grep -qxF 'error: git 을 찾을 수 없습니다'; then
  ok "원격 URL 대조: 사용오류: git 부재"
else
  ng "원격 URL 대조: 사용오류: git 부재 — exit 2 와 [error: git 을 찾을 수 없습니다] 기대, 실제 $nogit_rc ($(printf '%s' "$nogit_err" | tr '\n' ' '))"
fi

# --help 는 새 모드의 사용법 행과 종료 코드 설명 행을 모두 담는다.
help_out="$("$SUBMIT" --help 2>&1)"
printf '%s\n' "$help_out" | grep -qF 'verify-submit.sh --remote <원격> --repo <호스트/소유자/저장소>' \
  && ok "--help: 원격 URL 대조 모드 사용법 행 출력" \
  || ng "--help: 원격 URL 대조 모드 사용법 행이 없음"
printf '%s\n' "$help_out" | grep -q '^종료 코드: ' \
  && ok "--help: 원격 URL 대조 추가 뒤에도 종료 코드 설명 행까지 출력" \
  || ng "--help: 원격 URL 대조 추가 뒤 종료 코드 설명 행이 없음"

# --- SKILL.md 4단계 push 전 확인 (issue #161) ----------------------------------------
#
# 4단계 생성 전 확인 코드 블록은 push 전에 원격 URL 대조를 하고, 원장 해소 기재 push 도 같은 대조를 가리켜야 한다.
# 코드 블록은 명령 줄(주석·빈 줄 제외)의 종류와 순서를 전수로 본다. 줄이 더해지거나 순서가 바뀌면 실패한다.

# step4 — "### 4. PR 생성" 부터 다음 `### `·`## ` 제목 직전까지
step4() {
  awk '/^### 4\. PR 생성$/ { p = 1; print; next } p && /^##+ / { exit } p { print }' "$SKILL"
}

# step4_first_block — 4단계 첫 bash 코드 블록의 명령 줄(앞 공백 제거, 주석·빈 줄 제외)
step4_first_block() {
  step4 | awk '
    !b && /^[[:space:]]*```bash[[:space:]]*$/ { b = 1; next }
    b && /^[[:space:]]*```[[:space:]]*$/ { exit }
    b { sub(/^[[:space:]]+/, ""); if ($0 != "" && $0 !~ /^#/) print }
  '
}

block="$(step4_first_block)"
# 종류는 줄 끝 ` &&` 를 떼고 가린다. 줄 끝 `&&` 는 아래에서 따로 본다.
kinds="$(printf '%s\n' "$block" | awk '
  { sub(/[[:space:]]+&&$/, "") }
  /^verify='\''<skill 디렉토리>\/scripts\/verify-submit\.sh'\''$/ { print "경로"; next }
  /^"\$verify" --remote '\''<승인한 원격>'\'' --repo / { print "원격URL"; next }
  /^"\$verify" --branch / { print "로컬head"; next }
  /^git push -u / { print "push"; next }
  /^"\$verify" --remote .* --branch / { print "원격head"; next }
  NF { print "기타" }
')"
want_kinds="$(printf '%s\n' 경로 원격URL 로컬head push 원격head)"
[ "$kinds" = "$want_kinds" ] \
  && ok "SKILL.md 4단계: 생성 전 확인 블록이 경로 → 원격 URL 대조 → 로컬 head → push → 원격 head 5줄" \
  || ng "SKILL.md 4단계: 생성 전 확인 블록 명령 줄 [$(printf '%s' "$kinds" | tr '\n' ' ')] — 기대 [$(printf '%s' "$want_kinds" | tr '\n' ' ')]"

# 앞 확인이 실패하면 뒤 명령을 실행하지 않도록 네 명령을 줄 끝 `&&` 로 잇는다 (최종 감사 1차 F-1).
# 경로 설정 줄 다음의 새 모드·로컬 head·push 줄은 `&&` 로 끝나고, 체인의 끝인 원격 head 줄은 `&&` 로 끝나지 않는다.
ends="$(printf '%s\n' "$block" | awk 'NR > 1 { print (/[[:space:]]&&$/ ? "&&" : "끝") }')"
want_ends="$(printf '%s\n' '&&' '&&' '&&' 끝)"
[ "$ends" = "$want_ends" ] \
  && ok "SKILL.md 4단계: 원격 URL 대조·로컬 head·push 줄은 && 로 끝나고 원격 head 줄은 체인의 끝" \
  || ng "SKILL.md 4단계: 생성 전 확인 블록 줄 끝 [$(printf '%s' "$ends" | tr '\n' ' ')] — 기대 [$(printf '%s' "$want_ends" | tr '\n' ' ')]"

n_old="$(step4 | grep -cF -- '--normalize "$(git remote get-url')"
[ "$n_old" -eq 0 ] \
  && ok "SKILL.md 4단계: fetch URL 만 보는 --normalize 재확인 0건" \
  || ng "SKILL.md 4단계: --normalize \"\$(git remote get-url 줄이 ${n_old}건 남음"

item5="$(step4 | grep -E '^  5\. 커밋과 push는 ')"
if [ "$(printf '%s\n' "$item5" | grep -c .)" -ne 1 ]; then
  ng "SKILL.md 4단계: 원장 해소 기재 5번 항목을 1행으로 찾지 못함"
elif printf '%s\n' "$item5" | grep -qF -- "--remote '<승인한 원격>' --repo" \
  && ! printf '%s\n' "$item5" | grep -qF -- '--normalize'; then
  ok "SKILL.md 4단계: 원장 해소 기재 push 전 확인이 원격 URL 대조를 가리킴"
else
  ng "SKILL.md 4단계: 원장 해소 기재 push 전 확인이 원격 URL 대조를 가리키지 않음"
fi

# --- SKILL.md 4단계 블록 실행 (issue #161) -------------------------------------------
#
# 생성 전 확인 블록을 붙여 넣어 한 번에 실행해도 앞 확인이 실패하면 push 와 뒤 확인이 실행되지 않아야 한다 (최종 감사 1차 F-1).
# 블록을 실제로 실행한다. 바꾸는 자리표시자는 `<skill 디렉토리>` 하나뿐이고, 나머지 자리표시자는 작은따옴표 안이라 인자로 그대로 넘어간다.
# 가짜 헬퍼는 인자로 모드를 가려 호출을 기록하고 FAKE_FAIL 로 정한 모드에서만 종료 코드 1 을 낸다.
# 가짜 git 은 push 호출을 기록하고 종료 코드 0 을 낸다. 블록은 `set -e` 없이 bash 로 실행한다.

# step4_first_block_raw — 4단계 첫 bash 코드 블록 전체(주석·빈 줄 포함, 목록 들여쓰기 2칸 제거)
step4_first_block_raw() {
  step4 | awk '
    !b && /^[[:space:]]*```bash[[:space:]]*$/ { b = 1; next }
    b && /^[[:space:]]*```[[:space:]]*$/ { exit }
    b { sub(/^  /, ""); print }
  '
}

SB="$TMP/step4-block"
mkdir -p "$SB/skill/scripts" "$SB/bin"
cat > "$SB/skill/scripts/verify-submit.sh" <<'EOF'
#!/usr/bin/env bash
has() { local a; for a in "${@:2}"; do [ "$a" = "$1" ] && return 0; done; return 1; }
if has --repo "$@"; then mode=원격URL
elif has --remote "$@" && has --branch "$@"; then mode=원격head
elif has --branch "$@"; then mode=로컬head
else mode=기타
fi
echo "$mode" >> "$STEP4_LOG"
[ "$mode" = "${FAKE_FAIL:-}" ] && exit 1
exit 0
EOF
cat > "$SB/bin/git" <<'EOF'
#!/usr/bin/env bash
[ "${1:-}" = push ] && echo push >> "$STEP4_LOG"
exit 0
EOF
chmod +x "$SB/skill/scripts/verify-submit.sh" "$SB/bin/git"

SKILL_DIR="$SB/skill" awk '{ gsub(/<skill 디렉토리>/, ENVIRON["SKILL_DIR"]) } { print }' \
  < <(step4_first_block_raw) > "$SB/full.sh"
grep -v '^git push -u ' "$SB/full.sh" > "$SB/nopush.sh"

# assert_step4_run <설명> <블록: full|nopush> <실패시킬 모드(없으면 '')> <기대 종료: 0|비0> <기대 push 수> <기대 로컬 head 수> <기대 원격 head 수>
assert_step4_run() {
  local desc="$1" variant="$2" fail_mode="$3" want_rc="$4" want_push="$5" want_local="$6" want_rhead="$7"
  local log="$SB/$variant-${fail_mode:-pass}.log" rc n_push n_local n_rhead rc_ok
  : > "$log"
  STEP4_LOG="$log" FAKE_FAIL="$fail_mode" PATH="$SB/bin:$PATH" "$BASH" "$SB/$variant.sh" > /dev/null 2>&1
  rc=$?
  n_push="$(grep -cx push "$log")"
  n_local="$(grep -cx 로컬head "$log")"
  n_rhead="$(grep -cx 원격head "$log")"
  if [ "$want_rc" = 0 ]; then [ "$rc" -eq 0 ] && rc_ok=1 || rc_ok=0
  else [ "$rc" -ne 0 ] && rc_ok=1 || rc_ok=0
  fi
  if [ "$rc_ok" = 1 ] && [ "$n_push" -eq "$want_push" ] && [ "$n_local" -eq "$want_local" ] && [ "$n_rhead" -eq "$want_rhead" ]; then
    ok "SKILL.md 4단계 블록 실행: $desc"
  else
    ng "SKILL.md 4단계 블록 실행: $desc — 종료 $rc, push $n_push, 로컬 head $n_local, 원격 head $n_rhead (기대 종료 $want_rc, push $want_push, 로컬 head $want_local, 원격 head $want_rhead)"
  fi
}

if [ "$(grep -c '^git push -u ' "$SB/full.sh")" -ne 1 ] || grep -qF '<skill 디렉토리>' "$SB/full.sh"; then
  ng "SKILL.md 4단계 블록 실행: 블록에서 push 줄 1개를 찾지 못했거나 <skill 디렉토리> 가 남음"
else
  assert_step4_run '원격 URL 대조 실패면 push·로컬 head·원격 head 0회, 종료 코드 0 아님' full   원격URL 비0 0 0 0
  assert_step4_run '로컬 head 대조 실패면 push·원격 head 0회, 종료 코드 0 아님'          full   로컬head 비0 0 1 0
  assert_step4_run '모두 통과하면 push 1회·원격 head 1회, 종료 코드 0'                     full   ''       0   1 1 1
  assert_step4_run 'push 줄을 뺀 블록: 원격 URL 대조 실패면 원격 head 0회, 종료 코드 0 아님' nopush 원격URL 비0 0 0 0
  assert_step4_run 'push 줄을 뺀 블록: 모두 통과하면 push 0회·원격 head 1회, 종료 코드 0'   nopush ''       0   0 1 1
fi

# --- 원장 링크 검사 (check-ledger-links.sh, issue #120) -----------------------------
#
# 케이스마다 새 `.ai` 트리를 만든다. 기본 트리는 K-0001 을 archive/ 로 옮기고 링크를 다 고친 상태이며,
# K-0001 과 active/ 에 남은 K-0002 가 서로를 가리킨다. 격추 케이스는 그 트리에서 한 곳만 바꾼다.
# 헬퍼 사본을 둔 issue-work·git-pr·git-pr-feedback 러너에 같은 케이스를 둔다. 한쪽을 고치면 나머지도 고친다.

# ledger_tree <이름> — 기본 트리를 "$TMP/ledger-<이름>" 에 만들고 그 경로를 LT 에 둔다.
ledger_tree() {
  LT="$TMP/ledger-$1"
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
# 원장 항목을 archive/ 로 옮긴 뒤의 링크 갱신은 SKILL.md "PR 제출" 4단계 원장 해소 기재의 번호 단계 정의 행
# (`4. **들어오는 링크 갱신**:`)과 그 아래 헬퍼 호출 블록, "문서 동기화 점검"의 승격 이관 문단이 계약이다.
# 정의 행은 파일 전체에서 정확히 1개로 세고 조각 8개를 그 행에서 판정한다. 위치·참조 판정은
# issue-0120 spec R3 의 두 [D] 를 옮긴 것이다. 호출 블록은 정의 행 다음 행부터 커밋과 push 번호 단계 행 앞까지에서
# 경로 설정 행과 호출 행을 본다 — 정의 행의 헬퍼 이름 조각으로는 경로 오타나 호출 행 누락을 잡지 못한다.
# 위반 행은 판정 이름(정의·위치·참조·호출)으로 시작하고, 격추 케이스는 노린 판정이 위반을 냈는지 본다.
# issue-work·git-pr-feedback 러너에도 같은 판정을 그 스킬의 적용 지점에 맞춰 둔다.

# check_link_rule <파일> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_link_rule() {
  local re n line a para cfg v blk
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
  awk '/\*\*원장 해소 기재는 보고 다음입니다\.\*\*/ { s = 1; next } s && /^- / { s = 0 }
       s && /^  [0-9]+\. .*`\.ai\/70_ledger\/index\.md`/ { a = NR }
       s && /^  [0-9]+\. \*\*들어오는 링크 갱신\*\*: / { b = NR }
       s && /^  [0-9]+\. 커밋과 push/ { c = NR }
       END { if (!(a && b && c && a < b && b < c)) print "위치: index " a+0 ", 정의 " b+0 ", 커밋 " c+0 }' "$1"
  n=$(grep -cE '^원장 대조 권고도 같은 방식으로' "$1")
  if [ "$n" = 1 ]; then
    para=$(grep -E '^원장 대조 권고도 같은 방식으로' "$1")
    case "$para" in *'`.ai/70_ledger/index.md`'*) ;; *) echo '참조: 승격 이관 문단에 index 갱신 없음' ;; esac
    case "$para" in *'들어오는 링크 갱신'*) ;; *) echo '참조: 승격 이관 문단에 들어오는 링크 갱신 참조 없음' ;; esac
  else
    echo "참조: 원장 대조 반영 문단 ${n}개 (기대 1개)"
  fi
  # 호출 블록: 정의 행 다음 행부터 커밋과 push 번호 단계 행(없으면 다음 `## ` 제목) 앞까지
  blk=$(awk '/^ *([0-9]+\.|-) \*\*들어오는 링크 갱신\*\*: / { r = 1; next }
             r && (/^  [0-9]+\. 커밋과 push/ || /^## /) { r = 0 }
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

# drop_literal <파일> <문자열> [<행 정규식>] → 문자열을 정규식 해석 없이 지운 사본을 표준 출력으로
# 행 정규식을 주면 그 정규식에 맞는 행에서만 지운다.
drop_literal() {
  awk -v s="$2" -v re="${3:-}" '
    re == "" || $0 ~ re { while ((i = index($0, s))) $0 = substr($0, 1, i - 1) substr($0, i + length(s)) }
    { print }' "$1"
}

# 승격 문단의 두 변형(lr-no-index·lr-no-ref)은 그 문단 행에서만 지운다. 파일 전체에서 지우면 index 갱신 단계 행이나
# 정의 행도 바뀌어 다른 판정으로 격추된다. 호출 블록의 두 변형(lr-bad-path·lr-no-call)도 그 블록 행만 바꾼다.
awk '!/^ *([0-9]+\.|-) \*\*들어오는 링크 갱신\*\*: /' "$SKILL" > "$TMP/lr-del.md"
drop_literal "$SKILL" '링크가 있는 문서 위치에서 다시 계산' > "$TMP/lr-no-depth.md"
awk '/^ *[0-9]+\. \*\*들어오는 링크 갱신\*\*: / { held = $0; next } { print }
     /^  [0-9]+\. 커밋과 push/ { print held }' "$SKILL" > "$TMP/lr-moved.md"
drop_literal "$SKILL" '`.ai/70_ledger/index.md`' '^원장 대조 권고도 같은 방식으로' > "$TMP/lr-no-index.md"
drop_literal "$SKILL" '들어오는 링크 갱신' '^원장 대조 권고도 같은 방식으로' > "$TMP/lr-no-ref.md"
awk '/^[[:space:]]*ledger_links=/ { sub(/check-ledger-links\.sh/, "missing-helper.sh") } { print }' \
  "$SKILL" > "$TMP/lr-bad-path.md"
awk '!/^[[:space:]]*"\$ledger_links"/' "$SKILL" > "$TMP/lr-no-call.md"

assert_link_rule "$SKILL"                 pass "링크 갱신 규칙: 실제 SKILL.md 정의 행·적용 지점·호출 블록 통과"
assert_link_rule "$TMP/lr-del.md"         정의 "링크 갱신 규칙: 정의 행 삭제 격추"
assert_link_rule "$TMP/lr-no-depth.md"    정의 "링크 갱신 규칙: 정의 행의 깊이 재계산 조각 삭제 격추"
assert_link_rule "$TMP/lr-moved.md"       위치 "링크 갱신 규칙: 정의 행을 커밋과 push 단계 뒤로 이동 격추"
assert_link_rule "$TMP/lr-no-index.md"    참조 "링크 갱신 규칙: 승격 이관 문단의 index 갱신 삭제 격추"
assert_link_rule "$TMP/lr-no-ref.md"      참조 "링크 갱신 규칙: 승격 이관 문단의 들어오는 링크 갱신 참조 삭제 격추"
assert_link_rule "$TMP/lr-bad-path.md"    호출 "링크 갱신 규칙: 경로 설정 값을 없는 파일로 바꾼 호출 블록 격추"
assert_link_rule "$TMP/lr-no-call.md"     호출 "링크 갱신 규칙: 호출 행 삭제 격추"

# --- PR 본문 구성 (issue #130) -------------------------------------------------------
#
# 이슈 섹션의 첫 화면 5항목·접기 안 헤더 5개(템플릿), 테크 관점 항목 순서(SKILL.md·템플릿), SKILL.md 이슈 섹션 설명의
# 라벨 순서·리뷰어 확인 요청 규칙·접기 안 `없음` 규칙이 계약이다. 판정은 issue-0130 spec R8 의 [D] 명령을 옮긴 것이다.
# 위반 행은 판정 이름으로 시작하고, 격추 케이스는 노린 판정이 위반을 냈는지 본다 (assert_link_rule 과 같은 방식).
# 첫 화면만 읽고 판단할 수 있는지는 판정하지 않는다 (이슈 spec 의 [QD] 몫).

PR_TPL="$HERE/../templates/pr-body-template.md"
P="$TMP/pr-body"
mkdir -p "$P"

# issue_sec <SKILL.md> → 이슈 섹션 설명 (`### Issue: #[이슈번호]` 다음 행부터 `#### 1. 비즈니스 관점` 앞까지)
issue_sec() { awk '/^### Issue: #\[이슈번호\]/ { f = 1; next } f && /^#### 1\. 비즈니스 관점$/ { exit } f' "$1"; }

# check_pr_body <SKILL.md> <템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_pr_body() {
  local got f sec prev ln p
  got=$(awk '/^### Issue: / { n++ } n == 1 && /^<details>/ { d++ } n == 1 && /^<\/details>/ { d-- }
             n == 1 && d == 0 && /^\*\*[^*]+\*\*$/ { printf "%s|", $0 }' "$2")
  [ "$got" = '**목적·범위**|**리뷰어 확인 요청**|**리스크·주의사항**|**완료의 정의 대조**|**이번 PR에서 하지 않는 것**|' ] \
    || echo "첫 화면 라벨: [$got]"
  got=$(awk '/^### Issue: / { n++ } n == 1 && /^<details>/ { d++ } n == 1 && /^<\/details>/ { d-- }
             n == 1 && d > 0 && /^#### / { printf "%s|", $0 }' "$2")
  [ "$got" = '#### 완료의 정의 대조 표|#### 전후 예시|#### 배경|#### 1. 비즈니스 관점|#### 2. 테크 관점|' ] \
    || echo "접기 안 헤더: [$got]"
  for f in "$1" "$2"; do
    got=$(awk '/^#### 2\. 테크 관점$/ { s = 1; next } s && (/^## / || /^<\/details>/) { exit }
               s && /^\* \*\*[^*]+:\*\*/ { match($0, /\*\*[^*]+:\*\*/); printf "%s|", substr($0, RSTART, RLENGTH) }' "$f")
    [ "$got" = '**구현 요약:**|**호출 흐름:**|**실패 경로:**|**참고사항:**|' ] || echo "테크 관점: ${f##*/} [$got]"
  done
  sec=$(issue_sec "$1")
  prev=0
  for p in '**목적·범위**' '**리뷰어 확인 요청**' '**리스크·주의사항**' '**완료의 정의 대조**' '**이번 PR에서 하지 않는 것**'; do
    ln=$(printf '%s\n' "$sec" | grep -nF -- "$p" | head -1 | cut -d: -f1)
    if [ -z "$ln" ] || [ "$ln" -le "$prev" ]; then echo "라벨 순서: [$p]"; else prev=$ln; fi
  done
  for p in '질문으로' '`없음`'; do
    printf '%s\n' "$sec" | grep -F '**리뷰어 확인 요청**' | grep -qF -- "$p" || echo "확인 요청 규칙: [$p] 없음"
  done
  for p in '접기 안 헤더 5개도 항상 두고' '동작 차이가 없는 변경이면 전후 예시는 `없음`'; do
    printf '%s\n' "$sec" | grep -qF -- "$p" || echo "접기 안 규칙: [$p] 없음"
  done
}

# assert_rule <검사 함수> <기대: pass | 판정 이름> <설명> <파일...>
# 격추 케이스는 노린 판정 이름으로 시작하는 위반 행이 있어야 통과한다 — 변형이 다른 판정에만 걸리면 노린 판정이 깨져도 알 수 없다.
assert_rule() {
  local fn="$1" want="$2" desc="$3" out; shift 3
  out="$("$fn" "$@")"
  if [ "$want" = pass ]; then
    if [ -z "$out" ]; then ok "$desc (위반 0건)"; else ng "$desc (기대 0건, 실제 [$out])"; fi
  elif printf '%s\n' "$out" | grep -q "^$want: "; then
    ok "$desc ($want 위반 검출)"
  else
    ng "$desc (기대 [$want: …], 실제 [$out])"
  fi
}

assert_rule check_pr_body pass 'PR 본문 구성: 실제 SKILL.md·템플릿 통과' "$SKILL" "$PR_TPL"

# 첫 화면 라벨: 템플릿에서 라벨 행 삭제·접기 안 이동, SKILL.md 에서 항목 행 삭제를 라벨마다 둔다.
i=0
for l in '**목적·범위**' '**리뷰어 확인 요청**' '**리스크·주의사항**' '**완료의 정의 대조**' '**이번 PR에서 하지 않는 것**'; do
  i=$((i + 1))
  L="$l" awk '$0 != ENVIRON["L"]' "$PR_TPL" > "$P/t-del-$i.md"
  L="$l" awk '$0 == ENVIRON["L"] { held = $0; next } { print }
              /^<summary>/ && held != "" { print ""; print held; held = "" }' "$PR_TPL" > "$P/t-in-$i.md"
  L="- $l: " awk 'index($0, ENVIRON["L"]) != 1' "$SKILL" > "$P/s-del-$i.md"
  assert_rule check_pr_body '첫 화면 라벨' "PR 본문 구성: 템플릿 첫 화면 라벨 $l 삭제 격추" "$SKILL" "$P/t-del-$i.md"
  assert_rule check_pr_body '첫 화면 라벨' "PR 본문 구성: 템플릿 첫 화면 라벨 $l 접기 안 이동 격추" "$SKILL" "$P/t-in-$i.md"
  assert_rule check_pr_body '라벨 순서' "PR 본문 구성: SKILL.md 첫 화면 항목 $l 삭제 격추" "$P/s-del-$i.md" "$PR_TPL"
done

A='**목적·범위**' B='**리뷰어 확인 요청**' awk '$0 == ENVIRON["A"] { print ENVIRON["B"]; next }
     $0 == ENVIRON["B"] { print ENVIRON["A"]; next } { print }' "$PR_TPL" > "$P/t-swap.md"
awk '/^- \*\*목적·범위\*\*: / { held = $0; next } { print }
     held != "" && /^- \*\*리뷰어 확인 요청\*\*: / { print held; held = "" }' "$SKILL" > "$P/s-swap.md"
assert_rule check_pr_body '첫 화면 라벨' 'PR 본문 구성: 템플릿 첫 화면 라벨 순서 바꿈 격추' "$SKILL" "$P/t-swap.md"
assert_rule check_pr_body '라벨 순서'   'PR 본문 구성: SKILL.md 첫 화면 항목 순서 바꿈 격추' "$P/s-swap.md" "$PR_TPL"

i=0
for h in '#### 완료의 정의 대조 표' '#### 전후 예시' '#### 배경' '#### 1. 비즈니스 관점' '#### 2. 테크 관점'; do
  i=$((i + 1))
  H="$h" awk '$0 != ENVIRON["H"]' "$PR_TPL" > "$P/t-hdel-$i.md"
  assert_rule check_pr_body '접기 안 헤더' "PR 본문 구성: 템플릿 접기 안 헤더 $h 삭제 격추" "$SKILL" "$P/t-hdel-$i.md"
done

# 실패 경로: 삭제와, 테크 관점 `참고사항` 뒤로 옮긴 사본. 비즈니스 관점 `참고사항`은 실패 경로보다 앞이라 옮길 자리가 되지 않는다.
for w in skill tpl; do
  if [ "$w" = skill ]; then src="$SKILL"; else src="$PR_TPL"; fi
  awk '!/^\* \*\*실패 경로:\*\*/' "$src" > "$P/$w-fp-del.md"
  awk '/^\* \*\*실패 경로:\*\*/ { held = $0; next } { print }
       /^\* \*\*참고사항:\*\*/ && held != "" { print held; held = "" }' "$src" > "$P/$w-fp-moved.md"
done
assert_rule check_pr_body '테크 관점' 'PR 본문 구성: SKILL.md 실패 경로 삭제 격추'           "$P/skill-fp-del.md" "$PR_TPL"
assert_rule check_pr_body '테크 관점' 'PR 본문 구성: SKILL.md 실패 경로를 참고사항 뒤로 이동 격추' "$P/skill-fp-moved.md" "$PR_TPL"
assert_rule check_pr_body '테크 관점' 'PR 본문 구성: 템플릿 실패 경로 삭제 격추'             "$SKILL" "$P/tpl-fp-del.md"
assert_rule check_pr_body '테크 관점' 'PR 본문 구성: 템플릿 실패 경로를 참고사항 뒤로 이동 격추'   "$SKILL" "$P/tpl-fp-moved.md"

drop_literal "$SKILL" '질문으로' '^- [*][*]리뷰어 확인 요청' > "$P/s-rq-question.md"
drop_literal "$SKILL" '`없음`'   '^- [*][*]리뷰어 확인 요청' > "$P/s-rq-none.md"
drop_literal "$SKILL" '접기 안 헤더 5개도 항상 두고' > "$P/s-fold-none.md"
drop_literal "$SKILL" '동작 차이가 없는 변경이면 전후 예시는 `없음`' > "$P/s-example-none.md"
assert_rule check_pr_body '확인 요청 규칙' 'PR 본문 구성: 리뷰어 확인 요청의 질문 규칙 문구 삭제 격추' "$P/s-rq-question.md" "$PR_TPL"
assert_rule check_pr_body '확인 요청 규칙' 'PR 본문 구성: 리뷰어 확인 요청의 없음 규칙 문구 삭제 격추' "$P/s-rq-none.md" "$PR_TPL"
assert_rule check_pr_body '접기 안 규칙'   'PR 본문 구성: 접기 안 헤더 없음 규칙 문장 삭제 격추'     "$P/s-fold-none.md" "$PR_TPL"
assert_rule check_pr_body '접기 안 규칙'   'PR 본문 구성: 전후 예시 없음 문장 삭제 격추'            "$P/s-example-none.md" "$PR_TPL"

# --- 승인 요약 (issue #130) ---------------------------------------------------------
#
# 3단계 `최종 PR 본문` 요약 항목에 리뷰어 확인 요청과 미충족 완료 항목이 들어 있어야 한다 (issue-0130 spec R9).

# check_approval <SKILL.md> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_approval() {
  local l n p
  l=$(awk '/^### 3\. 최종 제시 및 승인/ { f = 1; next } f && /^### / { exit } f && /^  - 최종 PR 본문 — / { print }' "$1")
  n=$(printf '%s\n' "$l" | grep -c .)
  [ "$n" -eq 1 ] || echo "항목 수: 최종 PR 본문 항목 ${n}개 (기대 1개)"
  for p in '리뷰어 확인 요청' '미충족 완료 항목'; do
    printf '%s\n' "$l" | grep -qF -- "$p" || echo "요약 문구: [$p] 없음"
  done
}

drop_literal "$SKILL" '리뷰어 확인 요청' '^  - 최종 PR 본문 — ' > "$P/ap-no-review.md"
drop_literal "$SKILL" '미충족 완료 항목' '^  - 최종 PR 본문 — ' > "$P/ap-no-unmet.md"
awk '{ print } /^  - 최종 PR 본문 — / { print }' "$SKILL" > "$P/ap-dup.md"
assert_rule check_approval pass        '승인 요약: 실제 SKILL.md 통과' "$SKILL"
assert_rule check_approval '요약 문구' '승인 요약: 리뷰어 확인 요청 문구 삭제 격추' "$P/ap-no-review.md"
assert_rule check_approval '요약 문구' '승인 요약: 미충족 완료 항목 문구 삭제 격추' "$P/ap-no-unmet.md"
assert_rule check_approval '항목 수'   '승인 요약: 최종 PR 본문 항목 중복 격추'     "$P/ap-dup.md"

# --- 대조 근거 (issue #130) ---------------------------------------------------------
#
# SKILL.md 첫 화면 `완료의 정의 대조` 항목(하위 행 포함)의 대조 근거·상태 5종·체크박스 미사용 문장,
# 이슈 섹션 설명의 확인한 것만 적는다는 문장, 템플릿 대조 표의 머리 행·데이터 행·상태 값이 계약이다 (issue-0130 spec R14).
# 문장 리터럴은 어간까지만 고정한다 (SKILL.md 가 합니다체다). 상태 집계 규칙의 경계 사례는 판정하지 않는다 ([QD] 몫).

# dod_blk <SKILL.md> → 첫 화면 `완료의 정의 대조` 항목 행과 그 하위 행
dod_blk() {
  issue_sec "$1" | awk '/^- \*\*완료의 정의 대조\*\*/ { s = 1; print; next } s && /^[[:space:]]+[^[:space:]]/ { print; next } s { exit }'
}

# dod_tbl <템플릿> → 첫 이슈 섹션의 대조 표 행
dod_tbl() {
  awk '/^### Issue: / { n++ } n == 1 && /^#### / { s = ($0 ~ /^#### 완료의 정의 대조 표$/); next }
       n == 1 && /^<\/details>/ { s = 0 } n == 1 && s && /^\|/' "$1"
}

# check_dod_basis <SKILL.md> <템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_dod_basis() {
  local sec blk p tbl rows
  sec=$(issue_sec "$1")
  blk=$(dod_blk "$1")
  [ -n "$blk" ] || echo '대조 항목: 항목 행 없음'
  for p in '최종 감사 리포트' '`충족`·`부분 충족`·`미충족`·`미검증`·`이관`' '체크박스만으로 충족으로 세지 않'; do
    printf '%s\n' "$blk" | grep -qF -- "$p" || echo "대조 항목: [$p] 없음"
  done
  printf '%s\n' "$sec" | grep -qF 'diff·테스트·감사 리포트에서 확인한 것만 적' || echo '확인 문장: 없음'
  tbl=$(dod_tbl "$2")
  [ "$(printf '%s\n' "$tbl" | head -1)" = '| AC | 상태 | 근거 |' ] || echo '대조 표: 머리 행'
  rows=$(printf '%s\n' "$tbl" | tail -n +3)
  [ -n "$rows" ] || echo '대조 표: 데이터 행 없음'
  printf '%s\n' "$rows" | awk -F'|' 'NF { v = $3; gsub(/^ +| +$/, "", v)
    if (v !~ /^(충족|부분 충족|미충족|미검증|이관)$/) print "대조 표: 상태 값 [" v "]" }'
}

i=0
for w in '최종 감사 리포트' '`충족`·`부분 충족`·`미충족`·`미검증`·`이관`' '체크박스만으로 충족으로 세지 않'; do
  i=$((i + 1)); drop_literal "$SKILL" "$w" > "$P/db-drop-$i.md"
done
# 위 루프는 사본만 만든다. 케이스 설명에 지운 문구를 이름으로 붙여 아래에서 판정한다.
assert_rule check_dod_basis pass        '대조 근거: 실제 SKILL.md·템플릿 통과'                   "$SKILL" "$PR_TPL"
assert_rule check_dod_basis '대조 항목' '대조 근거: 최종 감사 리포트 문구 삭제 격추'             "$P/db-drop-1.md" "$PR_TPL"
assert_rule check_dod_basis '대조 항목' '대조 근거: AC 상태 5종 문구 삭제 격추'                  "$P/db-drop-2.md" "$PR_TPL"
assert_rule check_dod_basis '대조 항목' '대조 근거: 체크박스 미사용 문장 삭제 격추'              "$P/db-drop-3.md" "$PR_TPL"

# 체크박스 미사용 문장 행을 `리스크·주의사항` 항목 아래 하위 행으로 옮긴다 (항목 범위 밖 이동).
M="$(grep -F '체크박스만으로 충족으로 세지 않' "$SKILL")" awk '$0 == ENVIRON["M"] { next } { print }
     /^- \*\*리스크·주의사항\*\*: / { print ENVIRON["M"] }' "$SKILL" > "$P/db-moved.md"
drop_literal "$SKILL" '·`이관`' > "$P/db-state4.md"
drop_literal "$SKILL" 'diff·테스트·감사 리포트에서 확인한 것만 적' > "$P/db-no-confirm.md"
awk '$0 == "| AC | 상태 | 근거 |" { $0 = "| AC | 판정 | 근거 |" } { print }' "$PR_TPL" > "$P/db-head.md"
awk '!/^\| AC[0-9]/' "$PR_TPL" > "$P/db-no-rows.md"
awk '!d && sub(/\| 충족 \|/, "| 완료 |") { d = 1 } { print }' "$PR_TPL" > "$P/db-bad-state.md"
assert_rule check_dod_basis '대조 항목' '대조 근거: 체크박스 미사용 문장을 리스크·주의사항 항목으로 이동 격추' "$P/db-moved.md" "$PR_TPL"
assert_rule check_dod_basis '대조 항목' '대조 근거: 상태 값 이관 빼기 격추'                     "$P/db-state4.md" "$PR_TPL"
assert_rule check_dod_basis '확인 문장' '대조 근거: 확인한 것만 적는다 문장 삭제 격추'           "$P/db-no-confirm.md" "$PR_TPL"
assert_rule check_dod_basis '대조 표'   '대조 근거: 대조 표 머리 행 변경 격추'                   "$SKILL" "$P/db-head.md"
assert_rule check_dod_basis '대조 표'   '대조 근거: 대조 표 데이터 행 삭제 격추'                 "$SKILL" "$P/db-no-rows.md"
assert_rule check_dod_basis '대조 표'   '대조 근거: 상태 열에 5종 밖 값 넣기 격추'               "$SKILL" "$P/db-bad-state.md"

# --- AC 번호 대조 (issue #145) --------------------------------------------------------
#
# `완료의 정의 대조` 항목이 감사 리포트 표의 AC 번호로 행을 잇고 리포트 판정을 그대로 옮긴다 (issue-0145 spec R22).
# 판정은 잇는 규칙·상태 순서·대조 목록·체크박스 이유·근거 열·옛 규칙의 부재, 템플릿 대조 표의 번호와 근거,
# issue-audit 리포트 템플릿의 섹션 제목과 첫 열이다. 항목 이름·표 머리·상태 이름 5종은 위 두 절이 본다.
# 상태는 번호 목록 행의 값과 조건을 함께 본다. 행이 빠지거나 순서가 바뀌면 같은 AC 의 상태가 달라진다.

AUDIT_TPL="$HERE/../../issue-audit/templates/issue-audit-report-template.md"
AUDIT_SKILL="$HERE/../../issue-audit/SKILL.md"

# check_ac_number <SKILL.md> <템플릿> <감사 리포트 템플릿> [<issue-audit SKILL.md>] → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_ac_number() {
  local blk p got
  blk=$(dod_blk "$1")
  [ -n "$blk" ] || echo '잇는 규칙: 항목 행 없음'
  # 잇는 규칙: 첫 열 번호로 잇고, 번호가 같은 행이 하나가 아니면 판정이 없는 것으로 본다.
  for p in '첫 열의 AC 번호로' '번호가 같은 행이 하나가 아니면 판정이 없는 것으로'; do
    printf '%s\n' "$blk" | grep -qF -- "$p" || echo "잇는 규칙: [$p] 없음"
  done
  # 상태 순서: 번호 목록 3행이 전부다.
  got=$(printf '%s\n' "$blk" | grep -cE '^    [0-9]+\. ')
  [ "$got" -eq 3 ] || echo "상태 순서: 번호 행 ${got}개 (기대 3개)"
  printf '%s\n' "$blk" | grep -qE '^    1\. `이관`: 원장 등재나 새 이슈로 넘긴 AC$' || echo '상태 순서: 1 이관'
  for p in '최종 감사 리포트가 없거나' '리포트에 판정이 없거나' '리포트 행의 AC 문장이 대조 목록의 AC 문장과 다르거나' '판정 불가(N/A)'; do
    printf '%s\n' "$blk" | grep -E '^    2\. `미검증`: ' | grep -qF -- "$p" || echo "상태 순서: 2 미검증 [$p] 없음"
  done
  # 상태를 가르는 기록: 이관은 plan 확인 칸으로, 문장 비교는 리포트 칸과 spec AC 문장으로 한다 (issue #145 최종 감사 4차 F-12·F-13).
  got=$(printf '%s\n' "$blk" | item_of '  - 상태를 가르는 기록: ')
  [ -n "$got" ] || echo '상태 기록: 항목 없음'
  for p in 'plan `테스트 계획`에서 그 AC 줄의 `확인` 칸에 `이관`으로 시작하는 값이 적힌 AC' '리포트 행의 AC 문장은 `완료의 정의 항목` 칸' \
           'spec AC 행에서 `AC<n>: ` 뒤부터 행 끝 `(R<n>)` 앞까지' '앞뒤 공백을 빼고 글자 그대로 견주' '표 칸의 `\|`는 `|`로 읽습니다' \
           '체크 표시나 `확인` 칸만 바뀐 AC는 문장이 같아 리포트 판정을 그대로 씁니다'; do
    printf '%s\n' "$got" | grep -qF -- "$p" || echo "상태 기록: [$p] 없음"
  done
  for p in '리포트 판정을 그대로' '충족(PASS)은 `충족`' '부분 충족(PARTIAL)은 `부분 충족`' '미충족(FAIL)은 `미충족`'; do
    printf '%s\n' "$blk" | grep -E '^    3\. ' | grep -qF -- "$p" || echo "상태 순서: 3 판정 옮기기 [$p] 없음"
  done
  # 대조 목록: spec 의 AC 행이고 n/m 의 m 도 그 개수다.
  printf '%s\n' "$blk" | head -1 | grep -qF 'm은 대조 목록의 AC 개수' || echo '대조 목록: m 정의 없음'
  got=$(printf '%s\n' "$blk" | grep -E '^  - 대조 목록은 ')
  for p in 'spec 완료의 정의의 AC 행' '이슈 본문의 AC 유무와 관계없이' '거절한 이슈도 같은 목록' \
           'spec이 없으면 이슈 본문의 AC 행' '`없음`을 적'; do
    printf '%s\n' "$got" | grep -qF -- "$p" || echo "대조 목록: [$p] 없음"
  done
  # 체크박스 이유
  printf '%s\n' "$blk" | grep -F '체크박스만으로 충족으로 세지 않' | grep -qF '근거는 감사 리포트 하나로' \
    || echo '체크박스 이유: 없음'
  # 리포트 위치: 작업공간을 먼저 찾고 없으면 archive 를 찾는다. 회차 번호가 붙은 파일은 쓰지 않는다 (issue #145 최종 감사 6차 F-19).
  got=$(printf '%s\n' "$blk" | grep -E '^  - 대조 근거는 ')
  for p in '`.ai/99_workspace/`에서 먼저 찾고' '없으면 `.ai/90_issues/archive/issue-<번호>/`에서 찾습니다' \
           '두 곳에 다 있으면 `.ai/99_workspace/`의 것이 최신입니다' '`issue-<번호>-audit-report-<회차>.md`' '지난 회차라 근거로 쓰지 않고' \
           '두 곳에 기본 이름 파일이 없으면 리포트가 없는 것으로 봅니다'; do
    printf '%s\n' "$got" | grep -qF -- "$p" || echo "리포트 위치: [$p] 없음"
  done
  ! printf '%s\n' "$got" | grep -qF -- '뒤에는 `.ai/90_issues/archive/issue-<번호>/`에 있습니다' || echo '리포트 위치: --clear 전후로만 가르는 옛 문장 남음'
  # 위 순서의 전제: issue-audit 이 새 리포트를 작업공간 기본 이름에 쓰고, archive 의 지난 리포트는 회차 번호 이름으로 돌린다.
  for p in '리포트를 `.ai/99_workspace/issue-<번호>-audit-report.md`에 저장한다' '`issue-<번호>-audit-report-<직전 회차>.md`로 이름을 바꿔 보존한다' \
           'archive 이슈를 재감사할 때는 `.ai/90_issues/archive/issue-<번호>/`에 이관된 최신 리포트(`issue-<번호>-audit-report.md`)도' \
           '새 리포트 작성 전에 같은 규칙으로 회전한다'; do
    grep -qF -- "$p" "${4:-$AUDIT_SKILL}" || echo "리포트 위치 전제: issue-audit SKILL.md 에 [$p] 없음"
  done
  # 근거 열
  got=$(printf '%s\n' "$blk" | grep -E '^  - 근거 열')
  # 이관 AC의 넘긴 곳과 표지 뒤에 남긴 확인 날짜 (issue #145 최종 감사 5차 F-16).
  for p in '`테스트 계획`' '최종 감사 리포트 판정' '`테스트로 못 보는 항목`' \
           '`이관` AC는 표지의 원장 항목이나 이슈 번호를 적고' '표지 뒤에 남긴 날짜도 확인 날짜로 옮깁니다'; do
    printf '%s\n' "$got" | grep -qF -- "$p" || echo "근거 열: [$p] 없음"
  done
  # 옛 규칙: 항목 안에 남지 않는다.
  for p in 'R 그룹' '출처 표기' '(AC 없음' '연결 항목' '연결한 spec 항목' '체크하는 단계가 없으므로'; do
    ! printf '%s\n' "$blk" | grep -qF -- "$p" || echo "옛 규칙: [$p] 남음"
  done
  # 템플릿 대조 표: AC 번호로 시작하고 번호가 겹치지 않으며, 근거가 옛 모양이 아니고 감사 판정을 적는다.
  dod_tbl "$2" | tail -n +3 | awk -F'|' '{ a = $2; gsub(/^ +| +$/, "", a)
      if (a !~ /^AC[0-9]+: ./) { print "템플릿 행: AC 번호 없음 [" a "]"; next }
      sub(/:.*/, "", a); if (c[a]++) print "템플릿 행: 번호 중복 [" a "]"
      if ($2 ~ /\(R[0-9]/) print "템플릿 행: R 표기 [" a "]"
      if ($4 ~ /spec R[0-9]/) print "템플릿 근거: 옛 모양 [" a "]"
      if ($4 !~ /최종 감사 (충족\(PASS\)|부분 충족\(PARTIAL\)|미충족\(FAIL\)|판정 불가\(N\/A\))/) print "템플릿 근거: 감사 판정 없음 [" a "]" }'
  # 리포트 표: git-pr 이 이름으로 찾는 섹션과 첫 열.
  got=$(awk '/^### 완료의 정의\(DoD\) 대조$/ { s = 1; next } s && /^\|/ { print; exit } s && /^#/ { exit }' "$3")
  printf '%s\n' "$got" | grep -qE '^\| AC \|' || echo "리포트 표: 섹션 제목이나 첫 열 [$got]"
}

# item_of <행 머리> → 표준 입력에서 그 머리로 시작하는 행과 더 깊이 들여쓴 이어지는 행
item_of() {
  awk -v l="$1" 'BEGIN { match(l, /^ */); d = RLENGTH }
    index($0, l) == 1 { s = 1; print; next }
    s { match($0, /^ */); if ($0 != "" && RLENGTH > d) print; else s = 0 }'
}

# acn <기대> <설명> <SKILL.md> [<템플릿>] [<리포트 템플릿>] [<issue-audit SKILL.md>]
acn() { assert_rule check_ac_number "$1" "AC 번호 대조: $2" "$3" "${4:-$PR_TPL}" "${5:-$AUDIT_TPL}" "${6:-$AUDIT_SKILL}"; }

# acn_drop <판정> <이름> <지울 문자열> — SKILL.md 에서 문자열을 지운 사본을 넣는다. 원본과 같은 사본은 실패다.
acn_drop() {
  drop_literal "$SKILL" "$3" > "$P/acn-drop.md"
  if cmp -s "$SKILL" "$P/acn-drop.md"; then ng "AC 번호 대조: $2 삭제 격추 (지울 문구가 원본에 없음)"; return; fi
  acn "$1" "$2 삭제 격추" "$P/acn-drop.md"
}

# acn_add <이름> <더할 문장> — `완료의 정의 대조` 항목 끝에 옛 규칙 문장을 더한 사본을 넣는다.
acn_add() {
  ADD="  - $2" awk '/^- \*\*이번 PR에서 하지 않는 것\*\*: / { print ENVIRON["ADD"] } { print }' "$SKILL" > "$P/acn-add.md"
  acn '옛 규칙' "$1 되살리기 격추" "$P/acn-add.md"
}

# acn_tpl <판정> <이름> <sed 식> — 템플릿을 고친 사본을 넣는다. 원본과 같은 사본은 실패다.
acn_tpl() {
  sed -E "$3" "$PR_TPL" > "$P/acn-tpl.md"
  if cmp -s "$PR_TPL" "$P/acn-tpl.md"; then ng "AC 번호 대조: $2 격추 (사본이 원본과 같음)"; return; fi
  acn "$1" "$2 격추" "$SKILL" "$P/acn-tpl.md"
}

acn pass '실제 SKILL.md·템플릿·감사 리포트 템플릿 통과' "$SKILL"

acn_drop '잇는 규칙' 'AC 번호로 잇는 문구'         '첫 열의 AC 번호로'
acn_drop '잇는 규칙' '행이 하나가 아닐 때의 문구'  '번호가 같은 행이 하나가 아니면 판정이 없는 것으로'
acn_drop '상태 순서' '이관 조건'                   '원장 등재나 새 이슈로 넘긴 AC'
acn_drop '상태 순서' '미검증의 리포트 없음 조건'   '최종 감사 리포트가 없거나'
acn_drop '상태 순서' '미검증의 판정 없음 조건'     '리포트에 판정이 없거나'
acn_drop '상태 순서' '미검증의 판정 불가 조건'     '판정 불가(N/A)'
acn_drop '상태 순서' '판정을 그대로 옮기는 문구'   '리포트 판정을 그대로'
acn_drop '상태 순서' '미검증의 문장 다름 조건'     '리포트 행의 AC 문장이 대조 목록의 AC 문장과 다르거나'
acn_drop '상태 기록' '이관을 가르는 확인 칸 문구'  'plan `테스트 계획`에서 그 AC 줄의 `확인` 칸에 `이관`으로 시작하는 값이 적힌 AC'
acn_drop '상태 기록' '리포트 문장 칸 문구'         '리포트 행의 AC 문장은 `완료의 정의 항목` 칸'
acn_drop '상태 기록' 'spec AC 문장 범위 문구'      'spec AC 행에서 `AC<n>: ` 뒤부터 행 끝 `(R<n>)` 앞까지'
acn_drop '상태 기록' '글자 그대로 견주는 문구'     '앞뒤 공백을 빼고 글자 그대로 견주'
# drop_literal 은 awk -v 로 문자열을 받아 백슬래시를 풀므로, 지울 문구에서 `\|` 앞부분을 뺀다.
acn_drop '상태 기록' '표 칸 세로선 문구'           '`|`로 읽습니다'
acn_drop '상태 기록' '문장이 같은 AC 문구'         '체크 표시나 `확인` 칸만 바뀐 AC는 문장이 같아 리포트 판정을 그대로 씁니다'
acn_drop '상태 순서' '충족 옮기기'                 '충족(PASS)은 `충족`'
acn_drop '상태 순서' '부분 충족 옮기기'            '부분 충족(PARTIAL)은 `부분 충족`'
acn_drop '상태 순서' '미충족 옮기기'               '미충족(FAIL)은 `미충족`'
acn_drop '대조 목록' 'm 정의'                      'm은 대조 목록의 AC 개수'
acn_drop '대조 목록' 'spec의 AC 행 문구'           'spec 완료의 정의의 AC 행'
acn_drop '대조 목록' '본문 AC 유무와 무관 문구'    '이슈 본문의 AC 유무와 관계없이'
acn_drop '대조 목록' '거절한 이슈 문구'            '거절한 이슈도 같은 목록'
acn_drop '대조 목록' 'spec 없는 이슈 문구'         'spec이 없으면 이슈 본문의 AC 행'
acn_drop '체크박스 이유' '감사 리포트 하나 문구'   '근거는 감사 리포트 하나로'
acn_drop '근거 열' '테스트 계획 문구'              '`테스트 계획`'
acn_drop '근거 열' '감사 판정 문구'                '최종 감사 리포트 판정'
acn_drop '근거 열' '못 보는 항목 문구'             '`테스트로 못 보는 항목`'
acn_drop '근거 열' '이관 AC의 넘긴 곳 문구'        '`이관` AC는 표지의 원장 항목이나 이슈 번호를 적고'
acn_drop '근거 열' '표지 뒤 확인 날짜 문구'        '표지 뒤에 남긴 날짜도 확인 날짜로 옮깁니다'

# 상태 번호 행의 순서 바꾸기(이관과 미검증)와 행 더하기.
awk '/^    1\. `이관`: / { sub(/1\./, "2."); held = $0; next }
     /^    2\. `미검증`: / { sub(/2\./, "1."); print; if (held != "") print held; next } { print }' "$SKILL" > "$P/acn-swap.md"
acn '상태 순서' '이관과 미검증의 순서 바꾸기 격추' "$P/acn-swap.md"
awk '{ print } /^    3\. / { print "    4. `부분 충족`: 그 밖의 AC" }' "$SKILL" > "$P/acn-four.md"
acn '상태 순서' '상태 행 하나 더하기 격추' "$P/acn-four.md"

acn_add 'R 그룹 규칙'        '리포트 표의 행은 spec 항목과 R 그룹·순서로 맞춥니다.'
acn_add '출처 표기 규칙'     '맞춘 spec 항목의 출처 표기로 AC를 잇습니다.'
acn_add 'AC 없음 항목 규칙'  '`(AC 없음: …)` 항목은 따로 한 줄 표시합니다.'
acn_add '연결 항목 집계 규칙' '연결 항목이 모두 충족(PASS)이면 충족입니다.'

acn_tpl '템플릿 행'   'AC 번호 지우기'            's/^\| AC1: /| /'
acn_tpl '템플릿 행'   'AC 번호 겹치기'            's/^\| AC2: /| AC1: /'
acn_tpl '템플릿 행'   'R 표기 옮겨 적기'          's/^(\| AC1: [^|]*[^ |]) \|/\1 (R1) |/'
acn_tpl '템플릿 근거' '옛 근거 모양 되살리기'     's/^(\| AC1: [^|]*\| 충족 \|) /\1 spec R1 `[D]` 항목, /'
acn_tpl '템플릿 근거' '감사 판정 지우기'          's/최종 감사 충족\(PASS\)//'

sed -E '/^### 완료의 정의\(DoD\) 대조$/,/^###* 결정/ s/^\| AC \|/| # |/' "$AUDIT_TPL" > "$P/acn-report-col.md"
sed -E 's/^### 완료의 정의\(DoD\) 대조$/### AC 대조/' "$AUDIT_TPL" > "$P/acn-report-head.md"
acn '리포트 표' '리포트 첫 열 이름 바꾸기 격추'   "$SKILL" "$PR_TPL" "$P/acn-report-col.md"
acn '리포트 표' '리포트 섹션 제목 바꾸기 격추'    "$SKILL" "$PR_TPL" "$P/acn-report-head.md"

# 리포트 위치 (issue #145 최종 감사 6차 F-19).
acn_drop '리포트 위치' '작업공간을 먼저 찾는 문구'     '`.ai/99_workspace/`에서 먼저 찾고'
acn_drop '리포트 위치' 'archive를 다음에 찾는 문구'    '없으면 `.ai/90_issues/archive/issue-<번호>/`에서 찾습니다'
acn_drop '리포트 위치' '두 곳에 다 있을 때의 문구'     '두 곳에 다 있으면 `.ai/99_workspace/`의 것이 최신입니다'
acn_drop '리포트 위치' '회차 번호 파일 이름'           '`issue-<번호>-audit-report-<회차>.md`'
acn_drop '리포트 위치' '지난 회차를 쓰지 않는 문구'    '지난 회차라 근거로 쓰지 않고'
acn_drop '리포트 위치' '두 곳에 없을 때의 문구'        '두 곳에 기본 이름 파일이 없으면 리포트가 없는 것으로 봅니다'
OLD_LOC='리포트는 issue-work `--clear` 전에는 `.ai/99_workspace/`, 뒤에는 `.ai/90_issues/archive/issue-<번호>/`에 있습니다.'
L="$OLD_LOC" awk '/^  - 대조 근거는 / { $0 = $0 " " ENVIRON["L"] } { print }' "$SKILL" > "$P/acn-old-loc.md"
acn '리포트 위치' '--clear 전후로만 가르는 옛 문장 되살리기 격추' "$P/acn-old-loc.md"
for w in '리포트를 `.ai/99_workspace/issue-<번호>-audit-report.md`에 저장한다' '`issue-<번호>-audit-report-<직전 회차>.md`로 이름을 바꿔 보존한다' \
         '새 리포트 작성 전에 같은 규칙으로 회전한다'; do
  drop_literal "$AUDIT_SKILL" "$w" > "$P/acn-audit-skill.md"
  if cmp -s "$AUDIT_SKILL" "$P/acn-audit-skill.md"; then ng "AC 번호 대조: issue-audit의 [$w] 삭제 격추 (지울 문구가 원본에 없음)"; continue; fi
  acn '리포트 위치 전제' "issue-audit의 [$w] 삭제 격추" "$SKILL" "$PR_TPL" "$AUDIT_TPL" "$P/acn-audit-skill.md"
done

# --- 머지 위험 줄 (issue #152) -------------------------------------------------------
#
# 첫 화면 `리스크·주의사항`의 첫 두 줄 `되돌리기`·`영향 범위`(템플릿)와 SKILL.md 리스크 항목의 문장(닫힌 목록)·
# 되돌리기 값 집합·신호 목록이 계약이다. 판정은 issue-0152 plan `테스트 계획` AC1~AC3 줄을 옮긴 것이다.
# 닫힌 목록은 SKILL.md 가 아래 배열과 같은지만 본다. 값 집합과 신호 목록은 배열에 기대지 않는 앵커라,
# 배열을 문서와 같이 잘못 고친 경우도 잡는다. 문장이 spec 결정과 같은 뜻인지는 교차 감사의 [QD] 몫이다.

MR="$TMP/merge-risk"
mkdir -p "$MR"

# 리스크 항목 블록의 기대 행. SKILL.md 행을 그대로 적고, 그 범위를 고치면 이 배열도 함께 고친다.
RISK_WANT=$(cat <<'EOF'
- **리스크·주의사항**: 배포·운영에서 주의할 위험과 완화 방법을 적습니다. 테크 `참고사항`의 보안·성능 특이사항이 실제 리스크·주의사항에 해당하면 접기 안에 두지 않고 이 항목으로 올립니다 (접기 금지 유형).
  - 목록의 첫 세 줄은 `되돌리기`, `영향 범위`, `배포 후 확인`이며, 이슈마다 이 순서로 항상 둡니다. 다른 위험과 완화 방법은 넷째 줄부터 적습니다.
  - `되돌리기`: 머지 뒤에 revert로 변경 전 상태로 돌아갈 수 있는지 적습니다. 실행 중의 되돌림(롤백·재시도·보상 처리)은 테크 관점 `실패 경로`가 맡습니다.
    - 원복이 어려운 변경은 revert 커밋을 머지해도 변경 전 상태로 돌아가지 않는 것이 남는 변경입니다. 아래 신호로 판단합니다.
      1. 저장된 데이터의 구조·내용을 바꾸는 변경 (스키마 마이그레이션, 데이터 변환·삭제)
      2. 실행하면 저장소 밖에 결과가 남는 동작을 더하거나 바꾸는 변경 (발송, 게시, 외부 API 쓰기 호출)
      3. 다른 쪽이 이미 의존하는 공개 계약의 변경 (API 응답 형식, 이벤트·파일 형식, 명령 인자)
      4. 머지 뒤 저장소 밖에 사본이 남는 변경 (설치·배포된 산출물)
    - 이 신호 목록이 원본이고 git-review `SKILL.md`의 `PR 본문 대조`에 사본이 있습니다. 한쪽을 고치면 다른 쪽도 함께 고칩니다.
    - 값: 신호가 없으면 `revert로 원복`입니다. 신호가 있고 revert에 더할 조치를 적을 수 있으면 `추가 조치 필요`, 되돌릴 조치가 없으면 `원복 불가`입니다. 신호가 여럿이면 해당하는 신호를 모두 적고, 조치를 적을 수 없는 신호가 하나라도 있으면 `원복 불가`, 모든 신호에 조치를 적을 수 있으면 `추가 조치 필요`입니다.
    - 형식: `되돌리기: revert로 원복`, `되돌리기: 추가 조치 필요 (신호: <신호>, 조치: <조치>)`, `되돌리기: 원복 불가 (신호: <신호>, 조치 없음: <이유>)`
  - `영향 범위`: 바뀐 것과 그것을 읽거나 호출하는 쪽을 한 단계까지 적습니다.
    - 형식: `영향 범위: <바뀐 것> (읽는 쪽: <읽거나 호출하는 쪽>)`. 읽는 쪽이 없으면 `읽는 쪽: 없음`을 적습니다.
  - `배포 후 확인`: 이슈 본문 `## 배포 후 확인`의 항목을 옮깁니다. 운영 배포 뒤에만 볼 수 있어 AC로 판정하지 않은 결과입니다.
    - 형식: `배포 후 확인: <확인할 결과 한 문장>`. 항목이 여럿이면 `; `로 이어 한 줄에 적습니다. 항목이 없거나, 값이 `없음`이거나, 섹션이 없으면 `배포 후 확인: 없음`을 적습니다. 이슈 본문을 읽지 못하면 `없음`을 적지 않고 `배포 후 확인: 조회 실패 (이슈 본문을 직접 확인)`을 적습니다.
    - 이슈 본문 조회: 이슈마다 `gh issue view '<이슈 번호>' --repo '<저장소>' --json body -q .body`로 본문을 임시 파일에 받아 `## 배포 후 확인`을 읽습니다. 명령의 종료 코드가 0이 아니면 조회 실패입니다. 프로세스 치환으로 넘기면 조회 실패가 빈 본문으로 바뀌어 섹션이 없는 이슈와 가리지 못합니다.
      - 저장소: 이슈 참조가 `소유자/저장소#n`이나 이슈 URL이면 그 저장소입니다. `#n`만 있으면 1단계에서 기본 브랜치를 감지한 베이스 저장소입니다. upstream이 없는 새 브랜치도 대상 저장소 정규화를 기다리지 않고 베이스 저장소를 씁니다.
      - 호스트: 이슈 URL이면 그 URL의 호스트를 씁니다. 호스트가 없는 참조(`#n`, `소유자/저장소#n`)는 베이스 저장소 값에서 읽습니다.
      - 인자: 이슈 번호는 앞자리 0을 제거한 값입니다. 저장소와 이슈 번호는 작은따옴표로 감싸고, 값 속 작은따옴표는 그 자리만 `'\''`로 바꿉니다.
      - MCP 폴백: `gh`가 없거나 인증되지 않았으면 대상 저장소가 `github.com`일 때만 GitHub MCP의 이슈 조회 도구에 `owner`·`repo`·이슈 번호를 넘겨 본문을 읽습니다. 다른 호스트이거나 MCP로도 읽지 못하면 조회 실패입니다. `gh`가 있고 인증된 상태에서 명령이 실패하면(이슈 없음 등) 폴백하지 않고 조회 실패입니다. MCP 도구가 호스트를 받지 않아 다른 호스트의 같은 `소유자/저장소`를 읽을 수 있기 때문입니다.
EOF
)

# risk_blk <SKILL.md> → 이슈 섹션 설명의 `리스크·주의사항` 항목 행과 그 하위 행
risk_blk() { issue_sec "$1" | item_of '- **리스크·주의사항**: '; }

# first_issue <템플릿> → 첫 이슈 섹션 전체 (접기 안 포함)
first_issue() { awk '/^### Issue: / { n++ } n == 1' "$1"; }

# risk_list <템플릿> → 첫 이슈 섹션 첫 화면의 `**리스크·주의사항**` 라벨 아래 목록 행
risk_list() {
  awk '/^### Issue: / { n++ } n == 1 && /^<details>/ { d++ } n == 1 && /^<\/details>/ { d-- }
       n == 1 && d == 0 && $0 == "**리스크·주의사항**" { s = 1; next } s && /^- / { print; next } s { exit }' "$1"
}

# check_merge_lines <템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_merge_lines() {
  local lst first second p n
  lst=$(risk_list "$1")
  first=$(printf '%s\n' "$lst" | sed -n 1p)
  second=$(printf '%s\n' "$lst" | sed -n 2p)
  case "$first" in ('- 되돌리기: '*) ;; (*) echo "머지 위험 줄: 첫 줄이 되돌리기가 아님 [$first]" ;; esac
  case "$second" in ('- 영향 범위: '*) ;; (*) echo "머지 위험 줄: 둘째 줄이 영향 범위가 아님 [$second]" ;; esac
  for p in '- 되돌리기: ' '- 영향 범위: '; do
    n=$(first_issue "$1" | P="$p" awk 'index($0, ENVIRON["P"]) == 1 { c++ } END { print c + 0 }')
    [ "$n" -eq 1 ] || echo "머지 위험 줄: [$p] 행 ${n}개 (기대 1개)"
  done
  printf '%s\n' "$first" | grep -E -- '^- 되돌리기: (revert로 원복|추가 조치 필요 \(신호: .+, 조치: .+\)|원복 불가 \(신호: .+, 조치 없음: .+\))$' > /dev/null \
    || echo "머지 위험 줄: 되돌리기 값 형식 [$first]"
  printf '%s\n' "$second" | grep -E -- '^- 영향 범위: .+ \(읽는 쪽: .+\)$' > /dev/null \
    || echo "머지 위험 줄: 영향 범위 형식 [$second]"
}

# check_risk_item <SKILL.md> → 리스크 항목 블록이 기대 행 목록과 순서까지 같지 않으면 위반
check_risk_item() {
  local got d
  got=$(risk_blk "$1")
  d=$(diff <(printf '%s\n' "$RISK_WANT") <(printf '%s\n' "$got") | grep -E '^[<>]' | tr '\n' ' ')
  [ -z "$d" ] || echo "리스크 항목 문장: 기대 목록과 다름 [$d]"
}

# check_revert_values <SKILL.md> → 형식 행의 `되돌리기: ` 값 집합이 세 값이고 뒤 두 값에 신호·조치 자리가 있다
check_revert_values() {
  local segs got want s p
  segs=$(risk_blk "$1" | grep -oE '`되돌리기: [^`]*`')
  got=$(printf '%s\n' "$segs" | sed -E 's/^`되돌리기: //; s/`$//; s/ \(.*$//' | LC_ALL=C sort -u | tr '\n' '|')
  want=$(printf '%s\n' 'revert로 원복' '추가 조치 필요' '원복 불가' | LC_ALL=C sort -u | tr '\n' '|')
  [ "$got" = "$want" ] || echo "되돌리기 값 집합: [$got] (기대 [$want])"
  s=$(printf '%s\n' "$segs" | grep -F '`되돌리기: 추가 조치 필요 ')
  for p in '신호: ' '조치: '; do
    printf '%s\n' "$s" | grep -F -- "$p" > /dev/null || echo "되돌리기 값 집합: 추가 조치 필요에 [$p] 없음"
  done
  s=$(printf '%s\n' "$segs" | grep -F '`되돌리기: 원복 불가 ')
  for p in '신호: ' '조치 없음: '; do
    printf '%s\n' "$s" | grep -F -- "$p" > /dev/null || echo "되돌리기 값 집합: 원복 불가에 [$p] 없음"
  done
}

# check_signals <SKILL.md> → 신호 번호 행 4개, 정의 행 1개, 신호가 없을 때의 값 행 1개
check_signals() {
  local blk n
  blk=$(risk_blk "$1")
  n=$(printf '%s\n' "$blk" | grep -cE '^      [0-9]+\. ')
  [ "$n" -eq 4 ] || echo "신호 목록: 신호 번호 행 ${n}개 (기대 4개)"
  n=$(printf '%s\n' "$blk" | grep -cF 'revert 커밋을 머지해도 변경 전 상태로 돌아가지 않는 것이 남는 변경')
  [ "$n" -eq 1 ] || echo "신호 목록: 정의 행 ${n}개 (기대 1개)"
  n=$(printf '%s\n' "$blk" | grep -cF '신호가 없으면 `revert로 원복`')
  [ "$n" -eq 1 ] || echo "신호 목록: 신호 없음 값 행 ${n}개 (기대 1개)"
}

# mr <검사 함수> <기대> <설명> <원본> <사본> — 사본이 원본과 같으면 변형이 실패한 것이라 NOT OK 로 센다.
mr() {
  if cmp -s "$4" "$5"; then ng "머지 위험: $3 (사본이 원본과 같음)"; return; fi
  assert_rule "$1" "$2" "머지 위험: $3" "$5"
}

assert_rule check_merge_lines   pass '머지 위험: 실제 템플릿 통과'          "$PR_TPL"
assert_rule check_risk_item     pass '머지 위험: 실제 SKILL.md 리스크 항목 통과' "$SKILL"
assert_rule check_revert_values pass '머지 위험: 실제 SKILL.md 되돌리기 값 통과' "$SKILL"
assert_rule check_signals       pass '머지 위험: 실제 SKILL.md 신호 목록 통과'   "$SKILL"

# 템플릿: 두 줄의 자리와 개수 (AC1)
awk '!/^- 되돌리기: /' "$PR_TPL" > "$MR/t-del-revert.md"
awk '!/^- 영향 범위: /' "$PR_TPL" > "$MR/t-del-impact.md"
awk '/^- 되돌리기: / { held = $0; next } { print } /^- 영향 범위: / && held != "" { print held; held = "" }' "$PR_TPL" > "$MR/t-swap.md"
awk '/^- 되돌리기: / && !done { print "- 배포 직후 캐시 적중률을 확인한다"; done = 1 } { print }' "$PR_TPL" > "$MR/t-push.md"
awk '/^- 되돌리기: / && !h { held = $0; h = 1; next } { print } /^<summary>/ && held != "" { print ""; print held; held = "" }' "$PR_TPL" > "$MR/t-fold.md"
awk '{ print } /^- 되돌리기: / && !done { print; done = 1 }' "$PR_TPL" > "$MR/t-dup.md"
mr check_merge_lines '머지 위험 줄' '템플릿 되돌리기 줄 삭제 격추'               "$PR_TPL" "$MR/t-del-revert.md"
mr check_merge_lines '머지 위험 줄' '템플릿 영향 범위 줄 삭제 격추'              "$PR_TPL" "$MR/t-del-impact.md"
mr check_merge_lines '머지 위험 줄' '템플릿 두 줄 순서 교환 격추'                "$PR_TPL" "$MR/t-swap.md"
mr check_merge_lines '머지 위험 줄' '템플릿 앞에 다른 줄을 넣어 셋째 줄로 밀기 격추' "$PR_TPL" "$MR/t-push.md"
mr check_merge_lines '머지 위험 줄' '템플릿 되돌리기 줄을 접기 안으로 옮김 격추'   "$PR_TPL" "$MR/t-fold.md"
mr check_merge_lines '머지 위험 줄' '템플릿 되돌리기 줄 중복 격추'               "$PR_TPL" "$MR/t-dup.md"

# 템플릿: 값 형식 (AC2)
sed -E 's/^- 되돌리기: revert로 원복$/- 되돌리기: revert 가능/' "$PR_TPL" > "$MR/t-bad-value.md"
sed -E 's/^(- 영향 범위: .*) \(읽는 쪽: [^)]*\)$/\1/' "$PR_TPL" > "$MR/t-no-reader.md"
mr check_merge_lines '머지 위험 줄' '템플릿 되돌리기 값을 목록 밖 값으로 바꿈 격추' "$PR_TPL" "$MR/t-bad-value.md"
mr check_merge_lines '머지 위험 줄' '템플릿 영향 범위의 읽는 쪽 삭제 격추'        "$PR_TPL" "$MR/t-no-reader.md"

# SKILL.md: 리스크 항목 닫힌 목록 (AC1). 행 삭제, 글자 추가, 인접 행 교환, 목록 밖 행 추가.
awk '!/^    - 이 신호 목록이 원본이고 /' "$SKILL" > "$MR/s-del-row.md"
awk '/^    - 형식: `영향 범위: / { $0 = $0 " 예외는 없습니다." } { print }' "$SKILL" > "$MR/s-add-chars.md"
awk '/^    - 값: / && !done { held = $0; done = 1; next } { print } /^    - 형식: `되돌리기: / && held != "" { print held; held = "" }' "$SKILL" > "$MR/s-swap.md"
awk '{ print } /^    - 값: / && !done { print "    - 판단이 어려우면 리뷰어 확인 요청으로 올립니다."; done = 1 }' "$SKILL" > "$MR/s-extra.md"
mr check_risk_item '리스크 항목 문장' 'SKILL.md 원본 표기 행 삭제 격추'      "$SKILL" "$MR/s-del-row.md"
mr check_risk_item '리스크 항목 문장' 'SKILL.md 영향 범위 형식 행 글자 추가 격추' "$SKILL" "$MR/s-add-chars.md"
mr check_risk_item '리스크 항목 문장' 'SKILL.md 값 행과 형식 행 교환 격추'   "$SKILL" "$MR/s-swap.md"
mr check_risk_item '리스크 항목 문장' 'SKILL.md 목록 밖 행 추가 격추'        "$SKILL" "$MR/s-extra.md"

# SKILL.md: 되돌리기 값 집합 (AC2)
drop_literal "$SKILL" ', `되돌리기: 원복 불가 (신호: <신호>, 조치 없음: <이유>)`' '^    - 형식: `되돌리기: ' > "$MR/s-val-drop.md"
awk '/^    - 형식: `되돌리기: / { $0 = $0 ", `되돌리기: 확인 필요`" } { print }' "$SKILL" > "$MR/s-val-add.md"
drop_literal "$SKILL" '신호: <신호>, ' '^    - 형식: `되돌리기: ' > "$MR/s-val-nosig.md"
mr check_revert_values '되돌리기 값 집합' 'SKILL.md 형식 행의 원복 불가 값 삭제 격추' "$SKILL" "$MR/s-val-drop.md"
mr check_revert_values '되돌리기 값 집합' 'SKILL.md 형식 행에 넷째 값 추가 격추'      "$SKILL" "$MR/s-val-add.md"
mr check_revert_values '되돌리기 값 집합' 'SKILL.md 형식 행의 신호 자리 삭제 격추'    "$SKILL" "$MR/s-val-nosig.md"

# SKILL.md: 신호 목록 (AC3)
awk '!/^      4\. /' "$SKILL" > "$MR/s-sig-del.md"
awk '{ print } /^      4\. / { print "      5. 운영 설정 값을 바꾸는 변경 (환경 변수, 기능 플래그)" }' "$SKILL" > "$MR/s-sig-add.md"
awk '!/^    - 원복이 어려운 변경은 /' "$SKILL" > "$MR/s-def-del.md"
awk '!/^    - 값: 신호가 없으면 /' "$SKILL" > "$MR/s-none-del.md"
mr check_signals '신호 목록' 'SKILL.md 신호 하나 삭제 격추'         "$SKILL" "$MR/s-sig-del.md"
mr check_signals '신호 목록' 'SKILL.md 다섯째 신호 추가 격추'       "$SKILL" "$MR/s-sig-add.md"
mr check_signals '신호 목록' 'SKILL.md 원복이 어려운 변경 정의 행 삭제 격추' "$SKILL" "$MR/s-def-del.md"
mr check_signals '신호 목록' 'SKILL.md 신호가 없을 때의 값 행 삭제 격추' "$SKILL" "$MR/s-none-del.md"

# 3단계 승인 요약 (AC4). 기존 check_approval 은 고치지 않고 두 줄만 따로 본다.
# check_approval_merge <SKILL.md> → `최종 PR 본문 — ` 항목 정확히 1개에 `되돌리기`와 `영향 범위`가 있고,
# 두 줄을 이슈마다 그대로 보여 준다는 문장이 있다
check_approval_merge() {
  local l n p
  l=$(awk '/^### 3\. 최종 제시 및 승인/ { f = 1; next } f && /^### / { exit } f && /^  - 최종 PR 본문 — / { print }' "$1")
  n=$(printf '%s\n' "$l" | grep -c .)
  [ "$n" -eq 1 ] || echo "승인 요약 머지 위험: 최종 PR 본문 항목 ${n}개 (기대 1개)"
  for p in '되돌리기' '영향 범위' '되돌리기와 영향 범위는 이슈마다 첫 화면의 두 줄을 그대로 보여 줍니다.'; do
    printf '%s\n' "$l" | grep -F -- "$p" > /dev/null || echo "승인 요약 머지 위험: [$p] 없음"
  done
}

assert_rule check_approval_merge pass '머지 위험: 실제 SKILL.md 승인 요약 통과' "$SKILL"
drop_literal "$SKILL" '되돌리기' '^  - 최종 PR 본문 — ' > "$MR/ap-no-revert.md"
drop_literal "$SKILL" '영향 범위' '^  - 최종 PR 본문 — ' > "$MR/ap-no-impact.md"
mr check_approval_merge '승인 요약 머지 위험' 'SKILL.md 승인 요약의 되돌리기 삭제 격추'  "$SKILL" "$MR/ap-no-revert.md"
mr check_approval_merge '승인 요약 머지 위험' 'SKILL.md 승인 요약의 영향 범위 삭제 격추' "$SKILL" "$MR/ap-no-impact.md"
# 두 이름은 남기고 이슈마다 그대로 보여 준다는 문장만 지운 변형 (최종 감사 1차 F-1)
drop_literal "$SKILL" '되돌리기와 영향 범위는 이슈마다 첫 화면의 두 줄을 그대로 보여 줍니다. ' '^  - 최종 PR 본문 — ' > "$MR/ap-no-sentence.md"
mr check_approval_merge '승인 요약 머지 위험' 'SKILL.md 승인 요약의 이슈마다 그대로 보여 준다는 문장 삭제 격추' "$SKILL" "$MR/ap-no-sentence.md"

# --- AC 없는 PR의 실행 증거 (issue #152) -----------------------------------------------
#
# SKILL.md `완료의 정의 대조` 항목 블록 전체(기존 행 포함, 닫힌 목록)와 템플릿 대조 표 자리의 AC 없는 PR 형식 주석이
# 계약이다. 판정은 issue-0152 plan `테스트 계획` AC8 줄을 옮긴 것이다. 블록 행을 키워드로 고르지 않아,
# 낱말과 관계없이 목록 밖 행은 모두 위반이다. 문장이 spec D9·D11·D17 과 같은 뜻인지는 교차 감사의 [QD] 몫이다.

# `완료의 정의 대조` 항목 블록의 기대 행. SKILL.md 행을 그대로 적고, 그 범위를 고치면 이 배열도 함께 고친다.
DOD_WANT=$(cat <<'EOF'
- **완료의 정의 대조**: 이슈 완료의 정의(AC)를 몇 개 충족했는지 요약합니다. 형식은 `충족 <n>/<m>`(m은 대조 목록의 AC 개수)이고, 충족이 아닌 AC가 있으면 그 번호와 상태를 괄호로 붙입니다 (예: `충족 2/3 (AC3 미검증)`). AC별 상세는 접기 안 `완료의 정의 대조 표`에 머리 행 `| AC | 상태 | 근거 |` 표로 둡니다.
  - 대조 목록은 spec 완료의 정의의 AC 행(`- [ ] AC<n>: `, 체크된 행 포함)입니다. 이슈 본문의 AC 유무와 관계없이 같고, 본문에 AC가 없거나 일부만 있어 본문 갱신을 거절한 이슈도 같은 목록을 씁니다. spec이 없으면 이슈 본문의 AC 행을 쓰고, 본문에도 AC가 없으면 `없음`을 적습니다. 행 끝의 `(R<n>)`은 표에 옮기지 않습니다.
  - 대조 근거는 최종 감사 리포트 `issue-<번호>-audit-report.md`의 `### 완료의 정의(DoD) 대조` 표입니다. 리포트는 `.ai/99_workspace/`에서 먼저 찾고, 없으면 `.ai/90_issues/archive/issue-<번호>/`에서 찾습니다. issue-audit이 새 리포트를 `.ai/99_workspace/`에 쓰고 issue-work `--clear`가 그것을 archive로 옮기므로, 두 곳에 다 있으면 `.ai/99_workspace/`의 것이 최신입니다. 회차 번호가 붙은 파일(`issue-<번호>-audit-report-<회차>.md`)은 지난 회차라 근거로 쓰지 않고, 두 곳에 기본 이름 파일이 없으면 리포트가 없는 것으로 봅니다. spec 체크박스만으로 충족으로 세지 않습니다. 근거는 감사 리포트 하나로 둡니다.
  - 대조 목록의 AC와 리포트 표의 행은 표 첫 열의 AC 번호로 잇습니다. 번호가 같은 행이 하나가 아니면 판정이 없는 것으로 봅니다.
  - AC 상태는 `충족`·`부분 충족`·`미충족`·`미검증`·`이관` 5종이며, 아래 순서로 먼저 맞는 값을 씁니다.
    1. `이관`: 원장 등재나 새 이슈로 넘긴 AC
    2. `미검증`: 최종 감사 리포트가 없거나(최종 감사 전 드래프트 PR 포함), 리포트에 판정이 없거나, 리포트 행의 AC 문장이 대조 목록의 AC 문장과 다르거나, 판정이 판정 불가(N/A)이거나, 아래 `검증 뒤 변경`에서 `감사 대상 커밋` 뒤에 바뀐 것이 있거나 비교하지 못한 AC. 바뀌었거나 비교하지 못했으면 부분 충족(PARTIAL)과 미충족(FAIL) 판정도 옮기지 않습니다.
    3. 그 밖의 AC는 리포트 판정을 그대로 옮깁니다. 충족(PASS)은 `충족`, 부분 충족(PARTIAL)은 `부분 충족`, 미충족(FAIL)은 `미충족`입니다.
  - 위임 경로 대조 근거: 최종 감사 리포트가 있는 이슈는 이 근거를 쓰지 않고 위 상태 순서대로 리포트 판정을 씁니다. 리포트가 없는 이슈는 plan `테스트 계획`에 그 AC의 줄이 하나 이상 있고 모두 `확인` 칸이 `위임 실행 <짧은 SHA>`이며 아래 `검증 뒤 변경`에서 그 줄들의 커밋 뒤에 바뀐 것이 없을 때만 위 상태 순서보다 먼저 `충족`으로 두고, 근거 열에 줄의 테스트와 SHA를 적습니다. 하나라도 아니면 위 상태 순서를 따릅니다. SHA는 그 줄이 통과한 커밋을 그대로 쓰고 PR head와 맞추지 않습니다. plan은 "PR 제출"의 `이슈 문서 찾기`대로 찾습니다. 위임 경로 PR이 아닌 PR에서도 위임 경로 이슈의 AC는 같은 근거로 대조합니다.
  - 자체 검증 대조 근거: 자체 검증 이슈("PR 제출"의 `자체 검증 이슈`)의 AC는 `이관`을 먼저 보고, `이관`이 아니면 AC마다 아래 조건으로 판정합니다. 조건을 채운 AC는 `충족`으로 두고, 채우지 못한 AC는 위 상태 순서를 따라 `미검증`이 됩니다. 근거 열에는 `자체 검증`을 적고 그 뒤에 아래 내용을 적습니다.
    - 기록이 있는 이슈: plan `테스트 계획`에 그 AC의 `[D]` 줄이 하나 이상 있고 모두 `확인` 칸이 `자체 검증 <짧은 SHA>`이며, 그 밖의 줄이 있으면 모두 사용자 확인 날짜가 적혀 있고, 아래 `검증 뒤 변경`에서 바뀐 것이 없을 때만 `충족`입니다. 근거 열에 줄의 테스트와 SHA, 사용자 확인 날짜를 적습니다. SHA는 그 줄이 통과한 커밋을 그대로 쓰며 제출할 소스 SHA와 같을 필요는 없습니다.
    - 기록이 없는 이슈: 그 AC를 보는 명령이 통과한 결과가 같은 대화에 있고 검증한 파일 내용이 제출할 소스 SHA에 그대로 들어 있을 때만 `충족`입니다. 실행 뒤에 파일이 바뀌었거나, PR에서 제외한 미커밋 변경이 검증에 쓰였거나, 들어 있는지 확인할 수 없으면 `미검증`입니다. 근거 열에 명령과 실행 커밋을 적고, 실행 커밋을 모르면 `미확인`을 적습니다. git-pr은 테스트를 실행하지 않습니다.
  - 검증 뒤 변경: 검증한 커밋 뒤에 구현이나 판정 기준이 바뀌었는지 봅니다. 위임 경로 대조 근거, 최종 감사 리포트, 자체 검증 대조 근거의 `기록이 있는 이슈`가 모두 이 항목을 씁니다.
    - 기준 커밋: 근거마다 아래 커밋을 씁니다. 커밋이 여럿이면 하나라도 그 뒤에 바뀐 것이 있을 때 바뀐 것으로 봅니다.
      - 위임 경로 대조 근거: 그 AC의 줄마다 `확인` 칸에 적힌 `위임 실행` 커밋입니다.
      - 최종 감사 리포트: 리포트 머리말 `감사 대상 커밋` 줄의 커밋입니다. 그 줄이 없거나 줄에 `미커밋 포함`이 있으면 비교하지 못한 것이므로 바뀐 것으로 봅니다.
      - 자체 검증 대조 근거: 그 AC의 `[D]` 줄마다 `확인` 칸에 적힌 `자체 검증` 커밋입니다.
    - 비교: 저장소 최상위에서 `git diff --name-only --no-renames --ignore-submodules=none '<기준 커밋>' '<소스 SHA>'`로 기준 커밋과 제출할 소스 SHA를 비교합니다. `--ignore-submodules=none`은 서브모듈의 변경을 숨기는 Git 설정이 있어도 바뀐 서브모듈이 나오게 합니다. 아래 `세지 않는 변경`에 들지 않는 변경이 하나라도 있으면 구현이나 판정 기준이 바뀐 것으로 봅니다. 커밋을 찾을 수 없거나 명령이 실패해 비교하지 못해도 바뀐 것으로 봅니다. 다른 이슈의 커밋이나 기본 브랜치 병합으로 바뀐 파일도 셉니다. 통합 배포 PR에서는 먼저 검증한 이슈의 AC가 `미검증`이 될 수 있습니다.
    - 세지 않는 변경: 아래 다섯이 전부입니다. issue-work `SKILL.md` `### 구현 검증`의 `바뀌었는지의 판별`에 적힌 목록의 사본이며, 한쪽을 고치면 다른 쪽도 함께 고칩니다.
      - 이슈 작업 기록: `.ai/90_issues/`, `.ai/99_workspace/`, `.ai/70_ledger/` 아래 파일의 변경입니다. 이 이슈의 spec·plan과 plan 일반 Task가 고친다고 적은 파일은 여기에 들지 않습니다.
      - 마무리 문서: plan Task N이 마무리로 적은 문서의 변경입니다. 파일 이름을 직접 적은 문서는 plan 일반 Task가 고친다고 적었어도 세지 않습니다. 디렉토리로 적으면 그 아래 문서도 세지 않되, 구현·테스트 파일과 plan 일반 Task가 고친다고 적은 문서는 셉니다. 이 이슈의 spec·plan은 이름으로 적든 디렉토리로 적든 마무리 문서로 보지 않습니다.
      - 체크박스: spec·plan에서 체크 표시만 바뀐 것입니다.
      - `확인` 칸: plan `테스트 계획`에서 `확인` 칸만 바뀐 것입니다.
      - `이관` 줄: `이관`을 적으려고 더한 `[ND]` 줄입니다. 그 밖의 `[ND]` 줄 변경(삭제, 내용 변경, `이관` 없는 추가)은 판정 기준이 바뀐 것으로 셉니다.
    - 옮겨진 이슈 문서: spec·plan은 경로가 달라도 기준 커밋의 내용과 소스 SHA의 내용을 견줍니다. issue-work `--clear`가 `active/issue-<번호>/`에서 `archive/issue-<번호>/`로 옮긴 것과 그 이관에 맞춰 고친 경로 참조는 바뀐 것으로 세지 않습니다.
  - 상태를 가르는 기록: `이관`은 plan `테스트 계획`에서 그 AC 줄의 `확인` 칸에 `이관`으로 시작하는 값이 적힌 AC입니다(issue-work 완료 확인이 적습니다). 리포트 행의 AC 문장은 `완료의 정의 항목` 칸이고, 대조 목록의 AC 문장은 spec AC 행에서 `AC<n>: ` 뒤부터 행 끝 `(R<n>)` 앞까지입니다. 두 문장은 앞뒤 공백을 빼고 글자 그대로 견주며, 표 칸의 `\|`는 `|`로 읽습니다. 체크 표시나 `확인` 칸만 바뀐 AC는 문장이 같아 리포트 판정을 그대로 씁니다.
  - 근거 열에는 plan `테스트 계획`이 그 AC에 적은 테스트와 최종 감사 리포트 판정을 적습니다. `테스트로 못 보는 항목`에 있는 줄은 누가 보는지를 적고, 사용자가 확인한 줄은 확인 날짜도 적습니다. `이관` AC는 표지의 원장 항목이나 이슈 번호를 적고, 표지 뒤에 남긴 날짜도 확인 날짜로 옮깁니다. `검증 뒤 변경`에서 바뀌었거나 비교하지 못해 `미검증`이 된 AC는 기준 커밋과 바뀐 파일(많으면 대표 파일과 개수)이나 비교하지 못한 이유를 적습니다.
  - 실행 증거: 대조 목록이 비어 `없음`을 적은 PR은 첫 화면 요약 줄을 `없음` 그대로 두고, 접기 안 `완료의 정의 대조 표` 자리에 실행한 테스트 명령과 결과를 적습니다.
    - 대화와 작업 기록(issue-work summary 등)에 이미 있는 실행 결과만 옮깁니다. git-pr은 테스트를 실행하지 않습니다.
    - 형식은 머리 행 `| 명령 | 결과 | 실행 커밋 |` 표입니다. 실행 커밋 칸은 짧은 SHA이고, 2단계에서 고정한 기준 SHA와 다르면 버리지 않고 SHA 뒤에 `(기준 SHA와 다름)`을 붙입니다.
    - 실행 커밋을 확인할 수 없는 기록(커밋 전 작업 트리에서 실행했거나 출력에 SHA가 없는 기록)도 옮기고 실행 커밋 칸에 `미확인`을 적습니다. SHA를 추정해 적지 않습니다.
    - 옮길 실행 기록이 없으면 표 대신 `실행 기록 없음` 한 줄을 적습니다.
EOF
)

# check_run_evidence <SKILL.md> → `완료의 정의 대조` 항목 블록이 기대 행 목록과 순서까지 같지 않으면 위반
check_run_evidence() {
  local d
  d=$(diff <(printf '%s\n' "$DOD_WANT") <(dod_blk "$1") | grep -E '^[<>]' | tr '\n' ' ')
  [ -z "$d" ] || echo "실행 증거 문장: 기대 목록과 다름 [$d]"
}

# ev_note <템플릿> → 첫 이슈 섹션 `#### 완료의 정의 대조 표` 아래(다음 `#### ` 앞) `<!--`로 시작하는 행
ev_note() {
  awk '/^### Issue: / { n++ } n == 1 && /^#### / { s = ($0 ~ /^#### 완료의 정의 대조 표$/); next }
       n == 1 && s && /^<!--/' "$1"
}

# check_run_evidence_tpl <템플릿> → 대조 표 자리의 AC 없는 PR 형식 주석이 정확히 1개이고 표 머리와 `실행 기록 없음`이 있으며
# 그 행이 `-->`로 끝난다
check_run_evidence_tpl() {
  local l n p
  l=$(ev_note "$1")
  n=$(printf '%s' "$l" | grep -c .)
  [ "$n" -eq 1 ] || echo "실행 증거 템플릿: 주석 행 ${n}개 (기대 1개)"
  for p in '| 명령 | 결과 | 실행 커밋 |' '실행 기록 없음'; do
    printf '%s\n' "$l" | grep -F -- "$p" > /dev/null || echo "실행 증거 템플릿: [$p] 없음"
  done
  n=$(printf '%s\n' "$l" | grep -c -- '-->$')
  [ "$n" -eq "$(printf '%s' "$l" | grep -c .)" ] || echo "실행 증거 템플릿: [-->]로 끝나지 않는 주석 행 있음"
}

EV="$TMP/run-evidence"
mkdir -p "$EV"

# ev <검사 함수> <기대> <설명> <원본> <사본> — 사본이 원본과 같으면 변형이 실패한 것이라 NOT OK 로 센다.
ev() {
  if cmp -s "$4" "$5"; then ng "실행 증거: $3 (사본이 원본과 같음)"; return; fi
  assert_rule "$1" "$2" "실행 증거: $3" "$5"
}

assert_rule check_run_evidence     pass '실행 증거: 실제 SKILL.md 완료의 정의 대조 항목 통과' "$SKILL"
assert_rule check_run_evidence_tpl pass '실행 증거: 실제 템플릿 대조 표 자리 주석 통과'       "$PR_TPL"

# SKILL.md: 닫힌 목록. 행 삭제, 글자 추가, 인접 행 교환, 목록 밖 행 추가(`실행 기록`·`실행 커밋` 낱말 없음).
awk '!/^    - 대화와 작업 기록\(issue-work summary 등\)에 /' "$SKILL" > "$EV/s-del-row.md"
awk '/^    - 옮길 실행 기록이 없으면 / { $0 = $0 " 예외는 없습니다." } { print }' "$SKILL" > "$EV/s-add-chars.md"
awk '/^    - 형식은 머리 행 `\| 명령 / { held = $0; next } { print }
     /^    - 실행 커밋을 확인할 수 없는 / && held != "" { print held; held = "" }' "$SKILL" > "$EV/s-swap.md"
awk '{ print } /^    - 옮길 실행 기록이 없으면 / { print "    - 표가 길면 접기 안에 다시 접어 둡니다." }' "$SKILL" > "$EV/s-extra.md"
ev check_run_evidence '실행 증거 문장' 'SKILL.md 출처 행 삭제 격추'                     "$SKILL" "$EV/s-del-row.md"
ev check_run_evidence '실행 증거 문장' 'SKILL.md 실행 기록 없음 행 글자 추가 격추'        "$SKILL" "$EV/s-add-chars.md"
ev check_run_evidence '실행 증거 문장' 'SKILL.md 형식 행과 미확인 행 교환 격추'           "$SKILL" "$EV/s-swap.md"
ev check_run_evidence '실행 증거 문장' 'SKILL.md 목록 밖 행 추가 격추'                   "$SKILL" "$EV/s-extra.md"

# 템플릿: 주석 삭제, 표 머리 문구 삭제, 중복.
awk '!(/^<!--/ && index($0, "| 명령 | 결과 | 실행 커밋 |"))' "$PR_TPL" > "$EV/t-del.md"
awk '/^<!--/ && index($0, "| 명령 | 결과 | 실행 커밋 |") { sub(/\| 명령 \| 결과 \| 실행 커밋 \|/, "") } { print }' "$PR_TPL" > "$EV/t-no-head.md"
awk '{ print } /^<!--/ && index($0, "| 명령 | 결과 | 실행 커밋 |") { print }' "$PR_TPL" > "$EV/t-dup.md"
ev check_run_evidence_tpl '실행 증거 템플릿' '템플릿 주석 삭제 격추'        "$PR_TPL" "$EV/t-del.md"
ev check_run_evidence_tpl '실행 증거 템플릿' '템플릿 표 머리 문구 삭제 격추' "$PR_TPL" "$EV/t-no-head.md"
ev check_run_evidence_tpl '실행 증거 템플릿' '템플릿 주석 중복 격추'        "$PR_TPL" "$EV/t-dup.md"
# 주석의 닫는 `-->`만 지운 변형 (최종 감사 1차 F-2)
awk '/^<!--/ && index($0, "| 명령 | 결과 | 실행 커밋 |") { sub(/-->$/, "") } { print }' "$PR_TPL" > "$EV/t-no-close.md"
ev check_run_evidence_tpl '실행 증거 템플릿' '템플릿 주석 닫힘 삭제 격추'    "$PR_TPL" "$EV/t-no-close.md"

# --- 로케일 회귀 ----------------------------------------------------------------
#
# bash 의 case 대괄호 범위 `[!0-9a-fA-F]` 는 en_US.UTF-8 에서 `é` 를 `a`~`f` 범위에 넣어 SHA 형식 검사를 통과시킨다.
# 같은 입력을 C.UTF-8 과 en_US.UTF-8 로 한 번씩 헬퍼에 넣어, 표준 출력과 표준 오류를 합친 출력과
# 종료 코드가 같은지 본다. 이 케이스만 헬퍼를 부를 때 로케일을 명시한다.
# en_US.UTF-8 이 없는 머신에서는 비교할 쌍이 없으므로 건너뛴 사실만 남기고 실패로 세지 않는다.

# grep -q 는 첫 일치에서 끝나 locale 이 SIGPIPE 로 죽고, pipefail 아래에서는 파이프라인이 실패가 된다.
# 그래서 -q 를 쓰지 않고 끝까지 읽은 뒤 출력을 버린다.
has_en_us=0
locale -a 2>/dev/null | grep -iE '^en_US\.utf-?8$' > /dev/null && has_en_us=1

flat() { printf '%s' "$1" | tr '\n' ' '; }

# assert_locale_same <설명> <헬퍼 인자...>
assert_locale_same() {
  local desc="$1"; shift
  local out_c out_en rc_c rc_en
  if [ "$has_en_us" -ne 1 ]; then
    ok "$desc — 건너뜀 (en_US.UTF-8 없음)"
    return
  fi
  out_c="$(LC_ALL=C.UTF-8 "$SUBMIT" "$@" 2>&1)"; rc_c=$?
  out_en="$(LC_ALL=en_US.UTF-8 "$SUBMIT" "$@" 2>&1)"; rc_en=$?
  if [ "$rc_c" -eq "$rc_en" ] && [ "$out_c" = "$out_en" ]; then
    ok "$desc"
  else
    ng "$desc (C.UTF-8: rc=$rc_c, 출력: $(flat "$out_c") / en_US.UTF-8: rc=$rc_en, 출력: $(flat "$out_en"))"
  fi
}

# 작업 디렉토리는 위 "제출 가드" 절의 임시 저장소($TMP/work)다.
assert_locale_same '로케일: --expect 가 ébcdef0' --branch main --expect 'ébcdef0'
assert_locale_same '로케일: 로컬 head 일치' --branch main --expect "$main_sha"

# --- 배포 후 확인 줄 (issue #156) ---------------------------------------------------
#
# 첫 화면 `리스크·주의사항` 목록의 셋째 줄 `배포 후 확인:`(템플릿)과 SKILL.md 리스크 항목의 `배포 후 확인` 하위 행,
# 템플릿 대조 표에 운영 의존 예시가 없다는 것이 계약이다. 판정은 issue-0156 plan `테스트 계획` AC9·AC10 줄을 옮긴 것이다.
# 하위 행의 문장 전체와 이슈 본문 조회 행은 위 절의 닫힌 목록(RISK_WANT)이 본다. 이 절은 자리·개수·구절을 따로 본다.
# 문장이 spec D6·D10 과 같은 뜻인지는 교차 감사의 [QD] 몫이다.

DP="$TMP/deploy-check"
mkdir -p "$DP"

DEPLOY_HEAD='  - `배포 후 확인`: '

# check_deploy_line <SKILL.md> <템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_deploy_line() {
  local third n blk item p
  third=$(risk_list "$2" | sed -n 3p)
  case "$third" in ('- 배포 후 확인: '*) ;; (*) echo "배포 후 확인 줄: 셋째 줄이 배포 후 확인이 아님 [$third]" ;; esac
  n=$(first_issue "$2" | awk 'index($0, "- 배포 후 확인: ") == 1 { c++ } END { print c + 0 }')
  [ "$n" -eq 1 ] || echo "배포 후 확인 줄: 템플릿 행 ${n}개 (기대 1개)"
  blk=$(risk_blk "$1")
  n=$(printf '%s\n' "$blk" | H="$DEPLOY_HEAD" awk 'index($0, ENVIRON["H"]) == 1 { c++ } END { print c + 0 }')
  [ "$n" -eq 1 ] || echo "배포 후 확인 줄: SKILL.md 하위 행 ${n}개 (기대 1개)"
  item=$(printf '%s\n' "$blk" | item_of "$DEPLOY_HEAD")
  for p in '이슈 본문 `## 배포 후 확인`의 항목을 옮깁니다' '`; `로 이어' '`배포 후 확인: 없음`' \
           '`배포 후 확인: 조회 실패 (이슈 본문을 직접 확인)`'; do
    printf '%s\n' "$item" | grep -F -- "$p" > /dev/null || echo "배포 후 확인 줄: SKILL.md [$p] 없음"
  done
}

# check_ops_example <템플릿> → 첫 이슈 섹션 대조 표 데이터 행에 `운영`이 든 행과 `미검증` 행이 없다
check_ops_example() {
  dod_tbl "$1" | tail -n +3 | awk -F'|' '{ v = $3; gsub(/^ +| +$/, "", v); a = $2; gsub(/^ +| +$/, "", a)
      if ($0 ~ /운영/) print "운영 의존 예시: 운영이 든 행 [" a "]"
      if (v == "미검증") print "운영 의존 예시: 미검증 행 [" a "]" }'
}

# dp <검사 함수> <기대> <설명> <원본> <사본...> — 사본이 원본과 같으면 변형이 실패한 것이라 NOT OK 로 센다.
dp() {
  local fn="$1" want="$2" desc="$3" orig="$4" copy="$5"; shift 5
  if cmp -s "$orig" "$copy"; then ng "배포 후 확인: $desc (사본이 원본과 같음)"; return; fi
  assert_rule "$fn" "$want" "배포 후 확인: $desc" "$@"
}

assert_rule check_deploy_line pass '배포 후 확인: 실제 SKILL.md·템플릿 통과' "$SKILL" "$PR_TPL"
assert_rule check_ops_example pass '배포 후 확인: 실제 템플릿 대조 표 통과'  "$PR_TPL"

# 템플릿: 셋째 줄의 자리와 개수 (AC9)
awk '!/^- 배포 후 확인: /' "$PR_TPL" > "$DP/t-del.md"
awk '/^- 되돌리기: / && !d { r = $0; d = 1; next } /^- 영향 범위: / && r != "" { m = $0; next }
     /^- 배포 후 확인: / && r != "" { print; print r; print m; r = ""; next } { print }' "$PR_TPL" > "$DP/t-before-revert.md"
awk '/^- 배포 후 확인: / && !done { print "- 배포 직후 캐시 적중률을 확인한다"; done = 1 } { print }' "$PR_TPL" > "$DP/t-fourth.md"
awk '{ print } /^- 배포 후 확인: / && !done { print; done = 1 }' "$PR_TPL" > "$DP/t-dup.md"
dp check_deploy_line '배포 후 확인 줄' '템플릿 줄 삭제 격추'             "$PR_TPL" "$DP/t-del.md"           "$SKILL" "$DP/t-del.md"
dp check_deploy_line '배포 후 확인 줄' '템플릿 줄을 되돌리기 앞으로 옮김 격추' "$PR_TPL" "$DP/t-before-revert.md" "$SKILL" "$DP/t-before-revert.md"
dp check_deploy_line '배포 후 확인 줄' '템플릿 줄을 넷째 줄로 밀기 격추'  "$PR_TPL" "$DP/t-fourth.md"        "$SKILL" "$DP/t-fourth.md"
dp check_deploy_line '배포 후 확인 줄' '템플릿 줄 중복 격추'             "$PR_TPL" "$DP/t-dup.md"           "$SKILL" "$DP/t-dup.md"

# SKILL.md: 하위 행과 구절 (AC9)
awk -v h="$DEPLOY_HEAD" 'index($0, h) != 1' "$SKILL" > "$DP/s-del.md"
dp check_deploy_line '배포 후 확인 줄' 'SKILL.md 하위 행 삭제 격추' "$SKILL" "$DP/s-del.md" "$DP/s-del.md" "$PR_TPL"
awk -v h="$DEPLOY_HEAD" '{ print } index($0, h) == 1 && !done { print; done = 1 }' "$SKILL" > "$DP/s-dup.md"
dp check_deploy_line '배포 후 확인 줄' 'SKILL.md 하위 행 중복 격추' "$SKILL" "$DP/s-dup.md" "$DP/s-dup.md" "$PR_TPL"
i=0
for w in '이슈 본문 `## 배포 후 확인`의 항목을 옮깁니다' '`; `로 이어' '`배포 후 확인: 없음`' \
         '`배포 후 확인: 조회 실패 (이슈 본문을 직접 확인)`'; do
  i=$((i + 1))
  drop_literal "$SKILL" "$w" > "$DP/s-drop-$i.md"
  dp check_deploy_line '배포 후 확인 줄' "SKILL.md [$w] 삭제 격추" "$SKILL" "$DP/s-drop-$i.md" "$DP/s-drop-$i.md" "$PR_TPL"
done

# 닫힌 목록(RISK_WANT)이 이슈 본문 조회 행과 그 하위 행을 덮는지 (AC9, 계획 감사 4차 F-9)
awk '!/^    - 이슈 본문 조회: /' "$SKILL" > "$DP/s-no-fetch.md"
drop_literal "$SKILL" " --repo '<저장소>'" '^    - 이슈 본문 조회: ' > "$DP/s-no-repo.md"
drop_literal "$SKILL" '명령의 종료 코드가 0이 아니면 조회 실패입니다. ' '^    - 이슈 본문 조회: ' > "$DP/s-no-rc.md"
awk '!/^      - 호스트: /' "$SKILL" > "$DP/s-no-host.md"
dp check_risk_item '리스크 항목 문장' 'SKILL.md 이슈 본문 조회 행 삭제 격추'      "$SKILL" "$DP/s-no-fetch.md" "$DP/s-no-fetch.md"
dp check_risk_item '리스크 항목 문장' 'SKILL.md 조회 명령의 --repo 삭제 격추'     "$SKILL" "$DP/s-no-repo.md"  "$DP/s-no-repo.md"
dp check_risk_item '리스크 항목 문장' 'SKILL.md 조회 실패 종료 코드 문장 삭제 격추' "$SKILL" "$DP/s-no-rc.md"    "$DP/s-no-rc.md"
dp check_risk_item '리스크 항목 문장' 'SKILL.md 조회 호스트 행 삭제 격추'         "$SKILL" "$DP/s-no-host.md"  "$DP/s-no-host.md"

# 템플릿 대조 표: 운영 의존 예시 (AC10). 예전 AC3 행으로 되돌린 변형.
OLD_AC3='| AC3: 캐시 불일치로 인한 초과 판매 0건 | 미검증 | 못 보는 항목(사용자 확인 전), 최종 감사 판정 불가(N/A): 운영 데이터가 필요 |'
R="$OLD_AC3" awk '/^\| AC3: / { $0 = ENVIRON["R"] } { print }' "$PR_TPL" > "$DP/t-old-ac3.md"
dp check_ops_example '운영 의존 예시' '예전 AC3 행 되돌리기 격추' "$PR_TPL" "$DP/t-old-ac3.md" "$DP/t-old-ac3.md"

# --- 이슈 참조 표기 (issue #162) ------------------------------------------------------
#
# `### [PR 헤더] 이슈 목록` 소절의 이슈 참조 표기 규칙(같은 저장소 `#n`, 다른 저장소 `소유자/저장소#n`, 호스트가 다른
# 이슈 URL, 판정할 수 없을 때, 적용 위치)과 이슈 헤더 설명의 참조 문장, 템플릿의 다른 저장소 이슈 예시가 계약이다.
# 조항의 뜻이 spec D1·D4·D7과 같은지는 판정하지 않는다 (이슈 spec 의 [QD] 몫).

IR="$TMP/issue-ref"
mkdir -p "$IR"

# ref_sec <SKILL.md> → `### [PR 헤더] 이슈 목록` 다음 행부터 다음 `### ` 앞까지
ref_sec() { awk '/^### \[PR 헤더\] 이슈 목록$/ { f = 1; next } f && /^### / { exit } f' "$1"; }

# 이슈 참조 표기 행: 행 머리와 그 행에 있어야 할 조각
IR_ROWS='**이슈 참조 표기**: |이슈 목록과 이슈 헤더
- **같은 저장소 이슈**: |`#n`으로 적습니다
- **다른 저장소 이슈**: |`소유자/저장소#n`으로 적습니다
- **호스트가 다른 이슈**: |이슈 URL
- **판정할 수 없을 때**: |받은 참조의 형식을 그대로 둡니다
- **적용 위치**: |PR 제목
- **이슈의 저장소**: |대소문자를 구분하지 않고'

# check_issue_ref <SKILL.md> <템플릿> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_issue_ref() {
  local sec head frag line tok_l tok_h
  sec=$(ref_sec "$1")
  while IFS='|' read -r head frag; do
    line=$(printf '%s\n' "$sec" | H="$head" awk 'index($0, ENVIRON["H"]) == 1' | head -1)
    if [ -z "$line" ]; then echo "표기 조항: [$head] 행 없음"
    else
      case "$line" in *"$frag"*) ;; *) echo "표기 조항: [$head] 행에 [$frag] 없음" ;; esac
    fi
  done <<ROWS
$IR_ROWS
ROWS
  printf '%s\n' "$sec" | grep -F -- '- **판정할 수 없을 때**: ' | grep -qF -- '같은 저장소인지 판정할 수 없으면' \
    || echo "표기 조항: 판정할 수 없을 때의 표기 문장 없음"
  # `grep -q`는 먼저 끝나 pipefail 아래에서 앞 명령의 SIGPIPE를 실패로 읽으므로 끝까지 읽는다.
  issue_sec "$1" | grep -F -- '`[PR 헤더] 이슈 목록`의 이슈 참조 표기를 따릅니다' > /dev/null || echo "헤더 참조: 이슈 헤더 설명에 표기 규칙 참조 없음"
  tok_l=$(awk '/^## 이슈 목록$/ { s = 1; next } s && !/^- / { exit } s' "$2" \
          | sed -nE 's/^- ([A-Za-z0-9_-]+\/[A-Za-z0-9._-]+#[0-9]+) - .*/\1/p' | head -1)
  tok_h=$(sed -nE 's/^### Issue: ([A-Za-z0-9_-]+\/[A-Za-z0-9._-]+#[0-9]+) - .*/\1/p' "$2" | head -1)
  [ -n "$tok_l" ] || echo "템플릿 예시: 이슈 목록에 소유자/저장소#n 예시 없음"
  [ -n "$tok_h" ] || echo "템플릿 예시: 이슈 헤더에 소유자/저장소#n 예시 없음"
  [ -z "$tok_l" ] || [ -z "$tok_h" ] || [ "$tok_l" = "$tok_h" ] || echo "템플릿 예시: 이슈 목록 [$tok_l]과 이슈 헤더 [$tok_h]가 다른 이슈"
  awk '/^## 이슈 목록$/ { s = 1; next } s && !/^- / { exit } s' "$2" | grep -qE '^- #123 - ' \
    || echo "같은 저장소 예시: 이슈 목록에 #123 없음"
  grep -qE '^### Issue: #123 - ' "$2" || echo "같은 저장소 예시: 이슈 헤더에 #123 없음"
}

assert_rule check_issue_ref pass '이슈 참조 표기: 실제 SKILL.md·템플릿 통과' "$SKILL" "$PR_TPL"

# assert_moved <이름> <사본> <옮긴 행> <소절 함수> → 옮긴 행이 사본 전체에 1개이고 원래 소절 안에 0개인지 확인
# 이동 사본이 행을 지우기만 하면 이동 격추가 삭제 격추와 같은 것을 보게 되므로 격추 검사 전에 확인한다.
assert_moved() {
  local all in
  all=$(grep -cxF -- "$3" "$2")
  in=$("$4" "$2" | grep -cxF -- "$3")
  if [ -n "$3" ] && [ "$all" = 1 ] && [ "$in" = 0 ]; then ok "$1"
  else ng "$1 (사본 전체 ${all}개·소절 안 ${in}개, 기대 1개·0개)"; fi
}

i=0
while IFS='|' read -r head frag; do
  i=$((i + 1))
  H="$head" awk 'index($0, ENVIRON["H"]) != 1' "$SKILL" > "$IR/s-del-$i.md"
  # 행 머리는 `**`·`[` 같은 정규식 문자를 담아 drop_literal 의 행 정규식으로 넘기지 않고 문자열로 견준다.
  H="$head" F="$frag" awk 'index($0, ENVIRON["H"]) == 1 { while ((k = index($0, ENVIRON["F"]))) $0 = substr($0, 1, k - 1) substr($0, k + length(ENVIRON["F"])) } { print }' \
    "$SKILL" > "$IR/s-frag-$i.md"
  H="$head" awk 'index($0, ENVIRON["H"]) == 1 && !held { held = $0; next } { print } END { print ""; print held }' \
    "$SKILL" > "$IR/s-moved-$i.md"
  assert_moved "이슈 참조 표기: [$head] 행의 이동 사본이 행을 소절 밖으로 옮김" "$IR/s-moved-$i.md" \
    "$(H="$head" awk 'index($0, ENVIRON["H"]) == 1 { print; exit }' "$SKILL")" ref_sec
  assert_rule check_issue_ref '표기 조항' "이슈 참조 표기: [$head] 행 삭제 격추" "$IR/s-del-$i.md" "$PR_TPL"
  assert_rule check_issue_ref '표기 조항' "이슈 참조 표기: [$head] 행의 [$frag] 삭제 격추" "$IR/s-frag-$i.md" "$PR_TPL"
  assert_rule check_issue_ref '표기 조항' "이슈 참조 표기: [$head] 행의 소절 밖 이동 격추" "$IR/s-moved-$i.md" "$PR_TPL"
done <<ROWS
$IR_ROWS
ROWS

drop_literal "$SKILL" '같은 저장소인지 판정할 수 없으면' > "$IR/s-no-undecided.md"
assert_rule check_issue_ref '표기 조항' '이슈 참조 표기: 판정할 수 없을 때의 표기 문장 삭제 격추' "$IR/s-no-undecided.md" "$PR_TPL"
drop_literal "$SKILL" '`[PR 헤더] 이슈 목록`의 이슈 참조 표기를 따릅니다' > "$IR/s-no-hdr.md"
assert_rule check_issue_ref '헤더 참조' '이슈 참조 표기: 이슈 헤더 설명의 참조 문장 삭제 격추' "$IR/s-no-hdr.md" "$PR_TPL"
# 삽입 위치가 문장보다 앞에 있어, 문장을 먼저 읽어 두고 넘겨야 지우기만 한 사본이 되지 않는다.
L="$(grep -F -- '`[PR 헤더] 이슈 목록`의 이슈 참조 표기를 따릅니다' "$SKILL" | head -1)" \
  awk '$0 == ENVIRON["L"] { next } { print } /^단일 이슈인 경우에도 동일하게 작성합니다\.$/ { print ENVIRON["L"] }' \
  "$SKILL" > "$IR/s-hdr-moved.md"
assert_moved '이슈 참조 표기: 이슈 헤더 참조 문장의 이동 사본이 문장을 소절 밖으로 옮김' "$IR/s-hdr-moved.md" \
  "$(grep -F -- '`[PR 헤더] 이슈 목록`의 이슈 참조 표기를 따릅니다' "$SKILL" | head -1)" issue_sec
assert_rule check_issue_ref '헤더 참조' '이슈 참조 표기: 이슈 헤더 참조 문장의 소절 밖 이동 격추' "$IR/s-hdr-moved.md" "$PR_TPL"

sed -E 's/^(- |### Issue: )[A-Za-z0-9_-]+\/[A-Za-z0-9._-]+#([0-9]+) - /\1#\2 - /' "$PR_TPL" > "$IR/t-revert.md"
assert_rule check_issue_ref '템플릿 예시' '이슈 참조 표기: 템플릿 예시를 #n으로 되돌린 사본 격추' "$SKILL" "$IR/t-revert.md"
sed -E 's/^(### Issue: )[A-Za-z0-9_-]+\/[A-Za-z0-9._-]+#([0-9]+) - /\1#\2 - /' "$PR_TPL" > "$IR/t-revert-h.md"
assert_rule check_issue_ref '템플릿 예시' '이슈 참조 표기: 템플릿 이슈 헤더 예시만 되돌린 사본 격추' "$SKILL" "$IR/t-revert-h.md"
sed -E 's/^(- [A-Za-z0-9_-]+\/[A-Za-z0-9._-]+#)([0-9]+) - /\19\2 - /' "$PR_TPL" > "$IR/t-mismatch.md"
assert_rule check_issue_ref '템플릿 예시' '이슈 참조 표기: 이슈 목록과 이슈 헤더 예시가 다른 이슈인 사본 격추' "$SKILL" "$IR/t-mismatch.md"
sed -E 's/^(- |### Issue: )#123 - /\1#999 - /' "$PR_TPL" > "$IR/t-no-123.md"
assert_rule check_issue_ref '같은 저장소 예시' '이슈 참조 표기: 템플릿 #123 예시 삭제 격추' "$SKILL" "$IR/t-no-123.md"

# --- PR 제목의 이슈 참조 표기 (issue #162) ---------------------------------------------
#
# `## PR 제목` 안 첫 배포 유형 소절 앞의 이슈 번호 나열 표기 행과 `### 2. 메시지 작성` 안의 파일 이름 번호 규칙이 계약이다.
# 표기가 이슈 목록 규칙과 같은 저장소 판정을 쓰는지는 판정하지 않는다 (이슈 spec 의 [QD] 몫).

TR="$TMP/title-ref"
mkdir -p "$TR"

# title_head <SKILL.md> → `## PR 제목` 다음 행부터 첫 `### ` 앞까지
title_head() { awk '/^## PR 제목$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1"; }
# msg_sec <SKILL.md> → `### 2. 메시지 작성` 다음 행부터 다음 `### `·`## ` 앞까지
msg_sec() { awk '/^### 2\. 메시지 작성$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1"; }

TR_HEAD='**이슈 번호 나열**: '
TR_FRAGS='`[PR 헤더] 이슈 목록`의 이슈 참조 표기
`소유자/저장소#n`
호스트가 다른 이슈도 `소유자/저장소#n`으로 적습니다'
TR_FILE='저장소를 떼고 번호만 씁니다'

# check_title_ref <SKILL.md> → 위반 항목을 한 줄씩 출력 (0건이면 통과)
check_title_ref() {
  local line frag
  line=$(title_head "$1" | H="$TR_HEAD" awk 'index($0, ENVIRON["H"]) == 1' | head -1)
  if [ -z "$line" ]; then echo "제목 표기 조항: [$TR_HEAD] 행 없음"
  else
    while IFS= read -r frag; do
      case "$line" in *"$frag"*) ;; *) echo "제목 표기 조항: [$frag] 없음" ;; esac
    done <<FRAGS
$TR_FRAGS
FRAGS
  fi
  msg_sec "$1" | grep -F -- 'pr-<이슈번호>-' | grep -qF -- "$TR_FILE" || echo "파일 이름 번호: [$TR_FILE] 없음"
}

assert_rule check_title_ref pass 'PR 제목 이슈 참조 표기: 실제 SKILL.md 통과' "$SKILL"

H="$TR_HEAD" awk 'index($0, ENVIRON["H"]) != 1' "$SKILL" > "$TR/s-del.md"
assert_rule check_title_ref '제목 표기 조항' 'PR 제목 이슈 참조 표기: 표기 행 삭제 격추' "$TR/s-del.md"
H="$TR_HEAD" awk 'index($0, ENVIRON["H"]) == 1 && !held { held = $0; next } { print }
                  /^### 단일 배포/ && held != "" { print ""; print held; held = "x" }' "$SKILL" > "$TR/s-moved.md"
assert_rule check_title_ref '제목 표기 조항' 'PR 제목 이슈 참조 표기: 표기 행을 첫 배포 유형 소절 안으로 이동 격추' "$TR/s-moved.md"
i=0
while IFS= read -r frag; do
  i=$((i + 1))
  H="$TR_HEAD" F="$frag" awk 'index($0, ENVIRON["H"]) == 1 { while ((k = index($0, ENVIRON["F"]))) $0 = substr($0, 1, k - 1) substr($0, k + length(ENVIRON["F"])) } { print }' \
    "$SKILL" > "$TR/s-frag-$i.md"
  assert_rule check_title_ref '제목 표기 조항' "PR 제목 이슈 참조 표기: [$frag] 삭제 격추" "$TR/s-frag-$i.md"
done <<FRAGS
$TR_FRAGS
FRAGS
drop_literal "$SKILL" "$TR_FILE" > "$TR/s-no-file.md"
assert_rule check_title_ref '파일 이름 번호' 'PR 제목 이슈 참조 표기: 파일 이름 번호 문장 삭제 격추' "$TR/s-no-file.md"
F="$TR_FILE" awk 'index($0, ENVIRON["F"]) { held = $0; next } { print } END { print ""; print held }' "$SKILL" > "$TR/s-file-moved.md"
assert_rule check_title_ref '파일 이름 번호' 'PR 제목 이슈 참조 표기: 파일 이름 번호 문장의 메시지 작성 단계 밖 이동 격추' "$TR/s-file-moved.md"

# --- 위임 경로 제출 (issue #169) -----------------------------------------------------------
#
# issue-work 위임 경로 이슈의 드래프트 PR만 메시지 승인 질의 없이 제출하고 그 밖의 PR은 승인을 받는다(AC9).
# 위임 경로 PR의 판정(두 조건의 닫힌 목록)·이슈 문서 찾기·질의 처리는 `## PR 제출` 머리(1단계 앞)에 두고,
# 1~4단계에는 그 단계에서 달라지는 것만 `- **위임 경로**: ` 행 하나로 둔다. 4단계 원장 해소 기재·임시 파일 정리에는
# 그 항목 아래 `  - **위임 경로**: ` 하위 행을 하나씩 둔다. 승인 게이트를 생략하지 않는다는 문장(description·개요·
# 3단계·`--draft`·실행 절차 7)에는 예외 문구를 둔다. 문구는 자리(머리·단계·항목) 범위 안에서만 센다.

DS="$TMP/delegate-submit"
mkdir -p "$DS"

DP_INTRO_HEAD='- **위임 경로 PR**: '
DP_INTRO_TEXT=('issue-work 위임 경로로 진행한 이슈의 PR은 아래 두 조건을 모두 채울 때만 위임 경로 PR로 봅니다'
               '하나라도 채우지 못하면 위임 경로 PR이 아니고 지금처럼 승인을 받습니다'
               'git-pr은 issue-work를 호출하지 않고 이슈 문서만 읽습니다')
DP_COND_NAMES='같은 저장소 이슈|모든 이슈가 위임|'
DP_COND_SUB=('  - 같은 저장소 이슈: |PR이 다루는 이슈가 모두 같은 저장소 이슈(`#n`)입니다'
             '  - 같은 저장소 이슈: |다른 저장소 이슈(`소유자/저장소#n`·이슈 URL)가 하나라도 있으면 위임 경로 PR이 아닙니다'
             '  - 모든 이슈가 위임: |이슈마다 summary `진행 경로` 줄 값이 `위임`입니다'
             '  - 모든 이슈가 위임: |통합 배포에서 위임이 아닌 이슈가 하나라도 섞이면 위임 경로 PR이 아닙니다')
DP_DOC_HEAD='- **이슈 문서 찾기**: '
DP_DOC_TEXT=('`.ai/90_issues/archive/issue-<번호>/`에서 먼저 찾고, 없으면 `.ai/90_issues/active/issue-<번호>/`에서 찾습니다'
             'summary를 찾지 못하면 위임 경로 PR이 아닙니다')
DP_ASK_HEAD='- **위임 경로 PR의 질의**: '
DP_ASK_TEXT=('값을 정하지 못해 묻는 질의(베이스 브랜치 감지 실패, 같은 저장소 판정 불가, 포크 저장소)와 4단계의 중단 뒤 별도 승인은 그대로 거칩니다'
             '승인 질의 없이 제출하는 PR은 위임 경로 PR의 드래프트 PR뿐입니다')
DP_STEP_HEAD='- **위임 경로**: '
DP_S1=('위임 경로 PR은 유형을 묻지 않고 드래프트로 정합니다'
       '작성자가 정식 PR을 명시해 요청하면 위임 경로 PR로 보지 않고 3단계 승인을 받습니다')
DP_S2=('위임 경로 PR은 미커밋 변경이 있어도 묻지 않고 미커밋 변경을 제외하고 진행합니다')
DP_S3=('위임 경로 PR은 이 단계의 승인 질의 없이 제출합니다' '제시 내용은 질의 대신 보고로 남깁니다'
       '원격 head가 로컬과 다를 때(미게시·로컬 앞섬)의 push와 대상 원격은 위임 승인에 포함합니다')
DP_S4=('위임 경로 PR도 대상 저장소 재확인과 SHA 확인을 그대로 합니다'
       '원격이 갈라져 강제 push가 필요하거나 확인이 실패하면 생성을 중단하고 상태를 알린 뒤 별도 승인을 받습니다'
       '이 중단은 git-pr의 별도 승인으로 끝나며 issue-work 위임 경로의 중단 뒤 절차는 적용하지 않습니다')
DP_SUB_HEAD='  - **위임 경로**: '
DP_LEDGER_HEAD='- **원장 해소 기재는 보고 다음입니다.**'
DP_LEDGER=('위임 경로 PR은 원장 해소 기재를 하지 않습니다' '문서 동기화 점검에서 종결을 승인받은 항목이 없기 때문입니다')
DP_TMPF_HEAD='- **임시 파일 정리는 마지막입니다.**'
DP_TMPF=('위임 경로 PR은 삭제를 묻지 않고 보존합니다')
DP_GATE_DESC='issue-work 위임 경로 이슈의 드래프트 PR만 예외'
DP_GATE_OV='예외는 issue-work 위임 경로로 진행한 이슈의 드래프트 PR뿐이며'
DP_GATE_S3_LINE='**승인 게이트는 유형·옵션과 무관하게 생략할 수 없습니다.**'
DP_GATE_S3='예외는 아래 `위임 경로` 항목뿐입니다'
DP_GATE_DRAFT='위임 경로 PR의 예외는 옵션과 무관하게 "PR 제출"의 `위임 경로 PR`을 따릅니다'
DP_GATE_RUN='위임 경로 PR은 승인 질의 없이 생성한다'
# 2회차(최종 감사 1차 F-1·F-2, 계획 감사 4차 F-12·F-14): 판정 시점 문장 넷과 AC 판정 실행 조건. 조건 이름 목록은 그대로 둔다.
DP_TIMING=('판정은 1단계 전에 하며, '
           '이슈 목록을 처음 만들 때(2단계에서 기준을 고정한 뒤, 1단계에서 정한 베이스로 목록이 1단계 전과 달라진 경우 포함)와 다시 만들 때(2단계를 다시 하거나 3단계에서 베이스·소스 브랜치가 바뀔 때)마다 다시 판정합니다'
           '다시 한 판정에서 위임 경로 PR이 아니게 되면 1단계 유형 확인과 3단계 승인을 거칩니다'
           '한 번 위임 경로 PR이 아니라고 판정한 PR은 다시 판정해도 위임 경로 PR로 바꾸지 않고 끝까지 승인을 받습니다')
DP_RUN_HEAD='  - 모든 이슈가 위임: '
# 2회차(최종 감사 1차 F-3, 계획 감사 4차 F-13): PR 본문 규칙은 위임 경로 이슈 단위, 승인 생략은 위임 경로 PR. 정의는 이 묶음만 검사한다.
DP_ISSUE_HEAD='- **위임 경로 이슈**: '
DP_ISSUE_TEXT=('같은 저장소 이슈(`#n`)이고 summary `진행 경로` 줄 값이 `위임`인 이슈입니다'
               '이슈 섹션 본문 규칙(목적·범위의 위임 안내, 리뷰어 확인 요청의 구체화 결정, 완료의 정의 대조의 위임 경로 대조 근거, 이번 PR에서 하지 않는 것의 건너뛴 목록)은 위임 경로 이슈마다 그 이슈 섹션에 적용합니다'
               '위임이 아닌 이슈와 함께 올리거나 정식 PR을 명시해 위임 경로 PR이 아니어도 같습니다'
               '승인·질의 생략은 위임 경로 PR에만 적용합니다')
DP_RUN_COND=('이슈마다 plan `테스트 계획`에 줄이 하나 이상 있고 모든 줄의 `확인` 칸이 `위임 실행 <짧은 SHA>`여야 합니다'
             'AC 판정이 실패한 채 git-pr을 따로 실행해도 승인 질의 없이 제출하지 않기 위해서입니다')
# 3회차(최종 감사 2차 F-9·F-10, 계획 감사 6차 F-17): AC별 줄 조건과 위임 기록의 유효 범위. 기존 배열은 그대로 둔다.
DP_RUN_AC=('spec 완료의 정의의 AC마다 그 AC의 줄이 하나 이상 있어야 합니다'
           'spec을 찾지 못하거나 AC 행이 없으면 위임 경로 PR이 아닙니다')
DP_DOC_SCOPE=('찾은 summary 파일이 그 판정에서 이슈 목록을 만든 diff(`<베이스>...<소스 SHA>`)에 들어 있지 않으면 `진행 경로` 값을 읽지 않고 위임이 아닌 것으로 봅니다'
              '이 범위는 위임 경로 PR 판정과 `위임 경로 이슈`에 똑같이 적용합니다')

# dp_intro <SKILL.md> → `## PR 제출` 다음 행부터 첫 `### ` 앞까지
dp_intro() { awk '/^## PR 제출$/ { f = 1; next } f && /^#{2,3} / { exit } f' "$1"; }
# dp_step <SKILL.md> <번호> → `## PR 제출`의 `### <번호>. ` 소절
dp_step() { awk -v h="### $2. " 'index($0, h) == 1 { f = 1; next } f && /^#{2,3} / { exit } f' "$1"; }
# dp_sec <SKILL.md> <제목 행> → 그 제목 행 다음부터 다음 `## `·`### ` 앞까지
dp_sec() { awk -v h="$2" '$0 == h { f = 1; next } f && /^#{2,3} / { exit } f' "$1"; }
# dp_span <행 머리> → 표준 입력에서 그 머리 행부터, 빈 줄을 건너뛰며 머리보다 깊이 들여쓴 행까지
dp_span() {
  awk -v l="$1" 'BEGIN { match(l, /^ */); d = RLENGTH }
    index($0, l) == 1 { s = 1; print; next }
    s { if ($0 == "") { print; next } match($0, /^ */); if (RLENGTH > d) print; else s = 0 }'
}
# dp_count <내용> <행 머리> → 그 머리로 시작하는 행 수
dp_count() { printf '%s\n' "$1" | awk -v l="$2" 'index($0, l) == 1 { n++ } END { print n + 0 }'; }
# dp_need <내용> <판정> <자리> <문구…> → 없는 문구를 판정 이름으로 시작하는 한 줄씩 출력
dp_need() {
  local c="$1" j="$2" w="$3" p
  shift 3
  for p in "$@"; do printf '%s\n' "$c" | grep -F -- "$p" > /dev/null || echo "$j: ${w}에 [$p] 없음"; done
}
# dp_one <내용> <판정> <자리> <행 머리> → 그 머리 행이 1개가 아니면 위반 1줄
dp_one() {
  local n
  n=$(dp_count "$1" "$4")
  [ "$n" -eq 1 ] || echo "$2: ${3}의 [$4] 행 ${n}개 (기대 1개)"
}

# check_dlg_submit <SKILL.md> → 위반 항목을 판정 이름으로 시작하는 한 줄씩 출력 (0건이면 통과)
check_dlg_submit() {
  local f="$1" intro it got e n sec
  intro=$(dp_intro "$f")
  dp_one "$intro" '위임 판정' 'PR 제출 머리' "$DP_INTRO_HEAD"
  dp_one "$intro" '위임 판정' 'PR 제출 머리' "$DP_DOC_HEAD"
  dp_one "$intro" '위임 판정' 'PR 제출 머리' "$DP_ASK_HEAD"
  dp_one "$intro" '위임 판정' 'PR 제출 머리' "$DP_ISSUE_HEAD"
  dp_need "$(printf '%s\n' "$intro" | dp_span "$DP_ISSUE_HEAD")" '위임 판정' '위임 경로 이슈 항목' "${DP_ISSUE_TEXT[@]}"
  it=$(printf '%s\n' "$intro" | dp_span "$DP_INTRO_HEAD")
  dp_need "$it" '위임 판정' '위임 경로 PR 항목' "${DP_INTRO_TEXT[@]}"
  got=$(printf '%s\n' "$it" | awk 'NR > 1 && /^ +- / { l = $0; sub(/^ +- /, "", l); sub(/: .*/, "", l); printf "%s|", l }')
  [ "$got" = "$DP_COND_NAMES" ] || echo "위임 판정: 조건 목록 [$got]"
  for e in "${DP_COND_SUB[@]}"; do
    dp_need "$(printf '%s\n' "$it" | dp_span "${e%%|*}")" '위임 판정' "[${e%%|*}] 하위 항목" "${e#*|}"
  done
  dp_need "$it" '위임 판정' '위임 경로 PR 항목' "${DP_TIMING[@]}"
  dp_need "$(printf '%s\n' "$it" | dp_span "$DP_RUN_HEAD")" '위임 판정' "[$DP_RUN_HEAD] 하위 항목" "${DP_RUN_COND[@]}"
  dp_need "$(printf '%s\n' "$it" | dp_span "$DP_RUN_HEAD")" '위임 판정' "[$DP_RUN_HEAD] 하위 항목" "${DP_RUN_AC[@]}"
  dp_need "$(printf '%s\n' "$intro" | dp_span "$DP_DOC_HEAD")" '위임 판정' '이슈 문서 찾기 항목' "${DP_DOC_TEXT[@]}"
  dp_need "$(printf '%s\n' "$intro" | dp_span "$DP_DOC_HEAD")" '위임 판정' '이슈 문서 찾기 항목' "${DP_DOC_SCOPE[@]}"
  dp_need "$(printf '%s\n' "$intro" | dp_span "$DP_ASK_HEAD")" '위임 판정' '위임 경로 PR의 질의 항목' "${DP_ASK_TEXT[@]}"
  for n in 1 2 3 4; do
    sec=$(dp_step "$f" "$n")
    dp_one "$sec" '단계 예외' "${n}단계" "$DP_STEP_HEAD"
    it=$(printf '%s\n' "$sec" | dp_span "$DP_STEP_HEAD")
    case "$n" in
      (1) dp_need "$it" '단계 예외' '1단계 위임 경로 행' "${DP_S1[@]}" ;;
      (2) dp_need "$it" '단계 예외' '2단계 위임 경로 행' "${DP_S2[@]}" ;;
      (3) dp_need "$it" '단계 예외' '3단계 위임 경로 행' "${DP_S3[@]}" ;;
      (4) dp_need "$it" '단계 예외' '4단계 위임 경로 행' "${DP_S4[@]}" ;;
    esac
  done
  sec=$(dp_step "$f" 4)
  it=$(printf '%s\n' "$sec" | dp_span "$DP_LEDGER_HEAD")
  dp_one "$it" '단계 예외' '4단계 원장 해소 기재' "$DP_SUB_HEAD"
  dp_need "$(printf '%s\n' "$it" | dp_span "$DP_SUB_HEAD")" '단계 예외' '원장 해소 기재의 위임 경로 행' "${DP_LEDGER[@]}"
  it=$(printf '%s\n' "$sec" | dp_span "$DP_TMPF_HEAD")
  dp_one "$it" '단계 예외' '4단계 임시 파일 정리' "$DP_SUB_HEAD"
  dp_need "$(printf '%s\n' "$it" | dp_span "$DP_SUB_HEAD")" '단계 예외' '임시 파일 정리의 위임 경로 행' "${DP_TMPF[@]}"
  dp_need "$(grep -E '^description: ' "$f")" '게이트 예외' 'description' "$DP_GATE_DESC"
  dp_need "$(dp_sec "$f" '## 개요')" '게이트 예외' '개요' "$DP_GATE_OV"
  dp_need "$(dp_step "$f" 3 | grep -F -- "$DP_GATE_S3_LINE")" '게이트 예외' '3단계 생략 불가 행' "$DP_GATE_S3"
  dp_need "$(dp_sec "$f" '### `--draft`')" '게이트 예외' '--draft 옵션' "$DP_GATE_DRAFT"
  dp_need "$(dp_sec "$f" '## 실행 절차' | grep -E '^7\. ')" '게이트 예외' '실행 절차 7' "$DP_GATE_RUN"
}

# dp_move <파일> <행 머리> <몇 번째> → 그 머리의 몇 번째 항목(더 깊이 들여쓴 이어지는 행 포함)을 파일 끝으로 옮긴 사본
dp_move() {
  awk -v l="$2" -v k="$3" 'BEGIN { match(l, /^ */); d = RLENGTH }
    index($0, l) == 1 { c++; if (c == k) { s = 1; buf = $0 "\n"; next } }
    s { match($0, /^ */); if ($0 != "" && RLENGTH > d) { buf = buf $0 "\n"; next } s = 0 }
    { print } END { printf "\n%s", buf }' "$1"
}
# dp_case <판정> <설명> <사본> → 사본이 원본과 다를 때만 격추를 확인한다 (같으면 변형이 빗나간 것)
dp_case() {
  if cmp -s "$SKILL" "$3"; then ng "위임 경로 제출: $2 (변형이 원본과 같음)"; return; fi
  assert_rule check_dlg_submit "$1" "위임 경로 제출: $2" "$3"
}

assert_rule check_dlg_submit pass '위임 경로 제출: 실제 SKILL.md 통과' "$SKILL"

for h in "$DP_INTRO_HEAD" "$DP_DOC_HEAD" "$DP_ASK_HEAD" "$DP_ISSUE_HEAD"; do
  dp_move "$SKILL" "$h" 1 > "$DS/mv.md"
  dp_case '위임 판정' "[$h] 항목의 PR 제출 머리 밖 이동 격추" "$DS/mv.md"
done
for n in 1 2 3 4; do
  dp_move "$SKILL" "$DP_STEP_HEAD" "$n" > "$DS/mv.md"
  dp_case '단계 예외' "${n}번째 [$DP_STEP_HEAD] 행의 단계 밖 이동 격추" "$DS/mv.md"
done
for n in 1 2; do
  dp_move "$SKILL" "$DP_SUB_HEAD" "$n" > "$DS/mv.md"
  dp_case '단계 예외' "${n}번째 [$DP_SUB_HEAD] 하위 행의 항목 밖 이동 격추" "$DS/mv.md"
done
awk '{ print } index($0, "  - 모든 이슈가 위임: ") == 1 { print "  - 라벨: 이슈에 `agent-ready` 라벨이 있습니다." }' "$SKILL" > "$DS/cond-extra.md"
dp_case '위임 판정' '조건 목록에 셋째 조건 추가 격추' "$DS/cond-extra.md"
awk 'index($0, "  - 같은 저장소 이슈: ") == 1 { held = $0; next } { print } index($0, "  - 모든 이슈가 위임: ") == 1 && held != "" { print held; held = "" }' \
  "$SKILL" > "$DS/cond-swap.md"
dp_case '위임 판정' '조건 목록 순서 바꿈 격추' "$DS/cond-swap.md"

for p in "${DP_INTRO_TEXT[@]}" "${DP_DOC_TEXT[@]}" "${DP_ASK_TEXT[@]}"; do
  drop_literal "$SKILL" "$p" > "$DS/drop.md"; dp_case '위임 판정' "[$p] 삭제 격추" "$DS/drop.md"
done
for e in "${DP_COND_SUB[@]}"; do
  drop_literal "$SKILL" "${e#*|}" > "$DS/drop.md"; dp_case '위임 판정' "[${e#*|}] 삭제 격추" "$DS/drop.md"
done
for p in "${DP_TIMING[@]}" "${DP_RUN_COND[@]}" "${DP_ISSUE_TEXT[@]}" "${DP_RUN_AC[@]}" "${DP_DOC_SCOPE[@]}"; do
  drop_literal "$SKILL" "$p" > "$DS/drop.md"; dp_case '위임 판정' "[$p] 삭제 격추" "$DS/drop.md"
done
for p in "${DP_S1[@]}" "${DP_S2[@]}" "${DP_S3[@]}" "${DP_S4[@]}" "${DP_LEDGER[@]}" "${DP_TMPF[@]}"; do
  drop_literal "$SKILL" "$p" > "$DS/drop.md"; dp_case '단계 예외' "[$p] 삭제 격추" "$DS/drop.md"
done
for p in "$DP_GATE_DESC" "$DP_GATE_OV" "$DP_GATE_S3" "$DP_GATE_DRAFT" "$DP_GATE_RUN"; do
  drop_literal "$SKILL" "$p" > "$DS/drop.md"; dp_case '게이트 예외' "[$p] 삭제 격추" "$DS/drop.md"
done

# --- 위임 경로 PR 본문 (issue #169) --------------------------------------------------------
#
# 위임 경로 PR의 본문 규칙은 이슈 섹션 첫 화면 항목마다 그 항목 아래 하위 항목 하나로 둔다. 첫 화면 라벨 5개,
# AC 상태 5종, 상태 번호 행 3개는 위 절들이 고정하므로 바꾸지 않는다.
# - 대조 근거(AC10): `완료의 정의 대조`의 상태 번호 목록 뒤 `  - 위임 경로 대조 근거: ` 하위 항목. 이슈 문서는
#   "PR 제출"의 `이슈 문서 찾기`(archive 다음 active)대로 찾는다.
# - 첫 화면(AC11): `목적·범위` 아래 `  - 위임 경로: ` 하위 항목이 목록 첫 줄의 위임 안내 문구를 정한다.
# - 건너뛴 목록(AC12): `이번 PR에서 하지 않는 것` 아래 `  - 위임 경로: ` 하위 항목과 그 아래 대상 셋의 닫힌 목록,
#   `## 문서 동기화 점검`의 `- **위임 경로**: ` 행(질의 없이 권고만 남김, 점검 뒤 첫 화면 줄을 채움).
# - 구체화 확인(AC13): `리뷰어 확인 요청` 아래 `  - 위임 경로: ` 하위 항목(spec `## 변경 이력`의 `구체화` 행).

DB="$TMP/delegate-body"
mkdir -p "$DB"

DB_SUB='  - 위임 경로: '
DB_DOD_HEAD='  - 위임 경로 대조 근거: '
DB_DOD=('최종 감사 리포트가 있는 이슈는 이 근거를 쓰지 않고 위 상태 순서대로 리포트 판정을 씁니다'
        'plan `테스트 계획`에 그 AC의 줄이 하나 이상 있고 모두 `확인` 칸이 `위임 실행 <짧은 SHA>`이며 아래 `검증 뒤 변경`에서 그 줄들의 커밋 뒤에 바뀐 것이 없을 때만 위 상태 순서보다 먼저 `충족`으로 두고'
        '근거 열에 줄의 테스트와 SHA를 적습니다' '하나라도 아니면 위 상태 순서를 따릅니다'
        'SHA는 그 줄이 통과한 커밋을 그대로 쓰고 PR head와 맞추지 않습니다'
        'plan은 "PR 제출"의 `이슈 문서 찾기`대로 찾습니다')
DB_PURPOSE_HEAD='- **목적·범위**: '
DB_PURPOSE=('위임 경로 PR("PR 제출"의 `위임 경로 PR`)은 목록 첫 줄에'
            '`위임 경로: 교차 감사를 생략한 위임 이슈 (완료의 정의 대조는 AC 판정 실행 결과)`를 적습니다')
DB_SKIP_HEAD='- **이번 PR에서 하지 않는 것**: '
DB_SKIP=('위임 경로 PR은 묻지 않고 건너뛴 아래 세 대상을 `건너뛴 <대상>: <항목>` 형식으로 한 줄씩 적습니다'
         '대상이 없으면 `건너뛴 <대상>: 없음`을 적습니다')
DB_SKIP_NAMES='원장 등재|원장 해소 기재|문서 동기화 반영|'
DB_SKIP_SUB=('    - 원장 등재: |spec `### 제외`에서 사유가 `보류`인 항목입니다'
             '    - 원장 등재: |`#### 보류` 묶음이 없는 spec의 항목도 넣고'
             '    - 원장 등재: |`.ai/70_ledger/`에 같은 대상이 이미 등재된 항목은 뺍니다'
             '    - 원장 해소 기재: |문서 동기화 점검의 원장 대조가 종결(해소)을 권고한 항목입니다'
             '    - 문서 동기화 반영: |문서 동기화 점검의 그 밖의 권고입니다')
DB_SYNC_HEAD='- **위임 경로**: '
DB_SYNC=('위임 경로 PR은 스킬 실행과 원장 대조 반영을 묻지 않고 권고만 PR 끝 `## 문서 동기화 점검` 블록에 남깁니다'
         '건너뛴 원장 해소 기재와 문서 동기화 반영은 첫 화면 `이번 PR에서 하지 않는 것`에 적으며'
         '점검을 마친 뒤 그 줄을 채웁니다')
DB_REVIEW_HEAD='- **리뷰어 확인 요청**: '
DB_REVIEW=('위임 경로 PR은 질의 없이 반영한 구체화 결정을 확인 요청에 올립니다'
           '출처는 spec `## 변경 이력`에서 분류가 `구체화`로 시작하는 행이고'
           '행마다 그 결정을 그대로 둬도 되는지 묻는 질문 하나를 씁니다')

# 2회차(최종 감사 1차 F-3·F-6, 계획 감사 4차 F-15): 위임 경로 PR이 아닌 PR의 위임 경로 이슈에도 같은 규칙을 적용한다는 문장,
# 그때 건너뛴 원장 해소 기재·문서 동기화 반영은 `없음`, 원장 등재의 중복 판정 규칙과 issue-work 원본 위치·동기화 안내.
DB_DOD_ISSUE=('위임 경로 PR이 아닌 PR에서도 위임 경로 이슈의 AC는 같은 근거로 대조합니다')
DB_PURPOSE_ISSUE=('위임 경로 PR이 아닌 PR에서도 위임 경로 이슈("PR 제출"의 `위임 경로 이슈`)의 이슈 섹션에는 같은 줄을 적습니다')
# 최종 감사 리포트가 있는 위임 경로 이슈는 안내 줄을 적지 않는다 (issue #178 최종 감사 1차 F-3, D30)
DB_PURPOSE_AUDIT=('최종 감사 리포트가 있는 이슈의 이슈 섹션에는 이 줄을 적지 않습니다' '교차 감사를 받은 이슈라 완료의 정의 대조에 리포트 판정을 쓰기 때문입니다')
DB_REVIEW_ISSUE=('위임 경로 PR이 아닌 PR에서도 위임 경로 이슈의 이슈 섹션에는 같게 올립니다')
DB_SKIP_ISSUE=('위임 경로 PR이 아닌 PR에서도 위임 경로 이슈의 이슈 섹션에는 같은 세 줄을 적습니다'
               '위임 경로 PR이 아니면 문서 동기화 점검이 질의하므로 원장 해소 기재와 문서 동기화 반영은 `없음`을 적습니다')
DB_LEDGER_HEAD='    - 원장 등재: '
DB_LEDGER_DUP=('중복 판정은 보류 항목마다 합니다'
               '이슈 번호(원장 항목 `출처`의 `이슈 #N`)는 `.ai/70_ledger/active/`·`archive/`를 검색하는 범위로만 쓰고'
               '검색한 항목 가운데 그 보류 항목과 같은 대상(제목·내용)을 기록한 항목이 있을 때 그 보류 항목만 뺍니다'
               '이 규칙은 issue-work `SKILL.md` `## 이슈 완료 시` 3단계 `중복 판정`의 사본이며, 원본을 고치면 함께 고칩니다')

# db_sub <SKILL.md> <첫 화면 항목 머리> <하위 머리> → 이슈 섹션 설명에서 그 항목 아래 그 하위 항목 범위
db_sub() { issue_sec "$1" | item_of "$2" | item_of "$3"; }

# check_db_dod <SKILL.md> → 대조 근거 하위 항목이 1개이고 상태 번호 목록 뒤에 있으며 문구가 있다 (0건이면 통과)
check_db_dod() {
  local blk n
  blk=$(dod_blk "$1")
  n=$(dp_count "$blk" "$DB_DOD_HEAD")
  [ "$n" -eq 1 ] || echo "대조 근거: 완료의 정의 대조의 [$DB_DOD_HEAD] 행 ${n}개 (기대 1개)"
  printf '%s\n' "$blk" | H="$DB_DOD_HEAD" awk '/^    3\. / { t = NR } index($0, ENVIRON["H"]) == 1 { at = NR }
    END { if (at && !(t && at > t)) print "대조 근거: 위임 경로 대조 근거가 상태 번호 목록 뒤가 아님" }'
  dp_need "$(printf '%s\n' "$blk" | item_of "$DB_DOD_HEAD")" '대조 근거' '위임 경로 대조 근거' "${DB_DOD[@]}"
  dp_need "$(printf '%s\n' "$blk" | item_of "$DB_DOD_HEAD")" '대조 근거' '위임 경로 대조 근거' "${DB_DOD_ISSUE[@]}"
  n=$(dp_count "$(dp_intro "$1")" "$DP_DOC_HEAD")
  [ "$n" -eq 1 ] || echo "대조 근거: PR 제출 머리의 [$DP_DOC_HEAD] 행 ${n}개 (기대 1개)"
}

# check_db_purpose <SKILL.md> → 목적·범위 아래 위임 경로 하위 항목 (0건이면 통과)
check_db_purpose() {
  local n
  n=$(dp_count "$(issue_sec "$1" | item_of "$DB_PURPOSE_HEAD")" "$DB_SUB")
  [ "$n" -eq 1 ] || echo "첫 화면: 목적·범위의 [$DB_SUB] 행 ${n}개 (기대 1개)"
  dp_need "$(db_sub "$1" "$DB_PURPOSE_HEAD" "$DB_SUB")" '첫 화면' '목적·범위의 위임 경로' "${DB_PURPOSE[@]}"
  dp_need "$(db_sub "$1" "$DB_PURPOSE_HEAD" "$DB_SUB")" '첫 화면' '목적·범위의 위임 경로' "${DB_PURPOSE_ISSUE[@]}" "${DB_PURPOSE_AUDIT[@]}"
}

# check_db_skip <SKILL.md> → 이번 PR에서 하지 않는 것 아래 위임 경로 하위 항목과 대상 셋, 문서 동기화 점검의 행 (0건이면 통과)
check_db_skip() {
  local it got n e sync
  n=$(dp_count "$(issue_sec "$1" | item_of "$DB_SKIP_HEAD")" "$DB_SUB")
  [ "$n" -eq 1 ] || echo "건너뛴 목록: 이번 PR에서 하지 않는 것의 [$DB_SUB] 행 ${n}개 (기대 1개)"
  it=$(db_sub "$1" "$DB_SKIP_HEAD" "$DB_SUB")
  dp_need "$it" '건너뛴 목록' '이번 PR에서 하지 않는 것의 위임 경로' "${DB_SKIP[@]}"
  dp_need "$(printf '%s\n' "$it" | head -1)" '건너뛴 목록' '이번 PR에서 하지 않는 것의 위임 경로 행' "${DB_SKIP_ISSUE[@]}"
  dp_need "$(printf '%s\n' "$it" | item_of "$DB_LEDGER_HEAD")" '건너뛴 목록' "[$DB_LEDGER_HEAD] 대상" "${DB_LEDGER_DUP[@]}"
  got=$(printf '%s\n' "$it" | awk 'NR > 1 && /^    - / { l = $0; sub(/^ +- /, "", l); sub(/: .*/, "", l); printf "%s|", l }')
  [ "$got" = "$DB_SKIP_NAMES" ] || echo "건너뛴 목록: 대상 목록 [$got]"
  for e in "${DB_SKIP_SUB[@]}"; do
    dp_need "$(printf '%s\n' "$it" | item_of "${e%%|*}")" '건너뛴 목록' "[${e%%|*}] 대상" "${e#*|}"
  done
  sync=$(awk '/^## 문서 동기화 점검/ { f = 1; next } f && /^## / { exit } f' "$1")
  n=$(dp_count "$sync" "$DB_SYNC_HEAD")
  [ "$n" -eq 1 ] || echo "건너뛴 목록: 문서 동기화 점검의 [$DB_SYNC_HEAD] 행 ${n}개 (기대 1개)"
  dp_need "$(printf '%s\n' "$sync" | item_of "$DB_SYNC_HEAD")" '건너뛴 목록' '문서 동기화 점검의 위임 경로' "${DB_SYNC[@]}"
}

# check_db_review <SKILL.md> → 리뷰어 확인 요청 아래 위임 경로 하위 항목 (0건이면 통과)
check_db_review() {
  local n
  n=$(dp_count "$(issue_sec "$1" | item_of "$DB_REVIEW_HEAD")" "$DB_SUB")
  [ "$n" -eq 1 ] || echo "구체화 확인: 리뷰어 확인 요청의 [$DB_SUB] 행 ${n}개 (기대 1개)"
  dp_need "$(db_sub "$1" "$DB_REVIEW_HEAD" "$DB_SUB")" '구체화 확인' '리뷰어 확인 요청의 위임 경로' "${DB_REVIEW[@]}"
  dp_need "$(db_sub "$1" "$DB_REVIEW_HEAD" "$DB_SUB")" '구체화 확인' '리뷰어 확인 요청의 위임 경로' "${DB_REVIEW_ISSUE[@]}"
}

# db_case <검사 함수> <판정> <묶음> <설명> <사본> → 사본이 원본과 다를 때만 격추를 확인한다
db_case() {
  if cmp -s "$SKILL" "$5"; then ng "$3: $4 (변형이 원본과 같음)"; return; fi
  assert_rule "$1" "$2" "$3: $4" "$5"
}
# db_move <파일> <옮길 항목의 첫 행 전체> <붙일 행 머리> → 그 항목(더 깊이 들여쓴 이어지는 행 포함)을 붙일 행 바로 뒤로 옮긴 사본
# 같은 머리(`  - 위임 경로: `)가 여러 항목에 있어 옮길 항목은 첫 행 전체 글자로 찾는다.
db_move() {
  L="$2" awk -v to="$3" 'BEGIN { l = ENVIRON["L"]; match(l, /^ */); d = RLENGTH }
    { lines[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        if (!s && !done && l != "" && lines[i] == l) { s = 1; buf = lines[i]; skip[i] = 1; continue }
        if (s) { match(lines[i], /^ */); if (lines[i] != "" && RLENGTH > d) { buf = buf "\n" lines[i]; skip[i] = 1; continue } s = 0; done = 1 }
      }
      for (i = 1; i <= NR; i++) { if (skip[i]) continue; print lines[i]; if (!put && index(lines[i], to) == 1) { print buf; put = 1 } }
    }' "$1"
}
# db_first <SKILL.md> <첫 화면 항목 머리> → 그 항목 아래 위임 경로 하위 항목의 첫 행
db_first() { db_sub "$1" "$2" "$DB_SUB" | head -1; }

assert_rule check_db_dod pass     '위임 경로 대조 근거: 실제 SKILL.md 통과' "$SKILL"
assert_rule check_db_purpose pass '위임 경로 첫 화면: 실제 SKILL.md 통과' "$SKILL"
assert_rule check_db_skip pass    '위임 경로 건너뛴 목록: 실제 SKILL.md 통과' "$SKILL"
assert_rule check_db_review pass  '위임 경로 구체화 확인: 실제 SKILL.md 통과' "$SKILL"

# 대조 근거: 상태 번호 목록 앞으로 옮기기, 다른 첫 화면 항목으로 옮기기, 문구 삭제, 이슈 문서 찾기 행 삭제.
DOD_L="$(dod_blk "$SKILL" | grep -F -- "$DB_DOD_HEAD" | head -1)"
db_move "$SKILL" "$DOD_L" '  - AC 상태는 ' > "$DB/dod-before.md"
db_case check_db_dod '대조 근거' '위임 경로 대조 근거' '상태 번호 목록 앞 이동 격추' "$DB/dod-before.md"
db_move "$SKILL" "$DOD_L" "$DB_SKIP_HEAD" > "$DB/dod-out.md"
db_case check_db_dod '대조 근거' '위임 경로 대조 근거' '완료의 정의 대조 밖 이동 격추' "$DB/dod-out.md"
for p in "${DB_DOD[@]}" "${DB_DOD_ISSUE[@]}"; do
  drop_literal "$SKILL" "$p" > "$DB/drop.md"; db_case check_db_dod '대조 근거' '위임 경로 대조 근거' "[$p] 삭제 격추" "$DB/drop.md"
done
H="$DP_DOC_HEAD" awk 'index($0, ENVIRON["H"]) != 1' "$SKILL" > "$DB/no-doc.md"
db_case check_db_dod '대조 근거' '위임 경로 대조 근거' '이슈 문서 찾기 행 삭제 격추' "$DB/no-doc.md"

# 첫 화면·구체화 확인: 하위 항목을 다른 첫 화면 항목으로 옮기기, 문구 삭제.
db_move "$SKILL" "$(db_first "$SKILL" "$DB_PURPOSE_HEAD")" '- **리스크·주의사항**: ' > "$DB/purpose-out.md"
db_case check_db_purpose '첫 화면' '위임 경로 첫 화면' '목적·범위의 위임 경로 행을 리스크·주의사항으로 이동 격추' "$DB/purpose-out.md"
for p in "${DB_PURPOSE[@]}" "${DB_PURPOSE_ISSUE[@]}" "${DB_PURPOSE_AUDIT[@]}"; do
  drop_literal "$SKILL" "$p" > "$DB/drop.md"; db_case check_db_purpose '첫 화면' '위임 경로 첫 화면' "[$p] 삭제 격추" "$DB/drop.md"
done
db_move "$SKILL" "$(db_first "$SKILL" "$DB_REVIEW_HEAD")" '- **리스크·주의사항**: ' > "$DB/review-out.md"
db_case check_db_review '구체화 확인' '위임 경로 구체화 확인' '리뷰어 확인 요청의 위임 경로 행을 리스크·주의사항으로 이동 격추' "$DB/review-out.md"
for p in "${DB_REVIEW[@]}" "${DB_REVIEW_ISSUE[@]}"; do
  drop_literal "$SKILL" "$p" > "$DB/drop.md"; db_case check_db_review '구체화 확인' '위임 경로 구체화 확인' "[$p] 삭제 격추" "$DB/drop.md"
done

# 건너뛴 목록: 대상 더하기·순서 바꾸기, 하위 항목을 목적·범위로 옮기기, 문서 동기화 점검 행 옮기기, 문구 삭제.
awk '{ print } index($0, "    - 문서 동기화 반영: ") == 1 { print "    - 이슈 댓글: 등록하지 않은 댓글입니다." }' "$SKILL" > "$DB/skip-extra.md"
db_case check_db_skip '건너뛴 목록' '위임 경로 건너뛴 목록' '대상 목록에 넷째 대상 추가 격추' "$DB/skip-extra.md"
awk 'index($0, "    - 원장 등재: ") == 1 { held = $0; next } { print } index($0, "    - 원장 해소 기재: ") == 1 && held != "" { print held; held = "" }' \
  "$SKILL" > "$DB/skip-swap.md"
db_case check_db_skip '건너뛴 목록' '위임 경로 건너뛴 목록' '대상 목록 순서 바꿈 격추' "$DB/skip-swap.md"
db_move "$SKILL" "$(db_first "$SKILL" "$DB_SKIP_HEAD")" '- **목적·범위**: ' > "$DB/skip-out.md"
db_case check_db_skip '건너뛴 목록' '위임 경로 건너뛴 목록' '이번 PR에서 하지 않는 것의 위임 경로 항목을 목적·범위로 이동 격추' "$DB/skip-out.md"
S="$(awk '/^## 문서 동기화 점검/ { f = 1; next } f && /^## / { exit } f' "$SKILL" | grep -F -- "$DB_SYNC_HEAD" | head -1)" \
  awk '$0 == ENVIRON["S"] { next } { print } END { print ""; print ENVIRON["S"] }' "$SKILL" > "$DB/sync-out.md"
db_case check_db_skip '건너뛴 목록' '위임 경로 건너뛴 목록' '문서 동기화 점검의 위임 경로 행을 절 밖으로 이동 격추' "$DB/sync-out.md"
for p in "${DB_SKIP[@]}" "${DB_SYNC[@]}" "${DB_SKIP_ISSUE[@]}" "${DB_LEDGER_DUP[@]}"; do
  drop_literal "$SKILL" "$p" > "$DB/drop.md"; db_case check_db_skip '건너뛴 목록' '위임 경로 건너뛴 목록' "[$p] 삭제 격추" "$DB/drop.md"
done
for e in "${DB_SKIP_SUB[@]}"; do
  drop_literal "$SKILL" "${e#*|}" > "$DB/drop.md"; db_case check_db_skip '건너뛴 목록' '위임 경로 건너뛴 목록' "[${e#*|}] 삭제 격추" "$DB/drop.md"
done

# --- 자체 검증 이슈 (issue #178) -----------------------------------------------------------
#
# 교차 감사를 생략하고 자체 검증으로 마친 이슈의 PR은 생략 사실과 실제 실행 근거를 적고, 제출 승인을 그대로 받는다(AC16).
# - 정의: `## PR 제출` 머리의 `- **자체 검증 이슈**: ` 항목과 하위 셋의 닫힌 목록. 위임 경로 PR의 판정 조건은 위 절이 고정한다.
# - 안내: `목적·범위` 아래 `  - 자체 검증: ` 하위 항목. 충족인 AC의 수와 관계없이 이슈 단위로 붙인다.
# - 근거: `완료의 정의 대조`의 상태 번호 목록 뒤 `  - 자체 검증 대조 근거: ` 하위 항목. 행 전체는 위 `DOD_WANT`가 고정하고,
#   여기서는 자리와 판정이 갈리는 문구를 본다. 검증 뒤 변경의 비교 규칙은 공통 항목 `  - 검증 뒤 변경: `에서 읽는다(issue #183).

SV="$TMP/self-verify"
mkdir -p "$SV"

SV_HEAD='- **자체 검증 이슈**: '
SV_TEXT=('교차 감사를 받지 않고 자체 검증으로 마친 같은 저장소 이슈(`#n`)입니다'
         '아래 `기록이 있는 이슈`나 `기록이 없는 이슈`에 해당할 때만 자체 검증 이슈로 봅니다'
         '자체 검증 이슈가 든 PR은 위임 경로 PR이 아니므로 승인 질의를 하나도 생략하지 않습니다'
         '이슈 섹션 본문 규칙(목적·범위의 자체 검증 안내, 완료의 정의 대조의 자체 검증 대조 근거)은 자체 검증 이슈마다 그 이슈 섹션에 적용합니다')
SV_NAMES='기록이 있는 이슈|기록이 없는 이슈|감사 리포트가 있는 이슈|'
SV_SUB=('  - 기록이 있는 이슈: |`이슈 문서 찾기`대로 찾은 summary가 이슈 목록을 만든 diff(`<베이스>...<소스 SHA>`)에 들어 있고'
        '  - 기록이 있는 이슈: |`진행 경로` 줄 값이 `위임`이 아니며 `독립 검증` 줄의 구현 값이 `생략`인 이슈입니다'
        '  - 기록이 있는 이슈: |`독립 검증` 줄이 없는 summary는 해당하지 않습니다'
        '  - 기록이 없는 이슈: |summary가 없고 같은 대화에서 issue-work 즉시 수행으로 진행한 이슈입니다'
        '  - 기록이 없는 이슈: |대화에 테스트 결과만 있는 이슈는 해당하지 않습니다'
        '  - 감사 리포트가 있는 이슈: |최종 감사 리포트가 있으면 위 둘에 해당해도 자체 검증 이슈로 보지 않고'
        '  - 감사 리포트가 있는 이슈: |`완료의 정의 대조`의 상태 순서대로 리포트 판정을 씁니다')
SV_NOTE_HEAD='  - 자체 검증: '
SV_NOTE=('자체 검증 이슈("PR 제출"의 `자체 검증 이슈`)의 이슈 섹션에는 목록 첫 줄에'
         '`자체 검증: 교차 감사를 생략한 이슈 (완료의 정의 대조는 자체 검증 실행 결과)`를 적습니다'
         '`충족`인 AC의 수나 AC 유무와 관계없이 이슈마다 적습니다')
SV_DOD_HEAD='  - 자체 검증 대조 근거: '
SV_DOD=('`이관`을 먼저 보고, `이관`이 아니면 AC마다 아래 조건으로 판정합니다'
        '채우지 못한 AC는 위 상태 순서를 따라 `미검증`이 됩니다' '근거 열에는 `자체 검증`을 적고')
SV_DOD_NAMES='기록이 있는 이슈|기록이 없는 이슈|'
# 세 근거가 함께 쓰는 공통 항목과 그 하위 넷 (issue #183)
SV_VC_HEAD='  - 검증 뒤 변경: '
SV_DOD_REC='기준 커밋|비교|세지 않는 변경|옮겨진 이슈 문서|'
# 세지 않는 변경 다섯과 issue-work 원본(`### 구현 검증`의 `바뀌었는지의 판별`)의 목록 문장. 한쪽만 바뀌면 사본 대조가 걸린다.
SV_DOD_SKIP='이슈 작업 기록|마무리 문서|체크박스|`확인` 칸|`이관` 줄|'
SV_SRC='세지 않는 변경은 이 다섯이 전부다'
SV_SRC_COPY='git-pr `SKILL.md` `완료의 정의 대조`의 `검증 뒤 변경`에 이 목록의 사본이 있다'
WORK_SKILL="$HERE/../../issue-work/SKILL.md"
SV_DOD_SUB=('    - 기록이 있는 이슈: |그 AC의 `[D]` 줄이 하나 이상 있고 모두 `확인` 칸이 `자체 검증 <짧은 SHA>`이며'
            '    - 기록이 있는 이슈: |그 밖의 줄이 있으면 모두 사용자 확인 날짜가 적혀 있고'
            '    - 기록이 있는 이슈: |아래 `검증 뒤 변경`에서 바뀐 것이 없을 때만 `충족`입니다'
            '    - 기록이 있는 이슈: |제출할 소스 SHA와 같을 필요는 없습니다'
            '    - 기록이 없는 이슈: |그 AC를 보는 명령이 통과한 결과가 같은 대화에 있고 검증한 파일 내용이 제출할 소스 SHA에 그대로 들어 있을 때만 `충족`입니다'
            '    - 기록이 없는 이슈: |실행 뒤에 파일이 바뀌었거나, PR에서 제외한 미커밋 변경이 검증에 쓰였거나, 들어 있는지 확인할 수 없으면 `미검증`입니다'
            '    - 기록이 없는 이슈: |실행 커밋을 모르면 `미확인`을 적습니다')
# 공통 항목 `검증 뒤 변경`에서 읽는 문구 (issue #183 에서 자체 검증 대조 근거 안에서 옮겼다)
SV_VC_SUB=('      - 자체 검증 대조 근거: |그 AC의 `[D]` 줄마다 `확인` 칸에 적힌 `자체 검증` 커밋입니다'
           '    - 비교: |`git diff --name-only --no-renames --ignore-submodules=none '"'"'<기준 커밋>'"'"' '"'"'<소스 SHA>'"'"'`로 기준 커밋과 제출할 소스 SHA를 비교합니다'
           '    - 비교: |아래 `세지 않는 변경`에 들지 않는 변경이 하나라도 있으면 구현이나 판정 기준이 바뀐 것으로 봅니다'
           '    - 비교: |커밋을 찾을 수 없거나 명령이 실패해 비교하지 못해도 바뀐 것으로 봅니다'
           '    - 세지 않는 변경: |아래 다섯이 전부입니다'
           '    - 세지 않는 변경: |issue-work `SKILL.md` `### 구현 검증`의 `바뀌었는지의 판별`에 적힌 목록의 사본이며, 한쪽을 고치면 다른 쪽도 함께 고칩니다'
           '      - 이슈 작업 기록: |이 이슈의 spec·plan과 plan 일반 Task가 고친다고 적은 파일은 여기에 들지 않습니다'
           '      - 마무리 문서: |plan Task N이 마무리로 적은 문서의 변경입니다'
           '      - `이관` 줄: |그 밖의 `[ND]` 줄 변경(삭제, 내용 변경, `이관` 없는 추가)은 판정 기준이 바뀐 것으로 셉니다'
           '    - 옮겨진 이슈 문서: |spec·plan은 경로가 달라도 기준 커밋의 내용과 소스 SHA의 내용을 견줍니다'
           '    - 옮겨진 이슈 문서: |그 이관에 맞춰 고친 경로 참조는 바뀐 것으로 세지 않습니다')

# sv_names <들여쓰기 칸 수> → 표준 입력의 항목에서 그 깊이의 하위 이름을 `|`로 이어 출력
sv_names() {
  awk -v d="$1" 'NR > 1 && /^ +- / { match($0, /^ */); if (RLENGTH != d) next
    l = $0; sub(/^ +- /, "", l); sub(/: .*/, "", l); printf "%s|", l }'
}

# check_self_verify <SKILL.md> → 위반 항목을 판정 이름으로 시작하는 한 줄씩 출력 (0건이면 통과)
check_self_verify() {
  local intro it got e blk
  intro=$(dp_intro "$1")
  dp_one "$intro" '자체 검증 정의' 'PR 제출 머리' "$SV_HEAD"
  it=$(printf '%s\n' "$intro" | dp_span "$SV_HEAD")
  dp_need "$(printf '%s\n' "$it" | head -1)" '자체 검증 정의' '자체 검증 이슈 첫 행' "${SV_TEXT[@]}"
  got=$(printf '%s\n' "$it" | sv_names 2)
  [ "$got" = "$SV_NAMES" ] || echo "자체 검증 정의: 하위 목록 [$got]"
  for e in "${SV_SUB[@]}"; do
    dp_need "$(printf '%s\n' "$it" | dp_span "${e%%|*}")" '자체 검증 정의' "[${e%%|*}] 하위 항목" "${e#*|}"
  done
  it=$(issue_sec "$1" | item_of "$DB_PURPOSE_HEAD")
  dp_one "$it" '자체 검증 안내' '목적·범위' "$SV_NOTE_HEAD"
  dp_need "$(printf '%s\n' "$it" | item_of "$SV_NOTE_HEAD")" '자체 검증 안내' '목적·범위의 자체 검증' "${SV_NOTE[@]}"
  blk=$(dod_blk "$1")
  dp_one "$blk" '자체 검증 근거' '완료의 정의 대조' "$SV_DOD_HEAD"
  printf '%s\n' "$blk" | H="$SV_DOD_HEAD" awk '/^    3\. / { t = NR } index($0, ENVIRON["H"]) == 1 { at = NR }
    END { if (at && !(t && at > t)) print "자체 검증 근거: 대조 근거가 상태 번호 목록 뒤가 아님" }'
  it=$(printf '%s\n' "$blk" | item_of "$SV_DOD_HEAD")
  dp_need "$(printf '%s\n' "$it" | head -1)" '자체 검증 근거' '자체 검증 대조 근거 첫 행' "${SV_DOD[@]}"
  got=$(printf '%s\n' "$it" | sv_names 4)
  [ "$got" = "$SV_DOD_NAMES" ] || echo "자체 검증 근거: 하위 목록 [$got]"
  got=$(printf '%s\n' "$it" | item_of '    - 기록이 있는 이슈: ' | sv_names 6)
  [ -z "$got" ] || echo "자체 검증 근거: 기록이 있는 이슈의 하위 목록 [$got] (기대 없음)"
  for e in "${SV_DOD_SUB[@]}"; do
    dp_need "$(printf '%s\n' "$it" | item_of "${e%%|*}")" '자체 검증 근거' "[${e%%|*}] 하위 항목" "${e#*|}"
  done
  it=$(printf '%s\n' "$blk" | item_of "$SV_VC_HEAD")
  got=$(printf '%s\n' "$it" | sv_names 4)
  [ "$got" = "$SV_DOD_REC" ] || echo "자체 검증 근거: 검증 뒤 변경의 하위 목록 [$got]"
  got=$(printf '%s\n' "$it" | item_of '    - 세지 않는 변경: ' | sv_names 6)
  [ "$got" = "$SV_DOD_SKIP" ] || echo "자체 검증 근거: 세지 않는 변경 목록 [$got]"
  for e in "${SV_VC_SUB[@]}"; do
    dp_need "$(printf '%s\n' "$it" | item_of "${e%%|*}")" '자체 검증 근거' "[${e%%|*}] 하위 항목" "${e#*|}"
  done
}

# sv_plain → 표준 입력의 높임 어미를 issue-work 의 평서형으로 바꾸고 들여쓰기를 뗀다 (두 스킬의 같은 규칙을 글자로 견주기 위함)
sv_plain() { sed -e 's/^ *//' -e 's/입니다\./이다./g' -e 's/않습니다/않는다/g' -e 's/셉니다/센다/g'; }

# check_sv_copy <issue-work SKILL.md> [<git-pr SKILL.md>] → `### 구현 검증`의 `바뀌었는지의 판별`에 목록 문장과 사본 위치 안내가 없거나,
# 다섯의 이름이나 `이슈 작업 기록` 밖 네 항목의 규칙이 git-pr 사본과 다르면 위반 (0건이면 통과).
# `이슈 작업 기록`은 issue-work 에만 이유 문장이 있어 이름만 견준다.
check_sv_copy() {
  local it cp got n a b
  it=$(awk '/^### 구현 검증$/ { f = 1; next } f && /^##/ { exit } f' "$1" | item_of '- **바뀌었는지의 판별**: ')
  dp_need "$(printf '%s\n' "$it" | head -1)" '자체 검증 사본' 'issue-work 바뀌었는지의 판별' "$SV_SRC" "$SV_SRC_COPY"
  cp=$(dod_blk "${2:-$SKILL}" | item_of '    - 세지 않는 변경: ')
  got=$(printf '%s\n' "$it" | sv_names 2)
  [ "$got" = "$(printf '%s\n' "$cp" | sv_names 6)" ] || echo "자체 검증 사본: 세지 않는 변경의 이름이 issue-work 원본과 다름 [$got]"
  for n in '마무리 문서' '체크박스' '`확인` 칸' '`이관` 줄'; do
    a=$(printf '%s\n' "$it" | item_of "  - $n: " | sv_plain)
    b=$(printf '%s\n' "$cp" | item_of "      - $n: " | sv_plain)
    [ -n "$a" ] && [ "$a" = "$b" ] || echo "자체 검증 사본: [$n] 규칙이 issue-work 원본과 다름 [$a] [$b]"
  done
}

# sv_case <판정> <설명> <사본>
sv_case() { db_case check_self_verify "$1" '자체 검증 이슈' "$2" "$3"; }
# sv_after <행 머리> <더할 행> → 그 머리의 첫 행 뒤에 행을 더한 사본을 표준 출력으로
sv_after() { H="$1" L="$2" awk '{ print } !d && index($0, ENVIRON["H"]) == 1 { print ENVIRON["L"]; d = 1 }' "$SKILL"; }

assert_rule check_self_verify pass '자체 검증 이슈: 실제 SKILL.md 통과' "$SKILL"

dp_move "$SKILL" "$SV_HEAD" 1 > "$SV/out.md"
sv_case '자체 검증 정의' '정의 항목의 PR 제출 머리 밖 이동 격추' "$SV/out.md"
sv_after '  - 기록이 없는 이슈: summary가' '  - 테스트가 통과한 이슈: 대화에 테스트 결과가 있으면 자체 검증 이슈로 봅니다.' > "$SV/extra.md"
sv_case '자체 검증 정의' '정의 목록에 대화의 테스트 결과만 보는 항목 추가 격추' "$SV/extra.md"
db_move "$SKILL" "$(issue_sec "$SKILL" | item_of "$DB_PURPOSE_HEAD" | grep -F -- "$SV_NOTE_HEAD" | head -1)" '- **리스크·주의사항**: ' > "$SV/note-out.md"
sv_case '자체 검증 안내' '안내 항목의 리스크·주의사항 이동 격추' "$SV/note-out.md"
SV_L="$(dod_blk "$SKILL" | grep -F -- "$SV_DOD_HEAD" | head -1)"
db_move "$SKILL" "$SV_L" '  - AC 상태는 ' > "$SV/dod-before.md"
sv_case '자체 검증 근거' '대조 근거의 상태 번호 목록 앞 이동 격추' "$SV/dod-before.md"
db_move "$SKILL" "$SV_L" "$DB_SKIP_HEAD" > "$SV/dod-out.md"
sv_case '자체 검증 근거' '대조 근거의 완료의 정의 대조 밖 이동 격추' "$SV/dod-out.md"

sv_after '      - 체크박스: ' '      - 작은 수정: 테스트가 통과할 만한 작은 수정입니다.' > "$SV/skip-extra.md"
sv_case '자체 검증 근거' '세지 않는 변경에 목록 밖 항목 추가 격추' "$SV/skip-extra.md"
assert_rule check_sv_copy pass '자체 검증 이슈: 세지 않는 변경의 issue-work 원본 대조' "$WORK_SKILL"
for p in "$SV_SRC" "$SV_SRC_COPY"; do
  drop_literal "$WORK_SKILL" "$p" > "$SV/src.md"; assert_rule check_sv_copy '자체 검증 사본' "자체 검증 이슈: issue-work 원본의 [$p] 삭제 격추" "$SV/src.md"
done

for p in "${SV_TEXT[@]}"; do drop_literal "$SKILL" "$p" > "$SV/drop.md"; sv_case '자체 검증 정의' "[$p] 삭제 격추" "$SV/drop.md"; done
for e in "${SV_SUB[@]}"; do drop_literal "$SKILL" "${e#*|}" > "$SV/drop.md"; sv_case '자체 검증 정의' "[${e#*|}] 삭제 격추" "$SV/drop.md"; done
for p in "${SV_NOTE[@]}"; do drop_literal "$SKILL" "$p" > "$SV/drop.md"; sv_case '자체 검증 안내' "[$p] 삭제 격추" "$SV/drop.md"; done
for p in "${SV_DOD[@]}"; do drop_literal "$SKILL" "$p" > "$SV/drop.md"; sv_case '자체 검증 근거' "[$p] 삭제 격추" "$SV/drop.md"; done
for e in "${SV_DOD_SUB[@]}" "${SV_VC_SUB[@]}"; do drop_literal "$SKILL" "${e#*|}" > "$SV/drop.md"; sv_case '자체 검증 근거' "[${e#*|}] 삭제 격추" "$SV/drop.md"; done

# --- 감사를 받은 위임 이슈 (issue #171) ----------------------------------------------------
#
# 위임 경로에서 최종 감사를 자동 호출한 이슈의 PR은 `위임 실행` 대신 최종 감사 리포트로 위임 경로 PR을 판정한다(AC13, AC14, D24).
# - 판정: `위임 경로 PR` 둘째 조건 행 안의 대안 셋. 조건 이름의 닫힌 목록은 위임 경로 제출 절이 고정하므로 하위 항목을 더하지 않는다.
# - 정의: `## PR 제출` 머리의 `- **감사를 받은 위임 이슈**: ` 항목과 하위 다섯의 닫힌 목록. 완료의 정의 대조 블록은 `DOD_WANT`가
#   행 전체를 고정하므로, 리포트 찾기와 대조 근거를 가리키는 문장은 이 항목에 둔다.
# - 첫 화면: `목적·범위`의 감사 안내 줄과 `리뷰어 확인 요청`의 변경 전부터 있던 결함(D19).
# - 제출: 감사를 받은 위임 이슈만 든 PR이 기존 위임 경로 PR의 단계 예외로 이어진다. 실제 PR 제출은 하지 않는다.

AD="$TMP/audited-delegate"
mkdir -p "$AD"

AD_COND=('감사를 받은 위임 이슈는 `위임 실행 <짧은 SHA>` 조건 대신 아래 셋을 모두 채울 때만 위임으로 셉니다'
         '최종 감사 리포트가 있습니다'
         '모든 줄의 `확인` 칸이 그 리포트 머리말 `감사 회차` 줄(`<n>차 (…)`)의 번호에 대응하는 `최종 <n>차`입니다'
         '그 리포트의 1단계 상태가 충족(PASS)이고 2단계 상태가 통과(PASS)나 주의(WARN)입니다'
         '셋 가운데 하나라도 채우지 못하면 위임 경로 PR이 아닙니다')
AD_COND_KEEP=('테스트 계획의 줄과 AC마다의 줄 조건은 감사를 받은 위임 이슈에도 그대로 적용합니다')
AD_HEAD='- **감사를 받은 위임 이슈**: '
AD_TEXT=('위임 경로 이슈 가운데 summary `감사 실행` 줄 값이 `자동 호출`이고'
         '`최종 audit 모델` 행의 모델 칸이 비어 있지 않고 `생략`도 아닌 이슈입니다'
         '이슈 섹션 본문 규칙(목적·범위의 감사 안내, 리뷰어 확인 요청의 변경 전부터 있던 결함)은 감사를 받은 위임 이슈마다 그 이슈 섹션에 적용합니다'
         '위임 경로 PR이 아닌 PR에서도 같습니다')
AD_NAMES='리포트 찾기|쓰지 않는 리포트|같은 리포트|대조 근거|생략한 단계|'
AD_SUB=('  - 리포트 찾기: |`완료의 정의 대조`의 대조 근거와 같은 순서로'
        '  - 리포트 찾기: |최종 감사 리포트 `issue-<번호>-audit-report.md`를 `.ai/99_workspace/`에서 먼저 찾고, 없으면 `.ai/90_issues/archive/issue-<번호>/`에서 찾습니다'
        '  - 리포트 찾기: |`.ai/90_issues/active/`는 찾지 않습니다'
        '  - 쓰지 않는 리포트: |`issue-<번호>-rejected-audit-report-<n>.md`는 읽지 않습니다'
        '  - 같은 리포트: |위임 경로 PR 판정, 변경 전부터 있던 결함의 확인 요청, 완료의 정의 대조는 이렇게 찾은 같은 리포트 하나를 읽습니다'
        '  - 대조 근거: |위임 경로 대조 근거를 쓰지 않고 `완료의 정의 대조`의 상태 순서대로 리포트 판정을 씁니다'
        '  - 생략한 단계: |summary `생략한 단계` 줄로 판정하지 않습니다'
        '  - 생략한 단계: |계획 감사를 자동 호출한 이슈는 이 줄에 계획 감사 질의가 없기 때문입니다')
AD_NOTE_HEAD='  - 감사를 받은 위임 이슈: '
AD_NOTE=('감사를 받은 위임 이슈("PR 제출"의 `감사를 받은 위임 이슈`)의 이슈 섹션에는 목록 첫 줄에'
         '`위임 경로: 다른 벤더 감사를 받은 위임 이슈 (완료의 정의 대조는 최종 감사 리포트)`를 적습니다'
         '교차 감사를 생략한 위임 이슈의 줄은 적지 않습니다'
         '위임 경로 PR이 아닌 PR에서도 같습니다')
AD_DEF_HEAD='  - 변경 전부터 있던 결함: '
AD_DEF=('감사를 받은 위임 이슈는 최종 감사 리포트의 `## 변경 전부터 있던 결함` 절에 있는 결함마다 원장에 올릴지 묻는 질문 하나를 씁니다'
        '절에 `발견 없음`만 있으면 질문을 쓰지 않습니다'
        '위임 경로 PR이 아닌 PR에서도 같습니다')

# check_ad <SKILL.md> → 위반 항목을 판정 이름으로 시작하는 한 줄씩 출력 (0건이면 통과)
check_ad() {
  local intro it got e
  intro=$(dp_intro "$1")
  it=$(printf '%s\n' "$intro" | dp_span "$DP_INTRO_HEAD" | dp_span "$DP_RUN_HEAD")
  dp_need "$it" '감사 판정' '위임 경로 PR 둘째 조건' "${AD_COND[@]}" "${AD_COND_KEEP[@]}"
  dp_one "$intro" '감사 정의' 'PR 제출 머리' "$AD_HEAD"
  it=$(printf '%s\n' "$intro" | dp_span "$AD_HEAD")
  dp_need "$(printf '%s\n' "$it" | head -1)" '감사 정의' '감사를 받은 위임 이슈 첫 행' "${AD_TEXT[@]}"
  got=$(printf '%s\n' "$it" | sv_names 2)
  [ "$got" = "$AD_NAMES" ] || echo "감사 정의: 하위 목록 [$got]"
  for e in "${AD_SUB[@]}"; do
    dp_need "$(printf '%s\n' "$it" | dp_span "${e%%|*}")" '감사 정의' "[${e%%|*}] 하위 항목" "${e#*|}"
  done
  it=$(issue_sec "$1" | item_of "$DB_PURPOSE_HEAD")
  dp_one "$it" '감사 안내' '목적·범위' "$AD_NOTE_HEAD"
  dp_need "$(printf '%s\n' "$it" | item_of "$AD_NOTE_HEAD")" '감사 안내' '목적·범위의 감사 안내' "${AD_NOTE[@]}"
  it=$(issue_sec "$1" | item_of "$DB_REVIEW_HEAD")
  dp_one "$it" '결함 확인' '리뷰어 확인 요청' "$AD_DEF_HEAD"
  dp_need "$(printf '%s\n' "$it" | item_of "$AD_DEF_HEAD")" '결함 확인' '리뷰어 확인 요청의 결함' "${AD_DEF[@]}"
}

# check_ad_submit <SKILL.md> → 감사를 받은 위임 이슈만 든 PR이 승인 질의 없이 드래프트로 가는 연결이 끊긴 곳 (0건이면 통과)
# 판정(둘째 조건의 대안)이 서야 위임 경로 PR이 되고, 위임 경로 PR이어야 1·3단계의 질의가 빠진다.
check_ad_submit() {
  local it p
  it=$(dp_intro "$1" | dp_span "$DP_INTRO_HEAD" | dp_span "$DP_RUN_HEAD")
  for p in "${AD_COND[@]}"; do
    printf '%s\n' "$it" | grep -F -- "$p" > /dev/null || echo "승인 요구: 둘째 조건에 [$p]이 없어 위임 경로 PR로 판정하지 못함"
  done
  dp_need "$(dp_step "$1" 1 | dp_span "$DP_STEP_HEAD")" '승인 요구' '1단계 유형 확인' "${DP_S1[0]}"
  dp_need "$(dp_step "$1" 3 | dp_span "$DP_STEP_HEAD")" '승인 요구' '3단계 승인' "${DP_S3[0]}"
  dp_need "$(dp_intro "$1" | dp_span "$DP_ASK_HEAD")" '승인 요구' '위임 경로 PR의 질의' "${DP_ASK_TEXT[1]}"
}

# check_ad_source <issue-audit 리포트 템플릿> <issue-work SKILL.md> <issue-work summary 템플릿>
# → git-pr 이 이름으로 읽는 줄·절·파일 이름이 원본에 없으면 위반 (0건이면 통과)
check_ad_source() {
  local p
  for p in '^> 감사 회차: <n>차 \(' '^- 1단계 적합성: ' '^- 2단계 위험도: ' '^## 변경 전부터 있던 결함$'; do
    grep -E -- "$p" "$1" > /dev/null || echo "감사 원본: 리포트 템플릿에 [$p] 없음"
  done
  grep -F -- '`issue-<번호>-rejected-audit-report-<n>.md`' "$2" > /dev/null || echo '감사 원본: issue-work SKILL.md 에 쓰지 않는 리포트의 이름 없음'
  for p in '^- \*\*감사 실행\*\*:' '^- \*\*생략한 단계\*\*:' '^\| 최종 audit 모델 \|'; do
    grep -E -- "$p" "$3" > /dev/null || echo "감사 원본: summary 템플릿에 [$p] 없음"
  done
}

# ad_case <판정> <설명> <사본>, ads_case <설명> <사본>
ad_case() { db_case check_ad "$1" '감사 받은 위임' "$2" "$3"; }
ads_case() { db_case check_ad_submit '승인 요구' '감사 받은 위임 제출' "$1" "$2"; }
# ad_swap <지울 문자열> <넣을 문자열> → 문자열을 정규식 해석 없이 처음 한 번 바꾼 사본
ad_swap() {
  A="$1" B="$2" awk '!d && (i = index($0, ENVIRON["A"])) { $0 = substr($0, 1, i - 1) ENVIRON["B"] substr($0, i + length(ENVIRON["A"])); d = 1 } { print }' "$SKILL"
}

WORK_SUMMARY_TPL="$HERE/../../issue-work/templates/issue-summary-template.md"

assert_rule check_ad pass '감사 받은 위임: 실제 SKILL.md 통과' "$SKILL"
assert_rule check_ad_submit pass '감사 받은 위임 제출: 실제 SKILL.md 통과' "$SKILL"
assert_rule check_ad_source pass '감사 받은 위임: git-pr이 읽는 이름의 issue-audit·issue-work 원본 대조' "$AUDIT_TPL" "$WORK_SKILL" "$WORK_SUMMARY_TPL"

# 자리 이동: 정의는 PR 제출 머리 밖으로, 두 하위 항목은 다른 첫 화면 항목으로.
dp_move "$SKILL" "$AD_HEAD" 1 > "$AD/def-out.md"
ad_case '감사 정의' '정의 항목의 PR 제출 머리 밖 이동 격추' "$AD/def-out.md"
db_move "$SKILL" "$(issue_sec "$SKILL" | item_of "$DB_PURPOSE_HEAD" | grep -F -- "$AD_NOTE_HEAD" | head -1)" '- **리스크·주의사항**: ' > "$AD/note-out.md"
ad_case '감사 안내' '감사 안내 항목의 리스크·주의사항 이동 격추' "$AD/note-out.md"
db_move "$SKILL" "$(issue_sec "$SKILL" | item_of "$DB_REVIEW_HEAD" | grep -F -- "$AD_DEF_HEAD" | head -1)" '- **리스크·주의사항**: ' > "$AD/defect-out.md"
ad_case '결함 확인' '결함 확인 항목의 리스크·주의사항 이동 격추' "$AD/defect-out.md"

# 뜻이 바뀌는 변형: 탐색 순서, 2단계 상태의 범위, 정의 목록의 추가.
ad_swap "${AD_SUB[1]#*|}" '최종 감사 리포트 `issue-<번호>-audit-report.md`를 `.ai/90_issues/archive/issue-<번호>/`에서 먼저 찾고, 없으면 `.ai/99_workspace/`에서 찾습니다' > "$AD/order.md"
ad_case '감사 정의' '리포트를 archive에서 먼저 찾는 순서로 바꿈 격추' "$AD/order.md"
ad_swap '2단계 상태가 통과(PASS)나 주의(WARN)입니다' '2단계 상태가 통과(PASS)나 주의(WARN)나 보완 필요(FAIL)입니다' > "$AD/fail-ok.md"
ad_case '감사 판정' '2단계 보완 필요도 채운 것으로 보는 조건 격추' "$AD/fail-ok.md"
sv_after '  - 쓰지 않는 리포트: ' '  - 지난 회차 리포트: 기본 이름 파일이 없으면 지난 회차 리포트를 읽습니다.' > "$AD/extra.md"
ad_case '감사 정의' '정의 목록에 지난 회차 리포트를 읽는 항목 추가 격추' "$AD/extra.md"

for p in "${AD_COND[@]}" "${AD_COND_KEEP[@]}"; do drop_literal "$SKILL" "$p" > "$AD/drop.md"; ad_case '감사 판정' "[$p] 삭제 격추" "$AD/drop.md"; done
for p in "${AD_TEXT[@]}"; do drop_literal "$SKILL" "$p" > "$AD/drop.md"; ad_case '감사 정의' "[$p] 삭제 격추" "$AD/drop.md"; done
for e in "${AD_SUB[@]}"; do drop_literal "$SKILL" "${e#*|}" > "$AD/drop.md"; ad_case '감사 정의' "[${e#*|}] 삭제 격추" "$AD/drop.md"; done
for p in "${AD_NOTE[@]}"; do drop_literal "$SKILL" "$p" > "$AD/drop.md"; ad_case '감사 안내' "[$p] 삭제 격추" "$AD/drop.md"; done
for p in "${AD_DEF[@]}"; do drop_literal "$SKILL" "$p" > "$AD/drop.md"; ad_case '결함 확인' "[$p] 삭제 격추" "$AD/drop.md"; done

# 제출: 대안 조건을 지우면 승인을 다시 요구하고, 단계 예외를 지우면 질의가 되살아난다.
for p in "${AD_COND[@]}" "${DP_S1[0]}" "${DP_S3[0]}" "${DP_ASK_TEXT[1]}"; do
  drop_literal "$SKILL" "$p" > "$AD/drop.md"; ads_case "[$p] 삭제 격추" "$AD/drop.md"
done

# --- 세지 않는 변경 통일 (issue #183) ------------------------------------------------------
#
# git-pr의 다섯은 issue-work `### 구현 검증`의 `바뀌었는지의 판별`의 사본이다(D2). 한쪽 스킬만 고친 사본을 위 check_sv_copy 로 격추한다.

SU="$TMP/skip-unify"
mkdir -p "$SU"
SU_DIR=', 구현·테스트 파일과 plan 일반 Task가 고친다고 적은 문서는 센다'
SU_DIR_PR=', 구현·테스트 파일과 plan 일반 Task가 고친다고 적은 문서는 셉니다'

# su_case <설명> <원본> <사본> <issue-work SKILL.md> <git-pr SKILL.md> — 원본과 같은 사본은 실패다.
su_case() {
  if cmp -s "$2" "$3"; then ng "세지 않는 변경 통일: $1 (변형이 원본과 같음)"; return; fi
  assert_rule check_sv_copy '자체 검증 사본' "세지 않는 변경 통일: $1" "$4" "$5"
}

assert_rule check_sv_copy pass '세지 않는 변경 통일: 다섯의 이름과 규칙이 issue-work 원본과 같은 실제 두 SKILL.md 통과' "$WORK_SKILL" "$SKILL"
drop_literal "$WORK_SKILL" "$SU_DIR" '^  - 마무리 문서: ' > "$SU/w-dir.md"
su_case 'issue-work 마무리 문서의 디렉토리 경계만 삭제 격추' "$WORK_SKILL" "$SU/w-dir.md" "$SU/w-dir.md" "$SKILL"
drop_literal "$SKILL" "$SU_DIR_PR" '^      - 마무리 문서: ' > "$SU/p-dir.md"
su_case 'git-pr 마무리 문서의 디렉토리 경계만 삭제 격추' "$SKILL" "$SU/p-dir.md" "$WORK_SKILL" "$SU/p-dir.md"
awk 'index($0, "  - `이관` 줄: ") != 1' "$WORK_SKILL" > "$SU/w-less.md"
su_case 'issue-work 목록에서만 이관 줄 삭제 격추' "$WORK_SKILL" "$SU/w-less.md" "$SU/w-less.md" "$SKILL"
awk '{ print } index($0, "  - `이관` 줄: ") == 1 { print "  - 문서 파일: `.md` 파일의 변경이다." }' "$WORK_SKILL" > "$SU/w-extra.md"
su_case 'issue-work 목록에만 항목 추가 격추' "$WORK_SKILL" "$SU/w-extra.md" "$SU/w-extra.md" "$SKILL"
drop_literal "$WORK_SKILL" '삭제, 내용 변경, ' '^  - `이관` 줄: ' > "$SU/w-nd.md"
su_case 'issue-work 이관 줄에서만 삭제와 내용 변경을 뺀 사본 격추' "$WORK_SKILL" "$SU/w-nd.md" "$SU/w-nd.md" "$SKILL"
# 이 이슈의 spec·plan은 마무리 문서로 보지 않는다 (최종 감사 1차 F-5). 두 스킬의 문장은 사본 대조가 견주므로 여기서는 문장이 있는지와 한쪽만 지운 사본을 본다.
SU_OWN='이 이슈의 spec·plan은 이름으로 적든 디렉토리로 적든 마무리 문서로 보지 않'
check_su_own() { dp_need "$(dod_blk "$1" | item_of '      - 마무리 문서: ')" '이슈 문서 범위' '마무리 문서' "${SU_OWN}습니다"; }
assert_rule check_su_own pass '세지 않는 변경 통일: 실제 SKILL.md 통과 (이 이슈의 spec·plan)' "$SKILL"
drop_literal "$SKILL" " ${SU_OWN}습니다." > "$SU/p-own.md"
db_case check_su_own '이슈 문서 범위' '세지 않는 변경 통일' '이 이슈의 spec·plan 문장 삭제 격추' "$SU/p-own.md"
su_case 'git-pr에서만 이 이슈의 spec·plan 문장 삭제 격추' "$SKILL" "$SU/p-own.md" "$WORK_SKILL" "$SU/p-own.md"
drop_literal "$WORK_SKILL" " ${SU_OWN}는다." > "$SU/w-own.md"
su_case 'issue-work에서만 이 이슈의 spec·plan 문장 삭제 격추' "$WORK_SKILL" "$SU/w-own.md" "$SU/w-own.md" "$SKILL"

# --- 검증 뒤 변경 (issue #183) -------------------------------------------------------------
#
# 위임 실행 기록, 최종 감사 리포트, 자체 검증 기록은 모두 `완료의 정의 대조`의 공통 항목 `  - 검증 뒤 변경: `을 거쳐야 `충족`이 된다.
# - 위임(AC1): 그 AC 줄마다 `위임 실행` 커밋 뒤에 바뀐 것이 없을 때만 `충족`이다.
# - 감사(AC3): 리포트 머리말 `감사 대상 커밋` 뒤에 바뀌었으면 어느 판정이든 옮기지 않고 `미검증`이다.
# - 통일(AC6): 세지 않는 변경의 목록은 공통 항목에 하나뿐이고 세 근거가 같은 항목을 가리킨다.
# 비교하지 못하면 바뀐 것과 같고(D8), 다른 이슈의 커밋과 기본 브랜치 병합으로 바뀐 파일도 센다(D9).

VC="$TMP/verify-change"
mkdir -p "$VC"

VC_BASES='위임 경로 대조 근거|최종 감사 리포트|자체 검증 대조 근거|'
# 세 근거에 똑같이 걸리는 비교 규칙. 하나라도 빠지면 그 근거의 판정이 달라진다.
VC_CMP=('저장소 최상위에서 `git diff --name-only --no-renames --ignore-submodules=none '"'"'<기준 커밋>'"'"' '"'"'<소스 SHA>'"'"'`로 기준 커밋과 제출할 소스 SHA를 비교합니다'
        '아래 `세지 않는 변경`에 들지 않는 변경이 하나라도 있으면 구현이나 판정 기준이 바뀐 것으로 봅니다'
        '커밋을 찾을 수 없거나 명령이 실패해 비교하지 못해도 바뀐 것으로 봅니다'
        '다른 이슈의 커밋이나 기본 브랜치 병합으로 바뀐 파일도 셉니다')
VC_ANY='커밋이 여럿이면 하나라도 그 뒤에 바뀐 것이 있을 때 바뀐 것으로 봅니다'
VC_WHY='`검증 뒤 변경`에서 바뀌었거나 비교하지 못해 `미검증`이 된 AC는 기준 커밋과 바뀐 파일(많으면 대표 파일과 개수)이나 비교하지 못한 이유를 적습니다'
VC_DLG_BASE='그 AC의 줄마다 `확인` 칸에 적힌 `위임 실행` 커밋입니다'
VC_DLG=('모두 `확인` 칸이 `위임 실행 <짧은 SHA>`이며 아래 `검증 뒤 변경`에서 그 줄들의 커밋 뒤에 바뀐 것이 없을 때만 위 상태 순서보다 먼저 `충족`으로 두고'
        '하나라도 아니면 위 상태 순서를 따릅니다')
VC_AUD_BASE=('리포트 머리말 `감사 대상 커밋` 줄의 커밋입니다' '그 줄이 없거나 줄에 `미커밋 포함`이 있으면 비교하지 못한 것이므로 바뀐 것으로 봅니다')
VC_AUD=('아래 `검증 뒤 변경`에서 `감사 대상 커밋` 뒤에 바뀐 것이 있거나 비교하지 못한 AC'
        '바뀌었거나 비교하지 못했으면 부분 충족(PARTIAL)과 미충족(FAIL) 판정도 옮기지 않습니다')
VC_USE='위임 경로 대조 근거, 최종 감사 리포트, 자체 검증 대조 근거의 `기록이 있는 이슈`가 모두 이 항목을 씁니다'
VC_SELF='아래 `검증 뒤 변경`에서 바뀐 것이 없을 때만 `충족`입니다'
VC_MOVED='spec·plan은 경로가 달라도 기준 커밋의 내용과 소스 SHA의 내용을 견줍니다'

# vc_item <SKILL.md> [<하위 행 머리>] → 공통 항목 `검증 뒤 변경` 전체나 그 하위 항목
vc_item() { if [ -n "${2:-}" ]; then dod_blk "$1" | item_of "$SV_VC_HEAD" | item_of "$2"; else dod_blk "$1" | item_of "$SV_VC_HEAD"; fi; }

# vc_rules <SKILL.md> <판정> → 근거와 관계없이 걸리는 비교 규칙과 근거 열 문장
vc_rules() {
  dp_need "$(vc_item "$1" '    - 비교: ')" "$2" '검증 뒤 변경의 비교' "${VC_CMP[@]}"
  dp_need "$(vc_item "$1" '    - 기준 커밋: ' | head -1)" "$2" '검증 뒤 변경의 기준 커밋' "$VC_ANY"
  dp_need "$(dod_blk "$1" | grep -E '^  - 근거 열')" "$2" '근거 열' "$VC_WHY"
}

# check_vc_delegate <SKILL.md> → `위임 실행` 커밋 뒤에 바뀐 AC가 `충족`이 될 수 있으면 위반 (0건이면 통과)
check_vc_delegate() {
  dp_need "$(vc_item "$1" '      - 위임 경로 대조 근거: ')" '위임 비교' '기준 커밋의 위임 경로 대조 근거' "$VC_DLG_BASE"
  dp_need "$(dod_blk "$1" | item_of "$DB_DOD_HEAD")" '위임 비교' '위임 경로 대조 근거' "${VC_DLG[@]}"
  vc_rules "$1" '위임 비교'
}

# check_vc_audit <SKILL.md> [<리포트 템플릿>] [<issue-audit SKILL.md>] → `감사 대상 커밋` 뒤에 바뀐 AC에 리포트 판정이 옮겨질 수 있거나,
# git-pr 이 이름으로 읽는 머리말이 issue-audit 원본에 없으면 위반 (0건이면 통과)
check_vc_audit() {
  local l
  dp_need "$(vc_item "$1" '      - 최종 감사 리포트: ')" '감사 비교' '기준 커밋의 최종 감사 리포트' "${VC_AUD_BASE[@]}"
  dp_need "$(dod_blk "$1" | grep -E '^    2\. `미검증`: ')" '감사 비교' '상태 순서 2 미검증' "${VC_AUD[@]}"
  vc_rules "$1" '감사 비교'
  l=$(grep -E '^> 감사 대상 커밋: ' "${2:-$AUDIT_TPL}")
  [ "$(printf '%s' "$l" | grep -c .)" -eq 1 ] || echo '감사 비교: 리포트 템플릿 머리말의 [> 감사 대상 커밋: ] 줄이 1개가 아님'
  dp_need "$l" '감사 비교' '리포트 템플릿의 감사 대상 커밋 줄' '미커밋 포함: <파일 경로>'
  dp_need "$(cat "${3:-$AUDIT_SKILL}")" '감사 비교' 'issue-audit SKILL.md' '리포트 머리말 `감사 대상 커밋` 줄에 적는다' '같은 줄에 `미커밋 포함: <파일 경로>`를 덧붙인다'
}

# check_vc_common <SKILL.md> → 공통 항목이 하나가 아니거나, 목록이 둘 이상이거나, 세 근거 가운데 이 항목을 거치지 않는 것이 있으면 위반
check_vc_common() {
  local blk it got n
  blk=$(dod_blk "$1")
  dp_one "$blk" '공통 항목' '완료의 정의 대조' "$SV_VC_HEAD"
  printf '%s\n' "$blk" | A="$SV_DOD_HEAD" B="$SV_VC_HEAD" awk 'index($0, ENVIRON["A"]) == 1 { a = NR } index($0, ENVIRON["B"]) == 1 { b = NR }
    END { if (!(a && b && b > a)) print "공통 항목: 검증 뒤 변경이 자체 검증 대조 근거 뒤가 아님" }'
  it=$(vc_item "$1")
  dp_need "$(printf '%s\n' "$it" | head -1)" '공통 항목' '검증 뒤 변경 첫 행' "$VC_USE"
  got=$(printf '%s\n' "$it" | sv_names 4)
  [ "$got" = "$SV_DOD_REC" ] || echo "공통 항목: 하위 목록 [$got]"
  got=$(vc_item "$1" '    - 기준 커밋: ' | sv_names 6)
  [ "$got" = "$VC_BASES" ] || echo "공통 항목: 기준 커밋을 정한 근거 [$got]"
  got=$(vc_item "$1" '    - 세지 않는 변경: ' | sv_names 6)
  [ "$got" = "$SV_DOD_SKIP" ] || echo "공통 항목: 세지 않는 변경 [$got]"
  # 목록과 비교 명령은 블록에 하나뿐이다. 근거마다 따로 두면 한쪽만 바뀐다.
  n=$(printf '%s\n' "$blk" | grep -cE '^ +- 세지 않는 변경: ')
  [ "$n" -eq 1 ] || echo "공통 항목: 세지 않는 변경 목록 ${n}개 (기대 1개)"
  n=$(printf '%s\n' "$blk" | grep -cF 'git diff --name-only')
  [ "$n" -eq 1 ] || echo "공통 항목: 비교 명령을 적은 행 ${n}개 (기대 1개)"
  dp_need "$(vc_item "$1" '    - 옮겨진 이슈 문서: ')" '공통 항목' '옮겨진 이슈 문서' "$VC_MOVED" '그 이관에 맞춰 고친 경로 참조는 바뀐 것으로 세지 않습니다'
  dp_need "$(printf '%s\n' "$blk" | item_of "$DB_DOD_HEAD")" '공통 항목' '위임 경로 대조 근거' "${VC_DLG[0]}"
  dp_need "$(printf '%s\n' "$blk" | grep -E '^    2\. `미검증`: ')" '공통 항목' '상태 순서 2 미검증' "${VC_AUD[0]}"
  dp_need "$(printf '%s\n' "$blk" | item_of "$SV_DOD_HEAD" | item_of '    - 기록이 있는 이슈: ')" '공통 항목' '자체 검증 대조 근거' "$VC_SELF"
}

# vc_drops <검사 함수> <판정> <묶음> <문구…> → 문구마다 지운 사본의 격추
vc_drops() {
  local f="$1" j="$2" g="$3" p; shift 3
  for p in "$@"; do drop_literal "$SKILL" "$p" > "$VC/drop.md"; db_case "$f" "$j" "$g" "[$p] 삭제 격추" "$VC/drop.md"; done
}

assert_rule check_vc_delegate pass '검증 뒤 변경 위임: 실제 SKILL.md 통과' "$SKILL"
assert_rule check_vc_audit pass '검증 뒤 변경 감사: 실제 SKILL.md와 issue-audit 머리말 이름 통과' "$SKILL"
assert_rule check_vc_common pass '세지 않는 변경 통일: 세 근거가 같은 공통 항목을 가리키는 실제 SKILL.md 통과' "$SKILL"

# 위임: 문구 삭제와 조건을 느슨하게 바꾼 사본.
vc_drops check_vc_delegate '위임 비교' '검증 뒤 변경 위임' "$VC_DLG_BASE" "${VC_DLG[@]}" "${VC_CMP[@]}" "$VC_ANY" "$VC_WHY"
ad_swap '이며 아래 `검증 뒤 변경`에서 그 줄들의 커밋 뒤에 바뀐 것이 없을 때만 위 상태 순서보다 먼저' '이면 위 상태 순서보다 먼저' > "$VC/d-old.md"
db_case check_vc_delegate '위임 비교' '검증 뒤 변경 위임' '바뀐 것을 보지 않는 옛 조건으로 되돌리기 격추' "$VC/d-old.md"
ad_swap '비교하지 못해도 바뀐 것으로 봅니다' '비교하지 못하면 바뀌지 않은 것으로 봅니다' > "$VC/d-blind.md"
db_case check_vc_delegate '위임 비교' '검증 뒤 변경 위임' '비교하지 못하면 바뀌지 않은 것으로 보기 격추' "$VC/d-blind.md"
ad_swap '병합으로 바뀐 파일도 셉니다' '병합으로 바뀐 파일은 세지 않습니다' > "$VC/d-merge.md"
db_case check_vc_delegate '위임 비교' '검증 뒤 변경 위임' '다른 이슈의 커밋과 병합을 세지 않기 격추' "$VC/d-merge.md"
ad_swap '커밋이 여럿이면 하나라도' '커밋이 여럿이면 가장 최근 커밋 하나만 보고' > "$VC/d-last.md"
db_case check_vc_delegate '위임 비교' '검증 뒤 변경 위임' '여러 커밋 가운데 하나만 비교하기 격추' "$VC/d-last.md"

# 감사: 문구 삭제, 뜻을 바꾼 사본, 머리말 이름이 바뀐 issue-audit 원본.
vc_drops check_vc_audit '감사 비교' '검증 뒤 변경 감사' "${VC_AUD_BASE[@]}" "${VC_AUD[@]}" "${VC_CMP[@]}" "$VC_WHY"
ad_swap '바뀌었거나 비교하지 못했으면 부분 충족(PARTIAL)과 미충족(FAIL) 판정도 옮기지 않습니다' '부분 충족(PARTIAL)과 미충족(FAIL) 판정은 그대로 옮깁니다' > "$VC/a-partial.md"
db_case check_vc_audit '감사 비교' '검증 뒤 변경 감사' '바뀐 뒤에도 부분 충족과 미충족 판정 옮기기 격추' "$VC/a-partial.md"
ad_swap '`미커밋 포함`이 있으면 비교하지 못한 것이므로 바뀐 것으로 봅니다' '`미커밋 포함`이 있으면 앞의 커밋만 비교합니다' > "$VC/a-dirty.md"
db_case check_vc_audit '감사 비교' '검증 뒤 변경 감사' '미커밋 산출물이 든 감사를 커밋만 비교하기 격추' "$VC/a-dirty.md"
V="${VC_AUD[0]}" awk '/^    2\. `미검증`: / { i = index($0, ENVIRON["V"]); if (i) $0 = substr($0, 1, i - 1) "판정이 없는 AC" substr($0, i + length(ENVIRON["V"])) }
  { print } /^    3\. / { print "       " ENVIRON["V"] }' "$SKILL" > "$VC/a-moved.md"
db_case check_vc_audit '감사 비교' '검증 뒤 변경 감사' '미검증 조건을 판정 옮기기 행 뒤로 이동 격추' "$VC/a-moved.md"
sed 's/^> 감사 대상 커밋: /> 대상 커밋: /' "$AUDIT_TPL" > "$VC/a-tpl.md"
if cmp -s "$AUDIT_TPL" "$VC/a-tpl.md"; then ng '검증 뒤 변경 감사: 리포트 템플릿 머리말 이름 바꾸기 격추 (변형이 원본과 같음)'
else assert_rule check_vc_audit '감사 비교' '검증 뒤 변경 감사: 리포트 템플릿 머리말 이름 바꾸기 격추' "$SKILL" "$VC/a-tpl.md"; fi

# 통일: 공통 항목의 자리, 목록 늘리기, 근거마다 다른 목록, 한 근거만 빠진 사본.
vc_drops check_vc_common '공통 항목' '세지 않는 변경 통일' "$VC_USE" "$VC_MOVED" "${VC_DLG[0]}" "${VC_AUD[0]}" "$VC_SELF"
VC_L="$(vc_item "$SKILL" | head -1)"
db_move "$SKILL" "$VC_L" "$DB_SKIP_HEAD" > "$VC/c-out.md"
db_case check_vc_common '공통 항목' '세지 않는 변경 통일' '공통 항목의 완료의 정의 대조 밖 이동 격추' "$VC/c-out.md"
for p in '위임 경로 대조 근거' '최종 감사 리포트' '자체 검증 대조 근거'; do
  P="      - $p: " awk 'index($0, ENVIRON["P"]) != 1' "$SKILL" > "$VC/c-base.md"
  db_case check_vc_common '공통 항목' '세지 않는 변경 통일' "기준 커밋에서 [$p] 행 삭제 격추" "$VC/c-base.md"
done
sv_after '    - 비교: ' '    - 리뷰 반영: 리뷰를 반영한 변경은 세지 않습니다.' > "$VC/c-extra.md"
db_case check_vc_common '공통 항목' '세지 않는 변경 통일' '공통 항목에 리뷰 반영 예외 추가 격추' "$VC/c-extra.md"
sv_after '      - 체크박스: ' '      - 문서 파일: `.md` 파일의 변경입니다.' > "$VC/c-skip.md"
db_case check_vc_common '공통 항목' '세지 않는 변경 통일' '세지 않는 변경에 문서 파일 추가 격추' "$VC/c-skip.md"
sv_after "$DB_DOD_HEAD" '    - 세지 않는 변경: 문서 파일의 변경입니다.' > "$VC/c-two.md"
db_case check_vc_common '공통 항목' '세지 않는 변경 통일' '위임 경로 대조 근거에 따로 둔 목록 추가 격추' "$VC/c-two.md"

# 사본 대조가 목록을 실제로 찾아 견주는지 본다. 자리를 잘못 읽어 빈 목록을 얻으면 아래 사본이 통과하거나 실제 파일이 실패한다.
awk 'index($0, "      - `이관` 줄: ") != 1' "$SKILL" > "$VC/p-less.md"
su_case 'git-pr 목록에서만 이관 줄 삭제 격추' "$SKILL" "$VC/p-less.md" "$WORK_SKILL" "$VC/p-less.md"
sv_after '      - 체크박스: ' '      - 문서 파일: `.md` 파일의 변경입니다.' > "$VC/p-extra.md"
su_case 'git-pr 목록에만 항목 추가 격추' "$SKILL" "$VC/p-extra.md" "$WORK_SKILL" "$VC/p-extra.md"
drop_literal "$SKILL" '삭제, 내용 변경, ' '^      - `이관` 줄: ' > "$VC/p-nd.md"
su_case 'git-pr 이관 줄에서만 삭제와 내용 변경을 뺀 사본 격추' "$SKILL" "$VC/p-nd.md" "$WORK_SKILL" "$VC/p-nd.md"
H='    - 세지 않는 변경: ' awk 'index($0, ENVIRON["H"]) == 1 { s = 1; next } s && /^      / { next } { s = 0; print }' "$SKILL" > "$VC/p-none.md"
su_case 'git-pr 목록 전체 삭제 격추' "$SKILL" "$VC/p-none.md" "$WORK_SKILL" "$VC/p-none.md"
awk '/^- \*\*바뀌었는지의 판별\*\*: / { print; s = 1; next } s && /^  - / { next } { s = 0; print }' "$WORK_SKILL" > "$VC/w-none.md"
su_case '두 목록을 모두 지워 빈 목록끼리 견주는 사본 격추' "$WORK_SKILL" "$VC/w-none.md" "$VC/w-none.md" "$VC/p-none.md"

# --- 위임 경로 PR의 검증 뒤 변경 (issue #183) ----------------------------------------------
#
# 판정이나 감사 뒤에 바뀐 위임 이슈가 하나라도 든 PR은 위임 경로 PR이 아니어서 제출 승인을 받는다(AC2). 비교하지 못한 이슈도 같다(D8).
# 규칙은 `위임 경로 PR` 둘째 조건 행의 끝 문장들이다. 비교 방법과 세지 않는 변경은 되풀이하지 않고 `검증 뒤 변경`을 가리킨다.
# 예외 문장이 뒤에 붙어도 걸리게, 감사를 받은 위임 이슈의 조건 뒤부터 행 끝까지를 글자 그대로 견준다.

VS_COND=('이슈마다 `완료의 정의 대조`의 `검증 뒤 변경`에서 바뀐 것이 없어야 합니다.'
         '비교하지 못한 이슈도 바뀐 것으로 봅니다.'
         '이 조건은 감사를 받은 위임 이슈에도 똑같이 적용하며, 이슈가 여럿이면 하나만 바뀌었어도 위임 경로 PR이 아닙니다.'
         '기준 커밋은 감사를 받은 위임 이슈에서는 리포트 머리말의 `감사 대상 커밋`이고, 그 밖의 위임 이슈에서는 `테스트 계획`의 모든 줄에 적힌 `위임 실행` 커밋입니다.')
# 감사를 생략한 위임에 감사 리포트가 있으면 본문은 리포트 판정을 쓰므로 `위임 실행` 기록만으로 승인을 생략하지 않는다 (최종 감사 1차 F-3)
VS_REPORT=('감사를 받은 위임 이슈가 아닌 위임 이슈에 최종 감사 리포트가 있으면, 리포트의 판정과 관계없이 위임 경로 PR이 아닙니다.'
           '리포트는 `완료의 정의 대조`의 대조 근거와 같은 순서로 찾습니다.'
           '본문은 리포트 판정을 쓰는데 `위임 실행` 기록만 보고 승인 질의를 생략하지 않기 위해서입니다.')
VS_SRC=('소스 SHA는 1단계 전에는 소스 브랜치의 현재 커밋을 쓰고, 다시 판정할 때는 2단계에서 고정한 기준 SHA를 씁니다.'
        '2단계에서 고정한 기준 SHA가 앞선 판정에 쓴 커밋과 다르면 이슈 목록이 같아도 다시 판정합니다.')
VS_STOP=('바뀐 것이 드러나면 git-pr은 AC 판정을 다시 실행하지 않고 issue-work의 다시 실행으로 되돌리지도 않습니다.'
         '바뀐 파일이나 비교하지 못한 이유를 알린 뒤 1단계 유형 확인과 3단계 승인을 거칩니다.')

# vs_cond <SKILL.md> → `위임 경로 PR`의 둘째 조건 행
vs_cond() { dp_intro "$1" | dp_span "$DP_INTRO_HEAD" | dp_span "$DP_RUN_HEAD"; }

# check_vs <SKILL.md> → 바뀌었거나 비교하지 못한 위임 이슈가 든 PR이 1·3단계 승인 없이 제출될 수 있으면 위반 (0건이면 통과)
check_vs() {
  local it p
  it=$(vs_cond "$1")
  for p in "${VS_COND[@]}" "${VS_REPORT[@]}" "${VS_SRC[@]}" "${VS_STOP[@]}"; do
    printf '%s\n' "$it" | grep -F -- "$p" > /dev/null || echo "승인 생략: 둘째 조건에 [$p] 없음"
  done
  printf '%s\n' "$it" | K="${AD_COND_KEEP[0]}. " W="${VS_COND[*]} ${VS_REPORT[*]} ${VS_SRC[*]} ${VS_STOP[*]}" awk '
    { i = index($0, ENVIRON["K"]); if (i && substr($0, i + length(ENVIRON["K"])) == ENVIRON["W"]) ok = 1 }
    END { if (NR != 1 || !ok) print "승인 생략: 둘째 조건의 끝 문장이 정한 글자와 다름" }'
  # 조건을 채우지 못한 PR이 승인으로 가는 연결과, 조건이 가리키는 비교 규칙
  dp_need "$(dp_intro "$1" | dp_span "$DP_INTRO_HEAD" | head -1)" '승인 생략' '위임 경로 PR 첫 행' "${DP_INTRO_TEXT[1]}" "${DP_TIMING[2]}" "${DP_TIMING[3]}"
  dp_need "$(dp_step "$1" 1 | dp_span "$DP_STEP_HEAD")" '승인 생략' '1단계 위임 경로 행' "${DP_S1[0]}"
  dp_need "$(dp_step "$1" 3 | dp_span "$DP_STEP_HEAD")" '승인 생략' '3단계 위임 경로 행' "${DP_S3[0]}"
  dp_need "$(dp_intro "$1" | dp_span "$DP_ASK_HEAD")" '승인 생략' '위임 경로 PR의 질의' "${DP_ASK_TEXT[1]}"
  dp_need "$(vc_item "$1" '      - 위임 경로 대조 근거: ')" '승인 생략' '기준 커밋의 위임 경로 대조 근거' "$VC_DLG_BASE"
  dp_need "$(vc_item "$1" '      - 최종 감사 리포트: ')" '승인 생략' '기준 커밋의 최종 감사 리포트' "${VC_AUD_BASE[@]}"
  vc_rules "$1" '승인 생략'
}

# vs_case <설명> <원래 문장> <바꾼 문장> → 뜻을 바꾼 사본의 격추
vs_case() {
  ad_swap "$2" "$3" > "$VC/s-swap.md"
  db_case check_vs '승인 생략' '검증 뒤 변경 제출' "$1" "$VC/s-swap.md"
}

assert_rule check_vs pass '검증 뒤 변경 제출: 실제 SKILL.md 통과' "$SKILL"
vc_drops check_vs '승인 생략' '검증 뒤 변경 제출' "${VS_COND[@]}" "${VS_REPORT[@]}" "${VS_SRC[@]}" "${VS_STOP[@]}" \
  "${DP_INTRO_TEXT[1]}" "${DP_TIMING[2]}" "${DP_TIMING[3]}" "${DP_S1[0]}" "${DP_S3[0]}" "${DP_ASK_TEXT[1]}" \
  "$VC_DLG_BASE" "${VC_AUD_BASE[@]}" "${VC_CMP[@]}"
vs_case '비교하지 못한 이슈를 바뀌지 않은 것으로 보기 격추' "${VS_COND[1]}" '비교하지 못한 이슈는 바뀌지 않은 것으로 봅니다.'
vs_case '감사를 받은 위임 이슈를 조건에서 빼기 격추' '이 조건은 감사를 받은 위임 이슈에도 똑같이 적용하며' '이 조건은 감사를 받은 위임 이슈에는 적용하지 않으며'
vs_case '여러 이슈 가운데 하나만 바뀌면 위임 경로 PR로 두기 격추' '하나만 바뀌었어도 위임 경로 PR이 아닙니다.' '모두 바뀌었을 때만 위임 경로 PR이 아닙니다.'
vs_case '위임 실행 커밋을 한 줄에서만 읽기 격추' '모든 줄에 적힌 `위임 실행` 커밋입니다.' '마지막 줄에 적힌 `위임 실행` 커밋입니다.'
vs_case '다시 판정할 때 처음 커밋을 그대로 쓰기 격추' '다시 판정할 때는 2단계에서 고정한 기준 SHA를 씁니다.' '다시 판정할 때도 같은 커밋을 씁니다.'
vs_case 'git-pr이 다시 실행하고 승인 없이 제출하기 격추' "${VS_STOP[*]}" '바뀐 것이 드러나면 git-pr이 AC 판정을 다시 실행하고, 통과하면 위임 경로 PR로 제출합니다.'
vs_case '감사가 충족으로 판정한 리포트를 조건에서 빼기 격추' '리포트의 판정과 관계없이 위임 경로 PR이 아닙니다.' '리포트의 1단계 상태가 충족이 아니면 위임 경로 PR이 아닙니다.'
vs_case '끝에 병합 예외 추가 격추' "${VS_STOP[1]}" "${VS_STOP[1]} 기본 브랜치 병합으로만 바뀌었으면 위임 경로 PR로 봅니다."
V=" ${VS_COND[*]} ${VS_REPORT[*]} ${VS_SRC[*]} ${VS_STOP[*]}" H="$DP_ISSUE_HEAD" awk '
  (i = index($0, ENVIRON["V"])) { $0 = substr($0, 1, i - 1) substr($0, i + length(ENVIRON["V"])) }
  index($0, ENVIRON["H"]) == 1 { $0 = $0 ENVIRON["V"] } { print }' "$SKILL" > "$VC/s-out.md"
db_case check_vs '승인 생략' '검증 뒤 변경 제출' '조건을 위임 경로 이슈 항목으로 이동 격추' "$VC/s-out.md"

# 후속 브랜치(K-0093): 원래 위임 PR이 머지되기 전에 갈라진 브랜치는 archive의 지난 위임 기록을 물려받는다. 임시 저장소에서
# SKILL.md의 비교 명령을 꺼내 실행해, 갈라진 브랜치가 구현이나 판정 기준을 바꾸면 드러나 승인을 받는지 본다.
# 세지 않는 변경만 더한 브랜치는 원래 위임 브랜치와 비교 결과가 같아 막지 못한다. 수용한 한계이며(D12) 아래에서 그대로 확인한다.
# 물려받은 GIT_* 환경 변수를 모두 비우고 저장소 안 설정만 쓴다(K-0101).

fb="$VC/repo"
fb_a='.ai/90_issues/active'
fb_z='.ai/90_issues/archive'
fb_run() { ( unset "${!GIT_@}"; export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null; cd "$fb" && "$@" ); }
fb_git() { fb_run git "$@"; }
fb_commit() { fb_git add -A && fb_git commit -qm "$1"; }
fb_is() { if [ "$1" = "$2" ]; then ok "검증 뒤 변경 후속 브랜치: $3"; else ng "검증 뒤 변경 후속 브랜치: $3 (기대 [$2], 실제 [$1])"; fi; }

# fb_docs <이슈> → active에 spec·plan·summary를 쓴다. 마무리 문서는 docs/guide.md 하나다
fb_docs() {
  mkdir -p "$fb/$fb_a/$1"
  printf -- '- [ ] AC1: 결과를 낸다. (R1)\n' > "$fb/$fb_a/$1/$1-spec.md"
  printf '| AC | 레벨 | 확인 |\n|----|------|------|\n| AC1 | [D] |  |\n\n### Task N (고정): 마무리\n\n- 문서: `docs/guide.md`\n' > "$fb/$fb_a/$1/$1-plan.md"
  printf -- '- **진행 경로**: 위임\n' > "$fb/$fb_a/$1/$1-summary.md"
}
# fb_record <이슈> <짧은 SHA> <전체 SHA> → 확인 칸·AC 체크·리포트를 적는다. 이슈 디렉토리가 있는 쪽을 고친다
fb_record() {
  local d="$fb/$fb_a/$1"
  [ -d "$d" ] || d="$fb/$fb_z/$1"
  S="$2" awk '/^\| AC1 / { $0 = "| AC1 | [D] | 위임 실행 " ENVIRON["S"] " |" } { print }' "$d/$1-plan.md" > "$VC/plan.tmp" && cp "$VC/plan.tmp" "$d/$1-plan.md"
  sed 's/^- \[ \]/- [x]/' "$d/$1-spec.md" > "$VC/spec.tmp" && cp "$VC/spec.tmp" "$d/$1-spec.md"
  printf '> 감사 회차: 1차 (최종)\n> 감사 대상 커밋: %s\n' "$3" > "$d/$1-audit-report.md"
}
# fb_finish <이슈> → HEAD를 검증 커밋으로 적고 archive로 옮겨 커밋한다
fb_finish() {
  fb_record "$1" "$(fb_git rev-parse --short HEAD)" "$(fb_git rev-parse HEAD)"
  mkdir -p "$fb/$fb_z" && mv "$fb/$fb_a/$1" "$fb/$fb_z/$1" && fb_commit "finish $1"
}

# fb_bases <SKILL.md> <소스> <이슈> <위임|감사> → SKILL.md의 기준 커밋이 가리키는 표기 뒤의 SHA (줄마다 하나)
fb_bases() {
  local h f m
  case "$4" in
    (위임) h='      - 위임 경로 대조 근거: '; f="$3-plan.md" ;;
    (*) h='      - 최종 감사 리포트: '; f="$3-audit-report.md" ;;
  esac
  m=$(vc_item "$1" "$h" | sed -n 's/.*`\([^`]*\)` \(줄의 \)\{0,1\}커밋입니다.*/\1/p')
  [ -n "$m" ] || return
  fb_git show "$2:$fb_z/$3/$f" | grep -oE "$m:? [0-9a-f]{7,40}" | awk '{ print $NF }' | sort -u
}
# fb_diff <SKILL.md> <기준 커밋> <소스> → SKILL.md의 비교 명령을 실행한 출력과 종료 코드
fb_diff() {
  local c
  c=$(vc_item "$1" '    - 비교: ' | grep -oE '`git diff [^`]*`' | tr -d '`')
  [ "$(printf '%s\n' "$c" | grep -c .)" -eq 1 ] || return 9
  c=$(printf '%s\n' "$c" | A="$2" B="$3" awk '{ gsub(/<기준 커밋>/, ENVIRON["A"]); gsub(/<소스 SHA>/, ENVIRON["B"]); print }')
  fb_run eval "$c" 2> /dev/null
}
# fb_norm → 체크 표시와 표의 마지막 칸(`확인`)을 지운 내용
fb_norm() { sed -e 's/^- \[x\]/- [ ]/' -e 's/|[^|]*|$/|/'; }
# fb_counted <SKILL.md> <소스> <이슈> <위임|감사> → 바뀐 것으로 세는 파일을 한 줄로. 비교하지 못하면 `비교 못함`
fb_counted() {
  local bases b out rec doc f n
  bases=$(fb_bases "$@")
  [ -n "$bases" ] || { echo '비교 못함'; return; }
  rec=$(vc_item "$1" '      - 이슈 작업 기록: ' | grep -oE '`\.ai/[^`]*/`' | tr -d '`')
  doc=$(fb_git show "$2:$fb_z/$3/$3-plan.md" | awk '/^### Task N/ { s = 1 } s' | grep -oE '`[^`]*`' | tr -d '`')
  for b in $bases; do
    out=$(fb_diff "$1" "$b" "$2") || { echo '비교 못함'; continue; }
    printf '%s\n' "$out" | grep . | while IFS= read -r f; do
      n="${f##*/}"
      case "$n" in
        ("$3-spec.md"|"$3-plan.md") cmp -s <(fb_git show "$b:$fb_a/$3/$n" | fb_norm) <(fb_git show "$2:$fb_z/$3/$n" | fb_norm) || echo "$n"; continue ;;
      esac
      printf '%s\n' "$rec" | F="$f" awk '$0 != "" && index(ENVIRON["F"], $0) == 1 { s = 1 } END { exit !s }' && continue
      printf '%s\n' "$doc" | grep -xF -- "$f" > /dev/null || echo "$f"
    done
  done | sort -u | paste -sd' ' -
}
# fb_pr <SKILL.md> <소스> <위임|감사> <이슈…> → 둘째 조건에 변경 없음이 있을 때만 이슈마다 비교해 제출 방식을 정한다
fb_pr() {
  local s="$1" src="$2" k="$3" i c why=''
  shift 3
  if vs_cond "$s" | grep -F -- "${VS_COND[0]}" > /dev/null; then
    for i in "$@"; do c=$(fb_counted "$s" "$src" "$i" "$k"); [ -z "$c" ] || why="$why $i($c)"; done
  fi
  if [ -n "$why" ]; then echo "승인:$why"; else echo '승인 없이 제출'; fi
}

mkdir -p "$fb/docs"
{
  fb_git init -q && fb_git config user.name t && fb_git config user.email t@example.com && fb_git config commit.gpgsign false
  printf 'v0\n' | tee "$fb/app.sh" "$fb/other.sh" "$fb/docs/guide.md" > /dev/null
  fb_commit init && fb_git branch -M main
  # 원래 위임 브랜치: 구현 커밋, 이어서 마무리 문서·기록·archive 이관 커밋
  fb_git checkout -q -b work && printf 'v1\n' > "$fb/app.sh" && fb_docs issue-0001 && fb_commit impl
  printf 'v1\n' > "$fb/docs/guide.md" && fb_finish issue-0001
  fb_sha=$(fb_git rev-parse work~1)
  # 머지 전에 갈라진 브랜치: 구현 변경, 판정 기준 변경, 세지 않는 변경만, 찾을 수 없는 기준 커밋
  fb_git checkout -q -b follow-impl work && printf 'v2\n' > "$fb/app.sh" && fb_commit impl2
  fb_git checkout -q -b follow-spec work && printf -- '- [x] AC1: 다른 결과를 낸다. (R1)\n' > "$fb/$fb_z/issue-0001/issue-0001-spec.md" && fb_commit spec2
  fb_git checkout -q -b follow-skip work && printf 'v2\n' > "$fb/docs/guide.md" && mkdir -p "$fb/.ai/70_ledger" && printf 'K\n' > "$fb/.ai/70_ledger/k.md" && fb_commit docs2
  fb_git checkout -q -b follow-lost work && fb_record issue-0001 1234567 1234567123456712345671234567123456712345 && fb_commit lost
  # 통합 배포: 먼저 검증한 issue-0001 뒤에 issue-0002를 구현하고 검증한다
  fb_git checkout -q -b integ work && printf 'v1\n' > "$fb/other.sh" && fb_docs issue-0002 && fb_commit impl-2 && fb_finish issue-0002
} > /dev/null 2>&1 || ng '검증 뒤 변경 후속 브랜치: 임시 저장소 준비 실패'

fb_is "$(GIT_DIR="$TMP/work/.git" GIT_WORK_TREE="$TMP/work" fb_git rev-parse --show-toplevel)" "$(cd "$fb" && pwd -P)" '물려받은 GIT_DIR이 있어도 임시 저장소에서 실행한다'
fb_is "$(fb_git diff --name-only main...follow-impl | grep -cxF "$fb_z/issue-0001/issue-0001-summary.md")" 1 '갈라진 브랜치의 main 대비 diff에 지난 위임 summary가 들어 있다'
fb_is "$(fb_diff "$SKILL" "$fb_sha" work | grep -v "^\.ai/90_issues/")" 'docs/guide.md' '원래 위임 브랜치에서는 이슈 기록과 마무리 문서만 나온다'
for k in 위임 감사; do
  fb_is "$(fb_bases "$SKILL" work issue-0001 "$k" | wc -l | tr -d ' ')" 1 "$k: 기록에서 기준 커밋을 읽는다"
  fb_is "$(fb_pr "$SKILL" work "$k" issue-0001)" '승인 없이 제출' "$k: 마무리만 한 원래 위임 브랜치는 승인 없이 제출한다"
  fb_is "$(fb_pr "$SKILL" follow-impl "$k" issue-0001)" '승인: issue-0001(app.sh)' "$k: 실제 SKILL.md 통과, 구현을 고친 갈라진 브랜치는 승인을 받는다"
  fb_is "$(fb_pr "$SKILL" follow-spec "$k" issue-0001)" '승인: issue-0001(issue-0001-spec.md)' "$k: 실제 SKILL.md 통과, 판정 기준을 고친 갈라진 브랜치는 승인을 받는다"
  fb_is "$(fb_pr "$SKILL" follow-lost "$k" issue-0001)" '승인: issue-0001(비교 못함)' "$k: 실제 SKILL.md 통과, 기준 커밋을 찾을 수 없으면 승인을 받는다"
  fb_is "$(fb_pr "$SKILL" integ "$k" issue-0001 issue-0002)" '승인: issue-0001(other.sh)' "$k: 실제 SKILL.md 통과, 두 이슈 가운데 하나만 바뀌어도 승인을 받는다"
  fb_is "$(fb_pr "$SKILL" follow-skip "$k" issue-0001)" '승인 없이 제출' "$k: 남는 한계(K-0093), 세지 않는 변경만 더한 갈라진 브랜치는 막지 못한다"
done

# 위 판정이 SKILL.md의 문장과 명령을 실제로 쓰는지 본다.
drop_literal "$SKILL" "${VS_COND[0]}" > "$VC/f-cond.md"
fb_is "$(fb_pr "$VC/f-cond.md" follow-impl 위임 issue-0001)" '승인 없이 제출' '변경 없음 조건을 지운 사본은 고친 구현을 승인 없이 제출한다'
ad_swap 'git diff --name-only --no-renames ' 'git diff --name-only --no-renames --diff-filter=A ' > "$VC/f-filter.md"
fb_is "$(fb_counted "$VC/f-filter.md" follow-impl issue-0001 위임)" '' '더한 파일만 보는 명령으로 바꾼 사본은 고친 구현을 놓친다'
H='    - 비교: ' awk 'index($0, ENVIRON["H"]) != 1' "$SKILL" > "$VC/f-none.md"
fb_is "$(fb_counted "$VC/f-none.md" work issue-0001 위임)" '비교 못함' '비교 명령이 없는 사본은 원래 위임 브랜치도 비교하지 못한다'

# 서브모듈의 변경을 숨기는 Git 설정 (최종 감사 1차 F-2): 검증 뒤에 구현 서브모듈의 커밋만 바꾼 브랜치도 드러나 승인을 받는다.
# 서브모듈이 없는 저장소에서는 옵션이 비교 결과를 바꾸지 않는다.

fb_is "$(fb_diff "$SKILL" "$fb_sha" follow-impl)" "$(fb_git diff --name-only --no-renames "$fb_sha" follow-impl)" '서브모듈이 없는 저장소에서는 옵션이 비교 결과를 바꾸지 않는다'

fb="$VC/sub"
fb_engine() { fb_git update-index --add --cacheinfo "160000,$1,engine"; }
mkdir -p "$fb/engine"
{
  fb_git init -q && fb_git config user.name t && fb_git config user.email t@example.com && fb_git config commit.gpgsign false
  printf '[submodule "engine"]\n\tpath = engine\n\turl = ./engine\n\tignore = all\n' > "$fb/.gitmodules"
  printf 'v0\n' > "$fb/app.sh" && fb_commit init && fb_git branch -M main
  fb_git checkout -q -b work && printf 'v1\n' > "$fb/app.sh" && fb_docs issue-0001 && fb_git add -A && fb_engine 1111111111111111111111111111111111111111 && fb_git commit -qm impl
  fb_finish issue-0001 && fb_sha=$(fb_git rev-parse work~1)
  fb_git checkout -q -b follow-engine work && fb_engine 2222222222222222222222222222222222222222 && fb_git commit -qm engine
} > /dev/null 2>&1 || ng '검증 뒤 변경 후속 브랜치: 서브모듈 임시 저장소 준비 실패'
drop_literal "$SKILL" ' --ignore-submodules=none' '^    - 비교: ' > "$VC/f-sub.md"
fb_is "$(cmp -s "$SKILL" "$VC/f-sub.md" && echo 같음)" '' '서브모듈 옵션을 지운 사본이 원본과 다르다'
for c in '.gitmodules의 ignore' 'diff.ignoreSubmodules'; do
  # 서브모듈마다 정한 ignore가 diff.ignoreSubmodules보다 먼저 쓰이므로 둘째 설정에서는 작업 트리의 .gitmodules에서 ignore를 지운다
  [ "$c" = 'diff.ignoreSubmodules' ] && { fb_git config -f .gitmodules --unset submodule.engine.ignore; fb_git config diff.ignoreSubmodules all; }
  fb_is "$(fb_git diff --name-only --no-renames "$fb_sha" follow-engine | grep -cxF engine)" 0 "$c 설정은 옵션 없는 명령에서 서브모듈 변경을 숨긴다"
  for k in 위임 감사; do
    fb_is "$(fb_pr "$SKILL" work "$k" issue-0001)" '승인 없이 제출' "$k: $c 설정에서 서브모듈이 그대로면 승인 없이 제출한다"
    fb_is "$(fb_pr "$SKILL" follow-engine "$k" issue-0001)" '승인: issue-0001(engine)' "$k: 실제 SKILL.md 통과, $c 설정이 있어도 서브모듈만 바꾼 브랜치는 승인을 받는다"
  done
done
fb_is "$(fb_pr "$VC/f-sub.md" follow-engine 위임 issue-0001)" '승인 없이 제출' '서브모듈 옵션을 지운 사본은 바뀐 서브모듈을 승인 없이 제출한다'

# 감사 리포트가 함께 있는 위임 이슈 (최종 감사 1차 F-3): 본문의 AC 상태와 제출 방식이 같은 근거를 쓰는지 본다.
# 위 `fb_docs`와 달리 감사를 생략한 위임과 감사를 받은 위임을 실제 기록 형식의 별도 이슈로 만들고, 위임의 종류를 summary에서 읽는다.

fb="$VC/report"
# fr_issue <이슈> <감사 실행> <최종 audit 모델> <확인 칸> → archive에 spec·plan·summary를 쓴다
fr_issue() {
  local d="$fb/$fb_z/$1"
  mkdir -p "$d"
  printf -- '- [x] AC1: 결과를 낸다. (R1)\n' > "$d/$1-spec.md"
  printf '| AC | 레벨 | 확인 |\n|----|------|------|\n| AC1 | [D] | %s |\n\n### Task N (고정): 마무리\n\n- 문서: `docs/guide.md`\n' "$4" > "$d/$1-plan.md"
  printf '| 구분 | 모델 | effort |\n|------|------|--------|\n| 최종 audit 모델 | %s | high |\n\n- **진행 경로**: 위임\n- **감사 실행**: %s\n' "$3" "$2" > "$d/$1-summary.md"
}
# fr_report <이슈> <감사 대상 커밋 줄의 값> <AC1 판정> <1단계 상태> → 최종 감사 리포트를 쓴다
fr_report() {
  printf '> 감사 회차: 1차 (이전 리포트: 없음)\n> 감사 대상 커밋: %s\n\n- 1단계 적합성: %s\n- 2단계 위험도: 통과(PASS)\n\n| AC | 완료의 정의 항목 | 판정 | 근거 |\n|----|------------------|------|------|\n| AC1 | 결과를 낸다. | %s | 러너 |\n' \
    "$2" "$4" "$3" > "$fb/$fb_z/$1/$1-audit-report.md"
}
# fr_judge <SKILL.md> <소스> <이슈> → `<본문의 AC1 상태> / <제출 방식>`. 위임의 종류, 확인 칸, 리포트는 소스 커밋의 기록에서 읽는다
fr_judge() {
  local d="$2:$fb_z/$3/$3" sum rep run model chk audited='' bad ac how='승인'
  sum=$(fb_git show "$d-summary.md"); rep=$(fb_git show "$d-audit-report.md" 2> /dev/null)
  model=$(printf '%s\n' "$sum" | awk -F' *[|] *' '$2 == "최종 audit 모델" { print $3 }')
  chk=$(fb_git show "$d-plan.md" | awk -F' *[|] *' '$2 == "AC1" { print $4 }')
  printf '%s\n' "$sum" | grep -xF -- '- **감사 실행**: 자동 호출' > /dev/null && [ -n "$model" ] && [ "$model" != 생략 ] && audited=y
  if [ -n "$rep" ]; then
    bad=$(fb_counted "$1" "$2" "$3" 감사)
    ! printf '%s\n' "$rep" | grep -E '^> 감사 대상 커밋: .*미커밋 포함' > /dev/null || bad='비교 못함'
    ac=$(printf '%s\n' "$rep" | awk -F' *[|] *' '$2 == "AC1" { print $4 }'); ac="${ac%(*}"
  else
    bad=$(fb_counted "$1" "$2" "$3" 위임); ac=충족
  fi
  [ -z "$bad" ] || ac=미검증
  if [ -n "$audited" ]; then
    [ -n "$rep" ] && [ "$chk" = '최종 1차' ] && [ -z "$bad" ] && printf '%s\n' "$rep" | grep -xF -- '- 1단계 적합성: 충족(PASS)' > /dev/null && how='승인 없이 제출'
  else
    run=$(fb_counted "$1" "$2" "$3" 위임)
    case "$chk" in ('위임 실행 '*) [ -n "$run" ] || how='승인 없이 제출' ;; esac
    [ -z "$rep" ] || ! vs_cond "$1" | grep -F -- "${VS_REPORT[0]}" > /dev/null || how='승인'
  fi
  echo "$ac / $how"
}
fr_is() { if [ "$1" = "$2" ]; then ok "검증 뒤 변경 제출: $3"; else ng "검증 뒤 변경 제출: $3 (기대 [$2], 실제 [$1])"; fi; }

mkdir -p "$fb/docs"
{
  fb_git init -q && fb_git config user.name t && fb_git config user.email t@example.com && fb_git config commit.gpgsign false
  printf 'v0\n' | tee "$fb/app.sh" "$fb/docs/guide.md" > /dev/null && fb_commit init
  printf 'v1\n' > "$fb/app.sh" && mkdir -p "$fb/$fb_a"
  # 판정 기준 커밋에는 active의 spec·plan이 있다. 확인 칸은 비어 있다
  for i in 1 2 3 4 5; do fr_issue "issue-000$i" - - ''; mv "$fb/$fb_z/issue-000$i" "$fb/$fb_a/"; done
  fb_commit impl && fr_s=$(fb_git rev-parse --short HEAD) && fr_l=$(fb_git rev-parse HEAD) && rm -r "$fb/$fb_a"
  fr_issue issue-0001 '해당 없음' 생략 "위임 실행 $fr_s"
  fr_issue issue-0002 '해당 없음' 생략 "위임 실행 $fr_s" && fr_report issue-0002 "$fr_l (미커밋 포함: app.sh)" '충족(PASS)' '충족(PASS)'
  fr_issue issue-0003 '해당 없음' 생략 "위임 실행 $fr_s" && fr_report issue-0003 "$fr_l" '미충족(FAIL)' '미충족(FAIL)'
  fr_issue issue-0004 '해당 없음' 생략 "위임 실행 $fr_s" && fr_report issue-0004 "$fr_l" '충족(PASS)' '충족(PASS)'
  fr_issue issue-0005 '자동 호출' 'OpenAI, GPT-6 (gpt-6-astra)' '최종 1차' && fr_report issue-0005 "$fr_l" '충족(PASS)' '충족(PASS)'
  fb_commit finish
} > /dev/null 2>&1 || ng '검증 뒤 변경 제출: 감사 리포트가 있는 위임의 임시 저장소 준비 실패'

fr_is "$(fr_judge "$SKILL" HEAD issue-0001)" '충족 / 승인 없이 제출' '리포트가 없는 정상 위임은 지금처럼 승인 없이 제출한다'
fr_is "$(fr_judge "$SKILL" HEAD issue-0002)" '미검증 / 승인' '실제 SKILL.md 통과, 미커밋 산출물을 감사한 리포트가 있는 위임은 승인을 받는다'
fr_is "$(fr_judge "$SKILL" HEAD issue-0003)" '미충족 / 승인' '실제 SKILL.md 통과, 미충족 리포트가 있는 위임은 승인을 받는다'
fr_is "$(fr_judge "$SKILL" HEAD issue-0004)" '충족 / 승인' '실제 SKILL.md 통과, 충족 리포트가 있는 위임도 승인을 받는다'
fr_is "$(fr_judge "$SKILL" HEAD issue-0005)" '충족 / 승인 없이 제출' '정상 감사 위임은 지금처럼 승인 없이 제출한다'
drop_literal "$SKILL" "${VS_REPORT[0]}" > "$VC/r-drop.md"
fr_is "$(fr_judge "$VC/r-drop.md" HEAD issue-0002)" '미검증 / 승인 없이 제출' '리포트 조건을 지운 사본은 본문이 미검증인데 승인 없이 제출한다'

echo "-----"
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
