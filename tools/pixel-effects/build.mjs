// Builds the pixel effects' block demo into dist/ (index.html at the top), with its licences and the Effect choice's
// pictures: `npm install`, then `npm run build`. The pictures (make-thumbs.mjs, needs ffmpeg) are made when any is
// missing; `--thumbs` makes them all again.
import { execSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const dist = path.join(here, 'dist');
const { effects } = await import('./pixelfx/fx/index.js');
const thumbs = path.join(here, 'thumbs', 'effects');
if (process.argv.includes('--thumbs') || Object.keys(effects).some((id) => !fs.existsSync(path.join(thumbs, `${id.replace('/', '-')}.webp`)))) {
	execSync('node make-thumbs.mjs', { cwd: here, stdio: 'inherit' });
}
execSync('node make-recipe.mjs', { cwd: here, stdio: 'inherit' });
execSync(`node "${path.join(here, 'node_modules/vite/bin/vite.js')}" build --config vite.config.mjs`, { cwd: here, stdio: 'inherit' });
fs.copyFileSync(path.join(here, 'pixelfx/LICENSE'), path.join(dist, 'LICENSE-pixelfx.txt'));
fs.copyFileSync(path.join(here, 'pixelfx/NOTICE.md'), path.join(dist, 'NOTICE-pixelfx.md'));
for (const f of ['OFL-red-hat-mono.txt', 'OFL-funnel-sans.txt']) fs.copyFileSync(path.join(here, 'fonts', f), path.join(dist, f));
fs.copyFileSync(path.join(here, 'CREDITS.txt'), path.join(dist, 'CREDITS.txt'));
fs.cpSync(path.join(here, 'thumbs'), path.join(dist, 'thumbs'), { recursive: true });

let bytes = 0;
let count = 0;
const sum = (dir) => {
	for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
		const p = path.join(dir, e.name);
		if (e.isDirectory()) sum(p);
		else {
			bytes += fs.statSync(p).size;
			count++;
		}
	}
};
sum(dist);
console.log(`dist: ${count} files, ${(bytes / 1048576).toFixed(2)} MB`);
