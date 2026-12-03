// Bakes Patch block `patch/pixel-effects` (pixelfx) into transparent RGBA pixel-art
// spritesheets for Godot 4 (`assets/sprites/vfx/`).
// Controls match `recipe.json` (`effect`, `palette`, `speed`, `size`, `mirror`, `seed`)
// plus effect-specific options (`text`, `label`, `count`).

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { fileURLToPath } from "node:url";

import { effects } from "./pixel-effects/pixelfx/fx/index.js";
import {
  createFrame,
  clearFrame,
  createFx,
  composite,
  PAL,
} from "./pixel-effects/pixelfx/core/index.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const OUT_DIR = path.resolve(__dirname, "..", "assets", "sprites", "vfx");

// Patch block control presets for Satoru Gojo's 4-hit combo, hit impacts,
// damage indicators, critical damage indicator, and combo counter.
const VFX_SPECS = [
  { out: "killua_zap.png", effect: "lightning/zap-hit", palette: "ice", seed: 281, frames: 12 },
  // --- Basic Attack VFX (all oriented +X forward; hook2 flips vertically in Godot) ---
  {
    out: "vfx_hook1.png",
    effect: "melee/sword-slash",
    palette: "ice",
    speed: 1.35,
    size: "medium",
    mirror: false,
    seed: 101,
    frames: 8,
  },
  {
    out: "vfx_hook2.png",
    effect: "melee/sword-slash",
    palette: "cyber",
    speed: 1.35,
    size: "medium",
    mirror: false,
    seed: 202,
    frames: 8,
  },
  {
    out: "vfx_straight.png",
    effect: "melee/thrust",
    palette: "electric",
    speed: 1.45,
    size: "medium",
    mirror: false,
    seed: 303,
    frames: 8,
  },
  {
    out: "vfx_back_kick.png",
    effect: "melee/thrust",
    palette: "cyber",
    speed: 1.2,
    size: "large",
    mirror: false,
    seed: 404,
    frames: 10,
  },
  {
    out: "vfx_back_kick_burst.png",
    effect: "arcane/mana-burst",
    palette: "ice",
    speed: 1.25,
    size: "large",
    mirror: false,
    seed: 405,
    frames: 10,
  },
  // --- Hit Impacts ---
  {
    out: "vfx_hit_light.png",
    effect: "impacts/hit-spark",
    palette: "ice",
    speed: 1.4,
    size: "small",
    mirror: false,
    seed: 501,
    frames: 7,
  },
  {
    out: "vfx_hit_heavy.png",
    effect: "impacts/crit-hit",
    palette: "cyber",
    speed: 1.2,
    size: "large",
    mirror: false,
    seed: 601,
    frames: 9,
  },
  // --- UI Damage & Critical Damage Indicators (pixelfx) ---
  {
    out: "vfx_dmg_12.png",
    effect: "ui/damage-number",
    palette: "own",
    speed: 1.15,
    size: "medium",
    mirror: false,
    seed: 701,
    frames: 14,
    extra: { text: "-12" },
  },
  {
    out: "vfx_dmg_14.png",
    effect: "ui/damage-number",
    palette: "own",
    speed: 1.15,
    size: "medium",
    mirror: false,
    seed: 702,
    frames: 14,
    extra: { text: "-14" },
  },
  {
    out: "vfx_dmg_18.png",
    effect: "ui/damage-number",
    palette: "fire",
    speed: 1.15,
    size: "medium",
    mirror: false,
    seed: 703,
    frames: 14,
    extra: { text: "-18" },
  },
  {
    out: "vfx_crit_30.png",
    effect: "ui/crit-number",
    palette: "own",
    speed: 1.15,
    size: "large",
    mirror: false,
    seed: 801,
    frames: 16,
    extra: { text: "30!", label: "CRIT" },
  },
  // --- Skill Damage Indicators ---
  {
    out: "vfx_dmg_10.png",
    effect: "ui/damage-number",
    palette: "ice",
    speed: 1.25,
    size: "small",
    mirror: false,
    seed: 710,
    frames: 14,
    extra: { text: "-10" },
  },
  {
    out: "vfx_crit_100.png",
    effect: "ui/crit-number",
    palette: "blood",
    speed: 1.05,
    size: "large",
    mirror: false,
    seed: 810,
    frames: 16,
    extra: { text: "100!", label: "RED" },
  },
  {
    out: "vfx_crit_200.png",
    effect: "ui/crit-number",
    palette: "arcane",
    speed: 0.95,
    size: "large",
    mirror: false,
    seed: 820,
    frames: 16,
    extra: { text: "200!", label: "PURPLE" },
  },
  // --- Gojo Skill 1: Lapse Blue ---
  {
    out: "vfx_blue_orb.png",
    effect: "arcane/arcane-orb",
    palette: "ice",
    speed: 1.0,
    size: "large",
    mirror: false,
    seed: 1001,
    frames: 12,
  },
  {
    out: "vfx_blue_pull.png",
    effect: "explosions/implosion",
    palette: "cyber",
    speed: 1.0,
    size: "large",
    mirror: false,
    seed: 1002,
    frames: 12,
  },
  // --- Gojo Skill 2: Reversal Red ---
  {
    out: "vfx_red_charge.png",
    effect: "arcane/spell-charge",
    palette: "blood",
    speed: 1.0,
    size: "medium",
    mirror: false,
    seed: 1101,
    frames: 12,
  },
  {
    out: "vfx_red_orb.png",
    effect: "arcane/arcane-orb",
    palette: "blood",
    speed: 1.2,
    size: "medium",
    mirror: false,
    seed: 1102,
    frames: 10,
  },
  {
    out: "vfx_red_explosion.png",
    effect: "explosions/plasma-explosion",
    palette: "blood",
    speed: 1.1,
    size: "large",
    mirror: false,
    seed: 1103,
    frames: 12,
  },
  // --- Gojo Skill 3: Hollow Purple ---
  {
    out: "vfx_purple_orb.png",
    effect: "lightning/ball-lightning",
    palette: "arcane",
    speed: 1.1,
    size: "large",
    mirror: false,
    seed: 1201,
    frames: 12,
  },
  {
    out: "vfx_purple_explosion.png",
    effect: "explosions/big-explosion",
    palette: "arcane",
    speed: 1.0,
    size: "large",
    mirror: false,
    seed: 1202,
    frames: 12,
  },
  {
    out: "vfx_ground_crater.png",
    effect: "impacts/ground-slam",
    palette: "arcane",
    speed: 1.1,
    size: "large",
    mirror: false,
    seed: 1203,
    frames: 10,
  },
  // --- Status Effects: Stunned (looping stars + birds above head) ---
  {
    out: "vfx_stunned.png",
    effect: "status/stunned",
    palette: "own",
    speed: 1.0,
    size: "medium",
    mirror: false,
    seed: 1301,
    frames: 16,
  },
];

