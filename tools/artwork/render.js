// Renders the SVG sources to the DDS files used by the mods.
// The logos set their lettering in the font Inter (OFL), it must be installed.
// Needs Playwright with Chromium and ImageMagick: node tools/artwork/render.js [output folder] [name]
const fs = require("fs"), os = require("os"), path = require("path");
const { execFileSync } = require("child_process");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "../..");
const JOBS = [
  ["logo_spray", 512, 512, "dxt1", "Spray_Hygiene/icon_FS25_AgriSystems_SprayHygiene.dds"],
  ["logo_biosecurity", 512, 512, "dxt1", "Farm_Biosecurity/icon_FS25_AgriSystems_FarmBiosecurity.dds"],
  ["menu_spray", 256, 128, "dxt5", "Spray_Hygiene/gui/menuIcons.dds"],
  ["menu_biosecurity", 256, 128, "dxt5", "Farm_Biosecurity/gui/menuIcons.dds"],
  ...require("./patches").map(([name, draw]) => [name, 512, 512, "color", `Farm_Biosecurity/Assets/${name}.dds`, draw]),
];

(async () => {
  const out = process.argv[2] || fs.mkdtempSync(path.join(os.tmpdir(), "agrisystems-"));
  const browser = await chromium.launch();
  for (const [name, width, height, kind, target, draw] of JOBS) {
    if (process.argv[3] && process.argv[3] !== name) continue;
    // "color" keeps color and alpha and has mipmaps, because it is seen in the world.
    const compression = kind === "color" ? "dxt5" : kind;
    const page = await browser.newPage({ viewport: { width, height } });
    const svg = draw ? draw() : fs.readFileSync(path.join(__dirname, name + ".svg"), "utf8");
    await page.setContent(`<style>body{margin:0}svg{display:block;width:${width}px;height:${height}px}</style>${svg}`);
    const png = path.join(out, name + ".png");
    await page.screenshot({ path: png, omitBackground: true });
    // Transparent pixels must be white, otherwise filtered edges turn dark.
    const fix = kind === "color" ? [] : compression === "dxt5" ? ["-channel", "RGB", "-evaluate", "set", "100%", "+channel"] : ["-alpha", "off"];
    execFileSync("convert", [png, ...fix, "-define", `dds:compression=${compression}`,
      "-define", `dds:mipmaps=${kind === "color" ? 9 : 0}`,
      "-define", "dds:cluster-fit=true", path.join(root, target)]);
  }
  await browser.close();
})();
