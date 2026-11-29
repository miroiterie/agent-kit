# agent-kit

Encrypted entries only. `vault/*.age` can be opened with the matching private key.

- `sync.sh [commitSha]` : checkout, decrypt, validate, publish to internal mirror
- `update.sh` : pull internal mirror, install skills
- `seal.sh <publicKey> <entry.md>` : encrypt one entry into `vault/`
