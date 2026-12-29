// Generates Google Play store assets into /mnt/project-files/store/
// - 7 phone screenshots (1080x1920, exact 9:16)
// - 3 tablet screenshots (1600x2560)
// - app icon (512x512) + feature graphic (1024x500)
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const MOCK = '/mnt/project-files/mockups';
const OUT = '/mnt/project-files/store';
fs.mkdirSync(OUT, { recursive: true });
const b64 = (f) => 'data:image/png;base64,' + fs.readFileSync(path.join(MOCK, f)).toString('base64');

const ORANGE = '#FF5200', ORANGED = '#A83A14', GREEN = '#1BA672';
const bgO = `linear-gradient(160deg,${ORANGE},${ORANGED})`;
const bgG = `linear-gradient(160deg,${GREEN},#0f6f4b)`;

// marketing canvas: W x H, phone image width PW, caption scale CS
function canvas(W, H, PW, CS, caption, sub, img, bg) {
  return `<!doctype html><html><head><meta charset="utf-8"><style>
    *{margin:0;box-sizing:border-box;font-family:-apple-system,Segoe UI,Roboto,sans-serif}
    .c{width:${W}px;height:${H}px;background:${bg};position:relative;overflow:hidden;display:flex;flex-direction:column;align-items:center}
    .blob{position:absolute;border-radius:50%;opacity:.16;background:#fff}
    .cap{color:#fff;text-align:center;padding:${78*CS}px ${64*CS}px 0}
    .cap h1{font-size:${62*CS}px;font-weight:800;letter-spacing:-1px;line-height:1.08}
    .cap p{font-size:${34*CS}px;font-weight:500;margin-top:${18*CS}px;opacity:.92}
    .phone{margin-top:${52*CS}px;border-radius:${46*(PW/560)}px;overflow:hidden;box-shadow:0 40px 90px rgba(0,0,0,.35);width:${PW}px}
    .phone img{display:block;width:100%}
  </style></head><body>
    <div class="c">
      <div class="blob" style="width:${520*CS}px;height:${520*CS}px;top:${-160*CS}px;right:${-160*CS}px"></div>
      <div class="blob" style="width:${380*CS}px;height:${380*CS}px;bottom:${120*CS}px;left:${-150*CS}px"></div>
      <div class="cap"><h1>${caption}</h1><p>${sub}</p></div>
      <div class="phone"><img src="${img}"></div>
    </div>
  </body></html>`;
}

const screens = [
  { f: 'home.png',    cap: 'Order from your<br>home kitchen',  sub: 'Fresh, home-cooked meals near you',       bg: bgO, tablet: true },
  { f: 'search.png',  cap: 'Find exactly<br>what you crave',   sub: 'Search and filter pure-veg in a tap',      bg: bgG },
  { f: 'cart.png',    cap: 'Build your order<br>in seconds',   sub: 'Delivery or pickup, pay by UPI or cash',   bg: bgO, tablet: true },
  { f: 'success.png', cap: 'Ordered!<br>Sit back & relax',     sub: 'The kitchen gets to work right away',       bg: bgG },
  { f: 'orders.png',  cap: 'Track every order<br>live',        sub: 'From the kitchen to your door',             bg: bgO, tablet: true },
  { f: 'account.png', cap: 'Your orders,<br>all in one place', sub: 'Addresses, history and quick reorders',     bg: bgG },
  { f: 'signin.png',  cap: 'Safe & simple<br>sign in',         sub: 'One tap with Google, no passwords',         bg: bgO },
];

const iconSvg = `<svg viewBox="0 0 100 100" fill="none" stroke="#fff" stroke-linecap="round">
  <path fill="#fff" stroke="none" d="M14,54h72a36,36 0 0 1-23,33.5V92H37V87.5A36,36 0 0 1 14,54Z"/>
  <rect x="8" y="94" width="84" height="7" rx="3.5" fill="#fff" stroke="none"/>
  <path stroke-width="5" d="M36,44c-7,-7 7,-11 0,-18M50,44c-7,-7 7,-11 0,-18M64,44c-7,-7 7,-11 0,-18"/></svg>`;

