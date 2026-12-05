extends Control

signal closed

const NAVY := Color("09121f")
const PANEL := Color("101e30")
const RAISED := Color("16273c")
const BORDER := Color("293d53")
const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const ORANGE := Color("ffab62")
const ERROR := Color("ffb0a3")
# Matches the flat studio backdrop baked into the rendered model icons so the
# icon rectangle blends into its display case instead of reading as a stray box.
const CASE := Color("101c2c")
const LOGO_PATH := "res://assets/ui/drone_hub_icon.jpg"
const FONT_MEDIUM := "res://assets/ui/fonts/Rajdhani-Medium.ttf"
const FONT_SEMIBOLD := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"
const GENERATIONS := 6
const DroneCatalog := preload("res://src/core/DroneCatalog.gd")
const ToonStyle := preload("res://src/core/ToonStyle.gd")

var selected_id: String = ""
var section: String = "shop"
var category: String = "drone"
var _detail_open := false

var _built := false
var _refresh_queued := false
var _items: Array = []
var _selected_inventory_index := -1
var _cards: Array[Button] = []
var _icons: Dictionary = {}
var _pending_id := ""
var _pending_price := 0
var _pending_currency := "coins"
var _purchase_in_progress := false
var _confirmation_armed := false
var _previous_focus: Control
var _font_medium: FontFile
var _font_semibold: FontFile
var _font_bold: FontFile

var _canvas: Control
var _margin: MarginContainer
var _page_list: VBoxContainer
var _page_detail: VBoxContainer
var _header_title: Label
var _header_subtitle: Label
var _wallet: Label
var _gem_wallet: Label
var _shop_tab: Button
var _collection_tab: Button
var _drones_tab: Button
var _weapons_tab: Button
var _list_scroll: ScrollContainer
var _feed: VBoxContainer
var _grids: Array[GridContainer] = []
var _empty: CenterContainer
var _empty_title: Label
var _empty_description: Label
var _empty_cta: Button
var _status: Label
var _detail_title: Label
var _detail_wallet: Label
var _detail_gem_wallet: Label
var _viewer_panel: PanelContainer
var _viewer_container: SubViewportContainer
var _viewer_viewport: SubViewport
var _viewer_pivot: Node3D
var _viewer_dragging := false
var _viewer_last_x := 0.0
var _detail_name: Label
var _gen_pill: PanelContainer
var _gen_pill_label: Label
var _role_pill: PanelContainer
var _role_pill_label: Label
var _detail_desc: Label
var _stat_hp_row: Control
var _stat_hp_value: Label
var _stat_speed_row: Control
var _stat_speed_value: Label
var _stat_values := {}
var _weapon_stat_rows: Array[Control] = []
var _ability_box: VBoxContainer
var _ability_name: Label
var _ability_effect: Label
var _ability_timing: Label
var _stats: HBoxContainer
var _shop_actions: VBoxContainer
var _price_caption: Label
var _coin_group: HBoxContainer
var _price: Label
var _alt_group: HBoxContainer
var _alt_price: Label
var _buy_button: Button
var _buy_gem_button: Button
var _availability: Label
var _upgrade_box: VBoxContainer
var _stage_caption: Label
var _stage_stars: Array[TextureRect] = []
var _upgrade_cost_row: HBoxContainer
var _stage_cost_value: Label
var _stage_card_icon: TextureRect
var _stage_card_value: Label
var _stage_button: Button
var _upgrade_button: Button
var _upgrade_note: Label
var _detail_status: Label
var _modal: Control
var _dialog: PanelContainer
var _confirm_description: Label
var _confirm_price: Label
var _confirm_wallet: Label
var _confirm_error: Label
var _confirm_button: Button
var _cancel_button: Button
var _confirm_timer: Timer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	custom_minimum_size = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font_medium = load(FONT_MEDIUM) as FontFile
	_font_semibold = load(FONT_SEMIBOLD) as FontFile
	_font_bold = load(FONT_BOLD) as FontFile
	theme = _make_theme()
	_build_ui()
	_built = true
	GameState.inventory_changed.connect(_on_inventory_changed)
	resized.connect(_resize_layout)
	_list_scroll.resized.connect(_resize_grid)
	visibility_changed.connect(_on_visibility_changed)
	hide()
	_resize_layout()

func open_hub() -> void:
	if not _built:
		call_deferred("open_hub")
		return
	_dismiss_confirmation(false)
	_set_status("")
	show()
	refresh()
	if _detail_open:
		_set_viewer_active(true)
	elif section == "shop":
		_shop_tab.grab_focus()
	else:
		_collection_tab.grab_focus()

func refresh() -> void:
	if not _built:
		return
	_refresh_queued = false
	_set_status("")
	_wallet.text = GameState.coins_text()
	_gem_wallet.text = GameState.gems_text()
	_detail_wallet.text = GameState.coins_text()
	_detail_gem_wallet.text = GameState.gems_text()
	_set_tab(_shop_tab, section == "shop", ORANGE)
	_set_tab(_collection_tab, section == "collection", ORANGE)
	_set_tab(_drones_tab, category == "drone", CYAN)
	_set_tab(_weapons_tab, category == "weapon", CYAN)
	if section == "shop":
		_items = []
		for gen in range(1, GENERATIONS + 1):
			_items.append_array(GameState.shop_items(category, gen))
	else:
		_items = GameState.collection_items(category)
		if category == "weapon":
			var paired := {}
			var consolidated: Array = []
			for item in _items:
				var id := String(item.get("id", ""))
				if GameState.is_weapon_pair(id):
					if paired.has(id):
						continue
					paired[id] = true
				consolidated.append(item)
			_items = consolidated
	var chosen := -1
	for i in _items.size():
		var item: Dictionary = _items[i]
		if String(item.get("id", "")) != selected_id:
			continue
		if section == "collection" and category == "weapon" and _selected_inventory_index >= 0:
			if int(item.get("inventory_index", -1)) != _selected_inventory_index:
				continue
		chosen = i
		break
	if chosen < 0 and not _items.is_empty():
		chosen = 0
	selected_id = String(_items[chosen].get("id", "")) if chosen >= 0 else ""
	_selected_inventory_index = int(_items[chosen].get("inventory_index", -1)) if chosen >= 0 else -1
	if _detail_open and selected_id == "":
		_detail_open = false
	_update_listing()
	_rebuild_cards()
	_update_detail()
	_update_confirmation()
	_update_pages()
	call_deferred("_resize_grid")

func _update_pages() -> void:
	_page_list.visible = not _detail_open
	_page_detail.visible = _detail_open
	_set_viewer_active(_detail_open and is_visible_in_tree())

