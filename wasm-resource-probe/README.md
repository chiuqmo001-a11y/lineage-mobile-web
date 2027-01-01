# Lineage resource browser probe

This isolated branch builds the pinned `lineage-cliente` resource decoders into WebAssembly and packages them with a mobile-friendly browser test page.

## Supported in this probe

- Classic IDX/PAK index layout: 4-byte entry count followed by 28-byte records (`offset u32, name[20], size u32`).
- Optional DES decryption of the IDX record table.
- Direct decode of a selected PAK entry as SPR, TIL, or S32.
- Standalone SPR, TIL, and S32 file loading.
- SPR first-frame preview and TIL first-tile preview.
- S32 segment parsing and reporting of referenced TIL set numbers, ground half-cell count, map objects, and portals.

## Current limitations

- This is a resource-format probe, not yet a complete map renderer or an integrated game client.
- The PAK reader currently handles only the classic 28-byte IDX record format. It does not claim support for extended IDX/PAK variants.
- The optional DES switch applies to the IDX record table only; it does not decrypt PAK payload data.
- The browser probe now joins S32 ground and object tile references to matching `.til` entries in the loaded PAK and draws a preliminary 64×64 isometric segment preview. Repeated decoded tile halves are cached in browser memory.
- The current draw order follows the upstream client's separate ground-piece ordering and cell/layer ordering for raised pieces. Decoded tile halves are cached and batch-decoded by TIL set before depth rendering, avoiding repeated TIL opens when sets are interleaved.
- The bridge exposes the original TIL blend-mode enum. The browser maps normal, hidden, screen, 50% average, multiply, and additive modes to Canvas compositing. This is an approximation, not a pixel-identical reproduction of the native GPU renderer.
- Roof-group fade and character/object occlusion, plus other full scene-depth interactions, are not yet reproduced.
- Successful compilation confirms the WASM package builds; actual compatibility and visual alignment still need validation against matching original game resource files. This probe does not bundle official game assets.

## Build

The GitHub Actions workflow `.github/workflows/wasm-resource-probe.yml` builds the decoder with Emscripten and uploads the standalone browser test page, JavaScript, and WASM as the `lineage-resource-probe` artifact.
