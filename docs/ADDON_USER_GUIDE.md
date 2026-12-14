# Using AzerothEvents

1. Copy the `addon/AzerothEvents` directory into your Turtle WoW 1.18.1 client's `Interface/AddOns` directory. Enable it from the addon list at character selection.
2. Log in with an in-game administrator account on a realm running the Azeroth Events server module. Open the window with `/azerothevents` or its minimap icon.
3. Check the connection text at the top. After the handshake, the catalogue loads from the server. An unavailable message can indicate insufficient access, a disabled module, or an incompatible server version.

## Browse and inspect

- **Catalogue** lists the native IDs, names, categories, active or disabled state, and management availability. Search by name, ID, category, or safety text. Cycle the category, state/type/origin, and sort controls. Use the mouse wheel or **Up** and **Down** to scroll.
- **Active** reads the native active list. **Refresh** fetches the selected view and **Refresh status** checks the selected event independently.
- **Favorites** displays favorited events present in the native catalogue. Use **Add favorite** or **Remove favorite** on a selected row. Favorites and window preferences are local to the addon.
- **History** displays the server module's recent lifecycle attempts, newest first. Select an entry to see its time, event, requested operation and result code. That history is held in server memory and clears on restart. Native scheduling and other command handlers do not appear in it.

Selected events display the effective schedule loaded by the core, any known dependency IDs, applicable restrictions, and operation capabilities. Dates are shown in UTC when the client can format them. Zero or unavailable values appear as unknown where appropriate.

## Manage an event

Use an enabled **Start**, **Stop**, or **Restart** button and read the event name, ID, and lifecycle note in the confirmation. The button press does not directly set active state. A complete server reply confirms the observed result. The native calendar may stop a manually started event or reactivate a manually stopped one. Other players can be affected by native lifecycle actions. Scheduling and temporary enablement are outside this module's capability set.

If a request times out, refresh before trying again. A timeout leaves the last displayed outcome unconfirmed. Server-side restrictions apply even if the client window has outdated metadata.

**Teleport** opens a confirmation for a verified destination on supported stock events. It uses the realm's existing GM travel commands privately and requires their normal permissions. Travel does not activate the selected event. Major holidays with separate faction sites use your character's faction. Events without a verified destination leave the button unavailable.

The supported destinations use the Tortoise world data for spawn coordinates or the native Gurubashi Arena teleport. Location references include [Harvest Festival](https://worldofwarcraft.blizzard.com/en-gb/news/10051901/harvest-festival), [Children's Week](https://warcraft.wiki.gg/wiki/Children%27s_week), [Darkmoon Faire](https://warcraft.wiki.gg/wiki/Darkmoon_Faire_%28Classic%29), [Fishing Extravaganza](https://turtle-wow.fandom.com/wiki/Stranglethorn_Fishing_Extravaganza), and [Gurubashi Arena](https://turtle-wow.fandom.com/wiki/Gurubashi_Arena).

## Settings

Drag the window to move it. **Settings** includes auto-refresh intervals, a minimap toggle, and a center-window reset. The server's refresh interval sets the minimum. Its value of zero disables periodic refresh, while **Refresh** remains available. Closing the window pauses scheduled requests.

For server-side configuration and first installation, see the [installation guide](INSTALLATION.md).
