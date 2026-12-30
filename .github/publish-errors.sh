# Annotations are readable without signing in; job logs are not.
[ -f ci.log ] || exit 0
errors=$(grep -E 'error:|✘|failed|Failing tests' ci.log | sort -u | head -60 | cut -c1-400)
[ -n "$errors" ] || errors=$(tail -40 ci.log | cut -c1-400)
errors=${errors//'%'/'%25'}
errors=${errors//$'\r'/}
echo "::error title=CI errors::${errors//$'\n'/'%0A'}"
