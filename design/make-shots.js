// Renders the README screenshots from design/sable-mockup.html with headless Chrome.
// Usage: node design/make-shots.js  ->  docs/assets/{hero,window,palette,overlays,components}.png

const fs = require("fs");
const os = require("os");
const path = require("path");
const { spawnSync } = require("child_process");

const root = path.resolve(__dirname, "..");
const mockupPath = path.join(__dirname, "sable-mockup.html");
const outDir = path.join(root, "docs", "assets");
const tmpDir = path.join(os.tmpdir(), "sable-shots");

const CHROME_CANDIDATES = [
	process.env.CHROME_PATH,
	"C:/Program Files/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
	"C:/Program Files/Microsoft/Edge/Application/msedge.exe",
];

function findChrome() {
	for (const candidate of CHROME_CANDIDATES) {
		if (candidate && fs.existsSync(candidate)) {
			return candidate;
		}
	}
	throw new Error("Chrome or Edge not found; set CHROME_PATH.");
}

const source = fs.readFileSync(mockupPath, "utf8");
const css = source.match(/<style>([\s\S]*?)<\/style>/)[1];

function balancedDiv(html, start) {
	let depth = 0;
	const re = /<div\b|<\/div>/g;
	re.lastIndex = start;
	let match;
	while ((match = re.exec(html))) {
		if (match[0] === "</div>") {
			depth -= 1;
			if (depth === 0) {
				return html.slice(start, re.lastIndex);
			}
		} else {
			depth += 1;
		}
	}
	throw new Error("Unbalanced <div> at offset " + start);
}

function sceneWindow(fromIndex) {
	const start = source.indexOf('<div class="win">', fromIndex);
	if (start < 0) {
		throw new Error("Scene window not found at " + fromIndex);
	}
	return balancedDiv(source, start).replace(/v1\.0\.0/g, "v1.2.0");
}

const defaultWin = sceneWindow(source.indexOf("<!-- default -->"));
const paletteWin = sceneWindow(source.indexOf("<!-- palette -->"));
const state3 = source.indexOf("STATE 3");
const overlaysWin = sceneWindow(state3);
const sheetStart = source.indexOf('<div class="sheet">', state3);
const sheet = balancedDiv(source, sheetStart);

const BG =
	"radial-gradient(620px 420px at 16% 0%, rgba(255,138,61,.10), transparent 62%)," +
	"radial-gradient(560px 420px at 100% 100%, rgba(90,120,255,.07), transparent 62%)," +
	"#07080A";

const COMMON_BODY =
	"html,body{margin:0;padding:0;overflow:hidden;background:#07080A}" +
	"body.shot{padding:0;background:" + BG + "}";

function page(extraCss, body, script) {
	return (
		'<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Sable shot</title><style>' +
		css +
		"</style><style>" +
		COMMON_BODY +
		extraCss +
		"</style></head><body class=\"shot\">" +
		body +
		(script ? "<script>" + script + "</script>" : "") +
		"</body></html>"
	);
}

// ── scene pages ────────────────────────────────────────────────────────────────

const SCENE_CSS =
	"body.shot{width:816px;height:576px}" +
	".stage{width:816px;height:576px;display:flex;align-items:center;justify-content:center}" +
	".stage .win{flex:0 0 auto;box-shadow:0 50px 90px -30px rgba(0,0,0,.95),0 0 0 1px rgba(255,255,255,.05),0 0 90px -38px rgba(255,138,61,.4)}";

function scenePage(winMarkup) {
	return page(SCENE_CSS, '<div class="stage">' + winMarkup + "</div>");
}

// ── component sheet ────────────────────────────────────────────────────────────

const SHEET_W = 1152;
const sheetHtml = page(
	"body.shot{width:" + SHEET_W + "px}" +
		".stage{padding:40px;box-sizing:border-box;width:" + SHEET_W + "px}" +
		".sheet{grid-template-columns:repeat(3,1fr);gap:18px}" +
		".card{box-shadow:0 24px 50px -34px rgba(0,0,0,.9)}" +
		".sheet .card{background:linear-gradient(180deg,rgba(21,23,28,.92),rgba(13,14,17,.92))}",
	'<div class="stage">' + sheet + "</div>",
	'document.documentElement.setAttribute("data-h", String(Math.ceil(document.querySelector(".stage").getBoundingClientRect().height)));'
);

