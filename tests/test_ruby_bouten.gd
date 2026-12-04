extends GutTest
## Native <ruby> / <bouten> annotations: mesh-only quads that never change the
## base character count, plus typewriter lockstep.

var font_asset: TypesetterFontAsset


func before_all() -> void:
	var f := FontFile.new()
	f.load_dynamic_font("res://tests/fonts/NotoSansJP-Subset.ttf")
	font_asset = TypesetterFontAsset.create_font_asset(f, 48, 5)


func _label(t: String) -> TypesetterLabel:
	var l := TypesetterLabel.new()
	l.font = font_asset
	l.font_size = 24.0
	l.size = Vector2(400, 200)
	l.text = t
	add_child_autofree(l)
	l.force_mesh_update(true)
	return l


func _vertex_count(l: TypesetterLabel) -> int:
	var n := 0
	for m in l.text_info.mesh_info:
		n += m.vertex_count
	return n


func test_ruby_quads_do_not_inflate_character_count() -> void:
	var l := _label("<ruby=かんじ>漢字</ruby>")
	assert_eq(l.text_info.character_count, 2)
	assert_eq(l.text_info.line_count, 1)
	assert_eq(_vertex_count(l), 20, "two base glyphs + three reading glyphs")


func test_wide_ruby_keeps_one_base_character() -> void:
	var l := _label("<ruby=トラップ>罠</ruby>")
	assert_eq(l.text_info.character_count, 1)
	assert_eq(_vertex_count(l), 20, "one base glyph + four reading glyphs")


func test_bouten_marks_do_not_inflate_character_count() -> void:
	var l := _label("<bouten>漢字</bouten>")
	assert_eq(l.text_info.character_count, 2)
	assert_eq(_vertex_count(l), 16, "two base glyphs + two emphasis marks")


func test_ruby_typewriter_lockstep() -> void:
	var l := _label("a<ruby=かんじ>漢字</ruby>")
	l.max_visible_characters = 1
	l.force_mesh_update(true)
	assert_eq(l.text_info.character_count, 3)
	assert_eq(_vertex_count(l), 4, "the reading waits for its base span to start")
	l.max_visible_characters = 2
	l.force_mesh_update(true)
	assert_eq(l.text_info.character_count, 3)
	assert_eq(_vertex_count(l), 20, "the full reading appears once its base start is revealed")
