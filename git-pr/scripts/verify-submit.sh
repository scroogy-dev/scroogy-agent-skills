#!/usr/bin/env bash
#
# verify-submit.sh — PR 제출 직전 가드를 결정적으로 판정한다.
#
# SKILL.md "PR 제출" 1·4단계가 규격의 SSoT 다. 네 가지를 명령으로 옮긴다.
#   - 원격 URL 을 `호스트/소유자/저장소` 로 정규화 (승인한 대상 저장소와 대조하기 위함)
#   - push 전에 원격의 fetch URL 과 push URL 이 승인한 대상 저장소를 가리키는지, push URL 이 정확히 1개인지
#   - 로컬 브랜치 head 가 승인한 SHA 와 같은지
#   - 원격 브랜치 head 가 승인한 SHA 와 같은지, 그리고 `ls-remote` 출력이 정확히 1행인지
#
# `ls-remote` 의 ref 인자는 tail 패턴이라 짧은 `main` 은 `refs/heads/feature/main` 까지 함께 받는다.
# 그래서 조회를 완전한 `refs/heads/<브랜치>` 로 해 다중 매칭을 막고, 행 수 검사로 그래도 남는 경우를 걸러낸다.
#
# `remote.<이름>.pushurl` 은 fetch URL 과 다르게 복수로도 설정되고 `git push` 는 push URL 전부에 게시한다.
# fetch URL 만 보면 승인은 대상 저장소 기준으로 받고 실제 push 는 다른 저장소로도 나가므로 push URL 전부를 대조한다.
# git-pr-feedback 의 verify-push.sh 1·2번 검사와 같은 규칙이며, 스킬 독립성 원칙상 헬퍼를 공유하지 않는다.
#
# 정규화에 실패한 URL 과 알 수 없는 인자는 자격 증명이 들어 있을 수 있어 사유에 원문을 넣지 않는다.
# 어느 입력이 틀렸는지(종류·위치)와 기대 형식만 적고, 옵션 이름 형식(`--` 뒤 영소문자와 `-`)일 때만 그 이름을 적는다.
#
# 사용법:
#   verify-submit.sh --normalize <원격 URL>
#   verify-submit.sh --remote <원격> --repo <호스트/소유자/저장소>         # 원격 URL 대조 (push 전)
#   verify-submit.sh --branch <브랜치> --expect <SHA>                    # 로컬 head 대조
#   verify-submit.sh --remote <원격> --branch <브랜치> --expect <SHA>    # 원격 head 대조
#
# 옵션:
#   --normalize <URL>  URL 을 정규화해 표준 출력에 낸다 (다른 모드와 함께 쓸 수 없음).
#   --remote <이름>    원격 **이름**을 넘긴다. URL 을 직접 넘기면 remote-tracking ref 가 만들어지지 않아
#                      이후 `@{u}` 해석이 깨지므로, SKILL.md 와 같게 이름으로만 조회한다.
#   --repo <저장소>    승인한 대상 저장소의 정규화 값(`호스트/소유자/저장소`). 있으면 원격 URL 대조 모드이며
#                      --remote 가 필요하고 --branch·--expect·--normalize 와 함께 쓸 수 없다.
#   --branch <이름>    브랜치 이름. 조회는 항상 완전한 ref(`refs/heads/<이름>`)로 한다.
#   --expect <SHA>     승인받은 커밋 SHA. 축약형도 받되 짧은 쪽 길이만큼 앞에서 비교한다.
#
# 종료 코드: 0 통과(정규화는 값 출력, 대조는 무출력) / 1 불일치·다중 ref·원격 URL 위반(사유를 1행씩 출력) / 2 사용오류

set -o pipefail

# 문자열을 바이트로 견준다. bash 의 case 대괄호 범위 `[!0-9a-fA-F]` 는 en_US.UTF-8 에서 `é` 를 `a`~`f` 범위에 넣어, SHA 형식이 아닌 --expect 를 통과시킨다.
export LC_ALL=C

