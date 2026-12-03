# Apps

Every application and transport prototype lives here, one directory per project.

| Directory | What it is | Stack |
| --- | --- | --- |
| `mobile-control/` | Phone app that drives the robot over WebSocket | Flutter |
| `robot-app/` | Robot-side app with camera preview and drive controls | Flutter |
| `indoor-nav/` | AR indoor navigation demos for Android and iOS | Kotlin, Swift, Flutter |
| `zenoh-android/` | Zenoh transport SDK and Android probe app | Kotlin |
| `zenoh-ios/` | Zenoh transport SDK, iOS demo app and PC console | Swift, Python |
| `voice-control/` | Fixed-command voice control, PC side (project charter) | Python |

Each project keeps its own README and build files so it can be opened and built
on its own. Shared protocol helpers stay in `openbene_sdk/`, and new apps land
under `apps/<name>/`.

`indoor-nav/` contains:

- `android/` - map-driven variant with ARCore anchors and Dijkstra planning
- `android-arindoornav/` - node-chain variant plus its Flutter shell
- `ios/` - ARKit app built on `OpenBotNavKit`
- `shared/` - floor map, printable markers, and the Python `navcore` reference
- `docs/` - map format and wheel telemetry notes
- `arindoornav-original/` - unmodified upstream snapshot kept for reference
