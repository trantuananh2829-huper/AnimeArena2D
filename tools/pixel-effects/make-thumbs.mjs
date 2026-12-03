// Writes every effect's picture for the block page's Effect choice: a short loop of the effect at its true pixel
// size, cropped to it, scaled up with sharp pixels to 112 x 112, on the dark backdrop (transitions on the light one),
// as an animated WebP: thumbs/effects/<kind>-<name>.webp (gitignored; build.mjs runs this when any is missing).
//
//   node make-thumbs.mjs [kind/name...]      needs ffmpeg (with libwebp) on PATH
//
// Drawn by pixelfx's own code, the way its tools/render.mjs does: one frame per step at the effect's fps, the
// stand-in character for effects that act on one, seed 1 (the demo's default). Every frame's coverage (pixels that
// differ from the backdrop, glow included) is measured, and only the frames from the first to the last at 35% or
// more of the effect's peak are kept, so the loop never shows an empty tile: a one-shot plays its fullest stretch
// and starts again. The file begins on the peak frame, so a still preview (or a browser that doesn't animate) shows
// the effect at its fullest (a transition, halfway through its wipe). At most 20 frames, at the effect's own speed,
// and at most 48 KB: lossless when it fits, else lossy at high quality, and only then with fewer frames.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const src = path.join(here, 'pixelfx');
const { effects } = await import(pathToFileURL(path.join(src, 'fx/index.js')).href);
const core = await import(pathToFileURL(path.join(src, 'core/index.js')).href);
const { createFrame, clearFrame, createFx, composite, backdrop, drawActor, painterFor, stockActor, actorAlphaOf } = core;

export const SIZE = 112;
const MOST_FRAMES = 20;
const MOST_BYTES = 48 * 1024;
const MARGIN = 40; // room around the effect's own canvas, so a crop can grow to a square
const out = path.join(here, 'thumbs', 'effects');
fs.mkdirSync(out, { recursive: true });

const only = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const ids = only.length ? only : Object.keys(effects);

/** One frame per step of one cycle (up to 60), composited on the backdrop, plus the backdrop alone. */
function render(id) {
	const mod = effects[id];
	const meta = { fps: 30, bg: 'dark', loop: false, duration: 1, ...mod.meta };
	const [W, H] = meta.size;
	const [OX, OY] = meta.origin;
	// Full-screen effects (16:9, at least 320 wide: transitions, weather, impact frames) fill their own canvas, so
	// nothing is drawn around it.
	const m = W >= 320 && Math.abs(W / H - 16 / 9) < 0.05 ? 0 : MARGIN;
	const w = W + m * 2;
	const h = H + m * 2;
	const frame = createFrame(w, h, -m, -m);
	// The dark backdrop, except under transitions: they wipe the screen with dark ink, which only reads on light.
	const bg = backdrop(id.startsWith('transitions/') ? 'light' : 'dark', w, h, OY + m);
	const fx = createFx({ ...mod, meta }, { x: OX, y: OY, seed: 1 });
	const actor = meta.actor ? (fx.options.actor ?? stockActor()) : null;
	const cycle = meta.duration;
	const steps = Math.max(2, Math.round(cycle * meta.fps));
	const n = Math.min(60, steps);
	const dt = 1 / meta.fps;
	const frames = [];
	let t = 0;
	let step = 0;
	for (let i = 0; i < n; i++) {
		const at = (i / n) * cycle;
		while (t + dt <= at + 1e-9 && step < steps) {
			fx.update(dt);
			t += dt;
			step++;
		}
		clearFrame(frame);
		fx.draw(frame, 'back');
		const tt = meta.loop ? fx.t % cycle : Math.min(fx.t, cycle);
		if (actor) drawActor(painterFor(frame).place(OX, OY, false), actor, actorAlphaOf(mod, tt, fx.options));
		fx.draw(frame, 'front');
		frames.push(composite(frame, new Uint8ClampedArray(w * h * 4), bg));
	}
	return { w, h, frames, delay: cycle / n, meta, bg: composite(clearFrame(frame), new Uint8ClampedArray(w * h * 4), bg) };
}

