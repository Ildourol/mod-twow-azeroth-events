# Development status

| Source | Revision and evidence |
| --- | --- |
| Module `main` | Local repository with project changes still uncommitted. |
| Tortoise `1181dev` | `a4972d9a8e4e6a6233cf7292becb6997e3335aa5`. Source and stock catalogue audit. |
| Tortoise `origin/main` | `48cb227f2cb698920dc2f60eeadd6546243eb75e`. Relevant native API and SQL comparison. |
| TortoiseBots `main` | `d12b858ff53da1b70a39b487738b78227255d4a1`, read-only source scan. |

Prompt 1's command compilation failed on protected `ChatHandler::GetAccountId()`. The current source uses the public `WorldSession::GetAccountId()` in the audit path. Prompt 3 corrected initial config loading after module script registration and hardened the addon against stale reconnect state and mismatched operation results. See the [validation report](VALIDATION_REPORT.md) for precise evidence and blockers.

Six Python tests passed for stock SQL and catalogue evidence, policy and protocol bounds, and startup config ordering. The Lua 5.1 suite passed for the v2 protocol and mocked client interactions. The actual 1.18.1 client, fresh server install, native lifecycle, and security behavior require a disposable realm. Local source and addon archives were verified by extraction and SHA-256.

Both reference Git working directories were clean at verification. No realm configuration, production DB, client installation, or event content was modified.
