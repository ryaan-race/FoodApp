// Draws the Play Store pictures from real app screens.
// 1. Copy store/app_screens.dart.txt to app/test/shots_test.dart, run
//    `flutter test --update-goldens test/shots_test.dart`, then delete the copy.
// 2. node store/render.js /tmp/shots <output folder>
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const [, , SHOTS, OUT] = process.argv;
const brand = path.join(__dirname, '../brand');
const fonts = path.join(__dirname, '../app/assets/fonts');
const data = (file, type) => `data:${type};base64,${fs.readFileSync(file).toString('base64')}`;
const GREEN = '#0f2019', YELLOW = '#f7b91c', CREAM = '#fffdf4';

const css = `
  @font-face { font-family: Head; src: url(${data(path.join(fonts, 'AnekLatinCondensed-ExtraBold.ttf'), 'font/ttf')}); }
  @font-face { font-family: Body; src: url(${data(path.join(fonts, 'AnekLatin-Medium.ttf'), 'font/ttf')}); }
  * { margin: 0; box-sizing: border-box; }
  body { width: 100vw; height: 100vh; overflow: hidden; }`;

const screens = [
  ['1menu', 'home', 'Home food,<br>cooked today', true],
  ['2list', 'menu', 'Veg and non-veg,<br>one tap apart', true],
  ['3cart', 'cart', 'See your bill<br>before you order', true],
  ['5detail', 'follow', 'Follow your food<br>from the stove', false],
  ['7checkout', 'checkout', 'Delivery or pickup,<br>cash or UPI', false],
  ['4orders', 'orders', 'All your orders<br>in one place', false],
];

const poster = (w, shot, title, dark, share = 0.7) => `<style>${css}
  body { background: ${dark ? GREEN : YELLOW}; color: ${dark ? CREAM : GREEN}; text-align: center; padding-top: ${w * 0.075}px; }
  h1 { font: ${w * 0.105}px/1 Head; }
  img { display: block; width: ${w * share}px; margin: ${w * 0.075}px auto 0; border-radius: ${w * 0.05}px; border: ${w * 0.011}px solid ${dark ? '#33473f' : GREEN}; }
</style><h1>${title}</h1><img src="${data(path.join(SHOTS, shot), 'image/png')}">`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const save = async (width, height, html, file) => {
    await page.setViewportSize({ width, height });
    await page.setContent(html);
    await page.evaluate(() => document.fonts.ready);
    await page.screenshot({ path: path.join(OUT, file) });
  };
  for (const [i, [shot, name, title, tablet]] of screens.entries()) {
    await save(1080, 1920, poster(1080, `390-${shot}.png`, title, i % 2 === 0), `phone-${i + 1}-${name}.png`);
    if (tablet) await save(1600, 2560, poster(1600, `820-${shot}.png`, title, i % 2 === 0, 0.86), `tablet-${i + 1}-${name}.png`);
  }
  const fill = '<style>body{margin:0}svg{display:block;width:100vw;height:100vh}</style>';
  await save(512, 512, fill + fs.readFileSync(path.join(brand, 'icon-square.svg'), 'utf8'), 'app-icon-512.png');
  const dish = (f, size, right, top) => `<img src="${data(path.join(__dirname, `../app/assets/food/${f}.webp`), 'image/webp')}" style="position:absolute;width:${size}px;right:${right}px;top:${top}px">`;
  await save(1024, 500, `<style>${css} body{background:${GREEN};position:relative} svg{position:absolute;left:64px;top:150px;height:200px}</style>${dish('thali_big', 460, -56, 20)}${fs.readFileSync(path.join(brand, 'logo-on-dark.svg'), 'utf8')}`, 'feature-graphic-1024x500.png');
  await browser.close();
})();
