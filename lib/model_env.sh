# shellcheck shell=bash
# Shared helpers for model-env.

model_env_require_python() {
  if ! command -v python3 >/dev/null 2>&1; then
    printf 'model-env: python3 is required for JSON parsing\n' >&2
    return 1
  fi
}

model_env_default_config() {
  local project=$1
  if [[ -f "$project/.model-env.json" ]]; then
    printf '%s\n' "$project/.model-env.json"
    return 0
  fi
  printf '%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}/model-env/models.json"
}

model_env_check() {
  local config=$1
  model_env_require_python || return 1
  python3 - "$config" <<'PY'
import json
import sys

path = sys.argv[1]
try:
    with open(path, "r", encoding="utf-8") as handle:
        data = json.load(handle)
except OSError as exc:
    sys.exit("model-env: cannot read config: %s" % exc)
except json.JSONDecodeError as exc:
    sys.exit("model-env: invalid JSON: %s" % exc)

if not isinstance(data, dict):
    sys.exit("model-env: config root must be an object")
managed = data.get("managed")
if not isinstance(managed, list) or not managed:
    sys.exit("model-env: managed must be a non-empty list")
if not all(isinstance(key, str) and key for key in managed):
    sys.exit("model-env: managed entries must be names")
profiles = data.get("profiles")
if not isinstance(profiles, dict) or not profiles:
    sys.exit("model-env: profiles must be a non-empty object")
for name, values in profiles.items():
    if not isinstance(name, str) or not isinstance(values, dict):
        sys.exit("model-env: each profile must be an object")
    for key, value in values.items():
        if not isinstance(key, str) or not isinstance(value, (str, int, float, bool)):
            sys.exit("model-env: profile values must be scalars")
default = data.get("default_profile")
if not isinstance(default, str) or default not in profiles:
    sys.exit("model-env: default_profile must name a profile")
projects = data.get("projects", {})
if not isinstance(projects, dict):
    sys.exit("model-env: projects must be an object")
for name, entry in projects.items():
    if not isinstance(name, str) or not isinstance(entry, dict):
        sys.exit("model-env: each project must be an object")
    chosen = entry.get("profile")
    if chosen is not None and (not isinstance(chosen, str) or chosen not in profiles):
        sys.exit("model-env: project profile must name a profile")
    overrides = entry.get("overrides", {})
    if not isinstance(overrides, dict):
        sys.exit("model-env: project overrides must be an object")
print("model-env: config ok")
PY
}

model_env_print() {
  local config=$1 project=$2 profile=$3
  model_env_require_python || return 1
  python3 - "$config" "$project" "$profile" <<'PY'
import json
import os
import shlex
import sys

config_path, project_path, profile_arg = sys.argv[1:4]
try:
    with open(config_path, "r", encoding="utf-8") as handle:
        data = json.load(handle)
except (OSError, json.JSONDecodeError) as exc:
    sys.exit("model-env: cannot load config: %s" % exc)

managed = data.get("managed", [])
profiles = data.get("profiles", {})
projects = data.get("projects", {})
if not isinstance(managed, list) or not managed:
    sys.exit("model-env: managed must be a non-empty list")
project_name = os.path.basename(os.path.abspath(project_path))
entry = projects.get(project_name, {})
chosen = profile_arg or entry.get("profile") or data.get("default_profile")
if chosen not in profiles:
    sys.exit("model-env: unknown profile: %s" % chosen)
values = dict(profiles[chosen])
values.update(entry.get("overrides", {}))
print("# model-env profile=%s project=%s" % (chosen, project_name))
print("unset " + " ".join(managed))
for key in managed:
    if key in values:
        print("export %s=%s" % (key, shlex.quote(str(values[key]))))
PY
}

model_env_run_hook() {
  local project=$1 name=$2 profile=$3
  local hook="$project/.model-env/hooks/$name.sh"
  if [[ ! -f "$hook" ]]; then
    return 0
  fi
  if [[ ! -x "$hook" ]]; then
    printf 'model-env: hook not executable: %s\n' "$hook" >&2
    return 0
  fi
  MODEL_ENV_PROJECT="$project" MODEL_ENV_HOOK="$name" MODEL_ENV_PROFILE="$profile" "$hook"
}

model_env_write() {
  local config=$1 project=$2 profile=$3 out=$4 hooks=$5
  local tmp="$out.tmp.$$"
  mkdir -p "$(dirname "$out")"
  if [[ "$hooks" == "1" ]]; then
    model_env_run_hook "$project" pre-apply "$profile" || return 1
  fi
  if ! model_env_print "$config" "$project" "$profile" > "$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  if [[ -f "$out" ]] && cmp -s "$tmp" "$out"; then
    rm -f "$tmp"
  else
    mv "$tmp" "$out"
  fi
  if [[ "$hooks" == "1" ]]; then
    model_env_run_hook "$project" post-apply "$profile" || return 1
  fi
  printf 'model-env: wrote %s\n' "$out"
}

model_env_list() {
  local config=$1
  model_env_require_python || return 1
  python3 - "$config" <<'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as handle:
    data = json.load(handle)
print("profiles:")
for name in sorted(data.get("profiles", {})):
    print("  %s" % name)
print("projects:")
for name in sorted(data.get("projects", {})):
    print("  %s" % name)
PY
}
