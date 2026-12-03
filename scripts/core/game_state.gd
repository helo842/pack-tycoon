# Game - el estado del juego. Es un autoload (ver project.godot), asi que vive
# durante toda la sesion y no depende de que pantalla este puesta.
#
# Guarda en user://packtycoon.json (con copia en .bak; las pruebas en otro
# fichero, ver TEST_SAVE_PATH). Se guarda al salir y cada 30 segundos si ha
# cambiado algo, no en cada venta: escribir el fichero en cada operacion ralentiza
# el juego en cuanto se tienen 200 objetos.
extends Node

signal money_changed(value: int)
signal inventory_changed()
## El armario ha cambiado: algo ha entrado o ha salido de una vitrina, o se ha
## comprado/subido el propio armario (un nivel mas son huecos nuevos).
signal locker_changed()
signal items_changed()
## Un paquete ha pedido abrirse (el jugador le ha hecho clic). Lo escucha game.gd,
## que es quien sabe cuantos paquetes se pueden llevar a la vez (el cupo de la mesa).
signal open_requested(element: Object)
signal settings_changed()
## El arbol de mejoras ha cambiado: se ha comprado un nodo con monedas de
## rebirth. Lo escucha el panel del arbol, que es el unico que lo enseña.
signal skills_changed()
## Aviso corto para la parte de arriba de la pantalla.
signal notice(text: String, color: Color)
## Algo gordo que merece el cartel grande de arriba (MainRoot.banner): una
## coleccion completa del album.
signal celebrate(title: String, subtitle: String)
## La mesa se ha vaciado por decreto: un rebirth (lo que habia en ella era de la
## partida que se va) o un reinicio de los tests. Lo escucha la pantalla de juego,
## que es la que tiene los elementos dibujados y tiene que quitarlos.
signal table_reset()
## Ha empezado o acabado un evento (comprador VIP u hora feliz): lo escucha la
## banda de avisos de la mesa.
signal events_changed()
## El album ha apuntado un objeto nuevo o una nota mejor.
signal album_changed()
## Los encargos han avanzado, se ha cumplido uno o han cambiado.
signal missions_changed()
## Una habilidad se ha usado o ha vuelto a estar lista.
signal abilities_changed()
## La racha de golpes perfectos ha subido o se ha roto (ver Gameplay.STREAK_STEP).
signal streak_changed(streak: int)
## La furgoneta del mercado negro ha llegado, se ha ido o ha vendido una caja.
signal market_changed()
## Las subastas: la furgoneta VIP llega o se va, o cambia lo ganado (pociones,
## miticos, sellos).
signal auction_changed()

const SAVE_PATH := "user://packtycoon.json"
## Las pruebas y las capturas (las escenas de res://dev/) guardan AQUI y no en la
## partida de verdad: el test de humo hace hard_reset(), y con el mismo fichero
## se llevaba por delante la partida del jugador (paso el 2026-11-10).
const TEST_SAVE_PATH := "user://packtycoon_test.json"
## La copia de la partida anterior: se hace antes de cada guardado y se carga si
## el guardado de verdad falta o no se puede leer.
const BACKUP_SUFFIX := ".bak"
const AUTOSAVE_EVERY := 30.0
const START_MONEY := 500
## Lo minimo que paga el PRIMER rebirth: lo bastante para el centro del arbol y
## un par de nodos de 1, que es lo que hace que reiniciar la primera vez apetezca.
const FIRST_REBIRTH_COINS := 3
## Huecos del inventario. 50 y no 10 porque el inventario ya no es una tira de
## diez ranuras debajo de la mesa: es la columna de la IZQUIERDA del armario (ver
## LockerPanel), y ahi cabe una rejilla larga con scroll. Ampliarlo de verdad
## (con mejoras) es otra cosa y sigue pendiente.
const INVENTORY_SLOTS := 50

var money: int = START_MONEY
## Las monedas de rebirth SIN GASTAR. Se ganan reiniciando la partida (con la
## raiz cubica del contador, ver LootDB.rebirth_coins_for) y se gastan en el arbol
## de mejoras, que es lo unico que se compra con ellas.
var rebirth_coins: int = 0
## El arbol de mejoras: el id de cada nodo comprado y su nivel (ver SkillTree).
##
## GUARDAR ESTO Y NADA MAS es lo que hace que el arbol sea pequeno: lo que da
## cada nodo y lo que cuesta lo dice SkillTree, y los multiplicadores de abajo
## los sacan de aqui. Un diccionario y no una lista de ids porque el nivel de un
## nodo es parte del nodo (hoy todos son de una compra, ver SkillTree.LEVELS).
var skills: Dictionary = {}
## LA ASCENSION (ver AscensionTree): los puntos sin gastar, cuantas veces se ha
## ascendido y los nodos del arbol morado comprados. Es lo UNICO que sobrevive a
## una ascension, y por eso hard_reset es el unico que lo borra.
var ascension_points: int = 0
var ascensions: int = 0
var asc_skills: Dictionary = {}
## Los interruptores de la ascension (nodos con "toggle") que estan APAGADOS.
var asc_off: Array = []
## LAS MASCOTAS del gachapon (ver PetDB): el nivel de cada una por su id. Como
## la ascension, sobreviven a TODO menos a hard_reset.
var pets: Dictionary = {}
## Las mascotas EQUIPADAS (ids, como mucho pet_slots()): solo estas dan su bonus.
## Sobreviven a la ascension igual que las mascotas.
var pets_equipped: Array = []

# Inventario y estadisticas. "items_found" y "packs_opened" son para logros,
# que todavia no estan.
var inventory: Array = []
## El armario: los objetos EXPUESTOS, uno por hueco (ver LootDB.locker_slots()).
##
## Un objeto expuesto sale del inventario y deja de poder venderse: esta en la
## vitrina. Por eso el armario es un array de objetos y no una lista de indices
## del inventario, que se rompe sola en cuanto se vende algo de en medio. Y por
## eso tambien el armario no guarda nada "automaticamente": lo pone el jugador
## desde su panel (ver LockerPanel), que es lo que le da sentido a los huecos.
var locker: Array = []
## Nivel comprado de cada item de la tienda (ITEMS SHOP del PDF). El indice del
## array es el de LootDB.ITEMS. Los siete con niveles suben hasta ocho; el PC y
## los Pinchos son de compra unica (nivel 1 y ya). Ver LootDB.item_max_level().
var items: Array = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

## El dano que ha sobrado de un golpe y que espera al siguiente sobre, para la
## mejora EL SOBRANTE NO SE TIRA (ver SkillTree.QOL_CARRY). Es de la PARTIDA y no
## del elemento: el golpe que rompe una caja se da contra ella, que desaparece, y
## lo que sobra tiene que llegar al siguiente que el jugador golpee.
##
## Vive fuera del guardado a proposito: es medio golpe en vuelo, no progreso. Al
## cargar una partida guardada vale cero, que es lo mismo que empieza valiendo.
var carry_damage: float = 0.0

var auto_open: bool = false
var auto_buy: bool = false
## Que sobres puede comprar la compra automatica: los ids que el jugador ha
## marcado en su mini menu (ver AutoBuyPanel). Con todos marcados -que es como
## empieza- se comporta como siempre: el mas barato de los doce que pueda pagar.
## Con ninguno marcado no compra nada, que es una forma legitima de apagarla
## sin apagar el boton.
var auto_buy_packs: Array = []
## Vende solo, al instante. No es una automatizacion mas del arbol de
## herramientas: es una forma de jugar (abrir cajas sin pararse en nada), asi
## que vive en los ajustes y no en la barra de la partida.
var auto_sell: bool = false
## EL AUTO GUARDAR (nodo del arbol SkillTree.QOL_AUTOSTORE): con el encendido,
## lo que sale de un sobre se guarda solo si su tipo, su nota PSA y su rareza
## estan marcados en las tres listas, y si no se vende solo. Las listas se eligen
## valor por valor en Ajustes (AutoStorePanel). Son de la cuenta, como el arbol:
## el rebirth no las toca.
var autostore_on: bool = false
var autostore_kinds: Array = []
var autostore_grades: Array = []
var autostore_rarities: Array = []
## Cuando sale la FICHA del objeto: "always" con cada objeto, "good" solo con
## lo epico y lo legendario (ver card_worth) y "never" nunca (se vende solo).
const CARD_MODES: Array = ["always", "good", "never"]
var card_mode: String = "good"
var music_volume: float = 0.7
var sfx_volume: float = 0.45
var fullscreen: bool = false
## Temblor de la mesa y hitstop (Ajustes > Temblor). Apagado, los golpes no
## mueven la pantalla ni congelan el juego: es para quien se marea.
var screen_shake: bool = true

## Todo lo que ha ENTRADO en esta partida (no lo que hay en el contador: el
## dinero se va comprando sobres). Se sigue llevando la cuenta porque es un dato
## de la partida que se guarda, pero el REBIRTH ya no lo mira: su requisito se
## mide en el dinero que tienes (ver can_rebirth).
var lifetime_earned: int = 0
var packs_opened: int = 0
var items_found: int = 0
var best_grade: int = 0

## LO QUE HAY ENCIMA DE LA MESA: los sobres comprados (con la vida que les queda)
## y el botin sin vender. Cada entrada es {"pack": id, "hp": vida} o
## {"loot": objeto}.
##
## ANTES NO SE GUARDABA, y era un agujero: salir al menu (ESC) o cerrar el juego
## tiraba los sobres que ya se habian pagado y el botin que no se habia vendido.
## La mesa la dibuja la pantalla de juego, asi que es ella la que sabe lo que hay:
## mientras esta abierta deja aqui `table_provider`, y cada guardado le pide la
## foto de la mesa. Al cerrarse deja la ultima foto en `table`, y la siguiente
## pantalla de juego la vuelve a poner en la mesa (ver game.gd, _restore_table).
var table: Array = []
var table_provider: Callable = Callable()

# --- el gameplay nuevo (ver Gameplay) -------------------------------------- #

## EL ALBUM: el dibujo de cada objeto visto (sin la nota) y la mejor nota que ha
## salido de el. Es de la CUENTA, como las estadisticas: no se pierde al
## reiniciar, y por eso sus colecciones dan un bonus para siempre.
var album: Dictionary = {}
## Los encargos en curso: cada uno {type, goal, progress, kind, reward}.
var missions: Array = []
## El sobre mas caro comprado en esta partida: de el salen el premio de los
## encargos y el sobre dorado (que es el siguiente a este).
var top_pack_price: int = 0
var top_pack_index: int = 0
## Golpes perfectos dados en toda la cuenta (estadistica).
var perfect_hits: int = 0
## EL MERCADO NEGRO (ver BlackMarket): segundos de juego que faltan para la
## furgoneta, los que le quedan aparcada (0 = no esta) y las cajas ya vendidas en
## esta visita. Se guardan y NO se reinician con el rebirth ni con la ascension:
## el reloj es de tiempo jugado (con el nodo comprado).
## Comprado el nodo MERCADO NEGRO una vez, es para siempre: ni el rebirth ni la
## ascension lo quitan (y el arbol entero ya no lo pide, porque ya lo tienes).
var market_unlocked: bool = false
var market_next: float = BlackMarket.VAN_FIRST
var van_left: float = 0.0
var van_sold: Array = []
## LAS SUBASTAS (ver Auction): el reloj de la furgoneta VIP (tiempo jugado, no se
## reinicia con el rebirth), lo que le queda aparcada, el lote que trae y si ya se
## ha pujado por el en esta visita (una subasta por visita).
var auction_next: float = Auction.VAN_FIRST
var auction_left: float = 0.0
var auction_lot: String = ""
var auction_done: bool = false
## Lo ganado en las subastas, que NO se pierde nunca (solo hard_reset): las
## pociones guardadas (id -> cuantas), el tiempo que le queda a cada una tomada,
## los miticos (tipo -> objeto), los que el jugador ha quitado del armario y los
## sellos sin usar.
var potions: Dictionary = {}
var potion_left: Dictionary = {}
var mythics: Dictionary = {}
var mythic_off: Array = []
var seals: int = 0

