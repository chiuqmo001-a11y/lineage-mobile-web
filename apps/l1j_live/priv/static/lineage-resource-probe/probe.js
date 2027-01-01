import createLineageResources from "./lineage-resources.js";

const status = document.querySelector("#status");
const canvas = document.querySelector("#preview");
const ctx = canvas.getContext("2d");
let wasm;
let pakPointer = 0;
let pakCount = 0;
let activeSprFrameCount = 0;
let animationTimer = null;
const say = (s) => { status.textContent = s; };\n
const RESOURCE_DB = "lineage-local-resources";
function openResourceDB() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(RESOURCE_DB, 2);
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains("archives")) db.createObjectStore("archives", { keyPath: "name" });
      if (!db.objectStoreNames.contains("settings")) db.createObjectStore("settings", { keyPath: "key" });\n      if (!db.objectStoreNames.contains("maps")) db.createObjectStore("maps", { keyPath: "name" });
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}
async function saveLocalMap(name, blob, bx, by) {\n  const db = await openResourceDB();\n  await new Promise((resolve, reject) => {\n    const tx = db.transaction("maps", "readwrite");\n    tx.objectStore("maps").put({ name, blob, bx, by });\n    tx.oncomplete = resolve; tx.onerror = () => reject(tx.error);\n  });\n  db.close();\n}\nasync function saveLocalArchives(pairs, encrypted) {
  const db = await openResourceDB();
  await new Promise((resolve, reject) => {
    const tx = db.transaction(["archives", "settings"], "readwrite");
    const store = tx.objectStore("archives");
    store.clear();
    for (const [name, pair] of pairs) store.put({ name, idx: pair.idx, pak: pair.pak });
    tx.objectStore("settings").put({ key: "encrypted", value: encrypted });
    tx.oncomplete = resolve;
    tx.onerror = () => reject(tx.error);
    tx.onabort = () => reject(tx.error);
  });
  db.close();
}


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
function drawDecodedImage(frame = 0) {
  if (!wasm._l1_spr_decode_frame(frame)) return `SPR 影格 ${frame} 解碼失敗`;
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

let spriteTableLoaded = false;
async function loadSpriteTable() {
  if (spriteTableLoaded) return true;
  const response = await fetch("./sprite_table.txt");
  if (!response.ok) throw new Error("無法載入 sprite_table.txt");
  const bytes = new Uint8Array(await response.arrayBuffer());
  const ptr = alloc(bytes);
  let ok = 0;
  try { ok = wasm._l1_sprite_table_open(ptr, bytes.length); }
  finally { wasm._free(ptr); }
  if (!ok) throw new Error("原生 sprite_table 解析失敗");
  spriteTableLoaded = true;
  return true;
}
function spriteBlendModeFor(gfx) {
  return wasm._l1_sprite_blend_mode(gfx);
}
function clothingGfxFor(bodyGfx) {
  const count = Math.min(3, wasm._l1_sprite_clothing_count(bodyGfx));
  return Array.from({length:count}, (_, i) => wasm._l1_sprite_clothing_gfx(bodyGfx, i));
}

function actionFrames(gfx, action) {
  const count = wasm._l1_sprite_action_count(gfx, action);
  const speed = Math.max(1, wasm._l1_sprite_action_range_info(gfx, action, 2));
  const directional = wasm._l1_sprite_action_range_info(gfx, action, 1) !== 0;
  const frames = [];
  for (let i = 0; i < count; i++) {
    frames.push({
      sub: wasm._l1_sprite_action_frame_info(gfx, action, i, 0),
      frame: wasm._l1_sprite_action_frame_info(gfx, action, i, 1),
      duration: Math.max(0, wasm._l1_sprite_action_frame_info(gfx, action, i, 2)),
      speed, directional
    });
  }
  return frames;
}
function openSpriteSubFromPak(gfx, sub) {
  if (!pakPointer || pakCount <= 0) return 0;
  const namePtr = wasm._malloc(64);
  const name = new TextEncoder().encode(String(gfx) + "-" + String(sub) + ".spr\0");
  wasm.HEAPU8.set(name, namePtr);
  const index = wasm._l1_pak_find_name(namePtr);
  wasm._free(namePtr);
  if (index < 0) return 0;
  const ptr = wasm._l1_pak_entry_data(index);
  const size = wasm._l1_pak_entry_size(index);
  if (!ptr || !size || !wasm._l1_spr_open(ptr, size)) return 0;
  activeSprFrameCount = wasm._l1_spr_frame_count(ptr, size);
  activeSpriteSub = sub;
  return activeSprFrameCount;
}
function stopActionPreview() {
  if (animationTimer !== null) clearTimeout(animationTimer);
  animationTimer = null;
}
function playActionPreview() {
  stopActionPreview();
  if (!wasm || activeSpriteGfx === null || activeSpriteSub === null || activeSprFrameCount <= 0) {
    say("請先載入角色 SPR（檔名需為 GFX-方向.spr）。");
    return;
  }
  const action = Number(document.querySelector("#actionSelect").value);
  const frames = actionFrames(activeSpriteGfx, action);
  if (!frames.length) {
    say("這個 GFX 沒有此動作的原生影格資料。");
    return;
  }
  const heading = frames[0].directional ? Math.max(0, activeSpriteSub - frames[0].sub) : 0;
  let index = 0;
  const tick = () => {
    const f = frames[index];
    const targetSub = f.sub + (f.directional ? heading : 0);
    let opened = 0;
    if (targetSub !== activeSpriteSub) opened = openSpriteSubFromPak(activeSpriteGfx, targetSub);
    const valid = (opened > 0 || targetSub === activeSpriteSub) && f.frame < activeSprFrameCount;
    const msg = valid ? drawDecodedImage(f.frame)
      : "找不到或無法解碼子圖 " + targetSub + " 的影格 " + f.frame + "（請確認已載入對應 PAK／IDX）";
    const ms = f.duration * 1000 / f.speed;
    status.textContent = "動作預覽：" + document.querySelector("#actionSelect").selectedOptions[0].text +
      "；sub " + targetSub + "；frame " + f.frame + "；" + f.duration + " ticks / " + ms.toFixed(1) + " ms\n" + msg;
    index = (index + 1) % frames.length;
    animationTimer = setTimeout(tick, Math.max(1, ms));
  };
  tick();
}
function describeSpriteActions(gfx) {
  if (!wasm._l1_sprite_action_count || !wasm._l1_sprite_action_frame_info) return "動作表 API 尚未載入";
  const labels = [[3,"待機"],[0,"走路"],[1,"攻擊"],[2,"受傷"],[8,"死亡"]];
  return labels.map(([action,label]) => {
    const count = wasm._l1_sprite_action_count(gfx, action);
    if (!count) return label + "：無資料";
    const range = wasm._l1_sprite_action_range_info(gfx, action, 0);
    const directional = wasm._l1_sprite_action_range_info(gfx, action, 1);
    const speed = wasm._l1_sprite_action_range_info(gfx, action, 2);
    const frames = Array.from({length:Math.min(count,4)}, (_,i) => {
      const sub = wasm._l1_sprite_action_frame_info(gfx, action, i, 0);
      const frame = wasm._l1_sprite_action_frame_info(gfx, action, i, 1);
      const duration = wasm._l1_sprite_action_frame_info(gfx, action, i, 2);
      return "sub"+sub+"/frame"+frame+"("+duration+"t)";
    });
    return label+"："+range+"格，"+(directional?"方向動作":"固定方向")+"，速度"+speed+"；"+frames.join("、");
  }).join("\n");
}

let activeSpriteGfx = null;
let activeSpriteSub = null;
function captureSprParts(frame, subLayer, playerX, playerY, blendMode = 0) {
  const parts = [];
  if (!wasm._l1_spr_decode_frame(frame)) return parts;
  const count = wasm._l1_spr_frame_tile_count(frame);
  for (let part = 0; part < count; part++) {
    const ox = wasm._l1_spr_frame_tile_info(frame, part, 4) | 0;
    const oy = wasm._l1_spr_frame_tile_info(frame, part, 5) | 0;
    const layer = wasm._l1_spr_frame_tile_info(frame, part, 2);
    const cellOx = wasm._l1_spr_frame_tile_info(frame, part, 8) | 0;
    const cellOy = wasm._l1_spr_frame_tile_info(frame, part, 9) | 0;
    if (layer === 0xFFFFFFFF || !wasm._l1_spr_decode_frame_tile(frame, part)) return [];
    const w = wasm._l1_image_width(), h = wasm._l1_image_height(), ptr = wasm._l1_image_pixels();
    if (!w || !h || !ptr) return [];
    const pixels = new Uint8ClampedArray(w * h * 4);
    pixels.set(wasm.HEAPU8.subarray(ptr, ptr + w * h * 4));
    const sx = (playerX + playerY) * 24 + cellOx, sy = (playerY - playerX) * 12 + 768 + cellOy;
    const row = Math.max(0, Math.min(1023, Math.floor(sy / 12) + 512));
    const col = Math.max(0, Math.min(1023, Math.floor(sx / 24) + 512));
    parts.push({kind:"playerpart",x:playerX,y:playerY,layer,
      depth:(((row*1024+col)*256+Math.min(layer,255))*16)+subLayer,
      subLayer,w,h,ox,oy,pixels,blendMode});
  }
  return parts;
}

async function drawS32GroundMap() {
  const mapCanvas=document.createElement("canvas");
  mapCanvas.width=3072; mapCanvas.height=1536;
  const mapCtx=mapCanvas.getContext("2d");
  mapCtx.imageSmoothingEnabled=false;
  const groups=new Map();
  const add=(value,x,y,half,layer,base,gid=0xFFFFFFFF)=>{
    if(value===0xFFFFFFFF)return;
    const set=value>>>8,tile=value&255;
    if(!groups.has(set))groups.set(set,[]);
    groups.get(set).push({tile,x,y,half,layer,base,set,gid});
  };
  const playerX=Number(document.querySelector("#playerX").value)||0;
  const playerY=Number(document.querySelector("#playerY").value)||0;
  const roofFade=new Map();
  for(let i=0,n=wasm._l1_s32_roof_count();i<n;i++){
    if(wasm._l1_s32_roof(i,0)===playerX&&wasm._l1_s32_roof(i,1)===playerY)
      roofFade.set(wasm._l1_s32_roof(i,2),wasm._l1_s32_roof(i,3));
  }
  const objectGid=new Uint32Array(wasm._l1_s32_object_tile_count());
  objectGid.fill(0xFFFFFFFF);
  for(let i=0,n=wasm._l1_s32_object_count();i<n;i++){
    const first=wasm._l1_s32_object_group_start(i),count=wasm._l1_s32_object_group_size(i),gid=wasm._l1_s32_object_group_id(i);
    for(let j=0;j<count&&first+j<objectGid.length;j++)objectGid[first+j]=gid;
  }
  const groundCount=wasm._l1_s32_ground_count();
  for(let i=0;i<groundCount;i++){
    const cell=Math.floor(i/2),half=i&1;
    add(wasm._l1_s32_ground_tile(i),cell%64,Math.floor(cell/64),half,0,0);
  }
  const objectCount=wasm._l1_s32_object_tile_count();
  let groundObjects=0,raisedObjects=0;
  for(let i=0;i<objectCount;i++){
    const xh=wasm._l1_s32_object_tile(i,0),y=wasm._l1_s32_object_tile(i,1);
    const layer=wasm._l1_s32_object_tile(i,2),base=wasm._l1_s32_object_tile(i,3);
    add(wasm._l1_s32_object_tile(i,4),Math.floor(xh/2),y,xh&1,layer,base,objectGid[i]);
    if(layer<=15)groundObjects++;else raisedObjects++;
  }
  const all=[];
  for(const items of groups.values())all.push(...items);
  // Match the upstream clave_celda ordering: screen row, screen column, layer, sub-layer.
  const cellDepth=(x,y,half,layer,sub)=>{
    const sx=(x+y)*24+(half?24:0),sy=(y-x)*12;
    const row=Math.max(0,Math.min(1023,Math.floor(sy/12)+512));
    const col=Math.max(0,Math.min(1023,Math.floor(sx/24)+512));
    return (((row*1024+col)*256+Math.min(layer,255))*16)+(sub&15);
  };
  let playerParts=0;
  if (wasm._l1_spr_frame_tile_count && wasm._l1_spr_frame_tile_info && wasm._l1_spr_decode_frame_tile) {
    let spriteTable = null;
    if (activeSpriteGfx !== null) {
      try { await loadSpriteTable();
      spriteTable = true; }
      catch (error) { console.warn("Sprite attribute table unavailable:", error); }
    }
    const bodyBlend = spriteTable ? spriteBlendModeFor(activeSpriteGfx) : 0;
    const bodyParts = captureSprParts(0, 4, playerX, playerY, bodyBlend);
    all.push(...bodyParts);
    playerParts += bodyParts.length;
    if (bodyParts.length && spriteTable && activeSpriteGfx !== null && activeSpriteSub !== null && pakCount > 0) {
      try {
        const clothingIds = clothingGfxFor(activeSpriteGfx);
        if (clothingIds.length) {
          const pendingLayers = [];
          let complete = true;
          for (const clothingGfx of clothingIds.slice(0, 3)) {
            const fileName = clothingGfx + "-" + activeSpriteSub + ".spr";
            const namePtr = wasm._malloc(fileName.length + 1);
            wasm.HEAPU8.set(new TextEncoder().encode(fileName + "\0"), namePtr);
            const entry = wasm._l1_pak_find_name(namePtr);
            wasm._free(namePtr);
            if (entry < 0) { complete = false; break; }
            const dataPtr = wasm._l1_pak_entry_data(entry), dataSize = wasm._l1_pak_entry_size(entry);
            const frameCount = wasm._l1_spr_frame_count(dataPtr, dataSize);
            if (frameCount <= 0 || !wasm._l1_spr_open(dataPtr, dataSize)) { complete = false; break; }
            const blendMode = spriteBlendModeFor(clothingGfx);
            const layerParts = captureSprParts(0, 5 + pendingLayers.length, playerX, playerY, blendMode);
            if (!layerParts.length) { complete = false; break; }
            pendingLayers.push(layerParts);
          }
          if (complete && pendingLayers.length === clothingIds.length) {
            for (const layer of pendingLayers) { all.push(...layer); playerParts += layer.length; }
          }
        }
      } catch (error) { console.warn("Clothing SPR layers could not be loaded:", error); }
    }
  }
  for(const item of all){
    // SPR parts already carry their own pixel offset and original layer depth.
    // Do not collapse them back to the character anchor cell.
    if(item.kind==="playerpart") continue;
    item.depth=item.layer<=15
      ? ((item.layer+1)*2097152+Math.max(0,(item.y-item.x)+(1<<20)))
      : cellDepth(item.x,item.y,item.half,item.layer,12);
  }
  // A diagnostic player-foot marker is inserted at original body layer 18/sub-layer 4.
  if(playerParts===0) all.push({kind:"player",x:playerX,y:playerY,half:0,layer:18,depth:cellDepth(playerX,playerY,0,18,4)});
  all.sort((a,b)=>{
    const ag=a.kind==="playerpart"||a.layer>15?1:0,bg=b.kind==="playerpart"||b.layer>15?1:0;
    return ag-bg||a.depth-b.depth;
  });
  const lookup=wasm._malloc(128),pakIndex=new Map(),decoded=new Map(),missing=new Set();
  let drawn=0;
  const tileCanvas=document.createElement("canvas"),tileCtx=tileCanvas.getContext("2d");
  // Decode in TIL-set batches so an interleaved draw order does not reopen the same TIL repeatedly.
  for(const [set,items] of groups){
    const bytes=new TextEncoder().encode(set+".til\0");
    wasm.HEAPU8.set(bytes,lookup);
    const index=wasm._l1_pak_find_name(lookup);
    pakIndex.set(set,index);
    if(index<0){missing.add(set+".til");continue;}
    const ptr=wasm._l1_pak_entry_data(index),size=wasm._l1_pak_entry_size(index);
    if(!wasm._l1_til_open(ptr,size)){missing.add(set+".til（無法解析）");continue;}
    const unique=new Set();
    for(const item of items){
      const key=item.set+":"+item.tile+":"+item.half;
      if(unique.has(key))continue;
      unique.add(key);
      if(!wasm._l1_til_decode(item.tile,item.half))continue;
      const w=wasm._l1_image_width(),h=wasm._l1_image_height(),p=wasm._l1_image_pixels();
      if(!w||!h||!p)continue;
      const mode=wasm._l1_til_blend_mode(item.tile);
      const pixels=new Uint8ClampedArray(w*h*4);
      pixels.set(wasm.HEAPU8.subarray(p,p+w*h*4));
      if(mode===3) for(let q=3;q<pixels.length;q+=4) pixels[q]=Math.round(pixels[q]*0.5);
      decoded.set(key,{w,h,pixels,mode,ox:wasm._l1_image_offset_x(),oy:wasm._l1_image_offset_y()});
    }
  }
  // Draw in the original screen-depth order, using the predecoded cache.
  for(const item of all){
    if(item.kind==="playerpart"){
      const partCanvas=document.createElement("canvas");
      partCanvas.width=item.w;partCanvas.height=item.h;
      partCanvas.getContext("2d").putImageData(new ImageData(item.pixels,item.w,item.h),0,0);
      if (item.blendMode !== 1) {
        mapCtx.globalCompositeOperation=({0:"source-over",2:"screen",3:"source-over",4:"multiply",5:"lighter"})[item.blendMode]||"source-over";
        mapCtx.globalAlpha=item.blendMode===3?0.5:1;
        mapCtx.drawImage(partCanvas,(item.x+item.y)*24+item.ox,(item.y-item.x)*12+768+item.oy);
        mapCtx.globalAlpha=1; mapCtx.globalCompositeOperation="source-over"; drawn++;
      }
      continue;
    }
    if(item.kind==="player"){
      const px=(item.x+item.y)*24-7,py=(item.y-item.x)*12+768;
      mapCtx.fillStyle="#35d6ff";
      mapCtx.strokeStyle="#102b3a";
      mapCtx.lineWidth=2;
      mapCtx.beginPath();
      mapCtx.ellipse(px,py-13,7,7,0,0,Math.PI*2);
      mapCtx.fill();mapCtx.stroke();
      mapCtx.fillRect(px-5,py-7,10,13);
      mapCtx.strokeRect(px-5,py-7,10,13);
      mapCtx.fillRect(px-7,py+5,5,7);mapCtx.fillRect(px+2,py+5,5,7);
      drawn++;
      continue;
    }
    const tile=decoded.get(item.set+":"+item.tile+":"+item.half);
    if(!tile||tile.mode===1)continue;
    tileCanvas.width=tile.w;tileCanvas.height=tile.h;
    tileCtx.putImageData(new ImageData(tile.pixels,tile.w,tile.h),0,0);
    const sx=(item.x+item.y)*24+(item.half?24:0)+tile.ox;
    const sy=(item.y-item.x)*12+768+tile.oy;
    mapCtx.globalCompositeOperation=({0:"source-over",2:"screen",3:"source-over",4:"multiply",5:"lighter"})[tile.mode]||"source-over";
    const roofType=roofFade.get(item.gid);
    mapCtx.globalAlpha=roofType===undefined?1:(roofType===1?0:0.5);
    mapCtx.drawImage(tileCanvas,sx,sy);
    mapCtx.globalAlpha=1;
    mapCtx.globalCompositeOperation="source-over";
    drawn++;
  }
  wasm._free(lookup);
  ctx.clearRect(0,0,canvas.width,canvas.height);
  ctx.imageSmoothingEnabled=false;
  ctx.drawImage(mapCanvas,0,0,3072,1536,0,64,768,384);
  return "S32 地圖預覽：地面 "+groundCount+" 片；物件 "+objectCount+" 片（貼地 "+groundObjects+"、立體 "+raisedObjects+"）；屋頂群組 "+roofFade.size+" 組（SPR 原始組成區塊 "+playerParts+" 片；角色格 "+playerX+","+playerY+")；成功繪製 "+drawn+" 片；缺少圖塊集："+([...missing].join("、")||"無");
}


async function run() {
  if (!wasm) wasm = await createLineageResources();
  const messages = [];
  const archiveFiles = [...(document.querySelector("#archives")?.files || [])];
  const archiveMap = new Map();
  for (const file of archiveFiles) {
    const match = file.name.match(/^(.*)\.(idx|pak)$/i);
    if (!match) continue;
    const key = match[1].toLowerCase();
    if (!archiveMap.has(key)) archiveMap.set(key, {});
    archiveMap.get(key)[match[2].toLowerCase()] = file;
  }
  const archivePairs = [...archiveMap.entries()]
    .filter(([, pair]) => pair.idx && pair.pak)
    .sort(([a], [b]) => a.localeCompare(b));
  const unmatched = [...archiveMap.entries()].filter(([, pair]) => !pair.idx || !pair.pak);
  if (archiveFiles.length) {
    if (!archivePairs.length) messages.push("多資源包未載入：請把同名 IDX 與 PAK 成對選取。");
    else {
      try { await saveLocalArchives(archivePairs.map(([name, pair]) => [name, pair]), Number(document.querySelector("#encrypted").value)); messages.push("已保存到此 iPhone 瀏覽器本機資源庫，不會上傳。"); } catch (error) { messages.push("本機保存失敗（本頁仍可使用）：" + error.message); }\n      pakCount = 0;
      pakPointer = 0;
      const encrypted = Number(document.querySelector("#encrypted").value);
      const loaded = [];
      for (let i = 0; i < archivePairs.length; i++) {
        const [base, pair] = archivePairs[i];
        const [idxBytes, pakBytes] = await Promise.all([
          pair.idx.arrayBuffer().then(b => new Uint8Array(b)),
          pair.pak.arrayBuffer().then(b => new Uint8Array(b))
        ]);
        const ip = alloc(idxBytes), pp = alloc(pakBytes);
        let count = 0;
        try {
          count = i === 0
            ? wasm._l1_pak_open(ip, idxBytes.length, pp, pakBytes.length, encrypted)
            : wasm._l1_pak_append(ip, idxBytes.length, pp, pakBytes.length, encrypted);
        } finally { wasm._free(ip); wasm._free(pp); }
        if (count > 0) {
          pakCount = count;
          pakPointer = 1;
          loaded.push(base + "（累計索引 " + count + "）");
        } else messages.push(base + "：IDX／PAK 解析失敗");
      }
      if (unmatched.length) messages.push("未配對檔案略過：" + unmatched.map(([name]) => name).join("、"));
      messages.push("多資源包載入：" + loaded.length + "/" + archivePairs.length + " 組成功；" + (pakPointer ? "總索引 " + wasm._l1_pak_count() : "沒有有效索引"));
    }
  } else {
    const idx = await readFile("#idx");
    const pak = await readFile("#pak");
    if (idx && pak) {
      const ip = alloc(idx), pp = alloc(pak);
      pakCount = wasm._l1_pak_open(ip, idx.length, pp, pak.length, Number(document.querySelector("#encrypted").value));
      pakPointer = pakCount > 0 ? 1 : 0;
      wasm._free(pp);
      messages.push("IDX／PAK：" + (pakCount > 0 ? "開啟成功" : "開啟失敗") + "，有效索引 " + pakCount);
      wasm._free(ip);
    } else if (idx || pak) messages.push("IDX 與 PAK 必須成對選取。");
  }
  if (pakPointer && pakCount > 0) {
    const total = wasm._l1_pak_count();
    const namePtr = wasm._malloc(96);
    const names = [];
    for (let i = 0; i < Math.min(total, 20); i++) {
      wasm._l1_pak_entry_name(i, namePtr, 96);
      names.push(i + ": " + wasm.UTF8ToString(namePtr) + "（" + wasm._l1_pak_entry_size(i) + " bytes）");
    }
    wasm._free(namePtr);
    messages.push("前 20 筆資源：\n" + names.join("\n"));
  }
  const spr = await readFile("#spr");
  const sprInput = document.querySelector("#spr").files[0];
  if (sprInput) {
    const match = sprInput.name.match(/^(\d+)-(\d+)\.spr$/i);
    if (match) {
      activeSpriteGfx = Number(match[1]);
      activeSpriteSub = Number(match[2]);
      try {
        const table = await loadSpriteTable();
        const clothes = clothingGfxFor(Number(match[1]));
        messages.push("SPR 服裝屬性 105：角色 GFX " + match[1] + " → " + (clothes.length ? clothes.join("、") : "此角色沒有服裝層資料"));
        messages.push("原生動作表（sprite_table）：\n" + describeSpriteActions(Number(match[1])));
      } catch (error) {
        messages.push("服裝資料表：" + error.message);
      }
    } else {
      messages.push("服裝層查找：請使用「角色GFX-方向子圖.spr」檔名，才能定位 sprite_table 的 105 號屬性。");
    }
  }
  if (spr) {
    const p = alloc(spr);
    const n = wasm._l1_spr_frame_count(p, spr.length);
    const ok = wasm._l1_spr_open(p, spr.length);
    messages.push(`SPR：${ok ? "開啟成功" : "開啟失敗"}，影格數 ${n}`);
    activeSprFrameCount = ok ? n : 0;
    if (ok && n) messages.push(drawDecodedImage(0));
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
      messages.push(`此 S32 參照的 TIL 圖塊集（${needed.length} 組）：\n${matches.join("\n") || "無"}`);
      if (pakCount > 0) messages.push(await drawS32GroundMap());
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
document.querySelector("#playAction").addEventListener("click", () => playActionPreview());
document.querySelector("#stopAction").addEventListener("click", () => stopActionPreview());
document.querySelector("#decode").addEventListener("click", () => {
  stopActionPreview();
  say("正在解碼…");
  run().catch(e => say("解碼錯誤：" + (e?.message || e)));
});
createLineageResources().then(m => { wasm = m; say("WASM 解碼器載入成功。請選擇資源檔。"); })
  .catch(e => say("WASM 載入失敗：" + (e?.message || e)));
  const s32File = document.querySelector("#s32").files[0];
  if (s32File) {
    try {
      await saveLocalMap(s32File.name, s32File, Number(document.querySelector("#bx").value)||0, Number(document.querySelector("#by").value)||0);
      messages.push("S32 地圖已保存到本機資源庫。");
    } catch (error) { messages.push("S32 本機保存失敗：" + error.message); }
  }
