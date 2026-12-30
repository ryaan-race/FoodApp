// Food seen from above, the way it leaves a home kitchen: steel katoris, thali, handi, banana leaf.
type Rnd = () => number;
type Sauce = { c: string; hi: string; oil?: string; t?: 'cube' | 'meat' | 'ball' | 'egg'; n?: number; m?: string; cream?: boolean; noleaf?: boolean };

let uid = 0;

function rnd(seed: string): Rnd {
  let s = 0;
  for (const c of seed) s = (s * 31 + c.charCodeAt(0)) >>> 0;
  return () => (s = (s * 1664525 + 1013904223) >>> 0) / 4294967296;
}
const steel = (id: string) =>
  `<radialGradient id="${id}" cx=".35" cy=".3" r=".9"><stop offset="0" stop-color="#fbfdfd"/><stop offset=".45" stop-color="#c4cdd0"/><stop offset=".75" stop-color="#8f9ba0"/><stop offset="1" stop-color="#dfe6e8"/></radialGradient>`;
const leaf = (x: number, y: number, r: number, a: number, c = '#3f8f3a') =>
  `<path transform="translate(${x} ${y}) rotate(${a}) scale(${r})" d="M0-6C5-5 6 1 0 7-6 1-5-5 0-6Z" fill="${c}"/>`;
