---
name: tortoise-native-module
description: Register, configure, or build Azeroth Events against the native Tortoise module interface.
---

# Register, configure, or build Azeroth Events against the native Tortoise module interface

Follow the module's [project restrictions](../../../AGENTS.md). Read core `modules/README.md`, `modules/CMakeLists.txt`, `cmake/ConfigureModules.cmake`, `ScriptObjects.h`, and the project's [core audit](../../../docs/CORE_API_AUDIT.md).

Keep the loader symbol tied to the exact module folder. Use `src/` discovery and `conf/*.conf.dist`. Initialize module config in `OnStartup` because both tested core revisions register module scripts after the initial config callback. Handle reload in `OnAfterConfigLoad(true)`. Verify the generated static loader and use separate disposable build outputs under the delegated build policy.
