import createLineageResources from "./lineage-resources.js";

const status = document.querySelector("#status");
const canvas = document.querySelector("#preview");
const ctx = canvas.getContext("2d");
let wasm;
let pakPointer = 0;
let pakCount = 0;
const say = (s) => { status.textContent = s; };

async function readFile(input) {
  const f = document.querySelector(input).files[0];
  if (!f) return null;
  return new Uint8Array(await f.arrayBuffer());
}
function alloc(bytes) {
  const ptr = wasm._malloc(bytes.length);
  wasm.HEAPU8.set(bytes, ptr);
  return ptr;
}
function drawDecodedImage() {
  const w = wasm._l1_image_width(), h = wasm._l1_image_height();
  if (!w || !h) return "沒有可顯示的影像";
  const ptr = wasm._l1_image_pixels();
  const data = new Uint8ClampedArray(w * h * 4);
  data.set(wasm.HEAPU8.subarray(ptr, ptr + w * h * 4));
  const tmp = document.createElement("canvas");
  tmp.width = w; tmp.height = h;
  tmp.getContext("2d").putImageData(new ImageData(data, w, h), 0, 0);
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  const scale = Math.min(canvas.width / w, canvas.height / h, 4);
  const dw = w * scale, dh = h * scale;
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(tmp, (canvas.width - dw) / 2, (canvas.height - dh) / 2, dw, dh);
  return `影像：${w} × ${h}，錨點偏移 ${wasm._l1_image_offset_x()}, ${wasm._l1_image_offset_y()}`;
}