function inCircle(r: Rnd, R: number): [number, number] {
  const a = r() * 6.283,
    d = Math.sqrt(r()) * R;
  return [Math.cos(a) * d, Math.sin(a) * d];
}
function curry(cx: number, cy: number, R: number, o: Sauce, r: Rnd): string {
  const i = 'c' + ++uid;
  let s = `<defs>${steel('s' + i)}<radialGradient id="${i}" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="${o.hi}"/><stop offset="1" stop-color="${o.c}"/></radialGradient></defs>
<ellipse cx="${cx + R * 0.05}" cy="${cy + R * 0.12}" rx="${R * 1.02}" ry="${R}" fill="#000" opacity=".28"/><circle cx="${cx}" cy="${cy}" r="${R}" fill="url(#s${i})"/><circle cx="${cx}" cy="${cy}" r="${R * 0.88}" fill="#5d686c"/><circle cx="${cx}" cy="${cy}" r="${R * 0.85}" fill="url(#${i})"/>`;
  for (let k = 0; k < 16; k++) {
    const [x, y] = inCircle(r, R * 0.72);
    s += `<ellipse cx="${cx + x}" cy="${cy + y}" rx="${R * (0.03 + r() * 0.06)}" ry="${R * (0.02 + r() * 0.04)}" fill="${o.oil || '#ffb347'}" opacity=".5"/>`;
  }
  const n = o.n || 0;
  for (let k = 0; k < n; k++) {
    const a = (k / n) * 6.283 + r() * 0.5,
      d = R * (k % 2 ? 0.52 : 0.3),
      x = cx + Math.cos(a) * d,
      y = cy + Math.sin(a) * d,
      t = r() * 90;
    if (o.t === 'cube')
      s += `<g transform="translate(${x} ${y}) rotate(${t})"><rect x="${-R * 0.14}" y="${-R * 0.13}" width="${R * 0.29}" height="${R * 0.27}" rx="${R * 0.04}" fill="#d9b98c"/><rect x="${-R * 0.14}" y="${-R * 0.15}" width="${R * 0.28}" height="${R * 0.25}" rx="${R * 0.04}" fill="#fff4dc"/></g>`;
    if (o.t === 'meat')
      s += `<g transform="translate(${x} ${y}) rotate(${t})"><path d="M${-R * 0.2} 0C${-R * 0.2}${-R * 0.17} ${R * 0.04}${-R * 0.2} ${R * 0.18}${-R * 0.07}S${R * 0.12} ${R * 0.16} ${-R * 0.03} ${R * 0.14}S${-R * 0.2} ${R * 0.1} ${-R * 0.2} 0Z" fill="${o.m}"/><path d="M${-R * 0.12}${-R * 0.03}Q0${-R * 0.13} ${R * 0.1}${-R * 0.04}" stroke="#fff" stroke-opacity=".35" stroke-width="${R * 0.035}" fill="none" stroke-linecap="round"/></g>`;
    if (o.t === 'ball')
      s += `<circle cx="${x}" cy="${y}" r="${R * 0.21}" fill="${o.m}"/><ellipse cx="${x - R * 0.06}" cy="${y - R * 0.07}" rx="${R * 0.08}" ry="${R * 0.05}" fill="#fff" opacity=".4"/>`;
    if (o.t === 'egg' && k < 3)
      s += `<g transform="translate(${x} ${y}) rotate(${t})"><ellipse rx="${R * 0.24}" ry="${R * 0.19}" fill="#fffaf0"/><circle r="${R * 0.105}" fill="#f6a91b"/></g>`;
  }
  if (o.cream)
    s += `<path d="M${cx - R * 0.45} ${cy + R * 0.1}C${cx - R * 0.3} ${cy - R * 0.5} ${cx + R * 0.4} ${cy - R * 0.45} ${cx + R * 0.4} ${cy}S${cx - R * 0.15} ${cy + R * 0.4} ${cx - R * 0.12} ${cy + R * 0.02}" stroke="#fff6e6" stroke-width="${R * 0.055}" fill="none" stroke-linecap="round" opacity=".92"/>`;
  if (!o.noleaf)
    for (let k = 0; k < 6; k++) {
      const [x, y] = inCircle(r, R * 0.45);
      s += leaf(cx + x, cy + y, R * 0.016, r() * 360, k % 2 ? '#4fa344' : '#2f7a33');
    }
  return (
    s +
    `<path d="M${cx - R * 0.68} ${cy - R * 0.62}A${R * 0.93} ${R * 0.93} 0 0 1 ${cx + R * 0.1} ${cy - R * 0.925}" stroke="#fff" stroke-width="${R * 0.035}" fill="none" stroke-linecap="round" opacity=".9"/>`
  );
}
function rice(cx: number, cy: number, R: number, r: Rnd, cols = ['#fffdf5', '#fbeec2', '#f3b63a', '#e98d1f'], n = 230): string {
  let s = '';
  for (let k = 0; k < n; k++) {
    const [x, y] = inCircle(r, R);
    s += `<ellipse transform="translate(${cx + x} ${cy + y}) rotate(${r() * 180})" rx="${R * 0.075}" ry="${R * 0.021}" fill="${cols[Math.floor(r() * cols.length)]}"/>`;
  }
  return s;
}
function biryani(o: { t: 'egg' | 'veg' | 'meat'; m: string }, r: Rnd): string {
  const i = 'b' + ++uid;
  let s =
    `<defs><radialGradient id="${i}" cx=".35" cy=".3" r=".9"><stop offset="0" stop-color="#ffd9b0"/><stop offset=".45" stop-color="#c8743a"/><stop offset=".8" stop-color="#85421c"/><stop offset="1" stop-color="#e3a070"/></radialGradient></defs><ellipse cx="103" cy="108" rx="84" ry="82" opacity=".28"/>
<rect x="4" y="88" width="24" height="24" rx="9" fill="#9a5226"/><rect x="172" y="88" width="24" height="24" rx="9" fill="#9a5226"/><circle cx="100" cy="100" r="80" fill="url(#${i})"/><circle cx="100" cy="100" r="68" fill="#d98d24"/>` +
    rice(100, 100, 63, r);
  const m = o.m;
  for (let k = 0; k < 5; k++) {
    const a = (k / 5) * 6.283 + 0.5,
      x = 100 + Math.cos(a) * 36,
      y = 100 + Math.sin(a) * 36;
    s +=
      o.t === 'egg'
        ? k % 2
          ? ''
          : `<g transform="translate(${x} ${y}) rotate(${r() * 180})"><ellipse rx="17" ry="13" fill="#fffaf0"/><circle r="7.5" fill="#f6a91b"/></g>`
        : o.t === 'veg'
          ? `<rect transform="translate(${x} ${y}) rotate(${r() * 90})" x="-9" y="-5" width="19" height="9" rx="4" fill="${['#e8642a', '#4d9b3d', '#fff0cf'][k % 3]}"/>`
          : `<path transform="translate(${x} ${y}) rotate(${r() * 180})" d="M-17 0C-17-14 4-15 15-6S9 13-3 12-17 9-17 0Z" fill="${m}"/>`;
  }
  for (let k = 0; k < 9; k++) {
    const [x, y] = inCircle(r, 50);
    s += `<path transform="translate(${100 + x} ${100 + y}) rotate(${r() * 360})" d="M-7 0Q0-7 7 0" stroke="#6b2f12" stroke-width="2.4" fill="none" stroke-linecap="round"/>`;
  }
  for (let k = 0; k < 8; k++) {
    const [x, y] = inCircle(r, 48);
    s += leaf(100 + x, 100 + y, 1.05, r() * 360, k % 2 ? '#4fa344' : '#2f7a33');
  }
  return s;
}
function onLeaf(body: string): string {
  const v = [...Array(9)]
    .map(
      (_, k) =>
        `<path d="M${30 + k * 16} 100Q${36 + k * 16} 72 ${46 + k * 16} 58M${30 + k * 16} 100Q${36 + k * 16} 128 ${46 + k * 16} 142" stroke="#2c6b35" stroke-width="1.4" fill="none" opacity=".65"/>`,
    )
    .join('');
  return (
    `<g transform="rotate(-14 100 100)"><path d="M6 104C28 36 150 22 194 92 170 168 40 176 6 104Z" fill="#000" opacity=".25" transform="translate(3 8)"/><path d="M6 100C28 32 150 18 194 88 170 164 40 172 6 100Z" fill="#3c8a44"/>${v}<path d="M6 100Q100 92 194 88" stroke="#8cc77f" stroke-width="3" fill="none"/></g>` +
    body
  );
}
function pieces(n: number, c: string, hi: string, r: Rnd, shape?: 'roll'): string {
  let s = '';
  for (let k = 0; k < n; k++) {
    const x = 62 + (k % 3) * 36 + r() * 8,
      y = 72 + Math.floor(k / 3) * 32 + r() * 7,
      t = r() * 70 - 35;
    s +=
      `<g transform="translate(${x} ${y}) rotate(${t})">` +
      (shape === 'roll'
        ? `<rect x="-22" y="-8" width="44" height="18" rx="8" fill="#8f4d12"/><rect x="-22" y="-10" width="44" height="17" rx="8" fill="${c}"/><path d="M-14-5H12" stroke="${hi}" stroke-width="3" stroke-linecap="round"/>`
        : `<path d="M-17 1C-18-13-3-17 9-13S19 8 7 13-16 13-17 1Z" fill="#000" opacity=".25" transform="translate(1 4)"/><path d="M-17 0C-18-14-3-18 9-14S19 7 7 12-16 12-17 0Z" fill="${c}"/><path d="M-10-5Q0-12 8-7" stroke="${hi}" stroke-width="3.4" fill="none" stroke-linecap="round"/><circle cx="4" cy="3" r="2.6" fill="#3a1408" opacity=".6"/><circle cx="-6" cy="4" r="1.8" fill="#3a1408" opacity=".6"/>`) +
      '</g>';
  }
  s += `<circle cx="150" cy="128" r="15" fill="none" stroke="#e7c6dd" stroke-width="3"/><circle cx="150" cy="128" r="9" fill="none" stroke="#c886b2" stroke-width="2.4"/><path d="M34 122a17 17 0 0 1 30-12Z" fill="#ffe25a" stroke="#c9d23d" stroke-width="2.5"/>`;
  for (let k = 0; k < 6; k++) {
    const [x, y] = inCircle(r, 42);
    s += leaf(100 + x, 98 + y, 0.95, r() * 360);
  }
  return s;
}
type Filling = { c: string; n?: number };
const STUFFED: Record<'veg' | 'meat', Filling> = { veg: { c: '#e8b03a' }, meat: { c: '#8a3416' } };

