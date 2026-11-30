class_name UIKit
extends RefCounted
## The game's look: colours, fonts, the shared Theme, and small builders for the
## framed panels, gold section headers and buttons every menu uses.

const GOLD := Color("#e2bd6b")
const GOLD_LIGHT := Color("#f6dc9a")
const GOLD_DIM := Color("#8c6a35")
const TEXT := Color("#e8dcc4")
const MUTED := Color("#a8987f")
const FAINT := Color("#6f6352")
const ERROR := Color("#ff6b5a")
const PANEL_BG := Color(0.047, 0.037, 0.03, 0.93)
const ROW_BG := Color(0.085, 0.066, 0.052, 0.92)
const ROW_HOVER := Color(0.13, 0.1, 0.075, 0.95)
const ROW_PICKED := Color(0.17, 0.125, 0.08, 0.97)

const FONT_DISPLAY := "res://assets/fonts/Cinzel-Variable.ttf"
const FONT_TITLE := "res://assets/fonts/CinzelDecorative-Bold.ttf"
const FONT_BODY := "res://assets/fonts/AlegreyaSans-Regular.ttf"
const FONT_BODY_MEDIUM := "res://assets/fonts/AlegreyaSans-Medium.ttf"
const FONT_BODY_ITALIC := "res://assets/fonts/AlegreyaSans-Italic.ttf"

static var _fonts := {}


## Cinzel at a given weight (400 regular to 900 black).
static func display(weight: int = 600) -> Font:
	var key := "display_%d" % weight
	if not _fonts.has(key):
		var fv := FontVariation.new()
		fv.base_font = load(FONT_DISPLAY)
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[key] = fv
	return _fonts[key]


static func title_font() -> Font:
	return _font(FONT_TITLE)


static func body() -> Font:
	return _font(FONT_BODY)


static func body_medium() -> Font:
	return _font(FONT_BODY_MEDIUM)


static func body_italic() -> Font:
	return _font(FONT_BODY_ITALIC)


static func _font(path: String) -> Font:
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]


