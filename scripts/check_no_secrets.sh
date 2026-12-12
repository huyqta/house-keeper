#!/usr/bin/env bash
# AI_GUIDE rule 1: the mobile app must not contain server secrets.
# Fails if app sources/config contain anything that looks like a secret key.
set -euo pipefail
cd "$(dirname "$0")/.."

targets=(apps/mobile/lib apps/mobile/env apps/mobile/android/app/src apps/mobile/ios/Runner)
patterns=(
  'AIza[0-9A-Za-z_-]{35}'          # Google API key (Gemini)
  'sb_secret_[0-9A-Za-z_-]+'       # Supabase secret key
  'service_role'                   # Supabase service role
  'GEMINI_API_KEY'
  'R2_SECRET_ACCESS_KEY'
  'AKIA[0-9A-Z]{16}'               # S3-style access key id
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'
  '1//[0-9A-Za-z_-]{20,}'          # Google OAuth refresh token
)

status=0
for p in "${patterns[@]}"; do
  if grep -RInE --exclude-dir=build -- "$p" "${targets[@]}" 2>/dev/null; then
    echo "::error::Possible secret matching '$p' found in app sources" >&2
    status=1
  fi
done
[ "$status" -eq 0 ] && echo "No secrets found in app sources."
exit "$status"