function bread(n: boolean, r: Rnd, filling?: Filling): string {
  let s = '';
  for (let k = 0; k < 3; k++) {
    const x = 78 + k * 22,
      y = 112 - k * 13;
    s += n
      ? `<g transform="translate(${x} ${y}) rotate(${-28 + k * 9})"><path d="M-46 4C-46-26 0-34 32-20 54-10 54 16 30 24-4 34-46 28-46 4Z" fill="#c98f45"/><path d="M-44 1C-44-27 0-35 31-22 52-12 52 13 29 21-4 31-44 25-44 1Z" fill="#f5dcae"/>`
      : `<g transform="translate(${x} ${y})"><circle r="46" fill="#b98246"/><circle r="44" cy="-2" fill="#ecc98f"/>`;
    for (let j = 0; j < 11; j++) {
      const [a, b] = inCircle(r, 32);
      s += `<ellipse cx="${a}" cy="${b * 0.6}" rx="${2 + r() * 5}" ry="${2 + r() * 3}" fill="#8a5220" opacity=".7"/>`;
    }
    if (n)
      for (let j = 0; j < 5; j++) {
        const [a, b] = inCircle(r, 26);
        s += leaf(a, b * 0.6, 0.75, r() * 360);
      }
    if (filling)
      for (let j = 0; j < 13; j++) {
        const [a, b] = inCircle(r, 33);
        s += `<ellipse cx="${a}" cy="${b * 0.7}" rx="${3 + r() * 4}" ry="${2.5 + r() * 2}" fill="${filling.c}"/>` + (j % 3 ? '' : leaf(a + 6, b * 0.7, 0.7, r() * 360));
      }
    s += '</g>';
  }
  return s;
}
/** Puffed, golden and small, five to a plate. */
function puri(r: Rnd): string {
  const i = 'u' + ++uid;
  let s = `<defs>${steel(i)}<radialGradient id="g${i}" cx=".38" cy=".32" r=".8"><stop offset="0" stop-color="#ffe3a0"/><stop offset=".6" stop-color="#eaa53c"/><stop offset="1" stop-color="#b8701c"/></radialGradient></defs><ellipse cx="103" cy="110" rx="84" ry="80" opacity=".28"/><circle cx="100" cy="100" r="82" fill="url(#${i})"/><circle cx="100" cy="100" r="72" fill="#c3cccf"/>`;
  for (const [x, y] of [[74, 74], [128, 78], [68, 126], [126, 130], [99, 101]] as const) {
    s += `<circle cx="${x + 2}" cy="${y + 5}" r="31" opacity=".22"/><circle cx="${x}" cy="${y}" r="31" fill="url(#g${i})"/><path d="M${x - 18} ${y - 9}A21 21 0 0 1 ${x + 2} ${y - 21}" stroke="#fff4d0" stroke-width="3.4" fill="none" stroke-linecap="round" opacity=".8"/><ellipse cx="${x + r() * 14 - 4}" cy="${y + r() * 12}" rx="6" ry="4" fill="#a8621a" opacity=".45"/>`;
  }
  return s;
}
/** A cold drink in a glass, from above, with its straw. */
function drink(c: string, hi: string, top: string): string {
  const i = 'd' + ++uid;
  return `<defs><radialGradient id="${i}" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="${hi}"/><stop offset="1" stop-color="${c}"/></radialGradient>${steel('p' + i)}</defs><ellipse cx="103" cy="110" rx="80" ry="77" opacity=".28"/><circle cx="100" cy="100" r="78" fill="url(#p${i})"/><circle cx="100" cy="100" r="66" fill="#b3bec2"/><circle cx="100" cy="100" r="58" fill="#eef6f7"/><circle cx="100" cy="100" r="50" fill="url(#${i})"/><g fill="#fff" opacity=".5"><rect x="72" y="104" width="22" height="22" rx="5" transform="rotate(-14 83 115)"/><rect x="100" y="112" width="19" height="19" rx="5" transform="rotate(20 110 121)"/></g>${top}<path d="M104 92 152 34" stroke="#0004" stroke-width="10" stroke-linecap="round"/><path d="M102 90 150 32" stroke="#ef5a2a" stroke-width="9" stroke-linecap="round"/><path d="M108 82l7 6M120 68l7 6M132 53l7 6" stroke="#fff" stroke-width="4"/><path d="M58 88a44 44 0 0 1 24-28" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" opacity=".7"/>`;
}
const LIME = `<circle cx="80" cy="82" r="17" fill="#7fb52f"/><circle cx="80" cy="82" r="14" fill="#f2f7c4"/><path d="M80 69V95M67 82H93M71 73 89 91M89 73 71 91" stroke="#a9cf55" stroke-width="2.4"/>`;
const MINT = leaf(78, 84, 2, -40) + leaf(90, 78, 1.8, 40, '#58a84a');
/** Baked sweets: a custard turned out on a plate, or slices of cake. */
function baked(kind: 'custard' | 'cake' | 'brownie', r: Rnd): string {
  const i = 'k' + ++uid;
  let s = `<defs>${steel(i)}<radialGradient id="g${i}" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="#e08a2a"/><stop offset="1" stop-color="#8a3f0c"/></radialGradient></defs><ellipse cx="103" cy="110" rx="84" ry="80" opacity=".28"/><circle cx="100" cy="100" r="82" fill="url(#${i})"/><circle cx="100" cy="100" r="72" fill="#f7f4ea"/>`;
  if (kind === 'custard')
    return s + `<ellipse cx="101" cy="108" rx="60" ry="54" fill="#a9540f"/><circle cx="100" cy="102" r="50" fill="#f3cf76"/><circle cx="100" cy="95" r="44" fill="url(#g${i})"/><path d="M70 84a34 34 0 0 1 26-20" stroke="#ffd79a" stroke-width="6" fill="none" stroke-linecap="round"/>` + leaf(108, 92, 1.7, 40) + leaf(118, 88, 1.5, 85);
  const [side, top, dot] = kind === 'cake' ? ['#a8662a', '#e6b566', '#a3262a'] : ['#2f150b', '#5a2c18', '#c98d5a'];
  for (const [x, y, t] of [[78, 92, -16], [122, 112, 12]] as const) {
    s += `<g transform="translate(${x} ${y}) rotate(${t})"><rect x="-29" y="-25" width="60" height="62" rx="7" fill="${side}"/><rect x="-29" y="-31" width="60" height="57" rx="7" fill="${top}"/>`;
    for (let k = 0; k < 9; k++) s += `<circle cx="${r() * 46 - 22}" cy="${r() * 44 - 25}" r="${2 + r() * 2.6}" fill="${k % 3 ? dot : '#f7dc97'}"/>`;
    s += '</g>';
  }
  return s;
}
function thali(r: Rnd, big: boolean, isVeg = true): string {
  const i = 't' + ++uid;
  let s = `<defs>${steel(i)}</defs><ellipse cx="102" cy="108" rx="93" ry="91" opacity=".3"/><circle cx="100" cy="100" r="92" fill="url(#${i})"/><circle cx="100" cy="100" r="83" fill="#b4bfc3"/><circle cx="100" cy="100" r="80" fill="#d5dcde"/>`;
  const B: Sauce[] = [
    { c: '#8f4a1c', hi: '#c1702d', cream: true },
    isVeg ? { c: '#c9410f', hi: '#f07b2b', t: 'cube', n: 5 } : { c: '#8f1f0c', hi: '#cc4a1e', t: 'meat', n: 4, m: '#5a1a0a', oil: '#ff6a3a' },
    { c: '#dba21d', hi: '#ffd354' },
    { c: '#efe9da', hi: '#fffdf5', oil: '#d8e6c4' },
  ];
  if (big) B.push({ c: '#a8570f', hi: '#d98d2c', t: 'ball', n: 3, m: '#6a2c0e', noleaf: true });
  B.forEach((o, k) => {
    const a = -2.9 + k * (big ? 0.78 : 0.86);
    s += curry(100 + Math.cos(a) * 55, 100 + Math.sin(a) * 55, 20.5, o, r);
  });
  s += `<ellipse cx="76" cy="136" rx="31" ry="21" fill="#f1ead6"/>`;
  for (let k = 0; k < 110; k++) {
    const [x, y] = inCircle(r, 1);
    s += `<ellipse transform="translate(${76 + x * 28} ${135 + y * 18}) rotate(${r() * 180})" rx="4" ry="1.3" fill="${r() > 0.25 ? '#fffdf6' : '#e4dcc2'}"/>`;
  }
  return (
    s +
    `<g transform="translate(128 134) scale(.52)">` +
    `<circle r="46" fill="#b98246"/><path d="M-44-2A44 44 0 0 1 44-2Z" fill="#ecc98f"/><path d="M-44 0A44 44 0 0 0 44 0Z" fill="#dfb578"/><circle cx="-14" cy="-18" r="5" fill="#8a5220" opacity=".6"/><circle cx="14" cy="-24" r="4" fill="#8a5220" opacity=".6"/><circle cx="8" cy="18" r="5" fill="#8a5220" opacity=".6"/></g><path d="M96 98a13 13 0 0 1 22-9Z" fill="#ffe25a" stroke="#c9d23d" stroke-width="2"/>` +
    leaf(100, 84, 1.5, 40) +
    leaf(107, 80, 1.3, 90)
  );
}
function chai(): string {
  const i = 'h' + ++uid;
  return `<defs><radialGradient id="${i}" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="#e0a56c"/><stop offset="1" stop-color="#a9622c"/></radialGradient>${steel('p' + i)}</defs><ellipse cx="103" cy="110" rx="80" ry="77" opacity=".28"/><circle cx="100" cy="100" r="78" fill="url(#p${i})"/><circle cx="100" cy="100" r="60" fill="#b3bec2"/><path d="${[
    ...Array(12),
  ]
    .map((_, k) => {
      const a = (k / 12) * 6.283;
      return (k ? 'L' : 'M') + (100 + Math.cos(a) * 52) + ' ' + (100 + Math.sin(a) * 52);
    })
    .join(
      '',
    )}Z" fill="#eaf3f4"/><circle cx="100" cy="100" r="44" fill="url(#${i})"/><path d="M70 92a32 32 0 0 1 40-23" stroke="#f6d8b4" stroke-width="5" fill="none" stroke-linecap="round"/><circle cx="118" cy="116" r="4" fill="#f0c99c"/><circle cx="110" cy="124" r="2.6" fill="#f0c99c"/><circle cx="125" cy="107" r="2.4" fill="#f0c99c"/><g transform="translate(152 146) rotate(35)"><ellipse rx="6" ry="12" fill="#7fae62"/><path d="M0-10V10" stroke="#4d7a38" stroke-width="1.4"/></g>`;
}