// ── hero ───────────────────────────────────────────────────────────────────────

const markSvg =
	'<svg width="22" height="22" viewBox="0 0 24 24" fill="none">' +
	'<path d="M12 3.2 20.4 12 12 20.8 3.6 12Z" stroke="#20100A" stroke-width="1.7" stroke-linejoin="round"/>' +
	'<path d="M12 8.2 15.8 12 12 15.8 8.2 12Z" fill="#20100A"/></svg>';

const HERO_CSS =
	"body.shot{width:1400px;height:800px}" +
	".hero{position:relative;width:1400px;height:800px;overflow:hidden;color:var(--text);font-family:var(--font)}" +
	".hero .grid{position:absolute;inset:0;background-image:linear-gradient(rgba(255,255,255,.03) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,.03) 1px,transparent 1px);background-size:44px 44px;-webkit-mask-image:radial-gradient(ellipse 92% 82% at 52% 42%,#000 26%,transparent 80%);mask-image:radial-gradient(ellipse 92% 82% at 52% 42%,#000 26%,transparent 80%)}" +
	".hero .glow-a{position:absolute;left:540px;top:20px;width:960px;height:760px;background:radial-gradient(closest-side,rgba(255,138,61,.22),rgba(255,138,61,.06) 52%,transparent 76%)}" +
	".hero .glow-b{position:absolute;left:-160px;top:430px;width:700px;height:560px;background:radial-gradient(closest-side,rgba(108,140,255,.12),transparent 70%)}" +
	".hero .vignette{position:absolute;inset:0;background:radial-gradient(ellipse at 50% 46%,transparent 58%,rgba(0,0,0,.55))}" +
	".hero .copy{position:absolute;left:76px;top:62px;width:560px;z-index:6}" +
	".hero .brand{display:flex;align-items:center;gap:14px}" +
	".hero .mark.big{width:46px;height:46px;border-radius:12px;box-shadow:0 10px 28px -8px rgba(255,138,61,.65),inset 0 1px 0 rgba(255,255,255,.35)}" +
	".hero .name{font-size:34px;font-weight:650;letter-spacing:.05em;line-height:1}" +
	".hero .kick{margin-top:7px;font-size:10.5px;font-weight:550;letter-spacing:.24em;color:var(--text-3)}" +
	".hero h1{margin:78px 0 0;font-size:64px;line-height:1.045;font-weight:650;letter-spacing:-.032em;color:var(--text)}" +
	".hero h1 .grad{background:linear-gradient(93deg,#FFD3A6 0%,#FFB86B 34%,#FF8A3D 72%,#F0761F 100%);-webkit-background-clip:text;background-clip:text;color:transparent}" +
	".hero p{margin:26px 0 0;max-width:478px;font-size:17px;line-height:1.62;color:#A7ADB8;letter-spacing:.002em}" +
	".hero .chips{margin-top:32px;display:flex;flex-wrap:wrap;gap:8px}" +
	".hero .chip{font-size:12.5px;letter-spacing:.02em;color:var(--text-2);border:1px solid rgba(255,255,255,.085);background:rgba(255,255,255,.028);padding:7px 13px;border-radius:999px;white-space:nowrap}" +
	".hero .chip.on{color:#FFB86B;border-color:rgba(255,138,61,.34);background:rgba(255,138,61,.09);font-family:var(--mono);letter-spacing:.01em}" +
	".hero .keys{margin-top:58px;display:flex;flex-direction:column;gap:11px}" +
	".hero .k{display:flex;align-items:center;gap:11px;font-size:13px;color:var(--text-2)}" +
	".hero .k .kbd{font-size:11px;padding:4px 9px;color:var(--text);background:#14161A;border:1px solid rgba(255,255,255,.09);border-bottom-color:rgba(0,0,0,.65);border-radius:5px;letter-spacing:.02em}" +
	".hero .foot{position:absolute;left:76px;bottom:32px;font-size:11.5px;letter-spacing:.05em;color:#565C66;z-index:6}" +
	".hero .foot b{color:#8A919C;font-weight:550}" +
	".hero .win-layer{position:absolute;transform-origin:top left;z-index:3}" +
	".hero .win-layer.back{left:636px;top:102px;transform:scale(.98)}" +
	".hero .win-layer.front{left:752px;top:386px;transform:scale(.84);z-index:4}" +
	".hero .win-layer .win{box-shadow:0 70px 120px -36px rgba(0,0,0,.96),0 0 0 1px rgba(255,255,255,.055),0 0 100px -40px rgba(255,138,61,.5)}" +
	".hero .win-layer.front .win{box-shadow:0 60px 100px -30px rgba(0,0,0,.98),0 0 0 1px rgba(255,255,255,.07),0 0 120px -38px rgba(255,138,61,.55)}";