## Lo que NO se guarda: los eventos en curso y las recargas. Son de este rato de
## juego, como el dano que sobra de un golpe.
var buyer: Dictionary = {}          # {kind, grade, left}
var happy: Dictionary = {}          # {kind, left}
var cooldowns: Dictionary = {}      # id de habilidad -> segundos que le faltan
var charged_next: bool = false
var frenzy_left: float = 0.0
## Segundos que le quedan a la GOLDEN RAIN (ver Gameplay.RAIN_TIME). Mientras es
## mas que 0, los sobres que se compran salen marcados (ver game.gd, _buy_pack).
var rain_left: float = 0.0
## Los items de la tienda con la compra automatica APAGADA a mano (boton AUTO).
## Se guarda lo apagado y no lo encendido: al comprar un nodo de compra
## automatica sus items empiezan comprandose solos, que es para lo que se compra.
## Es de la cuenta, como el filtro del auto guardar: el rebirth no lo toca.
var auto_items_off: Array = []
## Golpes perfectos seguidos (ver Gameplay.STREAK_STEP). Es de este rato de juego.
var streak: int = 0
var _rng_play := RandomNumberGenerator.new()

var _dirty := false
var _autosave_left := AUTOSAVE_EVERY
## Donde se guarda: SAVE_PATH, o TEST_SAVE_PATH si se ha arrancado una escena de
## pruebas (ver _ready).
var save_path := SAVE_PATH
## Segundos jugados en esta partida (se ponen a cero con el rebirth). Con
## lifetime_earned dan lo que se gana por segundo, que es lo que paga el tiempo
## con el juego cerrado.
var play_seconds := 0.0
## Cuantas veces se ha hecho rebirth (de la cuenta, no se pierde).
var rebirth_count := 0
## Segundos jugados DE LA CUENTA: no se reinician con el rebirth ni con la
## ascension (play_seconds si). Es el reloj de los tiempos del leaderboard.
var total_seconds := 0.0
## LOS RECORDS DEL LEADERBOARD (ver LeaderboardPanel): los tiempos hasta el
## primer rebirth y la primera ascension (segundos de total_seconds; NO_RECORD
## "todavia no", OLD_RECORD "paso antes de que hubiera records") y lo mas que se
## ha llegado a tener de cada moneda. Solo los borra empezar de cero.
const NO_RECORD := -1.0
const OLD_RECORD := -2.0
const RECORDS_START := {"first_rebirth": NO_RECORD, "first_ascension": NO_RECORD,
	"money": 0, "rebirth_coins": 0, "ascension_points": 0}
var records: Dictionary = RECORDS_START.duplicate()


func _ready() -> void:
	# Los items empiezan todos a 0; se rellenan desde el guardado.
	while items.size() < LootDB.item_count():
		items.append(0)
	# La lista de la compra automatica se rellena ANTES de leer el guardado: un
	# guardado que no la traiga (los de antes de este menu) se queda con todos
	# los sobres, que es el comportamiento de siempre.
	auto_buy_packs = _all_pack_ids()
	_autostore_defaults()
	_rng_play.randomize()
	# El cierre lo lleva este nodo y no el motor, para poder meter medio frame
	# de margen antes de salir (ver _on_close). Sin esto, el motor cierra de
	# golpe en cuanto llega el aviso de la ventana.
	get_tree().auto_accept_quit = false
	for arg in OS.get_cmdline_args():
		if str(arg).begins_with("res://dev/"):
			save_path = TEST_SAVE_PATH
	load_game()
	if missions.is_empty():
		_fill_missions()
	# La pantalla completa se GUARDABA pero no se aplicaba al arrancar: la casilla
	# de los ajustes salia marcada y la ventana se abria igual en ventana. Sin
	# ventana (los tests van en headless) no hay modo que poner.
	if fullscreen and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	play_seconds += delta
	total_seconds += delta
	_note_records()
	_tick_play(delta)
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		_autosave_left = AUTOSAVE_EVERY
		if _dirty:
			save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_on_close()


## Cerrar el juego: guardar, callar y salir.
##
## Los tres pasos van en este orden y con medio frame entre el ultimo y el
## quit() a proposito. Al parar una voz, la que suelta el WAV es el hilo de
## audio, que mezcla por su cuenta: si se sale en el mismo frame, el motor avisa
## de "resources still in use at exit" y de instancias perdidas. Y como la
## musica es un bucle infinito, eso pasaba SIEMPRE al cerrar, no a veces.
func _on_close() -> void:
	save_game()
	Sound.stop_all()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


# --------------------------------------------------------------------------- #
# Dinero
# --------------------------------------------------------------------------- #

func can_afford(amount: int) -> bool:
	return money >= amount


func add_money(amount: int) -> void:
	if amount == 0:
		return
	money = maxi(0, money + amount)
	if amount > 0:
		lifetime_earned += amount
	_dirty = true
	money_changed.emit(money)


func spend(amount: int) -> bool:
	if money < amount:
		return false
	money -= amount
	_dirty = true
	money_changed.emit(money)
	return true


# --------------------------------------------------------------------------- #
# Precio de los sobres
# --------------------------------------------------------------------------- #
#
# El precio vive en loot_db (SOBRES vale 0, y por eso es gratis en cualquier
# momento de la partida). Pasa por aqui para que la columna de sobres y la
# compra automatica contesten lo mismo y para que un dia se pueda poner un
# descuento o una oferta en un solo sitio.

## Lo que cuesta un sobre, con el descuento del DOLAR ya aplicado.
##
## El sobre gratuito sigue a 0: un descuento sobre cero es cero, y ademas la
## columna lo anuncia con GRATIS (ver pack_free).
func pack_price(pack_id: String) -> int:
	var base := int(LootDB.pack_by_id(pack_id)["price"])
	if base <= 0:
		return base
	var off := LootDB.pack_discount(items)
	return maxi(1, roundi(float(base) * (1.0 - off)))


## ¿El sobre es gratuito? Los gratuitos se anuncian con GRATIS en la columna en
## vez de con su precio.
func pack_free(pack_id: String) -> bool:
	return pack_price(pack_id) <= 0


## Todos los ids de sobre, que es el estado de partida de la lista de la compra
## automatica.
func _all_pack_ids() -> Array:
	var ids: Array = []
	for i in LootDB.pack_count():
		ids.append(str(LootDB.pack_at(i)["id"]))
	return ids


## ¿Tiene el jugador esta pieza comprada?
func has_item(item_id: String) -> bool:
	return LootDB.item_level(items, item_id) > 0


## ¿Se puede encender la apertura automatica? Su pieza son los Pinchos.
func auto_open_unlocked() -> bool:
	return LootDB.auto_open_unlocked(items)


## ¿Se puede encender la compra automatica? Su pieza es el PC.
func auto_buy_unlocked() -> bool:
	return LootDB.auto_buy_unlocked(items)


## ¿Esta este sobre en la lista de la compra automatica?
func auto_buy_wants(pack_id: String) -> bool:
	return auto_buy_packs.has(pack_id)


## Marca o desmarca un sobre en la lista de la compra automatica.
func set_auto_buy_wanted(pack_id: String, on: bool) -> void:
	if on == auto_buy_wants(pack_id):
		return
	if on:
		auto_buy_packs.append(pack_id)
	else:
		auto_buy_packs.erase(pack_id)
	_dirty = true
	settings_changed.emit()


# --------------------------------------------------------------------------- #
# Inventario
# --------------------------------------------------------------------------- #

func inventory_free() -> bool:
	return inventory.size() < INVENTORY_SLOTS


## Mete un objeto del revelado. Si no cabe, se vende al instante y se avisa:
## en esta version el inventario son INVENTORY_SLOTS huecos y no hay forma de
## ampliarlos (el armario tiene sus propios huecos y no son del inventario).
func store(item: Dictionary) -> bool:
	if not inventory_free():
		payout(item)
		notice.emit("Inventario lleno: vendido", Palette.GOLD)
		return false
	inventory.append(item.duplicate(true))
	_dirty = true
	inventory_changed.emit()
	# El encargo de GUARDAR cuenta aqui, al entrar de verdad en el inventario.
	mission_event("store", int(item.get("grade", 0)), LootDB.kind_of(item))
	return true


## Apunta que ha salido un objeto, sin decidir todavia que se hace con el.
##
## Va aparte de store() a proposito: desde que un objeto puede venderse en la
## mesa o desde la tarjeta, guardarlo o venderlo ya no es lo mismo que
## encontrarlo. Si se contara dentro de store(), un objeto vendido no contaria
## como encontrado y las estadisticas mentirian.
func register_found(item: Dictionary) -> void:
	items_found += 1
	best_grade = maxi(best_grade, int(item.get("grade", 0)))
	_dirty = true
	_album_add(item)
	mission_event("grade", int(item.get("grade", 0)))


## Vende por indice. Devuelve cuanto se ha sacado (0 si no habia nada).
func sell_at(index: int) -> int:
	if index < 0 or index >= inventory.size():
		return 0
	var item: Dictionary = inventory[index]
	inventory.remove_at(index)
	var value := payout(item)
	_dirty = true
	inventory_changed.emit()
	return value


func sell_all() -> int:
	var total := 0
	var vender := inventory.duplicate()
	inventory.clear()
	for item in vender:
		total += payout(item)
	_dirty = true
	inventory_changed.emit()
	return total


func inventory_value() -> int:
	var total := 0
	for item in inventory:
		total += int(item["value"])
	return total


# --------------------------------------------------------------------------- #
# El armario
# --------------------------------------------------------------------------- #
#
# El armario es la vitrina: los objetos que el jugador saca del inventario para
# exponerlos. Un objeto expuesto ya no esta en el inventario (no se puede vender)
# y a cambio da el bonus de SU tipo segun su nota PSA (ver LootDB.LOOT_KINDS).
#
# Poner y quitar objetos es MANUAL a proposito. La version anterior exponia sola
# "los mejores" y eso convertia el armario en un adorno: como no habia nada que
# decidir, subirlo de nivel solo servia para exponer mas objetos que ya estaban
# expuestos. Con huecos y manos, cada nivel del armario es un hueco mas que hay
# que LLENAR, y elegir que se expone (dano, velocidad, dinero o rebirth) es la
# decision.

## Huecos del armario: los de la pieza de la tienda (uno por nivel) mas los que
## compre el arbol del rebirth (+2 por la mejora de ARMARIO), y el total con el
## TOPE de LootDB.LOCKER_SLOTS_MAX.
##
## El tope no es un detalle: el panel del armario dibuja los ocho marcos del tope
## y son los que hay, asi que un hueco de mas seria un objeto expuesto que no se
## puede ver ni recuperar. Con el tope, la mejora del arbol adelanta el armario
## (te lleva al octavo con menos niveles comprados), que es exactamente lo que
## promete un +2 de huecos.
func locker_slots() -> int:
	return clampi(LootDB.locker_slots(items) + int(skill_bonus(SkillTree.SLOTS_STAT)),
		0, LootDB.LOCKER_SLOTS_MAX)


func locker_size() -> int:
	return locker.size()


func locker_free() -> bool:
	return locker.size() + mythics_shown().size() < locker_slots()


## Exponer el objeto `index` del inventario. Devuelve false si no hay hueco (ni
## armario comprado, o ya lleno), que es lo unico que puede fallar: el indice lo
## pone la interfaz, que es quien esta mirando la lista.
##
## CON LA MEJORA ARMARIO SOLO, el armario lleno ya no es un no: si entre lo
## expuesto hay una pieza del MISMO TIPO que da menos que esta, entra esta y la
## otra vuelve al inventario. Es lo que quita el trabajo de ir comparando notas a
## mano, y por eso solo actua cuando el hueco falta: con sitio libre, exponer es
## sumar y nunca se cambia una pieza por otra (dos del mismo tipo suman los dos
## bonus, y cambiar una por otra no).
func locker_put(index: int) -> bool:
	if index < 0 or index >= inventory.size():
		return false
	if not locker_free():
		return _locker_swap(index) if skill_owned(SkillTree.QOL_LOCKER) else false
	locker.append(inventory[index])
	inventory.remove_at(index)
	_dirty = true
	inventory_changed.emit()
	locker_changed.emit()
	return true


## El cambio del armario automatico: la pieza expuesta de este tipo que menos da,
## si da menos que la que se esta exponiendo. Devuelve true si ha cambiado algo.
##
## Se hace cambiando los dos objetos de sitio y no quitando y metiendo (que
## dejaria el armario con un hueco de mas y el inventario con uno de menos a mitad
## de la operacion), y no se toca nada si la de dentro ya es mejor: una mejora de
## "que se ordene solo" que empeora el armario cuando pulsas no es una mejora.
func _locker_swap(index: int) -> bool:
	var nuevo: Dictionary = inventory[index]
	var peor := -1
	for i in locker.size():
		if LootDB.kind_of(locker[i]) != LootDB.kind_of(nuevo):
			continue
		if peor < 0 or LootDB.bonus_for(locker[i]) < LootDB.bonus_for(locker[peor]):
			peor = i
	if peor < 0 or LootDB.bonus_for(nuevo) <= LootDB.bonus_for(locker[peor]):
		return false
	var fuera: Dictionary = locker[peor]
	locker[peor] = nuevo
	inventory[index] = fuera
	_dirty = true
	inventory_changed.emit()
	locker_changed.emit()
	return true


