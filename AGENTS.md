# Azeroth Events project instructions

Implement a native management layer for existing Tortoise world events and a Turtle WoW 1.18.1 addon. Keep changes in this module. Treat the sibling `tortoise-wow` and `TortoiseBots` directories, realm configuration, production databases, and client installation as read-only. Work from [requirements](docs/REQUIREMENTS.md) and [the handoff](docs/IMPLEMENTATION_HANDOFF.md).

- Confirm the actual core source and branch SHA. Use `git show`, `git grep`, or a read-only diff for alternate revisions. Cite concrete source paths and symbols when relying on APIs, schema, transport, or event IDs.
- Preserve native event scripts, content, scheduler, and progression. Block manual operations on hardcoded, protected, disabled, dependent, and unverified events. Never promote an event based on active state or its name alone.
- Keep authorization, parsing, and lifecycle policy server-side. Reuse the world-thread command path. Keep Lua compatible with the supported Vanilla interface and globals. Addons are installed manually by the user.
- Follow the host's static module build convention. Preserve the workspace's delegated compilation and build-error approval policy. Use a disposable build snapshot and separate output path. Test live behavior on a disposable realm only.
- Use one lead and assign disjoint ownership to the necessary specialists. The [role profiles](.agents/roles.md) are project-local instructions. The reusable skills under [.agents/skills](.agents/skills/) document specialist workflows. Use the host's actual delegation tool for runnable agents.
- Keep source and configuration files UTF-8 without BOM. Prefer small source changes, explicit ownership, and source-backed defaults. Update the requirements, audit, and handoff when behavior or evidence changes.
- A change is done when normal command/addon entry points and error cases are checked, build or runtime limits are disclosed, source boundaries are verified, and fresh installation instructions match the implementation.

## VMaNGOS Compatibility

- `GameEventData` has no `requiredPhase` in VMaNGOS; `sGameEventMgr.EnableEvent(id, bool)` takes two arguments; `ChatCommand` uses the 6-argument constructor with `cmd.ModuleHandler`.
