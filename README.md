# model-env-switch

A small shell utility for switching model-related environment variables per project. The configuration is a single JSON file; the command emits shell assignments or writes them to a project-local file.

## Behavior

- `print` resolves the profile from the project directory, an explicit `--profile`, or the config default.
- Project entries may override individual managed variables.
- `write` produces a sourceable file and runs optional pre/post hooks.
- Managed variables are unset before selected values are exported.
- `check` validates the JSON structure before a switch.

## Usage

```sh
cp config/models.json ~/.config/model-env/models.json
eval "$(bin/model-env --project . print)"
bin/model-env --project . write
. ./.model-env
```

The generated file is intended for local shells. It contains no secrets and is safe to inspect.

## Hooks

Hooks live under `.model-env/hooks/`. The `pre-apply.sh` and `post-apply.sh` scripts run only when executable. See `docs/hooks.md` for the environment passed to each hook.

## Caveats

- `python3` is required for JSON parsing.
- Hooks are local code and run with the caller's permissions.
- The tool does not persist shell state across separate processes.

## Tests

```sh
tests/run.sh
```