// --- UI Combo Counter Indicators x1..x12 (pixelfx) ---
for (let c = 1; c <= 12; c++) {
  const pal = c >= 8 ? "fire" : c >= 4 ? "neon" : "cyber";
  VFX_SPECS.push({
    out: `vfx_combo_${c}.png`,
    effect: "ui/combo-counter",
    palette: pal,
    speed: 1.0,
    size: "medium",
    mirror: false,
    seed: 900 + c,
    frames: 16,
    extra: { count: c, label: "COMBO" },
  });
}

// Minimal zero-dependency RGBA PNG encoder
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    c ^= buf[i];
    for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1));
  }
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const t = Buffer.from(type, "ascii");
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([t, data])), 0);
  return Buffer.concat([len, t, data, crc]);
}

function encodePng(width, height, rgba) {
  const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  const stride = width * 4;
  const raw = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y++) {
    raw[y * (stride + 1)] = 0; // filter None
    rgba.copy
      ? rgba.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride)
      : raw.set(rgba.subarray(y * stride, (y + 1) * stride), y * (stride + 1) + 1);
  }
  const idat = zlib.deflateSync(raw, { level: 9 });
  return Buffer.concat([
    sig,
    pngChunk("IHDR", ihdr),
    pngChunk("IDAT", idat),
    pngChunk("IEND", Buffer.alloc(0)),
  ]);
}

fs.mkdirSync(OUT_DIR, { recursive: true });

