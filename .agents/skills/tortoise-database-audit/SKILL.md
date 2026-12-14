---
name: tortoise-database-audit
description: Inspect native event schema, schedule data, associations, and persistence without a realm write.
---

# Inspect native event schema, schedule data, associations, and persistence without a realm write

Follow the module's [project restrictions](../../../AGENTS.md). Read the tracked SQL dump, applicable migrations, `LoadFromDB`, and the [catalogue](../../../docs/EVENT_CATALOGUE.md).

Run `python scripts/audit_events.py --core <path>` against the correct revision. Validate field widths, signed associations, and shell/parser escaping. Review native character DB and world DB effects separately. Propose isolated module-owned SQL only for an evidenced need.
