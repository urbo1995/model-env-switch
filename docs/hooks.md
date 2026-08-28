# Hook scripts

`model-env write` supports two optional hooks. They are ordinary executable files under the project directory.

## Locations

- `.model-env/hooks/pre-apply.sh` runs before the output file is replaced.
- `.model-env/hooks/post-apply.sh` runs after the output file is replaced.

Hooks are skipped when `--no-hooks` is passed or when a file is absent. A present but non-executable hook is ignored with a warning.

## Environment

Each hook receives:

- `MODEL_ENV_PROJECT`: absolute or caller-supplied project directory.
- `MODEL_ENV_HOOK`: `pre-apply` or `post-apply`.
- `MODEL_ENV_PROFILE`: the explicit `--profile` value, empty when the project default is used.

The hook runs with the caller's permissions and working directory. It should be idempotent because `write` may run repeatedly.

## Failure handling

- A non-zero exit from `pre-apply.sh` aborts the write.
- A non-zero exit from `post-apply.sh` reports failure after the file is written.
- Missing hooks are not an error.

## Example

```sh
mkdir -p .model-env/hooks
cat > .model-env/hooks/post-apply.sh <<'SH'
#!/usr/bin/env bash
printf 'active profile: %s\n' "${MODEL_ENV_PROFILE:-default}"
SH
chmod +x .model-env/hooks/post-apply.sh
```

This example only reports state. It does not edit the generated file.
