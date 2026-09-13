# ssh-config-build

Compose an ssh config from ordered host fragments kept in one YAML file. The
builder sorts fragments by their `order` field, renders `Host` blocks, and
writes the result wherever you point it.

    bin/ssh-config-build --config config/hosts.yml --output ~/.ssh/config.d/generated

Flags: `--check` validates the fragment file, `--dry-run` prints the rendered
config, `--output` writes it to disk, and `--config` points at another file.

Run `tests/run.sh` to execute the shell test suite. Requires bash and coreutils;
no network access and no package installs.
