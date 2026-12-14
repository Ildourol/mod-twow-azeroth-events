---
name: vanilla-lua-addon
description: Develop or verify the AzerothEvents interface on the Turtle WoW Vanilla client.
---

# Develop or verify the AzerothEvents interface on the Turtle WoW Vanilla client

Follow the module's [project restrictions](../../../AGENTS.md). Start with [addon design](../../../docs/ADDON_DESIGN.md) and its local working addon examples. Validate the target's TOC and legacy globals.

Use the proven Lua 5.0 language subset and `this`, `event`, `arg1` where required. Bound rendered rows, persist preferences and correlation only, and use server-confirmed active state. Run mocked tests and a client smoke test before release.
