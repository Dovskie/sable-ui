// Parses every .lua file given (or found recursively in directories) with luaparse in Lua 5.1 mode.
// Usage: node check.js <file-or-dir>...

const fs = require("fs");
const path = require("path");
const luaparse = require("luaparse");

function collect(target, out) {
	const stat = fs.statSync(target);
	if (stat.isDirectory()) {
		for (const name of fs.readdirSync(target)) {
			collect(path.join(target, name), out);
		}
	} else if (target.toLowerCase().endsWith(".lua")) {
		out.push(target);
	}
}

const targets = process.argv.slice(2);
if (targets.length === 0) {
	console.error("usage: node check.js <file-or-dir>...");
	process.exit(2);
}

const files = [];
for (const target of targets) {
	collect(path.resolve(target), files);
}
files.sort();

let failed = 0;
for (const file of files) {
	const src = fs.readFileSync(file, "utf8").replace(/^\uFEFF/, "");
	try {
		luaparse.parse(src, { luaVersion: "5.1", locations: true, comments: false });
		console.log("ok   " + path.relative(process.cwd(), file) + " (" + src.split("\n").length + " lines)");
	} catch (err) {
		failed++;
		console.log("FAIL " + path.relative(process.cwd(), file) + ": " + err.message);
	}
}

console.log("");
console.log((files.length - failed) + "/" + files.length + " files parsed as Lua 5.1");
process.exit(failed ? 1 : 0);
