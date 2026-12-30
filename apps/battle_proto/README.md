# Long Chiến — prototype

A citadel to grow the army in, a chapter map, and automatic 5v5 battles.

**Playable:** chapter 7, all 20 stages (Ải Nội Bàng, Vạn Kiếp, Cửa Hàm Tử, Chương
Dương, Sông Bạch Đằng, Nghệ An, Bãi Đà Mạc, Phủ Trường Yên, Núi Trĩ Sơn, Tây
Kết, Bãi Tân, Đông Bộ Đầu, Trại Ma Lục, Bến Tây Kết, Vạn Kiếp, and five fights of Bạch Đằng), with the five starter heroes: Trần Khánh Dư, Trần Quốc
Toản, Trần Nhật Duật, Trần Nhân Tông and Trần Quang Khải. Stage 5's boss is Ô Mã
Nhi, stage 10's is Toa Đô, stage 15's is Thoát
Hoan, and all three return at stage 20.

**Content** (heroes, enemies, gear, stages, starter line-up) is read at
start-up from `content/long_chien/*.json` (linked into `assets/long_chien`)
and edited in the Long Chiến admin (`apps/long_chien_admin`). Restart the
prototype to pick up changes. The unit card shows each hero's tier (D–SS).

```bash
cd apps/battle_proto && flutter run -d chrome
```

Or start `battle_proto` from `.claude/launch.json` (web server on port 3040).

## The citadel

The first screen (`lib/home/`). Everything is earned by winning; the rules,
prices and rewards are in `packages/battle_engine/lib/src/growth.dart`.

- **Lò Rèn** (smithy): levels gear with iron (Sắt), one piece or the whole team
  at a time, and changes what each hero wears. The slot keeps its level.
- **Giảng Võ Đường** (martial hall): levels skills with Binh thư, and raises a
  hero to Chiến Tướng and Thần Thoại with Hào khí.
- **Quốc Sử Viện** (history office): the history cards of the stages won.
- **Chiêu Hiền** (recruiting): turns hero shards into heroes (D 10, C 20, B 40,
  A 80, S 150, SS 300) and says where each hero's shards come from. Nobody joins
  without shards: a first win on stage 10 or 20 pays one hero's full cost
  once. A recruit
  arrives at the team's average gear and skill level; spare shards raise their
  stage.
- **Đội hình** (team, top right, also on every stage's sheet): which five fight,
  where they stand and the binh chủng they start as.
- **The gate**: the chapter map.

A win always pays iron and Binh thư; each new star pays Hào khí as well. Stars,
gear, training and resources are saved on the device.

## Battles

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
- Top-right buttons: **map**, **pause** (you can still hover over units while
  paused), **×2**, **restart**, **settings** and **log** (hidden by default).
- **Unit card:** shows only while the pointer is over a unit (or after a tap
  on touch screens). It lists buffs (Có lợi) and debuffs (Bất lợi), with turns
  left and what each does.
- **Boss gear drops.** Stages 5, 10, 15 and 20 of a chapter are boss stages.
  Each win on Bạch Đằng (chapter 7, stage 5) can drop one of Ô Mã Nhi's three
  pieces, and each win on Tây Kết (stage 10) one of Toa Đô's, and on Vạn Kiếp
  (stage 15) one of Thoát Hoan's (15% / 15% / 8%), and stage 20 has three of
  its own (12% each),
  shown on the result screen. Boss pieces stay locked
  in the smithy until they drop; a second copy turns into 200 iron.
- **Hero shards.** Boss stages also drop shards of one hero per win at most.
  After three wins in a row without any, the next win is sure to drop some.
- **20-round limit.** The top bar shows "Lượt N/20". If the enemy still
  stands when round 20 ends, you lose. Round 1 is 15 time units on the turn
  timeline and later rounds 10, so each unit acts about once per round.
- **Gear:** helm, armour, weapon, mount (horse or elephant) and strategy book for
  each hero, levels 1–100. Each stage says which gear and skill level it is made
  for.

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

URL switches for testing:

- `?slow=0.25` plays everything at a quarter speed.
- `?ult=1` starts every unit with its ultimate ready.
- `?rich=1` starts a new player with plenty to spend, and saves nothing.
- `?from=11` starts at stage 11 with the team it is tuned for, and saves nothing.

## What's placeholder

- No ultimate cut-ins or portraits.
- Rewards, upgrade prices and shard chances are a first draft.
- Trần Hưng Đạo's trial isn't built, so nobody can recruit him yet.
- The heal and shield effects use Western magic circles; Đại Việt motifs
  (a Đông Sơn drum face, river stakes) would replace them.

## Where the rules live

All combat rules are in `packages/battle_engine` (pure Dart, no Flutter):

```bash
cd packages/battle_engine && dart test
dart run tool/balance.dart [stageId] [level]   # win rate around the set enemy power, 1,000 AI battles each
```

`test/content_test.dart` keeps every stage winnable at its level, and plays 20 new
players through the campaign to make sure nobody gets stuck.
