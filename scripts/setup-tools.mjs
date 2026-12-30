import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { execFileSync } from "node:child_process";

const ROOT = path.resolve(import.meta.dirname, "..");
const TOOLS_DIR = path.join(ROOT, ".tools", "bin");
const IS_WIN = process.platform === "win32";
const EXT = IS_WIN ? ".exe" : "";

const TOOLS = [
	{
		name: "lune",
		repo: "lune-org/lune",
		tag: "v0.11.2",
		asset: () => {
			if (IS_WIN) return "lune-0.11.2-windows-x86_64.zip";
			if (process.platform === "darwin")
				return process.arch === "arm64" ? "lune-0.11.2-macos-aarch64.zip" : "lune-0.11.2-macos-x86_64.zip";
			return process.arch === "arm64" ? "lune-0.11.2-linux-aarch64.zip" : "lune-0.11.2-linux-x86_64.zip";
		},
		binaries: [`lune${EXT}`],
	},
	{
		name: "stylua",
		repo: "JohnnyMorganz/StyLua",
		tag: "v2.7.0",
		asset: () => {
			if (IS_WIN) return "stylua-windows-x86_64.zip";
			if (process.platform === "darwin")
				return process.arch === "arm64" ? "stylua-macos-aarch64.zip" : "stylua-macos-x86_64.zip";
			return process.arch === "arm64" ? "stylua-linux-aarch64.zip" : "stylua-linux-x86_64.zip";
		},
		binaries: [`stylua${EXT}`],
	},
	{
		name: "selene",
		repo: "Kampfkarren/selene",
		tag: "0.33.0",
		asset: () => {
			if (IS_WIN) return "selene-0.33.0-windows.zip";
			if (process.platform === "darwin")
				return process.arch === "arm64" ? "selene-0.33.0-macos-aarch64.zip" : "selene-0.33.0-macos-x86_64.zip";
			return process.arch === "arm64" ? "selene-0.33.0-linux-aarch64.zip" : "selene-0.33.0-linux-x86_64.zip";
		},
		binaries: [`selene${EXT}`],
	},
	{
		name: "luau-analyze",
		repo: "luau-lang/luau",
		tag: "0.751",
		asset: () => {
			if (IS_WIN) return "luau-windows.zip";
			if (process.platform === "darwin") return "luau-macos.zip";
			return "luau-ubuntu.zip";
		},
		binaries: [`luau-analyze${EXT}`, `luau${EXT}`],
	},
];

function findExisting(binName) {
	const candidates = [
		path.join(TOOLS_DIR, binName),
		path.join(os.homedir(), ".rokit", "bin", binName),
		path.join(os.homedir(), ".aftman", "bin", binName),
	];
	for (const candidate of candidates) {
		if (fs.existsSync(candidate)) return candidate;
	}
	try {
		const cmd = IS_WIN ? "where.exe" : "which";
		const out = execFileSync(cmd, [binName], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim();
		if (out) return out.split(/\r?\n/)[0];
	} catch {
		return null;
	}
	return null;
}

function extractZip(zipPath, destDir) {
	fs.mkdirSync(destDir, { recursive: true });
	if (IS_WIN) {
		execFileSync(
			"powershell.exe",
			[
				"-NoProfile",
				"-NonInteractive",
				"-Command",
				`Expand-Archive -LiteralPath '${zipPath.replaceAll("'", "''")}' -DestinationPath '${destDir.replaceAll("'", "''")}' -Force`,
			],
			{ stdio: "inherit" }
		);
	} else {
		execFileSync("unzip", ["-o", zipPath, "-d", destDir], { stdio: "inherit" });
	}
}

async function downloadFile(url, outPath) {
	const res = await fetch(url, {
		headers: { "User-Agent": "lunar-setup-tools" },
		redirect: "follow",
	});
	if (!res.ok) {
		throw new Error(`HTTP ${res.status} for ${url}`);
	}
	const buf = Buffer.from(await res.arrayBuffer());
	fs.writeFileSync(outPath, buf);
}

function findFileRecursive(dir, fileName) {
	for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
		const full = path.join(dir, entry.name);
		if (entry.isDirectory()) {
			const nested = findFileRecursive(full, fileName);
			if (nested) return nested;
		} else if (entry.name.toLowerCase() === fileName.toLowerCase()) {
			return full;
		}
	}
	return null;
}

async function main() {
	fs.mkdirSync(TOOLS_DIR, { recursive: true });
	const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "lunar-tools-"));
	try {
		for (const tool of TOOLS) {
			const existing = findExisting(`${tool.name}${EXT}`);
			if (existing) {
				console.log(`[ok] ${tool.name}: ${existing}`);
				continue;
			}
			const asset = tool.asset();
			const url = `https://github.com/${tool.repo}/releases/download/${tool.tag}/${asset}`;
			const zipPath = path.join(tmpDir, asset);
			const extractDir = path.join(tmpDir, tool.name);
			console.log(`[dl] ${tool.name} (${tool.tag}) <- ${url}`);
			await downloadFile(url, zipPath);
			extractZip(zipPath, extractDir);
			for (const binName of tool.binaries) {
				const found = findFileRecursive(extractDir, binName);
				if (!found) {
					if (binName === tool.binaries[0]) {
						throw new Error(`Binary ${binName} not found inside ${asset}`);
					}
					continue;
				}
				const target = path.join(TOOLS_DIR, binName);
				fs.copyFileSync(found, target);
				if (!IS_WIN) fs.chmodSync(target, 0o755);
				console.log(`[installed] ${binName} -> ${path.relative(ROOT, target)}`);
			}
		}
	} finally {
		fs.rmSync(tmpDir, { recursive: true, force: true });
	}
}

main().catch((err) => {
	console.error(err.message || err);
	process.exit(1);
});
