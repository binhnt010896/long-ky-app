# Battle effects from Pixel VFX Codex

The battle prototype's effects are pre-rendered from
[Pixel VFX Codex](https://github.com/888wing/pixel-vfx-codex) (MIT; notices in
`LICENSE-pixel-vfx-codex.txt`). The library is JavaScript, so it can't run in
Flutter; these scripts render each effect in its 2D camera, with a transparent
background and no built-in figures, into a strip of frames at 12 fps.

| Game name | Codex effect | Played on |
|---|---|---|
| `slash` | `weapon-smear` (first swing only) | physical hits |
| `spirit-burst` | `energy-burst` | spiritual hits and Thuật sĩ attacks |
| `heal` | `healing-field` | heals |
| `shield` | `magic-barrier`, recoloured teal | shields |
| `bind` | `binding-curse` | stun, energy lock |
| `morale` | `golden-aura-armor` | morale up, empowered |
| `defeat` | `smoke-puff` | a unit falls |

The hit feel in `apps/battle_proto/lib/game/vfx.dart` (hit-stop, whole-pixel
shake, flash and the two-beat impact frame on ultimates) is rebuilt in Dart from
the Codex's timing layer; no Codex code ships in the app.

## Regenerating

```bash
git clone --depth 1 https://github.com/888wing/pixel-vfx-codex /tmp/pixel-vfx-codex
mkdir -p /tmp/vfx-raw /tmp/vfx-packed
node docs/battle/vfx/export.mjs /tmp/pixel-vfx-codex /tmp/vfx-raw docs/battle/vfx/spec.json
python3 docs/battle/vfx/pack.py /tmp/vfx-raw /tmp/vfx-packed slash spirit-burst heal shield bind morale defeat
cp /tmp/vfx-packed/*.png apps/battle_proto/assets/images/vfx/
```

`spec.json` sets each effect's time window, colour shift (`hue`) and whether to
strip its built-in figures (`noSolids`). `pack.py` trims the frames and writes
each effect's frame size and ground point to a JSON file; copy those numbers
into `apps/battle_proto/lib/game/vfx_data.dart`.
