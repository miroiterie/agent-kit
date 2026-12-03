# agent-kit

Encrypted entries only. `vault/*.age` can be opened with a matching private key.

- `sync.sh [commitSha]` : checkout, decrypt, validate, publish to internal mirror
  - optional `folder` field places an entry at `plain/<folder>/<name or id>.md`; INDEX `path` column gives the location
- `update.sh comsol|tcad|all` : pull internal mirror, fetch the internal site repo (path in `~/.agent-kit/siteDir`), install mirror skills and merged `site-*` skills
- `seal.sh <entry.md> [...]` : encrypt entries into `vault/` for every key in `recipients`
- `seal.sh --proposal <file.md> [...]` : encrypt a Codex proposal into `proposals/` (not read by sync)
- `open.sh <keyFile> <outDir>` : decrypt entries and proposals outside the repo (outside writers only)
- `codex-setup.sh` : Codex environment setup (uses secret `AGENT_KIT_EXT_KEY`); Codex rules are in `AGENTS.md`
