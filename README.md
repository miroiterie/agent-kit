# agent-kit

Encrypted entries only. `vault/*.age` can be opened with the matching private key.

- `sync.sh [commitSha]` : checkout, decrypt, validate, publish to internal mirror
  - optional `folder` field places an entry at `plain/<folder>/<name or id>.md`; INDEX `path` column gives the location
- `update.sh comsol|tcad|all` : pull internal mirror, fetch the internal site repo (path in `~/.agent-kit/siteDir`), install mirror skills and merged `site-*` skills
- `seal.sh <publicKey> <entry.md>` : encrypt one entry into `vault/`
