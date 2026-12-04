# Track: Native Japanese Furigana (Ruby) and Bouten (Emphasis Dots)

- **Slug:** `jp-ruby-bouten`
- **Program Lane:** `tooling`
- **Distribution Targets:** `github,steam`
- **Locked:** `2026-12-04`

## Goal & Feel

Add first-class, single-pass SDF **Japanese furigana (`<ruby>`)** and **emphasis dots (`<bouten>` / 傍点)** directly inside `godot-typesetter`'s native Rust rich-text and layout engine (`native/src/core/richtext.rs` + `native/src/core/layout.rs`), meeting Japanese visual-novel and JIS X 4051 typesetting quality:

### 1. Rich-Text Syntax (`native/src/core/richtext.rs`)
- Add `"ruby"` and `"bouten"` to `KNOWN` and `CLOSABLE`.
- **Ruby tag:**
  - `<ruby=かんじ>漢字</ruby>` or `<ruby="かんじ">漢字</ruby>`
  - Optional attributes:
    - `scale=<float>` (default `0.5`, clamped to `0.2..1.0` — fraction of the base font size)
    - `offset=<float>` (default `0.10` — vertical gap above the base span's ascender in `em` of base font size)
    - `color=<#RGB|#RGBA|#RRGGBB|#RRGGBBAA>` (optional explicit ruby tint; defaults to inheriting the base text color at `<ruby>` open)
  - Empty reading (`<ruby="">漢字</ruby>` or `<ruby>漢字</ruby>`) or empty base (`<ruby=かんじ></ruby>`) must degrade safely without panicking or corrupting layout (treat empty-reading `<ruby>` as ordinary base text or literal fallback cleanly).
- **Bouten tag (傍点):**
  - `<bouten>振り仮名</bouten>`
  - Optional attributes:
    - `char="<glyph>"` (default `"・"` `U+30FB`, or sesame dot `"﹅"` `U+FE45` when specified; single-char emphasis mark placed centered above each visible non-whitespace base glyph)
    - `scale=<float>` (default `0.45`, clamped to `0.2..1.0`)
    - `offset=<float>` (default `0.08` in `em` of base font size)
    - `color=<#...>` (optional tint; defaults to inheriting the character's color)
- **Composition:** Both `<ruby>` and `<bouten>` must compose cleanly with `<color>`, `<b>`, `<i>`, `<size>`, `<line-height>`, `<align>`, and `<noparse>`.

### 2. Layout & Typography Rules (`native/src/core/layout.rs`)
- **Atomic line-wrapping for `<ruby>`:**
  - Characters inside a `<ruby=...>base</ruby>` span are treated as non-breaking internally (`no_break`) so a ruby word never splits across two wrapped lines (unless the span alone exceeds the container width, in which case standard overflow/fallback break applies).
- **Span-centered positioning & wide-ruby expansion:**
  - Shape the ruby reading characters at `ruby_size = base_size * scale` using the active font & fallback font chain.
  - Measure total `ruby_width` vs. `base_width` (the advance span of the base characters `[base_start..base_end)`).
  - **Normal ruby (`ruby_width <= base_width`):** Base characters keep their exact normal advances; the ruby reading is horizontally centered over `[base_x_min, base_x_max]`.
  - **Wide ruby (`ruby_width > base_width`, e.g. ateji `<ruby=トラップ>罠</ruby>`):** Expand the effective advance of the base span to `ruby_width` by distributing `pad = (ruby_width - base_width) * 0.5` symmetrically on the left and right of the base span so:
    1. Adjacent ruby spans never overlap or collide,
    2. Line wrapping accounts for the true occupied width `max(base_width, ruby_width)`, and
    3. The base kanji sits visually centered beneath its wider reading.
- **Per-glyph centering for `<bouten>`:**
  - For each visible non-whitespace glyph inside `<bouten>...</bouten>`, place one emphasis mark glyph (at `base_size * scale`) horizontally centered over that glyph's bounding center (`glyph_x_center`) above its ascender.
  - If a glyph is inside both `<ruby>` and `<bouten>`, `<ruby>` takes vertical precedence (do not collide a bouten dot on top of ruby text).
- **Vertical placement & line headroom:**
  - Position ruby/bouten baseline cleanly above the base span's top (`line_baseline + base_ascender + gap - annotation_descender`) so kana with dakuten/handakuten (`が`, `ぱ`) clear the base kanji cleanly.
  - Extend the owning line's effective `ascender` to include any ruby/bouten top (`line_ascender = line_ascender.max(annotation_top)`) so multi-line paragraphs never collide with descenders from the previous line.
- **Lockstep typewriter reveal (`max_visible_characters`):**
  - Ruby and bouten glyphs are emitted directly into the SDF mesh pass (`mesh_info` quads, using the proper font/fallback material submesh!) **without** inflating `character_info` count.
  - Each ruby/bouten annotation quad carries the base character index it belongs to:
    - A `<bouten>` mark over base character `i` is visible iff `i` is visible under `first_visible_character..max_visible_characters`.
    - A `<ruby>` reading over base span `[start, end)` is visible iff the base span has started revealing (`start >= first_vis && start < max_visible_characters`; reveal the reading smoothly in lockstep with the base characters, or show the full reading once `start` is visible and hide it when `max_visible_characters <= start`).
  - Result: `character_count` and `max_visible_characters` remain exact counts of base dialogue characters — never stealing typewriter ticks or clipping trailing text.

## Non-Goals / Guardrails

- **Zero regression on existing TMP layout parity:** Any text without `<ruby>` or `<bouten>` MUST produce byte-identical `Layout` and Unity parity output (`cargo run -q --release --example parity` must pass 100%).
- **Do not break C++ / GDExtension ABI or public GDScript signatures:** Existing `TypesetterLabel`, `TypesetterText3D`, and `TypesetterTextInfo` APIs stay backwards-compatible; no breaking renames.
- **Keep `gdlint` clean** if any `.gd` test or helper file is added.
- **No hacks or post-pass node overlays:** All shaping, centering, wide-ruby expansion, headroom, and quad emission happen inside the native Rust layout engine.

## Acceptance Proof

- [ ] `cd native && cargo test --release --lib` passes 100%, including new Rust unit tests covering:
  - `<ruby=かんじ>漢字</ruby>` tokenization & attribute parsing (`scale`, `offset`, `color`, quoted/unquoted, `<noparse>`).
  - `<bouten>振り仮名</bouten>` tokenization & custom `char` attribute.
  - Normal ruby centering (`ruby_width <= base_width`): ruby quad X-center matches base span X-center and ruby quad Y-bottom > base quad Y-top.
  - Wide ruby expansion (`ruby_width > base_width`): adjacent wide rubies do not overlap in X and base glyph stays centered.
  - Atomic line-wrap: a `<ruby>` span near the right margin wraps whole onto the next line instead of splitting mid-word.
  - Multi-line headroom: ruby on line 2 does not overlap descenders of line 1.
  - Lockstep `max_visible_characters`: ruby/bouten do not increment `character_count`, remain hidden before `base_start`, and appear when `base_start` is revealed.
- [ ] `cd native && cargo run -q --release --example parity` passes 100% (zero regression against committed Unity dumps).
- [ ] `python native/build.py --target x86_64-unknown-linux-gnu` builds `addons/typesetter/bin/libtypesetter_native.linux.x86_64.so` cleanly.
- [ ] `godot --headless --import && godot --headless -s addons/gut/gut_cmdln.gd -gexit` passes 100% (including new GUT tests exercising `TypesetterLabel` with `<ruby>` and `<bouten>`).
- [ ] Visual checkpoint (`dispatch-visual` in `agy`): render real Japanese text with `<ruby>` (normal + wide ateji) and `<bouten>` at 1920×1080 and inspect PNG frames directly.
