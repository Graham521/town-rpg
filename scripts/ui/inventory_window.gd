class_name InventoryWindow
extends CanvasLayer
## Press I to open. Left: your character as it looks now. Middle: equipment slots.
## Right: the bag. Click a bag item to equip it (whatever was in that slot goes back
## to the bag). Click an equipped item to take it off.

signal closed

const SLOT_LABELS := {
	"head": "Head", "chest": "Chest", "legs": "Legs",
	"main_hand": "Weapon", "off_hand": "Off-hand", "cape": "Cape",
}
const PREVIEW_SCALE := 4
const ICON := 48

var doll: PaperDoll
## Item ids carried but not worn. Shared with the player.
var bag: Array[String] = []
var gold := 0

var _root: PanelContainer
var _preview: Control
var _slots_box: VBoxContainer
var _bag_grid: GridContainer
var _details: RichTextLabel


func _ready() -> void:
	layer = 10
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	_root = PanelContainer.new()
	_root.custom_minimum_size = Vector2(980, 520)
	_root.position = Vector2(150, 100)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.08, 0.96)
	style.border_color = Color(0.55, 0.45, 0.28)
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	_root.add_theme_stylebox_override("panel", style)
	add_child(_root)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	_root.add_child(cols)

	# 1. character preview
	var left := VBoxContainer.new()
	left.add_child(_title("Character"))
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(64 * PREVIEW_SCALE, 64 * PREVIEW_SCALE)
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left.add_child(_preview)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.fit_content = true
	_details.custom_minimum_size = Vector2(256, 120)
	left.add_child(_details)
	cols.add_child(left)

	# 2. equipment slots
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(300, 0)
	mid.add_child(_title("Equipped  (click to take off)"))
	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 6)
	mid.add_child(_slots_box)
	cols.add_child(mid)

	# 3. bag
	var right := VBoxContainer.new()
	right.add_child(_title("Bag  (click to equip)"))
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 5
	_bag_grid.add_theme_constant_override("h_separation", 6)
	_bag_grid.add_theme_constant_override("v_separation", 6)
	right.add_child(_bag_grid)
	cols.add_child(right)

	var hint := Label.new()
	hint.text = "I or Esc to close"
	hint.position = Vector2(150, 630)
	hint.add_theme_color_override("font_color", Color(0.75, 0.72, 0.66))
	add_child(hint)


func open() -> void:
	visible = true
	refresh()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_I or k == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()


func refresh() -> void:
	for c in _slots_box.get_children():
		c.queue_free()
	for c in _bag_grid.get_children():
		c.queue_free()
	for slot in SLOT_LABELS.keys():
		var id := str(doll.equipped.get(slot, ""))
		var b := _item_button(id, "%s:  " % SLOT_LABELS[slot], true)
		b.custom_minimum_size = Vector2(300, ICON + 8)
		b.pressed.connect(_unequip.bind(slot))
		_slots_box.add_child(b)
	for id in bag:
		var b := _item_button(id, "", false)
		b.custom_minimum_size = Vector2(ICON + 16, ICON + 16)
		b.tooltip_text = _describe_plain(id)
		b.pressed.connect(_equip.bind(id))
		_bag_grid.add_child(b)
	_preview.queue_redraw()
	_draw_preview_later()
	_details.text = _stats_text()


func _equip(id: String) -> void:
	var slot := str(ItemDB.get_item(id).get("slot", ""))
	if slot == "":
		return
	var old := str(doll.equipped.get(slot, ""))
	bag.erase(id)
	if old != "":
		bag.append(old)
	doll.equip(slot, id)
	refresh()


func _unequip(slot: String) -> void:
	var old := str(doll.equipped.get(slot, ""))
	if old == "":
		return
	bag.append(old)
	doll.equip(slot, "")
	refresh()


func _item_button(id: String, prefix: String, wide: bool) -> Button:
	var b := Button.new()
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if id == "":
		b.text = prefix + "empty" if wide else ""
		b.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		return b
	var item := ItemDB.get_item(id)
	b.icon = _icon_for(id)
	if wide:
		b.text = prefix + str(item.get("name", id))
	b.add_theme_color_override("font_color", ItemDB.rarity_color(id))
	b.add_theme_color_override("font_hover_color", ItemDB.rarity_color(id).lightened(0.3))
	if not wide:
		b.tooltip_text = _describe_plain(id)
	return b


## The item's icon (art/ui/icons/) if it has one, else its own layer's south-facing idle frame.
func _icon_for(id: String) -> Texture2D:
	var icon := str(ItemDB.get_item(id).get("icon", ""))
	if icon != "" and ResourceLoader.exists(icon):
		return load(icon)
	var path := str(ItemDB.get_item(id).get("art", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 0, PaperDoll.FRAME, PaperDoll.FRAME)
	return at


func _describe_plain(id: String) -> String:
	var it := ItemDB.get_item(id)
	var parts: Array[String] = [str(it.get("name", id)), str(it.get("rarity", "common")).capitalize()]
	if it.has("damage"):
		parts.append("Damage %d" % int(it["damage"]))
	if it.has("armor"):
		parts.append("Armor %d" % int(it["armor"]))
	if it.has("action"):
		parts.append("Adds action: %s" % str(it["action"]))
	return "\n".join(parts)


func _stats_text() -> String:
	var armor := 0
	var damage := 0
	var actions: Array[String] = []
	for slot in doll.equipped.keys():
		var it := ItemDB.get_item(str(doll.equipped[slot]))
		armor += int(it.get("armor", 0))
		damage += int(it.get("damage", 0))
		if it.has("action"):
			actions.append(str(it["action"]))
	var t := "[color=#f0c85a][b]Gold[/b] %d[/color]\n[b]Armor[/b] %d     [b]Damage[/b] %d" % [gold, armor, damage]
	if not actions.is_empty():
		t += "\n[b]Gear actions[/b] " + ", ".join(actions)
	return t


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.93, 0.85, 0.65))
	return l


## Draws the paper doll's layers (front view) big in the preview box.
func _draw_preview_later() -> void:
	if not _preview.draw.is_connected(_on_preview_draw):
		_preview.draw.connect(_on_preview_draw)


func _on_preview_draw() -> void:
	var dst := Rect2(Vector2.ZERO, Vector2(64, 64) * PREVIEW_SCALE)
	_preview.draw_rect(dst, Color(0.12, 0.11, 0.1))
	if doll.outfit_path != "" and ResourceLoader.exists(doll.outfit_path):
		var otex: Texture2D = load(doll.outfit_path)
		_preview.draw_texture_rect_region(otex, dst, Rect2(0, 0, PaperDoll.FRAME, PaperDoll.FRAME))
		return
	for slot in PaperDoll.ORDER_FRONT:
		var id := str(doll.equipped.get(slot, ""))
		if id == "":
			continue
		var path := str(ItemDB.get_item(id).get("art", ""))
		if path == "" or not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		_preview.draw_texture_rect_region(tex, dst, Rect2(0, 0, PaperDoll.FRAME, PaperDoll.FRAME))
