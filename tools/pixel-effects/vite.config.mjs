// The block demo's build: index.html at the top of dist, every path relative, nothing from other hosts.
// pixelfx (Patch, MIT) runs as it is from pixelfx/.
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
export default {
	root: here,
	base: './',
	publicDir: false,
	resolve: {
		alias: {
			pixelfx: path.join(here, 'pixelfx'),
			'patch-block': path.join(here, 'lib/patch-block.js'),
		},
	},
	build: { outDir: path.join(here, 'dist'), emptyOutDir: true, target: 'es2022', assetsInlineLimit: 0, modulePreload: { polyfill: false } },
};
