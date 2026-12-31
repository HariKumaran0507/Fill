# Annotations are readable without signing in; job logs are not.
# GitHub cuts an annotation at 4 KB and keeps 10 per step, so the names of failed tests go first, on their own.
[ -f ci.log ] || exit 0
publish() {
  local text=${2//'%'/'%25'}
  text=${text//$'\r'/}
  echo "::error title=$1::${text//$'\n'/'%0A'}"
}
failed=$(grep -E "^Test Case .* failed|✘ Test .* failed" ci.log | cut -c1-160 | sort -u | head -c 3500)
[ -z "$failed" ] || publish "Failed tests" "$failed"
errors=$(grep -E 'error:|✘' ci.log | grep -v 'Test Suite' | sed 's|/Users/runner/work/Fill/Fill/||g' | cut -c1-330 | sort -u)
[ -n "$errors" ] || errors=$(tail -40 ci.log | cut -c1-330)
chunk=""
count=0
while IFS= read -r line; do
  if [ $((${#chunk} + ${#line})) -gt 3000 ]; then
    publish "CI errors" "$chunk"
    chunk=""
    count=$((count + 1))
    [ "$count" -lt 8 ] || break
  fi
  chunk+="$line"$'\n'
done <<< "$errors"
[ -z "$chunk" ] || publish "CI errors" "$chunk"
