# smoke_test - prueba de integracion del bucle completo.
# Recorre el bucle entero sin tocar el raton: comprar, abrir, revelar, vender.
extends Node

const MAIN_SCENE := preload("res://scenes/Main.tscn")

## Interior de los paneles de overlay, medido sobre el sprite: ui_panel_shop.png
## y sus hermanos son de 1600x960 y se dibujan centrados (x 160..1760,
## y 60..1020), con un marco dorado de 48 px. Lo de dentro va de 224 a 1696 y
## de 140 a 940. Es la caja contra la que se comprueba que no se sale nada.
const PANEL := Rect2(224, 140, 1472, 800)
## La tienda usa tambien la cinta de la cabecera (y 92..172) para el titulo y el
## dinero; la caja del titulo asoma unos px por arriba (la Label mide 88 de alto).
const PANEL_TIENDA := Rect2(224, 84, 1472, 856)
const PANTALLA := Rect2(0, 0, 1920, 1080)

var _main: MainRoot = null
var _game = null
var _fails: Array = []


func _ready() -> void:
	_run()


func _check(what: String, ok: bool) -> void:
	if ok:
		print("  OK    ", what)
	else:
		print("  falla ", what)
		_fails.append(what)


## Que el indice de sprites este completo y bien.
##
## Los sprites viven en subcarpetas (Sprites/loot/, Sprites/ui/...) y el juego los
## pide por nombre corto, translatingido con Sprites/index.tsv. Si un sprite no
## esta en el indice se ve como un hueco en la pantalla sin ningun error, que es
## la forma mas mala de romperse. Este check recorre el arbol entero y avisa.
##
## El indice lo escribe tools/make_sprites.py. El recorrido de aqui es
## independiente a proposito: si los dos se equivocaran igual, compararlos no
## serviria de nada.
func _check_sprites() -> void:
	var en_disco: Array[String] = []
	_recorrer("res://Sprites", en_disco)
	_check("hay sprites que comprobar", en_disco.size() > 100)

	var faltan: Array[String] = []
	for rel in en_disco:
		if not rel.ends_with(".png"):
			continue
		if Sprites.path_of(rel.get_file().get_basename()) == "":
			faltan.append(rel)
	_check("todos los PNG estan en el indice", faltan.is_empty())
	for f in faltan:
		print("        sin indice: ", f)

	# Y al reves: que no haya entradas del indice que apunten a nada. Un indice
	# con rutas muertas hace que al borrar un sprite el juego se quede con la
	# entrada y avise en cada carga.
	var rotas: Array[String] = []
	for nombre in Sprites.index_names():
		var rel := Sprites.path_of(nombre)
		if rel == "" or not ResourceLoader.exists("res://Sprites/" + rel):
			rotas.append(nombre)
	_check("ninguna entrada del indice apunta a un fichero que falte",
			rotas.is_empty())
	for r in rotas:
		print("        entrada rota: ", r)

	# Y que CARGUEN. Es la fuga que se cuela entre las dos de arriba: el PNG y la
	# entrada del indice pueden estar bien y el sprite seguir saliendo como un
	# hueco vacio, porque el .import apunta a un .ctex que no esta en
	# .godot/imported/. Pasa al copiar el proyecto sin la cache de importacion
	# (que es lo que hace el rsync de aqui a ~/proyecto-godot), y no revienta
	# nada: sale un Control sin textura, sin un solo error de GDScript. Es el
	# hermano del check de los sonidos, que ya hacia esto mismo.
	var sin_cargar: Array[String] = []
	for nombre_png in Sprites.index_names():
		var ruta := Sprites.path_of(nombre_png)
		# Solo las texturas: el indice tambien lleva la fuente, y la hoja del
		# .fnt va con importer="skip" (no es una textura del juego).
		if not ruta.ends_with(".png") or not _lo_importa_godot("res://Sprites/" + ruta):
			continue
		if Sprites.tex(nombre_png) == null:
			sin_cargar.append(nombre_png)
	_check("todos los PNG del indice cargan", sin_cargar.is_empty())
	for s in sin_cargar:
		print("        no carga: ", s)


## ¿Godot importa este fichero?
##
## No todos los PNG del indice son texturas del juego: la hoja de la fuente
## (font_pack.png) lleva importer="skip", porque es la fuente del .fnt y no una
## imagen que el juego dibuje. Se le pregunta al propio .import en vez de llevar
## una lista de excepciones, que se queda vieja en cuanto entra otro caso.
func _lo_importa_godot(full: String) -> bool:
	var f := FileAccess.open(full + ".import", FileAccess.READ)
	if f == null:
		return true
	var txt := f.get_as_text()
	f.close()
	return not txt.contains("importer=\"skip\"")


## Que no falte ningun sonido, que carguen y que los volumenes lleguen al bus.
##
## Igual que con los sprites, un sonido que no esta en el indice no suena y no
## da ningun error, asi que no habria forma de enterarse jugando. Aqui se
## recorre la carpeta entera y se compara con Sounds/index.tsv.
func _check_sounds() -> void:
	var en_disco: Array[String] = []
	_recorrer("res://Sounds", en_disco)
	var wavs: Array[String] = []
	for rel in en_disco:
		if rel.ends_with(".wav"):
			wavs.append(rel)
	_check("hay sonidos que comprobar", wavs.size() >= 5)

	var sin_indice: Array[String] = []
	for rel in wavs:
		if not Sound.exists(rel.get_file().get_basename()):
			sin_indice.append(rel)
	_check("todos los WAV estan en el indice", sin_indice.is_empty())
	for f in sin_indice:
		print("        sin indice: ", f)

	var rotos: Array[String] = []
	for nombre in Sound.index_names():
		if not ResourceLoader.exists(Sound.path_of(nombre)) or Sound.stream(nombre) == null:
			rotos.append(nombre)
	_check("todos los sonidos del indice cargan", rotos.is_empty())
	for r in rotos:
		print("        entrada rota: ", r)

	# Los dos buses que crea el autoload. Sin ellos, los deslizadores de los
	# ajustes no tienen donde aplicar el volumen y se quedan en nada.
	for bus in [Sound.BUS_MUSIC, Sound.BUS_SFX]:
		_check("existe el bus %s" % bus, AudioServer.get_bus_index(bus) >= 0)

	# El bucle de la musica. El importador deja los WAV sin bucle a proposito
	# (si no, los efectos se repetirian solos), asi que si no se montara aqui la
	# musica sonaria una vez y se callaria para el resto de la partida.
	var musica := Sound.stream("music_backroom") as AudioStreamWAV
	_check("la musica esta en el indice", musica != null)
	if musica != null:
		_check("el bucle de la musica tiene fin", Sound.loop_end_frames(musica) > 1000)
	# La musica que suena de verdad (Stream Cafe, OGG de una hora) y su bucle.
	var ost := Sound.stream(Sound.MUSIC) as AudioStreamOggVorbis
	_check("la musica de fondo (%s) esta importada" % Sound.MUSIC, ost != null)
	if ost != null:
		_check("la musica de fondo dura mas de 50 min", ost.get_length() > 3000.0)
		var en_bucle := Sound._make_loop(ost) as AudioStreamOggVorbis
		_check("la musica de fondo va en bucle", en_bucle != null and en_bucle.loop)
		_check("el bucle no toca el recurso cacheado", not ost.loop)

	# Que el volumen de los ajustes llegue de verdad al bus, que es lo que unia
	# los dos deslizadores con el audio.
	var guardado := Game.sfx_volume
	Game.set_sfx_volume(0.0)
	_check("con el sonido a 0 el bus se silencia",
			AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.BUS_SFX)))
	Game.set_sfx_volume(guardado)
	_check("y al subirlo se vuelve a oir",
			not AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.BUS_SFX)))

	# Y que un efecto llegue de verdad a un reproductor: que el fichero se cargue
	# no sirve de nada si el pool no lo toca.
	Sound.play("sfx_click")
	var sonando := 0
	for p in Sound._players:
		if p.playing:
			sonando += 1
	_check("un efecto llega a un reproductor", sonando > 0)


## Lista un directorio y sus subdirectorios, recursivamente.
##
## Abre un DirAccess NUEVO en cada nivel a proposito: si se reutiliza el mismo
## para bajar y luego seguir iterando, el estado de la lista se pisa y esto se
## queda sin ramas (o entra en recursion infinita).
func _recorrer(ruta: String, salida: Array[String]) -> void:
	var dir := DirAccess.open(ruta)
	if dir == null:
		return
	# Primero el listado entero, y luego se procesa: es lo que permite
	# reutilizar el resultado sin depender del estado de dir.
	var nombres: Array[String] = []
	var carpetas: Array[String] = []
	dir.list_dir_begin()
	var nombre := dir.get_next()
	while nombre != "":
		if dir.current_is_dir():
			if not nombre.begins_with("."):
				carpetas.append(nombre)
		else:
			nombres.append(nombre)
		nombre = dir.get_next()
	dir.list_dir_end()
	for n in nombres:
		salida.append(ruta + "/" + n)
	for c in carpetas:
		_recorrer(ruta + "/" + c, salida)
