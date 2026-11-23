// Renders art/goblin-coin.svg into the files the addon and CurseForge need:
//   DontBeFooled/Media/Logo.tga        64x64, used in game (WoW reads TGA, not PNG)
//   art/export/logo-400.png            CurseForge project avatar
//   art/export/logo-1024.png           large copy for other uses
// Usage: node tools/export-art.js
const fs = require("fs");
const path = require("path");
const { Resvg } = require("@resvg/resvg-js");

const root = path.join(__dirname, "..");
const svg = fs.readFileSync(path.join(root, "art", "goblin-coin.svg"));

function render(size) {
  return new Resvg(svg, { fitTo: { mode: "width", value: size } }).render();
}

// Uncompressed 32-bit TGA, top-left origin. resvg pixels are premultiplied RGBA; TGA wants straight BGRA.
function tga(image) {
  const { width, height, pixels } = image;
  const header = Buffer.alloc(18);
  header[2] = 2; // uncompressed true-color
  header.writeUInt16LE(width, 12);
  header.writeUInt16LE(height, 14);
  header[16] = 32;
  header[17] = 0x28; // 8 alpha bits, top-left origin
  const body = Buffer.alloc(width * height * 4);
  for (let i = 0; i < width * height * 4; i += 4) {
    const a = pixels[i + 3];
    const un = (c) => (a === 0 ? 0 : Math.min(255, Math.round((c * 255) / a)));
    body[i] = un(pixels[i + 2]);
    body[i + 1] = un(pixels[i + 1]);
    body[i + 2] = un(pixels[i]);
    body[i + 3] = a;
  }
  return Buffer.concat([header, body]);
}

const out = path.join(root, "art", "export");
fs.mkdirSync(out, { recursive: true });
fs.mkdirSync(path.join(root, "DontBeFooled", "Media"), { recursive: true });
for (const size of [400, 1024]) fs.writeFileSync(path.join(out, `logo-${size}.png`), render(size).asPng());
fs.writeFileSync(path.join(out, "logo-64.png"), render(64).asPng());
fs.writeFileSync(path.join(root, "DontBeFooled", "Media", "Logo.tga"), tga(render(64)));
console.log("exported");