static func box(bg: Color, border: Color = Color.TRANSPARENT, border_w: int = 1, radius: int = 3,
		pad_x: float = 12, pad_y: float = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w if border.a > 0.0 else 0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = true
	return sb


## The shared Theme: body text, buttons, name fields and tooltips.
static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body()
	t.default_font_size = 18

	t.set_color("font_color", "Label", TEXT)

	var b_normal := box(Color(0.1, 0.077, 0.06, 0.95), Color(GOLD_DIM, 0.75), 1, 3, 14, 7)
	var b_hover := box(Color(0.15, 0.115, 0.082, 0.97), GOLD, 1, 3, 14, 7)
	var b_pressed := box(Color(0.2, 0.15, 0.095, 0.98), GOLD, 1, 3, 14, 7)
	var b_disabled := box(Color(0.07, 0.055, 0.045, 0.85), Color(GOLD_DIM, 0.3), 1, 3, 14, 7)
	t.set_stylebox("normal", "Button", b_normal)
	t.set_stylebox("hover", "Button", b_hover)
	t.set_stylebox("pressed", "Button", b_pressed)
	t.set_stylebox("hover_pressed", "Button", b_pressed)
	t.set_stylebox("disabled", "Button", b_disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", display(600))
	t.set_font_size("font_size", "Button", 17)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD_LIGHT)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_hover_pressed_color", "Button", GOLD_LIGHT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(MUTED, 0.45))

	var le := box(Color(0.035, 0.027, 0.022, 0.97), GOLD_DIM, 1, 3, 16, 8)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), GOLD, 1, 3))
	t.set_font("font", "LineEdit", display(600))
	t.set_font_size("font_size", "LineEdit", 28)
	t.set_color("font_color", "LineEdit", GOLD_LIGHT)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.5))
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_color("selection_color", "LineEdit", Color(GOLD_DIM, 0.5))

	t.set_stylebox("panel", "TooltipPanel", box(Color(0.05, 0.04, 0.03, 0.97), GOLD_DIM, 1, 3, 10, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 16)
	return t


## A dark panel with a thin gold frame, an inner hairline and corner studs.
static func panel(pad: float = 22.0) -> PanelContainer:
	var p := FramedPanel.new()
	var sb := box(PANEL_BG, Color(GOLD_DIM, 0.85), 1, 4, pad, pad)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 18
	p.add_theme_stylebox_override("panel", sb)
	return p


## "——— TITLE ———" in gold Cinzel with fading rules either side.
static func section_header(text: String, size: int = 22) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(_rule(false))
	var l := label(text, size, GOLD, display(700))
	row.add_child(l)
	row.add_child(_rule(true))
	return row


static func _rule(fade_right: bool) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(GOLD_DIM, 0.0) if not fade_right else Color(GOLD_DIM, 0.9))
	g.set_color(1, Color(GOLD_DIM, 0.9) if not fade_right else Color(GOLD_DIM, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256
	tex.height = 2
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = Vector2(20, 1.5)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


static func label(text: String, size: int = 18, color: Color = TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


## A label that wraps inside its container.
static func para(text: String, size: int = 17, color: Color = MUTED, font: Font = null) -> Label:
	var l := label(text, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func rich(size: int = 18) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_override("normal_font", body())
	r.add_theme_font_override("bold_font", body_medium())
	r.add_theme_font_override("italics_font", body_italic())
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_color_override("default_color", TEXT)
	return r


## Gives a toggle button its own look for normal, hover and picked.
static func style_toggle(b: BaseButton, normal: StyleBox, hover: StyleBox, picked: StyleBox) -> void:
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", picked)
	b.add_theme_stylebox_override("hover_pressed", picked)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## The big red call-to-action button with a gold frame and a warm glow.
static func style_call_to_action(b: Button) -> void:
	var normal := box(Color(0.33, 0.065, 0.045, 0.98), Color("#c8963e"), 2, 4, 28, 10)
	normal.shadow_color = Color(0.55, 0.12, 0.05, 0.45)
	normal.shadow_size = 18
	var hover := normal.duplicate()
	hover.bg_color = Color(0.43, 0.09, 0.06, 1.0)
	hover.border_color = GOLD_LIGHT
	hover.shadow_color = Color(0.75, 0.2, 0.08, 0.55)
	hover.shadow_size = 26
	var down := normal.duplicate()
	down.bg_color = Color(0.25, 0.05, 0.035, 1.0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## A coloured disc with a letter, used until a race has its own art.
static func sigil(letter: String, ring: Color, size: float = 56.0) -> Control:
	var s := Sigil.new()
	s.letter = letter
	s.ring = ring
	s.custom_minimum_size = Vector2(size, size)
	return s


class FramedPanel:
	extends PanelContainer
	## A panel that adds a hairline inside its border and small gold studs in the corners.

	func _draw() -> void:
		var r := Rect2(Vector2(5, 5), size - Vector2(10, 10))
		draw_rect(r, Color(UIKit.GOLD_DIM, 0.28), false, 1.0)
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var d := 4.0
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), UIKit.GOLD)


class Sigil:
	extends Control
	var letter := "?"
	var ring := Color.WHITE

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var r: float = min(size.x, size.y) / 2.0 - 2.0
		draw_circle(c, r, Color(0.06, 0.045, 0.035))
		draw_arc(c, r, 0, TAU, 48, ring, 2.0, true)
		draw_arc(c, r - 5.0, 0, TAU, 48, Color(UIKit.GOLD_DIM, 0.6), 1.0, true)
		var f := UIKit.display(700)
		var fs := int(r * 0.95)
		var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var asc := f.get_ascent(fs)
		var desc := f.get_descent(fs)
		draw_string(f, Vector2(c.x - w / 2.0, c.y + (asc - desc) / 2.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.GOLD)
