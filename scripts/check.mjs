import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { execFileSync } from "node:child_process";

const ROOT = path.resolve(import.meta.dirname, "..");
const IS_WIN = process.platform === "win32";
const EXT = IS_WIN ? ".exe" : "";

function resolveTool(name) {
	const binName = `${name}${EXT}`;
	const candidates = [
		path.join(ROOT, ".tools", "bin", binName),
		path.join(os.homedir(), ".rokit", "bin", binName),
		path.join(os.homedir(), ".aftman", "bin", binName),
	];
	for (const c of candidates) {
		if (fs.existsSync(c)) return c;
	}
	return name;
}

const checks = [
	{ name: "build-luau --check", cmd: process.execPath, args: ["scripts/build-luau.mjs", "--check"] },
	{ name: "build-docs --check", cmd: process.execPath, args: ["scripts/build-docs.mjs", "--check"] },
	{ name: "lint-repo", cmd: process.execPath, args: ["scripts/lint-repo.mjs"] },
	{ name: "stylua --check", cmd: resolveTool("stylua"), args: ["--check", "src/lunar", "examples", "tests"] },
	{ name: "selene", cmd: resolveTool("selene"), args: ["src/init.luau", "src/lunar/core/pure.luau", "examples", "tests"] },
	{ name: "luau-analyze", cmd: resolveTool("luau-analyze"), args: ["--mode=strict", "src/lunar/core/pure.luau"] },
	{ name: "lune test", cmd: resolveTool("lune"), args: ["run", "tests/run.luau"] },
];

let failed = 0;
for (const check of checks) {
	try {
		execFileSync(check.cmd, check.args, { cwd: ROOT, stdio: "inherit" });
		console.log(`[PASS] ${check.name}`);
	} catch {
		failed += 1;
		console.error(`[FAIL] ${check.name}`);
	}
}

if (failed > 0) {
	console.error(`\nCheck suite failed (${failed}/${checks.length} steps failed).`);
	process.exit(1);
}
console.log(`\nAll ${checks.length} deterministic checks passed.`);
