# agent-kit

Encrypted entries only. `vault/*.age` can be opened with the matching private key.

- `sync.sh [commitSha]` : checkout, decrypt, index, install
- `seal.sh <publicKey> <entry.md>` : encrypt one entry into `vault/`