## Sacar de la vitrina el objeto `index` del armario: vuelve al inventario. Si el
## inventario esta lleno no se toca nada (no se puede tener el objeto en el aire).
func locker_take(index: int) -> bool:
	if index < 0 or index >= locker.size() or not inventory_free():
		return false
	inventory.append(locker[index])
	locker.remove_at(index)
	_dirty = true
	inventory_changed.emit()
	locker_changed.emit()
	return true


## Lo que aporta el armario a UN tipo de botin: la suma de sus objetos expuestos
## (ver LootDB.bonus_for, que es lo que da un objeto segun su nota).
func kind_bonus(kind_id: String) -> float:
	return float(kind_totals().get(kind_id, 0.0))


## Las cuatro sumas a la vez, para leerlas de una vez en el panel. Cada pieza
## del mismo tipo cuenta menos que la anterior (ver LootDB.locker_totals).
func kind_totals() -> Dictionary:
	return LootDB.locker_totals(locker + mythics_active())


## Cuanto sube el DANO del golpe: lo que dan las Cartas expuestas EN EL ARMARIO y
## lo que hay comprado en el arbol del rebirth. Son dos cosas distintas y cada
## una con su origen, pero el golpe solo tiene un multiplicador, asi que se
## juntan aqui y no en cada sitio que pega (el boton, los pinchos y la mesa).
func damage_multiplier() -> float:
	return (1.0 + kind_bonus("cards")) * (1.0 + skill_bonus("damage")) \
			* (1.0 + album_bonus("damage")) * (1.0 + pet_bonus("damage")) * speed_overflow() \
			* asc_mult("damage") * (Auction.POTION_FURY if potion_active("fury") else 1.0)


## Cuanto se acelera la CARGA del boton (Zapatillas expuestas y la mejora de
## VELOCIDAD del arbol). El tiempo por ciclo se divide por esto: 1.0 es "igual
## que sin nada".
func charge_multiplier() -> float:
	return (1.0 + kind_bonus("sneakers")) * (1.0 + skill_bonus("speed")) \
			* (1.0 + album_bonus("speed")) * (1.0 + pet_bonus("speed")) * asc_mult("speed")


## Cuanto sube el DINERO que se saca de cada objeto encontrado: lo que dan los
## Vinilos expuestos y la mejora de DINERO del arbol del rebirth. Es el
## multiplicador que se le pasa a LootDB.roll_pack(), asi que lo que se ve en la
## tarjeta de revelado ya lo lleva.
##
## LAS MONEDAS DE REBIRTH YA NO ENTRAN AQUI. Cada moneda sumaba un 5 % al valor
## de todo lo que vendias sin hacer nada, y eso dejaba el rebirth sin decision:
## se acumulaba solo. Ahora el dinero es un NODO del arbol que hay que comprar
## (+30 %) y las monedas se gastan ahi.
func value_multiplier() -> float:
	return (1.0 + kind_bonus("vinyls")) * (1.0 + skill_bonus("money")) \
			* (1.0 + album_bonus("money")) * asc_mult("money") * (1.0 + pet_bonus("money")) \
			* (Auction.POTION_MONEY if potion_active("money") else 1.0)


## Cuanto se multiplican las monedas de rebirth que da reiniciar (Electronica
## expuesta). No toca el dinero: toca el PREMIO del rebirth, que es lo que le da
## sentido a exponer electronica.
func rebirth_multiplier() -> float:
	return (1.0 + kind_bonus("electronics") + album_bonus("rebirth")) \
			* (1.0 + pet_bonus("rebirth")) * asc_mult("rebirth")


## Lo que pide el rebirth en el contador, con la REBAJA del arbol.
func rebirth_require() -> int:
	return roundi(float(LootDB.REBIRTH_REQUIRE) * (1.0 - skill_bonus("require"))
			* asc_mult("require"))


## Lo que paga el comprador VIP, con el nodo PAGO VIP del arbol.
func vip_mult() -> float:
	return Gameplay.VIP_MULT * (1.0 + skill_bonus("vip"))


# --------------------------------------------------------------------------- #
# Rebirth (la hucha)
# --------------------------------------------------------------------------- #

## ¿Le llega para reiniciar? El requisito se mide en el DINERO QUE TIENE AHORA
## (money, lo que hay en el contador), que es lo mismo que se lleva el cerdo al
## romperse: el rebirth pide juntar esa cifra y no gastarla, y por eso guardar el
## dinero sube las monedas del premio Y adelanta el reinicio.
func can_rebirth() -> bool:
	return money >= rebirth_require()


## Las monedas que daria reiniciar AHORA, con la Electronica del armario dentro.
## Es el mismo calculo que hace do_rebirth(), y lo enseña el panel: si los dos
## numeros no salieran de aqui, el panel podria prometer una cosa y dar otra.
##
## SE CUENTA EL DINERO DEL CONTADOR (`money`), igual que el requisito: el cerdo
## se lleva lo que hay dentro cuando se rompe. Por eso el numero del panel BAJA
## al comprar sobres y mejoras, que es justo la informacion que necesita el
## jugador para decidir si le queda una moneda mas o si reinicia ya.
func pending_rebirth_coins() -> int:
	var coins := LootDB.rebirth_coins_for(money, rebirth_multiplier())
	if rebirth_count == 0:
		coins = maxi(coins, FIRST_REBIRTH_COINS)
	coins += int(skill_bonus(SkillTree.COINS_STAT))
	# LA LLUVIA DE MONEDAS (pocion de la subasta), si se reinicia mientras dura.
	if potion_active("rain"):
		coins = roundi(float(coins) * Auction.POTION_RAIN)
	return coins


## El dinero con el que empieza cada partida (el centro del arbol y la Semilla
## de la ascension suman).
func start_money() -> int:
	return START_MONEY + int(skill_bonus("start")) + int(asc_add("start_money"))


## Lo que falta para poder reiniciar (0 si ya se puede). Es dinero del contador,
## como el requisito: se puede decir con la misma cifra que enseña la barra de
## arriba sin traducir nada.
func rebirth_missing() -> int:
	return maxi(0, rebirth_require() - money)


## Reiniciar la partida: se pierde TODO lo de la partida (dinero, items, armario
## e inventario) y se gana la hucha, que es lo unico que pasa de una partida a la
## siguiente. Devuelve las monedas ganadas.
##
## EL ARBOL DE MEJORAS NO SE TOCA, y es lo que hace que reiniciar signifique
## algo: las monedas se ganan reiniciando y se gastan en el arbol (ver
## buy_skill), asi que el arbol es tan permanente como las monedas. Reiniciar
## para perderlo seria pagar por nada.
##
## Las estadisticas de logros (paquetes abiertos, objetos encontrados, mejor
## nota) NO se pierden: son de la cuenta, no de la partida.
func do_rebirth() -> int:
	if not can_rebirth():
		return 0
	if float(records["first_rebirth"]) == NO_RECORD:
		records["first_rebirth"] = total_seconds
	var coins := pending_rebirth_coins()
	rebirth_coins += coins
	rebirth_count += 1
	_reset_run()
	return coins


## Lo que se pierde en CADA reinicio, sea rebirth o ascension: la partida entera
## (dinero, mesa, piezas, inventario, armario, misiones). Guarda al acabar.
func _reset_run() -> void:
	# LA MESA SE VACIA, y lo primero: lo que hay encima es de la partida que se va.
	# Antes se quedaba puesta, y el botin sin vender se cobraba DESPUES del rebirth,
	# o sea que se podia pasar dinero de una partida a la siguiente dejando la mesa
	# llena antes de reiniciar. Se avisa ANTES del save_game() de abajo: el
	# guardado le pide la foto de la mesa a la pantalla, y tiene que salir vacia.
	table = []
	table_reset.emit()
	top_pack_price = 0
	top_pack_index = 0
	missions = []
	buyer = {}
	happy = {}
	charged_next = false
	frenzy_left = 0.0
	rain_left = 0.0
	_fill_missions()
	money = start_money()
	items = []
	while items.size() < LootDB.item_count():
		items.append(0)
	inventory = []
	# LEGADO (ascension): lo expuesto se queda. Lo que no quepa en los huecos de
	# la partida nueva baja al inventario al final, como al cargar un guardado.
	if not asc_flag("keep_locker"):
		locker = []
	lifetime_earned = 0
	play_seconds = 0.0
	# Lo que sobraba de un golpe era de la partida que se va: la nueva empieza sin
	# nada en el aire.
	carry_damage = 0.0
	# Las automatizaciones se caen con las piezas, que se han ido: si no, la
	# partida nueva empezaria con la mesa abriendose sola y sin Pinchos.
	# Con FABRICA la partida empieza con los Pinchos y el PC, y lo automatico que
	# estaba encendido sigue encendido.
	var fabrica := skill_owned(SkillTree.FACTORY)
	_factory_pieces()
	auto_open = fabrica and auto_open
	auto_buy = fabrica and auto_buy
	auto_buy_packs = _all_pack_ids()
	while locker.size() > locker_slots():
		inventory.append(locker.pop_back())
	_dirty = true
	money_changed.emit(money)
	inventory_changed.emit()
	locker_changed.emit()
	items_changed.emit()
	settings_changed.emit()
	save_game()


# --------------------------------------------------------------------------- #
# La ascension (el super-rebirth, ver AscensionTree)
# --------------------------------------------------------------------------- #

## ¿Esta el arbol del rebirth ENTERO comprado (LEYENDA incluida)?
func tree_maxed() -> bool:
	for id in SkillTree.ids():
		if skill_level(str(id)) < SkillTree.levels_of(str(id)):
			return false
	return true


## El boton de la ascension sale con el arbol al maximo, y ya para siempre en
## cuanto se ha ascendido una vez: si no, quien asciende y cierra el panel sin
## gastar el punto no podria volver a entrar hasta completar otro arbol.
func ascension_shown() -> bool:
	return tree_maxed() or ascensions > 0


func can_ascend() -> bool:
	return tree_maxed()


## Ascender: se pierde TODO menos la propia ascension y los ajustes. La partida,
## las monedas y el arbol del rebirth, el contador de rebirths (el primero vuelve
## a dar el minimo), el album y lo automatico. Da los puntos de ascension_reward().
## Los nodos de HERENCIA salvan algo: Recuerdo el album, Herencia los nodos de
## calidad de vida y habilidades del arbol.
## Devuelve los puntos ganados (0 si no se puede).
func do_ascension() -> int:
	if not can_ascend():
		return 0
	var puntos := ascension_reward()
	if float(records["first_ascension"]) == NO_RECORD:
		records["first_ascension"] = total_seconds
	ascension_points += puntos
	ascensions += 1
	_note_records()
	# El arbol se va ANTES que la partida: _reset_run() mira FABRICA y el dinero
	# inicial del centro del arbol, y con el arbol vacio salen los de serie.
	var guardados := {}
	if asc_flag("keep_qol"):
		for id in skills:
			if SkillTree.is_qol(str(id)):
				guardados[id] = skills[id]
	skills = guardados
	rebirth_coins = 0
	rebirth_count = 0
	if not asc_flag("keep_album"):
		album = {}
	# Con Herencia lo automatico se queda como estaba: sus nodos siguen ahi.
	if not asc_flag("keep_qol"):
		auto_sell = false
		autostore_on = false
		auto_items_off = []
	cooldowns = {}
	streak = 0
	perfect_hits = 0
	_reset_run()
	skills_changed.emit()
	album_changed.emit()
	abilities_changed.emit()
	streak_changed.emit(streak)
	return puntos


## Lo mas que se ha tenido de cada moneda. Va en cada frame (_process) y no en
## cada sitio que suma: monedas y puntos entran por media docena de caminos.
func _note_records() -> void:
	records["money"] = maxi(int(records["money"]), money)
	records["rebirth_coins"] = maxi(int(records["rebirth_coins"]), rebirth_coins)
	records["ascension_points"] = maxi(int(records["ascension_points"]), ascension_points)