##
## No es cosmetico: si la fuente deja de estar, el texto vuelve a la de Godot y
## se ve como estaba antes (fuave, en medio de la pantalla de pixeles). Y si
## text_width() deja de coincidir con lo que mide de verdad, los rotulos se
## cortan otra vez, que es justo el bug que se arreglo al pasarla.
func _check_fonts() -> void:
	var f: Font = UIKit.font()
	_check("la fuente del juego esta cargada", f != null)
	if f == null:
		return
	_check_sprites()
	_check("la fuente es la del proyecto, no la de Godot",
			f.get_font_name() == "PackTycoon")
	# Cada letra ocupa SU ancho (la I estrecha, la M ancha), y a escala entera:
	# a tamano 28 (x4) todo avance es multiplo de 4 pixeles.
	var i_w: float = f.get_string_size("I", HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var m_w: float = f.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	_check("la letra de texto es de ancho ajustado (la I mas estrecha que la M)",
			i_w < m_w and fmod(i_w, 4.0) == 0.0 and fmod(m_w, 4.0) == 0.0)
	_check("la letra de texto tiene enye, tildes, minusculas y los signos de abrir",
			_glifos_ok("ñÑáéíóúÁÉÍÓÚüÜ¡¿·abcxyz", f)
			and _glifos_ok("ñÑáéíóúÁÉÍÓÚüÜ¡¿·abcxyz", UIKit.title_font()))
	_check("ningun texto baja del minimo legible", UIKit.font_step(7) == UIKit.MIN_SIZE)
	_check("los textos grandes y claros van con la letra de titulos",
			UIKit.font_for(56, false, Palette.CREAM) == UIKit.title_font()
			and UIKit.font_for(56, false, Palette.OUTLINE) == UIKit.font()
			and UIKit.font_for(28) == UIKit.font())
	_check("text_width coincide con la fuente",
			absf(UIKit.text_width("Sobres", 28)
				- f.get_string_size("Sobres", HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x) < 0.01)
	# Ningun rotulo largo del juego puede salirse de su caja.
	for caso in [["Electrónica", 224.0], ["Zapatillas", 224.0],
			["Auriculares", 340.0], ["Carta edición limitada", 620.0],
			["Pantalla completa", 560.0], ["Nota PSA", 700.0],
			["Espacio o clic para dejarlo", 620.0]]:
		var texto: String = caso[0]
		var caja: float = caso[1]
		var encogido: int = UIKit.fit_size(texto, caja, 42)
		_check("\"%s\" cabe en su caja" % texto,
				UIKit.text_width(texto, encogido) <= caja + 1.0)

	# Lo mismo, pero sobre los DATOS: el nombre de cada objeto de cada paquete
	# tiene que caber en la caja de la tarjeta de revelado (620 px). Con una
	# lista escrita a mano esto se rompe en cuanto se anade un objeto y nadie
	# se entera hasta que se juega; leyendo loot_db no puede pasar.
	# Solo los escalones 1 llevan tabla propia: los otros dos apuntan a la de su
	# tipo, asi que recorrerlos todos seria comprobar tres veces lo mismo.
	for pack in LootDB.PACKS:
		if not pack.has("loot"):
			continue
		for item in LootDB.loot_table(str(pack["id"])):
			var nombre: String = str(item["name"])
			var t: int = UIKit.fit_size(nombre, 620.0, 42)
			_check("el nombre \"%s\" (%s) cabe en la tarjeta" % [nombre, pack["name"]],
					UIKit.text_width(nombre, t) <= 620.0 + 1.0)


## Deja la mesa vacia DE VERDAD. No basta con vaciar la lista: los elementos son
## hijos del nodo de la mesa, y los que siguen vivos reciben los Pinchos y
## cuentan para el siguiente trozo de la prueba.
func _empty_table(g: Node) -> void:
	for el in (g._elements as Array).duplicate():
		g._drop_element(el)
		el.queue_free()
	await get_tree().process_frame


func _screen() -> Node:
	for c in _main._screen_host.get_children():
		if c.get_script() != null and c.has_method("_spawn_pack"):
			_game = c
	return _game


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Cuantos paquetes de la mesa estan cargando AHORA MISMO.
func _cuantos_abriendo(g: Node) -> int:
	var n := 0
	for puesto in g._elements:
		if is_instance_valid(puesto) and (puesto as TableElement).is_opening():
			n += 1
	return n


## Los numeros de dano que hay AHORA MISMO colgando de una capa.
##
## Se reconocen por su MARCA y no por su color: el color es justo lo que se
## quiere comprobar, y filtrar por lo que estas midiendo convierte la
## comprobacion en una pregunta al aire. La capa de los avisos tambien lleva los
## "+" de las ventas, y esos no son golpes.
##
## Y tampoco por el NOMBRE, aunque el nodo lo lleve: Godot renombra a los
## hermanos repetidos (DamagePop, DamagePop2...), asi que por nombre exacto solo
## se encuentra el primero. Ver DamagePopup.MARK.
func _popups(de: Node) -> Array:
	var salida: Array = []
	if de == null:
		return salida
	for c in de.get_children():
		var n := c as PixelNumber
		if n != null and n.has_meta(DamagePopup.MARK):
			salida.append(n)
	return salida


## El texto de la primera etiqueta de un arbol que EMPIECE por esto.
##
## Hace falta para leer un rotulo del que no se sabe el numero: _dice() pregunta
## por un texto exacto, y "AHORA: 7 A LA VEZ" cambia con el nivel. Devuelve "" si
## no hay ninguna, que es lo que distingue "no esta" de "esta y dice esto".
func _etiqueta(de: Node, empieza: String) -> String:
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var l := n as Label
		if l != null and l.text.begins_with(empieza):
			return l.text
		pila.append_array(n.get_children())
	return ""


# --------------------------------------------------------------------------- #
# Que no se salga nada del marco
# --------------------------------------------------------------------------- #
## El rectangulo que ocupa la TINTA de un nodo, no su caja.
##
## Hace falta separar las dos cosas porque label_at() agranda la caja para que
## un texto largo no se corte, y los velos y las chapas son de 1920x1080: si se
## compararan cajas, saltarian casi todos los rotulos. Con la fuente de mapa de
## bits el ancho de un texto es exactamente tamano x caracteres, asi que la
## tinta se calcula sin adivinar nada.
func _tinta(n: Control, solo_glifo: bool = false) -> Rect2:
	var p := n as PixelNumber
	if p != null:
		# PixelNumber ya mide la tinta (ver pixel_number.gd).
		return p.get_global_rect()
	var l := n as Label
	if l == null:
		return Rect2()
	var fs: int = l.get_theme_font_size("font_size")
	var w := UIKit.text_width(l.text, fs)
	var linea := UIKit.text_height(fs)
	# La altura que da la fuente es la de la LINEA, con su interlineado: a tamano
	# 40 mide 66 px y el glifo ocupa 38. Para saber si un texto se sale de un
	# panel vale la linea (es lo que Godot recorta), pero para saber si se mete
	# debajo de una chapa hay que medir el glifo, que va centrado en la linea.
	var h: float = minf(linea, float(UIKit.font_step(fs))) if solo_glifo else linea
	var g := l.get_global_rect()
	var dx := 0.0
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		dx = (g.size.x - w) * 0.5
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		dx = g.size.x - w
	return Rect2(g.position + Vector2(dx, (g.size.y - linea) * 0.5 + (linea - h) * 0.5),
			Vector2(w, h))


## ¿Algun nodo del arbol dibuja este sprite? Sirve tanto para comprobar que algo
## esta puesto (la moneda del contador) como que algo quitado no ha vuelto.
func _usa_sprite(de: Node, nombre: String) -> bool:
	var quiero := Sprites.tex(nombre)
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var t := n as TextureRect
		if t != null and t.texture == quiero:
			return true
		pila.append_array(n.get_children())
	return false


## El primer TextureRect del arbol que lleva ese sprite, o null.
func _sprite_de(de: Node, nombre: String) -> TextureRect:
	var quiero := Sprites.tex(nombre)
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var t := n as TextureRect
		if t != null and t.texture == quiero:
			return t
		pila.append_array(n.get_children())
	return null


## ¿Este sprite se dibuja mas grande que `lado` en algun sitio del arbol?
##
## Es el check de la moneda gigante de los ajustes: los iconos se dibujaban con
## art(), que escala sobre el lienzo DEL SPRITE, y no todos miden lo mismo (los
## ui_icon_* son de 256, la moneda de 512), asi que uno salia al doble y tapaba
## media pantalla.
func _sprite_gigante(de: Node, nombre: String, lado: float) -> bool:
	var quiero := Sprites.tex(nombre)
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var t := n as TextureRect
		if t != null and t.texture == quiero and t.size.x > lado:
			return true
		pila.append_array(n.get_children())
	return false


## ¿Algun rotulo del arbol dice esto? Con `empieza` en true vale con que EMPIECE
## por el texto, que es lo que hace falta para "DANO 12" sin saber el numero.
## Los rotulos de una pantalla que llevan alguna minuscula.
##
## La fuente del juego es de mapa de bits y NO TIENE MINUSCULAS: una letra
## minuscula no sale "en minuscula", sale un cuadro de basura, y los checks de
## encuadre no lo ven porque el texto cabe igual. Paso con las explicaciones de la
## ficha de una mejora, que estaban escritas en minusculas y salian ilegibles.
## Los textos de `de` con alguna letra que su fuente NO tiene (saldria un cuadro
## de basura en vez de la letra, y ningun check de encuadre lo ve porque cabe).
func _sin_glifo_en(de: Node) -> Array:
	var malas: Array = []
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var l := n as Label
		if l != null and l.text != "" and not _glifos_ok(l.text, l.get_theme_font("font")):
			malas.append(l.text)
		pila.append_array(n.get_children())
	return malas


func _glifos_ok(texto: String, f: Font) -> bool:
	if f == null:
		return false
	for c in texto:
		if c != " " and c != "\n" and not f.has_char(c.unicode_at(0)):
			return false
	return true


func _dice(de: Node, texto: String, empieza: bool = false) -> bool:
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var l := n as Label
		if l != null and (l.text.begins_with(texto) if empieza else l.text == texto):
			return true
		pila.append_array(n.get_children())
	return false


## La tinta que de verdad se VE de un nodo: la de _tinta(), recortada por lo que
## la recorta. Hace falta desde que la columna de sobres tiene scroll: la lista
## mide 1632 px dentro de una ventana de 752, asi que hay rotulos y precios que
## existen en el arbol y no se ven. Sin recortarlos, los dos checks de "cabe en
## la pantalla" y "no pisa una chapa" saltaban con las filas que estan por
## debajo del scroll, que es justo donde no se ven.
func _visible(n: Control, solo_glifo: bool = false) -> Rect2:
	var r := _tinta(n, solo_glifo)
	var p := n.get_parent()
	while p != null:
		var c := p as Control
		if c != null and (c is ScrollContainer or c.clip_contents):
			r = r.intersection(c.get_global_rect())
		p = p.get_parent()
	return r


## El rectangulo DIBUJADO de un sprite: su TINTA, no su lienzo.
##
## El lienzo de estos sprites es de 512x512 con el dibujo en medio, asi que
## comparar la caja del TextureRect contra un texto dice que se pisan siempre.
## Con el alfa del sprite (get_used_rect) se sabe donde empieza la tinta de
## verdad, sin inventar margenes a ojo.
func _dibujo(t: TextureRect) -> Rect2:
	if t.texture == null:
		return Rect2()
	var r := t.get_global_rect()
	var img := t.texture.get_image()
	if img == null:
		return r
	if img.is_compressed() and img.decompress() != OK:
		return r
	var caja: Rect2i = img.get_used_rect()
	var esc := Vector2(r.size.x / float(img.get_width()),
			r.size.y / float(img.get_height()))
	return Rect2(r.position + Vector2(caja.position) * esc, Vector2(caja.size) * esc)


## Textos cuya tinta se mete debajo de un DIBUJO, sin que el dibujo lo contenga
## (un numero dentro de su chapa SI lo contiene, y eso no es un fallo).
##
## Es la fuga que no ve ninguno de los otros checks: el texto no se sale de la
## pantalla ni pisa una chapa, se mete debajo del DIBUJO que tiene al lado. Paso
## en la ficha de la tienda, con las lineas de la descripcion dibujadas encima
## del dibujo del objeto (la columna de texto se colocaba por su BORDE y
## label_at() coloca por su CENTRO: ver item_card.gd, COL_X y COL_MID). En una
## captura eso se ve, pero no se mide, y el fallo volvio dos veces.
## `tapado` es la franja de una capa que va POR ENCIMA: la barra del rebirth se
## dibuja DESPUES del arbol, asi que un dibujo que se mete debajo de ella no es
## una fuga, esta tapado. Sin esto, el arbol colandose por debajo de la barra
## -que es como esta hecho a proposito- saltaba como si tuviera el saldo escrito
## encima de las chapas.
func _pisados(de: Node, tapado := Rect2()) -> Array:
	var textos: Array = []
	var dibujos: Array = []
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var c := n as Control
		# Un control oculto no pinta a sus hijos (el boton de ASCENSION escondido
		# contaba como dibujado encima del arbol).
		if c != null and not c.visible:
			continue
		if c != null:
			if c is Label or c is PixelNumber:
				var r := _visible(c, true)
				if r.size.x > 0.0 and r.size.y > 0.0:
					textos.append([c, r])
			elif c is TextureRect and (c as TextureRect).texture != null:
				# Recortado por las vistas con clip de encima, como los textos: lo
				# que el recorte no deja ver (el arbol bajo la franja) no pisa nada.
				var b := _dibujo(c as TextureRect)
				var p := c.get_parent()
				while p != null:
					if p is Control and (p as Control).clip_contents:
						b = b.intersection((p as Control).get_global_rect())
					p = p.get_parent()
				var tapada: bool = tapado.size.x > 0.0 and tapado.intersects(b)
				if b.size.x > 0.0 and b.size.y > 0.0 and not tapada:
					dibujos.append([c, b])
		pila.append_array(n.get_children())
	var malas: Array = []
	for t in textos:
		for d in dibujos:
			var a: Rect2 = t[1]
			var b: Rect2 = d[1]
			# Los glifos de un numero son hijos SUYOS: no cuentan.
			if _uno_dentro_de(d[0], t[0]):
				continue
			if b.encloses(a) or a.encloses(b):
				continue
			if a.intersects(b):
				malas.append("\"%s\" %s pisa %s %s" % [_texto_de(t[0]), str(a),
						str((d[0] as TextureRect).texture.resource_path).get_file(), str(b)])
	return malas


## Check de que una pantalla no dibuje texto encima de un objeto. Cada fuga
## imprime lo que pisa y donde, que es lo que hace falta para saber que mover.
func _check_sin_pisar_dibujos(what: String, de: Node, tapado := Rect2()) -> void:
	if de == null:
		return
	var malas := _pisados(de, tapado)
	_check(what, malas.is_empty())
	for m in malas:
		print("         encima del dibujo: ", m)


## La franja de la barra del rebirth, en coordenadas de pantalla: lo que queda
## debajo de ella esta tapado por una capa que se pinta DESPUES del arbol.
func _franja_barra(panel: Node) -> Rect2:
	return Rect2(panel.VIEW_POS, Vector2(panel.VIEW_SIZE.x, panel.BAR_H))


func _texto_de(n: Control) -> String:
	var l := n as Label
	if l != null:
		return l.text
	var p := n as PixelNumber
	return p.get_text() if p != null else ""


## Las etiquetas y los numeros que se salen de `dentro`, con sus medidas.
func _fuera(de: Node, dentro: Rect2) -> Array:
	var malas: Array = []
	var pila: Array = [de]
	var caja := dentro.grow(1.0)
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var c := n as Control
		if c != null and (c is Label or c is PixelNumber) and c.visible:
			var r := _visible(c)
			if r.size.x > 0.0 and r.size.y > 0.0 and not caja.encloses(r):
				malas.append("%s \"%s\" en (%.0f, %.0f) %.0fx%.0f" % [
					"numero" if c is PixelNumber else "rotulo", _texto_de(c),
					r.position.x, r.position.y, r.size.x, r.size.y])
		pila.append_array(n.get_children())
	return malas


## Check de que una pantalla no saca texto de donde puede. Cada fuga imprime su
## medida, que es lo que hace falta para saber que mover sin medir a ojo.
func _check_cabe(what: String, de: Node, dentro: Rect2) -> void:
	if de == null:
		return
	var malas := _fuera(de, dentro)
	_check(what, malas.is_empty())
	for m in malas:
		print("         fuera: ", m)


## Que ningun texto caiga encima de una chapa.
##
## Es la fuga que _check_cabe() no ve: el rotulo no se sale de la pantalla, se
## mete debajo de otro control. Pasaron dos (el rotulo del inventario sobre la
## chapa de VENDER TODO, y la moneda del menu sobre la de AJUSTES) y en las dos
## el sintoma era el mismo, texto partido por el marco de una chapa.
##
## Solo cuentan las chapas DIBUJADAS, no las zonas de pulsacion: hit_area() crea
## un Boton sin sprite que se lleva medio panel, y ahi los precios de la tienda
## estan dentro a proposito. Se salta la chapa a la que el rotulo pertenece (el
## texto de dentro de un boton si tiene que estar ahi) y la que este dentro del
## rotulo, que no puede pasar.
##
## `tapado` es la franja de la capa que se pinta POR ENCIMA (la barra del
## rebirth): un texto que cae debajo no se ve, asi que no ensucia nada.
func _check_sin_encimarse(what: String, de: Node, tapado := Rect2()) -> void:
	if de == null:
		return
	var textos: Array = []
	var chapas: Array = []
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var c := n as Control
		# Un control oculto no pinta a sus hijos (el boton de ASCENSION escondido
		# contaba como dibujado encima del arbol).
		if c != null and not c.visible:
			continue
		if c != null:
			if c is Label or c is PixelNumber:
				var r := _visible(c, true)
				var tapada: bool = tapado.size.x > 0.0 and tapado.intersects(r)
				if r.size.x > 0.0 and r.size.y > 0.0 and not tapada:
					textos.append([c, r])
			elif c is BaseButton and _es_chapa(c):
				chapas.append([c, _marco_de_chapa(c)])
		pila.append_array(n.get_children())
	var malas: Array = []
	for t in textos:
		var n: Control = t[0]
		var r: Rect2 = t[1]
		for c in chapas:
			var chapa: Control = c[0]
			if _uno_dentro_de(n, chapa) or _uno_dentro_de(chapa, n):
				continue
			var b: Rect2 = c[1]
			if not r.intersects(b):
				continue
			var solapa := r.intersection(b)
			malas.append("\"%s\" en (%.0f, %.0f) %.0fx%.0f encima de una chapa en (%.0f, %.0f) %.0fx%.0f (tapan %.0fx%.0f)" % [
				_texto_de(n), r.position.x, r.position.y, r.size.x, r.size.y,
				b.position.x, b.position.y, b.size.x, b.size.y,
				solapa.size.x, solapa.size.y])
	_check(what, malas.is_empty())
	for m in malas:
		print("         encimado: ", m)


## El rectangulo DIBUJADO de una chapa, no su caja.
##
## La caja del TextureRect incluye el margen transparente del sprite (16 px en las
## chapas del menu, 48 en los paneles) y comparar la tinta contra la caja daba
## por bueno un texto que en realidad no se toca de nada. Con el alfa del sprite
## se sabe donde empieza el marco de verdad, sin inventar margenes a ojo.
func _marco_de_chapa(b: BaseButton) -> Rect2:
	var fuera := Rect2()
	for h in b.get_children():
		var t := h as TextureRect
		if t == null or t.texture == null:
			continue
		var r := t.get_global_rect()
		var img := t.texture.get_image()
		if img == null:
			continue
		if img.is_compressed() and img.decompress() != OK:
			continue
		var caja: Rect2i = img.get_used_rect()
		if caja == null:
			continue
		var esc := Vector2(r.size.x / float(img.get_width()),
				r.size.y / float(img.get_height()))
		var dibujado := Rect2(r.position + Vector2(caja.position) * esc,
				Vector2(caja.size) * esc)
		if fuera.size == Vector2.ZERO:
			fuera = dibujado
		else:
			fuera = fuera.merge(dibujado)
	return fuera if fuera.size != Vector2.ZERO else b.get_global_rect()


## Un boton con chapa dibujada detras: plate_button(), small_button() e
## icon_button() anaden su TextureRect. hit_area() no anade ninguna y por eso
## queda fuera: es una zona invisible sobre la que se puede pulsar.
func _es_chapa(c: Control) -> bool:
	for h in c.get_children():
		var t := h as TextureRect
		if t != null and t.texture != null:
			return true
	return false


## Si `n` esta dentro de `de`, directamente o por el arbol de padres.
func _uno_dentro_de(n: Node, de: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p == de:
			return true
		p = p.get_parent()
	return false


## La caja que ocupa el DIBUJO del arbol en la pantalla: la de SkillTree.bounds()
## movida por el arrastre que tenga el panel. Es lo que se mira para saber si el
## arbol sigue a la vista (el tope del arrastre se calcula sobre esta caja).
func _caja_del_arbol(arbol: RebirthPanel) -> Rect2:
	var b := SkillTree.bounds()
	return Rect2(b.position * arbol.zoom() + arbol._offset + arbol.VIEW_POS,
		b.size * arbol.zoom())


## Que un numero quepa dentro del nodo que lo envuelve (la chapita del precio).
##
## Es el caso que mas se escapa: el numero se encoge con max_width, pero si
## alguien sube el numero de digitos sin subir el ancho, lo que se sale es la
## cifra y no se ve hasta que ya es muy tarde.
func _check_dentro_de(what: String, hijo: Control, padre: Control) -> void:
	if hijo == null or padre == null:
		_check(what, false)
		return
	var a := padre.get_global_rect()
	var b := hijo.get_global_rect()
	var ok := a.encloses(b)
	_check(what, ok)
	if not ok:
		print("         numero en ", str(b), " y la chapa es ", str(a))


## Hasta que nivel se compra cada item en el bloque de numeros extremos: todos
## al tope menos el ultimo, que se queda uno por debajo para que su chapa siga
## enseñando el precio mas largo de la tienda.
func _nivel_buscado(index: int, ultimo: int) -> int:
	var tope := Game.item_max_level(index)
	return tope if index < ultimo else tope - 1


## Un boton del arbol, buscado por el texto que lleva dentro.
##
## Las chapas de UIKit son un Button pelado con un Label dentro (el texto va en un
## hijo, no en button.text), asi que para pulsar GUARDAR o VENDER desde una prueba
## hay que buscar: primero el rotulo, y de ahi para arriba hasta el boton.
## Pulsar el COMPRAR de una ficha (la ItemCard de la tienda).
##
## Existe para que las pruebas del arbol digan lo que hacen -"se compra desde la
## ficha"- y no como se pulsa: el boton lleva el texto en un Label hijo, asi que
## buscarlo y soltarle un pressed.emit() son tres lineas que se repiten. Devuelve
## false si esa ficha no trae boton, que es lo que se comprueba cuando el nodo ya
## esta comprado.
func _pulsa_comprar(ficha: Node) -> bool:
	var b := _boton_de(ficha, "Comprar")
	if b == null:
		return false
	b.pressed.emit()
	return true


func _boton_de(de: Node, texto: String) -> BaseButton:
	var pila: Array = [de]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		var l := n as Label
		if l != null and l.text == texto:
			var p := l.get_parent()
			while p != null:
				var b := p as BaseButton
				if b != null:
					return b
				p = p.get_parent()
		pila.append_array(n.get_children())
	return null


func _run() -> void:
	Game.hard_reset()
	# Las pruebas de siempre miran la ficha de CADA objeto y la pulsan al salir:
	# la ficha solo para lo bueno y el medio segundo sin hacer caso se prueban
	# aparte, con sus propios checks.
	Game.card_mode = "always"
	RevealCard.arm_delay_ms = 0
	# Y sin el suspense de antes de la ficha, que se prueba aparte.
	RevealCard.suspense = false
	await get_tree().process_frame
	_main = MAIN_SCENE.instantiate() as MainRoot
	add_child(_main)
	await get_tree().process_frame
	_check("la escena principal existe", _main != null)
	_check("el menu se monta", _main._screen_host.get_child_count() == 1)
	var menu := _main._screen_host.get_child(0)
	_check_cabe("el menu no saca texto de la pantalla", menu, PANTALLA)
	_check_sin_encimarse("el menu no pone texto encima de una chapa", menu)
	# El menu es el titulo, el subtitulo y dos chapas, y NADA MAS: la moneda que
	# hacia de adorno en el pie (abajo a la izquierda) se quito, porque en el
	# arranque no hay dinero que contar. Aqui solo se puede comprobar que no
	# vuelve, que es lo unico que le queda por decir a este check.
	_check("el menu no lleva ninguna moneda", not _usa_sprite(menu, "currency_coin"))

	# --- ajustes ---
	menu._on_settings()
	await get_tree().process_frame
	await _wait(0.2)
	var ajustes = _main._veil_host.get_child(0) if _main._veil_host.get_child_count() > 0 else null
	_check("los ajustes se abren", ajustes != null)
	# La moneda de la fila de VENTA AUTOMATICA es un sprite de 512: dibujada por
	# escala sobre su lienzo salia a 256 y tapaba las filas de al lado.
	_check("la moneda de los ajustes no es gigante",
		ajustes != null and not _sprite_gigante(ajustes, "currency_coin", 160.0))
	_check_cabe("los ajustes no sacan texto del panel", ajustes, PANEL)
	_check_sin_encimarse("los ajustes no ponen texto encima de una chapa", ajustes)
	# La casilla de venta automatica: el interruptor tiene que encender y apagar
	# el ajuste de verdad, y repintarse, que es lo unico que se ve.
	_check("los ajustes traen la casilla de venta automatica",
		ajustes != null and ajustes._sell_box != null and ajustes._screen_box != null)
	if ajustes != null and ajustes._sell_box != null:
		Game.set_auto_sell(false)
		ajustes._toggle_auto_sell()
		_check("la casilla enciende la venta automatica", Game.auto_sell)
		_check("y cambia el dibujo de la casilla",
			ajustes._sell_box.texture == Sprites.tex("ui_checkbox_on"))
		ajustes._toggle_auto_sell()
		_check("la casilla la vuelve a apagar", not Game.auto_sell)
		_check("y vuelve el dibujo de apagada",
			ajustes._sell_box.texture == Sprites.tex("ui_checkbox_off"))
		_check("las dos casillas estan separadas para no pisarse los clics",
			absf(ajustes._sell_box.position.y - ajustes._screen_box.position.y) >= 96.0)
	# ADMIN: las trampas para probar dan lo que dicen (y aqui, en depuracion, salen).
	if ajustes != null:
		ajustes._open_admin()
		await get_tree().process_frame
		var adm = ajustes._admin
		_check("ADMIN abre su panel", adm != null)
		_check_cabe("el panel de ADMIN no saca texto del panel", adm, PANEL)
		var antes_admin := [Game.money, Game.rebirth_coins, Game.ascension_points,
			Game.skills.duplicate(), Game.items.duplicate(), Game.pets.duplicate(),
			Game.lifetime_earned]
		var dinero := Game.money
		var monedas := Game.rebirth_coins
		var puntos := Game.ascension_points
		for i in adm._acciones.size():
			adm._hacer(i, 3)
		_check("ADMIN da dinero, monedas de rebirth y un punto de ascension",
			Game.money == dinero + 1_000_000_000 and Game.rebirth_coins == monedas + 100
			and Game.ascension_points == puntos + 1)
		_check("ADMIN llena el arbol, las piezas y las mascotas",
			Game.tree_maxed() and Game.pets_maxed()
			and Game.item_level(0) == Game.item_max_level(0))
		_check("ADMIN pinta el valor de cada fila",
			adm._valores[2].text == "Puntos ascensión: %d" % Game.ascension_points)
		for i in adm._acciones.size():
			adm._hacer(i, 2)
		_check("ADMIN tambien quita (y no baja de cero)",
			Game.money == dinero and Game.rebirth_coins == monedas
			and Game.ascension_points == puntos and Game.skills.is_empty()
			and Game.pets.is_empty() and Game.item_level(0) == 0)
		adm._hacer(2, 2)
		_check("ADMIN no deja puntos en negativo", Game.ascension_points >= 0)
		ajustes._on_admin_closed()
		Game.money = antes_admin[0]
		Game.rebirth_coins = antes_admin[1]
		Game.ascension_points = antes_admin[2]
		Game.skills = antes_admin[3]
		Game.items = antes_admin[4]
		Game.pets = antes_admin[5]
		Game.lifetime_earned = antes_admin[6]
		Game.money_changed.emit(Game.money)
		Game.items_changed.emit()
		Game.skills_changed.emit()
	# CREDITOS: la musica de Stream Cafe pide el credito (artista y enlace).
	if ajustes != null:
		ajustes._open_credits()
		await get_tree().process_frame
		await _wait(0.3)
		var creditos = ajustes._credits
		_check("los creditos se abren desde los ajustes",
			creditos != null and creditos.get_parent() == _main._veil_host)
		if creditos != null:
			_check_cabe("los creditos no sacan texto del panel", creditos, PANEL)
			_check("los creditos nombran a Stream Cafe",
				_main._veil_host.find_children("*", "Label", true, false).any(
					func(l): return l.text == CreditsPanel.MUSIC_ARTIST))
			_check("los creditos traen el enlace del video, en minusculas",
				creditos.find_children("*", "Button", true, false).any(
					func(b): return b.text == CreditsPanel.MUSIC_URL))
			creditos._close()
			await get_tree().process_frame
			_check("los creditos se cierran", ajustes._credits == null
				and not _main._veil_host.get_children().has(creditos))
	for c in _main._veil_host.get_children():
		_main.pop_veil(c)
	await get_tree().process_frame
	await _wait(0.2)

	_main.show_game()
	await get_tree().process_frame
	await _wait(0.2)
	var g = _screen()
	_check("la pantalla de juego se monta", g != null)
	_check("la partida empieza con dinero", Game.money > 0)
	_check_cabe("la pantalla de juego no saca texto de la pantalla", g, PANTALLA)
	_check_sin_encimarse("la mesa no pone texto encima de una chapa", g)
	# El contador de dinero lleva la moneda delante, a tamano de contador.
	_check("la partida dibuja la moneda del contador", _usa_sprite(g, "currency_coin"))
	_check("a tamano de contador, no gigante",
		not _sprite_gigante(g, "currency_coin", 128.0))
	# LAS MONEDAS DE REBIRTH, AL LADO DEL DINERO: el cerdito y su numero, en la
	# barra. Es la unica moneda que no se gasta y decide cuanto valen todas las
	# ventas, asi que no puede vivir solo dentro del panel de la hucha.
	_check("la barra trae el contador de monedas de rebirth",
		g._rebirth_count != null
		and g._rebirth_count.get_text() == PixelNumber.format(Game.rebirth_coins))
	_check("y el cerdito del contador esta en la barra",
		_usa_sprite(g, "currency_piggy"))
	# EL CERDITO, DEL TAMANO DE LA MONEDA DEL DINERO. Se comparan los dos DIBUJOS
	# (la tinta, no el lienzo, que es de 512 para los dos pero no lo llenan igual),
	# que es justo lo que se mira al lado de un contador: si uno mide la mitad que
	# el otro, el pequeno se lee como un icono de segunda fila. Y la moneda se
	# busca por el arbol porque es la primera del juego.
	var moneda := _sprite_de(g, "currency_coin")
	var cerdito: TextureRect = g._rebirth_coin
	var alto_moneda: float = _dibujo(moneda).size.y if moneda != null else 0.0
	var alto_cerdito: float = _dibujo(cerdito).size.y if cerdito != null else 0.0
	_check("el cerdito del contador mide lo mismo que la moneda del dinero",
		alto_moneda > 0.0 and absf(alto_cerdito - alto_moneda) <= alto_moneda * 0.06)

	# Y VA PEGADO AL DINERO, alli donde acaba el numero: el hueco entre el ultimo
	# digito y la tinta del cerdito se mide de verdad, con el contador en pequeno
	# (que es cuando antes se quedaba flotando en medio de la barra) y en su tope.
	var saldo_antes: int = Game.money
	for saldo in [500, 999999999]:
		Game.money = int(saldo)
		g._on_money_changed(int(saldo))
		await get_tree().process_frame
		var hueco: float = _dibujo(cerdito).position.x - g._money.get_global_rect().end.x
		# 40 px es un digito y medio: mas que eso ya no se lee como "las monedas
		# del dinero", y menos que 0 es que una cosa esta encima de la otra.
		_check("con %s en el contador el cerdito va pegado al dinero (%d px)"
				% [PixelNumber.format(int(saldo)), roundi(hueco)],
			hueco >= 0.0 and hueco <= 40.0)
	Game.money = saldo_antes
	g._on_money_changed(saldo_antes)

	# Las tres anchuras no se pueden tocar: dinero, cerdito+numero y rotulo de la
	# mesa. Se mide con el numero EN SU TOPE, que es cuando el dinero se encoge.
	_check("el dinero no pisa el contador de rebirth ni el rotulo de la mesa",
		g._money.get_global_rect().end.x < _dibujo(cerdito).position.x - 8.0
		and g._rebirth_count.get_global_rect().end.x
			< g._table_label.get_global_rect().position.x - 8.0)
	# LA CHAPA DEL REBIRTH, DEL TAMANO DE LA TIENDA Y CON EL CERDITO. Antes era
	# una chapa pequeña sin icono, y al lado de la tienda se leia como un boton
	# secundario cuando es la otra forma de parar la partida.
	var tienda := _boton_de(g, "Tienda")
	_check("la chapa del rebirth es del tamano de la tienda",
		tienda != null and g._rebirth_btn.size == tienda.size)
	_check("y lleva el cerdito al lado de la palabra",
		_usa_sprite(g._rebirth_btn, "currency_piggy"))
	# Y el rotulo del dano sigue quitado: es un numero que no se consulta en
	# ninguna parte de la pantalla de partida.
	_check("la partida no lleva el rotulo de dano", not _dice(g, "Daño", true))
	# La columna de sobres de la izquierda: doce, comprables sin abrir nada.
	# Las celdas de la tienda normal van primero; detras, las de la tienda pro (que
	# viven en su propia lista, ver _check_tienda_pro).
	_check("la zona de sobres tiene una celda por sobre",
		g._pack_cells.size() == LootDB.pack_count() + LootDB.PRO_PACKS.size())
	var celdas_normales: Array = (g._pack_cells as Array).slice(0, LootDB.pack_count())
	_check("hay veinte sobres", LootDB.pack_count() == 20)
	# Cinco tipos y cuatro escalones de cada uno, en el mismo orden: sobre, vinilo,
	# zapatillas, electronica, juguetes, y otra vez con mas precio y mas botin. El
	# NOMBRE tambien sube de escalon (ORO / LUJO / MITO), no solo el precio: el
	# escalon 2 va de pan de oro, el 3 de laca con joya y el 4 holografico.
	_check("y son cinco tipos repetidos cuatro veces",
		LootDB.pack_at(0)["name"] == "Sobres"
		and LootDB.pack_at(1)["name"] == "Vinilos"
		and LootDB.pack_at(2)["name"] == "Zapatillas"
		and LootDB.pack_at(3)["name"] == "Electrónica"
		and LootDB.pack_at(4)["name"] == "Juguetes"
		and LootDB.pack_at(5)["name"] == "Sobres oro"
		and LootDB.pack_at(10)["name"] == "Sobres lujo"
		and LootDB.pack_at(15)["name"] == "Sobres mito"
		and LootDB.pack_at(19)["name"] == "Juguetes mito")
	_check("el que mas cuesta es el de treinta y tres millones",
		LootDB.pack_at(LootDB.pack_count() - 1)["price"] == 33000000)
	# El nombre mas largo tiene que caber a 28 en la caja del nombre. Si no,
	# UIKit.row_size encoge los DOCE a la vez y el "SOBRES" de arriba se queda
	# enano: es facil de romper sin querer (basta bautizar un escalon "DE
	# DIAMANTE", un caracter de mas), asi que se comprueba en vez de confiar en
	# que nadie toque los nombres.
	var nombres: Array = []
	var nombre_mas_largo := ""
	for i in LootDB.pack_count():
		var n := str(LootDB.pack_at(i)["name"])
		nombres.append(n)
		if n.length() > nombre_mas_largo.length():
			nombre_mas_largo = n
	_check("los doce nombres de sobre caben a 28 en la columna (el mas largo: %s)"
			% nombre_mas_largo,
		UIKit.row_size(nombres, g.PACK_NAME_BOX.x, 28) == 28)
	# La columna tiene SCROLL: doce filas de 136 px son 1632 de lista en una
	# ventana de 752. Lo que hay que comprobar es que la lista es mas alta que su
	# ventana (si no, no habria nada que recorrer) y que las filas van una debajo
	# de otra sin pisarse DENTRO de la lista: sin scroll el paso se comprimia a 62
	# px para que cupieran las doce, y ese apinamiento es lo que se ha quitado.
	var filas: Array = []
	var alto := 0.0
	for cell in celdas_normales:
		var r := (cell["button"] as Control).get_rect()
		filas.append(r)
		alto = maxf(alto, r.end.y)
	var solapan := false
	for i in filas.size():
		for j in range(i + 1, filas.size()):
			# Con medio pixel de margen: las filas son contiguas a proposito, y con
			# los redondeos del paso los bordes que se tocan salen a veces como un
			# solape de una billonesima. Lo que se busca es un solape de verdad, que
			# seria una franja de clic que se come a la de al lado.
			if (filas[i] as Rect2).grow(-0.5).intersects((filas[j] as Rect2).grow(-0.5)):
				solapan = true
	_check("las doce filas de sobres van una debajo de otra sin pisarse", not solapan)
	_check("y la lista es mas alta que su ventana: hay scroll",
		alto > g.PACK_ZONE.size.y + 1.0)
	# Cada sobre llena su hueco. El dibujo se escala por el DIBUJO (Sprites.
	# used_rect) y no por el lienzo de 512: los cuatro tipos ocupan trozos muy
	# distintos de su lienzo (cartas 256x496, zapatillas 480x272), asi que
	# escalando por el lienzo el de cartas salia flaco, el de zapatillas diminuto
	# y los dos dentro de un marco que les sobraba por todas partes. Con la caja
	# del dibujo, el lado mas largo del sobre siempre toca el borde de la suya.
	var flojos: Array = []
	var desbordan: Array = []
	for cell in g._pack_cells:
		var arte: TextureRect = cell["art"]
		var pack := LootDB.pack_by_id(str(cell["id"]))
		var usado := Sprites.used_rect(str(pack["art"]))
		var escala := arte.size.x / 512.0
		var dibujo := usado.size * escala
		if absf(maxf(dibujo.x, dibujo.y) - maxf(g.PACK_ART_BOX.x, g.PACK_ART_BOX.y)) > 1.0:
			flojos.append(str(pack["name"]))
		if dibujo.x > g.PACK_ART_BOX.x + 1.0 or dibujo.y > g.PACK_ART_BOX.y + 1.0:
			desbordan.append(str(pack["name"]))
	_check("los doce sobres llenan su hueco (manda el dibujo, no el lienzo)",
		flojos.is_empty() and desbordan.is_empty())
	# Y ya no van dentro de un marco de ranura: doce marcos naranjas seguidos se
	# comian la columna. La comprobacion es sobre la LISTA, porque el ui_slot
	# sigue usandose en la mesa, que es donde si pinta algo.
	var marcos := 0
	for hijo in (g._pack_scroll.get_child(0) as Control).get_children():
		var arte := hijo as TextureRect
		if arte != null and arte.texture == Sprites.tex("ui_slot"):
			marcos += 1
	_check("los sobres de la columna ya no van enmarcados", marcos == 0)
	# Detras de las filas va un FONDO NEGRO OPACO. La columna estuvo sin fondo, y
	# entonces los precios y los nombres se leian encima de las monedas y las
	# baldas de la trastienda: con nueve cifras no hay quien los lea. Se comprueba
	# que existe, que tapa la columna entera y que NO es translucido (un alfa por
	# debajo de 1 dejaria pasar el fondo otra vez, que es justo el fallo).
	var fondo := g.get_node_or_null("PackBackdrop") as ColorRect
	_check("la columna de sobres tiene fondo propio", fondo != null)
	if fondo != null:
		_check("y el fondo es OPACO, no translucido", fondo.color.a >= 0.999)
		_check("y tapa la columna entera",
			fondo.get_global_rect().encloses(g.PACK_ZONE.grow(-1.0)))
		_check("y va detras de los sobres",
			fondo.get_index() < g._pack_scroll.get_index())
	# La barra: que recorra la lista entera, que no salga con el gris redondeado
	# del tema de Godot y que vaya atenuada. A todo color y ancha era lo mas
	# llamativo de la pantalla, una franja naranja pegada a la mesa.
	var barra: VScrollBar = g._pack_scroll.get_v_scroll_bar()
	_check("la barra de scroll llega hasta el final de la lista",
		barra != null and barra.max_value > barra.page)
	var cacha: StyleBoxFlat = null
	if barra != null:
		cacha = barra.get_theme_stylebox("grabber") as StyleBoxFlat
	_check("y esta pintada con el dorado del juego, atenuado",
		cacha != null and cacha.bg_color.r == Palette.GOLD_D.r
			and cacha.bg_color.g == Palette.GOLD_D.g
			and cacha.bg_color.b == Palette.GOLD_D.b
			and cacha.bg_color.a < 1.0)
	# La escalera, tipo por tipo: cada escalon cuesta mas y multiplica mas el
	# botin, y los tres dan la misma lista de objetos (que es de donde sale que
	# subir de escalon no sea cambiar de juego).
	for tipo in 5:
		var escalones := [LootDB.pack_at(tipo), LootDB.pack_at(tipo + 5),
				LootDB.pack_at(tipo + 10), LootDB.pack_at(tipo + 15)]
		var uno: Dictionary = escalones[0]
		var dos: Dictionary = escalones[1]
		var tres: Dictionary = escalones[2]
		var cuatro: Dictionary = escalones[3]
		_check("el escalon 4 (MITO) de %s cuesta, aguanta y paga mas que el 3" % uno["name"],
			int(cuatro["price"]) > int(tres["price"])
			and LootDB.pack_hp(str(cuatro["id"])) > LootDB.pack_hp(str(tres["id"]))
			and LootDB.tier_mult(str(cuatro["id"])) > LootDB.tier_mult(str(tres["id"]))
			and LootDB.loot_table(str(cuatro["id"])).size()
				== LootDB.loot_table(str(uno["id"])).size())
		_check("el escalon 2 de %s cuesta mas que el 1" % uno["name"],
			int(dos["price"]) > int(uno["price"]))
		_check("el escalon 3 de %s cuesta mas que el 2" % uno["name"],
			int(tres["price"]) > int(dos["price"]))
		# Y aguanta mas: subir de escalon es pagar mas por un sobre MAS DURO del
		# mismo tipo. Si el de arriba fuera igual de blando, el precio solo
		# compraria botin mejor, y los tres escalones se leeran como el mismo sobre
		# tres veces.
		_check("y el escalon 2 de %s aguanta mas que el 1" % uno["name"],
			LootDB.pack_hp(str(dos["id"])) > LootDB.pack_hp(str(uno["id"])))
		_check("y el escalon 3 aguanta mas que el 2 (%s)" % uno["name"],
			LootDB.pack_hp(str(tres["id"])) > LootDB.pack_hp(str(dos["id"])))
		_check("y paga mas por el mismo objeto (%s)" % uno["name"],
			LootDB.tier_mult(str(tres["id"])) > LootDB.tier_mult(str(dos["id"]))
			and LootDB.tier_mult(str(dos["id"])) > LootDB.tier_mult(str(uno["id"])))
		var tabla_uno := LootDB.loot_table(str(uno["id"]))
		_check("los cuatro escalones de %s dan los mismos objetos" % uno["name"],
			tabla_uno.size() > 0
			and tabla_uno.size() == LootDB.loot_table(str(dos["id"])).size()
			and tabla_uno.size() == LootDB.loot_table(str(tres["id"])).size())
	# LA ESCALERA SE MIDE DE ESCALON A ESCALON, NO SOLO DENTRO DE UN TIPO.
	# El bucle de arriba mira cada tipo por su cuenta, y eso dejaba pasar el fallo
	# de verdad: dentro de SOBRES todo subia (0 -> 4.000 -> 80.000) y dentro de
	# ELECTRONICA tambien (25.000 -> 500.000 -> 10.000.000), pero de un escalon al
	# siguiente el precio se CRUZABA: SOBRES ORO costaba 4.000 y la ELECTRONICA
	# del escalon 1 cuesta 25.000, o sea que un sobre de calidad 2 era mas barato
	# que el de calidad 1 mas caro. Y como el escalon de arriba multiplica el
	# botin, el jugador no tiene ninguna razon para comprar la electronica ni las
	# zapatillas del escalon 1: se las salta y compra el sobre de arriba. El
	# jugador no ve ni el id ni el multiplicador: ve la columna de precios, asi
	# que lo que se pide aqui es lo que ve - cualquier sobre de un escalon cuesta
	# mas que TODOS los del anterior.
	var precios_por_escalon: Array = []
	for escalon in 3:
		var precios: Array = []
		for tipo in 4:
			precios.append(int(LootDB.pack_at(tipo + escalon * 4)["price"]))
		precios_por_escalon.append(precios)
	var cruzados: Array = []
	for escalon in 2:
		var abajo: int = int((precios_por_escalon[escalon] as Array).max())
		var arriba: int = int((precios_por_escalon[escalon + 1] as Array).min())
		if arriba <= abajo:
			cruzados.append("los de %d llegan a %d y los de %d empiezan en %d"
				% [escalon + 1, abajo, escalon + 2, arriba])
	_check("ningun sobre de un escalon baja del precio mas alto del anterior",
		cruzados.is_empty())
	for c in cruzados:
		print("        cruzados: ", c)
	# Y CADA SOBRE PAGA LO QUE CUESTA, en cualquier escalon. Se mide lo que paga
	# de media su tabla (LootDB.pack_payout: la media ponderada de los objetos con
	# la nota media y el VALUE_SCALE) por su multiplicador de escalon, que es lo
	# que se cobra al vender el botin. El precio tiene que ir con la recompensa:
	# si el sobre caro pagara menos por dinero que el barato, subir de escalon
	# seria pagar mas para ganar menos; y si pagara mas, saltarse los baratos
	# seria lo racional, que es el problema que se ha venido a arreglar.
	#
	# ESE MARGEN ES TODA LA PROGRESION DEL JUEGO, y es lo que estaba roto: con el
	# 350 % que habia, el capital se multiplicaba por 4,5 en cada sobre, no habia
	# forma de gastarlo y la partida se terminaba en dos minutos, o sea que un
	# PSA 10 -o cualquier golpe de suerte- ERA la partida. Ahora los doce pagan un
	# 30-45 %, el mismo en cualquier escalon: la escalera es de CAPITAL (cada escalon
	# mueve mas dinero por la misma proporcion) y no de rentabilidad. El sobre
	# inicial no entra en la cuenta: es gratis y no tiene proporcion.
	var timos: Array = []
	var peor := 99.0
	var mejor := 0.0
	for i in LootDB.pack_count():
		var precio := int(LootDB.pack_at(i)["price"])
		if precio <= 0:
			continue
		var vuelta := LootDB.pack_payout(str(LootDB.pack_at(i)["id"])) / float(precio)
		peor = minf(peor, vuelta)
		mejor = maxf(mejor, vuelta)
		if vuelta < 1.30 or vuelta > 1.45:
			timos.append("%s paga x%.2f" % [LootDB.pack_at(i)["name"], vuelta])
	_check("cada sobre paga de media entre un 30 y un 45 %% mas de lo que cuesta (de x%.2f a x%.2f)"
			% [peor, mejor],
		timos.is_empty())
	for t in timos:
		print("        descuadrado: ", t)
	# LA NOTA PSA: las altas son RARAS y el 10 es el premio. Se mide la tabla, que
	# es fija, y no una tirada: un test que depende de la suerte es peor que no
	# tenerlo. Antes el 10 era la nota MAS probable (el 22,9 %) y las 9 y 10 se
	# llevaban casi la mitad del botin, que es lo que el jugador notaba al abrir
	# sobres sin parar de sacar "como nuevo".
	var peso_total := 0
	for w in LootDB.GRADE_WEIGHTS:
		peso_total += int(w)
	var peso_alta := 0
	for i in LootDB.GRADE_WEIGHTS.size():
		if i + 1 >= 9:
			peso_alta += int(LootDB.GRADE_WEIGHTS[i])
	var p_diez := 100.0 * float(LootDB.GRADE_WEIGHTS[LootDB.GRADE_MAX - 1]) / float(peso_total)
	_check("la nota 10 es rara (sale el %.1f %% de las veces)" % p_diez, p_diez <= 5.0)
	_check("y las 9 o mas no pasan del 10 %",
		100.0 * float(peso_alta) / float(peso_total) <= 10.0)
	# Y el precio de la nota: la 5 vale lo que valia la 10, y la 10 el doble de
	# aquella. Son las dos anclas que se pidieron, escritas como numero a mano
	# para que moverlas sin querer se vea aqui.
	_check("la nota 5 vale lo que valia la 10 de antes",
		is_equal_approx(LootDB.grade_mult(5), 1.25))
	_check("y la nota 10 el doble que la 10 de antes",
		is_equal_approx(LootDB.grade_mult(10), 2.50))
	_check("una nota baja vale menos que antes", LootDB.grade_mult(1) < 0.80)
	var notas_bajas: Array = []
	for grado in range(2, LootDB.GRADE_MAX + 1):
		if LootDB.grade_mult(grado) <= LootDB.grade_mult(grado - 1):
			notas_bajas.append(grado)
	_check("cada nota vale mas que la de abajo", notas_bajas.is_empty())
	# EL TREBOL NO TOCA LA NOTA, SOLO LA RAREZA. Se comprueba con la MISMA semilla
	# y la misma cantidad de tiradas: el dado del objeto gasta los mismos numeros
	# con cualquier suerte (un randf por tirada), asi que si la nota se metiera
	# dentro del dado de la suerte las dos listas se separarian. Y la rareza SI
	# tiene que cambiar, o el Trebol no estaria haciendo nada.
	var sin_suerte := RandomNumberGenerator.new()
	var con_suerte := RandomNumberGenerator.new()
	sin_suerte.seed = 20261023
	con_suerte.seed = 20261023
	var niveles: Array = []
	for i in LootDB.item_count():
		niveles.append(0)
	niveles[LootDB.item_index("trebol")] = LootDB.ITEM_MAX_LEVEL
	var con_luck := LootDB.luck(niveles)
	var notas_distintas := 0
	var raras_sin := 0
	var raras_con := 0
	for i in 500:
		var a := LootDB.roll_pack(sin_suerte, "electronics", 1.0)
		var b := LootDB.roll_pack(con_suerte, "electronics", con_luck)
		if int(a["grade"]) != int(b["grade"]):
			notas_distintas += 1
		if str(a["rarity"]) != "common":
			raras_sin += 1
		if str(b["rarity"]) != "common":
			raras_con += 1
	_check("la suerte no cambia ni una nota (%d de 500 distintas)" % notas_distintas,
		notas_distintas == 0)
	_check("y con el Trebol al maximo salen mas raros (%d contra %d de 500)"
			% [raras_con, raras_sin], raras_con > raras_sin)
	# LA RESISTENCIA VA CON LA RAIZ DEL PRECIO (hp = 21,5 x raiz(precio)): un sobre
	# cuatro veces mas caro no es cuatro veces mas duro, es el doble. Esa curva es
	# la que decide cuanto DURA la partida -el rato es la vida partida por el dano
	# del jugador- y de ella salen los minutos de dev/balance.gd, asi que un sobre
	# que se salga de la curva se ve en el reloj aunque nadie mire la tabla. El
	# 21,5 se escribe aqui a mano a proposito: si el test lo leyera de loot_db, una
	# tabla y una constante malas las dos seguirian pasando la prueba.
	var descuadrados: Array = []
	for pack in LootDB.PACKS:
		var precio := int(pack["price"])
		if precio <= 0:
			continue
		var esperado := 21.5 * sqrt(float(precio))
		if absf(float(pack["hp"]) - esperado) > esperado * 0.06:
			descuadrados.append("%s con %d de vida (le tocaban %d)"
				% [pack["name"], pack["hp"], roundi(esperado)])
	_check("la resistencia de cada sobre va con la raiz de su precio",
		descuadrados.is_empty())
	for d in descuadrados:
		print("        descuadrado: ", d)
	# Pero el DIBUJO si cambia con el escalon. Era el pendiente de siempre: los
	# tres escalones de un tipo compartian sprite y, en una columna de doce con el
	# mismo dibujo repetido tres veces, no habia forma de saber cual valia un
	# millon. Se comprueba el arte CERRADO, el ABIERTO y los tres tramos de dano de
	# los tres escalones, porque el dano no se guarda en los datos: se deduce del
	# nombre del arte ("pack_cards" + "_d2"), y un arte nuevo sin sus tres tramos
	# se veria bien hasta el segundo golpe.
	var repetidos: Array = []
	var sin_arte: Array = []
	for tipo in 4:
		var artes: Array = []
		for escalon in 3:
			var p: Dictionary = LootDB.pack_at(tipo + escalon * 4)
			var base := str(p["art"])
			artes.append(base)
			for nombre in [base, str(p["art_open"]),
					base + "_d1", base + "_d2", base + "_d3"]:
				if Sprites.tex(nombre) == null:
					sin_arte.append(nombre)
		if artes[0] == artes[1] or artes[1] == artes[2]:
			repetidos.append(str(LootDB.pack_at(tipo)["name"]))
	_check("cada escalon de un tipo tiene su propio dibujo", repetidos.is_empty())
	_check("y cada escalon tiene arte cerrado, abierto y los tres tramos de dano",
		sin_arte.is_empty())
	_check("el sobre inicial se anuncia como GRATIS", g._pack_cells[0]["free"].visible)
	_check("y los demas sobres no", not Game.pack_free("electronics"))
	_check("el precio del inicial es 0", Game.pack_price("cards") == 0)
	_check("el de los demas es el de loot_db",
		Game.pack_price("electronics")
		== int(LootDB.pack_by_id("electronics")["price"]))

	# --- el DOLAR: sobres mas baratos ---
	# El descuento se aplica en Game.pack_price(), asi que se mide ahí y no en la
	# formula: lo que importa es que la columna de la partida cobre -y ENSEÑE- el
	# precio rebajado, no que la cuenta sea bonita.
	var i_dolar := LootDB.item_index("dolar")
	var i_vinyls := -1
	for i in LootDB.pack_count():
		if str(LootDB.pack_at(i)["id"]) == "vinyls":
			i_vinyls = i
	var base_vinyls := int(LootDB.pack_by_id("vinyls")["price"])
	_check("el Dolar cuesta 900 en su primer nivel",
		LootDB.item_cost(i_dolar, 0) == 900)
	# La escalera: las tres primeras baratas y despues el salto, con la ultima
	# MUY cara (el descuento se nota en todo lo que compres).
	var escalera: Array = []
	for nivel in LootDB.item_max_level(i_dolar):
		escalera.append(LootDB.item_cost(i_dolar, nivel))
	var sube_siempre := true
	for i in range(1, escalera.size()):
		if int(escalera[i]) <= int(escalera[i - 1]):
			sube_siempre = false
	_check("y cada nivel del Dolar cuesta mas que el anterior", sube_siempre)
	_check("y el ultimo es de los caros de la tienda (%d)" % int(escalera[-1]),
		int(escalera[-1]) > 100000)
	Game.items[i_dolar] = 0
	_check("sin el Dolar el sobre cuesta su precio",
		Game.pack_price("vinyls") == base_vinyls)
	Game.items[i_dolar] = LootDB.item_max_level(i_dolar)
	_check("y con el Dolar al tope, un 40 %% menos (%s)" % PixelNumber.format(
			roundi(float(base_vinyls) * 0.6)),
		Game.pack_price("vinyls") == roundi(float(base_vinyls) * 0.6))
	Game.items[i_dolar] = 4
	_check("y a la mitad de la escalera, un 20 % menos",
		Game.pack_price("vinyls") == roundi(float(base_vinyls) * 0.8))
	_check("el sobre gratuito sigue gratis con el Dolar al tope",
		Game.pack_price("cards") == 0)
	g._refresh_packs()
	var celda_dolar: Dictionary = g._pack_cells[i_vinyls]
	_check("y la columna de sobres enseña el precio rebajado",
		(celda_dolar["price"] as PixelNumber).get_text()
		== PixelNumber.format(Game.pack_price("vinyls")))
	Game.items[i_dolar] = 0
	g._refresh_packs()

	var start_money: int = Game.money

	# --- tienda ---
	g._open_shop()
	await get_tree().process_frame
	var shop = g._shop
	_check("la tienda se abre", shop != null)
	_check("hay diez items", shop._item_cells.size() == LootDB.item_count())
	# La tienda se ha quedado con los items: ni sobres ni el rotulo del dano.
	# El titulo TIENDA si va, en la cinta de la cabecera (estilo carton).
	_check("la tienda no vende sobres", not _usa_sprite(shop, "pack_cards"))
	# Con la letra de TITULOS (los digitos dorados son solo para numeros).
	_check("la tienda lleva el titulo TIENDA en la cinta",
		shop.has_node("Titulo") and (shop.get_node("Titulo") as Label).get_theme_font("font")
			== UIKit.title_font() and _usa_sprite(shop, "ui_tag_price"))
	_check("la tienda no lleva el rotulo de dano", not _dice(shop, "Daño", true))
	_check("la tienda trae la moneda del contador", _usa_sprite(shop, "currency_coin"))
	_check_cabe("la tienda no saca texto del panel", shop, PANEL_TIENDA)
	_check_sin_encimarse("la tienda no pone texto encima de una chapa", shop)

	# LAS CAJAS. Cada item se dibuja como una caja de 264x264 en rejilla de cinco
	# por dos. Es una medida que se sale por abajo sin que nada mas lo note (el
	# marco del panel no recorta), asi que se mide: las diez dentro del recuadro
	# interior y ninguna pisando a otra.
	var cajas: Array = []
	var sin_filete: Array = []
	for i in shop._item_cells.size():
		var celda: Dictionary = shop._item_cells[i]
		var caja_fondo: ColorRect = celda["back"]
		cajas.append(Rect2(caja_fondo.position, caja_fondo.size))
		if (celda["frame"] as Array).size() != 4:
			sin_filete.append(str(i + 1))
	_check("cada item de la tienda se dibuja como una caja", sin_filete.is_empty())
	var fuera_caja: Array = []
	var pisadas: Array = []
	for i in cajas.size():
		if not PANEL.encloses(cajas[i]):
			fuera_caja.append("%d: %s" % [i + 1, str(cajas[i])])
		for j in range(i + 1, cajas.size()):
			if (cajas[i] as Rect2).intersects(cajas[j]):
				pisadas.append("%d-%d" % [i + 1, j + 1])
	_check("y las diez cajas caben en la rejilla del panel", fuera_caja.is_empty())
	_check("sin pisarse ninguna con otra", pisadas.is_empty())
	for f in fuera_caja:
		print("         caja fuera: ", f)
	for p in pisadas:
		print("         cajas pisadas: ", p)
	_check("la caja lleva dentro el dibujo del item",
		_usa_sprite(shop._item_cells[0]["art"], "item_tijeras"))

	# LA FICHA. La caja no compra: abre la ficha del item (ver ItemCard), que es
	# donde estan la descripcion larga y los numeros que cambian con el nivel.
	var tijeras := LootDB.item_index("tijeras")
	var capas_antes: int = _main._overlay_host.get_child_count()
	shop._open_card(tijeras)
	await get_tree().process_frame
	var ficha = shop._card
	_check("el clic en una caja abre la ficha del item", ficha != null)
	_check("y la ficha se cuelga de la capa de encima, no dentro del panel",
		ficha != null and ficha.get_parent() == _main._overlay_host)
	if ficha != null:
		_check("la ficha dice de que item es", _dice(ficha, "Tijeras"))
		# La descripcion larga NO cabe en una linea (por eso UIKit.wrap()): se
		# comprueba que estan TODAS sus lineas, no solo la primera.
		var faltan: Array = []
		for linea in UIKit.wrap(str(LootDB.item_at(tijeras)["detail"]),
				ItemCard.COL_W, 21):
			if not _dice(ficha, str(linea)):
				faltan.append(str(linea))
		_check("la ficha trae la descripcion larga entera", faltan.is_empty())
		for f in faltan:
			print("         falta la linea: ", f)
		# Y CABE. El hueco de la descripcion aguanta cuatro lineas antes de la
		# raya (ver ItemCard.DETAIL_LINES_MAX): la quinta se dibuja encima de los
		# numeros de AHORA y NIVEL 1, y eso no da ningun error, solo una ficha
		# ilegible. Se mira en TODOS los items, porque la ficha enseña el que se
		# pulse y el test solo abre el de las Tijeras.
		var largos: Array = []
		for i in LootDB.item_count():
			var n := UIKit.wrap(str(LootDB.item_at(i).get("detail", "")),
					ItemCard.COL_W, 21).size()
			if n > ItemCard.DETAIL_LINES_MAX:
				largos.append("%s (%d lineas)" % [LootDB.item_at(i)["name"], n])
		_check("la descripcion de los diez items cabe en la ficha", largos.is_empty())
		for l in largos:
			print("         se sale de la ficha: ", l)
		# LOS NUMEROS. El de AHORA y el que tendra al subir, los dos sacados de la
		# formula de verdad (LootDB.item_effect): la ficha no puede decir una cosa y
		# el juego hacer otra.
		_check("la ficha ense\u00f1a el efecto que tiene AHORA",
			_etiqueta(ficha, "Ahora:") == "Ahora: " + LootDB.item_effect(tijeras, 0))
		_check("y el que tendra en el nivel siguiente",
			_etiqueta(ficha, "Nivel 1:") == "Nivel 1: " + LootDB.item_effect(tijeras, 1))
		_check("los dos numeros son distintos: el efecto sube con el nivel",
			LootDB.item_effect(1, 0) != LootDB.item_effect(1, 1))
		_check_dentro_de("el precio de la ficha cabe en su chapa",
			ficha.find_child("Cost", true, false), ficha.find_child("Tag", true, false))
		_check_cabe("la ficha no saca texto del panel", ficha, PANEL)
		_check_sin_encimarse("la ficha no pone texto encima de una chapa", ficha)
		var comprar := _boton_de(ficha, "Comprar")
		_check("la ficha trae el boton de comprar", comprar != null)
		# Y SIN DINERO no compra: la ficha pide la compra a la tienda, que es la que
		# cobra, y por eso el nivel no sube ni se gasta nada. El dinero se pone a
		# mano un punto por debajo del precio: desde que las Tijeras cuestan 300, el
		# dinero de una partida nueva (500) SI llega, y esta prueba es de la ficha
		# sin dinero, no de la partida nueva.
		_check("y el item no esta comprado todavia", Game.item_level(tijeras) == 0)
		var dinero_ficha: int = Game.money
		Game.money = LootDB.item_cost(tijeras, 0) - 1
		if comprar != null:
			comprar.pressed.emit()
		await get_tree().process_frame
		_check("sin dinero la ficha no compra", Game.item_level(tijeras) == 0)
		Game.money = dinero_ficha
	shop._close_card()
	await get_tree().process_frame
	_check("cerrar la ficha deja la tienda abierta y sin nada encima",
		g._shop == shop and shop._card == null
		and _main._overlay_host.get_child_count() == capas_antes)

	# La ficha de una pieza de compra unica: donde iria el nivel siguiente dice lo
	# que pasa AL COMPRARLA, que es lo unico que se puede decidir con ella.
	shop._open_card(LootDB.item_index("pc"))
	await get_tree().process_frame
	var ficha_pc = shop._card
	_check("la ficha del PC dice que es de una sola compra",
		ficha_pc != null and _dice(ficha_pc, "PC") and _dice(ficha_pc, "Compra única"))
	_check("y anuncia lo que pasa al comprarlo, no un nivel siguiente",
		ficha_pc != null and _etiqueta(ficha_pc, "Si lo compras:") != ""
		and _etiqueta(ficha_pc, "Nivel 1:") == "")
	shop._close_card()
	await get_tree().process_frame

	# El sobre inicial se compra DESDE LA COLUMNA de la izquierda, no desde el
	# panel, y no cuesta nada NUNCA (no es "el primero gratis").
	g._buy_pack("cards")
	await get_tree().process_frame
	await _wait(0.9)
	_check("el sobre inicial no cuesta nada", Game.money == start_money)
	_check("y sigue costando 0 despues de comprarlo", Game.pack_free("cards"))
	_check("su celda sigue diciendo GRATIS", g._pack_cells[0]["free"].visible)
	_check("el paquete cae en la mesa", g.table_count() == 1)
	_check("el paquete espera en la mesa", g._elements[0].is_waiting_pack())

	# --- apertura ---
	# El contador se lee ANTES de abrir: "encontrado" sube cuando el objeto sale
	# de la caja, no cuando se guarda ni cuando se vende.
	var found_before: int = Game.items_found
	var el: TableElement = g._elements[0]
	# SIN BARRA DE VIDA: la resistencia se lee en el dibujo, que se agrieta. La
	# barra era un ColorRect oscuro encima del paquete, asi que "no hay ninguna"
	# se puede comprobar: si vuelve, este check la caza.
	var barras := 0
	for c in el.get_children():
		if c is ColorRect:
			barras += 1
	_check("el paquete no lleva barra de vida: lo dice el dibujo", barras == 0)
	_check("el paquete se puede abrir", el.start_opening())
	await _wait(0.5)
	# El aro de espera tapaba el paquete. No es cuestion de darle el tamano justo:
	# ui_timer_track es un disco con un agujero centrado en el mismo sitio que el
	# dibujo del paquete, asi que puesto por delante su banda lo cruza de lado a
	# lado mida lo que mida. El arreglo es el ORDEN, y es lo que se comprueba.
	_check("el anillo de espera se dibuja detras del paquete",
		el._ring.get_index() < el._art.get_index())
	_check("el anillo es mas ancho que el dibujo del paquete",
		el._ring.size.x > TableElement.ART_SIZE.x)
	_check("el anillo avanza", el._ring.progress > 0.05)
	_check("sigue cargando", el.is_opening())
	# Un clic es UN golpe: al terminar el ciclo la caja baja resistencia y vuelve
	# a quedarse quieta esperando otro clic (no se abre sola de una tirada).
	# La espera va con la CARGA REAL y no con un numero fijo: el ciclo base es de
	# 1,65 s desde que la barra se freno, y volver a tocarlo no puede romper esto
	# (con 0,4 s fijos se cumplia porque el ciclo viejo medía 0,55; con el de
	# ahora ese numero se queda corto y el check diria que la caja se abre sola).
	#
	# Y SE ESPERA AL GOLPE, no al reloj: el numero del dano vive 0,85 s y con una
	# espera fija se miraba 0,83 s despues del golpe, asi que un fotograma lento
	# bastaba para que ya no estuviera y el check fallara sin que nada se rompiera.
	# Se mira cada fotograma hasta que la caja pierde resistencia (con el mismo
	# tope de antes por si no llegara nunca) y se deja un fotograma para el numero.
	var tope_golpe := Time.get_ticks_msec() + int((Game.charge_time() + 0.3) * 1000.0)
	while el.hp >= el.max_hp and Time.get_ticks_msec() < tope_golpe:
		await get_tree().process_frame
	await get_tree().process_frame
	_check("un clic no abre la caja del todo", not el.is_opening())
	_check("la resistencia ha bajado", el.hp < el.max_hp)

	# --- el numero del dano ---
	# Al cerrarse el aro sale el numero del golpe ENCIMA del paquete, con la misma
	# pieza que los avisos de venta. Sin el Ojo verde la probabilidad de critico es
	# CERO, asi que este es un golpe normal y su numero tiene que salir en naranja.
	var pops := _popups(g._fx)
	_check("el golpe saca su numero de dano en la mesa", pops.size() >= 1)
	if not pops.is_empty():
		var num: PixelNumber = pops[pops.size() - 1]
		_check("y dice el dano que ha hecho el golpe",
			num.get_text() == PixelNumber.format(roundi(Game.damage_per_hit())))
		_check("un golpe normal sale en naranja",
			num.color == DamagePopup.NORMAL and num.color != DamagePopup.CRIT)
		_check("y el numero sale encima del paquete, no debajo de el",
			num.get_global_rect().get_center().y < el.get_global_rect().get_center().y)

	# (Va DESPUES del numero del dano: el numero vive 0,85 s y el golpe cae 0,8 s
	# antes de mirarlo, asi que los dos fotogramas de este paquete aparte bastaban
	# para que a veces ya no estuviera.)
	# Y EL DIBUJO ES EL UNICO AVISO QUE QUEDA, que es lo que se pidio al quitar la
	# barra: con la caja a media resistencia tiene que estar en su tramo agrietado.
	# Se mira en un paquete aparte para no romper el que sigue el test.
	var roto: TableElement = g._spawn_pack("cards")
	await get_tree().process_frame
	roto.take_damage(roto.max_hp * 0.5)
	_check("a media resistencia el dibujo del paquete esta agrietado",
		roto._art != null and roto._art.texture == Sprites.tex("pack_cards_d1"))
	g._drop_element(roto)
	roto.queue_free()
	await get_tree().process_frame

	# Y UN CRITICO SALE EN AMARILLO, y mas grande. Para no depender de la suerte se
	# pone el Ojo verde AL TOPE y se le dan sesenta tiradas. El tope y el numero de
	# tiradas son parte del arreglo, no adorno: la probabilidad es de un 5 % POR
	# NIVEL (LootDB.CRIT_CHANCE_PER_LEVEL), asi que con el nivel 1 y treinta tiradas
	# esto fallaba una vez de cada cinco por pura mala suerte, que es la peor clase
	# de test (dice que el juego esta roto cuando el que tiene mala suerte es el que
	# lo mira). Al 8 son el 40 % y no fallar sale gratis: la probabilidad de que no
	# salga ninguno son 0,6^60. Y se golpea un paquete APARTE -el de arriba hay que
	# romperlo para seguir con el revelado- con la resistencia puesta por las nubes,
	# que asi aguanta las tiradas sin romperse.
	var crit_pop: PixelNumber = null
	var normal_pop: PixelNumber = null
	var crudo: TableElement = g._spawn_pack("cards")
	await get_tree().process_frame
	Game.items[LootDB.item_index("ojo_verde")] = 8
	_check("el Ojo verde enciende el critico", Game.crit_chance() > 0.0)
	var hp_guardada := crudo.hp
	crudo.hp = 1000000.0
	crudo.max_hp = 1000000.0
	for i in 60:
		crudo._strike()
		for p in _popups(g._fx):
			var n: PixelNumber = p
			if n.color == DamagePopup.CRIT and crit_pop == null:
				crit_pop = n
			elif n.color == DamagePopup.NORMAL and normal_pop == null:
				normal_pop = n
		if crit_pop != null and normal_pop != null:
			break
	_check("un golpe critico saca su numero en amarillo", crit_pop != null)
	_check("y su numero es el del critico, el doble que el del golpe normal",
		crit_pop != null and crit_pop.get_text() == PixelNumber.format(
				roundi(Game.damage_per_hit() * Game.crit_mult())))
	_check("el numero del critico es mas grande que el del golpe normal",
		crit_pop != null and normal_pop != null
		and crit_pop.scale_factor > normal_pop.scale_factor)
	Game.items[LootDB.item_index("ojo_verde")] = 0
	crudo.hp = hp_guardada
	crudo.max_hp = float(LootDB.pack_hp("cards"))
	g._drop_element(crudo)
	crudo.queue_free()
	await get_tree().process_frame

	# --- los items suben el dano y aceleran la carga ---
	var cero := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var d0 := LootDB.damage_per_hit(cero)
	var d1 := LootDB.damage_per_hit([3, 0, 0, 0, 0, 0, 0, 0, 0])
	_check("los items suben el dano", d1 > d0)
	_check("los items aceleran la carga",
			LootDB.charge_time([3, 0, 0, 0, 0, 0, 0, 0, 0]) < LootDB.charge_time(cero))
	# LOS GUANTES: el item de VELOCIDAD. Su 15 % por nivel tiene que notarse mas
	# que el 3 % que da cualquier otro nivel, o no seria el item de la velocidad
	# (ver LootDB.GLOVES_SPEED_PER_LEVEL).
	var gu := LootDB.item_index("guantes")
	var ti := LootDB.item_index("tijeras")
	var con_guantes: Array = cero.duplicate()
	con_guantes[gu] = 8
	var con_tijeras: Array = cero.duplicate()
	con_tijeras[ti] = 8
	_check("los Guantes aceleran la carga",
			LootDB.charge_time(con_guantes) < LootDB.charge_time(cero))
	_check("y aceleran mas que ocho niveles de cualquier otro item",
			LootDB.charge_time(con_guantes) < LootDB.charge_time(con_tijeras))
	_check("la ficha del Guante dice lo que da",
			LootDB.item_effect(gu, 1) == "+15% de velocidad")
	# Y SU PRECIO: la misma escalera que las Tijeras -tres mejoras baratas que
	# suben poco y despues el salto- pero un poco mas caro.
	# LAS TRES PRIMERAS YA NO CUESTAN LO MISMO: cada una sube un 30 % sobre la
	# anterior, que es lo que se pidio para que subir el segundo nivel no se lea
	# como que el precio no se mueve. Pero sube POCO (x1,3, por debajo del x1,6
	# de la tienda) para no poner cuesta arriba el principio de partida.
	var gu1: int = LootDB.item_cost(gu, 1)
	var gu2: int = LootDB.item_cost(gu, 2)
	_check("cada una de las tres primeras mejoras del Guante cuesta mas que la de antes",
			gu1 > LootDB.item_cost(gu, 0) and gu2 > gu1)
	_check("pero suben poco: la tercera no llega al doble de la primera",
			gu2 < LootDB.item_cost(gu, 0) * 2)
	_check("y la cuarta se dispara sobre la tercera",
			LootDB.item_cost(gu, 3) > gu2 * 2.0)
	# Las Tijeras siguen la MISMA escalera: si alguien toca una y no la otra, el
	# dano y la velocidad dejan de poder compararse.
	var ti1: int = LootDB.item_cost(ti, 1)
	var ti2: int = LootDB.item_cost(ti, 2)
	_check("las Tijeras suben igual que los Guantes en las tres primeras",
			ti1 > LootDB.item_cost(ti, 0) and ti2 > ti1 and ti2 < LootDB.item_cost(ti, 0) * 2)
	_check("y su cuarta tambien se dispara",
			LootDB.item_cost(ti, 3) > ti2 * 2.0)
	_check("los Guantes son un poco mas caros que las Tijeras",
			LootDB.item_cost(gu, 0) > LootDB.item_cost(ti, 0)
			and LootDB.item_cost(gu, 0) <= LootDB.item_cost(ti, 0) * 2)
	_check("una caja necesita varios golpes",
			float(LootDB.pack_hp("cards")) / d0 >= 2.0)
	# El basico (215 de vida, precio cero: su vida va puesta a mano, no sale de
	# la curva) pide CINCO golpes con el dano base (45). Se mira en golpes y no
	# en el numero suelto para que la comprobacion siga diciendo algo si el dano
	# base cambia.
	_check("un sobre basico aguanta cinco golpes sin nada comprado (215 de vida)",
			ceili(float(LootDB.pack_hp("cards")) / d0) == 5)
	_check("el precio de un item normal sube con el nivel",
			LootDB.item_cost(1, 1) > LootDB.item_cost(1, 0))
	_check("el item tope no tiene precio", LootDB.item_cost(0, 99) < 0)
	# DOS CLASES DE ITEM. Los siete con niveles tienen ITEM_MAX_LEVEL niveles;
	# el PC y los Pinchos son de COMPRA UNICA (un nivel y ya), porque su efecto es
	# un si o un no: pagarlos ocho veces no tendria sentido.
	var pc_i := LootDB.item_index("pc")
	var pin_i := LootDB.item_index("pinchos")
	_check("el PC y los Pinchos son de compra unica: un nivel y ya",
			LootDB.item_max_level(pc_i) == 1 and LootDB.item_max_level(pin_i) == 1)
	_check("y por eso no se pueden pagar dos veces",
		LootDB.item_cost(pc_i, 0) > 0 and LootDB.item_cost(pc_i, 1) < 0)
	_check("los siete con niveles llegan hasta los ocho niveles",
		LootDB.item_max_level(0) == LootDB.ITEM_MAX_LEVEL)
	_check("el Ojo verde da critico", LootDB.crit_chance([0, 0, 0, 1, 0, 0, 0, 0, 0]) > 0.0)
	_check("el Laser sube el dano critico",
			LootDB.crit_mult([0, 0, 0, 0, 3, 0, 0, 0, 0]) > LootDB.crit_mult(cero))
	_check("el Cajon da mas huecos de mesa",
			LootDB.table_slots([0, 0, 1, 0, 0, 0, 0, 0, 0]) > LootDB.TABLE_BASE)

	# --- equilibrio ---
	# CUANTO DURA UNA PARTIDA. Es lo unico que no se puede comprobar mirando una
	# captura ni midiendo una pieza suelta -un precio, una vida-: sale de la partida
	# entera, y la mide dev/balance.gd (ver dev/README.md), que juega la partida
	# completa con las formulas y los datos de verdad. Aqui solo se llama a esa
	# herramienta, en su version SIN DADO (el botin puesto en su media), que es la
	# unica que da siempre el mismo numero y por tanto la unica que puede pasar por
	# un test sin volverse loca.
	#
	# La banda es ancha a proposito: esto es un guardia contra ROMPER la partida
	# -que se acabe en dos minutos o que no se acabe nunca-, no un ajuste fino. El
	# numero fino (la mediana de veinticinco partidas, el 80 % central, lo que
	# cuesta cada sobre) esta en el informe de la herramienta.
	var bal = load("res://dev/balance.gd").new()
	var normal: float = bal.fixed_minutes(0)
	var optimo: float = bal.fixed_minutes(1)
	var automatico: float = bal.fixed_minutes(2)
	# EL TOPE SUBIO DE 19 A 26 cuando se pidio que la MEDIA de los tres jugadores
	# llegue sobre los doce minutos (ver LootDB.REBIRTH_REQUIRE): el normal pasa a
	# los ~17 de mediana, y sin dado (que siempre sale mas largo, ver el informe)
	# a los ~25.
	_check("el jugador normal llega al primer rebirth en la banda (de 12 a 26 min): %.1f"
			% normal,
		normal >= 12.0 and normal <= 26.0)
	# El margen era de TRES minutos cuando el ritmo lo ponia el clic; con la barra
	# a 1,65 s el cuello de botella pasa a ser la CARGA, que la pagan los dos
	# igual (los Guantes son para todos), asi que la diferencia se queda en algo
	# mas de dos minutos. Lo que se exige sigue siendo lo que importa: que jugar
	# rapido y comprar bien llegue ANTES.
	_check("el que juega rapido y compra bien llega antes que el normal (%.1f contra %.1f)"
			% [optimo, normal],
		optimo < normal)
	_check("y con el PC y los Pinchos, antes que el que hace clic (%.1f contra %.1f)"
			% [automatico, optimo],
		automatico <= optimo)
	bal.free()

	# --- revelado ---
	# Hay que insistir: cada ciclo es un golpe y la caja no se abre sola. Se pulsa
	# hasta que salga la tarjeta, con un tope por si algo se quedara colgado.
	var clicks := 0
	while g._reveal == null and clicks < 40:
		if is_instance_valid(el) and el.can_open():
			el.start_opening()
		await _wait(0.3)
		clicks += 1
	_check("sale la tarjeta de revelado al insistir", g._reveal != null)
	if g._reveal != null:
		var card = g._reveal
		await _wait(0.3)  # la entrada de la tarjeta (MainRoot._pop_in) la escala
		_check_cabe("la tarjeta no saca texto del panel", card, PANEL)
		_check_sin_encimarse("la tarjeta no pone texto encima de una chapa", card)
		_check("el objeto tiene nombre", str(card.item.get("name", "")) != "")
		_check("el objeto tiene valor", int(card.item.get("value", 0)) > 0)
		var grade := int(card.item.get("grade", 0))
		_check("la nota PSA esta entre 1 y 10", grade >= 1 and grade <= LootDB.GRADE_MAX)
		_check("tiene estado de conservacion", card.item.has("condition"))
		# El sprite tiene que ser el de ESA nota: es la razon de existir de las
		# diez variantes. YA NO HAY EXCEPCION: los seis objetos fisicos y las
		# cuatro cartas se desgastan todos.
		var item = LootDB.roll_item(RandomNumberGenerator.new(), "electronics")
		var nota := LootDB.roll_grade(RandomNumberGenerator.new())
		_check("el sprite lleva la nota",
				LootDB.art_for(item, nota) == "%s_psa%d" % [item["art"], nota])
		_check("nota 10 y nota 1 valen distinto",
				LootDB.final_value(item, 10) > LootDB.final_value(item, 1))
		_check("el estado sale de la nota",
				LootDB.condition_for_grade(10)["id"] == "mint"
				and LootDB.condition_for_grade(2)["id"] == "broken")
		# Las cuatro cartas tienen que ser CUATRO DIBUJOS, no uno teñido por
		# rareza. Si alguien vuelve a poner la misma base, sale aqui.
		var artes := {}
		for carta in LootDB.pack_by_id("cards")["loot"]:
			_check("la carta se desgasta", bool(carta["graded"]))
			artes[str(carta["art"])] = true
		_check("las cuatro cartas son dibujos distintos", artes.size() == 4)
		# El objeto NO va a la mesa (en la mesa solo hay sobres) y NO se ha
		# guardado solo: lo decide el jugador, con GUARDAR o con VENDER.
		_check("el botin no cae en la mesa con la tarjeta abierta",
			g.table_count() == 0)
		_check("el botin no se guarda solo", Game.inventory.is_empty())
		_check("encontrar un objeto se apunta", Game.items_found == found_before + 1)
		var boton_guardar := _boton_de(card, "Guardar")
		var boton_vender := _boton_de(card, "Vender")
		_check("la tarjeta trae el boton GUARDAR", boton_guardar != null)
		_check("la tarjeta trae el boton VENDER", boton_vender != null)
		if boton_guardar != null and boton_vender != null:
			var marco_g := _marco_de_chapa(boton_guardar)
			var marco_v := _marco_de_chapa(boton_vender)
			_check("los dos botones caben dentro del panel",
				PANEL.encloses(marco_g) and PANEL.encloses(marco_v))
			_check("los dos botones no se pisan", not marco_g.intersects(marco_v))
		# GUARDAR: el objeto pasa al inventario.
		if boton_guardar != null:
			boton_guardar.pressed.emit()
		await get_tree().process_frame
	await _wait(0.8)
	_check_fonts()
	_check_sounds()
	_check("al elegir se cierra la tarjeta", g._reveal == null)
	_check("guardar mete el objeto en el inventario", Game.inventory.size() == 1)
	_check("la mesa sigue sin objetos", g.table_count() == 0)

	# --- vender desde el panel del armario ---
	# El inventario YA NO esta en la pantalla de partida: vive en el panel del
	# armario (ver LockerPanel), que es el unico sitio desde el que se vende. Se
	# abre con el mismo metodo que llama su boton y se vende todo lo guardado.
	g._open_locker()
	await get_tree().process_frame
	var armario = g._locker
	_check("el boton del armario abre su panel", armario != null)
	var money_inv: int = Game.money
	if armario != null:
		armario._sell_all()
	await _wait(0.3)
	_check("lo guardado se puede vender", Game.inventory.is_empty())
	_check("vender del inventario suma el valor", Game.money > money_inv)
	if armario != null:
		g._close_locker()
		await get_tree().process_frame
	_check("y el panel del armario se cierra", g._locker == null)

	# --- el otro boton: vender desde la tarjeta ---
	var el_sell: TableElement = g._spawn_pack("cards")
	_check("el segundo paquete se puede abrir", el_sell.start_opening())
	# Varios clics otra vez: cada ciclo es un golpe.
	var clicks_sell := 0
	while g._reveal == null and clicks_sell < 40:
		if is_instance_valid(el_sell) and el_sell.can_open():
			el_sell.start_opening()
		await _wait(0.3)
		clicks_sell += 1
	_check("el objeto no esta en la mesa antes de venderlo", g.table_count() == 0)
	var money_card: int = Game.money
	var vender: BaseButton = null
	if g._reveal != null:
		vender = _boton_de(g._reveal, "Vender")
	_check("la tarjeta se abre otra vez", g._reveal != null and vender != null)
	if vender != null:
		vender.pressed.emit()
	await _wait(0.8)
	_check("vender desde la tarjeta paga", Game.money > money_card)
	_check("vender desde la tarjeta vacia la mesa", g.table_count() == 0)
	_check("vender desde la tarjeta no guarda nada", Game.inventory.is_empty())

	# --- sin limbo: ESPACIO guarda, no deja nada en la mesa ---
	# La tarjeta ya no tiene "cerrar sin elegir": ESPACIO/ENTER/ESC es GUARDAR.
	var suelto: Dictionary = LootDB.roll_pack(RandomNumberGenerator.new(), "electronics")
	g._on_reveal_resolved(RevealCard.ACTION_STORE, suelto)
	await get_tree().process_frame
	_check("cerrar la tarjeta guarda el objeto", Game.inventory.size() == 1)
	_check("y no deja nada en la mesa", g.table_count() == 0)
	Game.inventory.clear()

	# --- arrastrar un sobre por la mesa ---
	# El sobre cae con un rebote, asi que primero se le deja aterrizar: mientras
	# cae lo mueve el tween de la caida, no el raton.
	var el_free: TableElement = g._spawn_pack("cards")
	await _wait(0.9)
	_check("el sobre tiene la mesa por limites", el_free.bounds == g.TABLE_RECT)
	el_free._move_to(Vector2(-9999, -9999))
	_check("no se puede sacar por arriba ni por la izquierda",
		el_free.position == g.TABLE_RECT.position)
	el_free._move_to(Vector2(9999, 9999))
	_check("no se puede sacar por abajo ni por la derecha",
		el_free.position == g.TABLE_RECT.end - el_free.size)
	# Y soltar tras arrastrar NO lo abre: para el boton eso fue moverlo, no un clic.
	el_free._travelled = TableElement.DRAG_SLOP + 10.0
	el_free._on_pressed()
	await get_tree().process_frame
	_check("soltar tras arrastrar no abre el sobre", el_free.can_open())
	el_free._travelled = 0.0
	g._remove_from_table(el_free)
	await get_tree().process_frame
	# Un paquete a medias ocupa su turno, y lo suelta al salir de la mesa.
	Game.items[LootDB.item_index("tijeras")] = 1
	var a_medias: TableElement = g._spawn_pack("cards")
	g._on_open_requested(a_medias)
	_check("un paquete a medias ocupa su hueco del turno", g._worked.size() == 1)
	g._drop_element(a_medias)
	a_medias.queue_free()
	_check("y al salir de la mesa suelta el turno", g._worked.is_empty())
	Game.items[LootDB.item_index("tijeras")] = 0
	await get_tree().process_frame

	# --- venta automatica ---
	# Se llama al manejador de "paquete abierto" en vez de esperar los segundos de
	# la apertura: lo que se comprueba aqui es la rama de la autoventa, y esa no
	# depende del reloj.
	Game.set_auto_sell(true)
	var found_auto: int = Game.items_found
	var el_auto: TableElement = g._spawn_pack("cards")
	var money_auto: int = Game.money
	g._on_element_opened("cards", el_auto)
	await get_tree().process_frame
	_check("con autoventa no sale la tarjeta", g._reveal == null)
	_check("con autoventa el objeto no llega a la mesa", g.table_count() == 0)
	_check("con autoventa el objeto no va al inventario", Game.inventory.is_empty())
	_check("con autoventa el dinero entra solo", Game.money > money_auto)
	_check("con autoventa el objeto cuenta como encontrado",
		Game.items_found == found_auto + 1)
	Game.set_auto_sell(false)

	# --- topping de la mesa ---
	Game.money = 100000000
	while g.table_count() < 8:
		g._spawn_pack("cards")
	_check("la mesa se llena hasta 8", g.table_count() == 8)
	# REPARTIDOS Y CON AIRE: dos objetos no pueden caer uno encima de otro. Antes
	# cada uno caia en un punto sorteado entre 40 y en las capturas se veian tres
	# apilados en un rincon teniendo media mesa vacia al lado, con los dibujos
	# comiendose entre si (ver _free_spot()). Se mira la caja de cada uno, que es
	# un poco mas grande que su dibujo: si las cajas no se tocan, los dibujos
	# tampoco y ademas queda aire entre ellos.
	var apilados := 0
	var colgando := 0
	for i in g._elements.size():
		var caja: Rect2 = Rect2(g._elements[i].spot(), TableElement.BOX)
		if not g.TABLE_RECT.encloses(caja):
			colgando += 1
		for j in range(i + 1, g._elements.size()):
			if caja.intersects(Rect2(g._elements[j].spot(), TableElement.BOX)):
				apilados += 1
	_check("los ocho objetos de la mesa no se pisan entre ellos", apilados == 0)
	_check("y ninguno se sale de la mesa", colgando == 0)
	var before_full: int = Game.money
	g._buy_pack("electronics")
	_check("con la mesa llena no entra nada mas", g.table_count() == 8)
	# La mesa se mira ANTES de cobrar: si no cabe, no se cobra y no hay que
	# devolver nada.
	_check("con la mesa llena no se cobra el sobre", Game.money == before_full)

	# --- automatizaciones: cada boton con SU pieza ---
	# La tienda se cierra antes de probar nada de esto: la compra automatica se
	# para mientras hay un panel abierto (no tiene sentido que compre mientras el
	# jugador mira la tienda), y con ella abierta desde hace veinte comprobaciones
	# lo que se probaria es la pausa, no la compra.
	g._close_shop()
	await get_tree().process_frame
	# Sin piezas ninguno de los dos botones enciende nada, y devuelven false para
	# que quien llama pueda decir QUE falta (ver game.gd, _locked_notice()). Es la
	# regla mas facil de romper sin querer: basta con dejar de mirarla en
	# set_auto_open().
	Game.items = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	_check("sin piezas no se enciende la apertura automatica",
		not Game.set_auto_open(true) and not Game.auto_open)
	_check("ni la compra automatica",
		not Game.set_auto_buy(true) and not Game.auto_buy)
	# LOS PINCHOS son la pieza de la APERTURA: con ellos se enciende la apertura, y
	# solo la apertura. Antes hacian falta los Pinchos Y el PC para CUALQUIERA de
	# las dos, asi que comprar el PC no servia de nada hasta tener tambien los
	# Pinchos: eso es exactamente lo que se ha quitado.
	Game.buy_item(LootDB.item_index("pinchos"))
	_check("con los Pinchos la apertura automatica ya se puede encender",
		Game.set_auto_open(true) and Game.auto_open)
	Game.set_auto_open(false)
	_check("y sin el PC la compra automatica sigue cerrada: esa es la otra pieza",
		not Game.auto_buy_unlocked() and not Game.set_auto_buy(true))
	# EL PC es la pieza de la COMPRA, y va por su cuenta: se comprueba con los
	# Pinchos quitados, que es la unica forma de saber que el PC no necesita nada
	# mas que a si mismo.
	Game.items[LootDB.item_index("pinchos")] = 0
	_check("sin los Pinchos la apertura automatica vuelve a cerrarse",
		not Game.auto_open_unlocked() and not Game.set_auto_open(true))
	Game.buy_item(LootDB.item_index("pc"))
	_check("y con el PC la compra automatica ya se puede encender",
		Game.set_auto_buy(true) and Game.auto_buy)
	Game.set_auto_buy(false)
	Game.items[LootDB.item_index("pinchos")] = 1

	# Y su mini menu: la compra automatica no es solo SI o NO, tambien es QUE se
	# compra. Se comprueba que abre, que trae los sobres de PAGO (el gratuito no
	# entra: la compra automatica lo salta siempre, asi que una casilla suya no
	# haria nada) y que no se sale del panel, como la tienda.
	g._open_auto_buy()
	await get_tree().process_frame
	var panel = g._auto_buy_panel
	_check("el boton de la compra automatica abre su mini menu", panel != null)
	if panel != null:
		_check("y trae los once sobres de pago, sin el gratuito",
			panel._cells.size() == LootDB.pack_count() - 1)
		_check_cabe("el mini menu no saca texto del panel", panel, PANEL)
		_check_sin_encimarse("el mini menu no pone texto encima de una chapa", panel)
		for i in panel._cells.size():
			_check_dentro_de("el precio del sobre %d cabe en su chapa" % (i + 1),
				panel._cells[i]["num"], panel._cells[i]["tag_node"])
		g._close_auto_buy()
		await get_tree().process_frame
	_check("y se cierra", g._auto_buy_panel == null)

	# Los Pinchos NO golpean con la apertura apagada: el item es la pieza que
	# permite encender la automatizacion, y encenderla es lo que los pone a
	# trabajar. Apagada, la mesa se abre a clics como siempre.
	await _empty_table(g)
	var quieto: TableElement = g._spawn_pack("electronics3")
	await _wait(1.0)
	_check("con la apertura apagada los Pinchos no tocan la mesa",
		quieto.is_waiting_pack() and is_equal_approx(quieto.hp, quieto.max_hp))
	_check("y ahora la apertura si se enciende", Game.set_auto_open(true))
	await _wait(1.0)
	_check("encendida, los Pinchos golpean solos",
		is_instance_valid(quieto) and quieto.hp < quieto.max_hp)
	Game.set_auto_open(false)

	# Y con la apertura encendida la mesa se abre sola. Los Pinchos NO pegan una
	# cantidad fija: pegan una fraccion del ritmo de golpes del jugador
	# (LootDB.SPIKE_SHARE) REPARTIDA entre los paquetes de la mesa, asi que el
	# ritmo depende de lo que lleve comprado. Con el dano base son unos 13 por
	# segundo entre los tres sobres, y el basico tiene 150 de vida: la mesa tarda
	# unos veinte segundos. Se espera de sobra y se deja la autoventa puesta para
	# que no salte la tarjeta de revelado, que para el reloj.
	await _empty_table(g)
	for k in 3:
		g._spawn_pack("cards")
	var opened_before: int = Game.packs_opened
	Game.set_auto_sell(true)
	Game.set_auto_open(true)
	await _wait(25.0)
	_check("la apertura automatica abre la mesa sola",
		Game.packs_opened > opened_before)
	Game.set_auto_open(false)
	Game.set_auto_sell(false)
	await _wait(0.4)
	await _empty_table(g)

	# --- el cupo de paquetes a la vez es el de la mesa, sin comprar nada ---
	Game.items[LootDB.item_index("tijeras")] = 0
	var uno: TableElement = g._spawn_pack("electronics3")
	var dos: TableElement = g._spawn_pack("electronics3")
	g._on_open_requested(uno)
	_check("el paquete pulsado empieza a abrirse", uno.is_opening())
	_check("sin comprar nada ya caben varios paquetes a la vez", Game.open_count() > 1)
	g._on_open_requested(dos)
	_check("el segundo tambien arranca a la vez", dos.is_opening())
	_check("el que ya estaba abriendose sigue", uno.is_opening())

	# --- caben VARIOS PAQUETES A LA VEZ, pero un clic arranca UNO ---
	# Es la diferencia con lo que habia antes: un clic NO abria varios de golpe.
	# Lo que sube con el Cajon es cuantos paquetes caben cargando al mismo tiempo,
	# y el jugador tiene que ir pulsando uno y otro para que avancen todos;
	# machacar el mismo no adelanta mas que el suyo. Ver _on_open_requested().
	Game.items[LootDB.item_index("cajon")] = 1
	await _empty_table(g)
	var lote: Array = []
	for k in 8:
		lote.append(g._spawn_pack("electronics3"))
	_check("con el Cajon el cupo es el maximo (10) y la mesa lo limita", Game.open_count() == 10)
	g._on_open_requested(lote[0])
	_check("y un clic arranca UN paquete, no varios",
		_cuantos_abriendo(g) == 1)
	_check("y el que NO se ha pulsado sigue quieto",
		not (lote[1] as TableElement).is_opening())
	for k in [1, 2, 3, 4, 5, 6, 7]:
		g._on_open_requested(lote[k])
	_check("pulsando cada uno, los ocho huecos cargan a la vez",
		_cuantos_abriendo(g) == 8)
	_check("la mesa tiene ocho huecos por defecto",
		Game.table_slots() == 10 and g._worked.size() == 8)
	# Y al soltar uno, su hueco queda libre para el que esperaba.
	g._remove_from_table(lote[0])
	await get_tree().process_frame
	g._on_open_requested(lote[5])
	_check("y al soltar uno, el que esperaba entra",
		(lote[5] as TableElement).is_opening())
	Game.items[LootDB.item_index("cajon")] = 0

	# --- la compra automatica compra lo que diga su mini menu ---
	# Con la lista vacia no compra nada, que es una forma de apagarla sin apagar
	# el boton. Marcando solo los de arriba se apunta a lo caro; con los doce
	# marcados va subiendo de escalon sola.
	await _empty_table(g)
	for i in LootDB.pack_count():
		Game.set_auto_buy_wanted(str(LootDB.pack_at(i)["id"]), false)
	_check("una lista vacia deja la compra automatica sin nada que comprar",
		Game.auto_buy_packs.is_empty())
	Game.money = 100000000
	Game.set_auto_buy(true)
	await _wait(1.4)
	_check("sin nada marcado no compra ni un sobre", g.table_count() == 0)
	# Dos marcados muy distintos de precio: coge el barato.
	Game.set_auto_buy_wanted("vinyls", true)
	Game.set_auto_buy_wanted("vinyls3", true)
	await _wait(2.0)
	_check("con dos marcados coge el mas barato",
		g.table_count() > 0 and str(g._elements[0].pack["id"]) == "vinyls")
	var todos_marcados := true
	for puesto in g._elements:
		if str((puesto as TableElement).pack["id"]) != "vinyls":
			todos_marcados = false
	_check("y no compra ninguno que no este marcado", todos_marcados)
	Game.set_auto_buy(false)
	Game.set_auto_buy_wanted("vinyls", false)
	Game.set_auto_buy_wanted("vinyls3", false)
	await _empty_table(g)

	# --- tienda con dinero de sobra: compra y herramientas ---
	Game.money = 100000000
	g._open_shop()
	await get_tree().process_frame
	var shop2 = g._shop
	shop2._on_item(0)
	_check("comprar item sube el nivel", Game.item_level(0) == 1)
	_check("el dano sube", Game.damage_per_hit() > LootDB.BASE_DAMAGE)
	# Y el siguiente nivel cuesta mas y se cobra: los seis de estadisticas siguen
	# siendo una escalera. Lo que no se repite es la compra de las piezas de las
	# automatizaciones, que va en su propio check mas abajo.
	var money_item: int = Game.money
	var cost2 := Game.item_cost(0)
	# LAS TIJERAS (item 0) no siguen la escalera general: las tres primeras
	# mejoras suben poco (x1,3) y solo a partir de la cuarta el precio se
	# dispara. El check de arriba ("el dano sube") ya miro que el nivel subia;
	# aqui se mira la ESCALERA, que es la parte que se pidio.
	var base_ti: int = int(LootDB.item_by_id("tijeras")["base_cost"])
	_check("la segunda mejora de las Tijeras cuesta mas que la primera, pero poco",
			cost2 > base_ti and cost2 < int(round(float(base_ti) * 1.5)))
	shop2._on_item(0)
	_check("y se cobra", Game.item_level(0) == 2 and Game.money == money_item - cost2)
	# Y en cuanto se pasa de las tres primeras el precio si se dispara: es la otra
	# mitad de la regla, y sin ella el item seria barato toda la partida. Con el
	# nivel 3 (tres compras) el siguiente nivel ya es la cuarta mejora, que es la
	# primera cara.
	Game.money = 100000000
	shop2._on_item(0)
	var cost5 := Game.item_cost(0)
	_check("a partir de la cuarta el precio de las Tijeras se dispara",
		Game.item_level(0) == 3 and cost5 > cost2 * 2)
	var money_paid: int = Game.money
	g._buy_pack("electronics")
	await _wait(1.0)
	_check("se puede comprar un paquete caro", g.table_count() == 1)
	_check("un sobre de pago si cobra",
		Game.money == money_paid - int(LootDB.pack_by_id("electronics")["price"]))

	# Y se compra DESDE LA PROPIA FICHA, que es para lo que esta: con los numeros
	# delante (lo que tienes y lo que tendras) y a un clic. Lo que hace la ficha es
	# PEDIR la compra; el que cobra es la tienda, asi que tiene que costar y avisar
	# igual que comprando desde la caja.
	var capas2: int = _main._overlay_host.get_child_count()
	shop2._open_card(1)
	await get_tree().process_frame
	var ficha2 = shop2._card
	_check("la ficha se abre tambien con dinero de sobra", ficha2 != null)
	if ficha2 != null:
		var nivel_antes: int = Game.item_level(1)
		var antes := _etiqueta(ficha2, "Ahora:")
		var money_ficha: int = Game.money
		var coste_ficha := Game.item_cost(1)
		var boton := _boton_de(ficha2, "Comprar")
		if boton != null:
			boton.pressed.emit()
		await get_tree().process_frame
		_check("comprar desde la ficha sube el nivel",
			Game.item_level(1) == nivel_antes + 1)
		_check("y cuesta lo mismo que comprar desde la caja",
			Game.money == money_ficha - coste_ficha)
		# Los numeros se repintan solos al subir el nivel (la ficha escucha
		# Game.items_changed): es lo que se le pide a una ficha de mejoras.
		var despues := _etiqueta(ficha2, "Ahora:")
		_check("y los numeros de la ficha cambian con el nivel",
			despues != "" and despues != antes
			and despues == "Ahora: " + LootDB.item_effect(1, Game.item_level(1)))
		_check("y sigue enseñando el del nivel siguiente",
			_etiqueta(ficha2, "Nivel %d:" % (Game.item_level(1) + 1))
			== "Nivel %d: " % (Game.item_level(1) + 1)
			+ LootDB.item_effect(1, Game.item_level(1) + 1))
	# Y NO SOLO UNA: la ficha de los DIEZ items, una por una. La captura
	# 04b solo puede enseñar una, y el fallo que se escapa con una sola es justo el
	# que no se ve: una ficha que enseña el nombre o el numero de OTRO item (los
	# cuatro sitios donde se lee el indice se cruzan con facilidad), o una
	# descripcion larga que se sale de la columna de texto.
	# La ficha del Trebol de arriba sigue abierta: hay que cerrarla, o _open_card()
	# no abre la siguiente y el bucle leeria la del Trebol en vez de la de cada item.
	shop2._close_card()
	await get_tree().process_frame
	var malas_fichas: Array = []
	for i in LootDB.item_count():
		shop2._open_card(i)
		await get_tree().process_frame
		var ficha_i = shop2._card
		if ficha_i == null:
			malas_fichas.append("item %d: no abre" % (i + 1))
			continue
		var item_i: Dictionary = LootDB.item_at(i)
		if not _dice(ficha_i, str(item_i["name"])):
			malas_fichas.append("item %d: no lleva su nombre (%s)"
					% [i + 1, str(item_i["name"])])
		var suyo := "Ahora: " + LootDB.item_effect(i, Game.item_level(i))
		if _etiqueta(ficha_i, "Ahora:") != suyo:
			malas_fichas.append("item %d: el numero de AHORA no es el suyo (dice \"%s\" y son \"%s\")"
					% [i + 1, _etiqueta(ficha_i, "Ahora:"), suyo])
		for linea in UIKit.wrap(str(item_i["detail"]), ItemCard.COL_W, 21):
			if not _dice(ficha_i, str(linea)):
				malas_fichas.append("item %d: le falta la linea \"%s\""
						% [i + 1, str(linea)])
		for f in _fuera(ficha_i, PANEL):
			malas_fichas.append("item %d: se sale del panel %s" % [i + 1, str(f)])
		# Y el texto no encima del DIBUJO, que es el fallo que se colo aqui: la
		# descripcion larga se dibujaba sobre el objeto.
		_check_sin_pisar_dibujos("la ficha del item %d no dibuja el texto encima del objeto"
				% (i + 1), ficha_i)
		shop2._close_card()
		await get_tree().process_frame
	_check("las diez fichas son de su item, con su nombre, su descripcion y su numero",
		malas_fichas.is_empty())
	for f in malas_fichas:
		print("         ficha: ", f)

	# Y la ficha NO deja rastro al cerrarse: la capa de encima vuelve a tener
	# exactamente los mismos hijos que antes de abrirla.
	shop2._open_card(0)
	await get_tree().process_frame
	shop2._close_card()
	await get_tree().process_frame
	_check("y al cerrarla no se queda colgada encima de la mesa",
		_main._overlay_host.get_child_count() == capas2)
	shop2._close()
	await get_tree().process_frame
	_check("la tienda se cierra", g._shop == null)

	# --- numeros extremos ---
	# Todo lo anterior se mide con la partida recien empezada: dinero de tres
	# cifras y items sin comprar. El sitio donde algo se desborda de verdad es
	# aqui, con nueve digitos y la tienda casi entera comprada.
	Game.money = 99999999
	g._open_shop()
	await get_tree().process_frame
	var shop3 = g._shop
	# Se compran todos menos el ULTIMO (LOS GUANTES), que se queda un nivel por
	# debajo de su tope a proposito: es el item con el precio mas largo de la
	# tienda, y con todas compradas no quedaria ni una chapa de precio que medir.
	var ultimo := LootDB.item_count() - 1
	for i in LootDB.item_count():
		while Game.item_level(i) < _nivel_buscado(i, ultimo):
			shop3._on_item(i)
	shop3.refresh()
	await get_tree().process_frame
	for i in shop3._item_cells.size():
		var tope := Game.item_max_level(i)
		var cerrado: bool = Game.item_level(i) >= tope
		var rotulo: Label = shop3._item_cells[i]["owned"]
		_check("el item %d llega al nivel buscado" % (i + 1),
				Game.item_level(i) == _nivel_buscado(i, ultimo))
		_check("el item %d ya no se puede pagar solo si esta al tope" % (i + 1),
				(Game.item_cost(i) < 0) == cerrado)
		_check("la tienda escribe %s en el item %d" % [
				"Comprado" if tope <= 1 else "Al tope", i + 1],
				rotulo.visible == cerrado
				and (not cerrado or rotulo.text == ("Comprado" if tope <= 1 else "Al tope")))
		_check("el item %d lleva chapa de precio solo si le queda algo" % (i + 1),
				(shop3._item_cells[i]["tag_node"] as TextureRect).visible == not cerrado)
		# Los puntos de nivel: ninguno en el PC ni en los Pinchos (no hay niveles
		# que marcar) y los ocho en los que suben de nivel.
		_check("el item %d lleva puntos de nivel solo si sube de nivel" % (i + 1),
				(shop3._item_cells[i]["pips"] as Array).size() == (0 if tope <= 1 else tope))
		# Y donde irian esos puntos, en el PC y en los Pinchos va el rotulo que
		# DICE que se compran una sola vez: sin el, la fila solo se distinguia por
		# lo que no tenia, y eso no se lee.
		_check("el item %d dice COMPRA UNICA solo si es de una sola compra" % (i + 1),
				(shop3._item_cells[i]["once"] != null) == (tope <= 1))
		_check_dentro_de("el precio del item %d cabe en la chapa" % (i + 1),
				shop3._item_cells[i]["cost"], shop3._item_cells[i]["tag_node"])
	for i in g._pack_cells.size():
		_check_dentro_de("el precio del sobre %d cabe en la chapa" % (i + 1),
				g._pack_cells[i]["price"], g._pack_cells[i]["tag_node"])
	# Y cabe en la BANDA BLANCA, que es otra cosa que caber en el hueco del sprite:
	# la cinta solo pinta una franja en medio (ver PACK_TAG_INK) y con la chapa
	# baja el precio se salia por arriba y por abajo, o sea que el numero se leia
	# ENCIMA de la cinta en vez de dentro. Se le deja 4 px de aire, que es lo que
	# ocupa de mas el contorno del numero por debajo.
	var banda_alto: float = g.PACK_TAG_SIZE.y * g.PACK_TAG_INK
	for i in g._pack_cells.size():
		var precio: Control = g._pack_cells[i]["price"]
		if not is_instance_valid(precio) or not precio.visible:
			continue
		var chapa: TextureRect = g._pack_cells[i]["tag_node"]
		var banda := Rect2(
				chapa.position + Vector2(0.0, (g.PACK_TAG_SIZE.y - banda_alto) * 0.5),
				Vector2(g.PACK_TAG_SIZE.x, banda_alto))
		_check("y el precio del sobre %d cabe en la BANDA blanca, no solo en el hueco" % (i + 1),
				banda.grow(-4.0).encloses(precio.get_rect()))
	# La fila del item comprado tiene que caber igual que las demas: cambia el
	# precio por el rotulo de COMPRADO, y el rotulo es mas ancho que la chapa.
	_check_cabe("la tienda con 99.999.999 no saca texto del panel", shop3, PANEL_TIENDA)
	_check_sin_encimarse("la tienda llena no pone texto encima de una chapa", shop3)
	# El contador de arriba es lo primero que se llena: son nueve digitos y el
	# rotulo de la mesa esta justo a la derecha.
	_check("el dinero no pisa el rotulo de la mesa",
			g._money.get_global_rect().end.x
			< g._table_label.get_global_rect().position.x - 8.0)

	# La ficha de un item que ya no se puede subir mas: donde estaria el boton dice
	# AL TOPE, y no hay ni chapa de precio ni nada que pulsar. Y el numero de AHORA
	# sigue estando, que es lo que se ha comprado.
	shop3._open_card(1)
	await get_tree().process_frame
	var ficha3 = shop3._card
	_check("la ficha de un item al tope lo dice y no trae boton",
		ficha3 != null and _dice(ficha3, "Al tope")
		and _boton_de(ficha3, "Comprar") == null
		and ficha3.find_child("Tag", true, false) == null)
	_check("y sigue enseñando el numero que tiene",
		ficha3 != null and _etiqueta(ficha3, "Ahora:")
		== "Ahora: " + LootDB.item_effect(1, Game.item_level(1)))
	_check_cabe("la ficha al tope no saca texto del panel", ficha3, PANEL)
	shop3._close_card()
	await get_tree().process_frame
	shop3._open_card(LootDB.item_index("pc"))
	await get_tree().process_frame
	_check("la ficha del PC comprado dice COMPRADO",
		shop3._card != null and _dice(shop3._card, "Comprado"))
	shop3._close_card()
	await get_tree().process_frame
	shop3._close()
	await get_tree().process_frame

	# --- el armario: exponer, huecos y bonus ---
	# El armario es un TRATO con vuelta atras: el objeto sale del inventario (deja
	# de poder venderse), entra en una vitrina y da el bonus de SU tipo. Aqui se
	# comprueba el trato entero, que es lo que no se ve en una captura: lo que
	# sale de un sitio, lo que entra en el otro, lo que sube el stat y que los
	# huecos son los del nivel comprado.
	Game.money = 100000000
	Game.inventory.clear()
	Game.locker.clear()
	Game.items[LootDB.item_index("armario")] = 2
	var rng_arm := RandomNumberGenerator.new()
	var carta10 := LootDB.roll_item(rng_arm, "cards")
	carta10["grade"] = LootDB.GRADE_MAX
	carta10["value"] = LootDB.final_value(carta10, LootDB.GRADE_MAX)
	carta10["art"] = LootDB.art_for(carta10, LootDB.GRADE_MAX)
	Game.store(carta10)
	# DOS objetos mas, para poder llenar los dos huecos y comprobar que el tercero
	# NO entra: los huecos son la unica razon de subir el armario de nivel.
	for i in 2:
		var extra := LootDB.roll_item(rng_arm, "vinyls")
		extra["grade"] = LootDB.PSA_MIN
		extra["value"] = LootDB.final_value(extra, LootDB.PSA_MIN)
		extra["art"] = LootDB.art_for(extra, LootDB.PSA_MIN)
		Game.store(extra)
	_check("el armario empieza con los huecos que dice su nivel", Game.locker_slots() == 2)
	g._open_locker()
	await get_tree().process_frame
	var arm = g._locker
	_check("el boton del armario abre su panel", arm != null)
	if arm != null:
		_check("y trae los %d huecos del inventario" % Game.INVENTORY_SLOTS,
			arm._inv_cells.size() == Game.INVENTORY_SLOTS)
		_check("y los ocho marcos del tope del armario",
			arm._locker_cells.size() == LootDB.LOCKER_SLOTS_MAX)
		var dano_antes: float = Game.damage_per_hit()
		var inv_antes: int = Game.inventory.size()
		# Exponer es pulsar el objeto en la rejilla de la izquierda.
		arm._inv_cells[0]["button"].pressed.emit()
		await get_tree().process_frame
		_check("exponer saca el objeto del inventario",
			Game.inventory.size() == inv_antes - 1)
		_check("y lo mete en el armario", Game.locker.size() == 1)
		# La nota PSA manda en el bonus: la 10 da al menos el tope de LootDB (mas con
		# rareza o escalon, ver LootDB.bonus_for) y la 1 el minimo.
		var bonus_carta: float = LootDB.bonus_for(Game.locker[0])
		_check("una carta de nota 10 da el tope del bonus",
			is_equal_approx(Game.kind_bonus("cards"), bonus_carta)
			and bonus_carta >= LootDB.KIND_BONUS_MAX - 0.0001)
		_check("y la misma carta con nota 1 daria el minimo",
			is_equal_approx(LootDB.bonus_for({"kind": "cards", "grade": 1}),
				LootDB.KIND_BONUS_MIN))
		_check("y el dano del golpe sube con ella",
			is_equal_approx(Game.damage_per_hit(),
				dano_antes * (1.0 + bonus_carta)))
		# Cada tipo va a lo suyo y no todo al dano: son cuatro stats distintos.
		_check("las zapatillas dan velocidad",
			str(LootDB.kind_row("sneakers")["stat"]) == "Velocidad")
		_check("los vinilos dan dinero",
			str(LootDB.kind_row("vinyls")["stat"]) == "Dinero")
		_check("la electronica da rebirth",
			str(LootDB.kind_row("electronics")["stat"]) == "Rebirth")
		# Los huecos son los del nivel: con dos, el tercero no entra y el objeto se
		# queda donde estaba (no se pierde por pulsar).
		arm._inv_cells[0]["button"].pressed.emit()
		await get_tree().process_frame
		_check("con los dos huecos llenos cabe un segundo objeto", Game.locker.size() == 2)
		arm._inv_cells[0]["button"].pressed.emit()
		await get_tree().process_frame
		_check("y el tercero ya no entra",
			Game.locker.size() == 2 and Game.inventory.size() == 1)
		# La vitrina de la pantalla de partida enseña lo que hay expuesto.
		_check("la vitrina de la partida enseña el objeto expuesto",
			g._locker_slots[0]["holder"].get_child_count() > 1)
		_check("y su rotulo cuenta los huecos",
			g._locker_label.text == "Armario: %d/%d expuestos" % [Game.locker_size(),
				Game.locker_slots()])
		# Devolverlo lo saca de la vitrina: exponer no puede ser sin vuelta atras.
		arm._locker_cells[0]["button"].pressed.emit()
		await get_tree().process_frame
		_check("pulsar un objeto expuesto lo devuelve al inventario",
			Game.locker.size() == 1 and Game.inventory.size() == 2)

		# --- VENDER UNO: el clic derecho ---
		# VENDER TODO es todo o nada. El inventario es donde se guarda lo que
		# todavia no se ha decidido (se vende el barato y se expone el bueno), asi
		# que el clic derecho vende el objeto de ESE hueco y solo ese. Se monta un
		# inventario de dos objetos CONOCIDOS y distintos, para poder decir cual de
		# los dos se ha ido.
		Game.inventory.clear()
		var rico := LootDB.roll_item(rng_arm, "cards")
		rico["grade"] = LootDB.GRADE_MAX
		rico["value"] = LootDB.final_value(rico, LootDB.GRADE_MAX)
		rico["art"] = LootDB.art_for(rico, LootDB.GRADE_MAX)
		var barato := LootDB.roll_item(rng_arm, "vinyls")
		barato["grade"] = LootDB.PSA_MIN
		barato["value"] = LootDB.final_value(barato, LootDB.PSA_MIN)
		barato["art"] = LootDB.art_for(barato, LootDB.PSA_MIN)
		Game.store(rico)
		Game.store(barato)
		await get_tree().process_frame
		_check("la rejilla del inventario trae los dos objetos",
			Game.inventory.size() == 2)
		var plata_uno: int = Game.money
		arm._sell_one(0)
		await get_tree().process_frame
		_check("vender uno saca UN objeto del inventario", Game.inventory.size() == 1)
		_check("y se lleva el de ese hueco, no otro",
			str(Game.inventory[0].get("name", "")) == str(barato.get("name", "")))
		# Paga el MISMO valor que el hueco estaba enseñando: la casilla no puede
		# decir una cifra y cobrar otra.
		_check("y paga el valor que enseñaba el hueco",
			Game.money == plata_uno + int(rico["value"]))
		_check("sin tocar lo expuesto en el armario", Game.locker.size() == 1)
		# Un hueco vacio no cobra: vender fuera de la rejilla no hace nada.
		var plata_dos: int = Game.money
		arm._sell_one(Game.inventory.size())
		_check("vender un hueco vacio no cobra nada", Game.money == plata_dos)
		# Y el gesto hay que PODER DESCUBRIRLO: en la casilla no se ve, asi que
		# esta en la leyenda de la columna y en el tooltip de cada hueco.
		_check("la columna trae la leyenda de los dos gestos",
			_dice(arm, "Clic: exponer · Clic derecho: vender"))
		_check("y el tooltip del hueco dice por cuanto se vende",
			arm._inv_cells[0]["button"].tooltip_text.contains("clic derecho: vender por "))
		Game.inventory.clear()
		await get_tree().process_frame

		# Panel de carton (como el de mascotas): la cabecera va por encima del
		# interior del panel oscuro, asi que se mide contra la pantalla.
		_check_cabe("el panel del armario no saca texto de la pantalla", arm, PANTALLA)
		_check_sin_encimarse("el panel del armario no pone texto encima de una chapa", arm)
		_check_sin_pisar_dibujos("el panel del armario no dibuja el texto encima de un objeto", arm)
		g._close_locker()
		await get_tree().process_frame
	_check("y el panel del armario se cierra", g._locker == null)
	_check("la tira de la vitrina trae los ocho huecos del tope",
		g._locker_slots.size() == LootDB.LOCKER_SLOTS_MAX)
	# El inventario de la pantalla de partida se ha quitado a proposito: vive en el
	# panel del armario, que es donde se decide que se expone y que se vende.
	_check("el inventario ya no vive en la pantalla de partida",
		not g.has_method("_refresh_inventory") and Game.INVENTORY_SLOTS == 50)

	# --- el armario con objetos de la TIRADA DE VERDAD ---
	# Lo de arriba expone objetos armados a mano (roll_item + nota forzada), que es
	# como se comprueban las formulas. Pero lo que le llega al jugador sale de
	# roll_pack(), que arma un diccionario NUEVO con los campos que usa la
	# interfaz: ahi se quedo fuera "kind", kind_of() cayo en su valor por defecto
	# ("cards") y todos los objetos expuestos subian el DANO. Ningun check lo
	# cazaba porque todos miraban la formula, no la tirada que la alimenta.
	var rng_tipo := RandomNumberGenerator.new()
	for paquete in LootDB.kind_ids():
		_check("la tirada de %s viaja con su tipo" % paquete,
			LootDB.kind_of(LootDB.roll_pack(rng_tipo, str(paquete))) == str(paquete))

	# Y CADA TIPO MUEVE SU STAT Y SOLO EL SUYO. Es lo que el jugador ve al exponer
	# una zapatilla y luego un vinilo: si los dos suben el dano, el armario no
	# tiene nada que decidir.
	Game.inventory.clear()
	Game.locker.clear()
	var dano_base: float = Game.damage_per_hit()
	Game.store(LootDB.roll_pack(rng_tipo, "sneakers"))
	# Sin el tope (Gameplay.MIN_CHARGE), que aqui ya puede estar alcanzado: por
	# encima la velocidad se vuelve dano, y eso es el tope, no la zapatilla.
	var carga_base: float = Game.raw_charge_time()
	var dano_sin_sobra: float = Game.damage_per_hit() / Game.speed_overflow()
	Game.locker_put(0)
	_check("una zapatilla expuesta acelera la carga", Game.raw_charge_time() < carga_base)
	_check("y no toca el dano", is_equal_approx(Game.damage_per_hit() / Game.speed_overflow(),
		dano_sin_sobra))
	Game.inventory.clear()
	Game.locker.clear()
	Game.store(LootDB.roll_pack(rng_tipo, "vinyls"))
	var valor_base: float = Game.value_multiplier()
	Game.locker_put(0)
	_check("un vinilo expuesto sube el valor de lo que se vende",
		Game.value_multiplier() > valor_base)
	_check("y tampoco toca el dano", is_equal_approx(Game.damage_per_hit(), dano_base))
	Game.inventory.clear()
	Game.locker.clear()

	# --- guardado ---
	Game.save_game()
	_check("el fichero de guardado existe", FileAccess.file_exists(Game.save_path))

	# --- rebirth: la hucha ---
	# UNA SOLA CUENTA: EL CONTADOR. Tanto el REQUISITO para poder reiniciar como LAS
	# MONEDAS que da se miran sobre el dinero que hay EN ESE MOMENTO (ver
	# Game.can_rebirth y Game.pending_rebirth_coins), asi que guardarlo adelanta el
	# reinicio Y sube el premio, y gastarlo aleja las dos cosas. Antes eran dos
	# numeros de sitios distintos -lo ganado para el requisito, el contador para el
	# premio- y esa es justo la confusion que se quito: se pedia un requisito que no
	# era el dinero que el jugador tenia delante.
	#
	# LA CHAPA VIVE EN LA BARRA DE LA PARTIDA, al lado de la tienda, y el menu ya no
	# sabe nada de ella: el rebirth se hace JUGANDO, no se mira antes de empezar.
	# Se comprueba por los dos lados.
	Game.inventory.clear()
	Game.locker.clear()
	for i in Game.items.size():
		Game.items[i] = 0
	Game.album = {}  # un PSA 10 de antes completaria PERFECCION (+10 % de rebirth)
	Game.rebirth_coins = 0
	Game.money = Game.START_MONEY
	Game.rebirth_count = 0
	_check("el PRIMER rebirth paga como poco %d monedas" % Game.FIRST_REBIRTH_COINS,
		Game.pending_rebirth_coins() == Game.FIRST_REBIRTH_COINS)
	# El resto de esta parte mide la cuenta normal (de la segunda vez en adelante).
	Game.rebirth_count = 1
	_check("con el contador vacio el rebirth da la moneda minima",
		Game.pending_rebirth_coins() == 1)
	# LO GANADO NO CUENTA: se puede haber ganado la partida entera y no llegar ni al
	# requisito ni a mas monedas si el dinero no esta en el contador. Es el check que
	# distingue las dos formas de contar, y el que se romperia volviendo a mirar
	# lifetime_earned.
	Game.lifetime_earned = LootDB.REBIRTH_REQUIRE * 100
	_check("y lo ganado no da monedas ni deja reiniciar si no esta en el contador",
		not Game.can_rebirth() and Game.pending_rebirth_coins() == 1)
	Game.money = LootDB.REBIRTH_REQUIRE - 1
	_check("con el contador a una unidad del requisito todavia no se puede",
		not Game.can_rebirth() and Game.rebirth_missing() == 1)
	Game.money = LootDB.REBIRTH_REQUIRE
	_check("con el requisito en el contador ya se puede reiniciar",
		Game.can_rebirth() and Game.rebirth_missing() == 0
		and Game.pending_rebirth_coins() == int(LootDB.REBIRTH_COIN_SCALE))
	# Las monedas van con la RAIZ CUARTA del contador medido en requisitos, por
	# REBIRTH_COIN_SCALE: 16 requisitos dan el doble que 1 y 256 el cuadruple (ver
	# LootDB.rebirth_coins_for).
	var escala := int(LootDB.REBIRTH_COIN_SCALE)
	Game.money = LootDB.REBIRTH_REQUIRE * 16
	_check("dieciseis requisitos en el contador dan el doble de monedas (%d)" % (2 * escala),
		Game.pending_rebirth_coins() == 2 * escala)
	Game.money = LootDB.REBIRTH_REQUIRE * 256 + LootDB.REBIRTH_REQUIRE / 2
	_check("y doscientos cincuenta y seis dan el cuadruple (raiz cuarta, no una por cada tanto)",
		Game.pending_rebirth_coins() == 4 * escala)
	_check("y sin armario el multiplicador del rebirth es 1",
		is_equal_approx(Game.rebirth_multiplier(), 1.0))
	# La ELECTRONICA expuesta es lo unico que sube el premio del rebirth: por eso
	# el tipo de cada objeto importa y no todos dan lo mismo.
	var chip := LootDB.roll_item(RandomNumberGenerator.new(), "electronics")
	chip["grade"] = LootDB.GRADE_MAX
	Game.locker.append(chip)
	_check("la electronica expuesta sube el multiplicador del rebirth",
		Game.rebirth_multiplier() > 1.0
		and is_equal_approx(Game.rebirth_multiplier(), 1.0 + LootDB.bonus_for(chip)))
	Game.money = LootDB.REBIRTH_REQUIRE * 1000
	_check("y con mil requisitos en el contador da mas monedas que sin ella (10)",
		Game.pending_rebirth_coins() > 10
		and Game.pending_rebirth_coins()
			== LootDB.rebirth_coins_for(Game.money, Game.rebirth_multiplier()))
	# La chapa de la barra: abre el panel de la hucha, y lo abre TAMBIEN cuando la
	# partida todavia no da para reiniciarla (entonces el panel es el que dice
	# cuanto falta, que es lo unico util). El estado se pone a mano porque asignar
	# el dinero no emite nada: en el juego lo mueven add_money y spend.
	Game.rebirth_coins = 0
	Game.money = 0
	g._refresh_rebirth()
	await get_tree().process_frame
	_check("la chapa del rebirth esta en la barra de la partida",
		g._rebirth_btn != null)
	_check("y sale apagada cuando la partida no da para reiniciarla",
		g._rebirth_btn.modulate != Color.WHITE and not Game.can_rebirth())
	g._rebirth_btn.pressed.emit()
	await get_tree().process_frame
	var hucha = g._rebirth
	_check("el clic abre el panel aunque no se pueda reiniciar", hucha != null)
	if hucha != null:
		# ESTA ES LA CARA QUE SE VE CASI SIEMPRE: el panel SIN poder reiniciar
		# todavia, con la linea de lo que falta. Y es el estado en el que hay que
		# medirlo, porque en el otro esa linea esta VACIA.
		#
		# El check de encuadre de mas abajo se hacia solo con el requisito
		# cumplido, o sea con `_missing.text == ""`: una etiqueta sin texto mide 0
		# de ancho, asi que _check_cabe() la saltaba sin decir nada. Y esa es justo
		# la linea mas larga de la pantalla (47 caracteres) y la unica que cruza el
		# panel de lado a lado: abierta de verdad se dibujaba 114 px FUERA del marco
		# por la derecha, centrada en la columna de los numeros en vez de con el
		# panel. Un check de encuadre tiene que correr en el estado que el jugador
		# va a ver, no en el que le deja el test.
		_check("el panel dice lo que falta cuando no se puede reiniciar",
			hucha._missing.text.begins_with("Te faltan"))
		# Y LO QUE FALTA ES DEL DINERO QUE TIENES, no de lo ganado en la partida:
		# el requisito compara con el contador (ver LootDB.REBIRTH_REQUIRE), asi
		# que la nota que lo explica tiene que hablar de lo que hay ahora. Estuvo
		# diciendo "DE LO GANADO EN LA PARTIDA", que es otra regla y descoloca al
		# que mira el numero que tiene delante en la barra.
		_check("y la nota dice que es del dinero que tienes ahora",
			hucha._missing_note.text.contains("tengas ahora")
				and not hucha._missing_note.text.contains("ganado"))
		# LA MONEDA DE REBIRTH ES EL CERDO DORADO. Se pide el dibujo de la hucha y
		# que NO este el de la moneda del dinero: la unidad del premio y la moneda de
		# los precios eran el mismo PNG, y por eso el rebirth se leia como calderilla.
		_check("la moneda del premio es el cerdo dorado, no la moneda del dinero",
			_usa_sprite(hucha, "currency_piggy")
				and not _usa_sprite(hucha, "currency_coin"))
		_check("y esa linea cabe en el marco del panel",
			PANEL.encloses(_visible(hucha._missing, true)))
		_check_cabe("el panel del rebirth no saca texto del panel ni sin el requisito",
			hucha, PANEL)
		hucha._close()
		await get_tree().process_frame
	_check("y el cerrar quita el panel", g._rebirth == null)

	# Y con el dinero del contador, la chapa se enciende y el panel enseña lo que te
	# llevarias.
	Game.money = LootDB.REBIRTH_REQUIRE * 3
	g._refresh_rebirth()
	_check("con el dinero del contador la chapa se enciende",
		g._rebirth_btn.modulate == Color.WHITE)
	g._rebirth_btn.pressed.emit()
	await get_tree().process_frame
	hucha = g._rebirth
	_check("y vuelve a abrir el panel de la hucha", hucha != null)
	if hucha != null:
		var premio: int = Game.pending_rebirth_coins()
		_check("el panel enseña las monedas que va a dar",
			hucha._coins.get_text() == PixelNumber.format(premio))
		_check_cabe("el panel del rebirth no saca texto del panel", hucha, PANEL)
		_check_sin_encimarse("el panel del rebirth no pone texto encima de una chapa", hucha,
			_franja_barra(hucha))
		_check_sin_pisar_dibujos("el panel del rebirth no dibuja el texto encima de la hucha",
			hucha, _franja_barra(hucha))
		var coins_antes: int = Game.rebirth_coins
		hucha._go.pressed.emit()
		await get_tree().process_frame
		_check("el rebirth da las monedas que prometia",
			Game.rebirth_coins == coins_antes + premio)
		_check("y el contador de la barra se repinta con las nuevas",
			g._rebirth_count.get_text() == PixelNumber.format(Game.rebirth_coins))
		_check("y la partida vuelve a empezar de cero",
			Game.money == Game.START_MONEY and Game.locker.is_empty()
			and Game.inventory.is_empty() and Game.item_level(0) == 0)
		_check("y el panel se cierra solo", g._rebirth == null)
	# --- el arbol de mejoras: las monedas se GASTAN ---
	#
	# LAS MONEDAS YA NO DAN NADA SOLAS. Antes cada una sumaba un 5 % al valor de
	# todo lo que vendias, para siempre, y el rebirth se acumulaba sin que hubiera
	# nada que decidir. Ahora son una moneda de verdad: se cambian por una mejora
	# del arbol (SkillTree) y hasta que se compra no dan nada. Este es el check que
	# vigila justo eso.
	for i in Game.items.size():
		Game.items[i] = 0
	Game.locker.clear()
	Game.inventory.clear()
	Game.skills = {}
	# El album sobrevive al rebirth y lo de antes lo ha ido llenando: sus bonus
	# se colarian en los multiplicadores que se miden aqui.
	Game.album = {}
	Game.rebirth_coins = 40
	_check("las monedas de rebirth ya no dan dinero por si solas",
		is_equal_approx(Game.value_multiplier(), 1.0)
		and is_equal_approx(Game.damage_multiplier(), 1.0)
		and is_equal_approx(Game.charge_multiplier(), 1.0)
		and Game.locker_slots() == 0 and is_equal_approx(Game.spike_dps(), 0.0))

	# La forma del arbol: UNA mejora en el centro y CUATRO caminos DIAGONALES,
	# uno por cada lado, enchufados al centro.
	# Dieciseis: el centro, cuatro caminos de los que tres siguen dos nodos mas
	# (dano, velocidad y Pinchos) y cinco INTERRUPTORES de calidad de vida en la
	# rama de abajo.
	# Treinta y nueve con el MERCADO NEGRO (detras de LEYENDA).
	_check("el arbol trae treinta y nueve mejoras", SkillTree.node_count() == 39)
	# LOS TRES CAMINOS QUE SIGUEN: cada anillo esta en SU diagonal (2 x SEP y
	# 3 x SEP) y cuelga del nodo de antes, asi que un camino se compra de arriba
	# abajo y no se puede empezar por el fondo.
	var cadenas_ok := true
	var cadenas_precio := true
	for par in [["damage", "damage_2", "damage_3"], ["speed", "speed_2", "speed_3"],
			["spikes", "spikes_2", "spikes_3"]]:
		for k in range(1, par.size()):
			var id_hijo := str(par[k])
			var id_padre := str(par[k - 1])
			var pos_hijo: Vector2 = SkillTree.node_by_id(id_hijo)["pos"]
			var pos_padre: Vector2 = SkillTree.node_by_id(id_padre)["pos"]
			if SkillTree.req_of(id_hijo) != id_padre \
					or pos_hijo != SkillTree.node_by_id(str(par[0]))["pos"] * float(k + 1) \
					or float(SkillTree.node_by_id(id_hijo)["value"]) \
						<= float(SkillTree.node_by_id(id_padre)["value"]):
				cadenas_ok = false
			if Game.skill_cost(id_hijo) != (SkillTree.COST_BRANCH2 if k == 1
					else SkillTree.COST_BRANCH3):
				cadenas_precio = false
	_check("y dano, velocidad y pinchos siguen dos nodos mas por su diagonal",
		cadenas_ok)
	_check("y cada anillo cuesta mas que el de antes, igual en los tres caminos",
		cadenas_precio and SkillTree.COST_BRANCH < SkillTree.COST_BRANCH2
		and SkillTree.COST_BRANCH2 < SkillTree.COST_BRANCH3)
	var diagonales := 0
	var cuelgan_del_centro := 0
	var interruptores: Array = []
	var habilidades: Array = []
	for id in SkillTree.ids():
		# LEYENDA corona el arbol (pide todo), no es de ninguna rama.
		if str(id) == "money" or str(id) == SkillTree.LEGEND:
			continue
		# Las habilidades son interruptores tambien, pero van en su propia rama
		# (hacia arriba): se cuentan aparte.
		if not Gameplay.ability(str(id)).is_empty():
			habilidades.append(str(id))
			continue
		# TORMENTA DORADA alarga una habilidad: va en su rama, se mira aparte.
		if str(id) == SkillTree.RAIN_PLUS:
			continue
		if SkillTree.is_qol(str(id)):
			interruptores.append(str(id))
			continue
		var pos: Vector2 = SkillTree.node_by_id(str(id))["pos"]
		if absf(pos.x) == absf(SkillTree.SEP.x) and absf(pos.y) == absf(SkillTree.SEP.y):
			diagonales += 1
		if SkillTree.req_of(str(id)) == "money" and pos.y != 0.0:
			cuelgan_del_centro += 1
	_check("y los cuatro caminos van en diagonal, uno en cada lado", diagonales == 4)
	_check("y los cuatro salen de la mejora del centro", cuelgan_del_centro == 4)
	# LAS DOS RAMAS DE LOS LADOS (punteria y eventos): en horizontal, cada una
	# cuelga de la de antes y va de la mas barata a la mas cara.
	var lados_ok := true
	for rama in [["combo", "streak", "sweet"], ["happy", "vip", "boss", "golden"]]:
		for k in rama.size():
			var n_lado := SkillTree.node_by_id(str(rama[k]))
			if n_lado.is_empty() or float(n_lado["pos"].y) != 0.0 \
					or SkillTree.req_of(str(rama[k])) != ("money" if k == 0 else str(rama[k - 1])) \
					or (k > 0 and int(n_lado["cost"]) <= int(SkillTree.node_by_id(str(rama[k - 1]))["cost"])):
				lados_ok = false
	_check("y a los lados, punteria y eventos de barato a caro", lados_ok)
	# Y LO QUE HACEN: la racha pega mas y la zona dorada es mas ancha sin salirse
	# del tramo perfecto.
	var zona_ancha := Gameplay.sweet_zone(0.6)
	_check("la racha y la zona dorada del arbol suben de verdad",
		Gameplay.streak_mult(3, 0.5) > Gameplay.streak_mult(3)
		and zona_ancha.y - zona_ancha.x > Gameplay.SWEET_TO - Gameplay.SWEET_FROM
		and zona_ancha.x >= Gameplay.PERFECT_FROM and zona_ancha.y <= 1.0)
	# Con la carga en el tope la zona dorada dura SWEET_MIN_SECONDS (antes, 30 ms).
	var zona_tope := Gameplay.sweet_zone(0.0, Gameplay.MIN_CHARGE)
	var zona_lenta := Gameplay.sweet_zone(0.0, 1.65)
	_check("la zona dorada dura 80 ms como poco y no cambia con la carga lenta",
		is_equal_approx((zona_tope.y - zona_tope.x) * Gameplay.MIN_CHARGE, Gameplay.SWEET_MIN_SECONDS)
		and zona_tope.x >= Gameplay.PERFECT_FROM and zona_tope.y <= 1.0
		and is_equal_approx(zona_lenta.x, Gameplay.SWEET_FROM)
		and is_equal_approx(zona_lenta.y, Gameplay.SWEET_TO))
	# LA RAMA DE LA CALIDAD DE VIDA: seis interruptores (con el AUTO GUARDAR), todos por debajo del
	# centro y todos de UN NIVEL (pagar dos veces por tener los atajos no
	# significa nada). Sus ids son los que consulta el juego para saber si quitar
	# trabajo de encima, asi que si uno deja de existir, la mejora no hace nada y
	# no da ningun error: se mira aqui.
	_check("y debajo cuelgan siete interruptores de calidad de vida (%d)" % interruptores.size(),
		interruptores.size() == 7)
	# LA RAMA DE LAS HABILIDADES: las tres de Gameplay.ABILITIES, por ENCIMA del
	# centro, y el golpe cargado es la puerta de las otras dos.
	var hab_arriba := true
	for id in habilidades:
		if float(SkillTree.node_by_id(str(id))["pos"].y) >= 0.0:
			hab_arriba = false
	_check("y encima cuelgan las tres habilidades (%d)" % habilidades.size(),
		habilidades.size() == Gameplay.ABILITIES.size() and hab_arriba
		and SkillTree.req_of(Gameplay.ABIL_CHARGE) == "money"
		and SkillTree.req_of(Gameplay.ABIL_FRENZY) == Gameplay.ABIL_CHARGE
		and SkillTree.req_of(Gameplay.ABIL_RAIN) == Gameplay.ABIL_CHARGE)
	# TORMENTA DORADA: encima del centro, colgando de la GOLDEN RAIN, y alarga la
	# lluvia de verdad.
	var antes_rain := Game.rain_time()
	var skills_rain: Dictionary = Game.skills.duplicate()
	Game.skills[SkillTree.RAIN_PLUS] = 1
	var con_rain := Game.rain_time()
	Game.skills = skills_rain
	_check("TORMENTA DORADA alarga la golden rain %d s" % int(Gameplay.RAIN_EXTRA),
		float(SkillTree.node_by_id(SkillTree.RAIN_PLUS)["pos"].y) < 0.0
		and SkillTree.req_of(SkillTree.RAIN_PLUS) == Gameplay.ABIL_RAIN
		and is_equal_approx(con_rain - antes_rain, Gameplay.RAIN_EXTRA))
	var qol_abajo := true
	var qol_un_nivel := true
	var qol_precios: Array = []
	for id in interruptores:
		if float(SkillTree.node_by_id(str(id))["pos"].y) <= 0.0:
			qol_abajo = false
		if not is_equal_approx(float(SkillTree.levels_of(str(id))), 1.0):
			qol_un_nivel = false
		qol_precios.append(int(SkillTree.node_by_id(str(id))["cost"]))
	_check("y los siete van por debajo del centro", qol_abajo)
	_check("y cada uno se compra una sola vez", qol_un_nivel)
	# Los cinco ids tienen que ser los que usa el juego, no otros: un id mal
	# escrito en la tabla seria una mejora que se paga y no hace nada.
	_check("y son los interruptores que el juego consulta",
		interruptores.has(SkillTree.QOL_AUTOSTORE)
		and interruptores.has(SkillTree.QOL_CARRY)
		and interruptores.has(SkillTree.QOL_AUTO_TOOLS)
		and interruptores.has(SkillTree.QOL_AUTO_LUCK)
		and interruptores.has(SkillTree.QOL_AUTO_CRIT)
		and interruptores.has(SkillTree.QOL_LOCKER))
	# Y EL PRECIO: baratos y en subida. Un interruptor cuesta menos que un camino
	# (+20 %) porque quita trabajo, no potencia; y el armario, que es el que mas
	# quita, es el caro de la rama.
	_check("y la rama va de la mas barata a la mas cara",
		qol_precios.min() == SkillTree.COST_QOL_AUTOSTORE
		and qol_precios.max() == SkillTree.COST_FACTORY
		and Game.skill_cost(SkillTree.QOL_LOCKER) < SkillTree.COST_BRANCH * 2)
	# FABRICA ES EL FINAL DE SU RAMA, como MARTILLO, TURBO o ERIZO en las suyas:
	# el nodo mas bajo del arbol y colgando del ultimo de la compra automatica.
	var mas_bajo := true
	var y_fabrica := float(SkillTree.node_by_id(SkillTree.FACTORY)["pos"].y)
	for id_bajo in SkillTree.ids():
		if str(id_bajo) != SkillTree.FACTORY 				and float(SkillTree.node_by_id(str(id_bajo))["pos"].y) >= y_fabrica:
			mas_bajo = false
	_check("FABRICA es lo ultimo de la rama de abajo",
		mas_bajo and SkillTree.reqs_of(SkillTree.FACTORY).has(SkillTree.QOL_AUTO_CRIT))
	_check("la del centro da un 50 % mas de dinero y 25.000 al empezar",
		is_equal_approx(float(SkillTree.node_by_id("money")["value"]), 0.50)
		and is_equal_approx(SkillTree.node_bonus(SkillTree.node_by_id("money"), "start"),
			SkillTree.START_BONUS))
	_check("y los cuatro caminos cuestan lo mismo",
		Game.skill_cost("damage") == SkillTree.COST_BRANCH
		and Game.skill_cost("speed") == SkillTree.COST_BRANCH
		and Game.skill_cost("locker") == SkillTree.COST_BRANCH
		and Game.skill_cost("spikes") == SkillTree.COST_BRANCH)

	# CADA MEJORA TIENE SU TEXTO: una linea corta (la de la franja de abajo del
	# arbol) y una explicacion larga (el tooltip de la franja).
	var sin_texto: Array = []
	for id_arbol in SkillTree.ids():
		if SkillTree.desc_of(str(id_arbol)) == "" \
				or SkillTree.detail_of(str(id_arbol)) == "":
			sin_texto.append(str(id_arbol))
	# LA FUENTE DEL JUEGO ES DE MAPA DE BITS Y NO TIENE MINUSCULAS: una letra
	# minuscula no sale "en minuscula", sale un cuadro de basura. Y no lo ve
	# ninguno de los checks de encuadre, porque el texto CABE: se vio en la
	# captura de la ficha, con las cuatro lineas de explicacion ilegibles. Se mira
	# el TEXTO de los cinco nodos, y ademas lo que se dibuja en la ficha y en el
	# arbol, que es donde aparecen esas letras.
	var sin_glifo: Array = []
	for id_txt in SkillTree.ids():
		for texto in [SkillTree.desc_of(str(id_txt)), SkillTree.detail_of(str(id_txt)),
				SkillTree.effect_text(str(id_txt))]:
			if not _glifos_ok(str(texto), UIKit.font()):
				sin_glifo.append(str(texto))
	_check("el texto de las mejoras solo usa letras que tiene la fuente",
		sin_glifo.is_empty())
	for m in sin_glifo:
		print("         sin letra: ", m)
	# Y el signo del efecto se suma UNA vez: "+30 % DE DINERO", no "++30 %". Se
	# vio en la captura del arbol, escrito en los cinco nodos y sin romper nada.
	var con_doble: Array = []
	for id_efe in SkillTree.ids():
		if SkillTree.effect_text(str(id_efe)).begins_with("++"):
			con_doble.append(SkillTree.effect_text(str(id_efe)))
	_check("y el efecto lleva el signo una sola vez", con_doble.is_empty())
	_check("y cada mejora trae el texto de su ficha", sin_texto.is_empty())
	for t in sin_texto:
		print("         se sale de la ficha: ", t)

	# Y como se compra: primero el centro (una moneda), y los caminos no se abren
	# hasta tenerlo. Sin monedas no se compra nada.
	Game.rebirth_coins = 0
	_check("sin monedas no se compra el centro",
		not Game.can_buy_skill("money") and not Game.buy_skill("money")
		and not Game.skill_owned("money"))
	_check("y los caminos estan cerrados hasta comprar el centro",
		not Game.skill_unlocked("damage") and not Game.buy_skill("damage")
		and Game.skill_cost("damage") == SkillTree.COST_BRANCH)
	Game.rebirth_coins = 1
	_check("con una moneda se compra el centro", Game.buy_skill("money"))
	_check("y cuesta esa moneda", Game.rebirth_coins == 0)
	_check("y a partir de ahi todo vale un 50 % mas",
		is_equal_approx(Game.value_multiplier(), 1.50))

	# Los cuatro caminos, cada uno con lo suyo. Los Pinchos y el Armario son
	# piezas de la tienda y sin ellas no hay nada que medir (los Pinchos sin la
	# pieza pegan 0), asi que se compran antes de mirar los numeros.
	Game.items[LootDB.item_index("pinchos")] = 1
	Game.items[LootDB.item_index("armario")] = 2
	Game.rebirth_coins = SkillTree.COST_BRANCH * 4
	var dano_arbol0: float = Game.damage_per_hit()
	var carga_arbol0: float = Game.charge_time()
	var huecos_base: int = Game.locker_slots()
	var pinchos_base: float = Game.spike_dps()
	Game.buy_skill("damage")
	_check("el camino del dano da un 20 % mas de dano",
		is_equal_approx(Game.damage_multiplier(), 1.20)
		and is_equal_approx(Game.damage_per_hit(), dano_arbol0 * 1.20))
	Game.buy_skill("speed")
	_check("el de la velocidad, un 20 % mas de velocidad",
		is_equal_approx(Game.charge_multiplier(), 1.20)
		and is_equal_approx(Game.charge_time(), carga_arbol0 / 1.20))
	Game.buy_skill("locker")
	_check("el del armario, dos huecos mas para exponer",
		Game.locker_slots() == huecos_base + 2)
	Game.buy_skill("spikes")
	_check("y el de los pinchos, un 30 % mas de dano de pinchos",
		Game.spike_dps() > pinchos_base
		and is_equal_approx(Game.spike_dps(), pinchos_base * 1.30))
	_check("y las doce monedas se han gastado enteras", Game.rebirth_coins == 0)
	_check("y una mejora comprada no se puede comprar dos veces",
		Game.skill_cost("damage") < 0 and not Game.buy_skill("damage"))
	# Y EL ARBOL NO SUSTITUYE AL ARMARIO: las dos cosas multiplican lo mismo. Una
	# carta de nota maxima expuesta (un +25 %) con el camino del dano comprado
	# (un +20 %) tiene que dar el producto, no el mayor de los dos.
	var carta_psa10 := LootDB.roll_item(RandomNumberGenerator.new(), "cards")
	carta_psa10["grade"] = LootDB.GRADE_MAX
	Game.locker.clear()
	Game.locker.append(carta_psa10)
	_check("el dano del armario se multiplica con el del arbol",
		is_equal_approx(Game.damage_multiplier(), (1.0 + LootDB.bonus_for(carta_psa10)) * 1.20))
	Game.locker.clear()

	# EL ARBOL NO SE PIERDE AL REINICIAR, y es lo que hace que reiniciar valga la
	# pena: las monedas se ganan reiniciando y se gastan en el arbol, asi que un
	# rebirth que se llevara las mejoras por delante seria pagar por nada. Las
	# piezas de la partida (el armario, los pinchos) si se van.
	Game.locker.clear()
	Game.locker.append(chip)
	# Con dos millones en el contador se pasa el requisito de sobra (que es lo que
	# se mira para poder reiniciar) y el premio son dos monedas.
	Game.money = LootDB.REBIRTH_REQUIRE * 8
	Game.do_rebirth()
	_check("el arbol de mejoras se queda al reiniciar la partida",
		Game.skill_owned("money") and Game.skill_owned("damage")
		and Game.skill_owned("speed") and Game.skill_owned("locker")
		and Game.skill_owned("spikes"))
	_check("y con el arbol la partida nueva sigue valiendo mas",
		is_equal_approx(Game.value_multiplier(), 1.50)
		and is_equal_approx(Game.damage_multiplier(), 1.20)
		and Game.money == Game.START_MONEY + int(SkillTree.START_BONUS))
	_check("y las piezas de la partida si se pierden",
		Game.item_level(LootDB.item_index("armario")) == 0
		and Game.item_level(LootDB.item_index("pinchos")) == 0)
	_check("y los huecos del armario del arbol siguen ahi",
		Game.locker_slots() == 2)

	# --- el panel del arbol: el dibujo y los clics ---
	# Se abre SIN nada comprado y con monedas de sobra: es el estado en el que se
	# ve el arbol entero de una vez, con el centro en medio y los cuatro caminos
	# cerrados hasta que se compre la mejora del centro.
	Game.skills = {}
	Game.rebirth_coins = 12
	g._refresh_rebirth()
	g._open_rebirth()
	await get_tree().process_frame
	# La entrada del panel rebota (pasa del 100 % un momento): se mide quieto.
	await get_tree().create_timer(0.35).timeout
	var arbol = g._rebirth
	_check("la chapa del rebirth abre el arbol", arbol != null)
	if arbol != null:
		_check("y el panel dibuja los treinta y ocho nodos",
			arbol._nodes.size() == SkillTree.node_count())
		# AL ABRIRLO SE VE LO DE SIEMPRE: el centro y los cuatro caminos, dentro del
		# marco y por DEBAJO de la barra del rebirth, que es lo unico fijo de la
		# pantalla. La rama de calidad de vida baja tres filas mas de lo que mide la
		# vista, asi que NO entra al abrir y se llega a ella arrastrando: eso se
		# comprueba en el bloque de abajo, porque es la mitad de como se usa.
		# Solo el PRIMER anillo: el arbol crece hacia fuera por la diagonal y lo
		# de fuera se alcanza arrastrando, que es justo para lo que esta el
		# arrastre (igual que la rama de calidad de vida, que baja tres filas).
		var dentro := true
		var debajo := true
		var primer_anillo: Array = ["money", "damage", "speed", "locker", "spikes"]
		for id in primer_anillo:
			var r: Rect2 = arbol.node_rect(str(id))
			if not PANEL.encloses(r):
				dentro = false
			if r.position.y < PANEL.position.y + arbol.BAR_H:
				debajo = false
		_check("el centro y los cuatro caminos caben en el panel nada mas abrirlo", dentro)
		_check("y ninguno se cuela debajo de la barra del rebirth", debajo)
		# LA RAMA DE ABAJO SE ALCANZA ARRASTRANDO. Se mueve el arbol por el mismo
		# camino que el raton (_set_offset, que es lo que llama el arrastre) y se
		# mira que sus cinco nodos entren en la vista del panel. Sin esto, la rama
		# nueva seria un dibujo que existe y no se puede tocar.
		var offset_ini: Vector2 = arbol._offset
		# NO ENTRA ENTERA al abrir (son tres filas de 320 y la vista mide 800): lo
		# que se mira es que haga falta arrastrar, o sea que alguno de sus nodos se
		# quede fuera. La primera fila si asoma, y eso es bueno: se ve que hay algo
		# mas abajo.
		var qol_fuera_al_abrir := 0
		for id in interruptores:
			if not PANEL.encloses(arbol.node_rect(str(id))):
				qol_fuera_al_abrir += 1
		_check("la rama de calidad de vida no entra entera al abrir el arbol",
			qol_fuera_al_abrir > 0)
		# Cada uno se lleva al centro de la vista por separado: la rama entera no
		# cabe de una vez (son tres filas de 320 y la vista mide 800), y lo que hay
		# que poder hacer es llegar a CUALQUIERA de ellos arrastrando, que es como
		# se usa un arbol mas alto que la ventana.
		var inalcanzables: Array = []
		for id in interruptores:
			var centro_nodo: Vector2 = SkillTree.node_by_id(str(id))["pos"]
			arbol._set_offset(Vector2(offset_ini.x,
				arbol.VIEW_SIZE.y * 0.5 - centro_nodo.y))
			if not PANEL.encloses(arbol.node_rect(str(id))):
				inalcanzables.append(str(id))
		_check("y arrastrando se llega a cada nodo de la rama", inalcanzables.is_empty())
		for m in inalcanzables:
			print("         no se alcanza: ", m)
		# Y CON LA RAMA A LA VISTA, sus rotulos se dibujan y no se salen: el mismo
		# check de encuadre que se le hace al resto del arbol, que arriba no la ve
		# porque la vista recorta lo que queda por debajo.
		# Entre la ultima fila y FABRICA, que es lo que cabe de una vez.
		arbol._set_offset(Vector2(offset_ini.x, arbol.VIEW_SIZE.y * 0.5
			- (float(SkillTree.node_by_id(SkillTree.QOL_AUTO_TOOLS)["pos"].y)
				+ float(SkillTree.node_by_id(SkillTree.FACTORY)["pos"].y)) * 0.5))
		_check_cabe("la rama de calidad de vida no saca texto de la vista", arbol, PANEL)
		# Lo que queda DEBAJO de la barra del rebirth no cuenta: la barra va encima
		# del arbol a proposito (ver RebirthPanel) y lo tapa. Con la rama de abajo
		# mas abierta (el AUTO GUARDAR en medio), la fila de encima pasa por ahi.
		_check_sin_encimarse("y no pone texto encima de las chapas de la rama", arbol,
			Rect2(arbol.VIEW_POS, Vector2(arbol.VIEW_SIZE.x, arbol.BAR_H)))
		# AQUI NO SE MIRA EL "TEXTO ENCIMA DE UN DIBUJO", y es a proposito: al bajar
		# el arbol, sus nodos pasan POR DEBAJO de la barra fija (asi esta hecho, la
		# barra va superpuesta y el arbol se cuela por debajo), asi que el check
		# encuentra los rotulos del saldo encima de las chapas que acaban de subir.
		# Eso no es una fuga: es la capa de arriba tapando lo que pasa por debajo.
		var raras_qol := _sin_glifo_en(arbol)
		_check("y sus rotulos solo usan letras que tiene la fuente", raras_qol.is_empty())
		for r in raras_qol:
			print("         con minusculas: ", r)
		# El arbol vuelve a donde estaba: los checks de abajo pulsan nodos y miden
		# el precio del DANO, que se colocan con el desplazamiento de apertura.
		arbol._set_offset(offset_ini)
		# Las posiciones no se guardan por duplicado en el panel: son las del
		# arbol, asi que lo que se comprueba es que el dibujo esta DONDE dice
		# SkillTree (si el panel se inventara sus coordenadas, esto falla).
		var colocado := true
		for id in SkillTree.ids():
			var quiero: Vector2 = SkillTree.node_by_id(str(id))["pos"]
			var centro: Vector2 = arbol._nodes[str(id)]["center"]
			if not centro.is_equal_approx(quiero):
				colocado = false
		_check("y cada nodo esta donde dice el arbol", colocado)
		# Y EL DIBUJO ENTERO (los nodos y sus rotulos, la caja de SkillTree) cabe
		# en la ventana del panel tal y como se abre: aqui, sin arrastrar nada.
		var vista_ini := Rect2(PANEL.position, arbol.VIEW_SIZE)
		var caben_los_cinco := true
		for id in primer_anillo:
			if not vista_ini.encloses(arbol.node_rect(str(id))):
				caben_los_cinco = false
		_check("y el centro y los cuatro caminos se ven de una vez al abrirlo",
			caben_los_cinco)
		# Y LOS ANILLOS DE FUERA NO SE VEN AL ABRIR, pero se llega a ellos
		# arrastrando: es lo mismo que se hace con la rama de calidad de vida, y
		# es la razon de que el arbol se pueda mover.
		var fuera_al_abrir := true
		for id in ["damage_3", "speed_3", "spikes_3"]:
			if vista_ini.encloses(arbol.node_rect(str(id))):
				fuera_al_abrir = false
		_check("y el fondo de los caminos queda fuera al abrir el arbol",
			fuera_al_abrir)
		var fondo_alcanzable := true
		for id in ["damage_3", "speed_3", "spikes_3"]:
			var pos_fondo: Vector2 = SkillTree.node_by_id(str(id))["pos"]
			# Centrado en los DOS ejes: el fondo se abre hacia los lados, asi que
			# llevar solo la y no lo dejaria a la vista.
			arbol._set_offset(arbol._clamp_offset(Vector2(
				arbol.VIEW_SIZE.x * 0.5 - pos_fondo.x,
				arbol.VIEW_SIZE.y * 0.5 - pos_fondo.y)))
			if not vista_ini.encloses(arbol.node_rect(str(id))):
				fondo_alcanzable = false
		_check("y arrastrando se llega al fondo de los tres caminos", fondo_alcanzable)
		arbol._set_offset(offset_ini)
		_check_cabe("el arbol no saca texto del panel", arbol, PANEL)
		var raras_arbol := _sin_glifo_en(arbol)
		_check("el arbol solo usa letras que tiene la fuente", raras_arbol.is_empty())
		for r in raras_arbol:
			print("         con minusculas: ", r)
		_check_sin_encimarse("el arbol no pone texto encima de una chapa", arbol,
			_franja_barra(arbol))
		_check_sin_pisar_dibujos("el arbol no dibuja texto encima de los nodos", arbol,
			_franja_barra(arbol))
		# EL PRECIO VA EN SU FILA, debajo del dibujo del nodo: el cerdito y su
		# numero, uno detras del otro. El numero lo coloca el panel a mano (mide lo
		# que ocupan sus cifras), asi que olvidarse de colocarlo lo deja en la
		# ESQUINA de la chapa, que es un sitio donde cabe y no se ve mal del todo:
		# eso paso, y por eso se comprueba la fila y no solo que quepa.
		var cerdo: Rect2 = _dibujo(arbol._nodes["damage"]["coin"])
		var precio: Rect2 = arbol._nodes["damage"]["cost"].get_global_rect()
		var chapa_dano: Rect2 = arbol.node_rect("damage")
		_check("el coste del nodo se dibuja en su fila: el numero detras del cerdito",
			precio.position.x > cerdo.end.x
			and absf(precio.get_center().y - cerdo.get_center().y) < 8.0
			and cerdo.position.y > chapa_dano.position.y + chapa_dano.size.y * 0.6)
		# Con el centro sin comprar, los cuatro caminos estan CERRADOS: pulsarlos
		# no cobra nada y su ficha dice cual hay que comprar antes.
		_check("sin el centro comprado los cuatro caminos estan cerrados",
			arbol._state_of("damage") == "locked"
			and arbol._state_of("spikes") == "locked"
			and arbol.link_color("damage") == arbol.LINK_DIM)
		# Y PULSAR UN NODO NO LO COMPRA: lo ELIGE y su ficha sale en la franja de
		# abajo (como en la telarana de la ascension). El segundo clic en el
		# elegido, o el boton de la franja, es el que compra.
		arbol._tap("damage")
		_check("pulsar un nodo lo elige en vez de comprarlo",
			arbol._selected == "damage" and not Game.skill_owned("damage")
			and Game.rebirth_coins == 12 and arbol._nodes["damage"]["sel"].visible
			and not arbol._nodes["money"]["sel"].visible)
		_check("la franja de un nodo cerrado dice cual falta antes",
			arbol._card_name.text == SkillTree.effect_text("damage")
			and arbol._card_cost.text.contains("antes: " + SkillTree.effect_text("money")))
		_check("y lo que hace y el numero que tendra al comprarlo",
			arbol._card_desc.text == SkillTree.desc_of("damage")
			and arbol._card_nums.text.ends_with("después, " + SkillTree.total_text("damage",
				Game.skill_bonus("damage") + 0.20)))
		_check("y la explicacion larga en el tooltip de la franja",
			arbol._card_edge.tooltip_text == SkillTree.detail_of("damage"))
		arbol._tap("damage")
		_check("y el segundo clic en un nodo cerrado no cobra nada",
			not Game.skill_owned("damage") and Game.rebirth_coins == 12
			and arbol._hint_label.text.begins_with("Antes"))
		# El clic: se pulsa DONDE SE VE el nodo (no en un id), que es lo que hace
		# el jugador y lo que prueba de paso el paso de pantalla a arbol.
		_check("pulsar donde se ve un nodo acierta cual es",
			arbol._node_at(arbol._nodes["money"]["center"]) == "money")
		arbol._tap(arbol._node_at(arbol._nodes["money"]["center"]))
		_check("el primer clic en el centro lo elige y dice lo que tienes ahora",
			arbol._selected == "money" and not Game.skill_owned("money")
			and arbol._card_nums.text.begins_with("Ahora "
				+ SkillTree.total_text("money", 0.0))
			and arbol._card_nums.text.ends_with("después, "
				+ SkillTree.total_text("money", 0.50)))
		arbol._tap("money")
		_check("y el segundo lo compra", Game.skill_owned("money")
			and Game.rebirth_coins == 11 and is_equal_approx(Game.value_multiplier(), 1.50)
			and arbol._hint_label.text.begins_with("Comprado"))
		_check("y la franja lo dice y quita el boton",
			arbol._card_cost.text == "Comprado" and not arbol._card_btn.visible)
		await get_tree().process_frame
		_check("y el nodo se pone en COMPRADO",
			not arbol._nodes["money"]["cost"].visible
			and not arbol._nodes["money"]["coin"].visible
			and arbol._nodes["money"]["done"].visible)
		# Y EL COMPRADO VA DONDE IBA EL PRECIO, no en medio de la chapa: el rotulo
		# se coloca por su centro y el nodo por su esquina, y equivocarse ahi (que
		# es lo que paso) deja la palabra escrita ENCIMA del dibujo del nodo sin
		# que ningun check de "cabe" se entere, porque cabe de sobra.
		var comprado: Rect2 = _visible(arbol._nodes["money"]["done"], true)
		var chapa_money: Rect2 = arbol.node_rect("money")
		_check("y el COMPRADO se dibuja en la fila del coste, abajo de la chapa",
			comprado.position.y > chapa_money.position.y + chapa_money.size.y * 0.6)
		await get_tree().process_frame
		_check_sin_pisar_dibujos("y con la mejora comprada tampoco pisa el dibujo", arbol,
			_franja_barra(arbol))
		_check("y con el centro comprado los caminos se abren",
			arbol._state_of("damage") == "ready"
			and arbol._state_of("locker") == "ready")
		arbol._tap("speed")
		arbol._card_btn.pressed.emit()
		_check("el boton de la franja compra el elegido: un camino se lleva tres monedas",
			Game.skill_owned("speed") and Game.rebirth_coins == 8)
		_check("y sube la velocidad de la partida de verdad",
			is_equal_approx(Game.charge_multiplier(), 1.20)
			and arbol._state_of("speed") == "owned")
		_check("la linea del camino comprado se enciende",
			arbol.link_color("money") == arbol.LINK_DONE
			and arbol.link_color("spikes") == arbol.LINK_OPEN
			and arbol._lines != null)
		var saldo2: int = Game.rebirth_coins
		arbol._tap("speed")
		_check("pulsar otra vez una mejora comprada no cobra monedas",
			Game.rebirth_coins == saldo2 and arbol._hint_label.text.begins_with("Ya tienes"))
		# Sin monedas para el siguiente: la franja dice cuanto falta y el segundo
		# clic no cobra nada.
		Game.rebirth_coins = 0
		arbol.refresh()
		arbol._tap("spikes")
		arbol._tap("spikes")
		_check("sin monedas la franja dice cuanto falta y no compra nada",
			arbol._card_cost.text.contains("te faltan %d" % Game.skill_missing_coins("spikes"))
			and Game.rebirth_coins == 0 and not Game.skill_owned("spikes")
			and arbol._hint_label.text.begins_with("Te faltan")
			and arbol._state_of("spikes") == "poor")

		# TODOS LOS NODOS, UNO POR UNO: la franja de cada uno trae su nombre y una
		# linea que cabe a 21 sin encogerse (la de un interruptor no lleva numeros:
		# no suma a ningun stat, y pedirle el texto de un porcentaje reventaba).
		var franjas_mal: Array = []
		for id_f in SkillTree.ids():
			arbol._selected = str(id_f)
			arbol.refresh()
			var ancho := maxf(UIKit.text_width(arbol._card_desc.text, 21),
				UIKit.text_width(arbol._card_nums.text, 21))
			if arbol._card_name.text != SkillTree.effect_text(str(id_f)) \
					or ancho > arbol.CARD_TEXT_END - arbol.CARD_TEXT_X:
				franjas_mal.append("%s (%d px)" % [str(id_f), roundi(ancho)])
		_check("la franja de los treinta y ocho nodos se monta entera y cabe",
			franjas_mal.is_empty())
		for f_mal in franjas_mal:
			print("         franja mal: ", f_mal)
		arbol._selected = "money"
		arbol.refresh()
		var franja_fuera: Array = []
		for l in [arbol._card_name, arbol._card_cost, arbol._card_desc, arbol._card_nums]:
			if not (arbol.CARD as Rect2).encloses(_visible(l)):
				franja_fuera.append((l as Label).text)
		_check("y su texto no se sale de la franja", franja_fuera.is_empty())

		# El arrastre: el arbol se mueve y el tope no lo deja salir de la vista.
		var antes_drag: Vector2 = arbol.node_point("money")
		arbol._set_offset(arbol._offset + Vector2(120, 80))
		_check("arrastrar mueve el arbol", arbol.node_point("money") != antes_drag)
		# EL TOPE: por mucho que se arrastre, un trozo del DIBUJO del arbol (su
		# caja entera, no un nodo suelto: el nodo del centro puede salirse por un
		# lado mientras el resto sigue a la vista) se queda dentro de la vista.
		# Sin tope, arrastrar hacia un lado deja la pantalla vacia.
		var vista := Rect2(PANEL.position, arbol.VIEW_SIZE)
		arbol._set_offset(Vector2(-99999, -99999))
		var dentro_neg: Rect2 = _caja_del_arbol(arbol).intersection(vista)
		_check("y arrastrando hasta el tope no se puede sacar de la vista",
			dentro_neg.size.x >= arbol.KEEP - 1.0 and dentro_neg.size.y >= arbol.KEEP - 1.0)
		arbol._set_offset(Vector2(99999, 99999))
		var dentro_pos: Rect2 = _caja_del_arbol(arbol).intersection(vista)
		_check("por el otro lado tampoco",
			dentro_pos.size.x >= arbol.KEEP - 1.0 and dentro_pos.size.y >= arbol.KEEP - 1.0)
		arbol._set_offset(arbol._centered_offset())
		# Y el boton de reiniciar sigue en su sitio, en la barra: la barra no se
		# mueve con el arbol (que es justo lo que se pide de una barra).
		var punto_go: Vector2 = arbol._go.get_global_rect().get_center()
		arbol._set_offset(arbol._offset + Vector2(-160, 120))
		_check("y la barra no se mueve con el arbol",
			arbol._go.get_global_rect().get_center() == punto_go)

		# EL ZOOM: las lupas agrandan y achican el arbol, con topes, y el clic en
		# un nodo sigue cayendo en su nodo a cualquier tamano (el punto de la
		# pantalla se pasa al arbol dividiendo por el zoom).
		arbol._set_offset(arbol._centered_offset())
		_check("el arbol trae las dos lupas",
			arbol._zoom_in != null and arbol._zoom_out != null
			and PANEL.encloses(arbol._zoom_in.get_global_rect())
			and PANEL.encloses(arbol._zoom_out.get_global_rect()))
		var lado_1: float = arbol.node_rect("money").size.x
		arbol._zoom_out.pressed.emit()
		_check("la lupa - hace el arbol mas pequeno",
			arbol.zoom() < 1.0 and arbol.node_rect("money").size.x < lado_1)
		for i in 6:
			arbol._zoom_out.pressed.emit()
		_check("y se para en el tope", is_equal_approx(arbol.zoom(), arbol.ZOOM_STEPS[0]))
		arbol._set_offset(arbol._centered_offset())
		var dentro_lejos: Rect2 = _caja_del_arbol(arbol).intersection(vista)
		_check("alejado del todo el arbol sigue en la vista",
			dentro_lejos.size.x >= arbol.KEEP - 1.0 and dentro_lejos.size.y >= arbol.KEEP - 1.0)
		var vista_arbol := Rect2(arbol.VIEW_POS + Vector2(0, arbol.BAR_H + arbol.EDGE),
			arbol.VIEW_SIZE - Vector2(0, arbol.BAR_H + arbol.EDGE))
		var a_la_vista := 0
		for id in arbol._nodes:
			if vista_arbol.encloses(arbol.node_rect(str(id))):
				a_la_vista += 1
		_check("y alejado del todo se ve el arbol entero (%d de %d nodos)" % [a_la_vista, arbol._nodes.size()], a_la_vista == arbol._nodes.size())
		for i in 9:
			arbol._zoom_in.pressed.emit()
		_check("la lupa + lo agranda hasta su tope",
			is_equal_approx(arbol.zoom(), arbol.ZOOM_STEPS[arbol.ZOOM_STEPS.size() - 1])
			and arbol.node_rect("money").size.x > lado_1)
		arbol.set_zoom_step(1)
		arbol._set_offset(arbol._centered_offset())
		var punto_money: Vector2 = arbol.node_point("money")
		_check("con zoom, el clic en un nodo es de ese nodo",
			arbol._node_at((punto_money - arbol.VIEW_POS - arbol._offset) / arbol.zoom())
				== "money")
		arbol.set_zoom_step(arbol.ZOOM_DEFAULT)
		arbol._close()
		await get_tree().process_frame
	_check("y el cerrar quita el arbol", g._rebirth == null)

	# --- LA CALIDAD DE VIDA, DENTRO DE LA PARTIDA -------------------------- #
	#
	# Los interruptores que tocan la partida se prueban donde vive cada regla.

	# EL SOBRANTE: el dano que le sobra a un golpe no se tira, espera al siguiente.
	Game.skills = {}
	Game.carry_damage = 0.0
	Game.keep_carry(40.0)
	_check("sin EL SOBRANTE, el dano que sobra de un golpe se pierde",
		is_zero_approx(Game.take_carry()))
	Game.skills[SkillTree.QOL_CARRY] = 1
	Game.keep_carry(40.0)
	_check("y con ella espera al siguiente sobre y se gasta de una vez",
		is_equal_approx(Game.take_carry(), 40.0)
			and is_zero_approx(Game.carry_damage))

	# ARMARIO SOLO: cuando el armario esta lleno, exponer una pieza mejor de su
	# tipo cambia una por otra; una peor no toca nada (una mejora que empeora el
	# armario al pulsar no es una mejora), y con hueco libre siempre se suma.
	Game.items = []
	while Game.items.size() < LootDB.item_count():
		Game.items.append(0)
	Game.skills = {SkillTree.QOL_LOCKER: 1, "locker": 1}
	var flojo := {"kind": "cards", "grade": 2, "value": 100, "art": "loot_card_common_psa2"}
	var otro := {"kind": "vinyls", "grade": 2, "value": 100, "art": "loot_vinyl_psa2"}
	Game.locker = [flojo.duplicate(), otro.duplicate()]
	Game.inventory = [{"kind": "cards", "grade": 9, "value": 900, "art": "loot_card_common_psa9"},
		{"kind": "cards", "grade": 1, "value": 50, "art": "loot_card_common_psa1"}]
	Game.locker_put(0)
	_check("con ARMARIO SOLO, una pieza mejor entra en el armario lleno",
		LootDB.bonus_for(Game.locker[0]) > LootDB.bonus_for(flojo)
			and Game.locker.size() == 2 and Game.inventory.size() == 2)
	_check("y la que estaba vuelve al inventario, que no se pierde nada",
		int(Game.inventory[0].get("grade", 0)) == 2)
	var antes_peor: float = LootDB.bonus_for(Game.locker[0])
	_check("y una pieza peor no cambia nada",
		not Game.locker_put(1) and is_equal_approx(LootDB.bonus_for(Game.locker[0]), antes_peor))
	# Y sin la mejora, el armario lleno sigue diciendo que no: el cambio es lo que
	# se paga, no una forma distinta de contar los huecos.
	Game.skills = {"locker": 1}
	Game.locker = [flojo.duplicate(), otro.duplicate()]
	Game.inventory = [{"kind": "cards", "grade": 9, "value": 900}]
	_check("y sin ella el armario lleno no deja exponer nada",
		not Game.locker_put(0) and Game.locker.size() == 2)

	var botin := {"id": "card_c", "name": "Carta común", "art": "loot_card_common_psa5",
		"rarity": "common", "grade": 5, "value": 500, "kind": "cards"}

	# SIN LIMBO: lo que no merece ficha se vende en el momento y no cae en la mesa,
	# y el auto guardar con el inventario lleno vende en vez de dejarlo en la mesa.
	await _empty_table(g)
	Game.skills = {}
	Game.set_auto_sell(false)
	Game.inventory = []
	var modo_ficha: String = Game.card_mode
	Game.set_card_mode("never")
	var dinero_sin_ficha: int = Game.money
	g._deliver(botin.duplicate())
	# Como poco los 500: al salir puede cumplirse un encargo, que paga aparte.
	_check("sin ficha, el objeto se vende al momento y no va a la mesa",
		g.table_count() == 0 and Game.money >= dinero_sin_ficha + 500
		and Game.inventory.is_empty())
	Game.set_card_mode(modo_ficha)
	Game.skills = {SkillTree.QOL_AUTOSTORE: 1}
	Game.set_autostore(true)
	var lleno: Array = []
	for k in Game.INVENTORY_SLOTS:
		lleno.append(botin.duplicate())
	Game.inventory = lleno
	var guardable := botin.duplicate()
	guardable["grade"] = 10
	var dinero_lleno: int = Game.money
	g._autostore(guardable)
	_check("el auto guardar con el inventario lleno vende y no deja nada en la mesa",
		g.table_count() == 0 and Game.money > dinero_lleno)
	Game.inventory = []
	Game.set_autostore(false)
	Game.skills = {}

	# LA COMPRA AUTOMATICA DE LA TIENDA: cada nodo deja comprar solos sus dos items,
	# se compra primero el MAS BARATO de los que tienen el AUTO puesto, y el boton
	# AUTO lo apaga.
	var i_tij := LootDB.item_index("tijeras")
	var i_guan := LootDB.item_index("guantes")
	var i_treb := LootDB.item_index("trebol")
	_check("sin el nodo, las tijeras no se compran solas", not Game.item_auto_on(i_tij))
	Game.skills = {SkillTree.QOL_AUTO_TOOLS: 1}
	_check("con APRENDIZ, tijeras y guantes se compran solos y el trebol no",
		Game.item_auto_on(i_tij) and Game.item_auto_on(i_guan) and not Game.item_auto_on(i_treb))
	Game.items = []
	while Game.items.size() < LootDB.item_count():
		Game.items.append(0)
	_check("y se elige el mas barato (tijeras %d, guantes %d)"
			% [Game.item_cost(i_tij), Game.item_cost(i_guan)],
		Game.auto_item_pick() == (i_tij if Game.item_cost(i_tij) <= Game.item_cost(i_guan) else i_guan))
	Game.set_item_auto(i_tij, false)
	_check("y con el AUTO apagado deja de comprarlo",
		not Game.item_auto_on(i_tij) and Game.auto_item_pick() == i_guan)
	Game.set_item_auto(i_tij, true)
	Game.money = 1000000
	g._items_timer = 0.0
	g._auto_items_step(0.016)
	_check("y la partida lo compra sola", Game.items[i_tij] + Game.items[i_guan] == 1)
	Game.skills = {SkillTree.QOL_AUTO_TOOLS: 1, SkillTree.QOL_AUTO_LUCK: 1,
		SkillTree.QOL_AUTO_CRIT: 1}
	_check("AMULETO y ENCARGADO añaden trebol, ojo verde, armario y laser",
		Game.item_auto_on(i_treb) and Game.item_auto_on(LootDB.item_index("ojo_verde"))
		and Game.item_auto_on(LootDB.item_index("armario"))
		and Game.item_auto_on(LootDB.item_index("laser"))
		and not Game.item_auto_on(LootDB.item_index("cajon")))
	Game.items = []
	while Game.items.size() < LootDB.item_count():
		Game.items.append(0)
	Game.skills = {}

	# LA GOLDEN RAIN: los sobres comprados mientras llueve salen marcados, y un
	# objeto holo vale el doble.
	var holo := Gameplay.make_holo(botin)
	_check("un objeto holo vale el doble y lo dice",
		Gameplay.is_holo(holo) and int(holo["value"]) == 1000
		and int(Gameplay.make_holo(holo)["value"]) == 1000)
	Game.skills = {"abil_charge": 1, Gameplay.ABIL_RAIN: 1}
	Game.cooldowns = {}
	_check("la golden rain se usa y dura %d s" % int(Gameplay.RAIN_TIME),
		Game.use_ability(Gameplay.ABIL_RAIN)
		and is_equal_approx(Game.rain_left, Gameplay.RAIN_TIME)
		and is_equal_approx(Game.ability_left(Gameplay.ABIL_RAIN), 80.0))
	Game.money = 1000000
	g._buy_pack("vinyls")
	var con_lluvia: bool = not g._elements.is_empty() and g._elements[-1].rain
	Game.rain_left = 0.0
	g._buy_pack("vinyls")
	var sin_lluvia: bool = not g._elements.is_empty() and not g._elements[-1].rain
	_check("el sobre comprado en la lluvia va marcado y el de despues no",
		con_lluvia and sin_lluvia)
	Game.cooldowns = {}
	Game.skills = {}
	await _empty_table(g)

	# --- los fallos de la mesa que se arreglaron -------------------------- #
	#
	# LAS TARJETAS DE REVELADO VAN DE UNA EN UNA. Con dos paquetes rompiendose
	# mientras la primera tarjeta seguia abierta, la segunda se pintaba encima y
	# la primera se quedaba huerfana al cerrar la de arriba.
	await _empty_table(g)
	Game.set_auto_sell(false)
	var capas_cola: int = _main._overlay_host.get_child_count()
	var roto_a: TableElement = g._spawn_pack("cards")
	var roto_b: TableElement = g._spawn_pack("cards")
	g._on_element_opened("cards", roto_a)
	g._on_element_opened("cards", roto_b)
	await get_tree().process_frame
	_check("dos sobres rotos a la vez sacan UNA tarjeta",
		g._reveal != null and _main._overlay_host.get_child_count() == capas_cola + 1)
	_check("y el segundo espera su turno", g._reveal_queue.size() == 1)
	if g._reveal != null:
		g._reveal._finish(RevealCard.ACTION_SELL)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("al cerrar la primera sale la segunda, sola",
		g._reveal != null and g._reveal_queue.is_empty()
		and _main._overlay_host.get_child_count() == capas_cola + 1)
	if g._reveal != null:
		g._reveal._finish(RevealCard.ACTION_SELL)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("y al cerrar la segunda no queda ninguna",
		g._reveal == null and _main._overlay_host.get_child_count() == capas_cola)
	for cola_el in [roto_a, roto_b]:
		if is_instance_valid(cola_el):
			cola_el.queue_free()
	await _empty_table(g)

	# EL REBIRTH VACIA LA MESA: los sobres pagados de la partida que se va no
	# pasan a la siguiente.
	await _empty_table(g)
	var monedas_mesa: int = Game.rebirth_coins
	g._spawn_pack("vinyls")
	Game.money = LootDB.REBIRTH_REQUIRE
	Game.do_rebirth()
	_check("el rebirth vacia la mesa", g.table_count() == 0 and Game.table.is_empty())
	Game.rebirth_coins = monedas_mesa
	await get_tree().process_frame

	# LA MESA SE GUARDA. Salir al menu tiraba los sobres ya pagados; ahora vuelven
	# al entrar, con la vida que les quedaba y la marca de la golden rain. Y un
	# objeto de un guardado viejo (de cuando la mesa tenia objetos) va al inventario.
	var guardado_sobre: TableElement = g._spawn_pack("sneakers", true)
	guardado_sobre.set_hp(300.0)
	_main.show_menu()
	await get_tree().process_frame
	_check("al salir al menu la mesa queda guardada", Game.table.size() == 1)
	Game.inventory = []
	Game.table.append({"loot": botin.duplicate()})
	_main.show_game()
	await get_tree().process_frame
	g = _screen()
	var vuelto_sobre := false
	for mesa_vuelta in g._elements:
		if str(mesa_vuelta.pack.get("id", "")) == "sneakers" \
				and is_equal_approx(mesa_vuelta.hp, 300.0) and mesa_vuelta.rain:
			vuelto_sobre = true
	_check("y al volver esta el sobre con su vida y su lluvia",
		g.table_count() == 1 and vuelto_sobre)
	_check("y el objeto de un guardado viejo va al inventario",
		Game.inventory.size() == 1 and int(Game.inventory[0]["value"]) == 500)

	# DOS HITSTOPS en el mismo golpe (dorado que rompe un jefe): el corto no
	# corta el largo, y al acabar el largo todo vuelve a velocidad normal.
	g._hitstop(0.05)
	g._hitstop(0.12)
	await get_tree().create_timer(0.08, true, false, true).timeout
	_check("el hitstop corto no corta el largo", Engine.time_scale < 1.0)
	await get_tree().create_timer(0.1, true, false, true).timeout
	_check("y al acabar el largo vuelve la velocidad", is_equal_approx(Engine.time_scale, 1.0))
	Engine.time_scale = 1.0
	# TEMBLOR NO (Ajustes): ni hitstop ni temblor de mesa, y se guarda.
	Game.set_screen_shake(false)
	g._hitstop(0.12)
	_check("con el temblor apagado no hay hitstop", is_equal_approx(Engine.time_scale, 1.0))
	g._shake(3.0)
	_check("ni tiembla la mesa", g._table.position == Vector2.ZERO)
	_check("y el ajuste va en el guardado", Game.to_dict().get("screen_shake") == false)
	Game.set_screen_shake(true)
	Game.inventory = []
	await _empty_table(g)
	Game.table = []

	# --- EL GAMEPLAY NUEVO -------------------------------------------------- #
	await _empty_table(g)
	Game.table = []
	Game.buyer = {}
	Game.happy = {}
	Game.cooldowns = {}
	Game.skills = {}
	var gp_vinilo := {"id": "vinyl_c", "name": "Vinilo", "art": "loot_vinyl_psa5",
		"rarity": "common", "grade": 5, "value": 1000, "kind": "vinyls"}
	var gp_carta := botin.duplicate()
	# LA HORA FELIZ multiplica lo de su tipo y no lo demas.
	Game.happy = {"kind": "vinyls", "left": 30.0}
	var gp_d0: int = Game.money
	Game.payout(gp_vinilo)
	_check("la hora feliz multiplica lo que vale un objeto de su tipo (%s)"
			% Gameplay.mult_text(Gameplay.HAPPY_MULT),
		Game.money - gp_d0 == roundi(1000.0 * Gameplay.HAPPY_MULT))
	gp_d0 = Game.money
	Game.payout(gp_carta)
	_check("y no toca lo de otro tipo", Game.money - gp_d0 == int(gp_carta["value"]))
	Game.happy = {}
	# EL COMPRADOR VIP multiplica UN objeto de su tipo con la nota que pide, y se va.
	Game.buyer = {"kind": "vinyls", "grade": 6, "left": 60.0}
	gp_d0 = Game.money
	Game.payout(gp_vinilo)
	_check("el VIP no compra si la nota no llega", Game.money - gp_d0 == 1000
		and not Game.buyer.is_empty())
	var gp_vinilo_bueno := gp_vinilo.duplicate()
	gp_vinilo_bueno["grade"] = 8
	gp_d0 = Game.money
	Game.payout(gp_vinilo_bueno)
	# Al menos lo suyo: vender al VIP tambien puede cumplir el encargo de "vende
	# un objeto al VIP" si esta en curso, y ese premio entra a la vez.
	_check("y con la nota que pide paga %s y se va" % Gameplay.mult_text(Gameplay.VIP_MULT),
		Game.money - gp_d0 >= roundi(1000.0 * Gameplay.VIP_MULT) and Game.buyer.is_empty())
	_check("los multiplicadores se escriben con su coma (x2, x1,5)",
		Gameplay.mult_text(2.0) == "x2" and Gameplay.mult_text(1.5) == "x1,5")
	Game._tick_play(0.0)
	Game.start_buyer()
	Game._tick_play(Gameplay.VIP_LIFE + 1.0)
	_check("el VIP se va solo cuando se le acaba el tiempo", Game.buyer.is_empty())
	g._refresh_event_band()
	Game.start_happy()
	g._refresh_event_band()
	_check("la banda de la mesa ensena la hora feliz",
		g.event_texts().size() == 1 and (g._event_lines[0]["label"] as Label).visible)
	Game.happy = {}
	g._refresh_event_band()

	# EL SOBRE DORADO: aparece, brilla, se va si nadie lo empieza y trae nota alta.
	var gp_dorado: TableElement = g.spawn_golden()
	await get_tree().process_frame
	_check("el sobre dorado cae en la mesa", gp_dorado != null and gp_dorado.golden
		and g._elements.has(gp_dorado))
	_check("y dice cuanto le queda", gp_dorado._golden_tag != null
		and gp_dorado._golden_tag.text == "Dorado  %d s" % ceili(Gameplay.GOLDEN_LIFE))
	g._golden_step(Gameplay.GOLDEN_LIFE + 0.5)
	await get_tree().process_frame
	_check("y si nadie lo empieza se va", not g._elements.has(gp_dorado))
	var gp_dorado2: TableElement = g.spawn_golden()
	await get_tree().process_frame
	g._golden_step(Gameplay.GOLDEN_LIFE - 1.0)
	gp_dorado2.modulate.a = 0.45
	gp_dorado2.start_opening()
	g._golden_step(Gameplay.GOLDEN_LIFE + 0.5)
	_check("empezado ya no se va", g._elements.has(gp_dorado2))
	_check("y si se empezo en pleno parpadeo vuelve a verse entero",
		is_equal_approx(gp_dorado2.modulate.a, 1.0) and gp_dorado2._golden_tag.text == "Dorado")
	var gp_abiertos: int = Game.packs_opened
	g._on_element_opened(str(gp_dorado2.pack["id"]), gp_dorado2)
	await get_tree().process_frame
	_check("y trae botin con nota %d o mas" % Gameplay.GOLDEN_MIN_GRADE,
		g._reveal != null and int(g._reveal_data.get("grade", 0)) >= Gameplay.GOLDEN_MIN_GRADE
		and Game.packs_opened == gp_abiertos + 1)
	if g._reveal != null:
		g._reveal._finish(RevealCard.ACTION_SELL)
	await get_tree().process_frame
	await _empty_table(g)

	# EL GOLPE PERFECTO: en el ultimo trozo del anillo pega mas y antes no hace nada.
	var gp_perfecto: TableElement = g._spawn_pack("electronics")
	await get_tree().process_frame
	gp_perfecto.start_opening()
	gp_perfecto._charge = gp_perfecto._total * 0.3
	_check("pulsar a mitad de carga no es perfecto", not gp_perfecto.try_perfect())
	var gp_vida: float = gp_perfecto.hp
	gp_perfecto._charge = gp_perfecto._total * 0.9
	var gp_perf_antes: int = Game.perfect_hits
	Game.streak = 0
	_check("pulsar al final del anillo es un golpe perfecto", gp_perfecto.try_perfect())
	_check("y pega el doble de un golpe normal",
		absf((gp_vida - gp_perfecto.hp) - Game.damage_per_hit() * Gameplay.PERFECT_MULT) < 1.0
		and Game.perfect_hits == gp_perf_antes + 1)

	# LA RACHA, LA ZONA DORADA Y PULSAR ANTES DE TIEMPO, en un sobre que no se rompe.
	await _empty_table(g)
	var gp_racha: TableElement = g._spawn_pack("electronics")
	await get_tree().process_frame
	gp_racha.max_hp = 1.0e12
	gp_racha.hp = gp_racha.max_hp
	Game.streak = 0
	gp_racha.start_opening()
	gp_racha._charge = gp_racha._total * 0.85
	gp_racha.try_perfect()
	_check("un perfecto empieza la racha", Game.streak == 1)
	gp_racha.start_opening()
	gp_racha._charge = gp_racha._total * (Gameplay.SWEET_FROM + Gameplay.SWEET_TO) * 0.5
	var gp_antes_dorado: float = gp_racha.hp
	gp_racha.try_perfect()
	_check("la zona dorada suma dos a la racha", Game.streak == 3)
	_check("y pega perfecto x zona dorada x racha",
		absf((gp_antes_dorado - gp_racha.hp) - Game.damage_per_hit() * Gameplay.PERFECT_MULT
			* Gameplay.SWEET_MULT * Gameplay.streak_mult(3)) < 1.0)
	gp_racha.start_opening()
	gp_racha._charge = TableElement.EARLY_GRACE * 0.5
	gp_racha.try_perfect()
	_check("el doble clic de empezar no castiga", Game.streak == 3
		and is_equal_approx(gp_racha._charge, TableElement.EARLY_GRACE * 0.5))
	gp_racha._charge = gp_racha._total * 0.5
	_check("pulsar antes de tiempo no es perfecto", not gp_racha.try_perfect())
	_check("y quita un trozo del anillo y rompe la racha", Game.streak == 0
		and absf(gp_racha._charge - gp_racha._total * (0.5 - Gameplay.EARLY_PENALTY)) < 0.001)
	Game.streak = 2
	gp_racha._charge = gp_racha._total * 0.999
	gp_racha._process(gp_racha._total * 0.01)
	_check("dejar pasar la vuelta sin pulsar rompe la racha", Game.streak == 0)
	await _empty_table(g)

	# EL COMBO: sobres rotos a golpes seguidos suben el botin; los Pinchos no cuentan.
	Game.set_auto_sell(true)
	var gp_c1: TableElement = g._spawn_pack("cards")
	var gp_c2: TableElement = g._spawn_pack("cards")
	var gp_c3: TableElement = g._spawn_pack("cards")
	await get_tree().process_frame
	g._combo = 0
	g._combo_left = 0.0
	gp_c1.broken_by_hit = true
	gp_c2.broken_by_hit = true
	g._on_element_opened("cards", gp_c1)
	g._on_element_opened("cards", gp_c2)
	_check("dos sobres rotos seguidos son combo 2", g._combo == 2
		and Gameplay.combo_mult(2) > 1.0)
	g._on_element_opened("cards", gp_c3)
	_check("uno roto por los Pinchos no cuenta", g._combo == 2)
	g._combo_step(Gameplay.COMBO_WINDOW + 0.1)
	_check("y si pasa el rato sin romper otro se pierde", g._combo == 0)
	# Abiertos a mano, sin su animacion: se borran aqui (ver TableElement._emit_opened).
	for gp_c in [gp_c1, gp_c2, gp_c3]:
		gp_c.queue_free()
	await _empty_table(g)

	# EL JEFE: mucha vida, un reloj que corre solo y varios objetos si cae.
	var gp_jefe: TableElement = g.spawn_boss()
	await get_tree().process_frame
	_check("el jefe aparece con la vida de varios golpes", gp_jefe != null and gp_jefe.boss
		and gp_jefe.max_hp >= Game.damage_per_hit() * Gameplay.BOSS_HITS - 1.0)
	_check("y no se guarda con la mesa", g._snapshot_table().is_empty())
	g._boss_step(Gameplay.BOSS_LIFE + 1.0)
	_check("si se acaba su reloj se va", not g._elements.has(gp_jefe))
	var gp_jefe2: TableElement = g.spawn_boss()
	await get_tree().process_frame
	var gp_hallados: int = Game.items_found
	gp_jefe2.broken_by_hit = true
	g._on_element_opened(str(gp_jefe2.pack["id"]), gp_jefe2)
	_check("roto, suelta %d objetos" % Gameplay.BOSS_LOOT,
		Game.items_found == gp_hallados + Gameplay.BOSS_LOOT)
	gp_jefe2.queue_free()
	Game.set_auto_sell(false)
	await _empty_table(g)

	# EL SUSPENSE: la ficha espera tapada hasta que acaba (o un clic lo salta).
	RevealCard.suspense = true
	var gp_ficha := RevealCard.new()
	gp_ficha.show_item(LootDB.roll_pack(RandomNumberGenerator.new(), "cards"))
	_main.push_overlay(gp_ficha)
	await get_tree().process_frame
	_check("con suspense la ficha sale tapada", gp_ficha._teaser != null
		and not gp_ficha._card.visible and not gp_ficha.armed())
	var gp_clic := InputEventMouseButton.new()
	gp_clic.pressed = true
	gp_clic.button_index = MOUSE_BUTTON_LEFT
	gp_ficha._gui_input(gp_clic)
	_check("y un clic lo salta y la ensena", gp_ficha._teaser == null and gp_ficha._card.visible)
	RevealCard.suspense = false
	_main.pop_overlay(gp_ficha)
	gp_perfecto = g._spawn_pack("electronics")
	await get_tree().process_frame

	# LAS HABILIDADES: bloqueadas sin el arbol; con el, se gastan y recargan.
	_check("sin el arbol las habilidades no se pueden usar",
		not Game.use_ability(Gameplay.ABIL_CHARGE))
	Game.skills = {"money": 1, Gameplay.ABIL_CHARGE: 1, Gameplay.ABIL_FRENZY: 1,
		Gameplay.ABIL_RAIN: 1}
	_check("con el arbol el golpe cargado se usa", Game.use_ability(Gameplay.ABIL_CHARGE))
	_check("y se queda recargando", not Game.ability_ready(Gameplay.ABIL_CHARGE))
	gp_vida = gp_perfecto.hp
	gp_perfecto.start_opening()
	gp_perfecto._charge = 0.0
	gp_perfecto._strike()
	_check("y el siguiente golpe pega x%d" % roundi(Gameplay.CHARGE_MULT),
		absf((gp_vida - gp_perfecto.hp) - Game.damage_per_hit() * Gameplay.CHARGE_MULT) < 1.0
		or gp_perfecto.hp <= 0.0)
	_check("y solo ese golpe", not Game.charged_next)
	Game._tick_play(float(Gameplay.ability(Gameplay.ABIL_CHARGE)["cooldown"]) + 1.0)
	_check("al acabar la recarga vuelve a estar lista", Game.ability_ready(Gameplay.ABIL_CHARGE))
	await _empty_table(g)
	var gp_quieto: TableElement = g._spawn_pack("electronics")
	await get_tree().process_frame
	Game.use_ability(Gameplay.ABIL_FRENZY)
	g._frenzy_step()
	_check("el frenesi pone a golpear solos los sobres de la mesa", gp_quieto.is_opening())
	Game.frenzy_left = 0.0
	await _empty_table(g)
	# EL HOLO EN LA TARJETA: lo dice en el titulo y en el valor.
	g._reveal_item(Gameplay.make_holo(gp_vinilo))
	await get_tree().process_frame
	_check("la tarjeta de un holo lo dice",
		g._reveal != null and _dice(g._reveal, "Holo " + str(gp_vinilo["name"]))
		and _dice(g._reveal, "Holo: vale el doble"))
	if g._reveal != null:
		g._reveal._finish(RevealCard.ACTION_SELL)
	await get_tree().process_frame
	await _empty_table(g)
	Game.cooldowns = {}
	_check("la barra trae los tres botones de habilidad",
		g._abil_buttons.size() == Gameplay.ABILITIES.size())

	# EL ALBUM: completar una coleccion da su bonus y no se pierde al reiniciar.
	Game.album = {}
	var gp_dano_sin: float = Game.damage_multiplier()
	for gp_key in Gameplay.set_by_id("cards")["items"]:
		Game.register_found({"art": str(gp_key) + "_psa4", "grade": 4, "kind": "cards"})
	_check("con las cuatro cartas vistas la coleccion se completa",
		Game.set_complete("cards") and Game.set_progress("cards") == Vector2i(4, 4))
	_check("y da su bonus de dano", Game.damage_multiplier() > gp_dano_sin)
	Game.register_found({"art": "loot_vinyl_psa10", "grade": 10, "kind": "vinyls"})
	_check("un 10 completa la de perfeccion", Game.set_complete("perfect"))
	var gp_mesa_sin: int = LootDB.table_slots(Game.items)
	for gp_key in Gameplay.set_by_id("treasure")["items"]:
		Game.register_found({"art": str(gp_key) + "_psa3", "grade": 3, "kind": "electronics"})
	_check("la de tesoros da un hueco mas en la mesa", Game.table_slots() == gp_mesa_sin + 1)

	# LOS ENCARGOS: tres a la vez; al cumplirse pagan y entra otro.
	Game.missions = []
	Game._fill_missions()
	_check("hay tres encargos en curso", Game.missions.size() == Gameplay.MISSION_SLOTS)
	var gp_textos_ok := true
	for gp_m in Game.missions:
		if Game.mission_text(gp_m) == "":
			gp_textos_ok = false
	_check("y todos dicen lo que piden", gp_textos_ok)
	var gp_uno: Dictionary = Game.missions[0]
	var gp_premio := int(gp_uno["reward"])
	gp_d0 = Game.money
	var gp_tipo := str(gp_uno["type"])
	var gp_veces := 1 if gp_tipo == "grade" else int(gp_uno["goal"])
	for gp_i in gp_veces:
		if gp_tipo == "grade":
			Game.mission_event("grade", 10)
		elif gp_tipo == "open_any":
			Game.mission_event("open", 1, "cards")
		elif gp_tipo == "open_kind":
			Game.mission_event("open", 1, str(gp_uno["kind"]))
		elif gp_tipo == "store":
			# El de guardar pide su tipo y su nota exacta (ver Gameplay.mission_step):
			# sin ellos no cuenta, y la prueba fallaba cada vez que salia este.
			Game.mission_event("store", int(gp_uno["grade"]), str(gp_uno["kind"]))
		else:
			Game.mission_event(gp_tipo, 1)
	_check("cumplir un encargo paga su premio (%s)" % gp_tipo, Game.money - gp_d0 >= gp_premio
		and not Game.missions.has(gp_uno) and Game.missions.size() == Gameplay.MISSION_SLOTS)

	# LA LIBRETA: se abre, ensena las seis colecciones y los encargos, y cabe.
	g._open_libreta()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("la chapa LIBRETA abre su panel", g._libreta != null)
	if g._libreta != null:
		_check_cabe("la libreta no saca texto del panel", g._libreta, PANEL)
		_check_sin_encimarse("la libreta no pone texto encima de una chapa", g._libreta)
		_check("la libreta ensena las colecciones", _dice(g._libreta, "Cartas", true)
			and _dice(g._libreta, "Tesoros", true))
		# LAS COLECCIONES DE MASCOTAS: en la otra pagina del album, una por maquina.
		Game.pets = {}
		Game.pets_equipped = []
		for p in PetDB.pets_of("basic"):
			Game.pets[str(p["id"])] = 1
		var dinero_album: float = Game.album_bonus("money")
		_check("tener las seis mascotas de una maquina completa su coleccion",
			Game.set_complete("pets_basic") and not Game.set_complete("pets_gold")
			and Game.set_progress("pets_gold") == Vector2i(0, 6))
		_check("y da su bonus aunque no esten equipadas",
			Game.pets_equipped.is_empty() and dinero_album >= 0.10)
		g._libreta._set_page(1)
		await get_tree().process_frame
		_check("la otra pagina del album ensena las de mascotas",
			_dice(g._libreta, "Mascotas normales", true)
			and _dice(g._libreta, "Mascotas cósmicas", true))
		_check_cabe("la pagina de mascotas no saca texto del panel", g._libreta, PANEL)
		Game.pets = {}
		g._close_libreta()
		await get_tree().process_frame
	_check("y se cierra", g._libreta == null)
	Game.album = {}
	Game.skills = {}
	Game.missions = []
	Game._fill_missions()
	Game.items_changed.emit()

	await _check_autostore_y_ficha()
	await _check_ascension()

	# Y EL MENU NO SABE NADA DE ESTO. El menu que se ve al arrancar (y al salir de
	# la partida) no tiene hucha ni forma de abrirla: el rebirth se hace jugando, y
	# ahi se queda. Se mira al final porque cambiar de pantalla deja la partida sin
	# usar, y esto es lo ultimo que queda por comprobar.
	_main.show_menu()
	await get_tree().process_frame
	var inicio = _main._screen_host.get_child(0)
	_check("el menu ya no trae la hucha: no sabe abrir el rebirth",
		inicio != null and not inicio.has_method("_on_rebirth")
		and not inicio.has_method("_refresh_rebirth"))

	# Un guardado con ATAJOS y SIN FICHA (quitados del arbol) recupera sus monedas.
	Game._apply({"rebirth_coins": 1, "skills": {"qol_keys": 1, "qol_chaff": 1, "money": 1}})
	_check("los nodos quitados devuelven sus monedas al cargar",
		Game.rebirth_coins == 4 and Game.skill_owned("money")
		and not Game.skills.has("qol_keys"))

	# EL CAMINO DEL REBIRTH Y EL VIP.
	Game.skills = {}
	var pide := Game.rebirth_require()
	Game.money = LootDB.REBIRTH_REQUIRE
	var paga := Game.pending_rebirth_coins()
	var vip := Game.vip_mult()
	Game.skills = {"money": 1, "locker": 1, "require": 1, "coins": 1, "happy": 1, "vip": 1}
	_check("la REBAJA baja el requisito un 15 %",
		Game.rebirth_require() == roundi(pide * 0.85) and Game.money >= Game.rebirth_require())
	_check("y CADA REBIRTH PAGA MAS da una moneda de mas",
		Game.pending_rebirth_coins() == paga + 1)
	_check("y el PAGO VIP sube de x2 a x3",
		is_equal_approx(Game.vip_mult(), vip * 1.5) and is_equal_approx(Game.vip_mult(), 3.0))

	# LEYENDA: pide TODO el arbol, no se dibuja hasta tenerlo, da de todo y las
	# habilidades se recargan el doble de rapido.
	Game.skills = {}
	for id_todo in SkillTree.ids():
		if str(id_todo) != SkillTree.LEGEND and str(id_todo) != SkillTree.FACTORY:
			Game.skills[str(id_todo)] = 1
	_check("LEYENDA pide todo el arbol (con uno solo que falte no se abre)",
		not Game.skill_unlocked(SkillTree.LEGEND)
		and Game.skill_missing_req(SkillTree.LEGEND) == SkillTree.FACTORY
		and not RebirthPanel.node_shown(SkillTree.LEGEND)
		and RebirthPanel.node_shown("money"))
	Game.skills[SkillTree.FACTORY] = 1
	_check("y con todo comprado aparece", RebirthPanel.node_shown(SkillTree.LEGEND))
	var sin_leyenda := [Game.skill_bonus("money"), Game.skill_bonus("damage"),
		Game.skill_bonus("speed"), Game.skill_bonus("spikes")]
	Game.rebirth_coins = SkillTree.COST_LEGEND
	_check("y se compra", Game.buy_skill(SkillTree.LEGEND))
	_check("y da +100 % dinero y +50 % dano, velocidad y pinchos",
		is_equal_approx(Game.skill_bonus("money"), float(sin_leyenda[0]) + 1.0)
		and is_equal_approx(Game.skill_bonus("damage"), float(sin_leyenda[1]) + 0.5)
		and is_equal_approx(Game.skill_bonus("speed"), float(sin_leyenda[2]) + 0.5)
		and is_equal_approx(Game.skill_bonus("spikes"), float(sin_leyenda[3]) + 0.5))
	Game.skills[Gameplay.ABIL_CHARGE] = 1
	Game.cooldowns = {}
	Game.use_ability(Gameplay.ABIL_CHARGE)
	_check("y las habilidades recargan el doble de rapido",
		is_equal_approx(Game.ability_left(Gameplay.ABIL_CHARGE),
			float(Gameplay.ability(Gameplay.ABIL_CHARGE)["cooldown"]) * 0.5))
	Game.cooldowns = {}
	Game.charged_next = false
	_check("y LEYENDA es el nodo mas grande, y los finales de camino tambien crecen",
		SkillTree.scale_of(SkillTree.LEGEND) > SkillTree.scale_of("cap_damage")
		and SkillTree.scale_of("cap_damage") > 1.0
		and is_equal_approx(SkillTree.scale_of("money"), 1.0))
	# CADA CAMINO ACABA EN UN NODO GRANDE, que cuelga del ultimo del camino.
	var finales := {"cap_damage": "damage_3", "cap_speed": "speed_3",
		"cap_spikes": "spikes_3", "cap_rebirth": "coins", "cap_aim": "sweet",
		"cap_events": "golden"}
	var finales_ok := true
	for cap in finales:
		finales_ok = finales_ok and SkillTree.req_of(cap) == finales[cap] \
				and SkillTree.scale_of(cap) > 1.0
	_check("cada camino acaba en un nodo grande", finales_ok)
	# FABRICA: los Pinchos y el PC al empezar y lo automatico no se apaga.
	Game.skills = {SkillTree.FACTORY: 1}
	for i in Game.items.size():
		Game.items[i] = 0
	Game.auto_open = true
	Game.auto_buy = true
	Game.money = LootDB.REBIRTH_REQUIRE
	Game.do_rebirth()
	_check("con FABRICA la partida empieza con Pinchos y PC y abriendo y comprando sola",
		Game.has_item(LootDB.AUTO_ITEM_OPEN) and Game.has_item(LootDB.AUTO_ITEM_BUY)
		and Game.auto_open and Game.auto_buy)
	Game.auto_open = false
	Game.auto_buy = false

	# EL GUARDADO DE LAS PRUEBAS NO ES EL DE VERDAD, Y HAY COPIA.
	_check("las pruebas guardan en su propio fichero", Game.save_path == Game.TEST_SAVE_PATH)
	Game.money = 12345
	Game.save_game()
	Game.money = 999
	Game.save_game()
	var guardado_roto := FileAccess.open(Game.save_path, FileAccess.WRITE)
	guardado_roto.store_string("{esto no es json")
	guardado_roto.close()
	Game.load_game()
	_check("con el guardado roto se carga la copia", Game.money == 12345)

	# CON EL JUEGO CERRADO NO SE GANA NADA (se quito a proposito): cargar un
	# guardado deja el dinero tal cual estaba.
	Game.items[LootDB.item_index("pinchos")] = 1
	Game.money = 777
	Game.save_game()
	Game.money = 0
	Game.load_game()
	_check("con el juego cerrado no se gana nada", Game.money == 777)

	# REINICIAR (Ajustes): borra el progreso, se queda con los ajustes y deja
	# una copia del guardado borrado.
	Game.music_volume = 0.33
	Game.money = 999999
	Game.save_game()
	var copia := Game.save_path.get_basename() + "_borrada.json"
	await Game.reset_progress()
	_check("reiniciar vuelve al dinero inicial", Game.money == Game.START_MONEY)
	_check("reiniciar se queda con el volumen", is_equal_approx(Game.music_volume, 0.33))
	_check("reiniciar deja una copia del guardado", FileAccess.file_exists(copia))
	if FileAccess.file_exists(copia):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(copia))

	# Un rasgado por material: cada tipo de botin tiene el suyo en el indice.
	for row in LootDB.LOOT_KINDS:
		_check("hay rasgado para %s" % row["id"],
				Sound.stream("sfx_rip_" + str(row["id"])) != null)

	await _check_market()
	await _check_auction()
	_check_records()

	print("")
	if _fails.is_empty():
		print("HUMO: todo correcto.")
	else:
		print("HUMO: %d fallos -> %s" % [_fails.size(), str(_fails)])
	# Al parar una voz, quien suelta su WAV es el hilo de audio. Si se sale en el
	# mismo frame, el motor avisa de recursos sin soltar al salir. Ver
	# Sound.stop_all(). El juego de verdad lo hace en Game._on_close().
	Sound.stop_all()
	# Tiempo REAL, no frames: en headless un frame dura casi nada y el hilo de
	# audio mezcla por su cuenta, asi que tres frames no le dan ni una vuelta.
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if _fails.is_empty() else 1)



## EL AUTO GUARDAR, LA FICHA SOLO PARA LO BUENO Y LOS ENCARGOS DE GUARDAR.
func _check_autostore_y_ficha() -> void:
	var g = _main._current
	# --- el filtro: tipo, nota y rareza, las tres a la vez ---
	Game.skills = {}
	_check("sin la mejora el auto guardar no se enciende",
		not Game.set_autostore(true) and not Game.autostore_active())
	Game.skills = {"money": 1, SkillTree.QOL_AUTOSTORE: 1}
	_check("con la mejora si", Game.set_autostore(true) and Game.autostore_active())
	Game.autostore_kinds = ["vinyls"]
	Game.autostore_grades = [2, 10]
	Game.autostore_rarities = ["common"]
	var vinilo := {"kind": "vinyls", "grade": 2, "rarity": "common", "value": 10}
	_check("guarda lo que cumple las tres filas", Game.autostore_wants(vinilo))
	_check("y no si falla la nota (notas sueltas, no un minimo)",
		not Game.autostore_wants({"kind": "vinyls", "grade": 5, "rarity": "common"}))
	_check("ni si falla el tipo",
		not Game.autostore_wants({"kind": "cards", "grade": 2, "rarity": "common"}))
	_check("ni si falla la rareza",
		not Game.autostore_wants({"kind": "vinyls", "grade": 10, "rarity": "rare"}))
	Game.autostore_toggle("grades", 5)
	_check("cada boton enciende su nota", Game.autostore_has("grades", 5))
	# Lo que se quiere va al inventario y lo demas se vende, sin ficha.
	Game.inventory.clear()
	var dinero: int = Game.money
	g._autostore(vinilo)
	_check("el auto guardar mete en el inventario lo que pide el filtro",
		Game.inventory.size() == 1 and g._reveal == null)
	g._autostore({"kind": "cards", "grade": 2, "rarity": "common", "value": 10,
		"name": "X", "id": "x", "art": "loot_card_common_psa2"})
	_check("y vende lo demas", Game.inventory.size() == 1 and Game.money > dinero)
	Game.inventory.clear()
	Game.set_autostore(false)

	# --- el panel del filtro cabe entero ---
	# Con los cinco tipos (al llegar los JUGUETES) las chapas se salian del panel
	# por la derecha y ningun check lo veia: se monta y se mide aqui.
	var filtro := AutoStorePanel.new()
	_main.push_overlay(filtro)
	await _wait(0.4)
	_check_cabe("el filtro del auto guardar no saca nada del panel", filtro, PANEL)
	_check_sin_encimarse("y no pone texto encima de sus chapas", filtro)
	var chapas_fuera: Array = []
	for e in filtro._buttons:
		var marco := _marco_de_chapa(e["button"])
		if not PANEL.grow(1.0).encloses(marco):
			chapas_fuera.append("%s en %s" % [str(e["value"]), str(marco)])
	_check("y sus chapas caben enteras dentro del panel", chapas_fuera.is_empty())
	for f in chapas_fuera:
		print("         fuera: ", f)
	_main.pop_overlay(filtro)
	await get_tree().process_frame

	# --- la ficha: siempre, lo bueno o nunca ---
	Game.card_mode = "good"
	var comun := {"rarity": "common", "grade": 5}
	_check("en LO BUENO un comun de nota 5 no saca ficha", not Game.card_worth(comun))
	_check("en LO BUENO sale con lo epico y lo legendario, sea cual sea la nota",
		Game.card_worth({"rarity": "epic", "grade": 1})
		and Game.card_worth({"rarity": "legendary", "grade": 2}))
	_check("y no con un raro ni con una nota 10 comun",
		not Game.card_worth({"rarity": "rare", "grade": 9})
		and not Game.card_worth({"rarity": "common", "grade": 10}))
	Game.card_mode = "never"
	_check("en NUNCA no sale ni lo legendario",
		not Game.card_worth({"rarity": "legendary", "grade": 10}))
	Game.card_mode = "always"

	# --- la ficha no se cierra en su primer medio segundo ---
	RevealCard.arm_delay_ms = 500
	var ficha := RevealCard.new()
	ficha.show_item(LootDB.roll_pack(RandomNumberGenerator.new(), "cards"))
	var cerrada := [false]
	ficha.resolved.connect(func(_a): cerrada[0] = true)
	_main.push_overlay(ficha)
	await get_tree().process_frame
	ficha._sell()
	ficha._store()
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	ficha._gui_input(click)
	_check("la ficha recien salida no hace caso a los clics", not cerrada[0])
	await get_tree().create_timer(0.55).timeout
	ficha._gui_input(click)
	_check("y un clic fuera de los botones ya no la cierra", not cerrada[0])
	ficha._sell()
	_check("pero pasado el medio segundo VENDER si", cerrada[0])
	RevealCard.arm_delay_ms = 0
	if is_instance_valid(ficha):
		_main.pop_overlay(ficha)

	# --- los encargos: GUARDA con nota exacta y el premio segun lo dificil ---
	var rng := RandomNumberGenerator.new()
	var fila: Dictionary = {}
	for t in Gameplay.MISSION_TYPES:
		if str(t["type"]) == "store":
			fila = t
	var m := Gameplay.make_mission(rng, fila, 10000)
	_check("el encargo de guardar pide tipo y nota", str(m["kind"]) != "" and int(m["grade"]) >= 1)
	var otra_nota := int(m["grade"]) % LootDB.GRADE_MAX + 1
	Gameplay.mission_step(m, "store", otra_nota, str(m["kind"]))
	_check("y otra nota no cuenta", int(m["progress"]) == 0)
	Gameplay.mission_step(m, "store", int(m["grade"]), str(m["kind"]))
	_check("y la suya si", int(m["progress"]) == 1)
	var facil := Gameplay.mission_reward({"type": "store", "goal": 1, "grade": 4}, 10000)
	var dificil := Gameplay.mission_reward({"type": "store", "goal": 1, "grade": 10}, 10000)
	_check("un PSA 10 paga mas que un PSA 4 (%d contra %d)" % [dificil, facil], dificil > facil)
	_check("y abrir 25 sobres mas que abrir 10 de un tipo",
		Gameplay.mission_reward({"type": "open_any", "goal": 25}, 10000)
		> Gameplay.mission_reward({"type": "open_kind", "goal": 10}, 10000))
	_check("el texto del encargo lo dice",
		Gameplay.mission_text({"type": "store", "goal": 2, "kind": "vinyls", "grade": 3})
		== "Guarda 2 vinilos con PSA 3")
	# Guardar de verdad (Game.store) es lo que lo cumple.
	Game.missions = [{"type": "store", "goal": 1, "progress": 0, "kind": "cards",
		"grade": 3, "reward": 777}]
	var antes: int = Game.money
	Game.store({"kind": "cards", "grade": 3, "rarity": "common", "value": 1})
	_check("guardar la carta PSA 3 cumple el encargo y lo cobra",
		Game.money == antes + 777)
	Game.inventory.clear()
	Game.missions = []
	Game._fill_missions()
	Game.skills = {}


## LA ASCENSION: el boton sale con el arbol entero, lo borra todo, da un punto y
## HYPER multiplica el dinero x3. Deja la partida como la encontro (sin arbol).
func _check_ascension() -> void:
	var g = _main._current
	Game.skills = {}
	Game.ascensions = 0
	Game.ascension_points = 0
	Game.asc_skills = {}
	g._open_rebirth()
	await get_tree().process_frame
	_check("sin el arbol entero no sale el boton de ASCENSION",
		g._rebirth != null and not g._rebirth._asc.visible)
	for id in SkillTree.ids():
		Game.skills[str(id)] = SkillTree.levels_of(str(id))
	Game.rebirth_coins = 7
	Game.money = 123456
	Game.album = {"x": 1}
	g._rebirth.refresh()
	_check("con el arbol entero si sale", Game.tree_maxed() and g._rebirth._asc.visible)
	g._rebirth._on_ascension()
	await get_tree().process_frame
	_check("y abre la pantalla morada (y cierra la del rebirth)",
		g._ascension != null and g._rebirth == null)
	var asc = g._ascension
	_check_cabe("la ascension no saca nada del panel", asc, PANTALLA)
	asc._on_ascend()
	_check("la primera pulsacion de ASCENDER solo avisa",
		Game.ascensions == 0 and Game.tree_maxed())
	asc._on_ascend()
	_check("la segunda lo borra TODO y da un punto",
		Game.ascensions == 1 and Game.ascension_points == 1 and Game.skills.is_empty()
		and Game.rebirth_coins == 0 and Game.rebirth_count == 0 and Game.album.is_empty()
		and Game.money == Game.START_MONEY)
	_check("ya ascendido el boton sigue saliendo aunque el arbol este vacio",
		Game.ascension_shown() and not Game.can_ascend())
	var antes := Game.value_multiplier()
	asc._on_buy("hyper")
	_check("HYPER cuesta el punto y da x3 de dinero",
		Game.asc_owned("hyper") and Game.ascension_points == 0
		and is_equal_approx(Game.value_multiplier(), antes * 3.0))
	var guardado := Game.to_dict()
	Game.asc_skills = {}
	Game._apply(JSON.parse_string(JSON.stringify(guardado)))
	_check("la ascension se guarda y se carga", Game.asc_owned("hyper") and Game.ascensions == 1)
	g._close_ascension()
	await get_tree().process_frame
	_check("y la pantalla morada se cierra", g._ascension == null)
	await _check_mascotas()
	await _check_telarana()
	await _check_tienda_pro()
	Game.ascensions = 0
	Game.asc_skills = {}
	Game.asc_off = []


## LA TIENDA PRO: cuatro cajas mas caras que el techo de la tienda normal, con su
## dibujo y su botin, que solo salen (pestanas incluidas) tras haber ascendido.
func _check_tienda_pro() -> void:
	var g = _main._current
	var ascensiones: int = Game.ascensions
	var ultimo := LootDB.pack_at(LootDB.pack_count() - 1)
	var faltan: Array = []
	var margen_ok := true
	var precio := int(ultimo["price"])
	for p in LootDB.PRO_PACKS:
		var id := str(p["id"])
		for art in [str(p["art"]), str(p["art_open"])] + [1, 2, 3].map(
				func(k: int) -> String: return "%s_d%d" % [p["art"], k]):
			if Sprites.path_of(art) == "":
				faltan.append(art)
		for row in p["loot"]:
			for nota in range(1, 11):
				if Sprites.path_of("%s_psa%d" % [row["art"], nota]) == "":
					faltan.append("%s_psa%d" % [row["art"], nota])
		margen_ok = margen_ok and int(p["price"]) > precio \
			and absf(LootDB.pack_payout(id) / float(p["price"]) - LootDB.PRO_MARGIN) < 0.01
		precio = int(p["price"])
	_check("la tienda pro: cuatro cajas con todos sus dibujos (cerrada, abierta, dano y diez notas)",
		LootDB.PRO_PACKS.size() == 4 and faltan.is_empty())
	for f in faltan:
		print("         falta: ", f)
	_check("cada caja pro es mas cara que la anterior (y que JUGUETES MITO) y paga un 45 %",
		margen_ok)

	Game.ascensions = 0
	g._refresh_packs()
	_check("sin haber ascendido no salen las pestanas y se ve la tienda normal",
		not (g._pack_tabs[0]["hit"] as CanvasItem).visible and g._pack_scroll.visible
		and not g._pro_scroll.visible)
	await _empty_table(g)
	Game.money = 1_000_000_000
	g._buy_pack("gallery5")
	_check("y la caja pro no se puede comprar", g._elements.is_empty()
		and Game.money == 1_000_000_000)

	Game.ascensions = 1
	g._refresh_packs()
	_check("tras ascender salen las dos pestanas", (g._pack_tabs[1]["hit"] as CanvasItem).visible)
	g._set_pack_tab("pro")
	_check("y la de TIENDA PRO cambia a la lista pro", g._pro_scroll.visible
		and not g._pack_scroll.visible)
	var pestanas_dentro := true
	for t in g._pack_tabs:
		pestanas_dentro = pestanas_dentro and (g.PACK_ZONE as Rect2).grow(1.0).encloses(
			_visible(t["label"])) and (g.PACK_ZONE as Rect2).encloses(
			(t["back"] as Control).get_global_rect())
	_check("las pestanas caben en la columna", pestanas_dentro)
	g._buy_pack("gallery5")
	var caja = g._elements[0] if not g._elements.is_empty() else null
	_check("una caja pro se compra y cae en la mesa",
		caja != null and str(caja.pack["id"]) == "gallery5"
		and Game.money == 1_000_000_000 - Game.pack_price("gallery5"))
	var botin := LootDB.roll_pack(RandomNumberGenerator.new(), "vault5")
	_check("su botin es de su tipo y de escalon 5 para el armario",
		botin["kind"] == "toys" and int(botin["tier"]) == 5
		and LootDB.bonus_for(botin) > LootDB.bonus_for(botin.merged({"tier": 4}, true)))
	g._set_pack_tab("normal")
	await _empty_table(g)
	Game.money = Game.START_MONEY
	Game.ascensions = ascensiones
	g._refresh_packs()


## LA TELARANA DE LA ASCENSION: cada nodo pide el de dentro de su hilo, los de
## farm multiplican, Estrellas da mas puntos, Herencia salva cosas al ascender,
## los automaticos se encienden y apagan, y la pantalla lo ensena todo dentro.
## Se llama con HYPER comprado; deja la ascension como la encontro.
func _check_telarana() -> void:
	var g = _main._current
	var antes_asc: Dictionary = Game.asc_skills.duplicate()
	Game.asc_skills = {"hyper": true}
	Game.asc_off = []
	_check("la telarana: HYPER y seis hilos de cuatro anillos",
		AscensionTree.NODES.size() == 25 and AscensionTree.SPOKES.size() == 6)
	var huerfanos := 0
	for id in AscensionTree.ids():
		var req := AscensionTree.req_of(str(id))
		if str(id) != "hyper" and AscensionTree.node_by_id(req).is_empty():
			huerfanos += 1
		if Sprites.path_of(str(AscensionTree.node_by_id(str(id))["art"])) == "":
			huerfanos += 1
	_check("cada nodo pide uno que existe y tiene su dibujo", huerfanos == 0)
	Game.ascension_points = 10
	_check("el segundo anillo no se compra sin el primero",
		not Game.buy_asc("asc_money_2") and Game.ascension_points == 10)
	var dinero := Game.value_multiplier()
	_check("Bolsa cuesta 1 punto y da x1,5 de dinero", Game.buy_asc("asc_money_1")
		and Game.ascension_points == 9
		and is_equal_approx(Game.value_multiplier(), dinero * 1.5))
	_check("y el segundo anillo cuesta 2", Game.buy_asc("asc_money_2")
		and Game.ascension_points == 7)
	var requisito := Game.rebirth_require()
	Game.buy_asc("asc_rebirth_1")
	Game.buy_asc("asc_rebirth_2")
	_check("Atajo baja el requisito del rebirth un 30 %",
		Game.rebirth_require() == roundi(requisito * 0.7))
	Game.ascension_points = 20
	for id in ["asc_points_1", "asc_pet_slot", "asc_keep_album", "asc_keep_qol", "asc_seed",
			"asc_auto_abil", "asc_auto_tree", "asc_auto_rebirth"]:
		Game.buy_asc(id)
	_check("Collar da un hueco mas de mascota", Game.pet_slots() == PetDB.SLOTS + 1)

	# Ascender con la herencia comprada.
	for id in SkillTree.ids():
		Game.skills[str(id)] = SkillTree.levels_of(str(id))
	Game.album = {"loot_vinyl": 3}
	var puntos := Game.ascension_points
	var ganados := Game.do_ascension()
	_check("con Estrella doble ascender da 2 puntos",
		ganados == 2 and Game.ascension_points == puntos + 2)
	_check("Recuerdo guarda el album", Game.album.has("loot_vinyl"))
	_check("Herencia guarda la calidad de vida y las habilidades del arbol",
		Game.skill_owned(SkillTree.FACTORY) and Game.skill_owned("abil_charge")
		and not Game.skill_owned("damage"))
	_check("Semilla: la partida empieza con 250.000 mas y sin monedas de rebirth",
		Game.money == Game.START_MONEY + 250000 and Game.rebirth_coins == 0)
	# Lo que pide el rebirth con TODAS las rebajas (arbol y Atajo) tiene que
	# quedar por encima: si no, se reiniciaria en bucle sin jugar.
	var con_rebajas := roundi(LootDB.REBIRTH_REQUIRE * (1.0 - SkillTree.node_bonus(
		SkillTree.node_by_id("require"), "require") - SkillTree.node_bonus(
		SkillTree.node_by_id("cap_rebirth"), "require")) * 0.7)
	_check("y la Semilla no llega para un rebirth ni con todas las rebajas",
		Game.START_MONEY + SkillTree.START_BONUS + 250000 < con_rebajas)
	Game.rebirth_coins = 10

	# Los interruptores.
	_check("Jardinero empieza encendido", Game.asc_flag("auto_tree"))
	_check("y se apaga con su nodo", not Game.toggle_asc("asc_auto_tree")
		and not Game.asc_flag("auto_tree"))
	var guardado := Game.to_dict()
	Game.asc_off = []
	Game._apply(JSON.parse_string(JSON.stringify(guardado)))
	_check("el apagado se guarda", not Game.asc_flag("auto_tree") and Game.asc_owned("asc_auto_tree"))
	Game.toggle_asc("asc_auto_tree")
	_check("un nodo que no es interruptor no se apaga", not Game.toggle_asc("asc_money_1"))
	var monedas := Game.rebirth_coins
	var comprado := Game.auto_buy_skill()
	_check("Jardinero compra el nodo mas barato que se puede pagar",
		comprado == "money" and Game.skill_owned("money")
		and Game.rebirth_coins == monedas - SkillTree.cost_for("money", Game.ascensions))
	# Cada ascension encarece el arbol (SkillTree.ASC_COST_GROWTH): la LEYENDA
	# (15) cuesta 20 tras una y 25 tras dos (x1,30), y sin ascender lo de siempre.
	_check("cada ascension encarece el arbol del rebirth",
		SkillTree.cost_for(SkillTree.LEGEND, 0) == SkillTree.COST_LEGEND
		and SkillTree.cost_for(SkillTree.LEGEND, 1) == 20
		and SkillTree.cost_for(SkillTree.LEGEND, 2) == 25
		and Game.skill_cost(SkillTree.LEGEND) == SkillTree.cost_for(SkillTree.LEGEND, Game.ascensions))
	Game.money = Game.rebirth_require() * (Game.AUTO_REBIRTH_X - 1)
	_check("Bucle no reinicia antes del doble de monedas", not Game.auto_rebirth_ready())
	Game.money = Game.rebirth_require() * Game.AUTO_REBIRTH_X
	_check("y al doble si", Game.auto_rebirth_ready())
	var arbol_antes: Dictionary = Game.skills.duplicate()
	for id in SkillTree.ids():
		Game.skills[str(id)] = SkillTree.levels_of(str(id))
	_check("con el arbol del rebirth entero ya no reinicia solo", not Game.auto_rebirth_ready())
	Game.skills = arbol_antes
	Game.money = Game.START_MONEY

	# El cuarto anillo: LEGADO y PERFECCION.
	Game.ascension_points = 8
	_check("Legado cuesta 4 puntos", Game.buy_asc("asc_keep_locker")
		and Game.ascension_points == 4)
	var expuesto: Dictionary = LootDB.roll_item(RandomNumberGenerator.new(),
		str(LootDB.pack_at(0)["id"]))
	Game.locker = [expuesto]
	Game.money = Game.rebirth_require()
	Game.do_rebirth()
	_check("con Legado el rebirth no quita lo expuesto",
		(Game.locker + Game.inventory).has(expuesto))
	Game.locker = []
	Game.inventory = []
	Game.buy_asc("asc_auto_perfect")
	var gp_auto: TableElement = g._spawn_pack("electronics")
	await get_tree().process_frame
	gp_auto.start_opening()
	var perfectos := Game.perfect_hits
	gp_auto._charge = gp_auto._total * (gp_auto._ring.sweet_from + 0.001)
	gp_auto._process(0.0)
	_check("con Perfeccion el golpe sale solo y perfecto al llegar a la zona dorada",
		Game.perfect_hits == perfectos + 1)
	Game.toggle_asc("asc_auto_perfect")
	gp_auto._charge = gp_auto._total * (gp_auto._ring.sweet_from + 0.001)
	gp_auto._process(0.0)
	_check("y apagada ya no", Game.perfect_hits == perfectos + 1)
	await _empty_table(g)

	# La pantalla.
	g._open_ascension()
	await get_tree().process_frame
	var asc = g._ascension
	_check("la telarana pinta un hexagono por nodo (y la subasta, fuera)",
		asc._nodes.size() == 26 and asc._nodes.has(AscensionTree.AUCTION))
	_check_cabe("la telarana no saca nada de la pantalla", asc, PANTALLA)
	Game.ascension_points = 3
	asc._on_node_pressed("asc_hit_1")
	_check("pulsar un hexagono lo elige y no lo compra",
		asc._selected == "asc_hit_1" and not Game.asc_owned("asc_hit_1"))
	_check("y su ficha dice lo que da y cuanto cuesta",
		asc._card_name.text == "Fuerza" and asc._card_cost.text == "1 punto")
	var zoom_antes: float = asc.zoom()
	asc.set_zoom_step(0)
	_check("la telarana se aleja para verla entera", asc.zoom() < zoom_antes)
	var sitio: Vector2 = asc._offset
	asc._set_offset(sitio + Vector2(300, 0))
	_check("y se arrastra", asc._offset != sitio)
	asc.set_zoom_step(asc.ZOOM_START)
	asc._set_offset(asc.WEB_VIEW.size * 0.5)
	asc._on_node_pressed("asc_hit_1")
	_check("pulsarlo otra vez lo compra", Game.asc_owned("asc_hit_1"))
	asc._on_node_pressed("asc_auto_abil")
	asc._on_buy("asc_auto_abil")
	_check("el boton de un interruptor comprado lo apaga",
		not Game.asc_flag("auto_abil") and asc._card_btn_text == "Encender")
	g._close_ascension()
	await get_tree().process_frame

	# Con el Collar caben cuatro en el menu EQUIPAR, sin salirse. Cuatro de cuatro
	# stats distintos: son cuatro lineas en la nota de "Lo que te dan".
	var mascotas_antes: Dictionary = Game.pets.duplicate()
	var equipadas_antes: Array = Game.pets_equipped.duplicate()
	Game.pets = {"dog": 1, "cat": 1, "hamster": 1, "bunny": 1}
	Game.pets_equipped = ["dog", "cat", "hamster", "bunny"]
	g._open_pets()
	await get_tree().process_frame
	g._pets._open_equip()
	await get_tree().process_frame
	_check_cabe("el menu equipar con cuatro huecos no saca nada", g._pets._equip, PANEL_TIENDA)
	var nota := Rect2(PetPanel.MACHINE_CENTER.x - 270.0, PetPanel.TOTALS_Y - 34.0, 540, 90 + 40 * 4)
	var totales: Array = []
	for n in g._pets._equip.get_children():
		if n is Label and (n as Label).text.begins_with("+") and (n as Label).text.contains(" de "):
			totales.append(n)
	_check("las cuatro lineas de lo que dan caben en su nota", totales.size() == 4
		and _fuera(g._pets._equip, PANEL_TIENDA).is_empty()
		and totales.all(func(l: Label) -> bool: return nota.grow(1.0).encloses(_visible(l))))
	g._close_pets()
	Game.pets = mascotas_antes
	Game.pets_equipped = equipadas_antes
	await get_tree().process_frame

	Game.asc_skills = antes_asc
	Game.asc_off = []
	Game.skills = {}
	Game.album = {}
	Game.rebirth_coins = 0
	Game.ascension_points = 0


## LA TIENDA DE MASCOTAS: sale con HYPER, cada tirada cuesta 1 moneda de rebirth
## y sube un nivel, las mascotas dan dinero y monedas de rebirth, y no se pierden
## al ascender. Se llama con HYPER ya comprado.
func _check_mascotas() -> void:
	var g = _main._current
	_check("con HYPER sale la chapa de MASCOTAS", g._pets_btn.visible)
	g._refresh_top()
	var trofeo: Rect2 = g._leader_btn.get_global_rect()
	_check("el trofeo pasa a la izquierda de MASCOTAS sin pisar nada",
		trofeo.end.x < g._pets_btn.get_global_rect().position.x
		and g._locker_btn.get_global_rect().end.x < trofeo.position.x)
	Game.pets = {}
	Game.rebirth_coins = 0
	g._open_pets()
	await get_tree().process_frame
	var pp = g._pets
	_check("la chapa abre la tienda de mascotas", pp != null)
	_check_cabe("la tienda de mascotas no saca nada del panel", pp, PANTALLA)
	pp._on_roll()
	_check("sin monedas de rebirth no se tira", Game.pets.is_empty())
	Game.rebirth_coins = 3
	var dinero := Game.value_multiplier()
	var rebirth := Game.rebirth_multiplier()
	var id := Game.roll_pet()
	_check("una tirada cuesta 1 moneda y da una mascota de nivel 1",
		Game.rebirth_coins == 2 and Game.pet_level(id) == 1)
	_check("la mascota sube el dinero o las monedas de rebirth",
		Game.value_multiplier() > dinero or Game.rebirth_multiplier() > rebirth)
	_check("y como es nueva y hay hueco, se equipa sola", Game.pets_equipped == [id])
	_check("antes de tirar no hay revelado", pp._reveal == null)
	pp._on_roll()
	await get_tree().create_timer(2.6).timeout
	_check("la tirada se ve en grande en el centro de la pantalla",
		pp._reveal != null and pp._busy)
	pp._close_reveal()
	_check("y un clic la cierra", pp._reveal == null and not pp._busy)
	Game.rebirth_coins = 4
	pp._on_roll(pp.MULTI)
	_check("la x5 pide las cinco monedas", Game.rebirth_coins == 4 and pp._reveal == null)
	Game.rebirth_coins = 6
	var niveles := 0
	for v in Game.pets.values():
		niveles += int(v)
	pp._on_roll(pp.MULTI)
	var despues := 0
	for v in Game.pets.values():
		despues += int(v)
	_check("la x5 cobra 5 y sube 5 niveles", Game.rebirth_coins == 1 and despues == niveles + 5)
	await get_tree().create_timer(2.6).timeout
	_check("y al final sale el resumen de lo que ha salido",
		pp._reveal != null and pp._reveal_ready and pp._status.text.begins_with("Tirada x5"))
	pp._close_reveal()
	Game.rebirth_coins = 2
	Game.pets = {}
	for p in PetDB.pets_of("basic"):
		Game.pets[str(p["id"])] = PetDB.MAX_LEVEL
	_check("con todas al maximo ya no se tira", not Game.can_roll_pet()
		and Game.roll_pet() == "" and Game.rebirth_coins == 2)
	Game.pets_equipped = ["dog", "frog", "fox"]
	_check("las tres de dinero al maximo y equipadas: x3 de dinero",
		is_equal_approx(Game.pet_bonus("money"), 2.0))
	_check("las que no se equipan no dan nada", Game.pet_bonus("rebirth") == 0.0)
	_check("con los tres huecos llenos no se equipa otra",
		not Game.toggle_pet_equip("cat") and not Game.pet_equipped("cat"))
	_check("quitar una deja hueco y entonces si",
		Game.toggle_pet_equip("dog") and Game.toggle_pet_equip("cat")
		and Game.pets_equipped == ["frog", "fox", "cat"])
	_check("una que no se tiene no se equipa", Game.toggle_pet_equip("fox")
		and not Game.toggle_pet_equip("unicorn"))
	# EL MENU EQUIPAR: dentro de la tienda, con las que se tienen y los huecos.
	pp._open_equip()
	await get_tree().process_frame
	_check("EQUIPAR abre su menu encima de la tienda", pp._equip != null)
	_check_cabe("el menu EQUIPAR no saca nada del panel", pp._equip, PANTALLA)
	pp._on_equip_pressed("dog")
	_check("un clic en una mascota la equipa", Game.pet_equipped("dog"))
	pp._on_equip_pressed("fish")
	_check("con los huecos llenos avisa", Game.pets_equipped.size() == PetDB.SLOTS
		and not Game.pet_equipped("fish") and pp._equip_status.text.begins_with("Huecos"))
	pp._on_equip_pressed("dog")
	_check("y otro clic la quita", not Game.pet_equipped("dog"))
	pp._close_equip()
	_check("la X del menu vuelve a las maquinas", pp._equip == null)
	_check("hay cuatro maquinas de seis mascotas y las tres exclusivas de subasta",
		PetDB.MACHINES.size() == 5 and PetDB.PETS.size() == 27
		and PetDB.pets_of("cosmic").size() == 6 and PetDB.pets_of("auction").size() == 3)
	_check("las exclusivas de subasta no se tiran en ninguna maquina",
		not Game.can_roll_pet("auction"))
	Game.rebirth_coins = 9
	_check("la de oro cuesta 10 monedas", Game.roll_pet("gold") == "")
	Game.rebirth_coins = 10
	var oro := Game.roll_pet("gold")
	_check("y da una mascota de la maquina de oro",
		Game.rebirth_coins == 0 and str(PetDB.pet_by_id(oro)["machine"]) == "gold")
	Game.ascension_points = 1
	var astral := Game.roll_pet("cosmic")
	_check("la cosmica cuesta 1 punto de ascension",
		Game.ascension_points == 0 and str(PetDB.pet_by_id(astral)["machine"]) == "cosmic")
	var ids := {}
	for p in PetDB.PETS:
		ids[str(p["id"])] = true
		_check("la mascota %s tiene su dibujo propio" % p["id"],
			Sprites.tex(str(p["art"])) != null)
	_check("las 27 mascotas son distintas", ids.size() == 27)
	Game.pets = {"bear": 1, "hamster": 1, "owl": 1, "bunny": 1, "turtle": 1}
	# Las cinco a la vez (mas que los huecos) solo para medir que cada stat entra.
	Game.pets_equipped = Game.pets.keys()
	var golpe := Game.damage_multiplier()
	var carga := Game.charge_multiplier()
	var crit := Game.crit_chance()
	var suerte := Game.luck()
	Game.pets = {}
	_check("hay mascotas de dano, velocidad, critico y suerte",
		golpe > Game.damage_multiplier() and carga > Game.charge_multiplier()
		and is_equal_approx(crit - Game.crit_chance(), 0.01) and suerte > Game.luck())
	var antes_items := Game.items.duplicate()
	for i in LootDB.item_count():
		Game.items[i] = Game.item_max_level(i)
	Game.pets = {"robot": PetDB.MAX_LEVEL, "penguin": PetDB.MAX_LEVEL}
	var sin_tope := Game.raw_charge_time()
	_check("la carga no baja del tope, para que el perfecto se pueda acertar",
		sin_tope < Gameplay.MIN_CHARGE and is_equal_approx(Game.charge_time(), Gameplay.MIN_CHARGE))
	_check("y la velocidad que sobra se vuelve dano (mismo dano por segundo)",
		is_equal_approx(Game.speed_overflow(), Gameplay.MIN_CHARGE / sin_tope)
		and is_equal_approx(Game.damage_per_hit() / Game.charge_time(),
			LootDB.damage_per_hit(Game.items) * Game.damage_multiplier()
			/ Game.speed_overflow() / sin_tope))
	Game.items = antes_items
	Game.pets = {oro: 1, astral: 1}
	pp._step_page(-1)
	await get_tree().process_frame
	_check("la flecha pasa de pagina (y da la vuelta): la ultima es la de subasta",
		pp._page == 4 and pp._cells.has("rat") and not pp._roll.visible)
	_check_cabe("la pagina de subasta no saca nada del panel", pp, PANTALLA)
	pp._step_page(-1)
	await get_tree().process_frame
	_check("y antes esta la cosmica", pp._page == 3 and pp._cells.has("golem"))
	_check_cabe("la pagina cosmica no saca nada del panel", pp, PANTALLA)
	pp._step_page(2)
	Game.pets.erase(oro)
	Game.pets.erase(astral)
	Game.pets = {"dog": 2, "zzz": 4, "cat": 99}
	Game.pets_equipped = ["zzz", "dog", "dog", "fox", "cat"]
	Game._apply(JSON.parse_string(JSON.stringify(Game.to_dict())))
	_check("las mascotas se guardan limpias (sin inventadas y con el nivel al tope)",
		Game.pets == {"dog": 2, "cat": PetDB.MAX_LEVEL})
	_check("y las equipadas tambien (solo las que se tienen, sin repetir)",
		Game.pets_equipped == ["dog", "cat"])
	var viejo: Dictionary = Game.to_dict()
	viejo.erase("pets_equipped")
	Game._apply(JSON.parse_string(JSON.stringify(viejo)))
	_check("un guardado de antes de equipar equipa las que tenga",
		Game.pets_equipped.size() == 2 and Game.pet_equipped("dog") and Game.pet_equipped("cat"))
	g._close_pets()
	await get_tree().process_frame
	_check("y la tienda de mascotas se cierra", g._pets == null)
	for id2 in SkillTree.ids():
		Game.skills[str(id2)] = SkillTree.levels_of(str(id2))
	Game.do_ascension()
	_check("las mascotas sobreviven a la ascension",
		Game.pets == {"dog": 2, "cat": PetDB.MAX_LEVEL} and Game.pets_equipped.size() == 2)
	Game.ascension_points = 0
	Game.pets = {}


## LA CLASIFICACION (Game.records, LeaderboardPanel): los tiempos del primer
## rebirth y la primera ascension, los maximos, el guardado y los guardados viejos.
func _check_records() -> void:
	var antes: Dictionary = Game.to_dict()
	Game.hard_reset()
	_check("records: de cero, todavia no", LeaderboardPanel.value_text("first_rebirth") == "Todavía no"
		and int(Game.records["money"]) == 0)
	Game.total_seconds = 3725.0
	Game.money = LootDB.REBIRTH_REQUIRE * 2
	Game._note_records()
	Game.do_rebirth()
	Game._note_records()
	_check("records: el primer rebirth guarda el tiempo y el dinero maximo se queda",
		float(Game.records["first_rebirth"]) == 3725.0
		and int(Game.records["money"]) == LootDB.REBIRTH_REQUIRE * 2
		and Game.money < LootDB.REBIRTH_REQUIRE
		and LeaderboardPanel.value_text("first_rebirth") == "1 h 02 min")
	Game.total_seconds = 9000.0
	Game.money = LootDB.REBIRTH_REQUIRE * 2
	Game.do_rebirth()
	_check("records: el segundo rebirth no lo pisa", float(Game.records["first_rebirth"]) == 3725.0)
	_check("records: formato del tiempo", LeaderboardPanel.time_text(45.0) == "45 s"
		and LeaderboardPanel.time_text(750.0) == "12 min 30 s")
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	Game.hard_reset()
	Game._apply(d)
	_check("records: se guardan", float(Game.records["first_rebirth"]) == 3725.0
		and Game.total_seconds == 9000.0)
	d.erase("records")
	d["ascensions"] = 1
	Game.hard_reset()
	Game._apply(d)
	_check("records: guardado de antes, ya ascendido -> sin dato, no 'todavia no'",
		LeaderboardPanel.value_text("first_ascension") == "Sin dato"
		and LeaderboardPanel.value_text("first_rebirth") == "Sin dato")
	Game.hard_reset()
	Game._apply(antes)


## EL MERCADO NEGRO (BlackMarket, Game.market_*): el nodo, la furgoneta, las cajas
## y el guardado. Solo la logica: el panel se prueba aparte.
func _check_market() -> void:
	var antes: Dictionary = Game.to_dict()
	Game.hard_reset()
	_check("mercado: barato (3-5), cerca del centro y LEYENDA lo pide como a todos",
		SkillTree.reqs_of(SkillTree.LEGEND).has(SkillTree.MARKET)
		and SkillTree.reqs_of(SkillTree.MARKET) == ["abil_frenzy"]
		and int(SkillTree.node_by_id(SkillTree.MARKET)["cost"]) >= 3
		and int(SkillTree.node_by_id(SkillTree.MARKET)["cost"]) <= 5
		and RebirthPanel.node_shown(SkillTree.MARKET))
	_check("mercado: sin el nodo la furgoneta no llega",
		Game.market_step(9999.0) == "" and not Game.van_here())
	Game.market_unlocked = true
	Game.market_next = 1.0
	_check("mercado: con el nodo llega cuando toca el reloj",
		Game.market_step(2.0) == "llega" and Game.van_here()
		and Game.market_next >= BlackMarket.VAN_EVERY.x and Game.market_next <= BlackMarket.VAN_EVERY.y)
	var caja := "bm_box_carton"
	Game.money = Game.box_price(caja) - 1
	_check("mercado: sin dinero no se compra", not Game.can_buy_box(caja) and Game.buy_box(caja).is_empty())
	Game.money = Game.box_price(caja) * 3
	var dinero := Game.money
	var r := Game.buy_box(caja)
	_check("mercado: comprar cobra la caja y saca algo",
		not r.is_empty() and int(r["price"]) == Game.box_price(caja)
		and Game.money == dinero - int(r["price"]) - int(r["loss"])
		and (str(r["outcome"]) == "raid" or not (r["item"] as Dictionary).is_empty()))
	_check("mercado: cada caja una vez por visita", not Game.can_buy_box(caja))
	# El precio va por el sobre mas caro comprado.
	var barato := Game.box_price(caja)
	Game.note_pack_bought("toys3", int(LootDB.pack_by_id("toys3")["price"]))
	_check("mercado: la caja sube con el sobre mas caro comprado",
		Game.box_price(caja) == roundi(float(LootDB.pack_by_id("toys3")["price"]) * 4.0)
		and Game.box_price(caja) > barato)
	# La rueda de cada caja: la media, las redadas con tope y los objetos bien hechos.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bien := true
	for box in BlackMarket.BOXES:
		var suma := 0.0
		var n := 4000
		for i in n:
			var o := BlackMarket.open_box(rng, box, 1000, 1.0, 10000, 3)
			if str(o["outcome"]) == "raid":
				bien = bien and int(o["loss"]) <= roundi(10000.0 * BlackMarket.RAID_CAP) and int(o["loss"]) > 0
				continue
			var it: Dictionary = o["item"]
			bien = bien and int(it["value"]) > 0 and LootDB.kind_ids().has(str(it["kind"])) \
				and int(it["grade"]) >= 1 and int(it["grade"]) <= 10 and int(it["tier"]) == 3 \
				and str(it["art"]).ends_with("_psa%d" % int(it["grade"])) \
				and str(it["rarity"]) == str(BlackMarket.OUTCOME_RARITY[str(o["outcome"])])
			suma += float(it["value"]) / 1000.0
		# La nota no cambia la media: lo que sale se parece a expected_mult.
		var media := suma / float(n)
		bien = bien and absf(media - BlackMarket.expected_mult(box)) < 0.12 * BlackMarket.expected_mult(box)
	_check("mercado: las cajas pagan lo que dicen de media y la redada no pasa del tope", bien)
	# Se va, y vuelve con el estante lleno.
	_check("mercado: la furgoneta se va al acabar su rato",
		Game.market_step(BlackMarket.VAN_LIFE + 1.0) == "se_va" and not Game.van_here()
		and Game.van_sold.is_empty())
	# Para siempre: ni el rebirth ni la ascension lo quitan, y se guarda.
	Game.market_next = 123.0
	for id in SkillTree.ids():
		Game.skills[str(id)] = SkillTree.levels_of(str(id))
	Game.do_ascension()
	_check("mercado: es para siempre (la ascension no lo quita ni para el reloj)",
		Game.market_open() and Game.skill_owned(SkillTree.MARKET)
		and is_equal_approx(Game.market_next, 123.0))
	Game.van_left = 30.0
	Game.van_sold = ["bm_box_metal", "inventada"]
	Game._apply(JSON.parse_string(JSON.stringify(Game.to_dict())))
	_check("mercado: se guarda (y sin cajas inventadas)", Game.market_unlocked
		and is_equal_approx(Game.van_left, 30.0) and Game.van_sold == ["bm_box_metal"])
	# El maletin: comprar abre la caja al momento y lo que sale se guarda.
	Game.van_left = 60.0
	Game.van_sold = []
	Game.inventory = []
	Game.money = Game.box_price("bm_box_carton") * 10
	var panel := BlackMarketPanel.new()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	var intentos := 0
	var guardado_ok := false
	# Se repite si sale una redada (la Caja sin marca no tiene, pero por si acaso).
	while intentos < 3 and not guardado_ok:
		Game.van_sold = []
		panel._on_box("bm_box_carton")
		await get_tree().create_timer(0.8).timeout
		if panel._result != null and not (panel._pending["item"] as Dictionary).is_empty():
			panel._keep()
			guardado_ok = Game.inventory.size() == 1 and panel._result == null
		intentos += 1
	_check("mercado: el maletin abre la caja y guarda lo que sale", guardado_ok
		and Game.van_sold.has("bm_box_carton"))
	_check("mercado: el maletin cabe en la pantalla", panel.size == Vector2(1920, 1080))
	panel._on_box("bm_box_carton")
	_check("mercado: la misma caja no se vende dos veces", panel._result == null
		and not panel._busy)
	panel.queue_free()
	Game.hard_reset()
	_check("mercado: empezar de cero lo quita", not Game.market_open())
	Game._apply(antes)


## LAS SUBASTAS (Auction): el hexagono fuera de la telaraña, la furgoneta VIP, la
## puja contra los rivales, cada lote, las pociones, los miticos en el armario, el
## sello, el guardado y la sala.
func _check_auction() -> void:
	var antes: Dictionary = Game.to_dict()
	Game.hard_reset()
	var nodo := AscensionTree.node_by_id(AscensionTree.AUCTION)
	_check("subasta: el hexagono esta fuera de la telaraña, cuesta 3 y no pide nada",
		not nodo.is_empty() and AscensionTree.cost_of(AscensionTree.AUCTION) == 3
		and AscensionTree.req_of(AscensionTree.AUCTION) == ""
		and not AscensionTree.ids().has(AscensionTree.AUCTION) and AscensionTree.NODES.size() == 25)
	_check("subasta: sin el hexagono no llega la furgoneta",
		Game.auction_step(99999.0) == "" and not Game.auction_here())
	Game.ascension_points = 3
	_check("subasta: se compra con 3 puntos sin tener HYPER",
		Game.buy_asc(AscensionTree.AUCTION) and Game.auction_open() and Game.ascension_points == 0)
	Game.auction_next = 1.0
	_check("subasta: la furgoneta VIP llega con su reloj (unos 18 min) y trae un lote",
		Game.auction_step(2.0) == "llega" and Game.auction_here()
		and Game.auction_next >= Auction.VAN_EVERY.x and Game.auction_next <= Auction.VAN_EVERY.y
		and not Auction.lot_by_id(Game.auction_lot).is_empty())
	_check("subasta: su reloj es otro que el de la negra", not Game.van_here())

	# La puja, a mano: precio de salida, +10 %, el reloj y los topes de los rivales.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var a := Auction.create(rng, Auction.lot_by_id("seal"), 1000)
	_check("subasta: empieza en el precio de salida, sin nadie y con 20 s",
		a.price == 1000 and a.leader == "" and a.next_bid() == 1000
		and is_equal_approx(a.time_left, Auction.CLOCK) and a.rivals.size() == 2)
	_check("subasta: sin dinero no se puja", not a.player_bid(999))
	_check("subasta: pujar te pone primero", a.player_bid(5000) and a.leader == "tu"
		and a.price == 1000 and a.next_bid() == 1100)
	_check("subasta: no se puja contra uno mismo", not a.player_bid(5000))
	a.time_left = 3.0
	a._bid("La Duquesa")
	_check("subasta: cada puja suma 5 s al reloj (sin pasar de 20)",
		is_equal_approx(a.time_left, 8.0) and a.price == 1100)
	a.time_left = 18.0
	a._bid("tu")
	_check("subasta: y el reloj no pasa de 20", is_equal_approx(a.time_left, Auction.CLOCK))
	# Hasta el final: los rivales se retiran en su tope y alguien gana.
	var b := Auction.create(rng, Auction.lot_by_id("seal"), 1000)
	var pasos := 0
	while not b.done and pasos < 10000:
		b.step(0.1)
		pasos += 1
	var tope := 0
	for r in b.rivals:
		tope = maxi(tope, int(r["cap"]))
	_check("subasta: sin ti la gana un rival por debajo de su tope y se acaba",
		b.done and b.leader != "tu" and b.leader != "" and b.price <= tope
		and not b.won())
	var rata := Auction.create(rng, Auction.lot_by_id("seal"), 1000, 0.5)
	_check("subasta: la Rata baja el tope de los rivales",
		int(rata.rivals[0]["cap"]) <= roundi(1000.0 * Auction.RIVAL_CAP.y * 0.5))

	# Ganar cada lote: se cobra la puja y se entrega.
	for lot_id in ["potion_money", "seal", "mythic", "egg"]:
		var w := Auction.create(rng, Auction.lot_by_id(lot_id), 500)
		w.player_bid(10000)
		w.rivals = []
		while not w.done:
			w.step(1.0)
		Game.money = 10000
		var res := Game.auction_win(w)
		_check("subasta: ganar «%s» cobra la puja y lo entrega" % lot_id,
			not res.is_empty() and Game.money == 10000 - w.price)
	_check("subasta: la pocion va al estante", Game.potion_count("money") == 1)
	_check("subasta: el sello se guarda", Game.seals == 1)
	_check("subasta: el mitico se guarda con su nota", Game.mythics.size() == 1)
	var mascota := ""
	for id in ["crow", "raccoon", "rat"]:
		if Game.pet_level(id) > 0:
			mascota = id
	_check("subasta: el huevo da una de las tres exclusivas (y se equipa sola)",
		mascota != "" and Game.pet_equipped(mascota))
	var perdida := Auction.create(rng, Auction.lot_by_id("seal"), 500)
	perdida._bid("La Duquesa")
	perdida.done = true
	var dinero := Game.money
	_check("subasta: perder no cuesta nada", Game.auction_win(perdida).is_empty()
		and Game.money == dinero)

	# Las pociones: se toman del estante, duran y dos iguales suman tiempo.
	var sin := Game.value_multiplier()
	_check("subasta: tomar la pocion de dinero la gasta y dobla el dinero",
		Game.drink_potion("money") and Game.potion_count("money") == 0
		and is_equal_approx(Game.value_multiplier(), sin * Auction.POTION_MONEY))
	_check("subasta: sin pociones no se toma", not Game.drink_potion("money"))
	Game.potions["money"] = 1
	Game.drink_potion("money")
	_check("subasta: dos iguales suman tiempo", is_equal_approx(float(Game.potion_left["money"]),
		float(Auction.POTIONS["money"]["seconds"]) * 2.0))
	Game._tick_play(9999.0)
	_check("subasta: y se acaban", not Game.potion_active("money")
		and is_equal_approx(Game.value_multiplier(), sin))
	var furia := Game.damage_multiplier()
	Game.potion_left["fury"] = 10.0
	_check("subasta: la Furia triplica el daño",
		is_equal_approx(Game.damage_multiplier(), furia * Auction.POTION_FURY))
	Game.potion_left = {}
	Game.money = LootDB.REBIRTH_REQUIRE * 2
	var monedas := Game.pending_rebirth_coins()
	Game.potion_left["rain"] = 10.0
	_check("subasta: la Lluvia de monedas da x1,5 monedas al reiniciar",
		Game.pending_rebirth_coins() == roundi(float(monedas) * Auction.POTION_RAIN))
	Game.potion_left = {}

	# Los miticos: en el armario ocupan un hueco normal y se colocan solos.
	Game.mythics = {}
	Game.mythic_off = []
	Game.locker = []
	Game.items[LootDB.item_index("armario")] = 0
	var mit := Auction.mythic_item(Auction.mythic_by_kind("cards"), 8, 1000)
	Game._give_mythic(mit)
	_check("subasta: sin armario el mitico espera", Game.mythics_active().is_empty()
		and Game.mythics_shown().size() == 1)
	Game.items[LootDB.item_index("armario")] = 1
	_check("subasta: con un hueco se coloca solo y cuenta en el armario",
		Game.mythics_active().size() == 1 and not Game.locker_free()
		and Game.kind_bonus("cards") > 0.0)
	var normal := mit.duplicate()
	normal.erase("mythic")
	_check("subasta: un mitico vale 2,5 veces su legendario en el armario",
		is_equal_approx(LootDB.bonus_for(mit), LootDB.bonus_for(normal) * Auction.MYTHIC_LOCKER))
	Game.toggle_mythic("cards")
	_check("subasta: se puede quitar del armario (y no se pierde)",
		Game.mythics_active().is_empty() and Game.locker_free() and Game.mythics.has("cards"))
	Game.toggle_mythic("cards")
	var peor := Auction.mythic_item(Auction.mythic_by_kind("cards"), 3, 1000)
	var r := Game._give_mythic(peor)
	_check("subasta: un mitico repetido peor se vende y se queda el mejor",
		int(r["sold"]) > 0 and int(Game.mythics["cards"]["grade"]) == 8)
	var mejor := Auction.mythic_item(Auction.mythic_by_kind("cards"), 10, 1000)
	Game._give_mythic(mejor)
	_check("subasta: y uno mejor sustituye al que tenias",
		int(Game.mythics["cards"]["grade"]) == 10)
	Game.money = LootDB.REBIRTH_REQUIRE * 2
	Game.do_rebirth()
	Game.items[LootDB.item_index("armario")] = 2
	_check("subasta: el mitico no se pierde con el rebirth y vuelve a su hueco",
		Game.mythics.has("cards") and Game.mythics_active().size() == 1)

	# El sello: +1 a la nota (con su dibujo) y no pasa de 10.
	Game.seals = 2
	Game.mythics["cards"] = Auction.mythic_item(Auction.mythic_by_kind("cards"), 9, 1000)
	_check("subasta: el sello sube la nota del mitico y su dibujo",
		Game.use_seal_on_mythic("cards") and int(Game.mythics["cards"]["grade"]) == 10
		and str(Game.mythics["cards"]["art"]) == "loot_myth_cards_psa10" and Game.seals == 1)
	_check("subasta: no pasa de 10", not Game.use_seal_on_mythic("cards") and Game.seals == 1)
	for m in Auction.MYTHICS:
		for g in range(1, 11):
			if Sprites.tex("%s_psa%d" % [m["art"], g]) == null:
				_check("subasta: falta el dibujo %s_psa%d" % [m["art"], g], false)
	for art in ["tree_vip_van", "tree_asc_auction", "tree_auction_mythic", "tree_auction_seal",
			"tree_auction_blind", "tree_auction_egg", "tree_auction_rival_a",
			"tree_auction_rival_b", "tree_auction_rival_c"] + Auction.POTION_ORDER.map(
				func(id): return str(Auction.POTIONS[id]["art"])):
		_check("subasta: hay dibujo para %s" % art, Sprites.tex(str(art)) != null)

	# El guardado: lo ganado no se pierde ni al ascender.
	Game.potions = {"fury": 2}
	Game.potion_left = {"luck": 50.0}
	Game.auction_left = 30.0
	Game.auction_lot = "blind"
	Game._apply(JSON.parse_string(JSON.stringify(Game.to_dict())))
	_check("subasta: se guarda (pociones, miticos, sellos y la furgoneta)",
		Game.potion_count("fury") == 2 and Game.potion_active("luck") and Game.seals == 1
		and Game.mythics.has("cards") and bool(Game.mythics["cards"]["mythic"])
		and Game.auction_here() and Game.auction_lot == "blind")
	for id in SkillTree.ids():
		Game.skills[str(id)] = SkillTree.levels_of(str(id))
	Game.do_ascension()
	_check("subasta: ascender no quita lo ganado ni el hexagono",
		Game.mythics.has("cards") and Game.potion_count("fury") == 2 and Game.auction_open())

	# La sala: abre, se puja con el boton y al cerrar la furgoneta se va.
	Game.auction_left = 60.0
	Game.auction_done = false
	Game.auction_lot = "seal"
	Game.money = 1_000_000_000
	var sala := AuctionPanel.new(Game.auction_start())
	get_tree().root.add_child(sala)
	await get_tree().process_frame
	_check("subasta: una subasta por visita", Game.auction_start() == null)
	sala._on_bid()
	_check("subasta: el boton puja", sala.auction.leader == "tu")
	_check_cabe("subasta: la sala cabe en la pantalla", sala, PANTALLA)
	sala.auction.rivals = []
	sala.auction.time_left = 0.05
	var sellos := Game.seals
	await get_tree().create_timer(0.2).timeout
	_check("subasta: al acabar sale el sello y se entrega el lote",
		sala._ended and Game.seals == sellos + 1)
	sala.queue_free()
	Game.auction_finished()
	_check("subasta: al salir la furgoneta se va", not Game.auction_here())
	Game.hard_reset()
	_check("subasta: empezar de cero lo quita todo", not Game.auction_open()
		and Game.mythics.is_empty() and Game.potions.is_empty() and Game.seals == 0)
	Game._apply(antes)
