# Long Ky Battle — combat prototype

Phase 2 of the Long Ky Battle design doc: one stage played end to end, to
find out whether the combat is fun before any progression is built.

**Stage:** Màn 5 · Sông Bạch Đằng, 1288. The Trần team (Trần Khánh Dư, Trần
Quốc Toản, Trần Hưng Đạo, Trần Nhân Tông, Trần Quang Khải) against Ô Mã Nhi
and four Nguyên units.

```bash
cd apps/battle_proto && flutter run -d chrome
```

Or start `battle_proto` from `.claude/launch.json` (web server on port 3040).

## What's in it

- 5v5 side view, front row of 2 and back row of 3, turn bar showing the next 8
  actions.
- Basic attack (+25 nộ), skill with cooldown (+15 nộ), ultimate at 100 nộ,
  Guard (half damage, +35 nộ), +10 nộ when hit.
- Binh chủng triangle (Kỵ › Bộ › Thương › Kỵ, ±30%/−20%) and Thuật sĩ (±20%).
  Bộ binh and Thương binh basic attacks can't reach the back row while the
  front row stands. Switching binh chủng is free, once per turn (a prototype
  choice; the doc leaves it open).
- Statuses: stun, bleed, morale up/down, energy lock, shield, taunt, guard.
- The six Trần kits from the doc's hero table, minus the river and boat
  mechanics.
- **Tự động** lets the AI play your side; **×2** doubles the speed.

## How units look

Each unit is a squad on a 960×540 field (exactly 2× on 1080p screens). A hero
is 72 px tall (96 mounted) in front of 2–3 soldiers at 48 px (64 mounted);
nameless units are 3–4 soldiers. Soldiers fall as the unit loses HP. Layouts
are in `lib/game/look.dart` (`troopLayout`).

## Effects and hit feel

- Hits freeze for a moment on contact (hit-stop), shake the screen by whole
  pixels and flash. Ultimates add a two-beat manga impact frame. The numbers
  are in `HitPower` in `lib/game/vfx.dart`.
- Slash, spirit burst, heal, shield, bind, morale and defeat effects are
  pre-rendered from [Pixel VFX Codex](https://github.com/888wing/pixel-vfx-codex)
  (MIT). How to regenerate them is in `docs/battle/vfx/README.md`.

Two URL switches help when checking effects:

- `?slow=0.25` plays everything at a quarter speed.
- `?ult=1` starts every unit with its ultimate ready.

## What's placeholder

- Only Trần Hưng Đạo (on foot) and Trần Quốc Toản (mounted) have real
  sprites, from the sprite test. Every other hero borrows one of them,
  recoloured.
- Trần foot soldiers have their own sheet (`soldier-tran-foot`). Every other
  soldier (Trần cavalry, all Nguyên units) is still a hero sprite, dulled and
  tinted by army, until its sheet is generated.
- The background is drawn in code.
- No sound, no ultimate cut-ins, no portraits.
- The heal and shield effects use Western magic circles; Đại Việt motifs
  (a Đông Sơn drum face, river stakes) would replace them.

## Where the rules live

All combat rules are in `packages/battle_engine` (pure Dart, no Flutter):

```bash
cd packages/battle_engine && dart test
dart run tool/balance.dart   # win rate by enemy power, 1,000 AI battles each
```

The stage's `enemyPower` of 1.25 gives the auto-battling player about a 77%
win rate.