## Los puntos que da ascender: 1 y lo que sumen las Estrellas.
func ascension_reward() -> int:
	return 1 + int(asc_add("points"))


func asc_owned(id: String) -> bool:
	return bool(asc_skills.get(id, false))


## ¿Esta abierto? Pide el nodo de dentro de su hilo (ver AscensionTree.req_of).
func asc_unlocked(id: String) -> bool:
	var req := AscensionTree.req_of(id)
	return not AscensionTree.node_by_id(id).is_empty() and (req == "" or asc_owned(req))


func can_buy_asc(id: String) -> bool:
	return asc_unlocked(id) and not asc_owned(id) \
			and ascension_points >= AscensionTree.cost_of(id)


func buy_asc(id: String) -> bool:
	if not can_buy_asc(id):
		return false
	ascension_points -= AscensionTree.cost_of(id)
	asc_skills[id] = true
	_dirty = true
	skills_changed.emit()
	items_changed.emit()
	save_game()
	return true


## Lo que MULTIPLICAN un stat los nodos comprados de la ascension (HYPER x3 de
## "money"...). 1.0 si ninguno lo toca.
func asc_mult(stat: String) -> float:
	var m := 1.0
	for id in asc_skills:
		m *= float(AscensionTree.node_by_id(str(id)).get("mult", {}).get(stat, 1.0))
	return m


## Lo que SUMAN los nodos comprados (puntos de mas, huecos de mascota...).
func asc_add(stat: String) -> float:
	var t := 0.0
	for id in asc_skills:
		t += float(AscensionTree.node_by_id(str(id)).get("add", {}).get(stat, 0.0))
	return t


## ¿Hace su efecto el nodo con este "flag"? Comprado y, si es un interruptor,
## encendido.
func asc_flag(flag: String) -> bool:
	for id in asc_skills:
		var n := AscensionTree.node_by_id(str(id))
		if str(n.get("flag", "")) == flag:
			return not asc_off.has(str(id))
	return false


## Enciende o apaga un interruptor comprado. Devuelve como queda (encendido).
func toggle_asc(id: String) -> bool:
	if not asc_owned(id) or not bool(AscensionTree.node_by_id(id).get("toggle", false)):
		return false
	if asc_off.has(id):
		asc_off.erase(id)
	else:
		asc_off.append(id)
	_dirty = true
	skills_changed.emit()
	save_game()
	return not asc_off.has(id)


## Cuantas mascotas se pueden equipar: las de serie y los nodos de Collar.
func pet_slots() -> int:
	return PetDB.SLOTS + int(asc_add("pet_slots"))


## JARDINERO: compra el nodo mas barato del arbol del rebirth que se pueda pagar.
## Devuelve su id ("" si no hay ninguno).
func auto_buy_skill() -> String:
	var best := ""
	var best_cost := 0
	for id in SkillTree.ids():
		if not can_buy_skill(str(id)):
			continue
		var c := skill_cost(str(id))
		if best == "" or c < best_cost:
			best = str(id)
			best_cost = c
	if best != "":
		buy_skill(best)
	return best


## BUCLE: el rebirth solo se hace al doble de las monedas del minimo, o sea con
## AUTO_REBIRTH_X veces lo que pide (las monedas van con la raiz cuarta: 2^4).
const AUTO_REBIRTH_X := 16


## Y solo mientras falte algo del arbol del rebirth: con el arbol entero lo que
## toca es ascender, y seguir reiniciando solo tiraria la partida.
func auto_rebirth_ready() -> bool:
	return asc_flag("auto_rebirth") and not tree_maxed() \
			and money >= rebirth_require() * AUTO_REBIRTH_X


# --------------------------------------------------------------------------- #
# El mercado negro (ver BlackMarket)
# --------------------------------------------------------------------------- #

func market_open() -> bool:
	return skill_owned(SkillTree.MARKET)


func van_here() -> bool:
	return van_left > 0.0


## Avanza el reloj de la furgoneta (lo llama la pantalla de juego con la mesa a la
## vista, como los demas eventos). Devuelve "llega", "se_va" o "".
func market_step(delta: float) -> String:
	if van_left > 0.0:
		van_left -= delta
		if van_left > 0.0:
			return ""
		van_left = 0.0
		van_sold = []
		_dirty = true
		market_changed.emit()
		return "se_va"
	if not market_open():
		return ""
	market_next -= delta
	if market_next > 0.0:
		return ""
	market_next = _rng_play.randf_range(BlackMarket.VAN_EVERY.x, BlackMarket.VAN_EVERY.y)
	van_left = BlackMarket.VAN_LIFE
	van_sold = []
	_dirty = true
	market_changed.emit()
	return "llega"


## El sobre que pone el precio de las cajas: el mas caro comprado en la partida,
## o el primero de pago si aun no se ha comprado ninguno.
func market_ref_pack() -> Dictionary:
	for p in LootDB.PACKS + LootDB.PRO_PACKS:
		if top_pack_price > 0 and int(p["price"]) == top_pack_price:
			return p
	for p in LootDB.PACKS:
		if int(p["price"]) > 0:
			return p
	return LootDB.PACKS[0]


func box_price(box_id: String) -> int:
	# EL CUERVO (mascota de subasta) abarata las cajas.
	return maxi(1, roundi(float(BlackMarket.box_price(BlackMarket.box_by_id(box_id),
			int(market_ref_pack()["price"]))) * clampf(1.0 - pet_bonus("bm_price"), 0.2, 1.0)))


## Lo que pagan los sobres por cada moneda gastada en ellos, con tus
## multiplicadores: el sobre de referencia (su media) entre su precio.
func market_roi() -> float:
	var p := market_ref_pack()
	return LootDB.pack_payout(str(p["id"])) * value_multiplier() / float(maxi(1, int(p["price"])))


func can_buy_box(box_id: String) -> bool:
	return van_here() and not van_sold.has(box_id) \
			and not BlackMarket.box_by_id(box_id).is_empty() and money >= box_price(box_id)


## Compra y abre una caja. Devuelve lo que ha salido ({} si no se podia):
## {"outcome", "item", "loss", "price"}. El objeto NO se guarda ni se vende aqui:
## lo decide el jugador en el panel (store / payout). La redada ya se ha cobrado.
func buy_box(box_id: String) -> Dictionary:
	if not can_buy_box(box_id):
		return {}
	var box := BlackMarket.box_by_id(box_id)
	var price := box_price(box_id)
	var roi := market_roi()
	money -= price
	van_sold.append(box_id)
	var ref := market_ref_pack()
	var r := BlackMarket.open_box(_rng_play, box, price, roi, money,
			LootDB.pack_tier(str(ref["id"])), pet_bonus("bm_raid"))
	money -= int(r["loss"])
	r["price"] = price
	_dirty = true
	money_changed.emit(money)
	market_changed.emit()
	return r


# --------------------------------------------------------------------------- #
# Las subastas (ver Auction)
# --------------------------------------------------------------------------- #

func auction_open() -> bool:
	return asc_flag("auction")


## La furgoneta VIP esta aparcada y todavia no se ha pujado por su lote.
func auction_here() -> bool:
	return auction_left > 0.0 and not auction_done


## Avanza el reloj de la furgoneta VIP (como market_step, con la mesa a la vista).
## Devuelve "llega", "se_va" o "".
func auction_step(delta: float) -> String:
	if auction_left > 0.0:
		auction_left -= delta
		if auction_left > 0.0:
			return ""
		auction_left = 0.0
		auction_done = false
		_dirty = true
		auction_changed.emit()
		return "se_va"
	if not auction_open():
		return ""
	auction_next -= delta
	if auction_next > 0.0:
		return ""
	auction_next = _rng_play.randf_range(Auction.VAN_EVERY.x, Auction.VAN_EVERY.y)
	auction_left = Auction.VAN_LIFE
	auction_done = false
	var skip: Array = []
	if PetDB.roll(pets, "auction") == "":
		skip.append("egg")
	auction_lot = str(Auction.roll_lot(_rng_play, skip)["id"])
	_dirty = true
	auction_changed.emit()
	return "llega"


## El precio de salida del lote de la furgoneta.
func auction_price() -> int:
	return Auction.lot_price(Auction.lot_by_id(auction_lot), int(market_ref_pack()["price"]))


## Empieza la subasta del lote de la furgoneta (una por visita). null si no hay.
func auction_start() -> Auction:
	if not auction_here():
		return null
	auction_done = true
	_dirty = true
	return Auction.create(_rng_play, Auction.lot_by_id(auction_lot), auction_price(),
			pet_bonus("rival"))

## La furgoneta se va despues de la puja (ganada o perdida).
func auction_finished() -> void:
	auction_left = 0.0
	auction_done = false
	_dirty = true
	auction_changed.emit()


## Cobra la puja ganada y entrega el lote. Devuelve lo que ha pasado:
## {"type", "potion", "item" (mitico o basura), "sold" (lo vendido), "pet"}.
## {} si no se ha ganado o no llega el dinero.
func auction_win(a: Auction) -> Dictionary:
	if a == null or not a.won() or money < a.price:
		return {}
	money -= a.price
	var r := {"type": str(a.lot["type"]), "price": a.price}
	match str(a.lot["type"]):
		"potion":
			var id := str(a.lot["potion"])
			potions[id] = int(potions.get(id, 0)) + 1
			r["potion"] = id
		"seal":
			seals += 1
		"star":
			ascension_points += 1
			skills_changed.emit()
		"mythic":
			r.merge(_give_mythic(Auction.make_mythic(_rng_play, a.price)))
		"blind":
			if _rng_play.randf() < Auction.BLIND_MYTHIC:
				r.merge(_give_mythic(Auction.make_mythic(_rng_play, a.price)))
				r["blind"] = "mythic"
			else:
				var junk := Auction.junk_item(_rng_play, a.price)
				r["item"] = junk
				r["sold"] = payout(junk)
				r["blind"] = "junk"
		"egg":
			var pet := PetDB.roll(pets, "auction")
			if pet != "":
				pets[pet] = pet_level(pet) + 1
				if pets[pet] == 1 and pets_equipped.size() < pet_slots():
					pets_equipped.append(pet)
				skills_changed.emit()
			r["pet"] = pet
	_dirty = true
	money_changed.emit(money)
	locker_changed.emit()
	items_changed.emit()
	auction_changed.emit()
	save_game()
	return r


## Un mitico nuevo: si ya hay uno de su tipo se queda el de mejor nota y el otro
## se vende.
func _give_mythic(item: Dictionary) -> Dictionary:
	var kind := str(item["kind"])
	var r := {"item": item, "sold": 0}
	if mythics.has(kind):
		var viejo: Dictionary = mythics[kind]
		if int(viejo["grade"]) >= int(item["grade"]):
			r["sold"] = payout(item)
			r["kept"] = viejo
			return r
		r["sold"] = payout(viejo)
	mythics[kind] = item
	r["kept"] = item
	return r


## Los miticos que el jugador quiere en el armario, en el orden de los tipos.
func mythics_shown() -> Array:
	var out: Array = []
	for m in Auction.MYTHICS:
		var kind := str(m["kind"])
		if mythics.has(kind) and not mythic_off.has(kind):
			out.append(mythics[kind])
	return out


## Los que de verdad estan expuestos: los que quieren estar, mientras haya hueco.
## Se colocan solos (van primero) y los que no caben esperan a un hueco libre.
func mythics_active() -> Array:
	var shown := mythics_shown()
	var k := clampi(locker_slots() - locker.size(), 0, shown.size())
	return shown.slice(0, k)


## Pone o quita del armario el mitico de un tipo. Devuelve si queda puesto.
func toggle_mythic(kind: String) -> bool:
	if not mythics.has(kind):
		return false
	if mythic_off.has(kind):
		mythic_off.erase(kind)
	else:
		mythic_off.append(kind)
	_dirty = true
	locker_changed.emit()
	return not mythic_off.has(kind)


## El SELLO: +1 a la nota de un objeto expuesto (`kind` de un mitico, o el indice
## de un objeto normal del armario). Devuelve si se ha puesto.
func use_seal_on_locker(index: int) -> bool:
	if seals <= 0 or index < 0 or index >= locker.size() or int(locker[index]["grade"]) >= 10:
		return false
	locker[index] = Auction.sealed(locker[index])
	return _seal_used()


func use_seal_on_mythic(kind: String) -> bool:
	if seals <= 0 or not mythics.has(kind) or int(mythics[kind]["grade"]) >= 10:
		return false
	mythics[kind] = Auction.sealed(mythics[kind])
	return _seal_used()


