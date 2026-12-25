// Converte os JSON de capturar.luau em HTML e fotografa com o Chromium. Uso: node fotografar.js pasta pastaDasFontes [fundo.png]
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [, , dir, fontes, fundo] = process.argv;
const rgb = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;
const ud = d => `calc(${d[0] * 100}% + ${d[1]}px)`;
const FONTE = { LuckiestGuy: 'Luckiest Guy', FredokaOne: 'Fredoka One', GothamBlack: 'Mont', GothamBold: 'Mont', GothamMedium: 'Mont' };
const PESO = { GothamBlack: 900, GothamBold: 700, GothamMedium: 500 };
const HA = { Left: 'flex-start', Center: 'center', Right: 'flex-end', Top: 'flex-start', Bottom: 'flex-end' };
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/\n/g, '<br>');
const lst = f => Array.isArray(f) ? f : [];
function no(n, pai) {
  n.f = lst(n.f);
  if (n.c.startsWith('UI')) return '';
  const um = c => n.f.find(x => x.c === c);
  if (n.Visible === false) return '';
  const s = [], ap = n.AnchorPoint || [0, 0], auto = n.AutomaticSize || 'None';
  const lista = pai && (pai.f.find(x => x.c === 'UIListLayout')), grade = pai && pai.f.find(x => x.c === 'UIGridLayout');
  const esc_ = um('UIScale'), pad = um('UIPadding');
  let [xs, xo, ys, yo] = n.Size || [1, 0, 1, 0];
  if (grade) [xs, xo, ys, yo] = grade.CellSize;
  s.push('box-sizing:border-box');
  s.push(auto.includes('X') ? `width:max-content;min-width:${ud([xs, xo])}` : `width:${ud([xs, xo])}`);
  s.push(auto.includes('Y') ? `height:max-content;min-height:${ud([ys, yo])}` : `height:${ud([ys, yo])}`);
  const mx = um('UISizeConstraint'); if (mx) s.push(`max-width:${mx.MaxSize[0]}px`);
  if (lista || grade) s.push(`position:relative;flex:none;order:${n.LayoutOrder || 0}`);
  else { const p = n.Position || [0, 0, 0, 0]; s.push(`position:absolute;left:${ud([p[0], p[1]])};top:${ud([p[2], p[3]])}`); }
  const tr = [];
  if (!(lista || grade)) tr.push(`translate(${-ap[0] * 100}%,${-ap[1] * 100}%)`);
  if (n.Rotation) tr.push(`rotate(${n.Rotation}deg)`);
  if (esc_) tr.push(`scale(${esc_.Scale})`);
  if (tr.length) { s.push(`transform:${tr.join(' ')}`); s.push(`transform-origin:${esc_ && !n.Rotation ? `${ap[0] * 100}% ${ap[1] * 100}%` : '50% 50%'}`); }
  s.push(`z-index:${n.ZIndex ?? 1}`);
  if (n.BackgroundTransparency < 1) s.push(`background:${rgb(n.BackgroundColor3, 1 - n.BackgroundTransparency)}`);
  const c = um('UICorner'); if (c) s.push(`border-radius:${c.CornerRadius[0] ? c.CornerRadius[0] * 100 + '%' : c.CornerRadius[1] + 'px'}`);
  let borda = '', sombra = [];
  for (const u of n.f.filter(x => x.c === 'UIStroke' && x.Enabled !== false)) {
    if (u.ApplyStrokeMode === 'Border' || !('Text' in n)) sombra.push(`0 0 0 ${u.Thickness}px ${rgb(u.Color, 1 - (u.Transparency || 0))}`);
    else borda = `-webkit-text-stroke:${(u.StrokeSizingMode === 'ScaledSize' ? u.Thickness * n.TextSize : u.Thickness) * 2}px ${rgb(u.Color, 1 - (u.Transparency || 0))};paint-order:stroke fill;`;
  }
  if (sombra.length) s.push('box-shadow:' + sombra.join(','));
  if (n.ClipsDescendants || n.c === 'ScrollingFrame') s.push('overflow:hidden'); 
  const P = pad ? [pad.PaddingTop, pad.PaddingRight, pad.PaddingBottom, pad.PaddingLeft].map(u => u[1] + 'px') : null;
  const L = um('UIListLayout'), G = um('UIGridLayout');
  let dentro = '';
  if ('Text' in n && n.Text) {
    const t = [`font-family:'${FONTE[n.Font] || 'Mont'}','Noto Color Emoji','Simb'`, `font-weight:${PESO[n.Font] || 400}`, `font-size:${n.TextSize}px`, 'line-height:1.12', `color:${rgb(n.TextColor3, 1 - (n.TextTransparency || 0))}`, borda];
    const a = { Left: 'left', Center: 'center', Right: 'right' }[n.TextXAlignment || 'Center'];
    const corta = n.TextTruncate === 'AtEnd' ? 'overflow:hidden;text-overflow:ellipsis;' : '';
    const quebra = n.TextWrapped ? 'white-space:normal' : 'white-space:pre';
    if (auto !== 'None') dentro += `<div style="${t.join(';')};${quebra};text-align:${a}">${esc(n.Text)}</div>`;
    else dentro += `<div style="position:absolute;inset:0;${P ? `padding:${P.join(' ')};` : ''}box-sizing:border-box;display:flex;align-items:${HA[n.TextYAlignment || 'Center'] || 'center'};justify-content:${HA[n.TextXAlignment || 'Center']}"><div style="${t.join(';')};${quebra};${corta}max-width:100%;text-align:${a}">${esc(n.Text)}</div></div>`;
  }
  if (n.c === 'ViewportFrame') dentro += `<div style="position:absolute;inset:8%;border-radius:18%;background:rgba(84,92,150,.25);display:flex;align-items:center;justify-content:center;font:700 11px Mont;color:#22264b;text-align:center">${esc((n.modelo || '3D').replace('Produto_', ''))}</div>`;
  if (P && (auto !== 'None' || L || G)) s.push(`padding:${P.join(' ')}`);
  const filhos = [...n.f].sort((a, b) => (a.ZIndex ?? 1) - (b.ZIndex ?? 1)).map(f => no(f, n)).join('');
  if (L) { const h = L.FillDirection === 'Horizontal'; s.push(`display:flex;flex-direction:${h ? 'row' : 'column'};gap:${L.Padding[1]}px;${h ? 'justify-content' : 'align-items'}:${HA[L.HorizontalAlignment || 'Left']};${h ? 'align-items' : 'justify-content'}:${HA[L.VerticalAlignment || 'Top']}`); }
  if (G) s.push(`display:flex;flex-wrap:wrap;align-content:flex-start;gap:${G.CellPadding[3]}px ${G.CellPadding[1]}px`);
  return `<div title="${n.Name}" style="${s.join(';')}">${dentro}${filhos}</div>`;
}
(async () => {
  const b = await chromium.launch();
  const f64 = f => 'data:font/ttf;base64,' + fs.readFileSync(f).toString('base64');
  const css = `@font-face{font-family:'Luckiest Guy';src:url(${f64(fontes + '/LuckiestGuy.ttf')})}@font-face{font-family:'Fredoka One';src:url(${f64(fontes + '/FredokaOne.ttf')})}@font-face{font-family:'Mont';src:url(${f64(fontes + '/GothamSSm.ttf')})}`;
  const bg = fundo ? `url(data:image/png;base64,${fs.readFileSync(fundo).toString('base64')}) center/cover` : '#7fa7c9';
  await Promise.all(fs.readdirSync(dir).filter(f => f.endsWith('.json')).map(async f => {
    const d = JSON.parse(fs.readFileSync(path.join(dir, f)));
    const p = await b.newPage({ viewport: { width: d.w, height: d.h } });
    const telas = d.telas.filter(t => t.Enabled !== false).sort((a, c) => (a.DisplayOrder || 0) - (c.DisplayOrder || 0));
    await p.setContent(`<style>${css}body{margin:0;background:${bg};overflow:hidden}</style>` + telas.map((t, i) => `<div style="position:fixed;inset:0;z-index:${i};isolation:isolate">${lst(t.f).map(x => no(x, t)).join('')}</div>`).join(''));
    await p.evaluate(() => document.fonts.ready);
    await p.screenshot({ path: path.join(dir, f.replace('.json', '.png')) });
  }));
  await b.close();
})();
