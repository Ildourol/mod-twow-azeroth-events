# Decisions

- The existing directory name is canonical. It becomes the core module folder and CMake option. The addon name is `AzerothEvents`.
- Use host-native CMake discovery and a static module. The project needs no duplicate root `CMakeLists.txt`, Windows shim, SQL adapter, or external CI service.
- Use a private self-whisper and native command/system response path, based on the verified core and the workspace's Turtle_Collections addon. Addon requests use the same permission gate as typed administrator commands.
- Ship built and installed configurations with discovery, mutation, and restart off. Prompt 2's stock identity guard covers four seasonal events; the default allowlist retains event `11`. Optional restart is limited to the quest-availability-only Children's Week. Scripted and dependency-coupled rows remain inspect-only even if the native scheduler treats them as ordinary events.
- Preserve native schedule timestamps during start/stop. The scheduler can immediately supersede a manual operation at its next check. A temporary hold would change behavior and needs separate design and regression testing.
- Maintain the complete source-level catalogue offline and apply the reviewed classification with live native flags, metadata identity, current state, configuration, and script checks. A live realm row can be less permissive than the stock audit.
- Retain the v1 addon wire shape and add an explicit v2 handshake for richer status, history, and capabilities. The v2 addon uses server history only for module attempts and keeps favorites and preferences locally.
- Leave delayed activation, temporary enablement, and policy persistence outside this release. The native calendar stays in control. Registry and native metadata checks do not prove compatibility with arbitrary realm customizations.
- Use AGPL v3 in line with the supplied core's top-level license. No third-party module or addon implementation was copied.
