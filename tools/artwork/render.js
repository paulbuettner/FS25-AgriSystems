// Renders the SVG sources to the DDS files used by the mods.
// Needs Playwright with Chromium and ImageMagick: node tools/artwork/render.js
const fs = require("fs"), os = require("os"), path = require("path");
const { execFileSync } = require("child_process");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "../..");
const JOBS = [
  ["logo_spray", 512, 512, "dxt1", "Spray_Hygiene/icon_FS25_AgriSystems_SprayHygiene.dds"],
  ["logo_biosecurity", 512, 512, "dxt1", "Farm_Biosecurity/icon_FS25_AgriSystems_FarmBiosecurity.dds"],
  ["menu_spray", 512, 256, "dxt5", "Spray_Hygiene/gui/menuIcons.dds"],
  ["menu_biosecurity", 512, 256, "dxt5", "Farm_Biosecurity/gui/menuIcons.dds"],
];

(async () => {
  const out = process.argv[2] || fs.mkdtempSync(path.join(os.tmpdir(), "agrisystems-"));
  const browser = await chromium.launch();
  for (const [name, width, height, compression, target] of JOBS) {
    const page = await browser.newPage({ viewport: { width, height } });
    const svg = fs.readFileSync(path.join(__dirname, name + ".svg"), "utf8");
    await page.setContent(`<style>body{margin:0}svg{display:block;width:${width}px;height:${height}px}</style>${svg}`);
    const png = path.join(out, name + ".png");
    await page.screenshot({ path: png, omitBackground: true });
    // Transparent pixels must be white, otherwise filtered edges turn dark.
    const fix = compression === "dxt5" ? ["-channel", "RGB", "-evaluate", "set", "100%", "+channel"] : ["-alpha", "off"];
    execFileSync("convert", [png, ...fix, "-define", `dds:compression=${compression}`,
      ...(compression === "dxt1" ? ["-define", "dds:mipmaps=0"] : []), // small menu symbols need mipmaps
      "-define", "dds:cluster-fit=true", path.join(root, target)]);
  }
  await browser.close();
})();
