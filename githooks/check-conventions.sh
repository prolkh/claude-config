#!/bin/bash
# 커밋에 들어갈 변경에서 CLAUDE.md 규칙 위반으로 보이는 곳을 경고한다. 커밋은 막지 않고 항상 0 으로 끝난다.
#   - 티켓 번호·해소 조건이 없는 TODO 주석  # convention-check: allow
#   - 변경 경위를 설명하는 주석 ("기존 로직 대신", "요청에 따라 수정" 등)  # convention-check: allow
#   - 작업 문서(plan.md·research.md·docs/research 등) 커밋
# 규칙 문구를 일부러 적은 줄은 줄 끝에 "convention-check: allow" 를 붙인다.
# [WHY] 규칙을 처음 검사로 옮기는 단계라 오탐 여부를 보기 전까지 차단하지 않음
set -uo pipefail

CODE_EXT='\.(java|kt|groovy|js|jsx|ts|tsx|mjs|cjs|vue|jsp|jspf|html|xml|sql|py|sh|go|rb|cs|css|scss)$'
COMMENT='(//|/\*|^[[:space:]]*\*|#|<!--|--)'
TICKET='[A-Z][A-Z0-9]+-[0-9]+'
CONDITION='(후([[:space:]]|$)|되면|이후|까지)'
NARRATION='(기존.{0,20}대신|요청(에|으로)[[:space:]]*따라|(으로|로)[[:space:]]*(변경|수정)(함|했|하였))'
WORK_DOCS='(^|/)(plan|research)\.md$|(^|/)docs/(research|exec-plan|plan-hold)/'

TAB=$'\t'
warned=0
warn() {
  ((warned)) || echo "규칙 확인 필요 (경고만 — 이 항목들로 커밋을 막지는 않음):" >&2
  warned=1
  echo "  $1" >&2
}

# 추가된 줄만 "파일:줄<탭>내용" 으로 펼침 (check-secrets.sh 와 같은 방식)
added=$(git diff --cached -U0 --no-color --diff-filter=ACMR | awk '
  /^\+\+\+ / { f = substr($0, 5); sub(/^b\//, "", f); next }
  /^@@ /     { split($0, a, " "); n = a[3]; sub(/^\+/, "", n); split(n, b, ","); ln = b[1]; next }
  /^\+/      { if (f != "/dev/null") print f ":" ln "\t" substr($0, 2); ln++; next }
' | grep -v 'convention-check: allow')

while IFS="$TAB" read -r loc text; do
  [[ -n "$loc" ]] || continue
  file=${loc%:*}
  printf '%s\n' "$file" | grep -qE "$CODE_EXT" || continue
  printf '%s\n' "$text" | grep -qE "$COMMENT" || continue
  # [WHY] cut -c 는 바이트 단위라 한글이 깨짐 — 자르지 않고 앞 공백만 지움
  short=$(printf '%s' "$text" | sed 's/^[[:space:]]*//')
  if printf '%s\n' "$text" | grep -qE 'TODO' \
     && ! printf '%s\n' "$text" | grep -qE "$TICKET|$CONDITION"; then
    warn "$loc  [TODO 에 티켓·해소 조건 없음]  $short"
  fi
  if printf '%s\n' "$text" | grep -qE "$NARRATION"; then
    warn "$loc  [변경 경위 주석 — 커밋 메시지로]  $short"
  fi
done <<< "$added"

while read -r path; do
  [[ -n "$path" ]] || continue
  warn "$path  [작업 문서 — 보통 커밋하지 않음]"
done < <(git diff --cached --name-only --diff-filter=ACMR | grep -E "$WORK_DOCS" || true)

exit 0
