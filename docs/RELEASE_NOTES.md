# Azeroth Events 0.2.0-rc.1

Local release candidate for the original Tortoise world events and Turtle WoW 1.18.1. The source archive uses native module discovery and includes the command handler, default configuration, addon source, and documentation. The addon archive contains the `AzerothEvents/` install folder. Both contain source only.

- Discover and inspect original events, browse active events, and view recent module attempts. Search, filters, favorites and settings remain addon-local.
- Four reviewed stock events can support opted-in native start and stop. Children's Week is the sole restart candidate. The original calendar can supersede an immediate operation. Protected progression and hardcoded lifecycle operations remain inspect-only.
- Protocol v2 adds a compatibility handshake and confirmed outcomes while preserving v1 server requests. The v2 addon gates controls during reconnect and checks that success identifies the requested operation.
- The module reads settings at startup after script registration, so a first installation does not require an extra config reload.
- Default settings disable discovery and manual operations. There are no module-owned database tables, migrations, client patches, or TortoiseBots dependencies.

See [installation and rollback](INSTALLATION.md), [known limitations](KNOWN_LIMITATIONS.md), and the [validation report](VALIDATION_REPORT.md) before deploying. Release material is staged locally. The module and addon retain the project's [GNU AGPL v3](../LICENSE). The client references built-in UI assets at runtime. The archives contain no game assets or copied reference addon source.