func _build_ui() -> void:
	_canvas = Control.new()
	_canvas.name = "DroneHubUI"
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_backdrop())
	_margin = _padding(20)
	_canvas.add_child(_margin)
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_page_list = _vbox(12)
	_page_list.name = "ListPage"
	_margin.add_child(_page_list)
	_page_list.add_child(_build_header())
	_page_list.add_child(_build_tabs())
	_page_list.add_child(_build_listing())
	_status = _label("", 14, MUTED, true)
	_status.name = "StatusMessage"
	_status.custom_minimum_size.y = 22
	_page_list.add_child(_status)

	_page_detail = _vbox(14)
	_page_detail.name = "DetailPage"
	_margin.add_child(_page_detail)
	_build_detail_page()

	_build_confirmation()
	_update_pages()

func _backdrop() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color("0a1526"))
	gradient.set_color(1, Color("0b1a2a"))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 8
	texture.height = 256
	var backdrop := TextureRect.new()
	backdrop.texture = texture
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return backdrop

func _build_header() -> PanelContainer:
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", _style(Color("12233a"), BORDER, 1, 14, 14))
	var row := _hbox(14)
	band.add_child(row)
	var logo := TextureRect.new()
	logo.texture = load(LOGO_PATH) as Texture2D
	logo.custom_minimum_size = Vector2(48, 48)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(logo)
	var titles := _vbox(2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(titles)
	_header_title = _label("DRONE HUB", 30, INK, false, 2)
	titles.add_child(_header_title)
	_header_subtitle = _label("Your fleet. Your loadout. Your next advantage.", 13, MUTED, true)
	titles.add_child(_header_subtitle)
	row.add_child(_wallet_chip(0))
	var close_button := _button("CLOSE", "CloseButton", _request_close)
	close_button.custom_minimum_size.x = 92
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(close_button)
	return band

func _wallet_chip(which: int) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _style(PANEL, BORDER, 1, 10, 12))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := _vbox(2)
	chip.add_child(box)
	box.add_child(_label("BALANCE", 10, MUTED))
	var row := _hbox(4)
	box.add_child(row)
	var coins_value := _label("", 20, ORANGE, false, 2)
	coins_value.name = "Wallet" if which == 0 else "DetailWallet"
	coins_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coins_value)
	row.add_child(_currency_icon("coin"))
	var gap := Control.new()
	gap.custom_minimum_size.x = 10
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	var gems_value := _label("", 20, CYAN, false, 2)
	gems_value.name = "GemWallet" if which == 0 else "DetailGemWallet"
	gems_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(gems_value)
	row.add_child(_currency_icon("gem"))
	if which == 0:
		_wallet = coins_value
		_gem_wallet = gems_value
	else:
		_detail_wallet = coins_value
		_detail_gem_wallet = gems_value
	return chip

func _currency_icon(kind: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(20, 20)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := "res://assets/ui/%s.png" % kind
	if ResourceLoader.exists(path, "Texture2D"):
		picture.texture = load(path) as Texture2D
	return picture

func _build_tabs() -> VBoxContainer:
	var stack := _vbox(6)
	var primary := _hbox(10)
	primary.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(primary)
	_shop_tab = _tab_button("SHOP", "ShopTab", _change_section.bind("shop"), 26, 2)
	_collection_tab = _tab_button("INVENTORY", "InventoryTab", _change_section.bind("collection"), 26, 2)
	for button in [_shop_tab, _collection_tab]:
		button.custom_minimum_size = Vector2(220, 52)
		primary.add_child(button)
	var secondary := _hbox(8)
	secondary.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(secondary)
	_drones_tab = _tab_button("DRONE", "DronesTab", _change_category.bind("drone"), 17, 1)
	_weapons_tab = _tab_button("WEAPON", "WeaponsTab", _change_category.bind("weapon"), 17, 1)
	for button in [_drones_tab, _weapons_tab]:
		button.custom_minimum_size = Vector2(150, 36)
		secondary.add_child(button)
	return stack

func _tab_button(text: String, node_name: String, action: Callable, font_size: int, weight: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.flat = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	button.add_theme_font_size_override("font_size", font_size)
	if weight == 2:
		button.add_theme_font_override("font", _font_bold)
	else:
		button.add_theme_font_override("font", _font_semibold)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, _style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0))
	var underline := ColorRect.new()
	underline.name = "Underline"
	underline.color = ORANGE
	underline.custom_minimum_size = Vector2(0, 3)
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underline.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	underline.visible = false
	button.add_child(underline)
	return button

func _build_listing() -> VBoxContainer:
	var listing := _vbox(8)
	listing.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll = _scroll("CardScroll")
	listing.add_child(_list_scroll)
	var feed_margin := MarginContainer.new()
	feed_margin.add_theme_constant_override("margin_right", 14)
	feed_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(feed_margin)
	_feed = VBoxContainer.new()
	_feed.name = "CardFeed"
	_feed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feed.add_theme_constant_override("separation", 26)
	feed_margin.add_child(_feed)
	_empty = CenterContainer.new()
	_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	listing.add_child(_empty)
	var empty_lines := _vbox(16)
	empty_lines.custom_minimum_size.x = 360
	_empty.add_child(empty_lines)
	_empty_title = _label("", 23, INK, true)
	_empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_lines.add_child(_empty_title)
	_empty_description = _label("", 15, MUTED, true)
	_empty_description.custom_minimum_size.x = 360
	_empty_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_lines.add_child(_empty_description)
	_empty_cta = _button("Browse Shop", "EmptyShopCTA", _browse_available, true)
	empty_lines.add_child(_empty_cta)
	return listing

func _build_detail_page() -> void:
	var topbar := _hbox(14)
	_page_detail.add_child(topbar)
	var back := _button("BACK", "BackButton", _close_detail)
	back.custom_minimum_size = Vector2(96, 44)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	topbar.add_child(back)
	_detail_title = _label("DRONE MENU", 26, INK, false, 2)
	_detail_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	topbar.add_child(_detail_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topbar.add_child(spacer)
	topbar.add_child(_wallet_chip(1))

	var body := _hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_detail.add_child(body)
	body.add_child(_build_viewer())
	body.add_child(_build_info_column())

func _build_viewer() -> PanelContainer:
	_viewer_panel = PanelContainer.new()
	_viewer_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_viewer_panel.size_flags_stretch_ratio = 1.35
	_viewer_panel.add_theme_stylebox_override("panel", _style(CASE, BORDER, 1, 14, 0))
	var viewer_root := Control.new()
	viewer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewer_panel.add_child(viewer_root)
	_viewer_container = SubViewportContainer.new()
	_viewer_container.name = "ViewerContainer"
	_viewer_container.stretch = true
	_viewer_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewer_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewer_container.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_viewer_container.gui_input.connect(_viewer_input)
	viewer_root.add_child(_viewer_container)
	_viewer_viewport = SubViewport.new()
	_viewer_viewport.name = "ViewerViewport"
	_viewer_viewport.size = Vector2i(640, 480)
	_viewer_viewport.world_3d = World3D.new()
	_viewer_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewer_viewport.msaa_3d = SubViewport.MSAA_2X
	_viewer_container.add_child(_viewer_viewport)
	var world := Node3D.new()
	_viewer_viewport.add_child(world)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = CASE
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a7290")
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	world.add_child(env)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.0, 5.0)
	camera.basis = Basis.looking_at((Vector3.ZERO - camera.position).normalized(), Vector3.UP)
	camera.fov = 38.0
	world.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_energy = 1.5
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -140, 0)
	fill.light_energy = 0.55
	fill.light_color = Color("9fc6e8")
	world.add_child(fill)
	_viewer_pivot = Node3D.new()
	world.add_child(_viewer_pivot)
	return _viewer_panel