const heroBody =
	'<div class="hero">' +
	'<div class="grid"></div><div class="glow-a"></div><div class="glow-b"></div>' +
	'<div class="copy">' +
	'<div class="brand"><div class="mark big">' + markSvg + "</div>" +
	'<div><div class="name">SABLE</div><div class="kick">ROBLOX UI LIBRARY · LUAU</div></div></div>' +
	"<h1>Graphite surfaces.<br><span class=\"grad\">One amber signal.</span></h1>" +
	"<p>Flat hairline-divided rows, ten interactive elements and a keyboard-first command palette — wrapped in one drop-in Luau file.</p>" +
	'<div class="chips"><span class="chip on">v1.2.0</span><span class="chip">31 modules · 341 KB</span><span class="chip">10 elements</span><span class="chip">Touch-ready</span></div>' +
	'<div class="keys">' +
	'<div class="k"><span class="kbd">Ctrl K</span>Command palette</div>' +
	'<div class="k"><span class="kbd">Ctrl 1–9</span>Jump between tabs</div>' +
	'<div class="k"><span class="kbd">Right-click</span>Element menu · reset · copy flag · reveal</div>' +
	"</div></div>" +
	'<div class="win-layer back">' + defaultWin + "</div>" +
	'<div class="win-layer front">' + paletteWin + "</div>" +
	'<div class="vignette"></div>' +
	'<div class="foot"><b>Sable v1.2.0</b> · single-file bundle · loadstring-ready</div>' +
	"</div>";

const heroHtml = page(HERO_CSS, heroBody);

// ── render ─────────────────────────────────────────────────────────────────────

const chrome = findChrome();
fs.mkdirSync(outDir, { recursive: true });
fs.mkdirSync(tmpDir, { recursive: true });

function runChrome(args) {
	const res = spawnSync(chrome, args, { encoding: "utf8", timeout: 60000 });
	if (res.error) {
		throw res.error;
	}
	return (res.stdout || "") + (res.stderr || "");
}

function toUrl(file) {
	return "file:///" + file.replace(/\\/g, "/");
}

function shoot(name, html, width, height, dsf) {
	const htmlPath = path.join(tmpDir, name + ".html");
	const pngPath = path.join(outDir, name + ".png");
	fs.writeFileSync(htmlPath, html, "utf8");
	runChrome([
		"--headless=new",
		"--disable-gpu",
		"--hide-scrollbars",
		"--no-first-run",
		"--disable-extensions",
		"--force-device-scale-factor=" + dsf,
		"--window-size=" + width + "," + height,
		"--virtual-time-budget=1500",
		"--screenshot=" + pngPath,
		toUrl(htmlPath),
	]);
	if (!fs.existsSync(pngPath)) {
		throw new Error("Screenshot failed: " + pngPath);
	}
	return pngPath;
}

function measure(html) {
	const htmlPath = path.join(tmpDir, "measure.html");
	fs.writeFileSync(htmlPath, html, "utf8");
	const dom = runChrome([
		"--headless=new",
		"--disable-gpu",
		"--virtual-time-budget=800",
		"--dump-dom",
		toUrl(htmlPath),
	]);
	const match = dom.match(/data-h="(\d+)"/);
	if (!match) {
		throw new Error("Could not measure sheet height");
	}
	return parseInt(match[1], 10);
}

const results = [];
results.push(shoot("hero", heroHtml, 1400, 800, 1.5));
results.push(shoot("window", scenePage(defaultWin), 816, 576, 1.5));
results.push(shoot("palette", scenePage(paletteWin), 816, 576, 1.5));
results.push(shoot("overlays", scenePage(overlaysWin), 816, 576, 1.5));
const sheetH = measure(sheetHtml);
results.push(shoot("components", sheetHtml, SHEET_W, sheetH, 1.5));

for (const file of results) {
	const kb = (fs.statSync(file).size / 1024).toFixed(1);
	console.log("wrote " + path.relative(root, file) + " · " + kb + " KB");
}
console.log("components height: " + sheetH + "px");
