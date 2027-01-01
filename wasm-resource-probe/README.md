# Lineage resource browser probe

This isolated branch builds the pinned `lineage-cliente` resource decoders into WebAssembly and packages them with a mobile-friendly browser test page.

## Supported in this probe

- Classic IDX/PAK index layout: 4-byte entry count followed by 28-byte records (`offset u32, name[20], size u32`).
- Optional DES decryption of the IDX record table.
- Direct decode of a selected PAK entry as SPR, TIL, or S32.
- Standalone SPR, TIL, and S32 file loading.
- SPR first-frame preview, per-frame component-tile metadata and individual SPR tile decoding; TIL first-tile preview.
- S32 segment parsing and reporting of referenced TIL set numbers, ground half-cell count, map objects, and portals.

## Current limitations

- This is a resource-format probe, not yet a complete map renderer or an integrated game client.
- The PAK reader currently handles only the classic 28-byte IDX record format. It does not claim support for extended IDX/PAK variants.
- The optional DES switch applies to the IDX record table only; it does not decrypt PAK payload data.
- The browser probe now joins S32 ground and object tile references to matching `.til` entries in the loaded PAK and draws a preliminary 64×64 isometric segment preview. Repeated decoded tile halves are cached in browser memory.
- The current draw order follows the upstream client's separate ground-piece ordering and cell/layer ordering for raised pieces. Decoded tile halves are cached and batch-decoded by TIL set before depth rendering, avoiding repeated TIL opens when sets are interleaved.
- The bridge exposes the original TIL blend-mode enum. The browser maps normal, hidden, screen, 50% average, multiply, and additive modes to Canvas compositing. This is an approximation, not a pixel-identical reproduction of the native GPU renderer.
- S32 roof records and object-group IDs are now exposed to the browser. The probe has X/Y inputs for a test player cell and applies the original roof target state to matching groups (50% alpha for type 0; hidden for type 1). This is a static preview of the target state; the native 50 ms fade animation and character/object occlusion are not yet reproduced.
- The preview now exposes the original SPR frame's component tiles, decodes each tile separately, and inserts the first frame's real SPR parts into the same map depth queue using each tile's original isometric offset and layer byte. The upstream renderer uses body layer 18/sub-layer 4 as the base and adds four layers per row above; this browser probe currently uses each SPR tile's encoded layer and sub-layer 4. If no SPR is loaded, a diagnostic foot marker remains. Clothing layers, animation timing, character action/direction selection, and exact native rendering are not yet implemented.
- Successful compilation confirms the WASM package builds; actual compatibility and visual alignment still need validation against matching original game resource files. This probe does not bundle official game assets.

## Build

The GitHub Actions workflow `.github/workflows/wasm-resource-probe.yml` builds the decoder with Emscripten and uploads the standalone browser test page, JavaScript, and WASM as the `lineage-resource-probe` artifact.
