// Dirt patches for barn floors: every kind in several variants, drawn from noise.
// The order must match the shapes in Farm_Biosecurity/Assets/dirtPatches.i3d.
const KINDS = {
  manure: { base: "#3b2a16", dark: ".05 .032 .012", grain: ".05 .08", straw: 0.6, blobs: 6, size: 118, scale: 140, blur: 4, alpha: 0.97 },
  mud: { base: "#4d3c28", dark: ".13 .09 .05", grain: ".018 .024", straw: 0, blobs: 9, size: 92, scale: 170, blur: 10, alpha: 0.88 },
  straw: { base: "#6d5628", dark: ".2 .14 .05", grain: ".03 .09", straw: 1, blobs: 12, size: 78, scale: 210, blur: 3, alpha: 0.72 },
  puddle: { base: "#241c12", dark: ".03 .024 .015", grain: ".008 .011", straw: 0.12, blobs: 4, size: 112, scale: 80, blur: 3, alpha: 0.9 },
};
const VARIANTS = 3;

function createRandom(seed) {
  let state = seed * 7919 + 13;
  return () => (state = (state * 48271) % 2147483647) / 2147483647;
}

function draw(kind, variant) {
  const k = KINDS[kind], seed = Object.keys(KINDS).indexOf(kind) * 10 + variant + 1;
  const random = createRandom(seed);
  let blobs = `<circle cx="256" cy="256" r="${k.size}"/>`;
  for (let i = 0; i < k.blobs; i++) {
    const angle = random() * Math.PI * 2, distance = k.size * (0.55 + random() * 0.75), r = k.size * (0.15 + random() * 0.45);
    blobs += `<ellipse cx="${256 + Math.cos(angle) * distance}" cy="${256 + Math.sin(angle) * distance}" rx="${r}" ry="${r * (0.6 + random() * 0.6)}"/>`;
  }
  // Fine splashes around the patch.
  for (let i = 0; i < 26; i++) {
    const angle = random() * Math.PI * 2, distance = k.size * 1.2 + random() * 70;
    blobs += `<circle cx="${256 + Math.cos(angle) * distance}" cy="${256 + Math.sin(angle) * distance}" r="${2 + random() * 6}"/>`;
  }
  const colors = ["#a88a4c", "#8d713a", "#c2a566", "#6f5829"];
  let stalks = "";
  for (let i = 0; i < 520 * k.straw; i++) {
    const angle = random() * Math.PI * 2, distance = Math.sqrt(random()) * k.size * 1.75, turn = random() * Math.PI, length = 9 + random() * 26;
    const x = 256 + Math.cos(angle) * distance, y = 256 + Math.sin(angle) * distance;
    stalks += `<path d="M${x} ${y}l${Math.cos(turn) * length} ${Math.sin(turn) * length}" stroke="${colors[i % 4]}" stroke-width="${1.2 + random() * 1.6}" stroke-opacity="${0.45 + random() * 0.5}"/>`;
  }
  // Wet edges of a puddle are lighter than its middle.
  const middle = kind === "puddle" ? `<circle cx="256" cy="256" r="${k.size * 1.3}" fill="#0c0a07" fill-opacity=".6" filter="url(#soft)"/>` : "";
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
<filter id="edge" x="-50%" y="-50%" width="200%" height="200%"><feTurbulence type="fractalNoise" baseFrequency=".014" numOctaves="5" seed="${seed}"/><feDisplacementMap in="SourceGraphic" scale="${k.scale}" xChannelSelector="R" yChannelSelector="G"/><feGaussianBlur stdDeviation="${k.blur}"/></filter>
<filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="34"/></filter>
<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="${k.grain}" numOctaves="5" seed="${seed + 50}"/><feColorMatrix values="${k.dark.split(" ").map((v) => "0 0 0 0 " + v).join(" ")} 2.6 0 0 0 -.9"/></filter>
<mask id="shape"><g filter="url(#edge)" fill="#fff" fill-opacity="${k.alpha}">${blobs}</g></mask>
<g mask="url(#shape)"><rect width="512" height="512" fill="${k.base}"/>${middle}<rect width="512" height="512" filter="url(#grain)"/></g>
<g fill="none" stroke-linecap="round">${stalks}</g></svg>`;
}

const list = [];
for (const kind of Object.keys(KINDS)) for (let v = 1; v <= VARIANTS; v++) list.push([`${kind}${v}`, () => draw(kind, v - 1)]);
module.exports = list;