func _build_info_column() -> ScrollContainer:
	var info_scroll := _scroll("DetailScroll")
	info_scroll.custom_minimum_size.x = 380
	info_scroll.size_flags_horizontal = Control.SIZE_FILL
	info_scroll.size_flags_stretch_ratio = 1.0
	var info_margin := MarginContainer.new()
	info_margin.add_theme_constant_override("margin_right", 12)
	info_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_scroll.add_child(info_margin)
	var info := _vbox(12)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_margin.add_child(info)
	_detail_name = _label("", 34, INK, true, 2)
	_detail_name.name = "DetailName"
	info.add_child(_detail_name)
	var pills := _hbox(8)
	info.add_child(pills)
	var gen_label := _label("", 15, NAVY, false, 2)
	_gen_pill = _pill(ORANGE, gen_label)
	pills.add_child(_gen_pill)
	_gen_pill_label = gen_label
	var role_label := _label("", 15, NAVY, false, 2)
	_role_pill = _pill(CYAN, role_label)
	pills.add_child(_role_pill)
	_role_pill_label = role_label
	_detail_desc = _label("", 16, Color("c9d6e4"), true)
	info.add_child(_detail_desc)
	var stats_caption := _label("STATS", 14, CYAN, false, 2)
	info.add_child(stats_caption)
	_stat_hp_row = _stat_number_row("HP")
	info.add_child(_stat_hp_row)
	_stat_speed_row = _stat_number_row("SPEED")
	info.add_child(_stat_speed_row)
	for caption in ["DAMAGE / SHOT", "DAMAGE / MAG", "FIRE RATE", "MAGAZINE", "RELOAD", "RANGE", "FALLOFF"]:
		var row := _stat_number_row(caption)
		row.visible = false
		info.add_child(row)
		_weapon_stat_rows.append(row)
	_stats = _hbox(8)
	info.add_child(_stats)
	_ability_box = _vbox(4)
	info.add_child(_ability_box)
	_ability_box.add_child(_label("ABILITY", 14, CYAN, false, 2))
	_ability_name = _label("", 20, ORANGE, false, 2)
	_ability_box.add_child(_ability_name)
	_ability_effect = _label("", 15, INK, true)
	_ability_box.add_child(_ability_effect)
	_ability_timing = _label("", 13, MUTED, true)
	_ability_box.add_child(_ability_timing)

	_shop_actions = _vbox(10)
	info.add_child(_shop_actions)
	var price_row := _hbox(8)
	_shop_actions.add_child(price_row)
	_price_caption = _label("PURCHASE PRICE", 13, MUTED, false, 1)
	_price_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_price_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.add_child(_price_caption)
	_coin_group = _hbox(6)
	_coin_group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.add_child(_coin_group)
	_coin_group.add_child(_currency_icon("coin"))
	_price = _label("", 26, ORANGE, false, 2)
	_price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_coin_group.add_child(_price)
	_alt_group = _hbox(6)
	_alt_group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.add_child(_alt_group)
	_alt_group.add_child(_currency_icon("gem"))
	_alt_price = _label("", 26, CYAN, false, 2)
	_alt_price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_alt_group.add_child(_alt_price)
	_buy_button = _button("BUY", "BuyButton", _begin_purchase.bind("coins"), true)
	_buy_button.custom_minimum_size.y = 56
	_shop_actions.add_child(_buy_button)
	_buy_gem_button = _button("BUY", "BuyGemButton", _begin_purchase.bind("gems"), false)
	_buy_gem_button.custom_minimum_size.y = 48
	_buy_gem_button.add_theme_stylebox_override("normal", _style(CYAN, CYAN, 0, 10, 12))
	_buy_gem_button.add_theme_stylebox_override("hover", _style(Color("8ce6ef"), CYAN, 0, 10, 12))
	_buy_gem_button.add_theme_stylebox_override("pressed", _style(Color("4fc9d6"), CYAN, 0, 10, 12))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_buy_gem_button.add_theme_color_override(state, NAVY)
	_shop_actions.add_child(_buy_gem_button)
	_availability = _label("", 14, MUTED, true)
	_shop_actions.add_child(_availability)

	_upgrade_box = _vbox(8)
	info.add_child(_upgrade_box)
	var stage_head := _hbox(8)
	_upgrade_box.add_child(stage_head)
	_stage_caption = _label("STAGES 0 / 5", 13, MUTED, false, 1)
	_stage_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage_head.add_child(_stage_caption)
	var pips := _hbox(5)
	pips.name = "StageStars"
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage_head.add_child(pips)
	for s in GameState.STAGE_COUNT:
		var star := TextureRect.new()
		star.name = "StageStar%d" % s
		star.custom_minimum_size = Vector2(18, 18)
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(star)
		_stage_stars.append(star)
	_upgrade_cost_row = _hbox(8)
	_upgrade_cost_row.name = "UpgradeCostRow"
	_upgrade_box.add_child(_upgrade_cost_row)
	_stage_card_icon = TextureRect.new()
	_stage_card_icon.custom_minimum_size = Vector2(22, 22)
	_stage_card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_card_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stage_card_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_stage_card_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stage_card_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_cost_row.add_child(_stage_card_icon)
	_stage_card_value = _label("0 / 1", 22, CYAN, false, 2)
	_stage_card_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_cost_row.add_child(_stage_card_value)
	var stage_plus := _label("+", 18, MUTED, false, 1)
	stage_plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_cost_row.add_child(stage_plus)
	var cost_spacer := Control.new()
	cost_spacer.custom_minimum_size.x = 14
	cost_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_cost_row.add_child(cost_spacer)
	_upgrade_cost_row.add_child(_currency_icon("coin"))
	_stage_cost_value = _label("", 22, ORANGE, false, 2)
	_stage_cost_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_cost_row.add_child(_stage_cost_value)
	_stage_button = _button("UPGRADE", "StageButton", _stage_selected, false)
	_stage_button.custom_minimum_size.y = 48
	_upgrade_box.add_child(_stage_button)
	_upgrade_button = _button("UPGRADE SYSTEM", "UpgradeButton", _upgrade_selected, true)
	_upgrade_button.custom_minimum_size.y = 56
	_upgrade_box.add_child(_upgrade_button)
	_upgrade_note = _label("", 14, MUTED, true)
	_upgrade_box.add_child(_upgrade_note)
	_detail_status = _label("", 14, MUTED, true)
	_detail_status.name = "DetailStatus"
	_detail_status.custom_minimum_size.y = 22
	info.add_child(_detail_status)
	_ignore_mouse(info)
	return info_scroll

