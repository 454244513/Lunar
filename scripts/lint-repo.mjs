import fs from "node:fs";
import path from "node:path";

const ROOT = path.resolve(import.meta.dirname, "..");
const STRICT_ASSETS = process.argv.includes("--strict-assets");

function walk(dir, exts, out = []) {
	if (!fs.existsSync(dir)) return out;
	for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
		const full = path.join(dir, entry.name);
		if (entry.isDirectory()) walk(full, exts, out);
		else if (exts.some((ext) => entry.name.endsWith(ext))) out.push(full);
	}
	return out;
}

const errors = [];
const warnings = [];

// 1. No excuse/noise comments and comment ratio <= 5%
for (const file of [
	...walk(path.join(ROOT, "src", "lunar"), [".luau"]),
	...walk(path.join(ROOT, "examples"), [".lua", ".luau"]),
]) {
	const rel = path.relative(ROOT, file);
	const lines = fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n").split("\n");
	let commentLines = 0;
	for (let i = 0; i < lines.length; i++) {
		const line = lines[i];
		if (/^\s*--!(?:strict|nonstrict|native|optimize \d+)/i.test(line)) continue;
		if (/^\s*--/.test(line)) {
			commentLines += 1;
			if (/\b(TODO|FIXME|HACK|XXX)\b|\bNOTE:/i.test(line)) {
				errors.push(`[comment] ${rel}:${i + 1}: disallowed marker in comment`);
			}
		}
	}
	if (lines.length >= 20 && commentLines / lines.length > 0.05) {
		errors.push(`[comment] ${rel}: comment ratio ${(commentLines / lines.length * 100).toFixed(1)}% exceeds 5%`);
	}
}

// 2. Reject UTF-8 BOM
for (const dir of ["src/lunar", "scripts", "docs-src", "tests"]) {
	for (const file of walk(path.join(ROOT, dir), [".luau", ".lua", ".mjs", ".js", ".json", ".html"])) {
		const buf = fs.readFileSync(file);
		if (buf.length >= 3 && buf[0] === 0xef && buf[1] === 0xbb && buf[2] === 0xbf) {
			errors.push(`[bom] ${path.relative(ROOT, file)}: contains UTF-8 BOM`);
		}
	}
}

// 3. Docs local links, anchors, and asset references
const docsDir = path.join(ROOT, "docs");
const htmlFiles = walk(docsDir, [".html"]);
const cssFiles = walk(docsDir, [".css"]);
const referencedAssets = new Set();

const idCache = new Map();
function getIds(filePath) {
	if (!idCache.has(filePath)) {
		const text = fs.readFileSync(filePath, "utf8");
		const ids = new Set();
		for (const m of text.matchAll(/\bid="([^"]+)"/g)) ids.add(m[1]);
		idCache.set(filePath, ids);
	}
	return idCache.get(filePath);
}

for (const file of [...htmlFiles, ...cssFiles, path.join(ROOT, "README.md")]) {
	if (!fs.existsSync(file)) continue;
	const text = fs.readFileSync(file, "utf8");
	const rel = path.relative(ROOT, file);
	const baseDir = path.dirname(file);

	const refs = [];
	if (file.endsWith(".html")) {
		for (const m of text.matchAll(/(?:href|src)="([^"]+)"/g)) refs.push(m[1]);
	} else if (file.endsWith(".css")) {
		for (const m of text.matchAll(/url\(["']?([^"')]+)["']?\)/g)) refs.push(m[1]);
	} else if (file.endsWith(".md")) {
		for (const m of text.matchAll(/\]\(([^)]+)\)/g)) refs.push(m[1]);
	}

	for (const ref of refs) {
		if (/^(?:https?:|mailto:|data:|javascript:)/i.test(ref)) continue;
		const [targetPart, hash] = ref.split("#");
		const resolved = targetPart ? path.resolve(baseDir, targetPart) : file;
		if (!fs.existsSync(resolved)) {
			errors.push(`[link] ${rel}: missing target "${ref}"`);
			continue;
		}
		if (resolved.startsWith(path.join(docsDir, "assets") + path.sep)) {
			referencedAssets.add(path.basename(resolved));
		}
		if (hash && resolved.endsWith(".html") && !getIds(resolved).has(hash)) {
			errors.push(`[anchor] ${rel}: missing #${hash} in ${path.relative(ROOT, resolved)}`);
		}
	}
}

// 4. API-to-docs sync check
const srcMethods = new Set();
for (const file of walk(path.join(ROOT, "src", "lunar"), [".luau"])) {
	const text = fs.readFileSync(file, "utf8");
	for (const m of text.matchAll(/function Library:([A-Za-z_][A-Za-z0-9_]*)\s*\(/g)) {
		srcMethods.add(m[1]);
	}
}
for (const file of htmlFiles) {
	const text = fs.readFileSync(file, "utf8");
	const rel = path.relative(ROOT, file);
	for (const m of text.matchAll(/\b(?:Lunar|window):([A-Za-z_][A-Za-z0-9_]*)\s*\(/g)) {
		const method = m[1];
		if (!srcMethods.has(method)) {
			errors.push(`[api] ${rel}: documented method ":${method}()" not found in src/lunar/`);
		}
	}
}

// 5. Asset audit
const assetsDir = path.join(docsDir, "assets");
const unreferenced = [];
if (fs.existsSync(assetsDir)) {
	for (const entry of fs.readdirSync(assetsDir, { withFileTypes: true })) {
		if (!entry.isFile()) continue;
		if (entry.name.endsWith("-license.txt")) continue;
		if (!referencedAssets.has(entry.name)) unreferenced.push(entry.name);
	}
}
if (unreferenced.length) {
	const msg = `[assets] ${unreferenced.length} unreferenced files in docs/assets/: ${unreferenced.join(", ")}`;
	if (STRICT_ASSETS) errors.push(msg);
	else warnings.push(msg);
}

for (const w of warnings) console.warn(w);
if (errors.length) {
	console.error(`\nLint failed (${errors.length}):`);
	for (const e of errors) console.error(`  ${e}`);
	process.exit(1);
}
console.log(`[ok] lint-repo passed (${warnings.length} warnings)`);
