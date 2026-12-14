---
name: protected-event-security
description: Review command access, malformed requests, and sensitive event lifecycle changes.
---

# Review command access, malformed requests, and sensitive event lifecycle changes

Follow the module's [project restrictions](../../../AGENTS.md). Read [requirements](../../../docs/REQUIREMENTS.md), the [core audit](../../../docs/CORE_API_AUDIT.md), and both sides of the addon protocol.

Require live session authorization after the mutable core command table. Validate ranges before casting. Audit lifecycle attempts and gate by reviewed event identity, effective flags, and configuration. Verify forged/stale input and restricted IDs against a disposable realm.