func _seal_used() -> bool:
	seals -= 1
	_dirty = true
	locker_changed.emit()
	auction_changed.emit()
	save_game()
	return true


func potion_active(id: String) -> bool:
	return float(potion_left.get(id, 0.0)) > 0.0


func potion_count(id: String) -> int:
	return int(potions.get(id, 0))


## Toma una pocion del estante. Dos iguales suman tiempo.
func drink_potion(id: String) -> bool:
	if potion_count(id) <= 0 or not Auction.POTIONS.has(id):
		return false
	potions[id] = potion_count(id) - 1
	if int(potions[id]) <= 0:
		potions.erase(id)
	potion_left[id] = float(potion_left.get(id, 0.0)) + float(Auction.POTIONS[id]["seconds"])
	_dirty = true
	money_changed.emit(money)
	items_changed.emit()
	auction_changed.emit()
	return true


# --------------------------------------------------------------------------- #
# La tienda de mascotas (el gachapon, ver PetDB)
# --------------------------------------------------------------------------- #

## La TIENDA PRO de la columna de sobres (LootDB.PRO_PACKS): en cuanto se ha
## ascendido una vez, y ya para siempre.
func pro_shop_shown() -> bool:
	return ascensions > 0


## La tienda sale al comprar HYPER, y como HYPER no se pierde, ya para siempre.
func pet_shop_shown() -> bool:
	return asc_owned("hyper")


func pet_level(id: String) -> int:
	return int(pets.get(id, 0))


## Lo que suman las mascotas EQUIPADAS a un stat (ver PetDB.STAT_NAMES): 0,25 es
## +25 %. Las que se tienen sin equipar no dan nada.
func pet_bonus(stat: String) -> float:
	var b := 0.0
	for id in pets_equipped:
		var p := PetDB.pet_by_id(str(id))
		if not p.is_empty() and str(p["stat"]) == stat:
			b += float(p["per_level"]) * float(pet_level(str(id)))
	return b


func pet_equipped(id: String) -> bool:
	return pets_equipped.has(id)


## Equipa o desequipa una mascota que se tiene. Con los huecos llenos no equipa
## (devuelve false: hay que quitar otra antes).
func toggle_pet_equip(id: String) -> bool:
	if pets_equipped.has(id):
		pets_equipped.erase(id)
	elif pet_level(id) > 0 and pets_equipped.size() < pet_slots():
		pets_equipped.append(id)
	else:
		return false
	_dirty = true
	skills_changed.emit()
	items_changed.emit()
	save_game()
	return true


## Si la maquina `machine_id` ya no tiene nada que dar ("" = ninguna maquina).
func pets_maxed(machine_id: String = "") -> bool:
	if machine_id != "":
		return PetDB.roll(pets, machine_id) == ""
	for m in PetDB.MACHINES:
		if bool(m.get("gacha", true)) and PetDB.roll(pets, str(m["id"])) != "":
			return false
	return true


## Lo que tiene ahora de la moneda con la que se paga en esa maquina.
func pet_currency(machine_id: String) -> int:
	return ascension_points if PetDB.machine(machine_id)["currency"] == "ascension" \
			else rebirth_coins


func can_roll_pet(machine_id: String = "basic") -> bool:
	return pet_shop_shown() and bool(PetDB.machine(machine_id).get("gacha", true)) \
			and pet_currency(machine_id) >= int(PetDB.machine(machine_id)["cost"]) \
			and not pets_maxed(machine_id)


## Una tirada: cobra lo que cueste la maquina y sube un nivel a la mascota que
## sale. Devuelve su id ("" si no se puede tirar).
func roll_pet(machine_id: String = "basic") -> String:
	if not can_roll_pet(machine_id):
		return ""
	var id := PetDB.roll(pets, machine_id)
	var cost := int(PetDB.machine(machine_id)["cost"])
	if PetDB.machine(machine_id)["currency"] == "ascension":
		ascension_points -= cost
	else:
		rebirth_coins -= cost
	var completas := completed_sets()
	pets[id] = pet_level(id) + 1
	# Con esta mascota puede cerrarse la coleccion de su maquina en el album.
	for set_id in completed_sets():
		if not completas.has(set_id):
			var s := Gameplay.set_by_id(set_id)
			celebrate.emit("Colección %s" % s["name"], "%s para siempre" % s["effect"])
	# Una mascota NUEVA se equipa sola si queda hueco: si no, la tirada no se nota.
	if pets[id] == 1 and pets_equipped.size() < pet_slots():
		pets_equipped.append(id)
	_dirty = true
	skills_changed.emit()
	items_changed.emit()
	save_game()
	return id


# --------------------------------------------------------------------------- #
# El arbol de mejoras (las monedas de rebirth)
# --------------------------------------------------------------------------- #
#
# Las monedas que da el rebirth se GASTAN aqui. El id de cada nodo, lo que
# cuesta y lo que da viven en SkillTree; aqui solo esta lo que el jugador tiene
# comprado y los multiplicadores que salen de eso.
#
# POR QUE LAS COMPRAS SON DEFINITIVAS. El arbol es lo que hace que el rebirth
# valga la pena: si reiniciar se llevara por delante las mejoras compradas, cada
# moneda gastada seria una moneda tirada en el siguiente rebirth y el juego se
# quedaria sin nada que construir. No se pueden deshacer ni devolver, que es lo
# mismo que pasa con las piezas de la tienda dentro de una partida.

## El nivel comprado de un nodo (0 si no se ha comprado).
func skill_level(id: String) -> int:
	# El MERCADO NEGRO, una vez comprado, es para siempre (ver market_unlocked).
	if id == SkillTree.MARKET and market_unlocked:
		return 1
	return int(skills.get(id, 0))


func skill_owned(id: String) -> bool:
	return skill_level(id) > 0


## ¿Se puede comprar ya, aunque no haya monedas? Es el requisito del arbol:
## todos los caminos salen del nodo del centro (ver SkillTree.NODES). Un nodo que
## no existe sale BLOQUEADO, para que un id de un guardado viejo no abra nada.
func skill_unlocked(id: String) -> bool:
	if not SkillTree.has_node(id):
		return false
	for req in SkillTree.reqs_of(id):
		if not skill_owned(str(req)):
			return false
	return true


## El primer requisito de un nodo que aun no se tiene ("" si no falta ninguno):
## es lo que dicen la ficha y la barra en un nodo cerrado.
func skill_missing_req(id: String) -> String:
	for req in SkillTree.reqs_of(id):
		if not skill_owned(str(req)):
			return str(req)
	return ""


## Lo que cuesta el siguiente nivel de un nodo, o -1 si no hay nada que comprar:
## o ese nodo no existe, o ya esta al tope.
func skill_cost(id: String) -> int:
	if not SkillTree.has_node(id) or skill_level(id) >= SkillTree.levels_of(id):
		return -1
	return SkillTree.cost_for(id, ascensions)


## ¿Le llega para comprarlo? Es lo que mira el panel para pintar el nodo de una
## forma o de otra.
func can_buy_skill(id: String) -> bool:
	var cost := skill_cost(id)
	return cost >= 0 and skill_unlocked(id) and rebirth_coins >= cost


## Cuantas monedas faltan para ese nodo (0 si le llega ahora mismo). Lo dice el
## panel cuando no se puede comprar, que es lo unico util que se puede decir.
func skill_missing_coins(id: String) -> int:
	var cost := skill_cost(id)
	if cost < 0:
		return 0
	return maxi(0, cost - rebirth_coins)


## Comprar un nodo. Devuelve false si no se puede: al tope, con el requisito sin
## cumplir o sin monedas. La comprobacion vive aqui y no en el boton para que
## valga igual viniendo del panel, de un test o de donde sea.
func buy_skill(id: String) -> bool:
	var cost := skill_cost(id)
	if cost < 0 or not skill_unlocked(id) or rebirth_coins < cost:
		return false
	rebirth_coins -= cost
	skills[id] = skill_level(id) + 1
	if id == SkillTree.MARKET:
		market_unlocked = true
	_factory_pieces()
	_dirty = true
	skills_changed.emit()
	# Y con el arbol cambian los multiplicadores de la partida en curso (el dano
	# y la velocidad se notan en el acto, y los huecos del armario ya estan
	# disponibles): se avisa por donde se avisa siempre de estas cosas, que es
	# como se entera la pantalla de juego sin saber que existe un arbol.
	items_changed.emit()
	locker_changed.emit()
	settings_changed.emit()
	save_game()
	return true


## FABRICA: los Pinchos y el PC, como poco a nivel 1 (al comprarla y al empezar
## cada partida).
func _factory_pieces() -> void:
	if not skill_owned(SkillTree.FACTORY):
		return
	for piece in [LootDB.AUTO_ITEM_OPEN, LootDB.AUTO_ITEM_BUY]:
		var i := LootDB.item_index(piece)
		items[i] = maxi(int(items[i]), 1)


## Lo que suma un stat entre todos los nodos comprados. Los de porcentaje suman
## fracciones (0.5 = +50 %) y el armario suma huecos: cada uno se lo pide a
## SkillTree, que es quien sabe que es cada nodo.
func skill_bonus(stat: String) -> float:
	var total := 0.0
	for id in skills:
		var n := SkillTree.node_by_id(str(id))
		if n.is_empty():
			continue
		total += SkillTree.node_bonus(n, stat) * float(skill_level(str(id)))
	return total


# --------------------------------------------------------------------------- #
# Items de la tienda
# --------------------------------------------------------------------------- #

func item_level(index: int) -> int:
	if index < 0 or index >= items.size():
		return 0
	return int(items[index])


func item_cost(index: int) -> int:
	return LootDB.item_cost(index, item_level(index))


## Niveles que puede llegar a tener un item: 8 en los seis de estadisticas y 1
## en el PC y los Pinchos. Lo mira la tienda para saber si una fila lleva puntos
## de nivel o un COMPRADO.
func item_max_level(index: int) -> int:
	return LootDB.item_max_level(index)


## Sube un nivel de un item (o lo compra, si es de compra unica). Devuelve false
## si no hay nada que comprar: ya lo tiene al tope, o no le llega el dinero.
func buy_item(index: int) -> bool:
	var cost := item_cost(index)
	if cost < 0 or not spend(cost):
		return false
	items[index] = item_level(index) + 1
	_dirty = true
	items_changed.emit()
	return true


# --- la compra automatica de la tienda (nodos APRENDIZ, AMULETO y ENCARGADO) --- #

## ¿Tiene este item su nodo de compra automatica comprado? (ver SkillTree.AUTO_ITEMS)
func item_auto_unlocked(index: int) -> bool:
	var item_id := str(LootDB.item_at(index)["id"])
	for node in SkillTree.AUTO_ITEMS:
		if (SkillTree.AUTO_ITEMS[node] as Array).has(item_id):
			return skill_owned(str(node))
	return false


## ¿Se esta comprando solo? Desbloqueado y sin apagar con el boton AUTO.
func item_auto_on(index: int) -> bool:
	return item_auto_unlocked(index) 			and not auto_items_off.has(str(LootDB.item_at(index)["id"]))


func set_item_auto(index: int, on: bool) -> void:
	var item_id := str(LootDB.item_at(index)["id"])
	auto_items_off.erase(item_id)
	if not on:
		auto_items_off.append(item_id)
	_dirty = true
	items_changed.emit()


## El item que toca comprar solo: EL MAS BARATO de los que tienen el AUTO puesto y
## aun suben. Devuelve -1 si no hay ninguno. No mira si llega el dinero a
## proposito: si el mas barato no llega, se espera a el en vez de saltar a uno
## mas caro (asi se reparte, que es lo que se pidio: primero lo barato).
func auto_item_pick() -> int:
	var best := -1
	var best_cost := 0
	for i in LootDB.item_count():
		if not item_auto_on(i):
			continue
		var cost := item_cost(i)
		if cost < 0:
			continue
		if best < 0 or cost < best_cost:
			best = i
			best_cost = cost
	return best


# --------------------------------------------------------------------------- #
# Apertura de paquetes: vida, dano y estadisticas de los items
# --------------------------------------------------------------------------- #

## Dano de cada golpe al cargar el boton. Las Cartas expuestas en el armario
## suben este numero por encima de lo que dan los items de la tienda.
func damage_per_hit() -> float:
	return LootDB.damage_per_hit(items) * damage_multiplier()


