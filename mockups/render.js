const { chromium } = require('playwright');
const path = require('path');

(async () => {
  const outDir = '/mnt/project-files/mockups';
  const browser = await chromium.launch({ args: ['--no-sandbox'] });

  async function shoot(file, ids, vw) {
    const ctx = await browser.newContext({ deviceScaleFactor: 2, viewport: { width: vw, height: 1000 } });
    const page = await ctx.newPage();
    await page.goto('file://' + path.resolve(file));
    await page.waitForTimeout(400);
    for (const id of ids) {
      const el = await page.$('#' + id);
      await el.screenshot({ path: `${outDir}/${id}.png` });
      console.log('wrote', id + '.png');
    }
    await ctx.close();
  }

  await shoot('/home/user/FoodApp/mockups/app.html', ['home','cart','orders','signin'], 520);
  await shoot('/home/user/FoodApp/mockups/crm.html', ['crm_orders','crm_menu','crm_company','crm_users'], 1560);

  await browser.close();
  console.log('done');
})();
