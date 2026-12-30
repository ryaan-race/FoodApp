// Renders the logo PNGs: node brand/png.js <folder for the shared logo files>
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const read = (f) => fs.readFileSync(path.join(__dirname, f), 'utf8');
const app = path.join(__dirname, '../app');
const out = process.argv[2];

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const draw = async (svg, width, height, file, background = 'transparent', pad = 0) => {
    await page.setViewportSize({ width, height });
    await page.setContent(`<body style="margin:0;padding:${pad}px;box-sizing:border-box;height:100vh;background:${background}"><style>svg{display:block;width:100%;height:100%}</style>${svg}`);
    await page.screenshot({ path: file, omitBackground: true });
  };
  for (const [density, size] of Object.entries({ mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 })) {
    await draw(read('icon.svg'), size, size, path.join(app, `android/app/src/main/res/mipmap-${density}/ic_launcher.png`));
  }
  await draw(read('icon.svg'), 288, 288, path.join(app, 'assets/logo.png'));
  if (out) {
    await draw(read('icon.svg'), 1024, 1024, path.join(out, 'deepu-kitchen-icon.png'));
    await draw(read('logo-on-dark.svg'), 2400, 1000, path.join(out, 'deepu-kitchen-logo-dark.png'), '#0f2019', 130);
    await draw(read('logo-on-light.svg'), 2400, 1000, path.join(out, 'deepu-kitchen-logo-light.png'), '#fffdf4', 130);
    await draw(read('logo-on-light.svg'), 2400, 1000, path.join(out, 'deepu-kitchen-logo-transparent.png'), 'transparent', 130);
    for (const f of ['icon', 'logo-on-dark', 'logo-on-light']) fs.copyFileSync(path.join(__dirname, `${f}.svg`), path.join(out, `deepu-kitchen-${f}.svg`));
  }
  await browser.close();
})();
