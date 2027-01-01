# Lineage resource browser probe

This isolated branch contains the WebAssembly resource decoder and a standalone browser test page. The cloud workflow packages the HTML, JavaScript, and compiled WASM together as the `lineage-resource-probe` artifact. The test page accepts raw extracted SPR, TIL, and S32 files; PAK/IDX container extraction is not yet part of this probe.