function drawS32GroundMap() {
  const mapCanvas = document.createElement("canvas");
  mapCanvas.width = 3072; mapCanvas.height = 1536;
  const mapCtx = mapCanvas.getContext("2d");
  mapCtx.imageSmoothingEnabled = false;
  const groups = new Map();
  const count = wasm._l1_s32_ground_count();
  for (let i = 0; i < count; i++) {
    const value = wasm._l1_s32_ground_tile(i);
    if (value === 0xFFFFFFFF) continue;
    const set = value >>> 8, tile = value & 255;
    if (!groups.has(set)) groups.set(set, []);
    groups.get(set).push({ i, tile });
  }
  const lookup = wasm._malloc(128);
  let drawn = 0, missing = [];\n  const tileCanvas = document.createElement("canvas");\n  const tileCtx = tileCanvas.getContext("2d");
  for (const [set, entries] of groups) {
    const name = set + ".til";
    const bytes = new TextEncoder().encode(name + "\0");
    wasm.HEAPU8.set(bytes, lookup);
    const pakIndex = wasm._l1_pak_find_name(lookup);
    if (pakIndex < 0) { missing.push(name); continue; }
    const ptr = wasm._l1_pak_entry_data(pakIndex);
    const size = wasm._l1_pak_entry_size(pakIndex);
    if (!wasm._l1_til_open(ptr, size)) { missing.push(name + "（解碼失敗）"); continue; }
    for (const item of entries) {
      const cell = Math.floor(item.i / 2);
      const half = item.i & 1;
      const x = cell % 64, y = Math.floor(cell / 64);
      if (!wasm._l1_til_decode(item.tile, half)) continue;
      const w = wasm._l1_image_width(), h = wasm._l1_image_height();
      const p = wasm._l1_image_pixels();
      if (!w || !h || !p) continue;
      const pixels = new Uint8ClampedArray(w * h * 4);
      pixels.set(wasm.HEAPU8.subarray(p, p + w * h * 4));
      const tileCanvas = document.createElement("canvas");
      tileCanvas.width = w; tileCanvas.height = h;
      tileCanvas.getContext("2d").putImageData(new ImageData(pixels, w, h), 0, 0);
      const sx = (x + y) * 24 + (half ? 24 : 0) + wasm._l1_image_offset_x();
      const sy = (y - x) * 12 + 768 + wasm._l1_image_offset_y();
      mapCtx.drawImage(tileCanvas, sx, sy);
      drawn++;
    }
  }
  wasm._free(lookup);
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(mapCanvas, 0, 0, 3072, 1536, 0, 64, 768, 384);
  return "原始 S32 地面預覽：成功繪製 " + drawn + " 片半格；缺少圖塊集：" + (missing.join("、") || "無");
}
\nasync function run() {
  if (!wasm) wasm = await createLineageResources();
  const messages = [];
  const idx = await readFile("#idx");
  const pak = await readFile("#pak");
  if (idx && pak) {
    const ip = alloc(idx), pp = alloc(pak);
    pakCount = wasm._l1_pak_open(ip, idx.length, pp, pak.length, Number(document.querySelector("#encrypted").value));
    pakPointer = pakCount > 0 ? 1 : 0;
    wasm._free(pp);
    messages.push("IDX／PAK：" + (pakCount > 0 ? "開啟成功" : "開啟失敗") + "，有效索引 " + pakCount);
    if (pakCount > 0) {
      const namePtr = wasm._malloc(64);
      const names = [];
      for (let i = 0; i < Math.min(pakCount, 20); i++) {
        wasm._l1_pak_entry_name(i, namePtr, 64);
        names.push(i + ": " + wasm.UTF8ToString(namePtr) + "（" + wasm._l1_pak_entry_size(i) + " bytes）");
      }
      wasm._free(namePtr);
      messages.push("前 20 筆資源：\n" + names.join("\n"));
    }
    wasm._free(ip);
  } else if (idx || pak) messages.push("IDX 與 PAK 必須成對選取。");
  const spr = await readFile("#spr");
  if (spr) {
    const p = alloc(spr);
    const n = wasm._l1_spr_frame_count(p, spr.length);
    const ok = wasm._l1_spr_open(p, spr.length);
    messages.push(`SPR：${ok ? "開啟成功" : "開啟失敗"}，影格數 ${n}`);
    if (ok && n && wasm._l1_spr_decode_frame(0)) messages.push(drawDecodedImage());
    wasm._free(p);
  }
  const til = await readFile("#til");
  if (til) {
    const p = alloc(til);
    const ok = wasm._l1_til_open(p, til.length);
    const n = wasm._l1_til_count();
    messages.push(`TIL：${ok ? "開啟成功" : "開啟失敗"}，圖塊數 ${n}`);
    if (ok && n && wasm._l1_til_decode(0, 0)) messages.push("第一個地圖圖塊已成功解碼；" + drawDecodedImage());
    wasm._free(p);
  }
  const s32 = await readFile("#s32");
  if (s32) {
    const p = alloc(s32);
    const bx = Number(document.querySelector("#bx").value) || 0;
    const by = Number(document.querySelector("#by").value) || 0;
    const ok = wasm._l1_s32_open(p, s32.length, bx, by);
    messages.push(`S32：${ok ? "解析成功" : "解析失敗"}`);
    if (ok) {
      const groundCount = wasm._l1_s32_ground_count();
      const objectTileCount = wasm._l1_s32_object_tile_count();
      const tileSets = new Set();
      for (let i = 0; i < groundCount; i++) { const n = wasm._l1_s32_ground_tileset(i); if (n !== 0xFFFFFFFF) tileSets.add(n); }
      for (let i = 0; i < objectTileCount; i++) { const n = wasm._l1_s32_object_tileset(i); if (n !== 0xFFFFFFFF) tileSets.add(n); }
      const needed = [...tileSets].sort((a,b) => a-b).map(n => `${n}.til`);
      messages.push(`地面資料：${groundCount} 個半格；地圖物件：${wasm._l1_s32_object_count()} 組；物件圖塊：${objectTileCount}；傳送點：${wasm._l1_s32_portal_count()}`);
      const lookup = wasm._malloc(128);
      const matches = needed.map(file => {
        const bytes = new TextEncoder().encode(file + "\0");
        wasm.HEAPU8.set(bytes, lookup);
        const index = wasm._l1_pak_find_name(lookup);
        return index >= 0 ? file + " → PAK #" + index + "（" + wasm._l1_pak_entry_size(index) + " bytes）" : file + " → 未找到";
      });
      wasm._free(lookup);
      messages.push(`此 S32 參照的 TIL 圖塊集（${needed.length} 組）：\\n${matches.join("\\n") || "無"}`);\n      if (pakCount > 0) messages.push(drawS32GroundMap());
    }
    wasm._free(p);
  }
  say(messages.length ? messages.join("\n") : "請至少選擇一個資源檔。");
}
document.querySelector("#decodeEntry").addEventListener("click", () => {
  try {
    if (!wasm || !pakPointer || pakCount <= 0) throw new Error("請先選取 IDX／PAK 並執行載入。");
    const i = Number(document.querySelector("#entryIndex").value);
    if (!Number.isInteger(i) || i < 0 || i >= pakCount) throw new Error("資源索引超出範圍。");
    const ptr = wasm._l1_pak_entry_data(i), size = wasm._l1_pak_entry_size(i);
    const kind = document.querySelector("#entryType").value;
    let ok = false, msg = "";
    if (kind === "spr") {
      const n = wasm._l1_spr_frame_count(ptr, size);
      ok = wasm._l1_spr_open(ptr, size) && n > 0 && wasm._l1_spr_decode_frame(0);
      msg = "PAK 第 " + i + " 筆 SPR：" + (ok ? "成功" : "失敗") + "；影格數 " + n;
    } else if (kind === "til") {
      ok = wasm._l1_til_open(ptr, size);
      const n = wasm._l1_til_count();
      ok = ok && n > 0 && wasm._l1_til_decode(0, 0);
      msg = "PAK 第 " + i + " 筆 TIL：" + (ok ? "成功" : "失敗") + "；圖塊數 " + n;
    } else {
      const bx = Number(document.querySelector("#bx").value) || 0;
      const by = Number(document.querySelector("#by").value) || 0;
      ok = wasm._l1_s32_open(ptr, size, bx, by);
      msg = "PAK 第 " + i + " 筆 S32：" + (ok ? "成功" : "失敗") + "；地面 " + wasm._l1_s32_ground_count() + "、物件 " + wasm._l1_s32_object_count();
    }
    if (kind !== "s32" && ok) msg += "\n" + drawDecodedImage();
    say(msg);
  } catch (e) { say("解碼錯誤：" + (e?.message || e)); }
});
document.querySelector("#decode").addEventListener("click", () => {
  say("正在解碼…");
  run().catch(e => say("解碼錯誤：" + (e?.message || e)));
});
createLineageResources().then(m => { wasm = m; say("WASM 解碼器載入成功。請選擇資源檔。"); })
  .catch(e => say("WASM 載入失敗：" + (e?.message || e)));
