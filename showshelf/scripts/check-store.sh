#!/bin/bash
# Fails if a field in store/listing.md or the review notes is missing or over Apple's limit, or if anything in store/
# uses a name banned by check-clean.sh. An app name still to be chosen counts as the longest allowed.
cd "$(dirname "$0")/.." || exit 1
bad=0
fail() { echo "::error::$1"; bad=1; }

# The first ```text block under "## <heading>".
field() {
  awk -v want="## $2" '
    /^## / && !inside { found = ($0 == want) }
    found && /^```/ { if (inside) exit; inside = 1; next }
    inside { print }' "store/$1"
}

# check <file> <heading> <limit> <characters|bytes>
check() {
  local text size
  text=$(field "$1" "$2")
  [ -n "$text" ] || { fail "$1: \"$2\" is missing or empty."; return; }
  text=${text//'{{APP_NAME}}'/$(printf 'N%.0s' {1..30})}
  # Counting UTF-8 lead bytes gives characters whatever the machine's language settings.
  if [ "$4" = bytes ]; then size=$(printf %s "$text" | wc -c)
  else size=$(printf %s "$text" | LC_ALL=C tr -d '\200-\277' | wc -c); fi
  size=$((size))
  if [ "$size" -gt "$3" ]; then fail "$1: \"$2\" has $size $4; the limit is $3."; else echo "$2: $size of $3 $4"; fi
}

check listing.md "Name" 30 characters
check listing.md "Subtitle" 30 characters
check listing.md "Promotional Text" 170 characters
check listing.md "Description" 4000 characters
check listing.md "Keywords" 100 bytes
check listing.md "What's New" 4000 characters
check listing.md "Purchase Name" 30 characters
check listing.md "Purchase Description" 45 characters
check review-notes.md "Review Notes" 4000 bytes

# With the online lookup switched on, the app collects data and its privacy manifest has to say so.
address=$(sed -n 's/^ *LOOKUP_URL: *//p' App/project.yml | tr -d "\"'")
if [ -n "$address" ] && ! grep -q NSPrivacyCollectedDataTypeOtherUserContent App/Shared/PrivacyInfo.xcprivacy; then
  fail "LOOKUP_URL is set, but PrivacyInfo.xcprivacy declares no collected data. See store/privacy-answers.md."
fi

# One list of banned names, kept in check-clean.sh.
banned=$(sed -n "s/^if grep -rniE '\([^']*\)'.*/\1/p" scripts/check-clean.sh)
if [ -z "$banned" ]; then
  fail "Could not read the banned names from check-clean.sh."
elif grep -rniE "$banned" store -I; then
  fail "Forbidden name found above."
fi

[ $bad = 0 ] && echo "Store text fits."
exit $bad
