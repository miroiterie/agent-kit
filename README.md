# agent-kit

Encrypted entries only. `vault/*.age` can be opened with the matching private key.

- `sync.sh [commitSha]` : checkout, decrypt, validate, publish to internal mirror
  - optional `folder` field places an entry at `plain/<folder>/<name or id>.md`; INDEX `path` column gives the location
- `update.sh` : pull internal mirror, install skills
- `seal.sh <publicKey> <entry.md>` : encrypt one entry into `vault/`
