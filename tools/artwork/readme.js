// PNG images for README.md: node tools/artwork/readme.js (needs Playwright with Chromium).
const fs = require("fs"), path = require("path");
const { chromium } = require("playwright");
const patches = require("./patches");

const out = path.resolve(__dirname, "../../Documentation/images");
const asImage = (svg) => `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`;
const logo = (name) => asImage(fs.readFileSync(path.join(__dirname, name + ".svg"), "utf8"));
const font = "font-family:'DejaVu Sans',Arial,sans-serif";

const banner = `<div style="width:1280px;height:400px;display:flex;align-items:center;justify-content:center;gap:56px;
  background:linear-gradient(160deg,#0b2618,#17492b 60%,#2f7d32);color:#fff;${font}">
  <img src="${logo("logo_spray")}" width="250" style="border-radius:28px;box-shadow:0 12px 40px #0008">
  <div style="text-align:center"><div style="font-size:62px;font-weight:700;letter-spacing:-1px">AgriSystems</div>
  <div style="height:5px;width:120px;margin:18px auto;background:#ffb02e;border-radius:3px"></div>
  <div style="font-size:24px;line-height:1.5;color:#dcefdc">Spray &amp; Hygiene<br>Farm Biosecurity</div>
  <div style="font-size:17px;margin-top:16px;color:#a9cfae">Farming Simulator 25</div></div>
  <img src="${logo("logo_biosecurity")}" width="250" style="border-radius:28px;box-shadow:0 12px 40px #0008"></div>`;
const dirt = `<div style="width:1280px;height:250px;display:flex;align-items:center;justify-content:space-around;background:#8a8a80;border-radius:0">
  ${["manure1", "mud3", "straw2", "puddle1"].map((name) => `<img width="240" src="${asImage(patches.find((p) => p[0] === name)[1]())}">`).join("")}</div>`;
const square = (name) => `<img src="${logo(name)}" width="256" height="256" style="display:block">`;

(async () => {
  const browser = await chromium.launch();
  for (const [name, width, height, html] of [
    ["banner", 1280, 400, banner], ["dirt_textures", 1280, 250, dirt],
    ["logo_spray", 256, 256, square("logo_spray")], ["logo_biosecurity", 256, 256, square("logo_biosecurity")],
  ]) {
    const page = await browser.newPage({ viewport: { width, height } });
    await page.setContent(`<style>body{margin:0}</style>${html}`, { waitUntil: "load" });
    await page.screenshot({ path: path.join(out, name + ".png") });
  }
  await browser.close();
})();
