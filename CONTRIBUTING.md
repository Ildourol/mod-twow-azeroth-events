# Contributing

Read [AGENTS.md](AGENTS.md) and the [implementation handoff](docs/IMPLEMENTATION_HANDOFF.md). Keep a focused change within the module, record the core SHA, and point reviewers to the exact API and database evidence. Changes to lifecycle support need source evidence for dependencies, persistence, native scheduler behavior, and relevant realm overrides.

Run the [test plan](docs/TEST_PLAN.md) for your scope. Record compile and link results separately from runtime checks. Validate player permissions and negative operation cases on a disposable realm. Open-source releases use the module's [license](LICENSE).
