#include <cstdint>
#include "recursos/sprites.h"
#include "recursos/tiles.h"

namespace {
lin::ArchivoSpr g_spr;
lin::JuegoTiles g_tiles;
lin::ImagenRGBA g_image;
}

extern "C" {

// Input buffers must remain allocated in WASM memory until decoding is complete.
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

int l1_til_open(const uint8_t* data, uint32_t size) {
    if (!data || size == 0) return 0;
    return g_tiles.abrir(lin::Bytes{data, size}) ? 1 : 0;
}

uint32_t l1_til_count() {
    return g_tiles.cantidad;
}

int l1_til_decode(uint32_t tile, int right_half) {
    return g_tiles.decodificar(tile, right_half != 0, g_image) ? 1 : 0;
}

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