## Segundos que tarda un ciclo de carga. Las Zapatillas expuestas lo acortan.
func charge_time() -> float:
	return maxf(Gameplay.MIN_CHARGE, raw_charge_time())


## Lo que tardaria la carga sin el tope de Gameplay.MIN_CHARGE.
func raw_charge_time() -> float:
	return LootDB.charge_time(items) / charge_multiplier()


## La velocidad que pasa del tope, vuelta dano: x2 si sin tope cargaria el doble
## de rapido. 1.0 mientras no se llega al tope.
func speed_overflow() -> float:
	return maxf(1.0, Gameplay.MIN_CHARGE / raw_charge_time())


func crit_chance() -> float:
	return LootDB.crit_chance(items) + album_bonus("crit") + pet_bonus("crit")


func crit_mult() -> float:
	return LootDB.crit_mult(items)


## La suerte: el Trebol, los Juguetes expuestos y la coleccion de JUGUETES.
func luck() -> float:
	return LootDB.luck(items) * (1.0 + kind_bonus("toys")) * (1.0 + album_bonus("luck")) \
			* (1.0 + pet_bonus("luck")) * (Auction.POTION_LUCK if potion_active("luck") else 1.0)


func open_count() -> int:
	return table_slots()


func table_slots() -> int:
	return LootDB.table_slots(items) + int(album_bonus("table"))


func auto_buy_interval() -> float:
	return LootDB.auto_buy_interval(items)


## Dano por segundo de los Pinchos, con la mejora de PINCHOS del arbol encima.
## Se multiplica AQUI y no dentro de LootDB.spike_dps() porque ese calculo es el
## de los Pinchos de la tienda, y el arbol no es una pieza de la tienda.
func spike_dps() -> float:
	return LootDB.spike_dps(items, float(money)) * (1.0 + skill_bonus("spikes")) \
			* (1.0 + pet_bonus("spikes")) * asc_mult("spikes")


## El dano que espera al siguiente golpe, y se lleva por delante: el que lo pide
## es el golpe que va a pegar, y lo que quede se vuelve a guardar despues (ver
## keep_carry). Devuelve siempre 0 si la mejora no esta comprada, para que quien
## golpea no tenga que saber si existe.
func take_carry() -> float:
	var amount := carry_damage
	carry_damage = 0.0
	return amount


## Guarda el dano que le ha sobrado a un golpe para el siguiente. Sin la mejora
## EL SOBRANTE NO SE TIRA, no guarda nada: es exactamente el desperdicio que
## quita, asi que aqui y no en quien golpea esta la regla.
func keep_carry(amount: float) -> void:
	if amount <= 0.0 or not skill_owned(SkillTree.QOL_CARRY):
		return
	carry_damage = amount


## Un paquete pide abrirse. game.gd decide cuantos mas arranca a la vez.
func request_open(element: Object) -> void:
	open_requested.emit(element)


# --------------------------------------------------------------------------- #
# El gameplay nuevo: pagos, eventos, habilidades, album y encargos
# --------------------------------------------------------------------------- #

## COBRAR UN OBJETO: el UNICO sitio por el que pasa el dinero de una venta (la
## mesa, la tarjeta, el inventario, la venta automatica). Aqui se aplican los
## eventos -la hora feliz dobla y el comprador VIP triplica- y se avisa a los
## encargos, asi que ninguna forma de vender se queda sin ellos.
func payout(item: Dictionary) -> int:
	var value := int(item.get("value", 0))
	var kind := LootDB.kind_of(item)
	if not happy.is_empty() and str(happy["kind"]) == kind:
		value = roundi(float(value) * Gameplay.HAPPY_MULT)
	if buyer_wants(item):
		value = roundi(float(value) * vip_mult())
		buyer = {}
		events_changed.emit()
		notice.emit("Vendido al comprador VIP: " + Gameplay.mult_text(vip_mult()),
			Palette.GOLD_XL)
		mission_event("vip", 1)
	add_money(value)
	return value


## Lo que se cobraria AHORA por un objeto (para ensenarlo en la tarjeta).
func payout_preview(item: Dictionary) -> int:
	var value := int(item.get("value", 0))
	if not happy.is_empty() and str(happy["kind"]) == LootDB.kind_of(item):
		value = roundi(float(value) * Gameplay.HAPPY_MULT)
	if buyer_wants(item):
		value = roundi(float(value) * vip_mult())
	return value


func buyer_wants(item: Dictionary) -> bool:
	return not buyer.is_empty() and LootDB.kind_of(item) == str(buyer["kind"]) \
			and int(item.get("grade", 0)) >= int(buyer["grade"])


## Se ha comprado un sobre: el mas caro de la partida decide el premio de los
## encargos y que sobre dorado sale.
func note_pack_bought(pack_id: String, price: int) -> void:
	if price > top_pack_price:
		top_pack_price = price
		top_pack_index = LootDB.pack_index(pack_id)
		_dirty = true


## El sobre que trae el sobre dorado: el mas caro que se ha comprado (mas
## Gameplay.GOLDEN_STEP, sin pasarse del ultimo), y como poco los vinilos.
func golden_pack_id() -> String:
	var i := clampi(maxi(top_pack_index + Gameplay.GOLDEN_STEP, 1), 0,
			LootDB.pack_count() - 1)
	return str(LootDB.pack_at(i)["id"])


## Los relojes de los eventos que duran (VIP y hora feliz) y de las habilidades.
## Los que hacen APARECER los eventos los lleva la pantalla de juego, que es la
## que sabe si la mesa esta a la vista.
func _tick_play(delta: float) -> void:
	var cambio := false
	if not buyer.is_empty():
		buyer["left"] = float(buyer["left"]) - delta
		if float(buyer["left"]) <= 0.0:
			buyer = {}
			cambio = true
	if not happy.is_empty():
		happy["left"] = float(happy["left"]) - delta
		if float(happy["left"]) <= 0.0:
			happy = {}
			cambio = true
	if cambio:
		events_changed.emit()
	frenzy_left = maxf(0.0, frenzy_left - delta)
	rain_left = maxf(0.0, rain_left - delta)
	if not potion_left.is_empty():
		for id in potion_left.keys():
			potion_left[id] = float(potion_left[id]) - delta
			if float(potion_left[id]) <= 0.0:
				potion_left.erase(id)
				auction_changed.emit()
				notice.emit("Se acabó: " + str(Auction.POTIONS[id]["name"]), Palette.CREAM_D)
	var listas := false
	for id in cooldowns.keys():
		cooldowns[id] = float(cooldowns[id]) - delta
		if float(cooldowns[id]) <= 0.0:
			cooldowns.erase(id)
			listas = true
	if listas:
		abilities_changed.emit()


## Empieza el comprador VIP: un tipo de botin al azar y la nota minima.
func start_buyer() -> void:
	var kinds := LootDB.kind_ids()
	buyer = {"kind": kinds[_rng_play.randi_range(0, kinds.size() - 1)],
		"grade": _rng_play.randi_range(Gameplay.VIP_GRADE.x, Gameplay.VIP_GRADE.y),
		"left": Gameplay.VIP_LIFE}
	events_changed.emit()


## Empieza la hora feliz de un tipo de botin al azar.
func start_happy() -> void:
	var kinds := LootDB.kind_ids()
	happy = {"kind": kinds[_rng_play.randi_range(0, kinds.size() - 1)],
		"left": Gameplay.HAPPY_LIFE * (1.0 + skill_bonus("happy"))}
	events_changed.emit()


# --- habilidades ------------------------------------------------------------ #

func ability_unlocked(id: String) -> bool:
	return skill_owned(id)


func ability_ready(id: String) -> bool:
	return ability_unlocked(id) and not cooldowns.has(id)


func ability_left(id: String) -> float:
	return float(cooldowns.get(id, 0.0))


## Lo que dura la GOLDEN RAIN: lo de serie y, con TORMENTA DORADA, mas.
func rain_time() -> float:
	return Gameplay.RAIN_TIME 			+ (Gameplay.RAIN_EXTRA if skill_owned(SkillTree.RAIN_PLUS) else 0.0)


## Gasta una habilidad (la pone a recargar). Devuelve false si no se puede usar.
## Lo que HACE cada una lo hace quien la usa: el golpe cargado lo cobra el
## siguiente golpe (take_charged), el frenesi lo mira la mesa (frenzy_left) y la
## golden rain la mira la compra de sobres (rain_left).
func use_ability(id: String) -> bool:
	if not ability_ready(id):
		return false
	cooldowns[id] = float(Gameplay.ability(id).get("cooldown", 60.0)) \
			* (0.5 if skill_owned(SkillTree.LEGEND) else 1.0)
	if id == Gameplay.ABIL_CHARGE:
		charged_next = true
	elif id == Gameplay.ABIL_FRENZY:
		frenzy_left = Gameplay.FRENZY_TIME
	elif id == Gameplay.ABIL_RAIN:
		rain_left = rain_time()
	abilities_changed.emit()
	return true


## Un golpe perfecto: sube la racha (dos pasos en la zona dorada) y devuelve
## lo que multiplica el dano, con el perfecto, la zona dorada y la racha dentro.
func note_perfect(sweet: bool) -> float:
	streak += 2 if sweet else 1
	perfect_hits += 1
	streak_changed.emit(streak)
	return Gameplay.PERFECT_MULT * (Gameplay.SWEET_MULT if sweet else 1.0) \
			* Gameplay.streak_mult(streak, skill_bonus("streak"))


## La racha se rompe (se ha pasado un sobre o se ha pulsado antes de tiempo).
func break_streak() -> void:
	if streak == 0:
		return
	streak = 0
	streak_changed.emit(streak)


## El golpe cargado se gasta en el primer golpe que lo pide.
func take_charged() -> float:
	if not charged_next:
		return 1.0
	charged_next = false
	abilities_changed.emit()
	return Gameplay.CHARGE_MULT


## La lupa del tasador: la nota del objeto se vuelve a tirar. El valor se
## escala por lo que vale la nota nueva frente a la vieja (lleva dentro el
## escalon del sobre y los multiplicadores, que no cambian), y el dibujo y la
## insignia de estado se cambian a los de la nota nueva.
func regrade(item: Dictionary) -> Dictionary:
	var nuevo := item.duplicate(true)
	var antes := int(item.get("grade", 1))
	var nota := LootDB.roll_grade(_rng_play)
	nuevo["grade"] = nota
	nuevo["value"] = maxi(1, roundi(float(item.get("value", 1))
			* LootDB.grade_mult(nota) / LootDB.grade_mult(antes)))
	nuevo["condition"] = LootDB.condition_for_grade(nota)
	var art := str(item.get("art", ""))
	var i := art.rfind("_psa")
	if i > 0:
		nuevo["art"] = "%s_psa%d" % [art.substr(0, i), nota]
	return nuevo


# --- album ---------------------------------------------------------------- #

## Un objeto que ha cambiado de nota (la lupa): cuenta para el album y para el
## encargo de nota como si acabara de salir, pero no como un objeto mas.
func note_regrade(item: Dictionary) -> void:
	_album_add(item)
	mission_event("grade", int(item.get("grade", 0)))

func _album_add(item: Dictionary) -> void:
	var key := Gameplay.album_key(item)
	if not Gameplay.album_items().has(key):
		return
	var grade := int(item.get("grade", 1))
	var completas := completed_sets()
	var nuevo := not album.has(key)
	if nuevo or grade > int(album[key]):
		album[key] = grade
		_dirty = true
		album_changed.emit()
	if nuevo:
		notice.emit("Nuevo en el álbum", Palette.CREAM)
	for set_id in completed_sets():
		if not completas.has(set_id):
			var s := Gameplay.set_by_id(set_id)
			celebrate.emit("Colección %s" % s["name"], "%s para siempre" % s["effect"])
			# Una coleccion de huecos de mesa cambia la mesa en el acto.
			items_changed.emit()


## ¿Esta completa esta coleccion? La de PERFECCION pide una nota (cualquier
## objeto con un 10); las de mascotas, las seis mascotas de su maquina; las
## demas, todos sus objetos vistos.
func set_complete(set_id: String) -> bool:
	var s := Gameplay.set_by_id(set_id)
	if s.is_empty():
		return false
	if s.has("machine"):
		var p := set_progress(set_id)
		return p.x == p.y
	if s.has("grade"):
		for key in album:
			if int(album[key]) >= int(s["grade"]):
				return true
		return false
	for key in s["items"]:
		if not album.has(key):
			return false
	return true


