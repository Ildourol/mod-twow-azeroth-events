---
name: tortoise-branch-compatibility
description: Compare or validate Azeroth Events on `1181dev`, `main`, or another target revision.
---

# Compare or validate Azeroth Events on `1181dev`, `main`, or another target revision

Follow the module's [project restrictions](../../../AGENTS.md). Use `git diff` and `git show` to compare exact revisions of the relevant module CMake, world, session, event, config and SQL paths.

Record SHA, compiler, config, object/link and runtime evidence separately. Add a module-local adapter only for a documented incompatibility. Review both branches before reporting parity.
