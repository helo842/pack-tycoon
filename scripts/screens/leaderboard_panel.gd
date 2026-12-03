# LeaderboardPanel - el SALON DE LA FAMA: los records de la cuenta (Game.records).
#
# Se abre con el trofeo de la barra de arriba, pegado a la TIENDA (o a la
# izquierda de MASCOTAS cuando sale). Cinco pestañas, una por record: lo que se
# tardo en el primer rebirth y en la primera ascension (tiempo de juego, contado
# con Game.total_seconds) y lo mas que se ha llegado a tener de dinero, monedas
# de rebirth y puntos de ascension.
#
# VA EN ORO Y NEGRO, no en carton (pedido 2026-12-03: "es un salon de fama, lo
# mejor de lo mejor"): la chapa de la tienda teñida de oro, terciopelo oscuro
# dentro, doble marco dorado, polvo de oro que sube, coronas a los lados del
# titulo y tu fila como una placa dorada que brilla.
#
# shortcut: sin servidor la tabla tiene una fila, la tuya, y tres placas vacias
# debajo. Para ver a los demas hace falta una base de datos que reciba los
# records y devuelva la lista; se pintarian en esas placas, ordenadas (tiempos
# de menos a mas, lo demas al reves).
class_name LeaderboardPanel
extends Control

signal closed()

## El interior de ui_panel_shop (como HelpPanel): x 224..1696, y 140..940.
const INSIDE := Rect2(224, 140, 1472, 800)
const PANEL_TINT := Color(1.55, 1.2, 0.45)
const VEIL := Color(0.10, 0.06, 0.0, 0.8)
## El terciopelo de dentro y el de las placas apagadas.
const VELVET := Color8(28, 14, 12)
const VELVET_L := Color8(52, 26, 16)
const PLAQUE := Color8(96, 54, 6)
const SILVER := Color8(200, 208, 224)
const BRONZE := Color8(206, 122, 64)

const TITLE_Y := 222.0
const TABS_Y := 340.0
const TAB_H := 60.0
const TAB_GAP := 16.0
const TABS_X := Vector2(272, 1648)
const HEAD_Y := 425.0
const ROW_Y0 := 495.0
const ROW_H := 64.0
const ROW_STEP := 80.0
const ROWS := 4
## Las tres columnas de la tabla (centros en x).
const COL_RANK := 400.0
const COL_NAME := 780.0
const COL_VALUE := 1340.0

## Una pestaña por record: la clave en Game.records, el rotulo y si es un tiempo.
## Rotulos de una palabra: con "Primera ascension" las cinco salian a 17 px. La
## cabecera de la columna dice el resto.
const TABS := [
	{"id": "first_rebirth", "tab": "Rebirth", "col": "Tiempo hasta el primero", "time": true,
		"tip": "Cuánto jugaste hasta tu primer rebirth"},
	{"id": "first_ascension", "tab": "Ascensión", "col": "Tiempo hasta la primera", "time": true,
		"tip": "Cuánto jugaste hasta tu primera ascensión"},
	{"id": "money", "tab": "Dinero", "col": "Lo más que has tenido", "time": false,
		"tip": "Lo más que has tenido en el contador de dinero"},
	{"id": "rebirth_coins", "tab": "Monedas", "col": "Monedas de rebirth", "time": false,
		"tip": "Lo más que has tenido de monedas de rebirth"},
	{"id": "ascension_points", "tab": "Puntos", "col": "Puntos de ascensión", "time": false,
		"tip": "Lo más que has tenido de puntos de ascensión"},
]

