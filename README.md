# Azeroth Events

In-game world event manager for Tortoise WoW and the Turtle WoW 1.18.1 client.

Azeroth Events provides game masters and administrators (`SEC_GAMEMASTER`, level `3`+ on VMaNGOS where `SEC_DEVELOPER` is `5` and `SEC_ADMINISTRATOR` is `6`) with a searchable event catalogue, active/favorites/history views, schedule details, manual **Start / Stop / Restart** controls for all non-hardcoded events, and quick **Teleport** to verified event locations. Hardcoded C++ world events remain inspect-only.

## Features

- **Server module (`src/`):** Exposes `.azerothevents` commands on the world thread, reads the native `game_event` catalogue, and performs in-memory start/stop/restart without modifying database tables.
- **Vanilla addon (`addon/AzerothEvents/`):** Minimap button and `/azerothevents` UI with search, category/state filters, sorting, scrollbar, favorites, action history, teleport confirmation, and automatic suppression of `AZEROTHEVENTS|` protocol messages from chat frames.
- **Configuration (`conf/mod-twow-azeroth-events.conf.dist`):** Enabled by default (`Enable = 1`, `AllowManualLifecycle = 1`, `AllowRestart = 1`, `ManualEventIds = ""` for all non-hardcoded events).

## Installation

1. **Server:** Place this folder in `tortoise-wow/modules/mod-twow-azeroth-events/`, configure CMake with `-DMODULES=static` (or `-DMODULE_MOD_TWOW_AZEROTH_EVENTS=static`), and build `mangosd`.
2. **Config:** Copy `conf/mod-twow-azeroth-events.conf.dist` to `etc/modules/mod-twow-azeroth-events.conf` beside `mangosd.conf`.
3. **Addon:** Copy `addon/AzerothEvents/` into your client's `Interface/AddOns/` folder.
4. **In-game:** Log in on a GM/administrator account (`gmlevel >= 3` on VMaNGOS) and type `/azerothevents` or click the minimap button.

## License

Licensed under [GNU AGPL v3](LICENSE).
