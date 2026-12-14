# First installation

## Server build

Use a separate Tortoise source checkout so the reference tree can stay clean. Place the module under `<core>/modules/mod-twow-azeroth-events/`, with `src/` and `conf/` directly under that folder. There is no module-owned SQL and no requirement to build TortoiseBots or Eluna.

From the core source directory with the core's supported dependencies and compiler environment available:

```sh
cmake -S . -B build -DMODULE_MOD_TWOW_AZEROTH_EVENTS=static -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release --target mangosd
```

On this Windows workspace the verified configure used x64 MSVC 19.44, Ninja, `-DBUILD_ELUNA=OFF`, and `-DCMAKE_TOOLCHAIN_FILE=C:/vcpkg/scripts/buildsystems/vcpkg.cmake` to find ACE. Use the existing core build environment and the intended server installation prefix when installing. The current build status is in [development status](DEVELOPMENT_STATUS.md).

## Runtime configuration

1. In `modules/` beside the active `mangosd.conf`, copy the installed `mod-twow-azeroth-events.conf.dist` to `mod-twow-azeroth-events.conf`. Keep the `[ModuleConf]` header.
2. Set `AzerothEvents.Enable = 1`, keep `AzerothEvents.AllowManualLifecycle = 0`, and start the disposable realm with that configuration.
3. Log in as an administrator. Try `.azerothevents list`, `.azerothevents info 11`, and `.azerothevents v2 hello 1`, leaving at least 250 ms between them. The first two return readable output, and the handshake returns private protocol frames. For more commands use `.azerothevents help`.

For supported settings and troubleshooting see [configuration](CONFIGURATION.md). For activation and termination tests see the [test plan](TEST_PLAN.md).

## Client installation

Copy `addon/AzerothEvents` manually into `Interface/AddOns` in the Turtle WoW 1.18.1 client. Verify `Interface/AddOns/AzerothEvents/AzerothEvents.toc` exists. Enable it from the character selection addon panel and open it with `/azerothevents` in game.
[Addon user guide](ADDON_USER_GUIDE.md)

## Disable or remove

Disable the module using `AzerothEvents.Enable = 0` and reload the core configuration. For complete removal from a static build, rebuild with `-DMODULE_MOD_TWOW_AZEROTH_EVENTS=disabled`, remove the module configuration, and remove the addon directory from the client. The native calendar remains responsible for any current event state.

## Upgrade and rollback

Back up the active module `.conf` and the client's existing AzerothEvents SavedVariables. Stage the new module in a separate build checkout and compare its config defaults before rolling out. The v2 server retains the original v1 request format. The v2 addon needs the v2 handshake; install its matching server first. Close the client before replacing the addon folder. For rollback, restore the previous server build and its module config, then restore the previous addon folder and preferences. A module version change requires no SQL migration. Existing native event state continues under its original calendar; use the supported native operations if an active reviewed event needs attention.