func _pill(bg: Color, label: Label) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _style(bg, bg, 0, 999, 0))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(margin)
	margin.add_child(label)
	return chip

func _stat_number_row(caption: String) -> Control:
	var row := _hbox(10)
	var name_label := _label(caption, 15, MUTED, false, 1)
	name_label.custom_minimum_size.x = 76
	row.add_child(name_label)
	var value := _label("", 20, INK, false, 2)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(value)
	if caption == "HP":
		_stat_hp_value = value
	elif caption == "SPEED":
		_stat_speed_value = value
	_stat_values[caption] = value
	return row

func _build_confirmation() -> void:
	_modal = Control.new()
	_modal.name = "PurchaseConfirmation"
	_canvas.add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.035, 0.065, 0.92)
	_modal.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog = PanelContainer.new()
	_dialog.custom_minimum_size.x = 440
	_dialog.add_theme_stylebox_override("panel", _style(Color("12233a"), Color("3a5a78"), 1, 16, 26))
	center.add_child(_dialog)
	var lines := _vbox(14)
	_dialog.add_child(lines)
	lines.add_child(_label("CONFIRM PURCHASE", 12, CYAN))
	_confirm_description = _label("", 24, INK, true)
	lines.add_child(_confirm_description)
	_confirm_price = _label("", 28, ORANGE, false, 2)
	lines.add_child(_confirm_price)
	_confirm_wallet = _label("", 14, MUTED, true)
	lines.add_child(_confirm_wallet)
	lines.add_child(_label("The chosen currency is deducted only after confirmation.", 13, MUTED, true))
	_confirm_error = _label("", 14, ERROR, true)
	lines.add_child(_confirm_error)
	var buttons := _hbox(12)
	lines.add_child(buttons)
	_cancel_button = _button("Cancel", "CancelPurchase", _dismiss_confirmation)
	_confirm_button = _button("Confirm purchase", "ConfirmPurchase", _confirm_purchase, true)
	for button in [_cancel_button, _confirm_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	_cancel_button.focus_neighbor_left = _cancel_button.get_path_to(_confirm_button)
	_cancel_button.focus_neighbor_right = _cancel_button.get_path_to(_confirm_button)
	_cancel_button.focus_previous = _cancel_button.get_path_to(_confirm_button)
	_cancel_button.focus_next = _cancel_button.get_path_to(_confirm_button)
	_confirm_button.focus_neighbor_left = _confirm_button.get_path_to(_cancel_button)
	_confirm_button.focus_neighbor_right = _confirm_button.get_path_to(_cancel_button)
	_confirm_button.focus_previous = _confirm_button.get_path_to(_cancel_button)
	_confirm_button.focus_next = _confirm_button.get_path_to(_cancel_button)
	_confirm_timer = Timer.new()
	_confirm_timer.one_shot = true
	_confirm_timer.wait_time = 0.3
	_confirm_timer.timeout.connect(_arm_confirmation)
	add_child(_confirm_timer)
	_modal.hide()

func _update_listing() -> void:
	var plural := "drones" if category == "drone" else "weapons"
	var is_empty := _items.is_empty()
	_list_scroll.visible = not is_empty
	_empty.visible = is_empty
	if not is_empty:
		return
	if section == "collection":
		_empty_title.text = "No %s yet" % plural
		_empty_description.text = "Your fleet starts with a Gen 1 drone.\nBuy one, then field it from a carrier pad." if category == "drone" else "Give your fleet its firepower.\nBuy a weapon, then mount it on an owned drone."
		_empty_cta.text = "Shop %s" % plural
	else:
		_empty_title.text = "No %s announced" % plural
		_empty_description.text = "Nothing in the catalog yet.\nCheck back soon."
		_empty_cta.text = "Browse Shop"

func _rebuild_cards() -> void:
	_cards.clear()
	_grids.clear()
	_clear_children(_feed)
	if section == "shop":
		for gen in range(1, GENERATIONS + 1):
			var indices: Array[int] = []
			for i in _items.size():
				if int(_items[i].get("generation", 1)) == gen:
					indices.append(i)
			if indices.is_empty():
				continue
			_feed.add_child(_section_header(gen))
			var grid := _new_grid()
			_feed.add_child(grid)
			for i in indices:
				_add_card(grid, i)
	else:
		var grid := _new_grid()
		_feed.add_child(grid)
		for i in _items.size():
			_add_card(grid, i)
	_update_card_styles()

func _new_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_grids.append(grid)
	return grid

func _generation_progress(gen: int) -> Vector2i:
	var total := 0
	var acquired := 0
	for id in GameState.PRODUCTS:
		var item := GameState.item_info(id)
		if String(item.get("kind", "")) != category or int(item.get("generation", 1)) != gen:
			continue
		total += 1
		if _owns_item(id):
			acquired += 1
	return Vector2i(acquired, total)

func _owns_item(id: String) -> bool:
	if category == "drone":
		return GameState.owns_drone(id)
	for weapon in GameState.weapons:
		if String(weapon.get("id", "")) == id:
			return true
	return false

func _section_header(gen: int) -> Control:
	var box := _vbox(8)
	var row := _hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var dot := PanelContainer.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", _style(CYAN, CYAN, 0, 999, 0))
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	var title := _label("GENERATION %d" % gen, 20, INK, false, 2)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var progress := _generation_progress(gen)
	var counter := _label("%d / %d" % [progress.x, progress.y], 15, CYAN if progress.x >= progress.y and progress.y > 0 else MUTED, false, 1)
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(counter)
	row.add_child(_label("ACQUIRED", 10, MUTED))
	var rule := HSeparator.new()
	rule.custom_minimum_size.y = 1
	box.add_child(rule)
	return box

func _add_card(grid: GridContainer, i: int) -> void:
	var item: Dictionary = _items[i]
	var id := String(item.get("id", ""))
	var card := Button.new()
	card.name = "Card_%s_%d" % [item.get("id", "model"), i]
	card.custom_minimum_size = Vector2(150, 178)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = String(item.get("name", ""))
	card.pressed.connect(_open_detail.bind(i))
	grid.add_child(card)
	_cards.append(card)
	var inset := _padding(10)
	card.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lines := _vbox(6)
	inset.add_child(lines)
	var picture := _icon(id, 96)
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(picture)
	var name_label := _label(String(item.get("name", "")), 15, INK, true, 1)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(name_label)
	var badge_text := ""
	if category == "weapon" and GameState.is_weapon_pair(id):
		badge_text = "×2"
	elif section == "collection" and category == "weapon":
		badge_text = "COPY %02d" % _weapon_copy_ordinal(item)
	if badge_text != "":
		var badge := _badge(badge_text, CYAN, RAISED)
		card.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_right = -2
		badge.offset_top = 2
	_ignore_mouse(inset)

func _weapon_copy_ordinal(item: Dictionary) -> int:
	var id := String(item.get("id", ""))
	var index := int(item.get("inventory_index", -1))
	var ordinal := 0
	for i in mini(index + 1, GameState.weapons.size()):
		if String(GameState.weapons[i].get("id", "")) == id:
			ordinal += 1
	return maxi(ordinal, 1)

func _badge(text: String, fg: Color, bg: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _style(bg, BORDER, 1, 999, 0))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := _label(text, 10, fg, false, 1)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(_padding_h(8, label))
	return chip

func _padding_h(amount: int, child: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", amount)
	margin.add_theme_constant_override("margin_right", amount)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(child)
	return margin

func _open_detail(index: int) -> void:
	if _modal.visible or index < 0 or index >= _items.size():
		return
	var item: Dictionary = _items[index]
	selected_id = String(item.get("id", ""))
	_selected_inventory_index = int(item.get("inventory_index", -1))
	_detail_open = true
	_set_status("")
	_update_card_styles()
	_update_detail()
	_update_pages()
	_load_viewer_model(selected_id)

func _close_detail() -> void:
	_detail_open = false
	_update_pages()
	_update_card_styles()

func _update_card_styles() -> void:
	for i in _cards.size():
		var item: Dictionary = _items[i]
		var active := String(item.get("id", "")) == selected_id
		if section == "collection" and category == "weapon":
			active = active and int(item.get("inventory_index", -1)) == _selected_inventory_index
		_cards[i].add_theme_stylebox_override("normal", _style(Color("153143") if active else PANEL, CYAN if active else BORDER, 2 if active else 1, 12))
		_cards[i].add_theme_stylebox_override("hover", _style(RAISED, CYAN, 1, 12))
		_cards[i].add_theme_stylebox_override("pressed", _style(Color("19384b"), CYAN, 2, 12))
		_cards[i].set_meta("selected", active)

func _selected_item() -> Dictionary:
	for item in _items:
		if String(item.get("id", "")) != selected_id:
			continue
		if section == "collection" and category == "weapon" and int(item.get("inventory_index", -1)) != _selected_inventory_index:
			continue
		return item
	return {}

func _update_detail() -> void:
	var item := _selected_item()
	if item.is_empty():
		return
	var item_generation := int(item.get("generation", 1))
	_detail_title.text = "DRONE MENU" if category == "drone" else "WEAPON MENU"
	_detail_name.text = String(item.get("name", ""))
	_gen_pill_label.text = "GEN %d" % item_generation
	_role_pill_label.text = String(item.get("role", "")).to_upper()
	_detail_desc.text = String(item.get("description", ""))
	var is_drone := category == "drone"
	var owned := (is_drone and GameState.owns_drone(selected_id)) or (not is_drone and _weapon_count(selected_id) > 0)
	var display_item := item
	if owned:
		var owned_entry: Dictionary = GameState._owned_entry(selected_id, "drone" if is_drone else "weapon")
		if not owned_entry.is_empty():
			display_item = item.duplicate(true)
			display_item.merge(owned_entry, true)
	_stat_hp_row.visible = is_drone
	_stat_speed_row.visible = is_drone
	if is_drone:
		var hp := GameState.drone_stat(selected_id, "hp", display_item)
		var speed := GameState.drone_stat(selected_id, "speed", display_item)
		_stat_hp_value.text = "%d" % int(hp)
		_stat_speed_value.text = "%d m/s" % int(speed)
	for row in _weapon_stat_rows:
		row.visible = not is_drone
	if not is_drone:
		_stat_values["DAMAGE / SHOT"].text = "%d" % int(GameState.weapon_stat(selected_id, "damage"))
		_stat_values["DAMAGE / MAG"].text = "%d" % GameState.weapon_damage_per_mag(selected_id)
		_stat_values["FIRE RATE"].text = "%.1f shots/s" % float(GameState.weapon_stat(selected_id, "fire_rate"))
		_stat_values["MAGAZINE"].text = "%d rounds" % int(GameState.weapon_stat(selected_id, "mag"))
		_stat_values["RELOAD"].text = "%.1f s" % float(GameState.weapon_stat(selected_id, "reload"))
		_stat_values["RANGE"].text = "%s · %d m" % [String(GameState.weapon_stat(selected_id, "range")), int(GameState.weapon_stat(selected_id, "range_m"))]
		var falloff := float(GameState.weapon_stat(selected_id, "falloff"))
		var falloff_label := "STEEP" if falloff >= 0.5 else "MILD"
		var archetype := "shotgun" if String(GameState.weapon_stat(selected_id, "range")) == "CLOSE" else "rifle"
		_stat_values["FALLOFF"].text = "%s %s · -%d%% at max" % [falloff_label, archetype, int(round(falloff * 100))]
	var ability := GameState.ability_of(selected_id)
	_ability_box.visible = is_drone and not ability.is_empty()
	if _ability_box.visible:
		_ability_name.text = String(ability.name)
		_ability_effect.text = String(ability.effect)
		_ability_timing.text = "%d s duration · %d s cooldown" % [int(ability.duration), int(ability.cooldown)]
		if ability.has("note"):
			_ability_timing.text += "\n%s" % String(ability.note)
	_clear_children(_stats)
	_add_stat("SYSTEM", "S%d" % int(display_item.get("system", 3)))
	if is_drone:
		_add_stat("CARRIER", String(display_item.get("carrier", "low")).to_upper())
		_add_stat("CHASSIS", str(GameState.chassis_limit(display_item)))
	else:
		_add_stat("CAPACITY", str(item.get("capacity", 0)))
		if section == "collection":
			_add_stat("LOADOUT", "PAIR · 2" if GameState.is_weapon_pair(selected_id) else "COPY %02d" % _weapon_copy_ordinal(item))
		else:
			_add_stat("OWNED", str(_weapon_count(selected_id)))
	_shop_actions.visible = not owned
	_upgrade_box.visible = owned
	if owned:
		_update_upgrade(display_item)
	else:
		var pair := not is_drone and GameState.is_weapon_pair(selected_id)
		var coin_price := GameState.price_of(selected_id, "coins")
		var gem_price := GameState.price_of(selected_id, "gems")
		var has_coin := coin_price >= 0
		var has_gem := gem_price >= 0
		_price_caption.text = "PURCHASE PRICE"
		_coin_group.visible = has_coin
		_price.text = _number(coin_price) if has_coin else ""
		_alt_group.visible = has_gem
		_alt_price.text = _number(gem_price) if has_gem else ""
		_buy_button.visible = has_coin
		_buy_button.disabled = (not has_coin) or _purchase_in_progress
		_buy_gem_button.visible = has_gem
		_buy_gem_button.disabled = (not has_gem) or _purchase_in_progress
		if is_drone:
			_buy_button.text = "BUY — %s COINS" % _number(coin_price)
		elif pair:
			_buy_button.text = "BUY PAIR — %s COINS" % _number(coin_price)
		else:
			_buy_button.text = "BUY — %s COINS" % _number(coin_price)
		_buy_gem_button.text = (("BUY PAIR — %s GEMS" if pair else "BUY — %s GEMS") % _number(gem_price)) if has_gem else "BUY"
		_availability.text = "Goes to your hangar. Field it from a carrier pad in the Aerie." if is_drone else ("Comes as a pair of two independent copies." if pair else "One independent copy.")

func _update_upgrade(item: Dictionary) -> void:
	var system := int(item.get("system", 3))
	var stage := GameState.stage_of(item)
	var maxed: bool = system >= int(GameState.SYSTEMS[GameState.SYSTEMS.size() - 1])
	_stage_caption.visible = not maxed
	for s in _stage_stars.size():
		_stage_stars[s].visible = not maxed
		_stage_stars[s].texture = _texture("star") if s < stage else _texture("star_greyed")
	_stage_caption.text = "STAGES %d / %d" % [stage, GameState.STAGE_COUNT]
	var stage_cost := GameState.stage_cost(item)
	var general_id := "general_drone" if category == "drone" else "general_weapon"
	_stage_card_icon.texture = load(GameState.reward_icon_path({"kind": "card", "card_id": general_id})) as Texture2D
	_upgrade_cost_row.visible = not maxed and stage_cost >= 0
	if _upgrade_cost_row.visible:
		var cards_available := GameState.available_stage_cards(item)
		_stage_card_value.text = "%s / %d" % [_number(cards_available), GameState.STAGE_CARD_COST]
		_stage_card_value.add_theme_color_override("font_color", ERROR if cards_available < GameState.STAGE_CARD_COST else CYAN)
		_stage_cost_value.text = _number(stage_cost)
		_stage_cost_value.add_theme_color_override("font_color", ERROR if GameState.coins < stage_cost else ORANGE)
	if maxed:
		_stage_button.visible = false
		_upgrade_button.visible = true
		_upgrade_button.text = "MAXED"
		_upgrade_button.disabled = true
		_upgrade_note.text = "System %d is the highest tier." % system
		return
	_stage_button.visible = stage_cost >= 0
	_stage_button.text = "UPGRADE"
	_stage_button.disabled = false
	var next: int = int(GameState.SYSTEMS[GameState.SYSTEMS.find(system) + 1])
	var gem_cost := GameState.system_gem_cost(item)
	var stages_done: bool = stage >= GameState.STAGE_COUNT
	_upgrade_button.visible = stages_done
	_upgrade_button.text = "SYSTEM %d → %d — %s GEMS" % [system, next, _number(gem_cost)]
	_upgrade_button.disabled = false
	if stages_done:
		if category == "drone":
			_upgrade_note.text = "Raises the chassis limit to %d." % int(GameState.CHASSIS_LIMITS[String(item.get("carrier", "low"))][next])
		else:
			_upgrade_note.text = "Raises this copy to System %d." % next
	else:
		_upgrade_note.text = "Complete all %d stage upgrades to unlock System %d." % [GameState.STAGE_COUNT, next]

func _add_stat(caption: String, value: String) -> void:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.add_theme_stylebox_override("panel", _style(RAISED, BORDER, 1, 8, 8))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_child(chip)
	var lines := _vbox(2)
	chip.add_child(lines)
	lines.add_child(_label(caption, 12, MUTED, false, 1))
	lines.add_child(_label(value, 20, INK, false, 2))

func _upgrade_selected() -> void:
	if _modal.visible or selected_id == "":
		return
	var result := GameState.upgrade_system_at(category, _upgrade_index())
	refresh()
	if _detail_open:
		_load_viewer_model(selected_id)
	if result == "":
		var system := int(GameState._owned_entry(selected_id, category).get("system", 0))
		_set_status("%s upgraded to System %d." % [GameState.item_info(selected_id).get("name", selected_id), system])
	else:
		_set_status(result, true)

func _stage_selected() -> void:
	if _modal.visible or selected_id == "":
		return
	var result := GameState.upgrade_stage_at(category, _upgrade_index())
	refresh()
	if _detail_open:
		_load_viewer_model(selected_id)
	if result == "":
		var stage := GameState.stage_of(GameState._owned_entry(selected_id, category))
		_set_status("%s · STAGE %d" % [String(GameState.item_info(selected_id).get("name", selected_id)), stage])
	elif result == "Not enough coins." or result == "Not enough upgrade cards.":
		_set_status("Not enough coins or upgrade cards.", true)
	else:
		_set_status(result, true)

func _upgrade_index() -> int:
	if category == "drone":
		return _roster_index_of(selected_id)
	if _selected_inventory_index >= 0:
		return _selected_inventory_index
	for i in GameState.weapons.size():
		if String(GameState.weapons[i].get("id", "")) == selected_id:
			return i
	return -1

func _roster_index_of(id: String) -> int:
	for i in GameState.roster.size():
		if String(GameState.roster[i].get("id", "")) == id:
			return i
	var hangar_index := GameState.hangar_index_of(id)
	return GameState.roster.size() + hangar_index if hangar_index >= 0 else -1

func _weapon_count(id: String) -> int:
	var count := 0
	for weapon in GameState.weapons:
		if String(weapon.get("id", "")) == id:
			count += 1
	return count

func _purchase_error(id: String, currency: String = "coins") -> String:
	var info: Dictionary = GameState.item_info(id)
	if info.is_empty():
		return "This model is unavailable."
	if String(info.get("kind", "")) == "drone" and GameState.owns_drone(id):
		return "Already in your hangar or fleet."
	return GameState.purchase_error(id, currency)

func _begin_purchase(currency: String = "coins") -> void:
	if section != "shop" or selected_id == "" or _modal.visible or _purchase_in_progress:
		return
	var reason := _purchase_error(selected_id, currency)
	if reason != "":
		refresh()
		_set_status(reason, true)
		return
	_pending_id = selected_id
	_pending_currency = currency
	var item: Dictionary = GameState.item_info(_pending_id)
	_pending_price = GameState.price_of(_pending_id, currency)
	_confirmation_armed = false
	_confirm_button.disabled = true
	var prompt := "Buy %s?" % item.get("name", _pending_id)
	if String(item.get("kind", "")) == "weapon" and GameState.is_weapon_pair(_pending_id):
		prompt = "Buy %s pair?" % item.get("name", _pending_id)
	_confirm_description.text = prompt
	_confirm_price.text = "%s %s" % [_number(_pending_price), "GEMS" if currency == "gems" else "COINS"]
	_confirm_price.add_theme_color_override("font_color", CYAN if currency == "gems" else ORANGE)
	_previous_focus = get_viewport().gui_get_focus_owner()
	_modal.show()
	_update_confirmation()
	_cancel_button.grab_focus()
	_confirm_timer.start()

func _arm_confirmation() -> void:
	if _modal.visible and _pending_id != "":
		_confirmation_armed = true
		_update_confirmation()

func _update_confirmation() -> void:
	if not _modal.visible or _pending_id == "":
		return
	_confirm_wallet.text = "Balance: %s COINS · %s GEMS" % [GameState.coins_text(), GameState.gems_text()]
	var reason := _purchase_error(_pending_id, _pending_currency)
	if GameState.price_of(_pending_id, _pending_currency) != _pending_price:
		reason = "The price changed. Cancel and review this model again."
	_confirm_error.text = reason
	_confirm_error.visible = reason != ""
	_confirm_button.disabled = not _confirmation_armed or _purchase_in_progress or reason != ""

func _confirm_purchase() -> void:
	if not _modal.visible or _pending_id == "" or not _confirmation_armed or _purchase_in_progress:
		return
	_update_confirmation()
	if _confirm_button.disabled:
		return
	var id := _pending_id
	var info: Dictionary = GameState.item_info(id)
	_purchase_in_progress = true
	_confirmation_armed = false
	_confirm_button.disabled = true
	_pending_id = ""
	var reason: String = GameState.purchase(id, _pending_currency)
	_dismiss_confirmation(false)
	refresh()
	if reason != "":
		_set_status(reason, true)
	else:
		var result := "%s purchased." % info.get("name", id)
		result += " Added to your hangar — field it from a carrier pad in the Aerie." if info.get("kind", "") == "drone" else (" The pair is ready in Inventory." if GameState.is_weapon_pair(id) else " Your new copy is ready in Inventory.")
		_set_status(result)
	if _detail_open:
		_load_viewer_model(selected_id)
	call_deferred("_finish_purchase")

func _finish_purchase() -> void:
	_purchase_in_progress = false
	if _built:
		_update_detail()

func _dismiss_confirmation(restore_focus: bool = true) -> void:
	_confirm_timer.stop()
	_modal.hide()
	_pending_id = ""
	_confirmation_armed = false
	_confirm_button.disabled = true
	if restore_focus and is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()

func _change_section(value: String) -> void:
	if _modal.visible:
		return
	section = value
	_detail_open = false
	_selected_inventory_index = -1
	_reset_view()

func _change_category(value: String) -> void:
	if _modal.visible:
		return
	category = value
	_detail_open = false
	selected_id = ""
	_selected_inventory_index = -1
	_reset_view()

func _browse_available() -> void:
	section = "shop"
	_detail_open = false
	selected_id = ""
	_selected_inventory_index = -1
	_reset_view()
	_shop_tab.grab_focus()

func _reset_view() -> void:
	_list_scroll.scroll_vertical = 0
	_set_status("")
	refresh()

func _request_close() -> void:
	_dismiss_confirmation(false)
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _modal.visible:
			_dismiss_confirmation()
		elif _detail_open:
			_close_detail()
		else:
			_request_close()
		get_viewport().set_input_as_handled()

func _on_inventory_changed() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		call_deferred("_flush_refresh")

func _flush_refresh() -> void:
	if _refresh_queued:
		_refresh_queued = false
		if is_visible_in_tree():
			refresh()

func _on_visibility_changed() -> void:
	if _built and not is_visible_in_tree():
		_dismiss_confirmation(false)
		_set_viewer_active(false)

func _set_viewer_active(active: bool) -> void:
	_viewer_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func _viewer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		match mouse.button_index:
			MOUSE_BUTTON_LEFT:
				_viewer_dragging = mouse.pressed
				_viewer_last_x = mouse.position.x
			MOUSE_BUTTON_WHEEL_UP:
				_viewer_pivot.rotation_degrees.y += 16.0
			MOUSE_BUTTON_WHEEL_DOWN:
				_viewer_pivot.rotation_degrees.y -= 16.0
	elif event is InputEventMouseMotion and _viewer_dragging:
		var motion := event as InputEventMouseMotion
		_viewer_pivot.rotation_degrees.y += motion.relative.x * 0.5
		_viewer_last_x = motion.position.x
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_viewer_dragging = touch.pressed
		_viewer_last_x = touch.position.x
	elif event is InputEventScreenDrag and _viewer_dragging:
		var drag := event as InputEventScreenDrag
		_viewer_pivot.rotation_degrees.y += drag.relative.x * 0.5

func _load_viewer_model(id: String) -> void:
	for child in _viewer_pivot.get_children():
		_viewer_pivot.remove_child(child)
		child.queue_free()
	if id == "":
		return
	var path := DroneCatalog.path_for(id, "player", GameState.graphics_tier)
	if path == "" or not ResourceLoader.exists(path):
		return
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return
	var pair := category == "weapon" and GameState.is_weapon_pair(id)
	var yaw_deg := 0.0
	if category == "weapon":
		yaw_deg = float(DroneCatalog.AIRFRAMES.get(id, {}).get("yaw", 0.0))
	var copies: Array[Node3D] = []
	for c in (2 if pair else 1):
		var copy := packed.instantiate() as Node3D
		if copy == null:
			continue
		for child in copy.get_children():
			if child is Camera3D or child is Light3D:
				child.queue_free()
		ToonStyle.apply(copy)
		copies.append(copy)
	if copies.is_empty():
		return
	var bounds := DroneCatalog.mesh_bounds(copies[0])
	for axis_copy in copies:
		axis_copy.rotation_degrees.y = yaw_deg
	var longest := maxf(maxf(bounds.size.x, bounds.size.y), bounds.size.z)
	var scale := 2.2 / maxf(longest, 0.001)
	# Horizontal extents after the display yaw: barrels face depth, so side-by-side
	# separation runs across the screen instead of barrel-to-barrel.
	var ex := bounds.size.x
	var ez := bounds.size.z
	if int(absf(yaw_deg)) % 180 == 90:
		var wider := ex
		ex = ez
		ez = wider
	var side := 0.0
	var depth := 0.0
	if pair:
		side = ex * scale + 0.12 + ez * scale * 0.2
		var projected := side + ex * scale + ez * scale * 0.42
		if projected > 3.2:
			scale *= 3.2 / projected
			side = ex * scale + 0.12 + ez * scale * 0.2
		depth = ez * scale
	for i in copies.size():
		var copy: Node3D = copies[i]
		copy.scale = Vector3.ONE * scale
		var offset := -bounds.get_center() * scale
		if pair:
			offset.x += -0.5 * side if i == 0 else 0.5 * side
			offset.z += 0.3 * depth if i == 0 else -0.3 * depth
		copy.position = offset
		_viewer_pivot.add_child(copy)
	_viewer_pivot.rotation_degrees.y = 25.0

func _set_status(message: String, is_error: bool = false) -> void:
	_status.text = message
	_status.add_theme_color_override("font_color", ERROR if is_error else CYAN)
	_detail_status.text = message
	_detail_status.add_theme_color_override("font_color", ERROR if is_error else CYAN)

func _resize_layout() -> void:
	if not _built:
		return
	var compact := size.x < 1000.0
	var inset := 14 if compact else 20
	for side in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, inset)
	_header_title.add_theme_font_size_override("font_size", 24 if compact else 30)
	_header_subtitle.visible = size.y >= 520.0
	_dialog.custom_minimum_size.x = minf(440.0, maxf(280.0, size.x - 32.0))
	_resize_grid()

func _resize_grid() -> void:
	if not _built:
		return
	var available := _list_scroll.size.x - 16.0
	var columns := clampi(int((available + 14.0) / 164.0), 2, 6)
	for grid in _grids:
		grid.columns = columns

func _texture(id: String) -> Texture2D:
	if id == "":
		return null
	if _icons.has(id):
		return _icons[id] as Texture2D
	var path := "res://assets/icons/%s.png" % id
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var loaded := ResourceLoader.load(path, "Texture2D") as Texture2D
	if loaded != null:
		_icons[id] = loaded
	return loaded

func _icon(id: String, height: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size.y = height
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.texture = _texture(id)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

func _button(text: String, node_name: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size.y = 48
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_font_override("font", _font_semibold)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	if primary:
		button.add_theme_stylebox_override("normal", _style(ORANGE, ORANGE, 0, 10, 12))
		button.add_theme_stylebox_override("hover", _style(Color("ffbe86"), ORANGE, 0, 10, 12))
		button.add_theme_stylebox_override("pressed", _style(Color("ec9550"), ORANGE, 0, 10, 12))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, NAVY)
	return button

func _set_tab(button: Button, active: bool, accent: Color) -> void:
	button.add_theme_color_override("font_color", accent if active else MUTED)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", accent)
	button.add_theme_color_override("font_focus_color", INK if active else MUTED)
	var underline := button.get_node_or_null("Underline") as ColorRect
	if underline != null:
		underline.visible = active
		underline.color = accent
	button.set_meta("selected", active)

func _label(text: String, font_size: int = 16, color: Color = INK, wrap: bool = false, weight: int = 0) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if weight == 2:
		label.add_theme_font_override("font", _font_bold)
	elif weight == 1:
		label.add_theme_font_override("font", _font_semibold)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _vbox(spacing: int = 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	return box

func _hbox(spacing: int = 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	return box

func _padding(amount: int) -> MarginContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, amount)
	return margin

func _scroll(node_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.scroll_deadzone = 12
	return scroll

func _style(fill: Color, border: Color, width: int = 0, radius: int = 8, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

func _make_theme() -> Theme:
	var ui := Theme.new()
	ui.default_font = _font_medium
	ui.default_font_size = 17
	ui.set_color("font_color", "Label", INK)
	for type_name in ["Button", "OptionButton"]:
		ui.set_font("font", type_name, _font_semibold)
		ui.set_stylebox("normal", type_name, _style(RAISED, BORDER, 1, 8, 12))
		ui.set_stylebox("hover", type_name, _style(Color("20394e"), CYAN, 1, 8, 12))
		ui.set_stylebox("pressed", type_name, _style(Color("193547"), CYAN, 1, 8, 12))
		ui.set_stylebox("disabled", type_name, _style(Color("152131"), BORDER, 1, 8, 12))
		ui.set_stylebox("focus", type_name, _style(Color(0, 0, 0, 0), CYAN, 2, 8, 0))
		ui.set_color("font_color", type_name, INK)
		ui.set_color("font_hover_color", type_name, INK)
		ui.set_color("font_pressed_color", type_name, CYAN)
		ui.set_color("font_focus_color", type_name, INK)
		ui.set_color("font_disabled_color", type_name, MUTED)
	ui.set_stylebox("panel", "PopupMenu", _style(PANEL, BORDER, 1, 8, 8))
	ui.set_stylebox("hover", "PopupMenu", _style(RAISED, CYAN, 1, 6, 8))
	ui.set_color("font_color", "PopupMenu", INK)
	ui.set_color("font_hover_color", "PopupMenu", CYAN)
	ui.set_font_size("font_size", "PopupMenu", 16)
	ui.set_stylebox("panel", "TooltipPanel", _style(PANEL, BORDER, 1, 6, 10))
	ui.set_color("font_color", "TooltipLabel", INK)
	ui.set_stylebox("scroll", "VScrollBar", _style(NAVY, NAVY, 0, 5, 5))
	ui.set_stylebox("grabber", "VScrollBar", _style(BORDER, BORDER, 0, 5, 5))
	ui.set_stylebox("grabber_highlight", "VScrollBar", _style(CYAN, CYAN, 0, 5, 5))
	ui.set_stylebox("grabber_pressed", "VScrollBar", _style(CYAN, CYAN, 0, 5, 5))
	ui.set_stylebox("separator", "HSeparator", _style(BORDER, BORDER, 0, 0, 0))
	return ui

func _ignore_mouse(node: Node) -> void:
	if node is Control and not node is Button:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _number(value: int) -> String:
	var raw := str(value)
	var grouped := ""
	for i in raw.length():
		if i > 0 and (raw.length() - i) % 3 == 0:
			grouped += ","
		grouped += raw[i]
	return grouped
