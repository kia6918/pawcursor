# PawCursor

A macOS 12+ menu-bar companion written in Swift and AppKit. Cana is selected on launch. Missing or invalid packs show an orange dot. Use the paw menu to switch pets, change size or speed, pause in place, hide, or quit. Choices last for the session.

## Local build

Run from the repository root with Xcode command line tools. No package downloads or installation required.

```sh
./build.sh
open .build/PawCursor.app
```

For a universal ad hoc signed build, use `ARCHS="arm64 x86_64" ./build.sh`. For light checks, run these after building with the interactive app closed.

```sh
swiftc Sources/Core.swift Tests/main.swift -o .build/tests
.build/tests
.build/PawCursor.app/Contents/MacOS/PawCursor --smoke-test
```

The smoke test briefly displays the panel, selects all eight pets, checks their frames, cycles through sizes and checks pause, hide, show and resume before quitting.

The transparent panel ignores mouse events. The system pointer stays visible. The app samples mouse position and button state at up to 60 Hz during movement and 15 Hz at rest. Very brief clicks can be missed. Pause and hide stop polling. No input recording, keyboard monitor, screen capture, networking, sound, startup item or permission changes.

## Artwork handoff

Each folder in `Resources/Pets` contains a [v1 manifest](Resources/Pets/Cana/manifest.json) and a 4 × 4 `base.png`. Rebuild after changes. The final cell doubles as a click reaction and wake pose.

| Pet | Action |
| --- | --- |
| Cana | Hop |
| Pika | Play bow |
| Hali | Yawn and stretch |
| Elba | Hop |
| Java | High leap |
| Brownie | Swat |
| Simba | Pounce |
| Dubai | Stretch |

Use transparent RGBA PNGs. Aim for 256 × 256 px per square frame, or 1024 × 1024 px for the 4 × 4 sheet. No outer border or gutters. Keep consistent scale and transparent margins inside each cell. The normalized anchor [0.5, 0.9] measures from the top left. Center the stance horizontally with paws on the 90% baseline. Keep the same ground reference during jumps. The app maps this anchor to the horizontal center, 10% above the panel bottom. Frames draw at 84% of the 56, 80 or 120 point panel width, with room for bounce.

| Zero-based cells, top left first | Motion |
| --- | --- |
| 0–3 | Run right |
| 4–7 | Run left |
| 8–9, 10–11 | Toward viewer, away |
| 12–15 | Stand, sit, sleep, special action |

Each animation is an ordered array of [image key, zero-based row-major index, milliseconds]. All nine named sequences are required. Repeat entries freely. Click and alert play once, other sequences loop while active. Idle changes to sit after two seconds and sleep after twelve. Movement wakes the pet.

Separate files and additional sheets can coexist. For example, add `"blink": {"file":"blink.png","columns":1,"rows":1}` to images and set sit to `[["base",13,1800],["blink",0,110],["base",13,900]]`. File names are relative to the manifest in the same folder. Each grid must divide evenly into square cells.

## Provenance

PawCursor uses original Swift code and Apple system frameworks. The menu icon uses the system pawprint symbol. No third-party cursor code or media is bundled. See the [MIT license](LICENSE) for source and [artwork terms](ARTWORK.md) for the pets.
