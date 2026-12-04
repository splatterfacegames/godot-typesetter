# Execution Plan — Native Japanese Furigana (Ruby) and Bouten (Emphasis Dots)

Track: `.studio/tracks/jp-ruby-bouten/`
Repo: `jethac/godot-typesetter`

## Steps

- [ ] **Step 1 — Native Rust `<ruby>` & `<bouten>` Tokenizer, Layout, Wide-Ruby Spacing, Headroom & Lockstep Reveal** (`lane: code`, `mode: amazon-ergo`)
  - **Allowed files:** `native/src/core/richtext.rs`, `native/src/core/layout.rs`, `native/src/gd/**`, `tests/test_ruby_bouten.gd`
  - **Scope:**
    - Add `ruby` and `bouten` rich-text tags to `native/src/core/richtext.rs` (`KNOWN` + `CLOSABLE`) with unit tests.
    - Implement first-class ruby and bouten annotation spans in `native/src/core/layout.rs`:
      - Parse `<ruby=reading [scale=...] [offset=...] [color=...]>` and `<bouten [char=...] [scale=...] [offset=...] [color=...]>`.
      - Keep `<ruby>` spans atomic across line wrapping (`no_break` on internal base glyphs).
      - Shape ruby/bouten glyphs using the active font + fallback chain at scaled size; expand base span advance symmetrically when `ruby_width > base_width` so adjacent wide rubies never collide and line-wrap sees exact width.
      - Position ruby centered above its base span and bouten centered above each non-whitespace base glyph; extend line ascender to cover annotation headroom so multi-line paragraphs never collide.
      - Emit annotation quads into the SDF mesh pass (respecting material/fallback atlas slots) gated by base character visibility (`first_visible_character..max_visible_characters`) without inflating `character_info` count.
    - Add thorough Rust unit tests in `native/src/core/richtext.rs` and `native/src/core/layout.rs` covering every item in `spec.md` Acceptance Proof.
    - Build Linux native library (`python native/build.py --target x86_64-unknown-linux-gnu`) and add a GUT test (`tests/test_ruby_bouten.gd`) verifying `TypesetterLabel` end-to-end in headless Godot 4.7.1.
    - Ensure zero regressions on Unity parity and existing GUT suites, and keep `gdlint` clean.
  - **Check:**
    - `cd native && cargo test --release --lib`
    - `cd native && cargo run -q --release --example parity`
    - `python native/build.py --target x86_64-unknown-linux-gnu`
    - `godot --headless --import && godot --headless -s addons/gut/gut_cmdln.gd -gexit`

- [ ] **Step 2 — Cross-Platform Binaries, Mountjoy Shell Integration & 1080p Visual Checkpoint** (`lane: visual`, `surface: agy`)
  - **Scope:**
    - Merge PR on `jethac/godot-typesetter`, obtain CI-built Windows `.dll` + Linux `.so` (or build release `.dll`), and vendor both into `mountjoy/shell/addons/typesetter/bin/`.
    - Update `mountjoy/shell/ui/vn_shell_controller.gd` to emit native `<ruby=...>` and `<bouten>` directly to `TypesetterLabel` (and hide the bottom dialogue box while full-screen modals like CG Gallery are open).
    - Re-run all `547` tests + `tools/record_demo_1080p.ps1` and visually inspect the rendered 1920×1080 frames to confirm razor-sharp above-line furigana and bouten dots.
