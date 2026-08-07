# ssh-config-build

Compose an ssh config from ordered host fragments kept in one YAML file. The
builder sorts fragments by their `order` field and renders `Host` blocks.

    bin/ssh-config-build --config config/hosts.yml --output ~/.ssh/config.d/generated

Requires bash and coreutils; no network access and no package installs.
