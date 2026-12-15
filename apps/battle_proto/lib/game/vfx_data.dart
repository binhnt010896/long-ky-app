// Generated from Pixel VFX Codex (MIT, github.com/888wing/pixel-vfx-codex) by the
// export script in docs/battle/vfx/. Frame strips are in assets/images/vfx/.

/// One pre-rendered effect: a horizontal strip of [frames] frames of
/// [width]×[height], with the ground point under its target at ([anchorX], [anchorY]).
class VfxSheet {
  const VfxSheet(
    this.name,
    this.source,
    this.width,
    this.height,
    this.frames,
    this.anchorX,
    this.anchorY,
    this.fps, {
    this.center = false,
  });
  final String name;

  /// The Pixel VFX Codex effect it was rendered from.
  final String source;
  final double width;
  final double height;
  final int frames;
  final double anchorX;
  final double anchorY;
  final double fps;

  /// Centre the frame on the unit instead of standing it on its ground point
  /// (effects that happen at body height, like a sword trail).
  final bool center;

  String get image => 'vfx/$name.png';
}

const vfxSlash = VfxSheet(
  'slash',
  'weapon-smear',
  94,
  78,
  5,
  33,
  83.2,
  12,
  center: true,
);
const vfxSpiritBurst = VfxSheet(
  'spirit-burst',
  'energy-burst',
  115,
  76,
  12,
  61,
  51.9,
  12,
);
const vfxHeal = VfxSheet('heal', 'healing-field', 102, 99, 15, 51, 71.1, 12);
const vfxShield = VfxSheet(
  'shield',
  'magic-barrier',
  116,
  83,
  12,
  58,
  51.0,
  12,
);
const vfxBind = VfxSheet('bind', 'binding-curse', 75, 92, 15, 38, 73.4, 12);
const vfxMorale = VfxSheet(
  'morale',
  'golden-aura-armor',
  68,
  86,
  15,
  44,
  66.9,
  12,
);
const vfxDefeat = VfxSheet('defeat', 'smoke-puff', 108, 93, 19, 56, 63.6, 12);

const allVfx = [
  vfxSlash,
  vfxSpiritBurst,
  vfxHeal,
  vfxShield,
  vfxBind,
  vfxMorale,
  vfxDefeat,
];
