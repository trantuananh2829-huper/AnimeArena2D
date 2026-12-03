// pixelfx's block demo: Patch's pixel effects library (MIT) played on one pixel canvas scaled up with sharp pixels,
// steered by Patch's block page through Patch's block demo helper (lib/patch-block.js, from patch.gg/patch-block.js).
// The controls are in recipe.json (written by make-recipe.mjs).
//
// The effect is chosen on Patch's page (the recipe's grouped `effect` choice); the frame keeps only the stage, a
// small label with the effect's name, and click to cast: a click casts the effect there too (on the floor, for
// effects that stand on it; up to eight at once). Full-screen effects only replay. One-shots replay after a short
// pause; loops keep going.
import { effects } from 'pixelfx/fx/index.js';
import { createFrame, clearFrame, createFx, composite, backdrop, drawActor, painterFor, stockActor, actorAlphaOf, PAL } from 'pixelfx/core/index.js';
import { patchBlock } from 'patch-block';
import { block as recipeBlock } from './recipe.json';

const canvas = document.getElementById('stage');
const ctx = canvas.getContext('2d');

const FX = Object.fromEntries(
	Object.entries(effects).map(([id, mod]) => {
		const meta = { fps: 30, bg: 'dark', loop: false, duration: 1, tags: [], options: {}, ...mod.meta };
		return [id, { id, kind: id.split('/')[0], mod: { ...mod, meta }, meta }];
	}),
);
// Full-screen effects (transitions, weather, impact frames) fill a 16:9 stage edge to edge.
const isScreen = (fx) => fx.meta.size[0] >= 320 && Math.abs(fx.meta.size[0] / fx.meta.size[1] - 16 / 9) < 0.05;
// How much room is left around the effect: small shows it smaller in a wider scene.
const ROOM = { small: 1.8, medium: 1.2, large: 0.85 };

let visible = true;
const block = patchBlock({
	...recipeBlock,
	onSet(id, value) {
		v[id] = value;
		if (id === 'effect') return show(v.effect);
		if (id === 'palette' || id === 'mirror' || id === 'seed') return restart(true);
		if (id === 'speed' || id === 'character') return;
		layout(); // size, backdrop
	},
	onTrigger(id) {
		if (id === 'again') restart(true);
	},
	onVisible(on) {
		visible = on;
	},
});
// Every control's current value: onSet keeps it in step with the helper's.
const v = block.values;

let id = v.effect;
const nameEl = document.getElementById('name');
function show(next) {
	id = next;
	nameEl.textContent = FX[id].meta.name;
	layout();
}

let W = 0, H = 0, ax = 0, ay = 0, frame = null, img = null, bgBuf = null;
let main = null, extra = [], acc = 0, wait = 0;

const fx = () => FX[id];
const opts = (x, y, seed = v.seed) => ({ x, y, flip: v.mirror, seed, ...(v.palette !== 'own' && PAL[v.palette] ? { palette: PAL[v.palette] } : {}) });
const bgOf = (f) => (v.backdrop === 'auto' ? f.meta.bg : v.backdrop);

function layout() {
	const f = fx(), [w, h] = f.meta.size, [ox, oy] = f.meta.origin;
	const vw = Math.max(1, innerWidth), vh = Math.max(1, innerHeight);
	let k;
	if (isScreen(f)) k = Math.max(1, Math.floor(Math.min(vw / w, vh / h)));
	else k = Math.max(1, Math.floor(Math.min(vw / (w * ROOM[v.size]), vh / (h * ROOM[v.size]))));
	W = Math.ceil(vw / k);
	H = Math.ceil(vh / k);
	canvas.width = W;
	canvas.height = H;
	ax = Math.floor((W - w) / 2) + ox;
	ay = Math.floor((H - h) / 2) + oy;
	frame = createFrame(W, H);
	img = ctx.createImageData(W, H);
	bgBuf = backdrop(bgOf(f), W, H, ay);
	restart(true);
}

function restart(clearExtra = false) {
	main = createFx(fx().mod, opts(ax, ay));
	acc = 0;
	wait = 0;
	if (clearExtra) extra = [];
	if (frame && visible) render();
}

function render() {
	const f = fx(), m = f.meta, fr = clearFrame(frame);
	for (const e of extra) e.draw(fr, 'back');
	main.draw(fr, 'back');
	const tt = m.loop ? main.t % m.duration : Math.min(main.t, m.duration);
	if (m.actor && v.character) drawActor(painterFor(fr).place(ax, ay, v.mirror), main.options.actor ?? stockActor(), actorAlphaOf(f.mod, tt, main.options));
	main.draw(fr, 'front');
	for (const e of extra) e.draw(fr, 'front');
	composite(fr, img.data, bgBuf);
	ctx.putImageData(img, 0, 0);
}

// The helper measures the frames and sends the page its stats.
let last = performance.now();
function loop(now) {
	requestAnimationFrame(loop);
	const dt = Math.min(0.1, (now - last) / 1000);
	last = now;
	if (!visible || !main) return;
	const m = fx().meta, step = 1 / m.fps;
	acc = Math.min(acc + dt * v.speed, 0.25);
	let moved = false;
	while (acc >= step) {
		acc -= step;
		if (!m.loop && main.t >= m.duration) {
			wait += step;
			if (wait > 0.45) restart();
		} else main.update(step);
		for (const e of extra) e.update(step);
		extra = extra.filter((e) => !e.done());
		moved = true;
	}
	if (moved) render();
}

// A click casts another one there (screen-wide effects only replay).
canvas.addEventListener('pointerdown', (event) => {
	const f = fx();
	if (isScreen(f)) return restart();
	const r = canvas.getBoundingClientRect();
	const x = Math.round(((event.clientX - r.left) / r.width) * W);
	// Effects that stand on the floor are cast on it, below the click; the rest where you click.
	const onFloor = bgOf(f) === 'ground';
	const y = onFloor ? ay : Math.round(((event.clientY - r.top) / r.height) * H);
	extra.push(createFx(f.mod, opts(x, y, v.seed + extra.length + 1)));
	if (extra.length > 8) extra.shift();
});

addEventListener('resize', layout);
show(id);
requestAnimationFrame(loop);
block.ready();
window.__block = { values: v, get id() { return id; }, get casts() { return extra.length; } };