const killuaOnly = process.argv.includes("--killua");
const selected = killuaOnly ? VFX_SPECS.filter(s => s.out.startsWith("killua_")) : VFX_SPECS;
for (const spec of selected) {
  const mod = effects[spec.effect];
  if (!mod) {
    throw new Error(`Unknown pixelfx effect: ${spec.effect}`);
  }
  const meta = {
    fps: 30,
    duration: 0.6,
    size: [64, 64],
    origin: [32, 32],
    ...mod.meta,
  };
  const [w, h] = meta.size;
  const [ox, oy] = meta.origin;
  const numFrames = spec.frames;
  const totalDur = Math.max(0.18, meta.duration);
  const dtStep = totalDur / numFrames;

  const frame = createFrame(w, h);
  const opts = {
    x: ox,
    y: oy,
    flip: Boolean(spec.mirror),
    seed: spec.seed,
    ...(spec.palette !== "own" && PAL[spec.palette]
      ? { palette: PAL[spec.palette] }
      : {}),
    ...(spec.extra || {}),
  };
  const fx = createFx({ ...mod, meta }, opts);

  const sheetW = w * numFrames;
  const sheetH = h;
  const sheet = new Uint8Array(sheetW * sheetH * 4);
  const tmp = new Uint8ClampedArray(w * h * 4);

  for (let i = 0; i < numFrames; i++) {
    const subSteps = 3;
    for (let s = 0; s < subSteps; s++) {
      fx.update(dtStep / subSteps);
    }
    clearFrame(frame);
    fx.draw(frame, "back");
    fx.draw(frame, "front");
    tmp.fill(0);
    composite(frame, tmp, null, 1);

    for (let y = 0; y < h; y++) {
      const srcOff = y * w * 4;
      const dstOff = (y * sheetW + i * w) * 4;
      sheet.set(tmp.subarray(srcOff, srcOff + w * 4), dstOff);
    }
  }

  const outPath = path.join(OUT_DIR, spec.out);
  fs.writeFileSync(outPath, encodePng(sheetW, sheetH, sheet));
}

// --- Bake pixelfx UI Health Bar states (0%..100% in 21 steps from `ui/health-bar-hit`) ---
if (!killuaOnly) {
  const mod = effects["ui/health-bar-hit"];
  const meta = {
    fps: 30,
    duration: 2.0,
    size: [160, 64],
    origin: [80, 30],
    ...mod.meta,
  };
  const [w, h] = meta.size;
  const [ox, oy] = meta.origin;
  const cropX = ox - 72; // 8
  const cropY = oy - 14; // 16
  const cropW = 136;
  const cropH = 28;
  const steps = 21; // 0%, 5%, 10%, ..., 100%

  const sheetW = cropW * steps;
  const sheetH = cropH;
  const sheet = new Uint8Array(sheetW * sheetH * 4);
  const frame = createFrame(w, h);
  const tmp = new Uint8ClampedArray(w * h * 4);

  for (let i = 0; i < steps; i++) {
    const ratio = i / (steps - 1);
    const fx = createFx(
      { ...mod, meta },
      { x: ox, y: oy, seed: 3, from: ratio, to: ratio }
    );
    // Advance to t = 0.16s (fully opened, steady before HIT at 0.20s)
    for (let s = 0; s < 16; s++) {
      fx.update(0.01);
    }
    clearFrame(frame);
    fx.draw(frame, "back");
    fx.draw(frame, "front");
    tmp.fill(0);
    composite(frame, tmp, null, 1);

    for (let y = 0; y < cropH; y++) {
      const srcOff = ((cropY + y) * w + cropX) * 4;
      const dstOff = (y * sheetW + i * cropW) * 4;
      sheet.set(tmp.subarray(srcOff, srcOff + cropW * 4), dstOff);
    }
  }
  const hpOutPath = path.join(OUT_DIR, "vfx_hp_bar_states.png");
  fs.writeFileSync(hpOutPath, encodePng(sheetW, sheetH, sheet));
}

console.log(`Baked ${selected.length} pixelfx spritesheets${killuaOnly ? "" : " + vfx_hp_bar_states.png"} into ${OUT_DIR}`);
