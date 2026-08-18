#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
config="$root/config/models.json"
bin="$root/bin/model-env"
fail=0

check_contains() {
  local haystack=$1 needle=$2 label=$3
  if [[ "$haystack" != *"$needle"* ]]; then
    printf 'FAIL %s\n' "$label" >&2
    fail=1
  else
    printf 'ok %s\n' "$label"
  fi
}

out=$("$bin" --config "$config" --project "$tmp" print)
check_contains "$out" "unset MODEL_PROVIDER" "managed variables are cleared"
check_contains "$out" "export MODEL_PROVIDER=ollama" "default profile exports provider"

project="$tmp/research-app"
mkdir -p "$project"
out=$("$bin" --config "$config" --project "$project" print)
check_contains "$out" "export MODEL_NAME=research-large" "project override applies"
check_contains "$out" "export MODEL_TEMPERATURE=0.7" "project profile applies"

out=$("$bin" --config "$config" --project "$project" --profile ci print)
check_contains "$out" "export MODEL_PROVIDER=mock" "explicit profile wins"

write_project="$tmp/write-project"
mkdir -p "$write_project"
"$bin" --config "$config" --project "$write_project" write >/dev/null
first=$(sha256sum "$write_project/.model-env" | cut -d' ' -f1)
"$bin" --config "$config" --project "$write_project" write >/dev/null
second=$(sha256sum "$write_project/.model-env" | cut -d' ' -f1)
if [[ "$first" == "$second" ]]; then
  printf 'ok write is idempotent\n'
else
  printf 'FAIL write is idempotent\n' >&2
  fail=1
fi

hook_project="$tmp/hook-project"
mkdir -p "$hook_project/.model-env/hooks"
cat > "$hook_project/.model-env/hooks/post-apply.sh" <<'HOOK'
#!/usr/bin/env bash
printf '%s\n' "$MODEL_ENV_HOOK" > "$MODEL_ENV_PROJECT/hook.log"
HOOK
chmod +x "$hook_project/.model-env/hooks/post-apply.sh"
"$bin" --config "$config" --project "$hook_project" write >/dev/null
hook_value=$(cat "$hook_project/hook.log")
check_contains "$hook_value" "post-apply" "post hook runs"

if "$bin" --config "$config" --project "$tmp" --profile missing print >/dev/null 2>&1; then
  printf 'FAIL unknown profile exits nonzero\n' >&2
  fail=1
else
  printf 'ok unknown profile exits nonzero\n'
fi

"$bin" --config "$config" check >/dev/null
printf 'ok config validates\n'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi
printf 'all tests passed\n'
