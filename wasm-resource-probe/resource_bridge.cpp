#include <cstdint>
#include "recursos/mapa.h"
#include "recursos/sprites.h"
#include "recursos/tiles.h"

namespace {
lin::ArchivoSpr g_spr;
lin::JuegoTiles g_tiles;
lin::SegmentoMapa g_map;
lin::ImagenRGBA g_image;
}

extern "C" {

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

// TIL: decode either half of a ground diamond or a transparent tile.
int l1_til_open(const uint8_t* data, uint32_t size) {
    if (!data || size == 0) return 0;
    return g_tiles.abrir(lin::Bytes{data, size}) ? 1 : 0;
}
uint32_t l1_til_count() { return g_tiles.cantidad; }
int l1_til_decode(uint32_t tile, int right_half) {
    return g_tiles.decodificar(tile, right_half != 0, g_image) ? 1 : 0;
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
uint32_t l1_s32_attribute(uint32_t index) {
    return index < g_map.atributos.size() ? g_map.atributos[index] : 0xFFFFFFFFu;
}
uint32_t l1_s32_object_count() { return static_cast<uint32_t>(g_map.objetos.size()); }
uint32_t l1_s32_object_tile_count() { return static_cast<uint32_t>(g_map.tiles_objetos.size()); }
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