const icon = `<!doctype html><html><head><meta charset="utf-8"><style>*{margin:0}
  .i{width:512px;height:512px;background:linear-gradient(150deg,#FF6A1A,${ORANGED});display:flex;align-items:center;justify-content:center}
  svg{width:300px;height:300px}</style></head><body><div class="i">${iconSvg}</div></body></html>`;

const feat = `<!doctype html><html><head><meta charset="utf-8"><style>*{margin:0;box-sizing:border-box;font-family:-apple-system,Segoe UI,Roboto,sans-serif}
  .f{width:1024px;height:500px;background:linear-gradient(120deg,${ORANGE},${ORANGED});display:flex;align-items:center;padding:0 80px;position:relative;overflow:hidden}
  .blob{position:absolute;border-radius:50%;background:#fff;opacity:.12}
  .mark{width:150px;height:150px;border-radius:38px;background:rgba(255,255,255,.14);display:flex;align-items:center;justify-content:center;flex:0 0 auto}
  .mark svg{width:96px;height:96px}
  .t{margin-left:52px;color:#fff}
  .t h1{font-size:76px;font-weight:800;letter-spacing:-1.5px}
  .t p{font-size:36px;font-weight:500;margin-top:14px;opacity:.95}
  .t .b{margin-top:22px;display:inline-block;background:${GREEN};padding:12px 26px;border-radius:30px;font-size:26px;font-weight:700}
  </style></head><body><div class="f">
    <div class="blob" style="width:360px;height:360px;top:-120px;right:120px"></div>
    <div class="blob" style="width:260px;height:260px;bottom:-110px;right:-60px"></div>
    <div class="mark">${iconSvg.replace('width="300"','')}</div>
    <div class="t"><h1>My Home Kitchen</h1><p>Home-cooked food, ordered in a tap</p><span class="b">Order now</span></div>
  </div></body></html>`;

(async () => {
  const browser = await chromium.launch({ args: ['--no-sandbox'] });
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  let n = 0;
  for (const s of screens) {
    n++;
    const name = s.f.replace('.png', '');
    await page.setViewportSize({ width: 1080, height: 1920 });
    await page.setContent(canvas(1080, 1920, 560, 1, s.cap, s.sub, b64(s.f), s.bg), { waitUntil: 'networkidle' });
    const out = `phone-${n}-${name}.png`;
    await page.screenshot({ path: path.join(OUT, out), clip: { x: 0, y: 0, width: 1080, height: 1920 } });
    console.log('wrote', out);
  }
  let t = 0;
  for (const s of screens.filter(x => x.tablet)) {
    t++;
    const name = s.f.replace('.png', '');
    await page.setViewportSize({ width: 1600, height: 2560 });
    await page.setContent(canvas(1600, 2560, 760, 1.42, s.cap, s.sub, b64(s.f), s.bg), { waitUntil: 'networkidle' });
    const out = `tablet-${t}-${name}.png`;
    await page.screenshot({ path: path.join(OUT, out), clip: { x: 0, y: 0, width: 1600, height: 2560 } });
    console.log('wrote', out);
  }
  await page.setViewportSize({ width: 512, height: 512 });
  await page.setContent(icon, { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(OUT, 'app-icon-512.png'), clip: { x: 0, y: 0, width: 512, height: 512 } });
  console.log('wrote app-icon-512.png');

  await page.setViewportSize({ width: 1024, height: 500 });
  await page.setContent(feat, { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(OUT, 'feature-graphic-1024x500.png'), clip: { x: 0, y: 0, width: 1024, height: 500 } });
  console.log('wrote feature-graphic-1024x500.png');

  await browser.close();
})();
