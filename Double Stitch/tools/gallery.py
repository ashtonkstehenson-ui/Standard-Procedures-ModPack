"""Build the local outfit viewer from tests/fit.gd captures. Python stdlib only."""

import json
import os
import re
import struct
import zlib
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = Path(os.environ["APPDATA"]) / "Godot/app_userdata/SP Double Stitch Lab/catalog.txt"
PHOTOS = ROOT / "Lab/fit"
OUT = ROOT / "Release/Fit Review"
SLOTS = ("top", "pants", "accessory")
N = ((18, 7, 3), (13, 3, 9))
WHIRLYBIRD = (0, 2, 13)  # Zelenomash accessory number 13 has its own capture pass.
INCOGNITO = ((0, 2, 14), (1, 2, 31))  # Same accessory name, separate team selectors.
# These one-based Zelenomash entries include suits, coveralls and long coats.
# Favor individually selected trousers with a short jacket in both pose sets.
EXCLUDE_TOP = ({25, 26, 29, 30, 31, 32, 33, 36, 48, 49, 54}, set())


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read_list(source, name):
    match = re.search(r"^const " + name + r"\s*=\s*(\[.*?^\])", source, re.M | re.S)
    require(match, f"Missing array {name}")
    return json.loads(match.group(1))


def read_entries(lines):
    definitions = (ROOT / "mod/collection.gd").read_text(encoding="utf-8")
    palette = json.loads((ROOT / "mod/fabric/colors.json").read_text(encoding="utf-8"))
    pages = read_list((ROOT / "mod/picker.gd").read_text(encoding="utf-8"), "PAGES")
    require(len(lines) in (106, 124, 125, 127), "Expected 106, 124, 125 or 127 menu entries")
    extra = 3 if len(lines) >= 124 else 0
    groups = ["STREET", "AFTER", "DENIM", "FIELD", "RESPONSE", "BOOTS", "HATS", "HELMETS"]
    if extra:
        groups.extend(("MISCHIEF", "LOUNGE", "GAGS", "PARADE", "PARADE_PANTS", "MASCOTS"))
    sources = {}
    for group in groups:
        rows = read_list(definitions, group)
        if group == "GAGS" and len(lines) == 124:
            rows = rows[:3]
        for row in rows:
            name, dye = row[-4:-2]
            require(name not in sources, f"Duplicate name {name}")
            chip = palette.get(dye, dye if len(row) == 4 else row[-2])
            require(re.fullmatch("[a-fA-F0-9]{6}", chip), f"Bad color {name}")
            sources[name] = (row[-1], "#" + chip)
    records = {}
    for line in lines:
        faction, slot, label, name = line.split(" / ", 3)
        team, kind, number = int(faction) - 1, SLOTS.index(slot), int(label)
        key = team, kind, number
        require(key not in records and team in (0, 1), f"Bad catalog entry {line}")
        count = N[team][kind]
        if key in INCOGNITO and len(lines) == 127:
            # This shared piece is appended in wardrobe.gd once per team.
            require(name == "Incognito", f"Expected Incognito at {line}")
            description, color = "Bushy brows, thick glasses and a very convincing fake nose.", "#15151b"
        else:
            if key == WHIRLYBIRD and len(lines) >= 125:
                # An additional hat does not increase either clothing range.
                sources.setdefault(name, ("A Zelenomash propeller cap with a lollipop.", "#ebbc6d"))
            else:
                require(count < number <= count * 3 + extra, f"Invalid selector {line}")
            require(name in sources, f"Unrecognized or repeated item {line}")
            description, color = sources.pop(name)
        page = "Silly" if number > 3 * count else pages[team][(kind + 1) % 3][(number - 1) // count]
        records[key] = dict(team=team, slot=kind, num=number, name=name,
                            page=page, desc=description, chip=color)
    require(len(records) == len(lines) and not sources, "Incomplete catalog")
    return dict(sorted(records.items()))


def outfit(team, i, armed):
    # fit.gd iterates zero-based top indices. The weapon shots offset pants by five.
    tops, pants, hats = N[team]
    if team == 0 and i == 57:
        # Dedicated accessory capture. There are no new top or pants selectors.
        return (55, 22, WHIRLYBIRD[2])
    if i == (58, 42)[team]:
        return (3 * tops + 1, 3 * pants + 1, INCOGNITO[team][2])
    require(tops <= i < tops * 3 + 3, f"Unexpected top {i}")
    if i >= 3 * tops:
        # Each bonus outfit is captured together in all five poses.
        return tuple(3 * count + i - 3 * tops + 1 for count in N[team])
    return (i + 1, pants + 1 + (i - tops + 5 * armed) % (2 * pants),
            hats + 1 + (i - tops) % (2 * hats))


def choose(team, kind, number, armed):
    base = N[team][0]
    if number > 3 * N[team][kind]:
        return 3 * base + number - 3 * N[team][kind] - 1
    for i in range(base, base * 3):
        if kind == 1 and i + 1 in EXCLUDE_TOP[team]:
            continue
        if outfit(team, i, armed)[kind] == number:
            return i
    raise ValueError(f"No suitable capture for {team} {kind} {number} {armed}")


def link_views(entries):
    ids = {key: i for i, key in enumerate(entries)}
    for (team, kind, number), row in entries.items():
        body = choose(team, kind, number, False)
        weapon = choose(team, kind, number, True)
        row["views"] = [f"t{team}_{4 * body + k:03d}.png" for k in range(4)]
        row["views"].append(f"w{team}_{weapon:03d}.png")
        row["detail"] = []
        if kind == 2:
            if number <= N[team][2] * 3:
                require(body == N[team][0] + number - N[team][2] - 1, "Headwear index mismatch")
            row["detail"] = [f"h{team}_{4 * (number - 1) + k:03d}.png" for k in range(4)]
        row["also"] = []
        for armed, shot in enumerate((body, weapon)):
            selected = outfit(team, shot, armed)
            require(selected[kind] == number, f"Wrong selected item for {row['name']}")
            row["also"].append([
                ids[team, slot, num] for slot, num in enumerate(selected)
                if num is not None and slot != kind and not (slot == 1 and selected[0] in EXCLUDE_TOP[team])
            ])
    images = {name for row in entries.values() for name in row["views"] + row["detail"]}
    expected = {
        106: dict(t0=144, w0=36, h0=24, t1=104, w1=26, h1=72),
        124: dict(t0=156, w0=39, h0=36, t1=116, w1=29, h1=84),
        125: dict(t0=160, w0=40, h0=40, t1=116, w1=29, h1=84),
        127: dict(t0=164, w0=41, h0=44, t1=120, w1=30, h1=88),
    }[len(entries)]
    require(Counter(name[:2] for name in images) == expected, "Wrong image coverage")
    return sorted(images)


def verify_png(name, data):
    # Reject incomplete captures if a simultaneous game pass is still saving.
    require(re.fullmatch(r"[twh][01]_\d{3}\.png", name), name)
    require(data.startswith(b"\x89PNG\r\n\x1a\n") and data[12:16] == b"IHDR", name)
    require(struct.unpack_from(">II", data, 16) == (512, 608), f"Unexpected dimensions {name}")
    pos = 8
    has_pixels = False
    while pos + 12 <= len(data):
        size, tag = struct.unpack_from(">I4s", data, pos)
        end = pos + size + 8
        require(end + 4 <= len(data), f"Partial image {name}")
        require(zlib.crc32(data[pos+4:end]) == struct.unpack_from(">I", data, end)[0], f"Bad CRC {name}")
        has_pixels |= tag == b"IDAT" and size > 0
        pos = end + 4
        if tag == b"IEND":
            require(has_pixels and pos == len(data), name)
            return
    raise ValueError(f"Incomplete image {name}")


def main():
    entries = read_entries(CATALOG.read_text(encoding="utf-8-sig").splitlines())
    names = link_views(entries)
    shots = {name: (PHOTOS / name).read_bytes() for name in names}
    for name, data in shots.items():
        verify_png(name, data)
    payload = json.dumps(list(entries.values()), ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    html = TEMPLATE.replace("@@CATALOG@@", payload)
    target = OUT / "views"
    target.mkdir(parents=True, exist_ok=True)
    for name, data in shots.items():
        path = target / name
        if not path.exists() or path.read_bytes() != data:
            path.write_bytes(data)
        require(path.read_bytes() == data, f"Copy failed for {name}")
    index = OUT / "index.html"
    index.write_text(html, encoding="utf-8")
    require(index.read_text(encoding="utf-8") == html, "HTML write failed")
    print(f"Verified {len(entries)} items, {len(shots)} originals, {sum(map(len, shots.values())):,} bytes")
    print(index)


TEMPLATE = r"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src 'self' file:; base-uri 'none'; form-action 'none'">
<title>Double Stitch · Fit review</title>
<style>
:root{color-scheme:dark;--base:#141516;--mat:#1d1e20;--line:#383939;--text:#f3eedf;--sub:#b6b5af;--hot:#ebbc6d;--sel:#3d362b;--mono:Consolas,'Courier New',monospace}
*{box-sizing:border-box}
body{margin:0;background:var(--base);color:var(--text);font:15px/1.4 'Segoe UI',system-ui,sans-serif}
button,select{font:inherit;color:inherit;cursor:pointer;border:0;background:transparent}
button{transition:background .13s,color .13s,border-color .13s}
button:hover,select:hover{background:#313234}
button:focus-visible,select:focus-visible{outline:2px solid var(--hot);outline-offset:-2px}
button[aria-pressed=true]{background:var(--sel);color:var(--hot)}
[hidden]{display:none!important}
.shell{margin:auto;width:min(100%,1580px);padding:0 clamp(14px,3vw,54px) 26px;height:100vh;height:100dvh;min-height:670px;display:grid;grid-template-rows:auto 1fr;gap:20px}
header,.identity,.line,.jump,.bar{display:flex;align-items:center}
header{min-height:84px;justify-content:space-between;border-bottom:1px solid var(--line);gap:20px}
.identity{gap:13px}
.mark{color:var(--hot);width:40px;height:42px}
h1,h2,p{margin:0}
h1{font-size:23px;line-height:1.1;font-weight:650;letter-spacing:-.55px}
.eyebrow,.index,.tiny,kbd{font:12px/1.4 var(--mono);letter-spacing:1.35px;text-transform:uppercase}
.eyebrow{color:var(--hot)}
.identity p{color:var(--sub);font-size:11px;margin-top:5px;letter-spacing:1.15px}
.switch{display:flex;padding:3px;border-radius:7px;border:1px solid var(--line);gap:3px;background:#191a1c}
.switch button{flex:1;padding:8px 16px;border-radius:4px;font-weight:600;white-space:nowrap}
.switch button[aria-pressed=true]{background:var(--hot);color:#231d14}
.switch small{font:12px var(--mono);margin-left:12px;opacity:.87}
main{display:grid;grid-template-columns:286px minmax(0,1fr) clamp(218px,19vw,284px);min-height:0;gap:clamp(16px,2.2vw,34px)}
nav,article,.viewer,.canvas{min-height:0;min-width:0}
nav{display:flex;flex-direction:column}
.bar{justify-content:space-between;gap:12px;margin:3px 0 13px}
.tiny,.index{color:var(--sub)}
.index{letter-spacing:.5px}
#categories button{padding:9px 4px;font-size:14px}
#pages{display:flex;margin:12px 0 0;gap:3px}
#pages button{flex:1;border-bottom:2px solid var(--line);padding:6px;font-size:14px;color:var(--sub)}
#pages button[aria-pressed=true]{background:transparent;color:var(--hot);border-color:var(--hot)}
#items{margin-top:6px;min-height:0;overflow-y:auto;scrollbar-color:#53524c var(--base);scrollbar-width:thin;scroll-padding-block:36px 8px;padding-right:8px}
#items h3{position:sticky;top:0;margin:0;padding:11px 10px 8px;color:var(--sub);background:var(--base);border-bottom:1px solid var(--line);z-index:1}
.row{width:100%;display:grid;grid-template-columns:27px 12px auto;align-items:center;text-align:left;gap:10px;padding:10px 10px;border-radius:3px;margin:2px 0;font-size:15px}
.row[aria-pressed=true]{box-shadow:inset 3px 0 var(--hot)}
.row[aria-pressed=true] .index{color:var(--hot)}
.chip{display:inline-block;width:12px;height:12px;border-radius:50%;background:var(--shade);box-shadow:inset 0 0 0 1px #ffffff35}
#mobile{display:none}
.viewer{display:grid;grid-template-rows:minmax(0,1fr) auto;gap:12px}
.canvas{position:relative;display:grid;place-items:center;overflow:hidden;border-radius:8px;border:1px solid #464541;background:radial-gradient(ellipse at 50% 40%,#585852,#353637 61%,#252729)}
.canvas:before{content:'';position:absolute;inset:0;background-image:linear-gradient(#fff1 1px,transparent 1px),linear-gradient(90deg,#fff1 1px,transparent 1px);background-position:center;background-size:43px 43px;opacity:.48;mask-image:linear-gradient(to right,#000,transparent 47%,#000)}
.canvas:after{content:'';position:absolute;inset:20px;pointer-events:none;background:linear-gradient(#eadabf88 0 0) top left/14px 1px,linear-gradient(#eadabf88 0 0) top left/1px 14px,linear-gradient(#eadabf88 0 0) top right/14px 1px,linear-gradient(#eadabf88 0 0) top right/1px 14px,linear-gradient(#eadabf88 0 0) bottom left/14px 1px,linear-gradient(#eadabf88 0 0) bottom left/1px 14px,linear-gradient(#eadabf88 0 0) bottom right/14px 1px,linear-gradient(#eadabf88 0 0) bottom right/1px 14px;background-repeat:no-repeat}
#photo{position:absolute;inset:0;width:100%;height:100%;object-fit:contain}
.arrow{font-size:25px;line-height:1;width:42px;height:42px;border-radius:50%;border:1px solid #ffffff30;background:#1a1b1cba;display:grid;place-items:center}
.arrow:hover{background:var(--hot);color:#231d14}
.canvas .arrow{position:absolute;left:12px;top:calc(50% - 21px)}
.canvas .arrow.next{left:auto;right:12px}
#poses{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:8px}
#poses button{padding:4px 2px 6px;border:1px solid var(--line);border-radius:5px;display:flex;flex-direction:column;align-items:center;font-size:13px;color:var(--sub);background-color:var(--mat)}
#poses button:hover{background-color:#2b2b29}
#poses button[aria-pressed=true]{color:var(--hot);background-color:var(--sel);border-color:var(--hot)}
#poses img{width:100%;height:clamp(52px,8vh,90px);object-fit:contain;margin:0 0 4px}
article{display:flex;flex-direction:column;overflow:auto;padding:8px 0 0}
.line{gap:10px}
h2{margin:14px 0 10px;font-size:clamp(28px,2.5vw,42px);line-height:1.1;letter-spacing:-.9px;font-weight:650}
#description{color:var(--sub);font-size:16px;line-height:1.55;max-width:32ch}
#zoom{margin-top:18px;font-size:14px}
#zoom button{padding:8px 6px}
.extra{margin-top:26px;padding-top:20px;border-top:1px solid var(--line)}
#also{margin:9px 0}
#also button{display:grid;grid-template-columns:1fr auto;gap:6px;text-align:left;width:100%;align-items:center;padding:9px 7px;border-radius:4px}
#also .index{display:block;font-size:11px;text-transform:uppercase;letter-spacing:1px;margin-bottom:3px}
#also b{font-size:19px;font-weight:400;color:var(--hot)}
#note{font-size:13px;color:var(--sub);padding-left:7px}
.jump{margin-top:auto;justify-content:space-between;gap:8px;padding-top:22px}
.jump button{border-radius:4px;flex:1;padding:10px 3px;border:1px solid #494949;font-size:14px}
.keys{display:flex;gap:6px;align-items:center;justify-content:center;color:var(--sub);font-size:13px;margin:16px 0 3px}
kbd{border:1px solid #454646;letter-spacing:1px;border-radius:3px;padding:1px 5px;font-size:14px}
kbd:last-of-type{margin-left:10px}
@media(max-width:1130px){
 .shell{padding-inline:20px}
 main{grid-template-columns:249px minmax(0,1fr) 209px;gap:14px}
 .row{font-size:14px;gap:6px;grid-template-columns:23px 11px auto}
 #poses{gap:4px}
 .keys{font-size:12px}
}
@media(max-width:950px){
 .shell{height:auto;min-height:0;padding:0 16px 20px;gap:14px}
 header{min-height:72px}
 main{grid-template-columns:minmax(0,1fr) 40%;grid-template-areas:'nav nav' 'view detail';align-items:start;gap:16px}
 nav{grid-area:nav;display:grid;grid-template-columns:1fr 1fr;gap:12px}
 .bar,#items,.keys,#pages{display:none}
 #mobile{display:block;width:100%;min-width:0;border:1px solid #484846;border-radius:5px;background:#232424;padding:8px}
 .viewer{grid-area:view}
 .canvas{height:clamp(360px,57vh,600px)}
 article{grid-area:detail;padding:5px 0}
 article,.extra{overflow:visible}
 .jump{margin-top:16px}
}
@media(max-width:680px){
 .shell{gap:12px;padding-inline:12px}
 header{flex-wrap:wrap;padding:16px 0 12px;gap:14px}
 .identity{gap:8px}.mark{height:34px}h1{font-size:21px}
 #teams{width:100%}
 main{grid-template-columns:100%;grid-template-areas:'nav' 'view' 'detail';gap:12px}
 nav{grid-template-columns:100%;gap:8px}
 .canvas{height:clamp(302px,48vh,510px)}
 .canvas:after{inset:10px}
 .arrow{width:36px;height:36px}
 .canvas .arrow{left:6px}.canvas .arrow.next{right:6px}
 #poses button{font-size:12px;min-width:0}
 #poses img{height:50px}
 .viewer{gap:7px}
 article{position:relative}
 #zoom{order:-1;margin:0 0 15px}
 h2{margin-top:7px}#description{max-width:none;font-size:15px}
 .extra{margin-top:16px;padding-top:13px}
 .jump{margin-top:0;padding-top:15px}
}
@media(max-width:405px){#poses button{font-size:11px}#poses{gap:3px}.arrow{width:30px;height:30px}}
</style>
</head>
<body>
<div class="shell">
 <header>
  <div class="identity">
   <svg class="mark" viewBox="0 0 42 44" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2.5">
    <path d="M1 5h14a17 17 0 1 1 0 34H1V5Z M8 12h8a10 10 0 1 1 0 20H8V12Z" />
    <path d="M17 1 4 43M24 1 11 43" stroke-dasharray="4 3" stroke-width="2"/>
   </svg>
   <div><h1>Double Stitch</h1><p class="tiny">Standard Procedures &nbsp;/&nbsp; Fit review</p></div>
  </div>
  <div id="teams" class="switch" role="group" aria-label="Faction"></div>
 </header>
 <main>
  <nav aria-label="Find an item">
   <div class="bar"><span class="eyebrow">Wardrobe</span><span id="total" class="index"></span></div>
   <div id="categories" role="group" class="switch" aria-label="Category"></div>
   <div id="pages" role="group" aria-label="Jump to a menu page"></div>
   <div id="items" aria-label="Clothing selectors"></div>
   <select id="mobile" aria-label="Choose an item by menu number"></select>
  </nav>
  <section class="viewer" aria-label="Dressing room captures">
   <div class="canvas">
    <img width="512" height="608" id="photo" alt="">
    <button type="button" class="arrow" id="left" aria-label="Previous view" title="Previous view">&#8249;</button>
    <button type="button" class="arrow next" id="right" aria-label="Next view" title="Next view">&#8250;</button>
   </div>
   <div id="poses" role="group" aria-label="View angle"></div>
  </section>
  <article aria-label="Item details">
   <div aria-live="polite" aria-atomic="true">
    <div class="line"><span class="chip" id="fabric"></span><span class="eyebrow" id="location"></span></div>
    <h2 id="name"></h2>
    <p id="description"></p>
   </div>
   <div id="zoom" class="switch" role="group" aria-label="Headwear view" hidden></div>
   <section id="pairings" class="extra">
    <div class="tiny">Also shown</div>
    <div id="also"></div>
    <p id="note"></p>
   </section>
   <div class="jump">
    <button type="button" id="prev">&#8592; Previous</button>
    <button type="button" id="next">Next item &#8594;</button>
   </div>
   <p class="keys"><kbd>&#8593;&#8595;</kbd> Item <kbd>&#8592;&#8594;</kbd> View</p>
  </article>
 </main>
</div>
<noscript>Enable JavaScript in your local browser to browse the gallery.</noscript>
<script>
'use strict';
const catalog = @@CATALOG@@;
const $ = id => document.getElementById(id);
const factions = ['Zelenomash', 'SMOG'];
const categories = ['Tops', 'Pants', 'Headwear'];
const poses = ['Front', 'Left', 'Back', 'Right', 'Weapon'];
const num = i => String(i).padStart(2,'0');
const node = (tag, text, cls) => {
  const el = document.createElement(tag);
  if (text !== undefined) el.textContent = text;
  if (cls) el.className = cls;
  return el;
};
function button(label, fn, cls) {
  const btn = node('button', label, cls);
  btn.type = 'button';
  btn.addEventListener('click', fn);
  return btn;
}
function pressed(group, selected) {
  [...group.children].forEach((btn, i) => btn.setAttribute('aria-pressed', String(i === selected)));
}
function swatch(color) {
  const el = node('span', '', 'chip');
  el.style.setProperty('--shade',color);
  return el;
}
let current, active = [], view = 0, detail = false;
const memory = new Map();
const rows = new Map();
const pages = new Map();
const choose = (team, slot) => {
  const key = team + '-' + slot;
  const fallback = catalog.findIndex(item => item.team === team && item.slot === slot);
  selectItem(memory.get(key) ?? fallback);
};
factions.forEach((name, i) => {
  const b = button(name, () => choose(i, current.slot));
  b.append(node('small', catalog.filter(item => item.team === i).length));
  $('teams').append(b);
});
categories.forEach((name, i) => $('categories').append(button(name, () => choose(current.team,i))));
['Outfit','Close-up'].forEach((name,i) => $('zoom').append(button(name, () => {
  detail = i === 1;
  if (detail && view === 4) view = 0;
  drawView();
})));
poses.forEach((name,i) => {
  const b = button('', () => { view = i; drawView(); });
  b.title = i === 4 ? 'Weapon raised' : name + ' view';
  const img = node('img');
  img.alt = '';
  b.append(img,node('span',name));
  $('poses').append(b);
});
function changeList() {
  active = [];
  rows.clear();
  pages.clear();
  $('pages').replaceChildren();
  $('items').replaceChildren();
  $('mobile').replaceChildren();
  let page, section;
  catalog.forEach((item, id) => {
    if (item.team !== current.team || item.slot !== current.slot) return;
    active.push(id);
    if (item.page !== page) {
      page = item.page;
      const jump = button(page, () => selectItem(id));
      pages.set(page, jump);
      $('pages').append(jump);
      $('items').append(node('h3',page,'tiny'));
      section = node('optgroup');
      section.label = page;
      $('mobile').append(section);
    }
    const row = button('', () => selectItem(id), 'row');
    row.append(node('span',num(item.num),'index'),swatch(item.chip),node('span',item.name));
    row.title = page + ' · ' + item.name;
    $('items').append(row);
    rows.set(id,row);
    section.append(new Option(page + '  /  ' + num(item.num) + '   ' + item.name,id));
  });
}
function selectItem(id) {
  const old = current;
  current = catalog[id];
  memory.set(current.team+'-'+current.slot,id);
  if (!old || old.team !== current.team || old.slot !== current.slot) {
    detail = current.slot === 2;
    if (detail) view = 0;
    changeList();
  }
  pressed($('teams'),current.team);
  pressed($('categories'),current.slot);
  pages.forEach((el,key) => el.setAttribute('aria-pressed',String(key === current.page)));
  rows.forEach((el,key) => el.setAttribute('aria-pressed', String(key === id)));
  const row = rows.get(id), panel = $('items');
  if (panel.clientHeight) {
    const delta = row.getBoundingClientRect().top - panel.getBoundingClientRect().top;
    if (delta < 38 || delta + row.offsetHeight > panel.clientHeight) {
      panel.scrollTop += delta - panel.clientHeight / 2;
    }
  }
  $('mobile').value = id;
  $('total').textContent = catalog.length + ' additions';
  $('location').textContent = current.page + '  /  ' + categories[current.slot] + '  ' + num(current.num);
  $('name').textContent = current.name;
  $('description').textContent = current.desc;
  $('fabric').style.setProperty('--shade', current.chip);
  $('zoom').hidden = current.slot !== 2;
  drawView();
}
function drawView() {
  const near = current.slot === 2 && detail;
  const image = i => 'views/' + (near && i < 4 ? current.detail[i] : current.views[i]);
  const main = $('photo');
  main.src = image(view);
  main.alt = current.name + ' · ' + (view === 4 ? 'Weapon raised' : poses[view] + (near ? ' close-up' : ' view'));
  [...$('poses').children].forEach((btn,i) => { btn.firstChild.src = image(i); });
  pressed($('poses'),view);
  pressed($('zoom'),near && view !== 4 ? 1 : 0);
  const also = $('also');
  also.replaceChildren();
  const ids = current.also[view === 4 ? 1 : 0];
  $('pairings').hidden = ids.length === 0;
  ids.forEach(id => {
    const item = catalog[id];
    const b = button('', () => selectItem(id));
    const label = node('span');
    label.append(node('span',categories[item.slot] + ' ' + num(item.num),'index'), node('span',item.name));
    b.append(label,node('b','›'));
    also.append(b);
  });
  $('note').textContent = view === 4 ? 'The weapon pose can pair this piece with different clothing.' :
    near ? 'Choose Outfit to see the full set.' : 'Numbers match the Customize menu.';
}
function stepItem(delta) {
  const i = active.indexOf(catalog.indexOf(current));
  const moveFocus = $('items').contains(document.activeElement);
  const next = active[(i + delta + active.length) % active.length];
  selectItem(next);
  if (moveFocus) rows.get(next).focus({preventScroll:true});
}
function stepView(delta) {
  view = (view + delta + poses.length) % poses.length;
  drawView();
}
$('mobile').addEventListener('change', e => selectItem(Number(e.target.value)));
$('prev').onclick = () => stepItem(-1);
$('next').onclick = () => stepItem(1);
$('left').onclick = () => stepView(-1);
$('right').onclick = () => stepView(1);
document.addEventListener('keydown', event => {
  if (event.altKey || event.ctrlKey || event.metaKey || event.target.tagName === 'SELECT') return;
  const action = {ArrowLeft:() => stepView(-1), ArrowRight:() => stepView(1),
                  ArrowUp:() => stepItem(-1), ArrowDown:() => stepItem(1)}[event.key];
  if (action) { event.preventDefault(); action(); }
});
const start = window.location.hash === '#silly' ? catalog.findIndex(item => item.page === 'Silly') :
  window.location.hash === '#whirlybird' ? catalog.findIndex(item => item.team === 0 && item.slot === 2 && item.num === 13) : 0;
selectItem(Math.max(0,start));
</script>
</body>
</html>
"""

if __name__ == "__main__":
    main()