/** How far a pixel is from the backdrop (0 to 765), and whether that counts as showing. */
const away = (f, bg, i) => Math.abs(f[i] - bg[i]) + Math.abs(f[i + 1] - bg[i + 1]) + Math.abs(f[i + 2] - bg[i + 2]);
const SHOWS = 30;

/** The pixels that show in each frame. */
function coverage({ w, h, frames, bg }) {
	return frames.map((f) => {
		let n = 0;
		for (let i = 0; i < w * h * 4; i += 4) if (away(f, bg, i) > SHOWS) n++;
		return n;
	});
}

/**
 * The frames to keep: from the first to the last at 35% or more of the peak's coverage, at most MOST_FRAMES of them
 * (evenly spaced, the peak among them), in order from the peak, wrapping round to the first kept.
 */
function choose(r, cover, { midway = false } = {}) {
	const top = cover.indexOf(Math.max(...cover));
	const enough = cover.map((c) => c >= cover[top] * 0.35);
	const first = enough.indexOf(true);
	const last = enough.lastIndexOf(true);
	// A transition is fullest when the screen is all ink, so it starts halfway through its wipe instead.
	let peak = top;
	if (midway) for (let i = first; i <= last; i++) if (Math.abs(cover[i] - cover[top] / 2) < Math.abs(cover[peak] - cover[top] / 2)) peak = i;
	const every = Math.ceil((last - first + 1) / MOST_FRAMES);
	const kept = [];
	// Every `every`-th frame in the window, lined up so the peak is one of them.
	for (let i = first + ((((peak - first) % every) + every) % every); i <= last; i += every) kept.push(i);
	const at = kept.indexOf(peak);
	const order = [...kept.slice(at), ...kept.slice(0, at)];
	return { ...r, frames: order.map((i) => r.frames[i]), delay: r.delay * every, kept: order.length, every };
}

/**
 * The square around where the effect mostly is in the kept frames, grown to fit SIZE at a whole scale. Each pixel
 * counts by how far it is from the backdrop, so faint smoke or a far-flung spark weighs less than the body of the
 * effect, and the outer 4% of that weight on each side is left out.
 */
function cropOf({ w, h, frames, bg }) {
	const hx = new Float64Array(w);
	const hy = new Float64Array(h);
	let all = 0;
	for (const f of frames) {
		for (let y = 0; y < h; y++) {
			for (let x = 0; x < w; x++) {
				const d = away(f, bg, (y * w + x) * 4);
				if (d > SHOWS) {
					hx[x] += d;
					hy[y] += d;
					all += d;
				}
			}
		}
	}
	if (!all) return { x: 0, y: 0, side: Math.min(w, h), k: 1, big: Math.min(w, h) > SIZE };
	const cut = (hist) => {
		let sum = 0;
		let lo = -1;
		let hi = -1;
		for (let i = 0; i < hist.length; i++) {
			sum += hist[i];
			if (lo < 0 && sum >= all * 0.04) lo = i;
			if (hi < 0 && sum >= all * 0.96) hi = i;
		}
		return [lo, hi];
	};
	const [x0, x1] = cut(hx);
	const [y0, y1] = cut(hy);
	const pad = 4;
	let side = Math.max(x1 - x0, y1 - y0) + 1 + pad * 2;
	// A little larger than SIZE: shown at its true size, cropped tighter on its middle, so it stays sharp (and small).
	if (side > SIZE && side <= SIZE * 1.5) side = SIZE;
	// A whole scale up when it fits, with the square grown to fill SIZE exactly; much larger effects (the
	// full-screen ones) are scaled down.
	const big = side > SIZE;
	// An even scale where it can be: the page shows the picture at half its size (56 CSS px) with sharp pixels, so
	// on a 1x screen every pixel of the effect stays whole.
	const fit = Math.floor(SIZE / side);
	const k = Math.max(1, fit >= 2 ? fit - (fit % 2) : fit);
	if (!big) side = Math.ceil(SIZE / k);
	const cx = (x0 + x1 + 1) / 2;
	const cy = (y0 + y1 + 1) / 2;
	const clamp = (v, n) => Math.max(0, Math.min(n - Math.min(side, n), Math.round(v)));
	return { x: clamp(cx - side / 2, w), y: clamp(cy - side / 2, h), side: Math.min(side, w, h), k, big };
}

