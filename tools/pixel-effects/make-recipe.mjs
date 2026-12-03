// Writes recipe.json, the pixel effects' block demo recipe (mode browser + block), from pixelfx itself:
// `node make-recipe.mjs`. demo.js reads its controls from that file.
//
// The effect is one grouped choice of all 232: its value is the effect's id (fire/campfire), its label the
// effect's name, and its group its kind, in the library's order (Fire, Explosions, Water...). Patch's page draws
// it as two rows of chips, the kinds and then the shown kind's effects.
//
// Every effect option has its picture, thumbs/effects/<kind>-<name>.webp (make-thumbs.mjs), shown with sharp
// pixels (`images: "pixel"`); `--no-images` leaves them out.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const src = path.resolve(here, 'pixelfx');
const { effects } = await import(pathToFileURL(path.join(src, 'fx/index.js')).href);
const { categories } = await import(pathToFileURL(path.join(src, 'fx/categories.js')).href);
const { PAL } = await import(pathToFileURL(path.join(src, 'core/color.js')).href);

const images = !process.argv.includes('--no-images');
const cap = (s) => s[0].toUpperCase() + s.slice(1);
const byKind = {};
for (const id of Object.keys(effects)) (byKind[id.split('/')[0]] ??= []).push(id);
const most = Math.max(...Object.values(byKind).map((l) => l.length));
const kindLabel = (c) => (c.name === 'ui' ? 'UI' : cap(c.name));
/** Where an effect's picture is in the release. */
const thumbOf = (id) => `thumbs/effects/${id.replace('/', '-')}.webp`;

const controls = [
	{
		id: 'effect',
		label: 'Effect',
		hint: 'Which of the 232 effects plays, by kind.',
		type: 'choice',
		options: categories.flatMap((c) =>
			byKind[c.id].map((id) => ({ value: id, label: effects[id].meta.name, group: kindLabel(c), ...(images ? { image: thumbOf(id) } : {}) })),
		),
		default: 'fire/campfire',
		...(images ? { images: 'pixel' } : {}),
		essential: true,
	},
	{
		id: 'palette',
		label: 'Palette',
		hint: 'Recolours the effect with one of the colour ramps, or keeps its own colours.',
		type: 'choice',
		options: [{ value: 'own', label: 'Its own' }, ...Object.keys(PAL).map((value) => ({ value, label: cap(value) }))],
		default: 'own',
		essential: true,
	},
	{ id: 'speed', label: 'Speed', hint: 'How fast it plays: 1 is as made.', type: 'number', min: 0.1, max: 3, step: 0.05, default: 1, unit: '×', essential: true },
	{
		id: 'size',
		label: 'Size',
		hint: 'How big the effect shows in the frame.',
		type: 'choice',
		options: [
			{ value: 'small', label: 'Small' },
			{ value: 'medium', label: 'Medium' },
			{ value: 'large', label: 'Large' },
		],
		default: 'medium',
		essential: true,
	},
	{
		id: 'backdrop',
		label: 'Backdrop',
		hint: 'What it plays over: the one it was made for, or another.',
		type: 'choice',
		options: [
			{ value: 'auto', label: 'Its own' },
			{ value: 'dark', label: 'Dark' },
			{ value: 'ground', label: 'Floor' },
			{ value: 'sky', label: 'Night sky' },
			{ value: 'light', label: 'Light' },
			{ value: 'black', label: 'Black' },
		],
		default: 'auto',
		essential: true,
	},
	{ id: 'mirror', label: 'Mirror', hint: 'Plays it facing the other way.', type: 'toggle', default: false },
	{ id: 'character', label: 'Character', hint: 'Shows the stand-in character for effects that act on one (slashes, buffs, status).', type: 'toggle', default: true },
	{ id: 'seed', label: 'Seed', hint: 'The same effect and seed always play the same way: a new seed plays it a little differently.', type: 'number', min: 1, max: 9999, step: 1, default: 1 },
];

const recipe = {
	mode: 'browser',
	block: {
		controls,
		presets: [],
		// Clicking the stage casts it again, and a new take is the seed control, for agents.
		triggers: [{ id: 'again', label: 'Replay', hint: 'Plays it again from the start.' }],
	},
	credits: [
		{ files: 'assets/', license: 'MIT', source: 'https://github.com/patch-gg/pixelfx', author: 'Patch (pixelfx); parts adapted from Hugo Duprez, MIT (NOTICE-pixelfx.md)' },
		{ files: 'thumbs/', license: 'MIT', source: 'https://github.com/patch-gg/pixelfx', author: 'Patch (pictures of the effects, drawn by pixelfx)' },
		{ files: 'assets/red-hat-mono-*.woff2', license: 'OFL-1.1', source: 'https://github.com/RedHatOfficial/RedHatFont', author: 'The Red Hat Project Authors (Red Hat Mono)' },
		{ files: 'assets/funnel-sans-*.woff2', license: 'OFL-1.1', source: 'https://github.com/Dicotype/Funnel', author: 'The Funnel Project Authors (Funnel Sans)' },
	],
};
// For people, one way to choose and a few essentials, never the same choice twice (blendi, 2026-10-31):
// the effect, in its kinds, then palette, speed and backdrop; no presets. Every other control stays, for agents.
{
	const people = ['effect', 'palette', 'speed', 'backdrop'];
	const all = recipe.block.controls;
	recipe.block.controls = [
		...people.map((id) => all.find((c) => c.id === id)),
		...all.filter((c) => !people.includes(c.id)),
	].map(({ essential, ...c }) => (people.includes(c.id) ? { ...c, essential: true } : c));
}
fs.writeFileSync(path.join(here, 'recipe.json'), `${JSON.stringify(recipe, null, '\t')}\n`);
const out = recipe.block.controls;
console.log(`recipe.json: ${out.length} controls (${out.filter((c) => c.essential).length} essential), ${recipe.block.presets.length} presets, ${recipe.block.triggers.length} triggers; ${Object.keys(effects).length} effects in ${Object.keys(byKind).length} kinds, at most ${most} a kind${images ? ', with pictures' : ''}`);