var _tab := 0
var _tabs: Array = []
var _col: Label
var _value: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# El velo va PRIMERO: MainRoot._pop_in lo trata como el primer hijo.
	var veil := UIKit.veil()
	veil.color = VEIL
	add_child(veil)
	add_child(UIKit.panel("ui_panel_shop"))
	get_child(1).modulate = PANEL_TINT
	add_child(_rect(INSIDE, VELVET))
	add_child(_gold_dust())
	_frame(INSIDE.grow(-14.0), 8.0, Palette.GOLD_XL)
	_frame(INSIDE.grow(-30.0), 4.0, Palette.GOLD_D)

	# El titulo entre dos coronas (la de LEYENDA, la corona del arbol).
	add_child(UIKit.label_at("Salón de la fama", Vector2(960, TITLE_Y), Vector2(1000, 76),
			52, Palette.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 0, true))
	for x in [530.0, 1390.0]:
		add_child(UIKit.image("tree_legend", Vector2(x, TITLE_Y), Vector2(84, 84)))
	add_child(UIKit.label_at("Lo mejor de lo mejor", Vector2(960, TITLE_Y + 54.0),
			Vector2(800, 36), 21, Palette.CREAM_D, HORIZONTAL_ALIGNMENT_CENTER, 0, true))

	var close := UIKit.close_button(UIKit.PANEL_CLOSE)
	close.pressed.connect(_close)
	close.modulate = PANEL_TINT
	add_child(close)
	_build_tabs()
	_build_table()
	add_child(UIKit.label_at("Solo sale tu partida: para ver a los demás jugadores hace"
			+ " falta un servidor.", Vector2(960, 870), Vector2(1400, 36), 21,
			Color(Palette.CREAM_D, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 0, true))
	_paint()


func _build_tabs() -> void:
	var ancho := (TABS_X.y - TABS_X.x - TAB_GAP * float(TABS.size() - 1)) / float(TABS.size())
	# Una sola letra para las cinco: cada una encogida a su medida salian cinco tamaños.
	var letra := UIKit.row_size(TABS.map(func(t: Dictionary) -> String: return str(t["tab"])),
			ancho - 24.0, 26)
	for i in TABS.size():
		var rect := Rect2(Vector2(TABS_X.x + (ancho + TAB_GAP) * i, TABS_Y - TAB_H * 0.5),
				Vector2(ancho, TAB_H))
		var back := _rect(rect, VELVET_L)
		add_child(back)
		var borde := _frame(rect, 4.0, Palette.GOLD_D)
		var text := str(TABS[i]["tab"])
		var label := UIKit.label_at(text, rect.get_center(), rect.size - Vector2(16, 8),
				letra, Palette.GOLD_L, HORIZONTAL_ALIGNMENT_CENTER, 0, true)
		add_child(label)
		var hit := UIKit.hit_area(self, rect, str(TABS[i]["tip"]))
		hit.pressed.connect(_set_tab.bind(i))
		_tabs.append({"back": back, "label": label, "frame": borde})


## La cabecera y cuatro placas: la primera es la tuya (dorada, con el trofeo) y
## las otras tres esperan a los demas jugadores (apagadas, con su metal).
func _build_table() -> void:
	for col in [[COL_RANK, "Puesto"], [COL_NAME, "Jugador"]]:
		add_child(_cell(str(col[1]), float(col[0]), HEAD_Y, Palette.GOLD_L, 24))
	_col = _cell("", COL_VALUE, HEAD_Y, Palette.GOLD_L, 24)
	add_child(_col)
	var metal := [Palette.GOLD_HI, SILVER, BRONZE, Palette.CREAM_D]
	for i in ROWS:
		var y := ROW_Y0 + ROW_STEP * i
		var rect := Rect2(TABS_X.x, y - ROW_H * 0.5, TABS_X.y - TABS_X.x, ROW_H)
		var tuya := i == 0
		add_child(_rect(rect, PLAQUE if tuya else Color(VELVET_L, 0.7)))
		var borde := _frame(rect, 4.0, Palette.GOLD_XL if tuya else Color(Palette.GOLD_D, 0.5))
		var tono: Color = metal[i] if tuya else Color(metal[i], 0.45)
		add_child(_cell(str(i + 1), COL_RANK, y, tono, 32))
		if tuya:
			add_child(UIKit.image("ui_icon_achievement", Vector2(COL_RANK - 70.0, y),
					Vector2(52, 52)))
			add_child(_cell("Tú", COL_NAME, y, Palette.CREAM, 30))
			_value = _cell("", COL_VALUE, y, Palette.GOLD_HI, 32)
			add_child(_value)
			_shine(borde)
		else:
			add_child(_cell("-", COL_NAME, y, tono, 28))
			add_child(_cell("-", COL_VALUE, y, tono, 28))


func _cell(text: String, x: float, y: float, color: Color, size: int = 28) -> Label:
	return UIKit.label_at(text, Vector2(x, y), Vector2(520, 50), size, color,
			HORIZONTAL_ALIGNMENT_CENTER, 0, true)


func _rect(r: Rect2, color: Color) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Un marco de `width` px por dentro de `r` (cuatro tiras, sin esquinas
## redondas: es pixel art). Devuelve el nodo que agrupa las cuatro.
func _frame(r: Rect2, width: float, color: Color) -> Control:
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for tira in [Rect2(r.position, Vector2(r.size.x, width)),
			Rect2(r.position + Vector2(0, r.size.y - width), Vector2(r.size.x, width)),
			Rect2(r.position, Vector2(width, r.size.y)),
			Rect2(r.position + Vector2(r.size.x - width, 0), Vector2(width, r.size.y))]:
		g.add_child(_rect(tira, color))
	add_child(g)
	return g


## El marco de tu placa respira: del oro al blanco y vuelta, sin parar.
func _shine(node: CanvasItem) -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(node, "modulate", Color(1.5, 1.4, 1.1), 0.9) \
			.set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "modulate", Color.WHITE, 0.9).set_trans(Tween.TRANS_SINE)


## Polvo de oro que sube por el terciopelo, como las particulas moradas de la
## ascension (mismo pixel blanco teñido por la rampa).
func _gold_dust() -> Control:
	var clip := Control.new()
	clip.position = INSIDE.position
	clip.size = INSIDE.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := CPUParticles2D.new()
	p.position = Vector2(INSIDE.size.x * 0.5, INSIDE.size.y + 10.0)
	p.texture = AscensionPanel._pixel()
	p.amount = 60
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(INSIDE.size.x * 0.5, 4.0)
	p.direction = Vector2(0, -1)
	p.spread = 8.0
	p.gravity = Vector2(0, -15)
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 120.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.0
	var tonos := Gradient.new()
	tonos.offsets = PackedFloat32Array([0.0, 1.0])
	tonos.colors = PackedColorArray([Palette.GOLD, Palette.GOLD_HI])
	p.color_initial_ramp = tonos
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.55),
		Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	clip.add_child(p)
	return clip