func set_progress(set_id: String) -> Vector2i:
	var s := Gameplay.set_by_id(set_id)
	if s.has("machine"):
		var tiene := 0
		var mascotas := PetDB.pets_of(str(s["machine"]))
		for p in mascotas:
			if pet_level(str(p["id"])) > 0:
				tiene += 1
		return Vector2i(tiene, mascotas.size())
	if s.has("grade"):
		return Vector2i(1 if set_complete(set_id) else 0, 1)
	var n := 0
	for key in s["items"]:
		if album.has(key):
			n += 1
	return Vector2i(n, (s["items"] as Array).size())


func completed_sets() -> Array:
	var out: Array = []
	for s in Gameplay.all_sets():
		if set_complete(str(s["id"])):
			out.append(str(s["id"]))
	return out


## Lo que suman las colecciones completas a un stat.
func album_bonus(stat: String) -> float:
	var total := 0.0
	for s in Gameplay.all_sets():
		if str(s["stat"]) == stat and set_complete(str(s["id"])):
			total += float(s["value"])
	return total


# --- encargos ---------------------------------------------------------------- #

## El premio de un encargo de dificultad media (el de "abre 25 sobres"): lo que
## se enseña cuando todavia no hay encargo concreto. Ver Gameplay.mission_reward.
func mission_reward() -> int:
	return Gameplay.mission_reward({"type": "open_any", "goal": 25}, top_pack_price)


## Rellena los huecos de encargos que falten, sin repetir tipo.
func _fill_missions() -> void:
	var cambio := false
	while missions.size() < Gameplay.MISSION_SLOTS:
		var usados: Array = []
		for m in missions:
			usados.append(str(m["type"]))
		var libres: Array = []
		for t in Gameplay.MISSION_TYPES:
			if not usados.has(str(t["type"])):
				libres.append(t)
		if libres.is_empty():
			break
		var t: Dictionary = libres[_rng_play.randi_range(0, libres.size() - 1)]
		missions.append(Gameplay.make_mission(_rng_play, t, top_pack_price))
		cambio = true
	if cambio:
		_dirty = true
		missions_changed.emit()


## El texto de un encargo, con su objetivo dentro (ver Gameplay.mission_text).
static func mission_text(m: Dictionary) -> String:
	return Gameplay.mission_text(m)


## Algo ha pasado que puede contar para un encargo. `value` es lo que cuenta:
## 1 por sobre, la nota del objeto, etc. Los que se cumplen se cobran solos y
## dejan sitio a uno nuevo.
func mission_event(type: String, value: int, kind: String = "") -> void:
	if missions.is_empty():
		_fill_missions()
	var hechos: Array = []
	var cambio := false
	for m in missions:
		var antes := int(m["progress"])
		if Gameplay.mission_step(m, type, value, kind):
			hechos.append(m)
		if int(m["progress"]) != antes:
			cambio = true
	for m in hechos:
		missions.erase(m)
		add_money(int(m["reward"]))
		notice.emit("Encargo cumplido: +" + PixelNumber.format(int(m["reward"])),
			Palette.GOLD_XL)
	if not hechos.is_empty():
		_fill_missions()
	if cambio or not hechos.is_empty():
		_dirty = true
		missions_changed.emit()


## La mesa que trae un guardado, limpia: fuera los sobres que ya no existan, las
## vidas sin sentido y el botin sin valor. Un guardado de antes de que se guardara
## la mesa no trae la clave y sale vacia, que es lo que habia.
static func _clean_table(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry
		if d.has("pack"):
			var pack_id := str(d["pack"])
			if LootDB.pack_index(pack_id) == 0 and pack_id != str(LootDB.pack_at(0)["id"]):
				continue
			var max_hp := float(LootDB.pack_hp(pack_id))
			out.append({"pack": pack_id,
				"hp": clampf(float(d.get("hp", max_hp)), 1.0, max_hp),
				"rain": bool(d.get("rain", false))})
		elif d.has("loot") and typeof(d["loot"]) == TYPE_DICTIONARY:
			var item: Dictionary = d["loot"]
			if int(item.get("value", 0)) > 0:
				out.append({"loot": item})
	return out


# --------------------------------------------------------------------------- #
# Ajustes
# --------------------------------------------------------------------------- #

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_dirty = true
	settings_changed.emit()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_dirty = true
	settings_changed.emit()


func set_screen_shake(on: bool) -> void:
	screen_shake = on
	_dirty = true
	settings_changed.emit()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_dirty = true
	settings_changed.emit()
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if on
		else DisplayServer.WINDOW_MODE_WINDOWED)


## Enciende o apaga la apertura automatica (los Pinchos). Devuelve false si no
## se ha podido encender, que solo pasa por una cosa: no tener los Pinchos. Quien
## llama es quien avisa al jugador de que le falta (ver game.gd, _locked_notice()).
##
## La regla vive aqui y no en el boton para que valga tambien viniendo de un
## guardado, de los tests o de donde sea: un boton puede saltarse una comprobacion
## que se haga solo al pulsarlo, esto no.
func set_auto_open(on: bool) -> bool:
	if on and not auto_open_unlocked():
		return false
	auto_open = on
	_dirty = true
	settings_changed.emit()
	return true


## Igual que set_auto_open(), pero con SU pieza: comprar solo necesita el PC, y
## no los Pinchos. Antes pedia las dos y eso se quito: tener el PC y que el boton
## siguiera apagado por los Pinchos hacia que la compra pareciera no servir.
func set_auto_buy(on: bool) -> bool:
	if on and not auto_buy_unlocked():
		return false
	auto_buy = on
	_dirty = true
	settings_changed.emit()
	return true


func set_auto_sell(on: bool) -> void:
	auto_sell = on
	_dirty = true
	settings_changed.emit()


# --- auto guardar ------------------------------------------------------------ #

## ¿Esta comprado el AUTO GUARDAR? Sin el, la fila de Ajustes sale en gris.
func autostore_unlocked() -> bool:
	return skill_owned(SkillTree.QOL_AUTOSTORE)


## ¿Esta trabajando? Comprado Y encendido.
func autostore_active() -> bool:
	return autostore_unlocked() and autostore_on


func set_autostore(on: bool) -> bool:
	if on and not autostore_unlocked():
		return false
	autostore_on = on
	_dirty = true
	settings_changed.emit()
	return true


## ¿Esta marcado este valor en una de las tres listas ("kinds", "grades",
## "rarities")? Las notas se guardan como numero.
func autostore_has(list_name: String, value) -> bool:
	return (_autostore_list(list_name)).has(value)


## Marca o desmarca un valor de una lista. Cada boton del panel es uno.
func autostore_toggle(list_name: String, value) -> void:
	var list := _autostore_list(list_name)
	if list.has(value):
		list.erase(value)
	else:
		list.append(value)
	_dirty = true
	settings_changed.emit()


func _autostore_list(list_name: String) -> Array:
	match list_name:
		"kinds":
			return autostore_kinds
		"grades":
			return autostore_grades
	return autostore_rarities


## ¿Se guarda este objeto? Tiene que estar marcado en las TRES listas.
func autostore_wants(item: Dictionary) -> bool:
	return autostore_kinds.has(LootDB.kind_of(item)) \
			and autostore_grades.has(int(item.get("grade", 0))) \
			and autostore_rarities.has(str(item.get("rarity", "common")))


## Lo que viene marcado de serie: todos los tipos y rarezas y las notas altas
## (8, 9 y 10). Guardar todo de serie llenaria el inventario en un minuto.
func _autostore_defaults() -> void:
	autostore_on = false
	autostore_kinds = LootDB.kind_ids()
	autostore_grades = [8, 9, 10]
	autostore_rarities = Palette.RARITY_ORDER.duplicate()


# --- la ficha del objeto ------------------------------------------------------ #

func set_card_mode(mode: String) -> void:
	card_mode = mode if CARD_MODES.has(mode) else "good"
	_dirty = true
	settings_changed.emit()


## ¿Merece este objeto la ficha grande? En "good" (LO BUENO): solo si es EPICO o
## LEGENDARIO. La nota PSA no cuenta: la partida se para por la rareza, no por la
## nota.
func card_worth(item: Dictionary) -> bool:
	match card_mode:
		"always":
			return true
		"never":
			return false
	return CARD_GOOD_RARITIES.has(str(item.get("rarity", "common")))


const CARD_GOOD_RARITIES: Array = ["epic", "legendary"]


# --------------------------------------------------------------------------- #
# Guardado
# --------------------------------------------------------------------------- #

## EMPEZAR DE CERO desde Ajustes (el boton "Reiniciar"). Es hard_reset()
## pero se queda con los ajustes (volumen, pantalla, fichas) y deja una copia
## del guardado en user://packtycoon_borrada.json por si fue sin querer.
##
## Espera un frame a proposito: quien lo llama manda antes al menu, y la
## pantalla de partida, al irse, vuelve a dejar SU mesa en Game.table (ver
## game.gd, _exit_tree). Borrando en el mismo frame, esa mesa vieja volvia.
func reset_progress() -> void:
	await get_tree().process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path),
				ProjectSettings.globalize_path(save_path.get_basename() + "_borrada.json"))
	var prefs := [music_volume, sfx_volume, fullscreen, card_mode, screen_shake]
	hard_reset()
	music_volume = prefs[0]
	sfx_volume = prefs[1]
	fullscreen = prefs[2]
	screen_shake = prefs[4]
	card_mode = prefs[3]
	settings_changed.emit()
	save_game()


## Vuelve al estado inicial y borra el guardado. Lo usan las pruebas de humo y
## las capturas, y reset_progress() (el boton de Ajustes).
func hard_reset() -> void:
	money = START_MONEY
	rebirth_coins = 0
	skills = {}
	ascension_points = 0
	ascensions = 0
	asc_skills = {}
	asc_off = []
	pets = {}
	pets_equipped = []
	inventory = []
	locker = []
	items = []
	while items.size() < LootDB.item_count():
		items.append(0)
	auto_open = false
	auto_buy = false
	auto_buy_packs = _all_pack_ids()
	auto_sell = false
	_autostore_defaults()
	card_mode = "good"
	music_volume = 0.7
	sfx_volume = 0.45
	fullscreen = false
	screen_shake = true
	carry_damage = 0.0
	lifetime_earned = 0
	packs_opened = 0
	items_found = 0
	best_grade = 0
	table = []
	table_reset.emit()
	album = {}
	missions = []
	top_pack_price = 0
	top_pack_index = 0
	perfect_hits = 0
	market_unlocked = false
	market_next = BlackMarket.VAN_FIRST
	van_left = 0.0
	van_sold = []
	auction_next = Auction.VAN_FIRST
	auction_left = 0.0
	auction_lot = ""
	auction_done = false
	potions = {}
	potion_left = {}
	mythics = {}
	mythic_off = []
	seals = 0
	buyer = {}
	happy = {}
	cooldowns = {}
	charged_next = false
	streak = 0
	frenzy_left = 0.0
	rain_left = 0.0
	auto_items_off = []
	_dirty = true
	play_seconds = 0.0
	rebirth_count = 0
	total_seconds = 0.0
	records = RECORDS_START.duplicate()
	for path in [save_path, save_path + BACKUP_SUFFIX]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	money_changed.emit(money)
	inventory_changed.emit()
	locker_changed.emit()
	items_changed.emit()
	skills_changed.emit()
	settings_changed.emit()


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"money": money,
		"rebirth_coins": rebirth_coins,
		"skills": skills,
		"ascension_points": ascension_points,
		"ascensions": ascensions,
		"asc_skills": asc_skills,
		"asc_off": asc_off,
		"pets": pets,
		"pets_equipped": pets_equipped,
		"inventory": inventory,
		"locker": locker,
		"items": items,
		"auto_open": auto_open,
		"auto_buy": auto_buy,
		"auto_buy_packs": auto_buy_packs,
		"auto_items_off": auto_items_off,
		"auto_sell": auto_sell,
		"autostore_on": autostore_on,
		"autostore_kinds": autostore_kinds,
		"autostore_grades": autostore_grades,
		"autostore_rarities": autostore_rarities,
		"card_mode": card_mode,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"fullscreen": fullscreen,
		"screen_shake": screen_shake,
		"lifetime_earned": lifetime_earned,
		"packs_opened": packs_opened,
		"items_found": items_found,
		"best_grade": best_grade,
		"table": table,
		"album": album,
		"missions": missions,
		"top_pack_price": top_pack_price,
		"top_pack_index": top_pack_index,
		"perfect_hits": perfect_hits,
		"market_unlocked": market_unlocked,
		"market_next": market_next,
		"van_left": van_left,
		"van_sold": van_sold,
		"auction_next": auction_next,
		"auction_left": auction_left,
		"auction_lot": auction_lot,
		"auction_done": auction_done,
		"potions": potions,
		"potion_left": potion_left,
		"mythics": mythics,
		"mythic_off": mythic_off,
		"seals": seals,
		"play_seconds": play_seconds,
		"rebirth_count": rebirth_count,
		"total_seconds": total_seconds,
		"records": records,
	}


