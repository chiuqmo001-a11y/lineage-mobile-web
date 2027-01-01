#include <cstdint>
#include <algorithm>
#include <cctype>
#include <cstring>
#include <string>
#include <vector>
#include "recursos/des.h"
#include "recursos/mapa.h"
#include "recursos/sprites.h"
#include "recursos/tabla_sprites.h"
#include "recursos/tiles.h"

namespace {
lin::ArchivoSpr g_spr;
lin::TablaSprites g_sprite_table;
lin::JuegoTiles g_tiles;
lin::SegmentoMapa g_map;
lin::ImagenRGBA g_image;
std::vector<std::vector<uint8_t>> g_pak_archives;
struct PakEntry { uint32_t offset, size, archive; std::string name; };
std::vector<PakEntry> g_pak_entries;
}

extern "C" {

int l1_sprite_table_open(const uint8_t* data, uint32_t size) {
    if (!data || size == 0) return 0;
    std::vector<uint8_t> bytes(data, data + size);
    return g_sprite_table.cargar(bytes) ? 1 : 0;
}
uint32_t l1_sprite_clothing_count(uint32_t gfx) {
    return static_cast<uint32_t>(g_sprite_table.ropa(gfx).size());
}
uint32_t l1_sprite_clothing_gfx(uint32_t gfx, uint32_t index) {
    const auto ropa = g_sprite_table.ropa(gfx);
    return index < ropa.size() ? ropa[index] : 0xFFFFFFFFu;
}
int l1_sprite_blend_mode(uint32_t gfx) {
    return static_cast<int>(g_sprite_table.modo(gfx));
}

// Native action table (ActionCodes: walk=0, attack=1, damaged=2, idle=3, death=8).
// Fields: range count, direction flag, speed, then per-frame sub/frame/duration/impact.
uint32_t l1_sprite_action_count(uint32_t gfx, uint32_t action) {
    if (action > 255) return 0;
    const auto* r = g_sprite_table.accion(gfx, static_cast<uint8_t>(action));
    return r ? r->cantidad : 0;
}
uint32_t l1_sprite_action_range_info(uint32_t gfx, uint32_t action, uint32_t field) {
    if (action > 255) return 0xFFFFFFFFu;
    const auto* r = g_sprite_table.accion(gfx, static_cast<uint8_t>(action));
    if (!r) return 0xFFFFFFFFu;
    switch (field) {
        case 0: return r->cantidad;
        case 1: return r->direccional;
        case 2: return r->velocidad;
        case 3: return g_sprite_table.ticks(*r);
        default: return 0xFFFFFFFFu;
    }
}
uint32_t l1_sprite_action_frame_info(uint32_t gfx, uint32_t action, uint32_t index, uint32_t field) {
    if (action > 255) return 0xFFFFFFFFu;
    const auto* r = g_sprite_table.accion(gfx, static_cast<uint8_t>(action));
    if (!r || index >= r->cantidad) return 0xFFFFFFFFu;
    const auto& f = g_sprite_table.frame(r->primer + index);
    switch (field) {
        case 0: return f.sub;
        case 1: return f.frame;
        case 2: return f.duracion;
        case 3: return f.impacto ? 1u : 0u;
        default: return 0xFFFFFFFFu;
    }
}


// SPR: open bytes, decode a frame, then read RGBA pixels and anchor offsets.
uint32_t l1_spr_frame_count(const uint8_t* data, uint32_t size) {
    if (!data || size == 0) return 0;
    return lin::contar_frames_spr(lin::Bytes{data, size});
}
int l1_spr_open(const uint8_t* data, uint32_t size) {
    if (!data || size == 0) return 0;
    return g_spr.abrir(lin::Bytes{data, size}) ? 1 : 0;
}
int l1_spr_decode_frame(uint32_t frame) {
    return g_spr.componer_frame(frame, g_image) ? 1 : 0;
}


uint32_t l1_spr_frame_tile_count(uint32_t frame) {
    return frame < g_spr.frames.size() ? g_spr.frames[frame].ntiles : 0;
}
uint32_t l1_spr_frame_tile_info(uint32_t frame, uint32_t part, uint32_t field) {
    if (frame >= g_spr.frames.size()) return 0xFFFFFFFFu;
    const auto& f = g_spr.frames[frame];
    if (part >= f.ntiles) return 0xFFFFFFFFu;
    const auto& t = g_spr.tiles_frame[f.primer_tile + part];
    int px = 0, py = 0;
    lin::posicion_tile(t, px, py);
    if (t.tile >= g_spr.tiles.size() || g_spr.tiles[t.tile].size() < 4) return 0xFFFFFFFFu;
    const auto d = g_spr.tiles[t.tile];
    switch (field) {
        case 0: return static_cast<uint32_t>(static_cast<int32_t>(t.x));
        case 1: return static_cast<uint32_t>(static_cast<int32_t>(t.y));
        case 2: return t.h;
        case 3: return t.tile;
        case 4: return static_cast<uint32_t>(px + d[0]);
        case 5: return static_cast<uint32_t>(py + d[1]);
        case 6: return d[2];
        case 7: return d[3];
        case 8: return static_cast<uint32_t>(static_cast<int32_t>(px)); // cell offset for depth ordering
        case 9: return static_cast<uint32_t>(static_cast<int32_t>(py)); // cell offset for depth ordering
        default: return 0xFFFFFFFFu;
    }
}
int l1_spr_decode_frame_tile(uint32_t frame, uint32_t part) {
    if (frame >= g_spr.frames.size()) return 0;
    const auto& f = g_spr.frames[frame];
    if (part >= f.ntiles) return 0;
    const auto& t = g_spr.tiles_frame[f.primer_tile + part];
    if (t.tile >= g_spr.tiles.size()) return 0;
    lin::Bytes bytes = g_spr.tiles[t.tile];
    lin::LectorBinario rd{bytes};
    const uint32_t ox = rd.u8_(), oy = rd.u8_(), w = rd.u8_(), h = rd.u8_();
    if (rd.error || !w || !h || w > 512 || h > 512) return 0;
    g_image.preparar(static_cast<uint16_t>(w), static_cast<uint16_t>(h));
    for (uint32_t y = 0; y < h && !rd.error; ++y) {
        const uint32_t spans = rd.u8_();
        uint32_t x = 0;
        if (spans > w + 1) return 0;
        for (uint32_t s = 0; s < spans && !rd.error; ++s) {
            x += rd.u8_() / 2;
            const uint32_t n = rd.u8_();
            if (x + n > w) return 0;
            for (uint32_t k = 0; k < n; ++k, ++x) {
                uint16_t c = g_spr.paleta.empty() ? rd.u16_() : g_spr.paleta[rd.u8_() % g_spr.paleta.size()];
                if (rd.error) break;
                g_image.px[y * w + x] = lin::rgb555(c);
            }
        }
    }
    if (rd.error) { g_image.px.clear(); g_image.ancho = g_image.alto = 0; return 0; }
    int px = 0, py = 0;
    lin::posicion_tile(t, px, py);
    g_image.ox = static_cast<int16_t>(px + static_cast<int>(ox));
    g_image.oy = static_cast<int16_t>(py + static_cast<int>(oy));
    return 1;
}

// TIL: decode either half of a ground diamond or a transparent tile.
int l1_til_open(const uint8_t* data, uint32_t size) {
    if (!data || size == 0) return 0;
    return g_tiles.abrir(lin::Bytes{data, size}) ? 1 : 0;
}
uint32_t l1_til_count() { return g_tiles.cantidad; }
int l1_til_decode(uint32_t tile, int right_half) {
    return g_tiles.decodificar(tile, right_half != 0, g_image) ? 1 : 0;
}
// 0 normal, 1 hidden, 2 screen, 3 50% average, 4 multiply, 5 additive.
int l1_til_blend_mode(uint32_t tile) {
    return static_cast<int>(g_tiles.modo(tile));
}

// S32: decode one 64x64 map segment. Coordinates are the absolute cell coordinates
// of the top-left corner of the segment, normally multiples of 64.
int l1_s32_open(const uint8_t* data, uint32_t size, int base_x, int base_y) {
    if (!data || size == 0) return 0;
    return lin::decodificar_s32(lin::Bytes{data, size}, base_x, base_y, g_map) ? 1 : 0;
}
uint32_t l1_s32_ground_count() { return static_cast<uint32_t>(g_map.suelo.size()); }
uint32_t l1_s32_ground_tile(uint32_t index) {
    return index < g_map.suelo.size() ? g_map.suelo[index] : 0xFFFFFFFFu;
}
uint32_t l1_s32_ground_tileset(uint32_t index) {
    return index < g_map.suelo.size() ? (g_map.suelo[index] >> 8) : 0xFFFFFFFFu;
}
uint32_t l1_s32_ground_tile_id(uint32_t index) {
    return index < g_map.suelo.size() ? (g_map.suelo[index] & 0xFFu) : 0xFFFFFFFFu;
}
uint32_t l1_s32_attribute(uint32_t index) {
    return index < g_map.atributos.size() ? g_map.atributos[index] : 0xFFFFFFFFu;
}
uint32_t l1_s32_object_count() { return static_cast<uint32_t>(g_map.objetos.size()); }
uint32_t l1_s32_object_tile_count() { return static_cast<uint32_t>(g_map.tiles_objetos.size()); }
uint32_t l1_s32_object_group_start(uint32_t index) {
    return index < g_map.objetos.size() ? g_map.objetos[index].primera : 0xFFFFFFFFu;
}
uint32_t l1_s32_object_group_size(uint32_t index) {
    return index < g_map.objetos.size() ? g_map.objetos[index].cantidad : 0;
}
uint32_t l1_s32_object_group_id(uint32_t index) {
    return index < g_map.objetos.size() ? g_map.objetos[index].gid : 0xFFFFFFFFu;
}
uint32_t l1_s32_roof_count() { return static_cast<uint32_t>(g_map.techos.size()); }
uint32_t l1_s32_roof(uint32_t index, uint32_t field) {
    if (index >= g_map.techos.size()) return 0xFFFFFFFFu;
    const auto& t = g_map.techos[index];
    switch (field) {
        case 0: return t.x;
        case 1: return t.y;
        case 2: return t.gid;
        case 3: return t.tipo;
        default: return 0xFFFFFFFFu;
    }
}
uint32_t l1_s32_object_tileset(uint32_t index) {
    return index < g_map.tiles_objetos.size() ? (g_map.tiles_objetos[index].tile >> 8) : 0xFFFFFFFFu;
}
uint32_t l1_s32_object_tile_id(uint32_t index) {
    return index < g_map.tiles_objetos.size() ? (g_map.tiles_objetos[index].tile & 0xFFu) : 0xFFFFFFFFu;
}
uint32_t l1_s32_object_tile(uint32_t index, uint32_t field) {
    if (index >= g_map.tiles_objetos.size()) return 0xFFFFFFFFu;
    const auto& t = g_map.tiles_objetos[index];
    switch (field) {
        case 0: return t.x;
        case 1: return t.y;
        case 2: return t.capa;
        case 3: return t.base;
        case 4: return t.tile;
        default: return 0xFFFFFFFFu;
    }
}
uint32_t l1_s32_portal_count() { return static_cast<uint32_t>(g_map.portales.size()); }
uint32_t l1_s32_portal(uint32_t index, uint32_t field) {
    if (index >= g_map.portales.size()) return 0xFFFFFFFFu;
    const auto& p = g_map.portales[index];
    switch (field) {
        case 0: return p.x;
        case 1: return p.y;
        case 2: return p.mapa;
        default: return 0xFFFFFFFFu;
    }
}

// In-memory classic IDX/PAK reader. IDX entries: offset u32, name[20], size u32.
// The optional DES flag decrypts the index table; PAK payload bytes remain unchanged.
int l1_pak_load(const uint8_t* idx, uint32_t idx_size,
                const uint8_t* pak, uint32_t pak_size, int encrypted_index, int reset) {
    if (reset) { g_pak_entries.clear(); g_pak_archives.clear(); }
    if (!idx || !pak || idx_size < 4 || pak_size == 0) return 0;
    std::vector<uint8_t> table(idx, idx + idx_size);
    auto u32le = [](const uint8_t* p) -> uint32_t {
        return uint32_t(p[0]) | (uint32_t(p[1]) << 8) |
               (uint32_t(p[2]) << 16) | (uint32_t(p[3]) << 24);
    };
    const uint32_t count = u32le(table.data());
    if (count > 1000000u || uint64_t(count) * 28u + 4u > table.size()) return 0;
    if (encrypted_index) lin::Des(lin::CLAVE_DES_LINEAGE).descifrar(table.data() + 4, size_t(count) * 28);
    const uint32_t archive = static_cast<uint32_t>(g_pak_archives.size());
    g_pak_archives.emplace_back(pak, pak + pak_size);
    g_pak_entries.reserve(g_pak_entries.size() + count);
    for (uint32_t i = 0; i < count; ++i) {
        const uint8_t* e = table.data() + 4 + size_t(i) * 28;
        const uint32_t offset = u32le(e);
        const uint32_t size = u32le(e + 24);
        if (uint64_t(offset) + size > pak_size) continue;
        size_t n = 0;
        while (n < 20 && e[4 + n]) ++n;
        g_pak_entries.push_back({offset, size, archive, std::string(reinterpret_cast<const char*>(e + 4), n)});
    }
    return static_cast<int>(g_pak_entries.size());
}
int l1_pak_open(const uint8_t* idx, uint32_t idx_size,
                const uint8_t* pak, uint32_t pak_size, int encrypted_index) {
    return l1_pak_load(idx, idx_size, pak, pak_size, encrypted_index, 1);
}
int l1_pak_append(const uint8_t* idx, uint32_t idx_size,
                  const uint8_t* pak, uint32_t pak_size, int encrypted_index) {
    return l1_pak_load(idx, idx_size, pak, pak_size, encrypted_index, 0);
}
uint32_t l1_pak_count() { return static_cast<uint32_t>(g_pak_entries.size()); }
int32_t l1_pak_find_name(const char* name) {
    if (!name || !*name) return -1;
    std::string wanted(name);
    std::transform(wanted.begin(), wanted.end(), wanted.begin(),
                   [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    for (uint32_t i = 0; i < g_pak_entries.size(); ++i) {
        std::string candidate = g_pak_entries[i].name;
        std::transform(candidate.begin(), candidate.end(), candidate.begin(),
                       [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
        if (candidate == wanted) return static_cast<int32_t>(i);
    }
    return -1;
}
uint32_t l1_pak_entry_offset(uint32_t i) { return i < g_pak_entries.size() ? g_pak_entries[i].offset : 0xFFFFFFFFu; }
uint32_t l1_pak_entry_size(uint32_t i) { return i < g_pak_entries.size() ? g_pak_entries[i].size : 0; }
uint32_t l1_pak_entry_name(uint32_t i, char* out, uint32_t capacity) {
    if (i >= g_pak_entries.size() || !out || capacity == 0) return 0;
    const auto& n = g_pak_entries[i].name;
    const uint32_t len = static_cast<uint32_t>(n.size() < capacity - 1 ? n.size() : capacity - 1);
    std::memcpy(out, n.data(), len); out[len] = 0; return len;
}
const uint8_t* l1_pak_entry_data(uint32_t i) {
    return i < g_pak_entries.size() && g_pak_entries[i].archive < g_pak_archives.size()
        ? g_pak_archives[g_pak_entries[i].archive].data() + g_pak_entries[i].offset : nullptr;
}

// Shared decoded image buffer. Pixels are 0xAABBGGRR in WASM memory.
const uint32_t* l1_image_pixels() {
    return g_image.px.empty() ? nullptr : g_image.px.data();
}
uint32_t l1_image_width() { return g_image.ancho; }
uint32_t l1_image_height() { return g_image.alto; }
int32_t l1_image_offset_x() { return g_image.ox; }
int32_t l1_image_offset_y() { return g_image.oy; }
uint32_t l1_image_pixel_count() { return static_cast<uint32_t>(g_image.px.size()); }
void l1_image_clear() {
    g_image.px.clear();
    g_image.ancho = g_image.alto = 0;
    g_image.ox = g_image.oy = 0;
}
}