# 셋째 행부터 첫 비주석 행 직전까지가 사용법이다. 머리 주석이 늘어도 잘리지 않게 줄 번호를 고정하지 않는다.
usage() { awk 'NR > 2 { if (!/^#/) exit; sub(/^# ?/, ""); print }' "$0"; }

FMT='(기대 형식: https://호스트/소유자/저장소, ssh://…, git@호스트:소유자/저장소)'

# normalize <URL> — `호스트/소유자/저장소` 를 출력한다. 파싱 실패는 종료 코드 1.
normalize() {
  local url="$1" rest host path
  case "$url" in
    *://*)  rest="${url#*://}" ;;
    *:*/*)  rest="${url%%:*}/${url#*:}" ;;   # scp 문법 — git@host:owner/repo
    *)      return 1 ;;
  esac

  host="${rest%%/*}"
  path="${rest#*/}"
  [ "$host" != "$rest" ] || return 1         # `/` 가 없으면 경로가 없다

  host="${host#*@}"                          # user@ 제거
  host="${host%%:*}"                         # 포트 제거
  path="${path%/}"                           # 후행 슬래시
  path="${path%.git}"

  case "$host" in '' ) return 1 ;; esac
  case "$path" in */*) ;; *) return 1 ;; esac   # 최소 `소유자/저장소` 2단

  printf '%s/%s\n' "$host" "$path"
}

argc=$#
mode=''
url=''
remote=''
repo=''
branch=''
expect=''
has_repo=0
has_branch=0
has_expect=0

while [ $# -gt 0 ]; do
  case "$1" in
    --normalize)
      [ $# -ge 2 ] || { echo "error: --normalize 에 값이 필요합니다" >&2; exit 2; }
      mode='normalize'; url="$2"; shift 2 ;;
    --remote)
      [ $# -ge 2 ] || { echo "error: --remote 에 값이 필요합니다" >&2; exit 2; }
      remote="$2"; shift 2 ;;
    --repo)
      [ $# -ge 2 ] || { echo "error: --repo 에 값이 필요합니다" >&2; exit 2; }
      repo="$2"; has_repo=1; shift 2 ;;
    --branch)
      [ $# -ge 2 ] || { echo "error: --branch 에 값이 필요합니다" >&2; exit 2; }
      branch="$2"; has_branch=1; shift 2 ;;
    --expect)
      [ $# -ge 2 ] || { echo "error: --expect 에 값이 필요합니다" >&2; exit 2; }
      expect="$2"; has_expect=1; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *)
      if [[ $1 =~ ^--[a-z][a-z-]*$ ]]; then echo "error: 알 수 없는 옵션입니다 — $1" >&2; exit 2; fi
      echo "error: 알 수 없는 인자가 $((argc - $# + 1))번째에 있습니다 (값은 적지 않습니다)" >&2; exit 2 ;;
  esac
done

# 빈 값으로 준 옵션도 함께 쓴 것으로 본다. 값 유무로만 가르면 `--repo ''` 가 다른 모드로 흘러 통과할 수 있다.
if [ "$has_repo" = 1 ] && { [ "$mode" = 'normalize' ] || [ "$has_branch" = 1 ] || [ "$has_expect" = 1 ]; }; then
  echo "error: --repo 는 --branch·--expect·--normalize 와 함께 쓸 수 없습니다" >&2; exit 2
fi

if [ "$mode" = 'normalize' ]; then
  if [ -n "$remote" ] || [ -n "$branch" ] || [ -n "$expect" ]; then
    echo "error: --normalize 는 다른 옵션과 함께 쓸 수 없습니다" >&2; exit 2
  fi
  if ! normalize "$url"; then
    echo "위반: --normalize 입력을 정규화할 수 없습니다 $FMT"
    exit 1
  fi
  exit 0
fi

if [ "$has_repo" = 1 ]; then
  [ -n "$remote" ] || { echo "error: --repo 를 쓰면 --remote 가 필요합니다" >&2; usage >&2; exit 2; }
  [ -n "$repo" ] || { echo "error: --repo 에 빈 값을 줄 수 없습니다" >&2; exit 2; }
  command -v git >/dev/null 2>&1 || { echo "error: git 을 찾을 수 없습니다" >&2; exit 2; }

  violations=0
  ng() { echo "위반: $1"; violations=$((violations + 1)); }

  fetch_url="$(git remote get-url "$remote" 2>/dev/null)"
  if [ -z "$fetch_url" ]; then
    ng "원격을 찾을 수 없습니다 — $remote"
    exit 1
  fi
  got="$(normalize "$fetch_url")" || got=''
  if [ -z "$got" ]; then
    ng "fetch URL 을 정규화할 수 없습니다 $FMT"
  elif [ "$got" != "$repo" ]; then
    ng "fetch URL 이 승인한 대상 저장소와 다릅니다 — 승인 [$repo] 실제 [$got]"
  fi

  push_urls="$(git remote get-url --push --all "$remote" 2>/dev/null)"
  push_count="$(printf '%s' "$push_urls" | grep -c .)"
  if [ "$push_count" -ne 1 ]; then
    ng "push URL 이 ${push_count}개입니다 — 정확히 1개일 때만 진행합니다"
  fi
  while IFS= read -r u; do
    [ -n "$u" ] || continue
    got="$(normalize "$u")" || got=''
    if [ -z "$got" ]; then
      ng "push URL 을 정규화할 수 없습니다 $FMT"
    elif [ "$got" != "$repo" ]; then
      ng "push URL 이 승인한 대상 저장소와 다릅니다 — 승인 [$repo] 실제 [$got]"
    fi
  done <<EOF
$push_urls
EOF

  [ "$violations" -eq 0 ]
  exit
fi

if [ -z "$branch" ] || [ -z "$expect" ]; then
  echo "error: --branch 와 --expect 가 모두 필요합니다" >&2
  usage >&2
  exit 2
fi
command -v git >/dev/null 2>&1 || { echo "error: git 을 찾을 수 없습니다" >&2; exit 2; }

# 축약 SHA 를 승인값으로 받아도 대조가 성립하도록 짧은 쪽 길이로 자른다.
# 긴 쪽을 자르지 않고 문자열 동일성만 보면 승인 화면의 축약 표기가 매번 불일치로 떨어진다.
same_sha() {
  local a="$1" b="$2" n
  n=${#a}; [ ${#b} -lt "$n" ] && n=${#b}
  [ "$n" -ge 7 ] || return 2
  [ "${a:0:n}" = "${b:0:n}" ]
}

case "$expect" in
  *[!0-9a-fA-F]*|'') echo "error: --expect 가 SHA 형식이 아닙니다 — $expect" >&2; exit 2 ;;
esac
[ ${#expect} -ge 7 ] || { echo "error: --expect 가 너무 짧습니다(7자 이상) — $expect" >&2; exit 2; }

if [ -z "$remote" ]; then
  actual="$(git rev-parse "refs/heads/$branch" 2>/dev/null)" || {
    echo "위반: 로컬 브랜치를 찾을 수 없습니다 — refs/heads/$branch"
    exit 1
  }
  if same_sha "$actual" "$expect"; then exit 0; fi
  echo "위반: 로컬 head 가 승인한 SHA 와 다릅니다 — 승인 [$expect] 실제 [$actual]"
  exit 1
fi

out="$(git ls-remote --heads "$remote" "refs/heads/$branch" 2>/dev/null)" || {
  echo "위반: 원격을 조회할 수 없습니다 — $remote"
  exit 1
}

lines="$(printf '%s' "$out" | grep -c .)"
if [ "$lines" -eq 0 ]; then
  echo "위반: 원격에 브랜치가 없습니다 — $remote refs/heads/$branch"
  exit 1
fi
if [ "$lines" -ne 1 ]; then
  echo "위반: ls-remote 출력이 ${lines}행입니다 — ref 패턴이 여러 브랜치에 걸렸습니다"
  printf '%s\n' "$out"
  exit 1
fi

actual="$(printf '%s\n' "$out" | awk '{print $1}')"
if same_sha "$actual" "$expect"; then exit 0; fi
echo "위반: 원격 head 가 승인한 SHA 와 다릅니다 — 승인 [$expect] 실제 [$actual]"
exit 1