function encode(file, { w, frames, delay }, crop, { stride = 1, quality = 0 } = {}) {
	const { x, y, side, k, big } = crop;
	const parts = [];
	for (let f = 0; f < frames.length; f += stride) {
		const src = frames[f];
		const buf = Buffer.alloc(side * side * 4);
		for (let r = 0; r < side; r++) buf.set(src.subarray(((y + r) * w + x) * 4, ((y + r) * w + x + side) * 4), r * side * 4);
		parts.push(buf);
	}
	// Sharp pixels up to SIZE (a whole scale, then the few pixels over it trimmed); an effect larger than SIZE
	// (the full-screen ones) is scaled down smoothly instead.
	const vf = big ? `scale=${SIZE}:${SIZE}:flags=area` : `scale=${side * k}:${side * k}:flags=neighbor,crop=${SIZE}:${SIZE}`;
	const fps = 1 / (delay * stride);
	const args = ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', `${side}x${side}`, '-r', fps.toFixed(4), '-i', '-', '-vf', vf, '-c:v', 'libwebp_anim', ...(quality ? ['-lossless', '0', '-quality', String(quality)] : ['-lossless', '1', '-quality', '100']), '-compression_level', '6', '-loop', '0', file];
	const res = spawnSync('ffmpeg', args, { input: Buffer.concat(parts), maxBuffer: 1 << 28 });
	if (res.error) throw new Error(`ffmpeg: ${res.error.message} (make-thumbs.mjs needs ffmpeg with libwebp on PATH)`);
	if (res.status !== 0) throw new Error(`ffmpeg failed for ${file}: ${res.stderr}`);
	return fs.statSync(file).size;
}

let total = 0;
let largest = [0, ''];
const modes = { lossless: 0, lossy: 0 };
for (const id of ids) {
	const all = render(id);
	const cover = coverage(all);
	// THUMB_DEBUG=1 prints each effect's coverage per frame, as a percentage of its peak.
	if (process.env.THUMB_DEBUG) console.log(id, all.delay.toFixed(3), cover.map((c) => Math.round((c / Math.max(...cover)) * 100)).join(' '));
	const r = choose(all, cover, { midway: id.startsWith('transitions/') });
	const crop = cropOf(r);
	const file = path.join(out, `${id.replace('/', '-')}.webp`);
	// Lossless first; over 48 KB, lossy at high quality with every frame (shown at half size, its edges hold up),
	// and only then fewer frames.
	const tries = [{}, { quality: 92 }, { quality: 85 }, { quality: 85, stride: 2 }, { quality: 80, stride: 3 }, { quality: 75, stride: 4 }];
	let bytes = Infinity;
	let used = {};
	for (const t of tries) {
		used = t;
		bytes = encode(file, r, crop, t);
		if (bytes <= MOST_BYTES) break;
	}
	if (bytes > MOST_BYTES) throw new Error(`${id}: ${bytes} bytes even with ${JSON.stringify(used)}`);
	const stride = used.stride ?? 1;
	modes[used.quality ? 'lossy' : 'lossless']++;
	total += bytes;
	if (bytes > largest[0]) largest = [bytes, id];
	if (only.length) console.log(`${id}: ${(bytes / 1024).toFixed(1)} KB, crop ${crop.side}px x${crop.k}, ${Math.ceil(r.frames.length / stride)} of ${all.frames.length} frames, ${used.quality ? `lossy ${used.quality}` : 'lossless'}`);
}
console.log(`thumbs/effects: ${ids.length} pictures, ${(total / 1024).toFixed(0)} KB, largest ${(largest[0] / 1024).toFixed(1)} KB (${largest[1]}); ${modes.lossless} lossless, ${modes.lossy} lossy`);
