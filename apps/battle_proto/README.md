# Long Chiến — combat prototype

Phase 2 of the Long Chiến design doc: one stage played end to end, to
find out whether the combat is fun before any progression is built.

**Stage:** the first boss stage in `content/long_chien/stages.json`, now
chapter 7, stage 5 (Sông Bạch Đằng). The five starter heroes (Trần Khánh Dư,
Trần Quốc Toản, Trần Nhật Duật, Trần Nhân Tông, Trần Quang Khải) fight Ô Mã
Nhi and four Nguyên units. Trần Hưng Đạo is S tier and not a starter.

**Content** (heroes, enemies, gear, stages, starter line-up) is read at
start-up from `content/long_chien/*.json` (linked into `assets/long_chien`)
and edited in the Long Chiến admin (`apps/long_chien_admin`). Restart the
prototype to pick up changes. The unit card shows each hero's tier (D–SS).

```bash
cd apps/battle_proto && flutter run -d chrome
```

Or start `battle_proto` from `.claude/launch.json` (web server on port 3040).

## What's in it

- 5v5 side view, front row of 2 and back row of 3, turn bar showing the next 8
  actions.
- **Battles are automatic.** The battle AI plays both sides; you watch, tap a
  unit to see its card, and can play at ×2.
- Basic attack (+25 nộ), skill with cooldown (+15 nộ), +10 nộ when hit. When
  a unit's nộ reaches 100 its ultimate fires at once ("Nộ đầy!"), out of
  turn, and the unit keeps its place on the timeline. A stunned unit fires as
  soon as the stun ends.
- Binh chủng triangle (Kỵ › Bộ › Thương › Kỵ, ±30%/−20%) and Thuật sĩ (±20%).
  Bộ binh and Thương binh basic attacks can't reach the back row while the
  front row stands. The AI may switch a hero's binh chủng, free, once per
  turn (a prototype choice; the doc leaves it open).
- Statuses: stun, bleed, morale up/down, energy lock, shield, taunt.
- The six Trần kits from the doc's hero table, minus the river and boat
  mechanics.
- Top-right buttons: **pause** (you can still hover over units while
  paused), **×2**, **gear**, **restart** and **log** (opens the full battle
  log; hidden by default).
- **Unit card:** shows only while the pointer is over a unit (or after a tap
  on touch screens). It lists buffs (Có lợi) and debuffs (Bất lợi), with turns
  left and what each does.
- **Boss gear drops.** Stages 5, 10, 15 and 20 of a chapter are boss stages.
  Each win on Bạch Đằng (chapter 7, stage 5) can drop one of Ô Mã Nhi's three
  pieces (15% / 15% / 8%), shown on the result screen. Boss pieces stay locked
  in the gear screen until they drop. Owned gear lasts only until the page
  reloads (no saving yet).
- **20-round limit.** The top bar shows "Lượt N/20". If the enemy still
  stands when round 20 ends, you lose. Round 1 is 15 time units on the turn
  timeline and later rounds 10, so each unit acts about once per round.
- **Gear** (shield button in the top bar): helm, armour, weapon, mount (horse
  or elephant) and strategy book for each hero, levels 1–100. The team starts
  with level-10 gear, which is what the stage is balanced for. Applying new
  gear restarts the battle. The catalog is in
  `packages/battle_engine/lib/src/gear.dart`.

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
dart run tool/balance.dart [stageId] [gearLevel]   # win rate around the set enemy power, 1,000 AI battles each
```

The stage's `enemyPower` of 1.25 gives the auto-battling player about a 77%
win rate.
