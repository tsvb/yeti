#!/bin/bash
# Fails if the product mentions the service or the brand it must stay clear of. Docs, this script and LICENSE may.
cd "$(dirname "$0")/.." || exit 1
if grep -rniE 'nugs|yeti|elgoose|setlist\.fm|phish\.(net|in)\b|archive\.org' Sources App Tests web --include='*' --exclude-dir='*.xcodeproj' --exclude-dir=.build -I; then
  echo "::error::Forbidden name found above."; exit 1
fi
echo "Clean."