func _set_tab(i: int) -> void:
	if i == _tab:
		return
	Sound.click()
	_tab = i
	_paint()


## La pestaña elegida es una chapa de oro con letra oscura; las otras, terciopelo
## con borde y letra dorados.
func _paint() -> void:
	for i in _tabs.size():
		var activa := i == _tab
		(_tabs[i]["back"] as ColorRect).color = Palette.GOLD_XL if activa else VELVET_L
		(_tabs[i]["frame"] as CanvasItem).modulate = Color(1.6, 1.5, 1.2) if activa else Color.WHITE
		(_tabs[i]["label"] as Label).add_theme_color_override("font_color",
				Palette.NIGHT_DD if activa else Palette.GOLD_L)
	var tab: Dictionary = TABS[_tab]
	_col.text = str(tab["col"])
	_value.text = value_text(str(tab["id"]))


## Lo que sale en la columna del record `id` (static para que lo prueben los tests).
static func value_text(id: String) -> String:
	var v = Game.records.get(id, 0)
	if id in ["first_rebirth", "first_ascension"]:
		return time_text(float(v))
	return PixelNumber.format(int(v))


## "1 h 05 min", "12 min 30 s" o "45 s". Los dos valores negativos de
## Game.records son "todavia no" y "paso antes de que se guardaran los records".
static func time_text(seconds: float) -> String:
	if seconds == Game.NO_RECORD:
		return "Todavía no"
	if seconds < 0.0:
		return "Sin dato"
	var s := int(seconds)
	if s >= 3600:
		return "%d h %02d min" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%d min %02d s" % [s / 60, s % 60]
	return "%d s" % s


## Quien lo abrio (la barra de la partida) lo saca del velo con pop_veil.
func _close() -> void:
	Sound.click()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
