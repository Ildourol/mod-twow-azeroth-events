---
name: tortoise-event-api
description: Audit the Tortoise native event APIs, scheduling, and public data access before coding.
---

# Audit the Tortoise native event APIs, scheduling, and public data access before coding

Follow the module's [project restrictions](../../../AGENTS.md). Read `src/game/GameEventMgr.{h,cpp}`, `World.cpp`, `HardcodedEvents.cpp`, and `Commands/Commands.cpp` on the target SHA.

Record actual signatures, validity rules, access levels, flags, and side effects. Trace world and map dispatch before reading or mutating state. Cite one source location for each API and identify where the native scheduler, not row metadata, supplies the behavior.
