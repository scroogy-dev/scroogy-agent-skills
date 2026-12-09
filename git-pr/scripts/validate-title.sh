#!/usr/bin/env bash
#
# validate-title.sh — PR 제목이 "PR 제목" 규격을 지키는지 결정적으로 판정한다.
#
# SKILL.md 의 "PR 제목" 섹션이 규격의 SSoT 이며 이 스크립트는 그것을 옮긴 사본이다.
# 타입 목록이나 이슈 번호 표기가 바뀌면 이 스크립트와 tests/ 의 기대값을 함께 갱신한다.
#
# git-commit 의 validate-message.sh 와 규격이 겹치나 두 지점이 다르다.
#   - PR 제목은 이슈 번호 나열이 필수이고 통합 배포에서 여러 개를 쉼표로 잇는다.
#   - 스킬 독립성 원칙(단독 실행·단독 설치)상 헬퍼를 공유하지 않으므로 각 스킬이 따로 갖는다.
#
# 사용법:
#   validate-title.sh --title '<제목>'
#   validate-title.sh <제목 파일>
#
# 판정 항목:
#   - 제목이 한 줄인가 (말미 개행 1개만 허용, 제목 안의 LF·CR 은 거부)
#   - `<타입>[(적용 범위)][!]: <제목> (<이슈>[, <이슈>]…)` 형식인가
#     <이슈>는 같은 저장소 `#<번호>` 또는 다른 저장소 `<소유자>/<저장소>#<번호>`다.
#     소유자는 영문자·숫자·`-`·`_`, 저장소는 영문자·숫자·`.`·`_`·`-`이며, 호스트·URL·저장소 없는 `<소유자>#<번호>`는 거부한다.
#   - 타입이 허용 8종 중 하나인가
#   - 이슈 번호 나열이 말미에 있고 쉼표+공백으로 이어지는가
#
# 종료 코드: 0 통과(무출력) / 1 규격 위반(사유를 표준 출력에 1행씩) / 2 사용오류

set -o pipefail

# 머리 주석(3행부터 첫 비주석 행 앞까지)을 그대로 낸다. 줄 번호를 고정하면 주석이 늘 때 뒷부분이 잘린다.
usage() { awk 'NR >= 3 && !/^#/ { exit } NR >= 3' "$0" | sed 's/^# \{0,1\}//'; }

# git-commit SKILL.md "타입" 표의 8종. PR 제목도 같은 Conventional Commits 규격을 쓴다.
TYPES='feat|fix|docs|style|refactor|test|chore|ci'

# 이슈 번호 나열 — 단일 `(#123)`, 통합 `(#123, #124)`, 다른 저장소 `(acme/orders#42)`·`(#123, acme/orders#42)`.
ISSUE='([A-Za-z0-9_-]+/[A-Za-z0-9._-]+)?#[0-9]+'
ISSUES=" \\(${ISSUE}(, ${ISSUE})*\\)\$"

file=''
title_arg=''
have_title=false

while [ $# -gt 0 ]; do
  case "$1" in
    --title)
      [ $# -ge 2 ] || { echo "error: --title 에 값이 필요합니다" >&2; exit 2; }
      title_arg="$2"; have_title=true; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "error: 알 수 없는 옵션 — $1" >&2; exit 2 ;;
    *)
      [ -z "$file" ] || { echo "error: 제목 파일은 하나만 지정합니다" >&2; exit 2; }
      file="$1"; shift ;;
  esac
done

if [ "$have_title" = true ] && [ -n "$file" ]; then
  echo "error: --title 과 제목 파일은 함께 쓸 수 없습니다" >&2; exit 2
fi
if [ "$have_title" = false ] && [ -z "$file" ]; then
  echo "error: 제목 파일 또는 --title 이 필요합니다" >&2
  usage >&2
  exit 2
fi

if [ -n "$file" ]; then
  # 존재하지 않는 경로를 빈 제목으로 흘리지 않는다 — 제출 직전 파일 경로 오타가 "제목 없음" 위반으로 둔갑한다.
  [ -r "$file" ] || { echo "error: 읽을 수 없는 파일 — $file" >&2; exit 2; }
  # 제출은 `--title "$(cat <제목 파일>)"` 로 파일 전체를 넘긴다. 첫 줄만 읽으면 검증 대상과
  # 제출 대상의 범위가 달라져, 둘째 줄부터의 내용이 검증 없이 그대로 게시된다.
  # 명령 치환은 말미 개행을 지우므로 `printf x` 로 원문 끝을 보존해 읽는다.
  raw="$(cat "$file"; printf 'x')"
  raw="${raw%x}"
else
  raw="$title_arg"
fi

violations=0
ng() { echo "위반: $1"; violations=$((violations + 1)); }

# 말미 개행 1개는 텍스트 파일 관례라 허용하고, 그 밖의 줄바꿈은 거부한다.
# 이후 형식 검사는 첫 줄로 이어 가며 사유를 한 번에 보고한다.
title="${raw%$'\n'}"
if [ "$title" != "${title%%$'\n'*}" ]; then
  ng "제목이 여러 줄입니다 — PR 제목은 한 줄이어야 합니다: ${title%%$'\n'*} …"
  title="${title%%$'\n'*}"
fi
case "$title" in
  *$'\r'*)
    ng "제목에 CR 문자가 있습니다 — 줄바꿈 없는 한 줄로 적습니다: $title"
    title="${title//$'\r'/}" ;;
esac

if [ -z "$title" ]; then
  ng "제목이 비어 있습니다"
else
  # 형식 검사는 이슈 나열을 떼어낸 나머지로 한다. 붙인 채로 보면 `feat: (#123)` 처럼
  # 설명 자리에 이슈 번호만 있는 제목이 "설명 있음"으로 통과한다.
  # 구분자는 `$ISSUES` 안의 `/`·`|`와 겹치지 않는 `~`를 쓴다.
  core="$(printf '%s\n' "$title" | sed -E "s~$ISSUES~~")"

  if ! printf '%s\n' "$core" | grep -qE "^($TYPES)(\([^()]+\))?!?: .+$"; then
    if printf '%s\n' "$core" | grep -qE "^($TYPES)(\([^()]+\))?!?: *$"; then
      ng "제목 설명이 비어 있습니다: $title"
    elif printf '%s\n' "$core" | grep -qE '^[A-Za-z]+(\([^()]+\))?!?: '; then
      ng "허용되지 않은 타입 — $(printf '%s\n' "$core" | sed -E 's/^([A-Za-z]+).*/\1/') (허용: ${TYPES//|/, })"
    else
      ng "제목 형식 위반 — '<타입>[(적용 범위)][!]: <제목> (#<번호>)' 형식이어야 합니다(다른 저장소 이슈는 '<소유자>/<저장소>#<번호>'): $title"
    fi
  fi

  # 이슈 번호는 Squash Merge 후 커밋 이력에서 PR 을 되짚는 유일한 단서라 나열을 필수로 둔다.
  if ! printf '%s\n' "$title" | grep -qE "$ISSUES"; then
    if printf '%s\n' "$title" | grep -qE '#[0-9]+'; then
      ng "이슈 번호 나열 형식 위반 — 말미에 ' (#<번호>)' 또는 ' (#<번호>, <소유자>/<저장소>#<번호>)' 로 적습니다: $title"
    else
      ng "이슈 번호가 없습니다 — 말미에 ' (#<번호>)' 를 적습니다: $title"
    fi
  fi
fi

[ "$violations" -eq 0 ]
