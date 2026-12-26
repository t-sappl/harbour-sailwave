# Sailplay SDK (provider side)

These files let Sailwave appear in the car with
[Sailplay](https://github.com/0312birdzhang/harbour-sailplay) (wireless
CarPlay / Android Auto for Sailfish OS): a browsable list of stations on the
car screen, playback through Sailwave's existing MPRIS player.

They are copied from Sailplay, unchanged, at commit
`8eb021d200893e21b4141d3ad2a32d17f089e00b` (23 Dec 2026). Sailwave switches on
one option of the provider: `SailplayProvider::setBroadcastSignals(true)`
(Sailplay pull request 15, see `src/sailplaybridge.cpp`, called before
`start()`). The provider then broadcasts its signals instead of addressing
them to the car's client name. The Sailjail D-Bus proxy (xdg-dbus-proxy) lets
a sandboxed app broadcast, but drops signals addressed to another name unless
an extra profile in `/etc/sailjail/permissions` allows them - a file the Jolla
Store does not accept. Sailplay's client matches on sender, path and
interface, so it needs no change:

| Here | In Sailplay |
|---|---|
| `sailplayprovider.h/.cpp` | `sdk/qt/` |
| `sailplaycontent.h/.cpp` | `sdk/qt/` |
| `interfaces/*.xml` | `sailplay_sdk/interfaces/` |

`sailplay-sdk.pri` and `qmake_sailplay_contracts.qrc` (the name the provider
loads with `Q_INIT_RESOURCE`) are Sailwave's own (Sailplay's
`.pri` takes the XML from an installed Sailplay or its source tree).

The SDK is licensed GPL-3.0-or-later, like Sailwave (see `../LICENSE`).

`sailplaycontent.h/.cpp` carry the presentation hints (images, playback
status, tabs and split pages), Sailplay pull request 9 and later. A car screen
without them ignores the hints and shows the plain lists.

Since 19 Dec 2026 the provider also answers `Browse` and `Search` of
`Content1` directly (capability `content-reply`): the lists then go only to
the car screen that asked. An older Sailplay asks with `Session1.Invoke` and
gets the page as a broadcast signal, as before.

To update: copy the same files from a newer Sailplay checkout and change
the commit above. The contract is versioned (`org.sailplay.App1`,
`Session1`, `Content1`); a new major version would get new interface names.

Sailwave's side is `src/sailplaybridge.cpp` - see DESIGN.md, "Sailplay".
