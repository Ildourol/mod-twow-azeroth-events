---
name: native-event-lifecycle
description: Determine whether an existing Tortoise event can be started, stopped, or restarted safely.
---

# Determine whether an existing Tortoise event can be started, stopped, or restarted safely

Follow the module's [project restrictions](../../../AGENTS.md). Use the [lifecycle contract](../../../docs/EVENT_LIFECYCLE.md), [stock matrix](../../../docs/EVENT_SAFETY_MATRIX.md), native source, and available realm overrides.

Trace active/disabled/phase state, dependencies, saved variables, announcements, mail, and negative associations. Verify `overwrite`, `resume`, and cleanup semantics. Join associated spawns to their templates before approving restart, because repeated stop and start can reintroduce loot even when event mail tables are empty. Test reviewed candidates on a disposable realm and observe scheduler and restart behavior.