func save_game() -> void:
	_dirty = false
	# La foto de la mesa, si hay una partida en pantalla (ver `table`).
	if table_provider.is_valid():
		table = table_provider.call()
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path),
				ProjectSettings.globalize_path(save_path + BACKUP_SUFFIX))
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar en %s: %s" % [save_path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()


func load_game() -> void:
	var parsed = _read_save(save_path)
	if parsed == null:
		parsed = _read_save(save_path + BACKUP_SUFFIX)
		if parsed == null:
			return
		push_warning("Guardado ilegible o perdido; se carga la copia.")
	# Con el juego cerrado no se gana nada (se quito el 2026-11-17: no hacia falta).
	_apply(parsed)


## Un guardado leido como diccionario, o null si falta o no se puede leer.
static func _read_save(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else null


func _apply(d: Dictionary) -> void:
	money = int(d.get("money", START_MONEY))
	rebirth_coins = int(d.get("rebirth_coins", 0))
	play_seconds = float(d.get("play_seconds", 0.0))
	market_unlocked = bool(d.get("market_unlocked", false))
	market_next = maxf(0.0, float(d.get("market_next", BlackMarket.VAN_FIRST)))
	van_left = clampf(float(d.get("van_left", 0.0)), 0.0, BlackMarket.VAN_LIFE)
	van_sold = []
	if typeof(d.get("van_sold")) == TYPE_ARRAY:
		for id in d["van_sold"]:
			if not BlackMarket.box_by_id(str(id)).is_empty():
				van_sold.append(str(id))
	auction_next = maxf(0.0, float(d.get("auction_next", Auction.VAN_FIRST)))
	auction_left = clampf(float(d.get("auction_left", 0.0)), 0.0, Auction.VAN_LIFE)
	auction_lot = str(d.get("auction_lot", ""))
	if Auction.lot_by_id(auction_lot).is_empty():
		auction_lot = ""
		auction_left = 0.0
	auction_done = bool(d.get("auction_done", false))
	potions = {}
	potion_left = {}
	for pair in [["potions", potions], ["potion_left", potion_left]]:
		var raw = d.get(pair[0], {})
		if typeof(raw) == TYPE_DICTIONARY:
			for id in raw:
				if Auction.POTIONS.has(str(id)) and float(raw[id]) > 0.0:
					(pair[1] as Dictionary)[str(id)] = int(raw[id]) if pair[0] == "potions" \
							else float(raw[id])
	mythics = {}
	var raw_m = d.get("mythics", {})
	if typeof(raw_m) == TYPE_DICTIONARY:
		for kind in raw_m:
			var it = raw_m[kind]
			if typeof(it) == TYPE_DICTIONARY and not Auction.mythic_by_kind(str(kind)).is_empty():
				it["grade"] = clampi(int(it.get("grade", 1)), 1, 10)
				it["mythic"] = true
				mythics[str(kind)] = it
	mythic_off = []
	if typeof(d.get("mythic_off")) == TYPE_ARRAY:
		for kind in d["mythic_off"]:
			if mythics.has(str(kind)) and not mythic_off.has(str(kind)):
				mythic_off.append(str(kind))
	seals = maxi(0, int(d.get("seals", 0)))
	# Un guardado de antes del contador: si ya tenia monedas o arbol, ya habia
	# hecho rebirth (y no le toca otra vez el minimo del primero).
	var tenia_arbol: bool = typeof(d.get("skills")) == TYPE_DICTIONARY \
			and not (d["skills"] as Dictionary).is_empty()
	rebirth_count = int(d.get("rebirth_count",
			1 if int(d.get("rebirth_coins", 0)) > 0 or tenia_arbol else 0))
	# El arbol de mejoras, limpio contra los nodos que existen de verdad: un
	# guardado de antes del arbol no trae la clave (y sale vacio, que es lo
	# correcto: nadie habia comprado nada) y uno tocado a mano no puede meter un
	# nodo inventado ni un nivel de mas.
	skills = SkillTree.clean_levels(d.get("skills", {}))
	# Los nodos quitados del arbol devuelven lo que costaron (ver SkillTree.REFUND).
	var raw_skills = d.get("skills", {})
	if typeof(raw_skills) == TYPE_DICTIONARY:
		for id in SkillTree.REFUND:
			if int(raw_skills.get(id, 0)) > 0:
				rebirth_coins += int(SkillTree.REFUND[id])
	ascension_points = maxi(0, int(d.get("ascension_points", 0)))
	ascensions = maxi(0, int(d.get("ascensions", 0)))
	total_seconds = maxf(0.0, float(d.get("total_seconds", 0.0)))
	records = RECORDS_START.duplicate()
	if typeof(d.get("records")) == TYPE_DICTIONARY:
		for k in RECORDS_START:
			records[k] = (d["records"] as Dictionary).get(k, RECORDS_START[k])
	# Un guardado de antes de los records que ya habia hecho rebirth o ascendido:
	# ese tiempo no se sabe, y "todavia no" seria mentira.
	if float(records["first_rebirth"]) == NO_RECORD and (rebirth_count > 0 or ascensions > 0):
		records["first_rebirth"] = OLD_RECORD
	if float(records["first_ascension"]) == NO_RECORD and ascensions > 0:
		records["first_ascension"] = OLD_RECORD
	# Limpio contra los nodos que existen, como el arbol del rebirth.
	asc_skills = {}
	if typeof(d.get("asc_skills")) == TYPE_DICTIONARY:
		for id in d["asc_skills"]:
			if not AscensionTree.node_by_id(str(id)).is_empty() and bool(d["asc_skills"][id]):
				asc_skills[str(id)] = true
	asc_off = []
	if typeof(d.get("asc_off")) == TYPE_ARRAY:
		for id in d["asc_off"]:
			if asc_skills.has(str(id)) and not asc_off.has(str(id)):
				asc_off.append(str(id))
	# Limpio contra las mascotas que existen y con el nivel entre 0 y el maximo.
	pets = {}
	if typeof(d.get("pets")) == TYPE_DICTIONARY:
		for id in d["pets"]:
			var nivel := clampi(int(d["pets"][id]), 0, PetDB.MAX_LEVEL)
			if not PetDB.pet_by_id(str(id)).is_empty() and nivel > 0:
				pets[str(id)] = nivel
	# Las equipadas: solo las que se tienen, sin repetir y sin pasar de SLOTS. Un
	# guardado de antes de equipar no trae la clave: se equipan las primeras que
	# tenga, para que no se quede de golpe sin ningun bonus.
	pets_equipped = []
	var equipadas = d.get("pets_equipped", pets.keys())
	if typeof(equipadas) == TYPE_ARRAY:
		for id in equipadas:
			if pets.has(str(id)) and not pets_equipped.has(str(id)) \
					and pets_equipped.size() < pet_slots():
				pets_equipped.append(str(id))
	inventory = d.get("inventory", [])
	if typeof(inventory) != TYPE_ARRAY:
		inventory = []
	# El armario: los objetos expuestos. Un guardado de antes de que existiera no
	# trae la clave y el armario sale vacio, que es lo correcto (los objetos
	# siguen donde estaban, en el inventario).
	locker = d.get("locker", [])
	if typeof(locker) != TYPE_ARRAY:
		locker = []
	# Acepta el guardado viejo, que llamaba "tools" a lo mismo.
	items = d.get("items", d.get("tools", []))
	if typeof(items) != TYPE_ARRAY:
		items = []
	while items.size() < LootDB.item_count():
		items.append(0)
	# Y se recortan al tope de cada uno: un guardado puede traer un nivel de mas
	# si los maximos cambian (el PC y los Pinchos son de compra unica y su tope es
	# 1, asi que un 8 guardado de antes se queda en 1).
	for i in items.size():
		items[i] = clampi(int(items[i]), 0, LootDB.item_max_level(i))
	auto_open = bool(d.get("auto_open", false))
	auto_buy = bool(d.get("auto_buy", false))
	# La lista de sobres de la compra automatica, limpia contra los sobres que
	# hay de verdad: un guardado viejo puede traer ids de sobres que ya no
	# existen, y no se nota hasta que la compra automatica se queda quieta.
	var guardados = d.get("auto_buy_packs", null)
	if typeof(guardados) == TYPE_ARRAY:
		auto_buy_packs = []
		for i in LootDB.pack_count():
			var pack_id := str(LootDB.pack_at(i)["id"])
			if (guardados as Array).has(pack_id):
				auto_buy_packs.append(pack_id)
	else:
		auto_buy_packs = _all_pack_ids()
	auto_items_off = []
	if typeof(d.get("auto_items_off")) == TYPE_ARRAY:
		for item_id in d["auto_items_off"]:
			if LootDB.item_index(str(item_id)) >= 0:
				auto_items_off.append(str(item_id))
	auto_sell = bool(d.get("auto_sell", false))
	# El auto guardar: un guardado de antes no trae nada y sale lo de serie. Las
	# listas se limpian contra lo que existe (JSON devuelve las notas como float).
	_autostore_defaults()
	autostore_on = bool(d.get("autostore_on", false))
	if typeof(d.get("autostore_kinds")) == TYPE_ARRAY:
		autostore_kinds = LootDB.kind_ids().filter(func(k): return (d["autostore_kinds"] as Array).has(k))
	if typeof(d.get("autostore_grades")) == TYPE_ARRAY:
		autostore_grades = []
		for g in d["autostore_grades"]:
			if int(g) >= 1 and int(g) <= LootDB.GRADE_MAX and not autostore_grades.has(int(g)):
				autostore_grades.append(int(g))
	if typeof(d.get("autostore_rarities")) == TYPE_ARRAY:
		autostore_rarities = Palette.RARITY_ORDER.filter(
				func(r): return (d["autostore_rarities"] as Array).has(r))
	card_mode = str(d.get("card_mode", "good"))
	if not CARD_MODES.has(card_mode):
		card_mode = "good"
	music_volume = float(d.get("music_volume", 0.7))
	sfx_volume = float(d.get("sfx_volume", 0.45))
	fullscreen = bool(d.get("fullscreen", false))
	screen_shake = bool(d.get("screen_shake", true))
	lifetime_earned = int(d.get("lifetime_earned", 0))
	packs_opened = int(d.get("packs_opened", 0))
	items_found = int(d.get("items_found", 0))
	best_grade = int(d.get("best_grade", 0))
	table = _clean_table(d.get("table", []))
	album = {}
	var guardado_album = d.get("album", {})
	if typeof(guardado_album) == TYPE_DICTIONARY:
		for key in guardado_album:
			if Gameplay.album_items().has(str(key)):
				album[str(key)] = clampi(int(guardado_album[key]), 1, 10)
	missions = []
	var guardados_m = d.get("missions", [])
	if typeof(guardados_m) == TYPE_ARRAY:
		for m in guardados_m:
			if typeof(m) == TYPE_DICTIONARY and m.has("type") and m.has("goal"):
				missions.append(m)
	top_pack_price = int(d.get("top_pack_price", 0))
	top_pack_index = int(d.get("top_pack_index", 0))
	perfect_hits = int(d.get("perfect_hits", 0))
	# Y cada automatizacion se cae si no esta SU pieza: un guardado que venga con
	# ellas encendidas y sin Pinchos o sin PC (de una version anterior, o de haber
	# tocado el fichero) no puede dejar la mesa abriendose o comprando sola.
	if not auto_open_unlocked():
		auto_open = false
	if not auto_buy_unlocked():
		auto_buy = false
	# Y el armario se recorta a sus huecos: con el armario al nivel 2 caben 2
	# objetos expuestos. Un guardado que traiga mas (de una partida en la que el
	# armario estaba mas alto, o tocado a mano) devuelve el resto al inventario en
	# vez de tirarlo, que es lo unico que no pierde nada.
	while locker.size() > locker_slots():
		inventory.append(locker.pop_back())
	_dirty = false