/** The drawing for a dish, chosen from its name. Unknown dishes get a curry bowl. */
function draw(name: string, isVeg: boolean): string {
  const r = rnd(name);
  const n = name.toLowerCase();
  const bowl = (o: Sauce) => curry(100, 100, 82, o, r);
  const riceBowl = (cols?: string[]) =>
    bowl({ c: '#e4dcc2', hi: '#fff9ea', noleaf: true }) + rice(100, 100, 62, r, cols) + leaf(92, 90, 1.8, 30) + leaf(112, 104, 1.5, 120);
  const has = (words: RegExp) => words.test(n);
  if (has(/thali|combo|platter|\bmeals?\b|tiffin/)) return thali(r, has(/deluxe|special|maha|royal|non/), isVeg);
  if (has(/biry|pulao|pilaf/)) {
    if (has(/egg/)) return biryani({ t: 'egg', m: '' }, r);
    return biryani({ t: isVeg ? 'veg' : 'meat', m: has(/mutton|lamb|goat|keema/) ? '#6b2b14' : '#b4551d' }, r);
  }
  if (has(/custard|pudding|caramel/)) return baked('custard', r);
  if (has(/brownie|chocolate/)) return baked('brownie', r);
  if (has(/cake|pastry/)) return baked('cake', r);
  if (has(/soup|shorba/)) return isVeg ? bowl({ c: '#d3961a', hi: '#ffd354' }) : bowl({ c: '#b8782a', hi: '#efc078', t: 'meat', n: 4, m: '#9a5a2c' });
  const filled = has(/aloo|gobi|paneer|onion|pyaz|egg|keema|chicken|mutton|stuffed/) ? STUFFED[isVeg ? 'veg' : 'meat'] : undefined;
  if (has(/naan|kulcha/)) return bread(true, r, filled);
  if (has(/\b(puri|poori|bhatura)\b/)) return puri(r);
  if (has(/roti|paratha|chapati|phulka|bread|thepla/)) return bread(false, r, filled);
  if (has(/cold coffee|iced coffee|frappe/)) return drink('#8a5a32', '#d9ab7c', '');
  if (has(/\b(chai|tea|coffee)\b/)) return chai();
  if (has(/gulab|jamun/)) return bowl({ c: '#a8570f', hi: '#e0a040', t: 'ball', n: 6, m: '#6a2c0e', noleaf: true });
  if (has(/rasgulla|rasmalai/)) return bowl({ c: '#f1dfae', hi: '#fff6dc', t: 'ball', n: 6, m: '#fffaf0', noleaf: true });
  if (has(/lassi|chaas|buttermilk|shake/)) return has(/mango/) ? drink('#f09a1a', '#ffd25e', MINT) : drink('#e6dcc4', '#fffdf6', MINT);
  if (has(/kheer|raita|curd|dahi|milk|ice ?cream|kulfi/)) return bowl({ c: '#efe6d2', hi: '#fffdf6', oil: '#dfc79a', noleaf: has(/ice|kulfi|kheer/) });
  if (has(/halwa|laddu|ladoo|barfi|burfi|jalebi|mithai|sweet/))
    return bowl({ c: '#d9791a', hi: '#ffb65a', t: 'ball', n: 6, m: '#e9962e', noleaf: true });
  if (has(/juice|soda|mojito|cooler|sharbat|drink|water/)) return has(/lime|lemon|nimbu|mojito|soda/) ? drink('#c4dc7a', '#f6fbd8', LIME) : drink('#e0761c', '#ffc04e', MINT);
  if (has(/salad|sprout/)) return bowl({ c: '#7fae3f', hi: '#cde58c', t: 'cube', n: 5, oil: '#e2452d' });
  if (has(/idli/))
    return onLeaf(
      [0, 1, 2, 3]
        .map(
          (k) =>
            `<ellipse cx="${76 + (k % 2) * 46}" cy="${86 + Math.floor(k / 2) * 34}" rx="25" ry="18" fill="#d9d2be"/><ellipse cx="${76 + (k % 2) * 46}" cy="${82 + Math.floor(k / 2) * 34}" rx="25" ry="18" fill="#fffdf6"/>`,
        )
        .join(''),
    );
  if (has(/roll|finger|dosa|frankie|wrap|fries|stick/)) return onLeaf(pieces(6, '#dd9638', '#ffd592', r, 'roll'));
  if (has(/\b65\b|manchur|lollipop/)) return onLeaf(pieces(8, '#b92a14', '#ff7a4a', r));
  if (has(/tikka|kebab|kabab|tandoor|seekh|grill|roast/) && !has(/masala|curry|gravy/)) {
    return onLeaf(isVeg ? pieces(8, '#f0a63a', '#fff0c9', r) : pieces(8, '#d2571c', '#ffa55a', r));
  }
  if (has(/samosa|pakora|pakoda|vada|bhaji|cutlet|momo|fritter|kachori|tikki|puff/)) return onLeaf(pieces(8, '#d08a2c', '#ffd284', r));
  if (has(/\bcorn\b/)) return bowl({ c: '#d98a1a', hi: '#ffd566', t: 'ball', n: 9, m: '#ffd23f', oil: '#e2452d' });
  if (has(/noodle|chow|hakka|pasta|maggi|poha|upma/)) return riceBowl(['#f0c86a', '#e0a63c', '#f7dc97', '#d2542a']);
  if (has(/fried rice|jeera|khichdi/)) return riceBowl(['#fff3cf', '#f0cf76', '#fffdf5', '#6b9f3c']);
  if (has(/rice/)) return riceBowl(['#fffdf6', '#fffdf6', '#efe7d0']);
  if (has(/makhani|rajma|kala/)) return bowl({ c: '#4e2413', hi: '#8b4a26', cream: true, oil: '#d98b45' });
  if (has(/dal|daal|sambar|rasam|kadhi/)) return bowl({ c: '#d3961a', hi: '#ffd354' });
  if (has(/palak|saag|sarson|hariyali/)) return bowl({ c: '#2f5d25', hi: '#5f9440', t: isVeg ? 'cube' : 'meat', n: 6, m: '#8a3a10', cream: true });
  if (has(/paneer/)) return bowl({ c: '#e08a2a', hi: '#ffc873', t: 'cube', n: 7, cream: has(/shahi|butter|malai/) });
  if (has(/egg/)) return bowl({ c: '#a93a12', hi: '#e0722b', t: 'egg', n: 3 });
  if (has(/butter|makhan|korma/)) return bowl({ c: '#d4500f', hi: '#ff9440', t: isVeg ? 'cube' : 'meat', n: 6, m: '#a63c10', cream: true });
  if (has(/mutton|lamb|goat|keema|rogan/)) return bowl({ c: '#7c1a0c', hi: '#b93a1b', t: 'meat', n: 7, m: '#4d150a', oil: '#ff6a3a' });
  if (has(/chilli|chili/)) return bowl({ c: '#7a2410', hi: '#b84a1e', t: isVeg ? 'cube' : 'meat', n: 8, m: '#a02c10' });
  return isVeg
    ? bowl({ c: '#b5630f', hi: '#efaa45', t: 'ball', n: 5, m: '#d98a3a' })
    : bowl({ c: '#b4570f', hi: '#e79a35', t: 'meat', n: 6, m: '#8a3a10' });
}

const made = new Map<string, string>();

/** The drawing as an image address. Kept, so a dish is drawn once per visit. */
export function foodArt(name: string, isVeg: boolean): string {
  const key = `${isVeg ? 'v' : 'n'}${name}`;
  let url = made.get(key);
  if (!url) {
    url = `data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200">${draw(name, isVeg)}</svg>`)}`;
    made.set(key, url);
  }
  return url;
}
