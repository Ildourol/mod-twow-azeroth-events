---
name: addon-server-transport
description: Change or debug the private AzerothEvents addon command protocol.
---

# Change or debug the private AzerothEvents addon command protocol

Follow the module's [project restrictions](../../../AGENTS.md). Read the [v2 and legacy wire contracts](../../../docs/ADDON_PROTOCOL.md), core chat checking and packet routing, and the counterpart Lua/C++ code.

Verify permissions, session-local delivery, response bounds, IDs, pagination ordering/count, and complete request framing. Cover malformed, duplicate, stale and incomplete records. Route with private self-whisper and keep unsupported cases read-only or timed out.
