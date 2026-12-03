# PACK TYCOON — segunda entrega

Incremental 2D de abrir paquetes, hecho en **Godot 4.7** con los sprites que genera
`tools/make_sprites.py`. El documento de diseño original (`Idea.pdf`) no se publica
aqui; este README explica lo mismo que hacia falta saber de el.

La **primera entrega** fue el bucle de principio a fin: comprar sobres, abrirlos,
revelar el botín, venderlo o guardarlo, mejorar y reiniciar. La **segunda
entrega** pule ese bucle con lo que dijeron las primeras partidas de prueba. No
está todo lo del documento (el final está en *Qué falta*).

**Para verlo de un vistazo:**
[`PackTycoon_trailer.mp4`](PackTycoon_trailer.mp4) es el tráiler (2 min, tipo
Steam, grabado del juego de verdad) y [`PackTycoon_documento.pdf`](PackTycoon_documento.pdf)
cuenta la idea, cómo está construido y las partes importantes del código, con capturas.

### La idea del juego, en corto

Abres sobres en una mesa de trastienda. Cada sobre es de un tipo (cartas,
vinilos, zapatillas, electrónica o juguetes) y de un escalón (normal, ORO, LUJO
o MITO: más caro, más vida, mejor botín). Lo que sale tiene **rareza** y **nota
PSA** del 1 al 10, y con eso un precio. Con ese dinero se compran sobres más
caros y **mejoras** en la tienda. Lo que vale la pena se **expone en el
armario**, que da un bonus según el tipo (cartas daño, vinilos dinero,
zapatillas velocidad, electrónica rebirth, juguetes suerte). Al
juntar 750.000 se puede hacer **rebirth**: empiezas de cero a cambio de monedas
para un **árbol de mejoras** permanente, que también quita trabajo (auto guardar,
automatizaciones...) y sube la racha, la zona dorada y los eventos. Por el camino hay **eventos** (sobre dorado,
comprador VIP, hora feliz), **encargos** y un **álbum** de colecciones.

### Qué trae la segunda entrega

- **Animaciones por todas partes**: los paneles entran y salen, los sobres caen y
  chocan contra la mesa, todo lo que se pulsa crece al pasar el ratón, los
  eventos x2 bajan como cartel con destello dorado y comprar una mejora tira
  confeti. Ver *Animaciones*.
- **La tienda en cartón**: la caja de cartón con las fichas de papel, TIENDA en
  su cinta roja con las letras de los precios y el dinero en su etiqueta.
- **Equilibrio**: el daño ya no lo sube cualquier compra (las Tijeras son el
  item del daño), las monedas de rebirth crecen con la raíz cuarta del dinero
  (×7: 750.000 dan 7 monedas) y el
  armario da según nota, rareza, escalón y tipo, con menos por repetir tipo.
- **Auto guardar**: un nodo del árbol (2 monedas) y un filtro en Ajustes con un
  botón por tipo, por nota PSA y por rareza. Lo que cumple se guarda; lo demás se
  vende.
- **La ficha del objeto ya no molesta**: sale solo con lo que merece la pena, y
  no se salta sin querer al hacer spam de clics.
- **Encargos con sentido**: pagan según lo difícil que son, y los nuevos piden
  guardar un tipo con una **nota exacta** (también bajas).

---

## Cómo abrirlo

Apunta `G` al ejecutable de Godot 4.7 de tu máquina (puedes bajarlo de
[godotengine.org](https://godotengine.org/download) si no lo tienes):

```bash
G=/ruta/a/Godot_v4.7.2-stable_linux.x86_64

cd "ruta/de/este/proyecto"
$G --path . --editor
```

Y para jugar sin editor:

```bash
$G --path .
```

La primera vez Godot importa los ~460 PNG de `Sprites/` (tarda unos segundos).
A partir de ahí, botón de arriba a la derecha para jugar.

### El editor se ve vacío, ¿está roto?

No. Al abrir el proyecto el visor del editor sale **en blanco a propósito**:
las escenas tienen un solo nodo y toda la interfaz se monta en código (ver
*Las escenas tienen un solo nodo*, más abajo). El editor solo dibuja lo que hay
escrito en el `.tscn`, y ahí no hay ningún botón todavía.

Para ver el juego hay que **ejecutarlo**: `F5`, o el botón **▶** de arriba a la
derecha. En 10 segundos se ve la pantalla de inicio con JUGAR y AJUSTES.
El título («Pack» encima de «Tycoon», con aire entre las dos palabras) va
**letra a letra y ondula**: cada letra sube y baja unos píxeles un poco después
que la de su izquierda, así que por el título pasa una ola (`Menu._process`,
`WAVE_AMP` / `WAVE_SPEED` / `WAVE_STEP`).

---

## El bucle

1. **Columna de sobres de la izquierda** → compras un paquete a ciegas, sin abrir
   ningún menú. Cae en un punto al azar de la mesa. Hay **veinte sobres: cinco
   tipos × cuatro escalones** (normal, ORO, LUJO y MITO), alternados en la
   columna (sobre, vinilo, zapatillas, electrónica, juguetes, y otra vez con más
   precio y más botín):

   | | escalón 1 | ORO | LUJO | MITO |
   |---|---|---|---|---|
   | **SOBRES** | gratis | 6.000 | 130.000 | 2.800.000 |
   | **VINILOS** | 500 | 11.000 | 240.000 | 5.200.000 |
   | **ZAPATILLAS** | 900 | 20.000 | 450.000 | 9.600.000 |
   | **ELECTRÓNICA** | 1.700 | 38.000 | 830.000 | 18.000.000 |
   | **JUGUETES** | 3.200 | 70.000 | 1.500.000 | 33.000.000 |

   La escalera sube **×1,85 de sobre en sobre** y el de arriba del todo es un
   **techo**: con ×2,5 (hasta 9.500 millones) el dinero de una partida larga
   crecía sin parar y aguantar siempre daba más monedas que reiniciar.

   La columna **tiene scroll**: veinte filas de 232 px son 4640 px de lista en una
   ventana de 752, así que la columna es una ventana a la lista larga (rueda del
   ratón o la barra, fina y atenuada) en vez de veinte filas apiñadas. En la
   ventana se ven tres filas y pico. La columna es ancha lo que le deja la mesa:
   ensancharla pedía rehacer la mesa y su fondo, así que todo lo que creció
   (dibujo, nombre y precio, un 50 % más grandes) creció hacia abajo, y el scroll
   es el precio que se paga por eso.

   Cada fila va en **dos líneas**: el **nombre** arriba en crema, a lo ancho de
   toda la columna, y debajo el hueco del sobre con la chapita del precio al
   lado. El nombre estuvo a la derecha del dibujo y ahí no había forma de
   agrandarlo: al lado de un hueco de 176 px quedaban 294 px, y «ELECTRÓNICA 3»
   no cabía a un tamaño legible. Con el nombre arriba cabe a 28 sin tocar el
   dibujo.

   La chapita del precio es **alta a propósito**, no solo ancha: el dibujo de la
   cinta solo pinta una banda en medio (un 59 % del alto con el que se estira, ver
   `PACK_TAG_INK`), así que con la chapa baja el número se salía por arriba y por
   abajo y se leía *encima* de la cinta. El smoke test compara el precio contra la
   **banda**, no contra el hueco del sprite.

   El hueco del sobre es un cuadrado oscuro sin marco con el **dibujo del sobre
   escalado por su dibujo** (`UIKit.fit_art` mide la tinta con
   `Sprites.used_rect`), de forma que los cuatro tipos llenan su hueco aunque
   ocupen trozos muy distintos del lienzo de 512 (las cartas 256×496, las
   zapatillas 480×272) — con el marco de ranura que había antes, dentro quedaba
   siempre un hueco de más.

   Detrás de todo eso va un **fondo negro opaco** (`PackBackdrop`, un `ColorRect`
   sin alfa). La columna estuvo sin fondo, y sobre las monedas, las cajas y los
   estantes claros de la trastienda los nombres y los precios de ocho y nueve
   cifras no había quien los leyera: con un fondo propio, la columna es una
   tienda y no un texto pegado al decorado. La raya dorada de su borde derecho
   (`PackEdge`) es la misma que separa la barra de arriba de la mesa.

   El **SOBRES** del primer escalón es gratis en cualquier momento de la partida
   (su chapita pone GRATIS): además del sobre con el que se empieza, es el seguro
   para no quedarse nunca sin poder abrir nada. Los escalones de un tipo dan
   **los mismos objetos**, multiplicados por el escalón (`vmult`), y el precio va
   en escalera de verdad: **ningún sobre de un escalón es más barato que los del
   anterior**. Antes de los veinte, los dos primeros escalones iban a ×2,5–×2,7
   de un sobre al siguiente: con la escalera vieja (500, 1.900, 6.000, 15.000…) el salto
   de las zapatillas a la electrónica se comía siete minutos de partida sin
   desbloquear nada. Cuando los escalones se cruzaban —SOBRES ORO a
   4.000, más barato que la ELECTRÓNICA del escalón 1— no había ninguna razón
   para comprar la electrónica ni las zapatillas del escalón 1: con el mismo
   precio por dinero y más botín arriba, lo racional era saltárselas, y se
   quedaban sin comprar nunca. A cambio, **cada sobre paga un 35 % más de lo que
   cuesta** (un 32 % del escalón ORO para arriba): lo que compra subir de escalón es capital
   (mueve más dinero por el mismo porcentaje), no rentabilidad, así que ni el de
   arriba es un chollo ni el de abajo una pérdida. Y aguantan más: la vida va con
la **raíz** del precio (21,5 × √precio): del 215 del básico (que es gratis y va
puesto a mano) a los 123.508 de JUGUETES MITO. Un sobre que cuesta cuatro veces más no es
   cuatro veces más duro, es el doble: eso deja el ritmo de la partida en el
   **daño del jugador** —los items— y no en lo caro que sea el sobre, y es lo
   que hace que una partida dure unos trece minutos en vez de dos minutos. La
   **TIENDA** se ha quedado con los diez items.
2. **Clic en el paquete** → arranca la carga. Sale un anillo que se llena **por
   detrás del paquete**, rodeándolo, y el paquete va temblando. Cada carga
   completa es un **golpe**: el paquete tiene una resistencia y hacen falta
   **varios clics** para bajarla a cero, uno por ciclo (no se abre solo de una
   tirada). La resistencia **no se enseña en ninguna barra**: lo dice el propio
   dibujo, que se agrieta en tres tramos y acaba abierto. Un ciclo dura **1,65 s** y, sin
   nada comprado, cada golpe quita **45** de daño: el sobre básico (215 de vida,
   gratis) se abre en **cinco golpes**. El ritmo es lento **a propósito** —la
   barra bajaba tan rápido que no daba tiempo a verla— y quien lo devuelve son
   los **Guantes**, un 15 % de velocidad por nivel. A medida que se daña, el
   sprite cambia (agrietado, roto...).

   **La carga no baja de 0,8 s** (`Gameplay.MIN_CHARGE`). Sin tope, con las
   piezas al máximo y el árbol entero la vuelta duraba 0,14 s (el tramo del
   perfecto, 27 ms), y con las mascotas 0,05 s: imposible acertar un perfecto.
   Con 0,8 s el perfecto dura 160 ms. **La zona dorada nunca dura menos de 80 ms**
   (`Gameplay.SWEET_MIN_SECONDS`, 2026-11-24): con la carga rápida se ensancha
   (`Gameplay.sweet_zone(bonus, charge)`); antes, en el tope de 0,6 s, duraba
   30 ms y era imposible. Con la carga lenta del principio sigue siendo el 5 % de
   siempre. El simulador no lo mide (no cambia el daño por segundo). **La velocidad que
   pasa del tope no se pierde: se vuelve daño** en la misma proporción
   (`Game.speed_overflow`, dentro de `Game.damage_multiplier`): si sin tope
   cargarías el triple de rápido, cada golpe pega el triple. El daño por segundo
   es el mismo; solo cambia que se puede apuntar. `Game.raw_charge_time` es la
   carga sin tope, y el simulador aplica la misma regla. **En pantalla se dice**
   (2026-11-23): en el tope, la ficha de los Guantes pone «Ahora: … (en el tope:
   daño xN)», y los nodos Velocista y Turbo del árbol lo explican en su detalle.
3. Cuando la resistencia llega a cero, sale la **tarjeta de revelado**: objeto, rareza,
   estado de conservación, nota PSA de 1 a 10 y el valor final. Abajo tiene los
   dos botones de la decisión: **GUARDAR** (al inventario) y **VENDER** (dinero
   ahora). **No hay tercera salida**: `ESPACIO`, `ENTER` y `ESC` son GUARDAR. Un
   clic fuera de los botones no la cierra, y en su primer medio segundo no hace
   caso a nada (ver *Auto guardar y la ficha del objeto*). Además, la ficha solo
   sale con lo **épico y lo legendario** (la nota PSA no cuenta); **lo demás se
   vende en el momento** con un rótulo que sube (nombre,
   PSA y lo que ha pagado).
4. **Nada se queda en la mesa.** Cada objeto acaba en el inventario o vendido en
   el momento: en la mesa solo hay sobres. (Antes lo que no tenía ficha caía en la
   mesa y se quedaba ahí en el limbo hasta venderlo; con eso se fueron también el
   botón VENDER de la barra, la tecla `V` y la mejora MESA LIMPIA.) Lo guardado
   se vende **de uno en uno** (clic derecho en el objeto) o de golpe con **VENDER
   TODO**, en el panel del armario, que es donde vive el inventario.

La mesa es una superficie de verdad, no una rejilla de huecos: el sprite
`bg_table` la dibuja entera (1344×752, que es lo que le deja la columna de
sobres) y los sobres caen donde haya aire (ver más abajo cómo se elige el
sitio). Se arrastran manteniendo pulsado y no pueden salirse de ella. Caben **8** a la vez
(el **Cajón** amplía ese límite).

Encima hay dos automatizaciones, los dos iconos de la barra superior. **Cada una
necesita su pieza** (los Pinchos y el PC): hasta que no la tienes, su botón sale
atenuado y al pulsarlo el aviso dice qué falta.

| Icono | Qué hace | Pieza |
|---|---|---|
| `ui_icon_auto_open` | Abre sola los paquetes que estén esperando en la mesa | Pinchos |
| `ui_icon_auto_buy`  | Compra sola el más barato de los sobres marcados en su mini menú | PC |

Y en **AJUSTES**, la casilla de **venta automática**: con ella puesta, todo lo que
salga de una caja se vende en el momento, sin tarjeta de revelado y sin llegar a
tocar la mesa.

Los **items** de la tienda ya no acortan la espera: cambian **cómo se abre** el
paquete. Son **diez** —los ocho del `Idea.pdf`, los **Guantes** (velocidad) y el
**Dólar**, que abarata los sobres— y hay **dos clases**, que se distinguen de un vistazo en la tienda:

- **Los ocho con niveles suben de nivel**, hasta **8**: cada nivel cuesta ×1,6
  el anterior —las **Tijeras** y los **Guantes** aparte: sus tres primeras
  mejoras suben poco (×1,4 cada una, `SOFT_COST_GROWTH`, para que el principio
  no se ponga cuesta arriba) y a partir de la cuarta el precio se dispara (×2,8);
  el **Dólar** usa esa misma escalera suave con un salto menor (×2,3), de 900 a
  unos 113.500— y da más efecto.
  Cada nivel comprado de *cualquiera* de ellos sube el daño un 4 % sobre la
  base (`DAMAGE_PER_LEVEL`) y acelera un 3 % la carga. La fila lleva los **puntos de nivel** a la
  vista y, al llegar al tope, deja de enseñar precio y pone **AL TOPE**.
- **El PC y los Pinchos son de compra única**: se pagan una vez y ya está. Su
  efecto es un sí o un no —la automatización está encendida o no—, así que
  pagarlos ocho veces no tendría sentido. Su fila lo **dice**: donde los otros
  llevan los puntos de nivel pone **COMPRA ÚNICA**, y al comprarlos quita la
  chapa del precio y pone **COMPRADO**. Sin ese rótulo la fila solo se
  distinguía por lo que *no* tenía (ni puntos ni segundo precio), y eso hay que
  deducirlo; con él, que no vuelvan a la tienda deja de ser una sorpresa.
- **La tienda es la caja de cartón claro** (`ui_panel_carton`, estilo A de las
  maquetas con el precio del estilo C): una cinta de embalar cruza la cabecera.
  Encima, **TIENDA** va en una cinta roja (`ui_tag_price`) con las letras
  doradas de los precios (`num_T`, `num_E`... ver `NUM_LETTERS` en
  `tools/make_sprites.py`), y el dinero en una etiqueta de papel crema con su
  celo, a la derecha, que crece hacia la izquierda con la cifra. Sueltos sobre la cinta parecían flotar. Solo la tienda usa ese panel; los
  demás siguen con el oscuro, porque su texto crema no se leería en el claro.
- **Cada item es una ficha de papel crema** pegada con un trozo de celo y con
  sombra, el texto en oscuro y sin contorno; el precio va en una cinta roja que
  cruza la ficha entera y asoma por los lados. Los puntos de nivel comprados van
  en rojo, como la cinta. La ficha comprada o al tope se oscurece y lleva el
  filete y el rótulo en dorado oscuro. Un precio que no te llega se apaga en
  gris (`Palette.PRICE_OFF`): en rojo no se leería sobre la cinta roja.

Quién es cuál no lo decide una lista aparte: son `LootDB.AUTO_ITEM_OPEN` y
`LootDB.AUTO_ITEM_BUY` (los mismos ids que encienden las automatizaciones), y lo
contesta `LootDB.item_max_level()`.

| Item | Qué hace |
|---|---|
| **Tijeras** | El item de daño: **+35 % de daño por golpe por nivel** (más el 4 % que da cualquier nivel: un 39 %) (las tres primeras mejoras salen baratas y suben poco; después el precio se dispara) |
| **Guantes** | El item de velocidad: **+15 % de velocidad de golpe por nivel** (misma escalera que las Tijeras, un poco más caros) |
| **Trébol** | +2 % de peso a los objetos que no son comunes por nivel |
| **Cajón** | +2 huecos de mesa por nivel, y +5 por nivel a partir del 5 |
| **Ojo verde** | +5 % de probabilidad de crítico por nivel (el 40 % a los ocho) |
| **Láser** | +5 % de daño en cada crítico por nivel |
| **PC** | **Compra única**: enciende la compra automática (y solo eso: no necesita los Pinchos) |
| **Pinchos** | **Compra única**: encienden la apertura automática, golpean la mesa solos |
| **Armario** | Abre el panel del armario: expone objetos del inventario, **un hueco por nivel (de 1 a 8)** |
| **Dólar** | **-5 % de precio en todos los sobres por nivel** (un 40 % a los ocho). Las tres primeras mejoras son baratas y las últimas, muy caras |

### El armario: exponer objetos

El armario es un **trato con vuelta atrás**: un objeto expuesto sale del
inventario (ya no se puede vender) y a cambio da el bonus de su tipo, que es la
única forma de subir los cinco stats del juego. Se pulsa el objeto en el
inventario y entra en la vitrina; se pulsa en la vitrina y vuelve. Sin la pieza
comprada no hay huecos donde ponerlo, y por eso el armario sube de nivel como
los demás items: **un hueco por nivel, de 1 a 8**, y los ocho marcos se dibujan
siempre —los que no son tuyos, apagados— para que se vea que subirlo sirve para
algo.

**El panel va con el estilo de la tienda de mascotas** (cartón, cinta roja con
«Armario», fichas de papel con celo): a la izquierda el inventario en fichas de
papel (el dibujo grande y lo que vale), a la derecha las ocho vitrinas como
fichas (el objeto, lo que da —«+20 % daño»— y lo que vale; las que no son tuyas,
apagadas y con «Cerrado»), y debajo una nota de papel con **lo que te da** el
armario, tipo a tipo. **Vender todo** está en la cabecera, donde la tienda de
mascotas lleva el saldo.

**Los cinco tipos de botín no dan lo mismo**, y cada uno va a su stat:

| Tipo de botín | Qué sube |
|---|---|
| **CARTAS** | el daño del golpe |
| **VINILOS** | el dinero que dan las ventas |
| **ZAPATILLAS** | la velocidad de carga del clic |
| **ELECTRÓNICA** | las monedas de rebirth |
| **JUGUETES** | la suerte (más botín raro, épico y legendario, como el Trébol) |

Los **JUGUETES** son PELUCHE (común), ROBOT DE HOJALATA (raro), FIGURA EN CAJA
(épico) y COHETE DE HOJALATA (legendario), y su colección del álbum da **+10 %
de suerte**.

Cuánto aporta cada objeto (`LootDB.bonus_for`) sale de cuatro cosas:

- **La nota PSA**: de un **2 % en la nota 1 a un 25 % en la 10**.
- **La rareza** (×1 común, ×1,2 raro, ×1,45 épico, ×1,75 legendario) y **el
  escalón del sobre** del que salió (×1, ×1,3, ×1,7, ×2,2): lo que vale más, da más.
  Antes un común del sobre gratis daba lo mismo que un legendario de escalón 3
  con la misma nota.
- **El tipo** (`LOCKER_KIND_WEIGHT`): cartas ×1, vinilos ×0,6, zapatillas ×1,2,
  electrónica ×0,4 y juguetes ×1,5. No valen lo mismo: el dinero de los vinilos lo multiplica
  todo, y la electrónica multiplica las monedas directamente.
- **Repetir tipo da menos** (`LOCKER_SAME_KIND`): de cada tipo, la mejor pieza
  cuenta entera, la segunda un 60 %, la tercera un 36 %...

Así llenar el armario solo de vinilos ya no es lo mejor. Con `BalanceTest
armario` (el optimizado jugando 30 min sin reiniciar), las monedas que daría el
rebirth son: solo vinilos 9,7, solo cartas 9,9, solo zapatillas 8,5, solo
electrónica 11,6 (pero con un tercio menos de dinero) y **los cuatro mezclados
14,3**. Antes eran 173 / 152 / 85 / 295 / 1.265: con este cambio y la fórmula
nueva de las monedas (ver el rebirth) todo eso bajó.

> Estas cifras se midieron con la raíz **cúbica** de las monedas y antes de los
> JUGUETES. Con la raíz cuarta ×7 de ahora los números absolutos cambian; la
> conclusión (mezclar tipos es lo mejor) hay que volver a medirla con
> `BalanceTest armario`.

Las zapatillas siguen siendo las flojas: cuando llevas varios sobres a la vez,
lo que limita es el clic y no la carga, así que más velocidad apenas se nota.

En la pantalla de partida **no hay inventario**: la tira de abajo es **la
vitrina** (los objetos expuestos de un vistazo, y cada hueco abre el panel), y la
chapa **ARMARIO** de la barra de arriba va pegada a las dos automatizaciones, que
son las tres cosas que se encienden y se miran de reojo mientras la mesa trabaja.
Dentro del panel está lo que hace falta para decidir: **el inventario a la
izquierda** (50 huecos, con scroll) y **las vitrinas a la derecha**, con la suma
de cada bonus debajo y **VENDER TODO** al pie, que vacía el inventario de una vez.

En el inventario **el clic izquierdo expone y el clic derecho vende ese objeto**,
y solo ese: es lo que hacía falta para deshacerse de lo barato sin tocar lo bueno,
que con VENDER TODO era todo o nada. El gesto no se ve, así que lo dicen dos
sitios: el tooltip de cada hueco («Exponer NOMBRE (+8 % DAÑO) - clic derecho:
vender por 1.234») y la leyenda **CLIC: EXPONER - CLIC DERECHO: VENDER UNO**, en
la columna del inventario entre su rótulo y los huecos. El objeto vendido sale del inventario y paga su valor, el mismo número
que enseña su hueco. Las vitrinas no se venden así: lo expuesto vuelve antes al
inventario, que es la regla que ya tenía.

La **barra de arriba** lleva, de izquierda a derecha: el dinero con su moneda, el
**contador de monedas de rebirth** (el cerdito dorado y su número), el contador de
la mesa, los tres iconos (apertura automática, compra automática y armario), la
**TIENDA** y el **REBIRTH**, con los ajustes en el extremo (el VENDER que había
entre el armario y la tienda se quitó: ya no hay objetos en la mesa que vender). La
chapa del REBIRTH es **del mismo tamaño que la de TIENDA** (256 px de ancho, con
el cerdito al lado de la palabra) y las monedas de rebirth tienen **contador
propio en la barra**, no solo dentro del árbol de mejoras: son la moneda con la
que se compra ese árbol, así que hay que saber cuántas quedan **sin abrir nada**. Como la barra ya iba justa, el grupo de la
derecha se corrió otra vez a la izquierda: los tres iconos están a 808/904/1000,
la TIENDA a 1400 y el REBIRTH a 1672; el dinero se ancla a 128
con 252 px de tope, el cerdito es **del mismo tamaño que la moneda del dinero** y
va **pegado al último dígito** (se recoloca cada vez que el contador gana o
pierde una cifra, así que no flota en medio de la barra cuando hay poco dinero), y
el contador de la mesa pasó a 24 px de letra en una caja de 192 a x 656 para no
tocarlos.

Los sobres caen en la mesa **repartidos y con aire**: se
recorre la mesa entera en una rejilla y se elige uno de los sitios que no pisan a
nadie (16 px de hueco entre cajas, que con el dibujo de dentro son 44 px de aire
a la vista), y solo cuando de verdad no cabe otro se apila. Antes se probaban 40
puntos al azar y salían tres objetos encima de otro con media mesa vacía al lado.

### El rebirth y el árbol de mejoras

El rebirth está en la **barra de la partida, pegada a la TIENDA**, y no en el menú:
es la otra cosa que se hace «cuando se para» (vender, entrar en la tienda y
reiniciar la partida), y además es algo que se hace jugando, porque el requisito
—el dinero— se junta dentro de la partida. El **menú no tiene nada de esto** —es
la pantalla de empezar—: estuvo ahí con su hucha, su contador y su chapa, y en una
partida nueva lo que se veía era una hucha con un cero y un «TE FALTAN 120.000» en
rojo, o sea un sistema anunciado antes de que el jugador supiera que existe.

La chapa **REBIRTH** se puede pulsar siempre, también cuando la partida todavía no
llega: abre el árbol, que es quien dice cuánto falta. Sale **apagada** mientras no
haya nada que decidir, como los dos iconos de las automatizaciones. Las monedas se
leen **en su contador de la barra**, al lado del dinero, y en el tooltip de la
chapa.

El rebirth **reinicia la partida entera** (dinero, items, inventario y armario) y
a cambio te llevas **monedas**, que ya no se pierden nunca más: se **gastan en el
árbol de mejoras**. Lo que pasa de una partida a la siguiente son las monedas y lo
que hayas comprado con ellas, y por eso el rebirth se hace **desde dentro del
árbol**: arriba está el botón, con lo que te llevas (cuántas monedas y cuánto
multiplica la Electrónica del armario), y debajo, lo que se compra con ellas.

**Cuántas monedas:** **7 × la raíz cuarta** del dinero del contador, medido en
requisitos (`LootDB.rebirth_coins_for`, `REBIRTH_COIN_POWER` y
`REBIRTH_COIN_SCALE`). 750.000 dan 7, 12 M dan 14 y 192 M dan 28, todo por el
multiplicador de la Electrónica, que va **antes del redondeo** (antes iba
después, y con una o dos monedas no sumaba nada). Antes fue la raíz cúbica con
una moneda por requisito (el árbol entero costaba 11,7 h), y antes aún una
moneda por cada 1,5 M en línea recta. El dinero crece mucho más rápido que
eso con los sobres caros: aguantando media hora sin reiniciar te llevabas ~170
monedas, o sea el árbol entero en una vez («a partir de 150.000 se desbalancea»).
Ahora aguantar sigue dando más monedas, pero cada una cuesta más que la anterior.

**El daño ya no lo sube cualquier compra.** Cada nivel de cualquier item sumaba
un 15 % de daño, así que lo mejor era comprar siempre lo más barato, sin mirar qué
era («compras todo lo que ves sin pensar»). Ahora cada nivel da un 4 % y las
**Tijeras** dan un 35 % más por nivel (`DAMAGE_PER_LEVEL`,
`TIJERAS_DAMAGE_PER_LEVEL`). Cada item hace lo suyo, y el primer rebirth sigue
cayendo en ~15 minutos.

**Las monedas ya no dan nada solas.** Cada una subía un 5 % el valor de todo lo
que vendías sin hacer nada, y eso dejaba el rebirth sin decisión: se acumulaba
solo. Ahora el dinero es **un nodo del árbol** que hay que comprar, y las monedas
solo valen lo que compres con ellas.

#### El árbol: la barra arriba, el árbol debajo

La barra del rebirth va **superpuesta al árbol** y no al lado, porque el árbol **se
arrastra con el ratón** (pulsar y mover lo desplaza, y nunca se puede perder de
vista) y el saldo, lo que te llevas y lo que falta tienen que seguir leyéndose
mientras te mueves. Los nodos **no son botones**: un botón de verdad se comería la
pulsación, así que no se podría empezar a arrastrar encima de un nodo, que es
donde se empieza casi siempre. Un nodo son dibujos, y quien sabe cuál has pulsado
es el propio panel.

**Cada nodo tiene su propio dibujo** (`tree_<id>.png` en `Sprites/tree/`, que
genera `tools/tree_designs.py`): el objeto de su nombre. BATE es un bate de
madera, PALANCA una palanca, MAZA una maza con pinchos, MARTILLO un mazo,
CACTUS un cactus, ERIZO un erizo de mar, FIESTA unos globos, FIEBRE DEL ORO un
lingote, PRÓRROGA un reloj de arena, LEYENDA una corona, FÁBRICA una nave con
chimenea... Un dibujo con varias piezas pequeñas (anillos, confeti, una flecha)
se emborrona a 112 px: mejor un objeto solo y grande. Antes reutilizaban
sprites del stat (el sobre de cartas para todo el camino del daño, las zapatillas
para la velocidad, las tijeras para el MARTILLO) y media docena de nodos eran el
mismo dibujo con nombres que no casaban.

**Dos clics, como en la telaraña de la ascensión** (desde 2026-11-19): el primer
clic en un nodo **lo elige** (marco dorado) y su ficha sale en la **franja de
abajo** sin tapar el árbol: el nombre y lo que cuesta (o qué hay que comprar
antes, o cuántas monedas faltan), lo que hace en corto, y **lo que el árbol lleva
sumado ahora** frente a **lo que sumará después** ("Ahora +20 % de daño;
después, +45 % de daño"; un interruptor dice apagado/encendido). La explicación
larga del nodo es el tooltip de la franja. **El segundo clic en el elegido lo
compra**, igual que el botón COMPRAR de la franja. El árbol se abre sin nada
elegido, para que el primer clic nunca compre a ciegas. Las lupas van dentro de
la franja, a la derecha, y el árbol se recorta justo encima de ella. Antes se
abría una ficha a pantalla completa (`SkillCard`, borrada). Los números salen de
`Game.skill_bonus()` y del `value` del nodo, así que no pueden mentir.

**Cada nodo tiene nombre** (`effect` en `SkillTree.NODES`), que es lo que sale
debajo de su chapa y de título en la franja; el número (+25 %…) va en la franja,
en el "Ahora" y el "después". Antes los de números se rotulaban con su efecto y
el árbol era una lista de "+35 % DE VELOCIDAD". Los nombres:

| Rama | Nodos (de dentro afuera) |
|---|---|
| Centro | TRASTIENDA |
| Daño | BATE · PALANCA · MAZA · MARTILLO |
| Velocidad | REFLEJOS · CARRERILLA · VELOCISTA · TURBO |
| Pinchos | ESPINAS · CARDO · CACTUS · ERIZO |
| Armario y rebirth | ESCAPARATE · REGATEO · PROPINA · HUCHA DE ORO |
| Puntería | RITMO · EN RACHA · PUNTO DULCE · OJO DE HALCÓN |
| Eventos | FIESTA · CLIENTE DE ORO · PRÓRROGA · FIEBRE DEL ORO · IMÁN |
| Habilidades | GOLPE CARGADO · FRENESÍ · GOLDEN RAIN · TORMENTA DORADA |
| Calidad de vida | AUTO GUARDAR · SOBRANTE · ARMARIO SOLO · APRENDIZ · AMULETO · ENCARGADO · FÁBRICA |
| Arriba del todo | LEYENDA |

(En el juego salen en minúsculas y con sus tildes: «Auto guardar», «Fábrica»…)

El árbol empieza con **una mejora en el centro** —**+50 % de dinero, una moneda**,
que es la puerta— y de ella salen **cuatro caminos en diagonal**, uno por cada
lado, de **tres monedas cada uno**:

| Camino | Lo que da |
|---|---|
| **CARTAS** (arriba a la izquierda) | +20 % de daño |
| **ZAPATILLAS** (arriba a la derecha) | +20 % de velocidad |
| **ARMARIO** (abajo a la izquierda) | +2 huecos de armario |
| **PINCHOS** (abajo a la derecha) | +30 % de daño de los Pinchos |

Y **tres de esos caminos siguen dos nodos más** por la misma diagonal, cada
anillo más caro que el anterior y dando menos por moneda:

| Camino | Segundo nodo | Tercer nodo |
|---|---|---|
| **DANO** | +25 % de daño · **5 monedas** | +35 % de daño · **8 monedas** |
| **VELOCIDAD** | +25 % de velocidad · **5 monedas** | +35 % de velocidad · **8 monedas** |
| **PINCHOS** | +35 % de daño de los Pinchos · **5 monedas** | +50 % · **8 monedas** |

Se compran **de arriba abajo**: cada nodo pide el anterior, así que no se puede
empezar por el fondo del camino. El del **ARMARIO no sigue con más huecos**
(media pantalla de exposición): sigue con el **camino del rebirth** (más abajo). Con los
tres anillos comprados, el daño y la velocidad quedan en **+80 %** y los Pinchos
en **+115 %**, que es el fondo que tiene hoy el árbol.

Cada nodo se pinta según lo que se pueda hacer con él: **en dorado** el comprado
(con la palabra COMPRADO en lugar del precio), **claro y latiendo** el que ya te llega,
**apagado** el que no, y **cerrado** el que necesita el nodo anterior —y su
franja dice cuál hay que comprar antes y cuántas monedas faltan—. **Las líneas que los unen son pixel art azul** (`RebirthPanel._draw_link`,
`link_cells`): una escalera de celdas de 12 px con contorno oscuro y un filo de luz
arriba, como los sprites, y no una raya lisa. Azul noche el camino cerrado, azul el
que ya se puede comprar y celeste el comprado (`LINK_DIM`, `LINK_OPEN`,
`LINK_DONE`).

#### La calidad de vida: la rama de abajo

Debajo del centro, y aparte de los cuatro caminos, hay una rama de
**interruptores**: no suman ningún número, quitan trabajo. Son de **un solo
nivel** y cuestan menos que un camino, porque no se comparan con un +20 % —se
compran o no se compran—:

| Interruptor | Lo que quita | Monedas |
|---|---|---|
| **AUTO GUARDAR** | la puerta de la rama: guarda lo que eliges en Ajustes y vende lo demás | 2 |
| **SOBRANTE** | el daño que le sobra a un golpe pasa al siguiente sobre | 2 |
| **ARMARIO SOLO** | con el armario lleno, entra la mejor pieza de su tipo y la peor vuelve al inventario | 4 |
| **APRENDIZ** | las **Tijeras** y los **Guantes** de la tienda se compran solos | 3 |
| **AMULETO** (pide APRENDIZ) | el **Trébol** (suerte) y el **Ojo verde** (crítico) se compran solos | 4 |
| **ENCARGADO** (pide ARMARIO SOLO) | el **Armario** y el **Láser** (daño crítico) se compran solos | 5 |

**La compra automática de la tienda** (`SkillTree.AUTO_ITEMS`, `Game.auto_item_pick`,
`game.gd::_auto_items_step`): cada medio segundo sube un nivel del item **más
barato** de los que tienen el AUTO puesto, si llega el dinero; si el más barato no
llega, espera a él en vez de saltar a uno más caro. En la tienda, debajo de cada
item desbloqueado sale un botón **AUTO** (dorado encendido, gris apagado) para
quitarlo o ponerlo; de serie, al comprar el nodo, se encienden. Lo apagado se
guarda en `Game.auto_items_off` y el rebirth no lo toca. No compra con el árbol
del rebirth ni los ajustes abiertos.

Un detalle que se ve poco y es lo que la hace buena:

- **ARMARIO SOLO no empeora nunca el armario.** Solo cambia cuando el hueco falta
  y lo de dentro da menos; con sitio libre siempre se suma, porque dos piezas del
  mismo tipo suman las dos.

La rama **baja dos filas y no cabe en la vista** al abrir el árbol: se llega a
ella arrastrando, que es para lo que está el arrastre (el centro y los cuatro
caminos sí se ven de entrada).

**ATAJOS y SIN FICHA se quitaron** por inútiles (los botones de la barra ya hacen
lo mismo que las teclas, y AUTO GUARDAR hace mejor lo de SIN FICHA), **MESA
LIMPIA** porque la mesa ya no guarda objetos, y el **TASADOR** porque lo sustituye
la GOLDEN RAIN. Una partida que los tuviera comprados **recupera sus monedas** al
cargar (`SkillTree.REFUND`).

#### Las ramas de los lados: puntería y eventos

En horizontal, a izquierda y derecha del centro, dos ramas de números que suben
lo que trajo el gameplay nuevo. Aquí **cada nodo cuesta según lo que da** (no por
anillo), y cada rama va de barato a caro, de dentro afuera:

| Rama | Nodo | Lo que da | Monedas |
|---|---|---|---|
| Puntería | **RITMO** | el combo de apertura aguanta el doble entre sobre y sobre | 1 |
| Puntería | **EN RACHA** | cada paso de la racha de perfectos sube el golpe el doble | 2 |
| Puntería | **PUNTO DULCE** | el tramo blanco del anillo el doble de ancho (sin salirse del perfecto) | 3 |
| Eventos | **FIESTA** | la hora feliz dura el doble | 1 |
| Eventos | **CLIENTE DE ORO** | el comprador VIP paga x3 en vez de x2 | 2 |
| Eventos | **PRÓRROGA** | el reloj del jefe de sobre dura un 60 % más | 3 |
| Eventos | **FIEBRE DEL ORO** | los sobres dorados salen un 75 % más a menudo y esperan un 75 % más | 4 |

#### El camino del rebirth (sigue al del armario)

El rebirth tiene que **sentirse fuerte sin ser obligatorio**: la primera partida
llega sola, y lo que hace el árbol es que cada partida siguiente vaya mucho más
rápido. Este camino es el que más se nota a largo plazo, por eso es el más caro:

| Nodo | Lo que da | Monedas |
|---|---|---|
| **REGATEO** | el rebirth pide un 15 % menos en el contador (las monedas se cuentan igual) | 6 |
| **PROPINA** | una moneda de rebirth más en cada rebirth | 10 |

Es la base de la futura **ascensión** (un rebirth del rebirth).

#### Que apetezca el primero, y LEYENDA al final

- **El primer rebirth paga como poco 3 monedas** (`Game.FIRST_REBIRTH_COINS`; se
  sabe cuál es por `rebirth_count`, que se guarda). Llega para el centro y un par
  de nodos de 1.
- **El centro** da **+50 % de dinero** y cada partida **empieza con 25.000** en vez
  de 500 (`SkillTree.START_BONUS`, stat `start`): el sobre de VINILOS 2 nada más
  empezar, o sea que el primer rebirth se nota en el primer minuto.
- **LEYENDA** (15 monedas) es la corona del árbol: **muy grande** (`scale` x2,
  con el brillo legendario detrás), **arriba del todo**, sin líneas, y **no se ve
  hasta que tienes comprado todo lo demás** (pide el árbol entero: lo calcula
  `SkillTree.reqs_of`, y la esconde `RebirthPanel.node_shown`). Da **+100 %
  de dinero, +50 % de daño, velocidad y Pinchos**, y **las habilidades recargan el
  doble de rápido**. Un nodo puede dar varias cosas con `bonus` (ver
  `SkillTree.node_bonus`).

#### Los finales de camino (nodos grandes x1,25)

| Camino | Final | Lo que da | Monedas |
|---|---|---|---|
| Daño | **MARTILLO** | +60 % de daño | 10 |
| Velocidad | **TURBO** | +60 % de velocidad | 10 |
| Pinchos | **ERIZO** | +80 % de daño de Pinchos | 10 |
| Rebirth | **HUCHA DE ORO** | +1 moneda por rebirth y el rebirth pide otro 10 % menos | 12 |
| Puntería | **OJO DE HALCÓN** | racha +100 % por paso y zona dorada +50 % | 6 |
| Eventos | **IMÁN** | dorados +50 %, hora feliz +50 %, VIP +25 %, jefe +40 % | 6 |
| Calidad de vida | **FÁBRICA** | cada partida empieza con los Pinchos y el PC, lo automático sigue encendido tras el rebirth | 8 |

FÁBRICA es **lo último de la rama de abajo**, como los finales de las demás:
debajo de todo y en medio, colgando de lo último de cada columna: AMULETO a la
izquierda, SOBRANTE en el centro y ENCARGADO a la derecha. Con los finales el árbol
ya no cabía entero a 1/3 y el zoom ganó un paso de **1/4**; con LEYENDA grande
arriba, otros dos: **1/5** y **1/6** (`ZOOM_STEPS`).

#### La ascensión (el árbol morado)

Con **el árbol del rebirth entero comprado** (LEYENDA incluida, `Game.tree_maxed`)
sale un botón morado **ASCENSION** abajo a la izquierda del árbol. Abre otra
pantalla igual que la del árbol pero morada, con partículas moradas subiendo
(`scripts/screens/ascension_panel.gd`). Arriba, la barra: los puntos de
ascensión, si ya se puede ascender y el botón **ASCENDER**.

**Ascender lo borra TODO** (`Game.do_ascension`): la partida, las monedas y el
árbol del rebirth, el contador de rebirths (el primero vuelve a dar el mínimo),
el álbum y lo automático. Solo se quedan los ajustes, las estadísticas de la
cuenta y la propia ascensión. Da **1 punto de ascensión**. Pide dos
pulsaciones: la primera solo avisa de que se borra todo. (Con el hilo de
Herencia y el de Estrellas se salva algo más y se gana más de un punto: ver la
telaraña abajo.)

Los puntos se gastan en **la telaraña** (`AscensionTree`): **HYPER** grande en
el centro (la persona morada, 1 punto, **×3 de dinero**, exagerado a propósito
para que la segunda ascensión llegue antes) y **seis hilos** que salen de él,
cada uno con cuatro anillos de hexágonos unidos por los hilos de la red. Cada
nodo pide el de dentro de su hilo; el anillo 1 cuesta 1 punto, el 2 cuesta 2, el
3 cuesta 3 y el 4 cuesta 4 (`AscensionTree.RING_COST`). Lo comprado ahí no se pierde nunca.

| Hilo | Anillo 1 (1) | Anillo 2 (2) | Anillo 3 (3) | Anillo 4 (4) |
|---|---|---|---|---|
| **Dinero** → | Bolsa ×1,5 dinero | Cofre ×2 dinero | Supernova ×3 dinero | Galaxia ×5 dinero |
| **Rebirth** ↘ | Eco ×1,5 monedas de rebirth | Atajo: el rebirth pide −30 % | Big bang ×2 monedas | Multiverso ×3 monedas |
| **Automático** ↙ | Piloto: las habilidades se usan solas | Jardinero: el árbol del rebirth se compra solo (el nodo más barato) | Auto rebirth: hace el rebirth cuando daría el doble de monedas que el mínimo (16 veces el requisito), y solo mientras falte algo del árbol del rebirth | Perfección: cada golpe sale solo y perfecto al entrar la punta en la zona dorada |
| **Herencia** ← | Recuerdo: al ascender no se pierde el álbum | Herencia: se guardan los nodos de calidad de vida y habilidades del árbol (y lo automático encendido) | Semilla: cada partida empieza con 250.000 de dinero más (`start_money`; por debajo de lo que pide el rebirth con todas las rebajas, unos 394.000, para no poder reiniciar en bucle sin jugar) | Legado: ni el rebirth ni la ascensión quitan lo expuesto en el armario (lo que no quepa baja al inventario) |
| **Estrellas** ↖ | Estrella doble: +1 punto por ascensión | Collar: +1 hueco de mascota | Constelación: +2 puntos por ascensión | Nebulosa: +3 puntos por ascensión |
| **Golpe** ↗ | Fuerza ×1,5 daño | Rayo ×1,5 velocidad | Cometa ×2 daño y ×2 pinchos | Meteorito ×3 daño |

Los de dinero, golpe y rebirth **multiplican** (`"mult"`, `Game.asc_mult`); los
de estrellas **suman** (`"add"`, `Game.asc_add`); los demás son un `"flag"`
(`Game.asc_flag`). Los cuatro automáticos son **interruptores**: comprados se
encienden y se apagan desde su ficha (`Game.toggle_asc`, los apagados en
`Game.asc_off`, que se guarda). Van una vez por segundo y solo con la mesa
despejada (`_asc_auto_step` en `game.gd`): con un panel abierto
no se compra ni se reinicia nada por debajo. Jardinero gasta las monedas de
rebirth, así que si quieres guardarlas para las mascotas, apágalo.

La telaraña es **más grande que la vista y se navega**: se arrastra con el ratón
y se acerca o aleja con la rueda o las dos lupas (`ZOOM_STEPS` 0,3 a 1; se abre a
0,65 con HYPER en el centro). Cada hexágono lleva su nombre debajo y cada hilo su
nombre fuera del último anillo. Pulsar un hexágono (sin arrastrar) **lo elige**
(marco lila) y su ficha sale en la franja de abajo: nombre y precio (y qué nodo
pide antes) arriba, lo que da debajo, y el botón COMPRAR / ENCENDER / APAGAR.
Pulsar otra vez el elegido lo compra. Colores:
claro comprado, gris interruptor apagado, latiendo comprable, medio sin puntos,
muy apagado si falta el de dentro. Los hilos se encienden en lila entre dos
nodos comprados. Cada hexágono tiene su dibujo (`tree_asc_*` en
`tools/tree_designs.py`). En cuanto se ha ascendido una vez, el botón sigue
saliendo aunque el árbol del rebirth esté vacío, para poder entrar a gastar los
puntos.

#### El juego entero dura unas 24 horas (2026-11-24)

Se pidió que **completar el juego** (la telaraña entera, sin contar las
mascotas) le cueste **unas 24 h al jugador normal**, sin que el primer rebirth
pase de una hora. Antes eran **6 h**: la telaraña multiplica tanto que, desde la
séptima ascensión, el árbol del rebirth salía en un par de partidas y cada
ascensión duraba minutos.

**Cada ascensión encarece el árbol del rebirth un 30 %** (`SkillTree.ASC_COST_GROWTH`
= 1,30, `SkillTree.cost_for`, que es lo que devuelve `Game.skill_cost`): un nodo
cuesta su precio × 1,30 elevado a las ascensiones hechas (la LEYENDA, 15, pasa a
20, 25, 33…). El aviso de ASCENDER lo dice («el árbol del rebirth sube un 30 %»).
Era 1,29 hasta que llegó el mercado negro (abajo), que acorta el juego un 8 %.
Así la telaraña sigue dando su subidón y cada ascensión sigue pidiendo su hora larga.

Se probaron otras dos palancas y no valen: **subir los precios de la telaraña**
(1-2-4-8-16) solo da 50-60 ascensiones de cinco minutos, y **subir lo que pide el
rebirth** en cada ascensión choca con el techo de la escalera de sobres (la
Bóveda, 390 M): el dinero deja de crecer y la partida se atasca hacia la sexta.

`$G --headless --path . res://dev/BalanceTest.tscn ascension [optimizado|automatico]`
juega el juego entero: árboles, ascensiones y la telaraña (hexágono abierto más
barato; a igualdad Estrellas, Dinero, Golpe, Rebirth, Herencia y Automático), con
la tienda pro después de ascender. Medido el 2026-11-24:

| Jugador | Telaraña entera | Ascensiones | 1.ª ascensión | Primer rebirth |
|---|---:|---:|---:|---:|
| Normal | **24,6 h** | 20 | 1,9 h | 12,5 min (mediana; el simulador reinicia a los 30 por rendimiento) |
| Optimizado | 19,1 h | 20 | 1,3 h | 9,2 min |
| Automático | 18,5 h | 20 | 0,9 h | 8,2 min |

(Medido con el mercado negro, que el jugador simulado usa desde la 2.ª ascensión;
`ascension sin_mercado` lo apaga para comparar.)

Del normal, cada ascensión dura entre 0,7 y 2,3 h (la más larga, la 13, justo
antes de Supernova); las dos últimas, con todo, bajan a media hora. No entran
las **mascotas** (ayudan, así que acortan algo), Recuerdo, Legado, Piloto ni Auto
rebirth. El simulador **reinicia en el minuto que más monedas por minuto da**, y a
mitad de la telaraña eso son partidas de 1-2 minutos (40-90 rebirths por
ascensión hasta que llega Auto rebirth): una persona que alarga las partidas
tarda algo más.

#### El mercado negro (la furgoneta y sus cajas, 2026-11-24)

Diseño en el vault (`Juego/Mercado negro.md`). Se abre con el nodo **MERCADO NEGRO**
del árbol (`SkillTree.MARKET`, **4 monedas, debajo de Frenesí**, enfrente de la
Tormenta dorada). Hasta el 2026-12-03 iba detrás de LEYENDA y costaba 25: salía
justo antes de ascender, con todo lo demás a la vez, y se movió (a petición) para
que llegue pronto en la primera partida y el contenido se reparta por el juego.
Ahora LEYENDA lo pide como a cualquier otro nodo. **Se compra una vez y es para
siempre** (`Game.market_unlocked`): después de ascender sale ya comprado
(`Game.skill_level` lo da por tenido). Con el cambio el juego entero pasa de
23,3 a 23,4 h (el simulador ya compraba el nodo más barato primero).

Desde entonces una **furgoneta negra** aparca en la esquina de abajo a la derecha
de la mesa cada **8-10 min de juego** y se queda **90 s** (`BlackMarket.VAN_*`). El
reloj (`Game.market_next`, `van_left`) se guarda y **no se reinicia** con el rebirth
ni con la ascensión, y solo corre con la mesa a la vista, como los eventos
(`game.gd`, `_events_step`). Pulsarla abre **el maletín** (`BlackMarketPanel`,
estilo B de los mockups): tapa de cuero con el saldo y el reloj, y tres cajas en
huecos de espuma con su etiqueta de papel:

| Caja | Precio (× el sobre más caro comprado) | Riesgo | Falso | Normal | Bueno | Golpe maestro | Redada |
|---|---:|---|---:|---:|---:|---:|---:|
| Sin marca | ×4 | 1 | 40 % | 45 % | 12 % (×2-3) | 3 % (×5) | — |
| Sellada | ×15 | 2 | 45 % | 29 % | 13 % (×2-4) | 4 % (×8) | 9 % (−10 % del dinero) |
| Maletín | ×50 | 3 | 50 % | 18 % | 12 % (×2-5) | 5 % (×10) | 15 % (−20 %) |

Se pagan con dinero normal, **cada una una vez por visita**, y se abren **al
momento**: la caja tiembla y sale la tarjeta con el sello (FALSO, CONTRABANDO, BUEN
GOLPE, GOLPE MAESTRO o REDADA). Lo que sale se guarda (para el armario: cuenta como
su tipo) o se vende ahí mismo; cerrar el maletín con algo sin decidir lo vende. La
redada no da nada y se lleva una parte del dinero, **nunca más del 25 %**
(`RAID_CAP`). Lo que sale son **11 objetos nuevos** con dibujo propio y sus diez
notas (`bm_*` en `tools/loot_designs.py`): dos de cada tipo y la falsificación (un
lingote de plomo pintado). La furgoneta, las cajas y el nodo están en
`tools/tree_designs.py`.

**Lo que paga una caja**: precio × «mult» (la tabla) × **ROI^0,3**, donde ROI es lo
que pagan los sobres por moneda con tus multiplicadores (`Game.market_roi`). Con el
ROI entero (lo que pagan los sobres, pero sin golpear) el simulador bajaba el juego
entero de 24,7 h a **14,2 h**; con ^0,5, a 20,3 h; con **^0,3**, a 22,8 h, y con la
subida del árbol a ×1,30 vuelve a **24,6 h**. La nota PSA no cambia la media.
`dev/probe_market.gd` saca capturas de la furgoneta, el maletín y los resultados.

#### Las subastas (la furgoneta VIP, 2026-11-27)

Fases 2 y 3 del mercado negro (diseño en el vault, `Juego/Mercado negro.md`). Se
abren con el hexágono **SUBASTA** de la ascensión (`AscensionTree.AUCTION`, en
`AscensionTree.EXTRA`): **3 puntos**, no pide nada antes y está **fuera de la
telaraña** (en el hueco entre los hilos de Dinero y Rebirth, sin hilo). No cuenta
para completarla: `AscensionTree.ids()` y el simulador solo miran `NODES`.

Desde entonces una **furgoneta roja y dorada** (mockup B «Corona»: la forma de la
negra con molduras doradas, cortinas y corona en la baca) aparca **abajo a la
izquierda** de la mesa cada **16-20 min de juego** y se queda **90 s**
(`Auction.VAN_*`). Es otra furgoneta que la negra: su reloj es suyo
(`Game.auction_next`, `auction_left`), se guarda y no se reinicia con el rebirth.
Trae **un lote** (`Game.auction_lot`) y se puja una vez por visita: pulsarla abre la
**sala de subastas** (`AuctionPanel`, estilo B de los mockups): el lote en un
pedestal bajo el foco, la pizarra con la puja actual y quién la lleva, el reloj, el
botón **Pujar +10 %** y dos pujadores inventados con su paleta.

- **El reloj** empieza en **20 s** y cada puja (tuya o de un rival) le suma **5 s**,
  sin pasar de 20. Cada rival tiene un **tope secreto** (1,3-2,6 × el precio de
  salida) y se retira al llegar a él.
- **Solo paga quien gana**: perder no cuesta nada. Al acabar cae un **sello** sobre el
  lote (mockup A del resultado): dorado «¡Tuyo!» o rojo con el nombre del rival.
  Cerrar la sala a media puja es retirarse; la furgoneta se va igual.
- **El precio de salida** va por el sobre más caro de la partida (como las cajas del
  mercado negro) por el «start» del lote.

| Lote | Peso | Salida | Qué da |
|---|---:|---:|---|
| Poción Dinero x2 | 14 | ×3 | x2 de dinero 5 min |
| Poción Furia | 14 | ×3 | x3 de daño 3 min |
| Poción Suerte | 12 | ×3 | x2 de suerte y la nota se tira dos veces (la mejor) 5 min |
| Lluvia de monedas | 10 | ×3 | x1,5 monedas en cada rebirth durante 5 min |
| Mítico | 14 | ×12 | uno de los cinco, con su nota (la mejor de dos tiradas) |
| Sello de autenticidad | 12 | ×4 | +1 a la nota de un objeto del armario (máx. 10) |
| Lote a ciegas | 14 | ×5 | 20 % un mítico; si no, basura vendida por el 15 % de lo pagado |
| Huevo exclusivo | 10 | ×6 | Cuervo, Mapache o Rata (no sale si están al máximo) |
| **Estrella fugaz** | 13 | ×8 | **+1 punto de ascensión** |

- **Las pociones se guardan** en el **estante** colgado arriba a la derecha de la mesa
  (mockup A; sale si hay alguna) y se toman con un clic. Dos iguales **suman tiempo**;
  dos distintas van a la vez (`Game.potions`, `potion_left`, que corre en tiempo
  jugado en `Game._tick_play`). Las activas brillan con el tiempo debajo.
- **Los míticos** (`Auction.MYTHICS`: Carta primigenia, Máster original, Par cero,
  Consola de oro y Osito número uno, con dibujo propio y sus diez notas, `myth_*` en
  `tools/loot_designs.py`) **no se pierden nunca** (`Game.mythics`, tipo → objeto).
  Ocupan un **hueco normal** del armario y **se colocan solos**: van primero en cuanto
  hay hueco (`Game.mythics_active`) y los que no caben esperan. Se quitan y se ponen
  desde su tira de la cabecera del armario (`Game.mythic_off`). En el armario valen
  **2,5 legendarios** (`Auction.MYTHIC_LOCKER` en `LootDB.bonus_for`) del escalón 5. Si
  ganas uno de un tipo que ya tienes, se queda el de mejor nota y el otro se vende.
- **El sello** se guarda (`Game.seals`) y se pone a mano: botón «Sello» del armario y
  clic en un objeto expuesto o en un mítico (`Auction.sealed`, con su dibujo nuevo).
- **Las tres mascotas exclusivas** son la quinta página de MASCOTAS («Subasta», sin
  máquina: `PetDB` máquina `auction` con `"gacha": false`) y bajan cosas: **Cuervo**
  −8 % el precio de las cajas por nivel, **Mapache** −12 % las redadas, **Rata** −6 % el
  tope de los rivales. Como las demás, solo dan su efecto equipadas.
- **Lo ganado no se pierde** ni al ascender (solo `hard_reset`).

**El equilibrio** (`BalanceTest ascension`, con el jugador simulado que compra la
subasta en cuanto tiene 3 puntos después de HYPER, en la 6.ª ascensión). Sin la
Estrella fugaz, comprarla alargaba el juego entero de **24,6 h a 36,7 h**: esos 3
puntos retrasan la telaraña, cada ascensión de más sube el árbol un 30 %, y lo demás
(dinero, míticos) apenas mueve el final del juego, donde mandan los puntos y las
monedas (que van con la raíz cuarta del dinero). Con la estrella (peso 13): **23,3 h**
el normal, **21,3** el optimizado y **21,4** el automático; sin comprarla, 24,6 h como
siempre (`sin_subasta`). La estrella entra en el simulador por su **valor esperado**:
con el dado, una estrella de más o de menos en mal momento movía el total de 15 a 31 h.
La Lluvia se toma justo antes de reiniciar. Los huevos no se miden (las mascotas no se
simulan). `dev/probe_market.gd` saca también las capturas de la subasta (35-41).

#### La tienda pro (cajas de después de ascender)

En cuanto se ha ascendido una vez (`Game.pro_shop_shown`), la columna de sobres
de la izquierda gana **dos pestañas** arriba: **Tienda** (los veinte de siempre)
y **Tienda pro**, en morado. Antes de ascender no salen y la columna es la de
siempre. La tienda pro son **cuatro cajas nuevas** (`LootDB.PRO_PACKS`), cada
una con su dibujo (cerrada, abierta y los tres tramos de daño, en
`tools/pack_designs.py`, todas con la cinta morada de la ascensión) y su botín
propio (dieciséis objetos nuevos con sus diez notas, en `tools/loot_designs.py`):

| Caja | Precio | Común | Raro | Épico | Legendario | Tipo |
|---|---|---|---|---|---|---|
| **Galería** | 61 M | Boceto | Grabado | Cuadro al óleo | Obra maestra | cartas (daño) |
| **Estudio** | 113 M | Cinta master | Disco de oro | Guitarra firmada | Disco de platino | vinilos (dinero) |
| **Garaje** | 210 M | Casco | Llanta cromada | Moto clásica | Coche clásico | zapatillas (velocidad) |
| **Bóveda** | 390 M | Moneda antigua | Collar de perlas | Huevo enjoyado | Corona | juguetes (suerte) |

- **Por encima del techo** de la tienda normal (JUGUETES MITO, 33 M), siguiendo
  la escalera ×1,85: es donde gastar el dinero de una partida con HYPER y la
  telaraña. Vida 21,5 × √precio, como todos.
- **Mejores**: pagan un **45 %** más de lo que cuestan (`PRO_MARGIN`; los
  normales un 32-35 %) y lo que sale cuenta como **escalón 5** en el armario
  (`LOCKER_TIER` ×2,8).
- **El botín es de los tipos de siempre** a propósito: el armario, el auto
  guardar, la hora feliz y el VIP funcionan por tipo y uno nuevo obligaba a
  rehacerlos. No entra en el álbum.
- **No los ve la automatización**: la compra automática, el sobre dorado y los
  encargos recorren `LootDB.PACKS`, y las cajas pro viven aparte. Para el sobre
  dorado cuentan como el último de la escalera.

#### La tienda de mascotas (el gachapón)

Al comprar **HYPER** sale la chapa **MASCOTAS** en la barra de arriba, al lado
de la TIENDA (`Game.pet_shop_shown`); el trofeo del salón de la fama pasa a su
izquierda (ver *El salón de la fama*). Abre `PetPanel`: a la izquierda la
máquina y el botón **TIRAR**, a la derecha las seis fichas de la máquina (la
mascota, sus cinco puntos de nivel y lo que da). Hay **cuatro máquinas**, una
por página, que se cambian con las flechas de encima de la máquina
(`PetDB.MACHINES`):

| Máquina | Tirada | Común (30) | Común (30) | Rara (15) | Rara (15) | Legendaria (5) | Legendaria (5) |
|---|---|---|---|---|---|---|---|
| **NORMAL** | 1 moneda de rebirth | PERRO +5 % dinero | GATO +5 % rebirth | RANA +10 % dinero | PEZ +10 % rebirth | ZORRO +25 % dinero | DRAGON +25 % rebirth |
| **ORO** | 10 monedas | HAMSTER +5 % velocidad | CONEJO +10 % suerte | BUHO +1 % crítico | LORO +20 % dinero | TORTUGA +40 % pinchos | OSO +40 % daño |
| **HIELO** | 100 monedas | PINGUINO +10 % velocidad | FOCA +20 % dinero | PULPO +40 % pinchos | LOBO +40 % daño | YETI +2 % crítico | BALLENA +80 % rebirth |
| **COSMICA** | 1 punto de ascensión | ROBOT +20 % velocidad | ALIEN +40 % suerte | FANTASMA +3 % crítico | FENIX +80 % rebirth | UNICORNIO +160 % dinero | GOLEM +160 % daño |

Los números son **por nivel**; cada mascota llega a nivel 5 (`PetDB.MAX_LEVEL`)
y repetirla la sube uno. Entre paréntesis, el peso de salir (por rareza,
`PetDB.RARITY_WEIGHT`); las que están al máximo ya no salen, así que ninguna
tirada se tira. Lo que da cada una se suma por stat en `Game.pet_bonus` y entra
en su multiplicador: dinero, monedas de rebirth, daño, velocidad (la carga),
suerte y Pinchos multiplican; el crítico **suma** probabilidad. Los números de
ORO, HIELO y COSMICA están puestos a ojo, sin simular. **Las mascotas no se
pierden nunca, ni al ascender** (solo `hard_reset`).

**Solo dan su bonus las EQUIPADAS**, como mucho tres (`PetDB.SLOTS`; cuatro con
el Collar de la ascensión, `Game.pet_slots`,
`Game.pets_equipped`). Una mascota nueva se equipa sola si queda hueco; las
equipadas se guardan y sobreviven a la ascensión como las mascotas. Un guardado
de antes de equipar entra con las tres primeras que tenga equipadas. El botón
**EQUIPAR**, arriba en la cabecera al lado del saldo, abre el menú: a la izquierda los
tres huecos (la mascota con su nivel, nombre y lo que da, o VACIO) y una nota con
**lo que te dan entre todas**, stat a stat; a la derecha **todas las que tienes**,
seis por fila, cada una con el nivel encima ("Nv 3" / "Nv max"), el dibujo y lo
que da a ese nivel ("+75%" / "DINERO"); marco dorado si está equipada. Un clic la
pone o la quita (con los huecos llenos avisa "Huecos llenos: quita una"); con el
ratón encima dice el nombre y lo que da en largo. La X (o Esc) vuelve a las
máquinas.

Cada mascota tiene su **dibujo propio** (`tree_pet_<id>.png`, en
`tools/tree_designs.py`). Las máquinas caras son la de siempre repintada en oro,
hielo o morado con un recoloreado por luminancia (`_Recolor` en ese fichero).

**La tirada se ve en grande en el centro de la pantalla**, como la carta de la
intro, y no con un letrero arriba: se oscurece todo, la cápsula cae rebotando,
tiembla tres veces cada vez más fuerte (con **un brillito del color de su
rareza** y seis destellos de ese color girando alrededor, que suben en cada
temblor, `_capsule_glow`;
en la x5 cada cápsula el suyo) y revienta en un destello blanco. Sale la
mascota con un rebote y flotando, con **dos brillos del color de su rareza**
girando detrás (gris, azul o dorado, sumando luz) y chispas de ese color, y
debajo "¡Nueva mascota!" o el nivel, el nombre, la rareza y lo que da. Un clic,
Espacio o Esc lo cierra.

**TIRAR X5**, al lado de TIRAR, hace cinco tiradas de golpe (pide tener para
las cinco; si la máquina se llena a medias para ahí y no cobra lo que no sale).
Caen cinco cápsulas en fila, tiemblan juntas y revientan a la vez, y al final
queda **el resumen de la tirada**: cada mascota que ha salido con su brillo, las
repetidas juntas ("x2 · nivel 3"), "¡Nueva!" o el nivel con el que se queda, y lo
que da ahora (`PetPanel._play_capsules`). Los multiplicadores se escriben con x
minúscula («x5», «x2»), en todo el juego.

#### Lo que dice el simulador del árbol

`$G --headless --path . res://dev/BalanceTest.tscn arbol` mide los minutos hasta
el siguiente rebirth con el árbol a medias y entero (mediana de 15 partidas):

| Árbol | Monedas | Normal | Optimizado | Automático |
|---|---|---|---|---|
| sin árbol | 0 | 12,8 | 8,4 | 8,1 |
| centro + 4 caminos | 13 | 8,3 | 5,9 | 5,4 |
| + puntería y eventos | 29 | 6,9 | 5,1 | 5,0 |
| árbol entero (con LEYENDA y los finales) | 180 | 1,2 | 0,5 | 0,5 |

Y `BalanceTest.tscn final` dice cuánto se tarda en tenerlo TODO (reiniciando en
el minuto que más monedas por minuto da y comprando lo más barato): **2,0 h** el
normal (18 rebirths), **1,2 h** el optimizado y **0,8 h** el automático. Es lo
que se pidió (unas dos horas el que juega decente y hora y media el que juega
bien; el simulador no falla clics, así que una persona va algo más lenta) para
que la futura **ascensión** —volver al principio del todo, pero mucho mejor— sea
una vuelta corta. Antes eran 11,7 h / 7,7 h / 6,3 h: lo que lo acortó son las
monedas, que ahora van con la **raíz cuarta** del contador **por 7**
(`REBIRTH_COIN_POWER`, `REBIRTH_COIN_SCALE`): 750.000 dan 7 y no 1. Y
`BalanceTest.tscn curva` enseña el dinero y las monedas de una partida larga sin
reiniciar, que es lo que dice si el techo de la escalera aguanta.

La primera versión de las ramas de los lados (+50 %, 2-6 monedas) apenas bajaba
de 7,8 a 7,7: se doblaron sus efectos y se bajaron sus precios. No modela el combo
(su ventana), la REBAJA sí, y la MONEDA EXTRA no cambia el tiempo sino lo que se
cobra.

El árbol **suma** a lo que ya tienes, nunca lo sustituye: los huecos de armario del
árbol son huecos aunque no tengas el armario comprado (con el tope de los ocho que
dibuja el panel del armario) y su daño se multiplica con el de las Cartas
expuestas. Y **no se pierde al reiniciar**: es lo que hace que reiniciar signifique
algo, porque las monedas se ganan reiniciando y se gastan aquí. Lo que se pierde
es la partida: dinero, items, inventario y armario.

El primer rebirth pide **750.000 en el contador**, que son **unos trece minutos
y medio de partida** para el jugador normal del simulador (9,2 el que juega
rápido, acierta los golpes perfectos y compra bien, y 8,2 con el PC y los
Pinchos puestos; medianas de 25 partidas, medido el 2026-11-12): lo justo
para subir los dos primeros escalones
de sobres, comprar treinta y tantas mejoras y llegar con ganas de reiniciar. Y
por el camino **se nota que se va mejorando**: la primera mejora cae antes del
primer minuto, sale un escalón de sobres nuevo cada dos o tres minutos y el rato
más largo sin nada que comprar ronda los dos minutos (antes eran casi cuatro de
media, y en las partidas malas diez). Ese número no es una esperanza, es una medida: lo dice
`dev/balance.gd`, que juega la partida entera con los datos de verdad (ver «Cambiar
el equilibrio»). Cuando ese requisito se medía en **lo ganado en la partida** eran
también unos dieciocho minutos, así que el ritmo es el mismo; lo que cambió es
**qué** se mide.

El **requisito** y el **premio** se cuentan sobre lo mismo: **el dinero que hay en
el contador**. Se piden **750.000** para poder reiniciar y las monedas crecen con
la raíz cuarta de lo que haya (ver arriba), así que gastar en sobres y mejoras antes de reiniciar **aleja las dos
cosas** y guardar el dinero las acerca. El número del requisito es bajo (en el
contador de una partida se manejan miles, no millones) y **está medido**, no
elegido: sale de barrer con `dev/balance.gd` y quedarse con el que deja la partida
durando lo mismo que antes. La moneda de rebirth es **el cerdo dorado** (el mismo dibujo de la hucha,
pequeño, junto al número) y **la Electrónica del armario las multiplica**, que es
la razón de que el armario dé puntos de rebirth. Lo que no se pierde son las
estadísticas de la cuenta —paquetes abiertos, objetos encontrados, mejor nota—,
que son de la cuenta y no de la partida. Y mientras el requisito no llega, la
chapa y la barra del árbol **dicen cuánto falta**: un botón muerto y callado no
explica
nada.

**Un clic abre UN paquete, siempre: el pulsado.** Nada de arrancar varios de
golpe, porque eso convertía el bucle en machacar siempre el mismo sobre. Cuántos
paquetes caben **a la vez** lo dice la mesa: ocho de serie, y el Cajón los
amplía (+2 por nivel). Todos los huecos pueden estar cargando a la vez, y un
clic en otro mientras el primero está a medio abrir no hace nada (el que ya se
está trabajando sigue aceptando clics, y el turno se suelta cuando la caja se
rompe), así que el jugador tiene que ir pulsando uno y otro para que avancen
todos: insistir en el mismo no adelanta más que el suyo. Es la diferencia entre
jugar a mano y jugar con la mesa montada.

### Las automatizaciones: cada botón con su pieza

**Cada automatización va con SU item, y con ese solo.** El botón de la
**apertura automática** se enciende con los **Pinchos**; el de la **compra
automática**, con el **PC**. Comprar una pieza enciende lo suyo sin esperar a la
otra: antes hacían falta los Pinchos **y** el PC para cualquiera de las dos, y
comprar el PC y que su botón siguiera apagado solo se lee como que la compra no
ha servido de nada. Mientras falta la pieza de un botón, ese botón sale atenuado
y, al pulsarlo, el aviso dice **qué pieza falta** (`LootDB.AUTO_ITEM_OPEN` y
`LootDB.AUTO_ITEM_BUY`).

- La **apertura automática** son los Pinchos: al encenderla, los Pinchos golpean
  solos todos los paquetes de la mesa. Apagada no hacen nada —el que golpea es el
  jugador—, así que el item comprado no basta: hay que darle al interruptor.
- La **compra automática** es el PC, y su botón abre un **mini menú**
  (`AutoBuyPanel`) donde se marca qué sobres se compran solos. Compra **el más
  barato de los marcados** que puedas pagar: con los diecinueve marcados va subiendo de
  escalón sola según te enriqueces, y marcando solo los de arriba se apunta a lo
  caro. El sobre gratuito no sale en la lista porque la compra automática lo
  salta siempre (si entrara, se quedaría en él para siempre).

**El desgaste va en el sprite.** Cada objeto tiene diez dibujos
(`loot_vinyl_psa1` … `loot_vinyl_psa10`): el que sale de la caja se ve rayado,
sucio o con el plástico comido según la nota. La insignia de estado **se deduce
de la nota** (9-10 como nuevo, 7-8 buen estado, 4-6 gastado, 1-3 roto), no es una
tirada aparte, así que nunca contradice al dibujo. Por lo mismo el valor es solo
`base × multiplicador de nota`; el multiplicador de estado se eliminó y el de nota
se reescaló para que los precios de la tabla sigan valiendo lo que valían.

Las cartas también llevan las diez notas, y además son **cuatro dibujos
distintos** —común, edición limitada, vieja y holográfica— en vez de uno teñido
por rareza. El cartón se desgasta distinto a una consola (roce, humedad, esquina
doblada, pliegue, mancha de anillo), así que el desgaste de carta es otro código
en el generador.

**La nota PSA es una pirámide apoyada en la 3-5**, no un reparto hacia arriba:
un tercio del botín sale tocado (nota 1-3), la 9 sale una de cada veintiocho
y la **10 una de cada cuarenta**. Y lo que vale cada nota es lo que hace que mirar
el número importe: la 1 vale un 0.70 del precio base, la 5 ya vale lo que antes
valía un 10 (1.25) y la 10 vale el doble que aquel 10 (2.50). O sea que un 10 no
es "un poco mejor": es el objeto que se guarda y el que se expone en el armario.
La base estuvo en la 1-2 (con la 1 a 0.61) y se subió: así la mitad de los sobres
se vendía por menos de lo que costaba, y como el jugador se juega casi todo su
dinero en cada sobre, la partida dependía más del dado que de lo que compraba.
El **Trébol no toca la nota**, solo engorda el peso del botín raro, épico y
legendario (y por eso un 10 sigue saliendo una vez de cada cuarenta con el
Trébol al máximo).

### Lo que rompe la rutina: eventos, golpe perfecto, habilidades y libreta

El bucle de comprar, golpear y mejorar daño o velocidad funciona, pero a los diez
minutos es siempre lo mismo. Para eso hay cuatro cosas más, con sus números en
`scripts/data/gameplay.gd` (`Gameplay`):

- **Eventos** que aparecen solos y se van, anunciados en una franja debajo de la
  barra de arriba. Sus relojes solo corren con la mesa a la vista.
  - **Sobre dorado**: cae en la mesa cada dos o cuatro minutos y espera diez
    segundos a que le des el primer golpe; si no, se va. Es gratis y trae un
    objeto de nota 8 o más (del sobre dos escalones por debajo del más caro que
    hayas comprado: con el del escalón de arriba resolvía la partida él solo).
  - **Comprador VIP**: durante 45 s paga **el doble** por un tipo de botín con
    una nota mínima. La tarjeta de revelado ya enseña lo que pagaría.
  - **Hora feliz**: 30 s en los que un tipo de botín vale **×1,5**.
- **Golpe perfecto**: pulsar el sobre que se está cargando cuando el anillo pasa
  del 80 % (se pone dorado) da el golpe en el acto y **×1,5** de daño. El clic deja
  de ser pulsar y esperar.
- **Habilidades** (teclas `1`, `2` y `3`), que se compran en una rama nueva del
  árbol del rebirth (hacia arriba): **golpe cargado** (el siguiente golpe ×5),
  **frenesí** (8 s en los que la mesa se golpea sola) y **golden rain** (los
  sobres que compres pueden traer objetos holo, que valen el doble). Cada una con su recarga:

  | Habilidad | Tecla | Monedas | Recarga | Pide |
  |---|---|---|---|---|
  | **GOLPE CARGADO** | `1` | 2 | 40 s | el centro |
  | **FRENESÍ** | `2` | 3 | 90 s | golpe cargado |
  | **GOLDEN RAIN** | `3` | 3 | 80 s | golpe cargado |
  | **TORMENTA DORADA** (+10 s de golden rain) | — | 3 | — | golden rain |

  LEYENDA hace que recarguen el doble de rápido.

  **GOLDEN RAIN** (sustituye a la lupa del tasador): durante **10 s** (20 con
  TORMENTA DORADA) los sobres que **compres** —a mano o con el PC— salen marcados
  y brillan como un holo; cada objeto que salga de ellos tiene un **30 %** de
  salir **HOLO**: brilla con un arcoíris (`UIKit.holo`, un shader que barre el
  dibujo) en la tarjeta, el inventario y la vitrina, y **vale el doble**
  (`Gameplay.make_holo`, `RAIN_TIME`, `RAIN_EXTRA`, `RAIN_HOLO_CHANCE`,
  `HOLO_MULT`). Se marca el sobre al comprarlo, no al abrirlo: un sobre comprado
  en la lluvia trae su suerte aunque se rompa después. El dorado y el jefe no se
  compran, así que no cuentan.
- **Libreta** (el botón de abajo a la izquierda):
  - **Álbum**: siete colecciones (`Gameplay.SETS`). Completar una da un bonus
    **para siempre** y no se pierde al reiniciar:

    | Colección | Bonus |
    |---|---|
    | CARTAS | +5 % daño |
    | VINILOS | +5 % dinero |
    | ZAPATILLAS | +5 % velocidad |
    | CONSOLAS (consola, portátil, cartucho, auriculares, cámara) | +3 % críticos |
    | TESOROS (reloj, reloj de bolsillo, cable, lingote) | +1 hueco de mesa |
    | JUGUETES | +10 % suerte |
    | PERFECCIÓN (sacar notas 10) | +10 % rebirth |

    El álbum tiene **dos páginas** (flechas a los lados del rótulo): objetos y
    **mascotas**. Las colecciones de mascotas (`Gameplay.PET_SETS`) son una por
    máquina del gachapón y se completan teniendo sus seis mascotas, a cualquier
    nivel. Dan su bonus **aunque no estén equipadas** —es lo que hace que valga
    la pena tenerlas todas aunque solo se equipen tres— y, como las mascotas, no
    se pierden al ascender:

    | Colección | Bonus |
    |---|---|
    | MASCOTAS NORMALES | +10 % dinero |
    | MASCOTAS DE ORO | +15 % daño |
    | MASCOTAS DE HIELO | +15 % velocidad |
    | MASCOTAS CÓSMICAS | +25 % rebirth |
  - **Encargos**: tres misiones cortas que se cobran solas al cumplirse: abre
    tantos sobres, saca una nota 8, 9 o 10, acierta golpes perfectos, abre un
    dorado, véndele al VIP... y **GUARDA 3 ZAPATILLAS CON PSA 2**, que pide un
    tipo y una **nota exacta**, también baja. Es lo que da sentido a guardar
    notas bajas, y al Auto guardar, que deja elegir cada nota por separado. Cuenta
    al entrar en el inventario (`Game.store`).
  - **El premio va con lo difícil**: cada encargo calcula cuántos sobres cuesta
    de media (`Gameplay.mission_packs`: 25 sobres son 25, una nota 9 o más son
    unos 17, guardar un PSA 10 concreto unos 54) y paga
    `REWARD_PER_PACK` (2,2 %) del sobre más caro de la partida por cada uno, con
    un mínimo de 8 sobres y un tope de 60. Antes todos pagaban lo mismo, y "abre
    25 sobres" valía igual que "saca un 9". Las reglas viven en `Gameplay`
    (`make_mission`, `mission_step`, `mission_reward`), y las usan la partida y
    el simulador.

### Auto guardar y la ficha del objeto

- **AUTO GUARDAR** es un nodo del árbol del rebirth (**2 monedas**) que cuelga
  del centro y es la puerta de la rama de calidad de vida. En **Ajustes** su fila sale **en gris**
  hasta comprarlo, diciendo dónde se compra; comprado, sale en color con su
  casilla y el botón **ELEGIR**.
- **ELEGIR** abre el filtro (`AutoStorePanel`): un botón por cada **tipo** (5),
  cada **nota PSA** (10) y cada **rareza** (4), y cada uno se enciende por
  separado. Un objeto **se guarda** si su tipo, su nota y su rareza están
  encendidos; si no, **se vende solo**. En los dos casos, sin ficha. Con el
  inventario lleno, lo que se quería guardar se vende (no hay mesa donde dejarlo).
  De serie vienen todos los tipos y rarezas y las notas 8, 9 y 10. El filtro es
  de la cuenta: el rebirth no lo toca.
- **La ficha solo para lo bueno** (Ajustes → **FICHA DEL OBJETO**: siempre /
  lo bueno / nunca, por defecto "lo bueno"). En "lo bueno" sale **solo si el
  objeto es épico o legendario**, sea cual sea su nota PSA
  (`Game.CARD_GOOD_RARITIES`). Antes también salía con un raro, con PSA 8 o más o
  con lo nuevo en la libreta, y paraba la partida demasiado. Lo demás **se
  vende en el momento** con un rótulo que sube y se va (nombre, PSA y lo que
  paga), sin parar la partida.
- **La ficha ya no se salta sin querer**: en su primer **medio segundo** no hace
  caso a nada (`RevealCard.arm_delay_ms`), y un clic fuera de los botones **ya no
  la cierra**. Para guardar sin apuntar al botón está **ESPACIO**. Antes, haciendo
  spam de clics en los sobres, el clic siguiente cerraba la ficha recién salida.
- Para hacer sitio a las dos filas, Ajustes **ya no tiene el selector de
  idioma**: solo había español y no hacía nada.

Todo eso mete dinero por fuera del bucle, así que **la partida se mide con ello**:
`dev/balance.gd` simula los eventos, los encargos, el álbum y los golpes perfectos
(el normal acierta uno de cada tres, el optimizado más de la mitad). Con el
requisito y el margen de antes el primer rebirth bajaba a menos de doce minutos;
el margen de los sobres bajó un poco (`VALUE_SCALE` 2,2 → 2,06) y el requisito
subió a 150.000 para dejarlo otra vez en los quince. Con `clasico` en la línea de
comandos el simulador apaga todo esto, y con `sin_dorado`, `sin_vip`,
`sin_feliz`, `sin_encargos`, `sin_perfecto`, `sin_album`, `sin_combo` o
`sin_jefe` apaga solo esa pieza.

Después llegaron la **racha** de perfectos, la **zona dorada**, el **combo** de
apertura y el **jefe** (ver `Gameplay`). Se pidió que la **media** de los tres
jugadores del simulador llegue al primer rebirth sobre los **doce minutos**.
Subir el requisito casi no frena a los rápidos, así que se recortaron también la
racha (+8 % por paso, tope 3) y la zona dorada (×1,25), y el requisito subió a
**750.000**: 16,9 / 10,6 / 9,4 min, media 12,3 (con los juguetes y el escalón
MITO, la medida del 2026-11-12 da 13,5 / 9,2 / 8,2). Sin dado el normal sale en ~25,
así que la banda del test de humo subió de 19 a 26.

### Animaciones

- **Los paneles** (tienda, armario, rebirth, libreta, ajustes y la tarjeta de
  revelado) entran creciendo desde el centro con un pequeño rebote y se van
  encogiéndose. Lo hace `MainRoot` en `push_veil`/`push_overlay`, así que un
  panel nuevo lo tiene sin hacer nada. Al cerrar, el panel sale del velo **en el
  acto** (`has_veil()` ya no lo ve) y termina la animación en una capa aparte,
  `Closing`, donde ya no recibe clics ni teclas.
- **Los eventos** (comprador VIP, hora feliz, sobre dorado y frenesí) sacan un
  **cartel que baja desde arriba** (`MainRoot.banner`) y un **destello dorado**
  en toda la pantalla. La línea de abajo con los segundos sigue igual.
- **Los sobres caen** desde arriba de la pantalla, por encima de la barra,
  acelerando. Al tocar la mesa se aplastan, levantan polvo, rebotan a su forma,
  suena un golpe sordo y la mesa tiembla un momento (`TableElement.play_drop` y
  la señal `landed`).
- **Los avisos** entran subiendo un poco además de aparecer.
- **Todo lo que se pulsa** crece un poco al pasar el ratón por encima, se hunde
  al pulsar, vuelve al soltar y pone la mano de cursor. Lo hace `UIKit.juice()`,
  que ya va dentro de los cuatro constructores de botones (`plate_button`,
  `small_button`, `icon_button`, `close_button`), así que un botón nuevo lo trae
  solo. Las zonas de clic invisibles (`hit_area`) le pasan **su dibujo**: el sobre
  de la columna, el objeto de la mesa, el dibujo de la ficha de la tienda, los
  huecos del armario y de la vitrina, las casillas de los ajustes y las filas de
  la compra automática. Solo toca la escala, nunca el `modulate`, que los botones
  ya usan para decir apagado o encendido.
- **Al comprar** (sobre, item de la tienda o nodo del árbol) el dibujo da un
  salto (`UIKit.punch`), y al no poder (no te llega, mesa llena) el sobre dice
  que no con la cabeza (`UIKit.shake`). El **dinero** de la barra salta cada vez
  que entra, y las **habilidades** al usarlas.
- **El rebirth** y **completar una colección del álbum** sacan el cartel grande
  con destello dorado (la colección llega por la señal `Game.celebrate`).
- **Cambiar de pantalla** (menú ↔ partida) entra fundido.
- **Comprar una mejora** (un nivel de la tienda o un nodo del árbol) tira
  **confeti** (`MainRoot.confetti`): una lluvia desde arriba, dos chorros desde
  los lados y una luz suave que pasa por varios colores. Son unos cien papelitos,
  poca cosa a propósito: dura un segundo y no tapa la partida.

### La intro y la ayuda

- **La intro** (`IntroScreen`, `scripts/screens/intro.gd`) sale cada vez que se
  abre el juego, antes del menú: un cuento mudo en cinco viñetas al estilo de
  The Binding of Isaac (página de papel, paso de página). Un chaval de noche con
  el móvil → un vídeo vertical de alguien que abre un sobre y le sale una carta
  MITO con "+1.000.000" y mil corazones → ojos de dólar (dibujados en el pixel art) ("si abro cajas me hago
  millonario") → rompe la hucha → la trastienda llena de sobres. Unos 17 s; **un
  clic o una tecla la salta**. El chaval no tiene sprite: es pixel art escrito con
  letras en el propio script (`KID`, clase `Pix`). Solo sale si `Main` es la
  escena principal: las pruebas de `dev/` montan Main a mano y esperan el menú.
- **REINICIAR** (borrar la partida), en Ajustes arriba de la columna de botones (encima de ADMIN):
  dos clics y vuelve al menú con la partida a cero. Ver «Extras de la interfaz».
- **AYUDA** (`HelpPanel`), en Ajustes encima de CREDITOS (los dos al final,
  abajo a la derecha): a la izquierda un anillo de verdad cargando en bucle que
  "pulsa" en la zona dorada, con la leyenda de colores; a la derecha el juego en
  cinco pasos y las teclas. Los números salen de `Gameplay` y `LootDB`.

### El salón de la fama (leaderboard, 2026-12-03)

El **trofeo** de la barra de arriba (`ui_icon_achievement`) va pegado a la
TIENDA; cuando sale MASCOTAS ocupa ella ese hueco y el trofeo pasa a su
izquierda: los tres iconos de la barra se corren 48 px y la chapa de MASCOTAS
mide 160 en vez de 200 (`game.gd`, `TOP_ICONS_*` y `LEADER_X*`). Abre
`LeaderboardPanel`, el **salón de la fama**, en **negro y oro** (pedido: «es un salón
de fama, lo mejor de lo mejor»): la chapa de la tienda teñida de oro, terciopelo
oscuro, doble marco dorado, polvo de oro que sube, dos coronas de LEYENDA junto al
título y tu fila como una placa dorada que brilla, con tres placas vacías debajo
(plata, bronce...) para los demás jugadores. Tiene **cinco pestañas**: tiempo hasta el
primer **rebirth**, hasta la primera **ascensión**, y lo más que has tenido de
**dinero**, **monedas** de rebirth y **puntos** de ascensión.

Los récords viven en `Game.records` y los tiempos se cuentan con
`Game.total_seconds` (tiempo de juego de la cuenta: no se reinicia con el
rebirth ni con la ascensión, al contrario que `play_seconds`). Los máximos se
apuntan en cada frame (`Game._note_records`), porque las monedas entran por
muchos sitios. Solo los borra **Reiniciar**. Un guardado de antes de los récords
que ya había hecho rebirth o ascendido sale con «Sin dato» (no se sabe cuánto
tardó) en vez de «Todavía no». El panel de ADMIN también cuenta para los máximos.

**Sin servidor sale solo tu fila.** Para ver a los demás jugadores hace falta una
base de datos que reciba los récords y devuelva la lista; la tabla ya tiene sus
columnas (puesto, jugador, valor) y bastaría con pintar más filas ordenadas.

### El panel de ADMIN (solo para probar)

En una versión de depuración (desde el editor o un export "con depuración")
sale el botón **ADMIN** en Ajustes. En el juego exportado normal no existe.
Abre `AdminPanel`: una fila por cosa con su valor de ahora y dos botones, el
rojo **quita** y el marrón **da**: dinero (±1000 M), monedas de rebirth (±100),
puntos de ascensión (±1), el árbol del rebirth (VACIAR / LLENAR), las piezas de
la tienda (A CERO / MAXIMO) y las mascotas (QUITAR / MAXIMO). Quitar no baja de
cero; vaciar el árbol o poner las piezas a cero apaga lo automático, como el
rebirth. Cada botón guarda. Antes los botones medían 600 de ancho (270 de alto)
con las filas a 120 y se montaban unos encima de otros; ahora son 200×90 a 100.

### Teclado

| Tecla | Qué hace |
|---|---|
| `ESPACIO` / `ENTER` | GUARDAR el objeto de la tarjeta (también `ESC` con la tarjeta abierta) |
| `1` / `2` / `3` | Golpe cargado, frenesí y golden rain (si están compradas en el árbol) |
| `T` | Abre la tienda |
| `A` | Abre el armario |
| `R` | Abre el árbol del rebirth |
| `ESC` | Cierra el panel abierto; si no hay ninguno, vuelve al menú (la mesa se guarda tal cual: sobres con la vida que les queda y su marca de golden rain) |

La partida se guarda sola (cada 30 s si ha cambiado algo, y al salir) en
`user://packtycoon.json`.

---

## Cómo está montado

Cada carpeta tiene su propio README con el detalle. Este es el mapa:

```
project.godot          1920x1080, estirado canvas_items/keep, filtro NEAREST
icon.svg

Sprites/               ~460 PNG, en subcarpetas (ver Sprites/README.md)
  loot/                el botín: 21 objetos y 4 cartas, 10 notas PSA cada uno
  packs/               los sobres que se compran: cerrado, abierto y 3 de daño,
                       un dibujo por tipo (SOBRES, VINILOS, ZAPATILLAS,
                       ELECTRONICA, JUGUETES) y escalón (normal, ORO, LUJO, MITO)
  tools/               las herramientas antiguas (ya no se usan)
  items/               los 10 items de la tienda
  ui/panels/           los marcos de ventana
  ui/controls/         botones, deslizadores, casillas, flechas, ranuras
  ui/icons/            los iconos sueltos
  ui/indicators/       gemas, estados, insignias de nota, sombras, moneda
  font/                las letras de títulos y texto (font_titulo/font_texto.fnt) y los dígitos
  backgrounds/         el fondo de la trastienda y la superficie de la mesa
  mockups/             las maquetas de las pantallas
  index.tsv            nombre corto -> ruta. Lo lee el juego

Sounds/                11 WAV y 1 OGG, en subcarpetas (ver Sounds/README.md)
  sfx/                 los efectos: moneda, rasgado, revelado, error...
  music/               la musica de fondo: Stream Cafe (OGG de 1 h, con credito
                       en Ajustes > CREDITOS) y el bucle sintetizado de antes
  index.tsv            nombre corto -> ruta. Lo lee el juego

scripts/               el código, por capas (ver scripts/README.md)
  core/                main, game_state y audio (los dos autoloads) y palette
  data/                loot_db (precios, botín, rarezas, PSA, armario),
                       gameplay (eventos, encargos, álbum) y skill_tree
  ui/                  ui_kit, sprites, y los controles con sprite
  screens/             una clase por pantalla

scenes/                un nodo raíz por pantalla (ver scenes/README.md)
  Main.tscn Game.tscn Menu.tscn ShopPanel.tscn AutoBuyPanel.tscn
  AutoStorePanel.tscn LockerPanel.tscn LibretaPanel.tscn RebirthPanel.tscn
  ItemCard.tscn SkillCard.tscn RevealCard.tscn SettingsPanel.tscn
  CreditsPanel.tscn HelpPanel.tscn LeaderboardPanel.tscn
  (la intro va sin .tscn: IntroScreen.new())
  ui/game_theme.tres   el tema: la fuente y los colores de la interfaz

tools/                 los generadores de Python (ver tools/README.md)
dev/                   el test automático y las capturas (ver dev/README.md)
source_art/            el arte de partida, sin usar por el juego
```

Tres decisiones que explican casi todo lo demás:

**Las escenas tienen un solo nodo.** Toda la interfaz se monta en código, en el
`_ready()` de la escena. La razón es que casi todo lo repetitivo (una ranura por
paquete, una estrella por punto de la nota) se genera con un bucle, y así de
verdad. Las escenas existen para que la estructura se vea en el editor y para
tener los `.tscn` bien declarados.

**Movimiento de ambiente** (`UIKit.bob`, `UIKit.pop_in`, `UIKit.dust`): los
dibujos flotan despacio, cada uno a su ritmo (los sobres de la columna, los
objetos de la tienda, las mascotas y la máquina del gachapón, lo expuesto en las
vitrinas); al abrir un panel sus dibujos entran uno detrás de otro con un
rebote; hay polvo flotando a la luz en el menú y sobre la mesa; el contador del
dinero **sube contando** en vez de saltar, y al vender salen **monedas volando**
en arco hasta él (`_fly_coins` en `game.gd`). Todo es solo de pantalla:
la escala, el `self_modulate` y la posición del dibujo, nunca el `modulate` que
dice apagado o bloqueado.

**Tres letras en todo el juego, ni una más** (elegidas sobre una hoja de
muestras el 2026-11-17):

| Letra | Fichero | Para qué |
|---|---|---|
| **Títulos** | `Sprites/font/font_titulo.fnt` | Mayúsculas de trazo doble con contorno y sombra. Cabeceras de panel, revelados y carteles sobre la mesa o un brillo. |
| **Texto** | `Sprites/font/font_texto.fnt` | Mayúsculas **y minúsculas**, con Ñ, tildes, ü, ¡ y ¿; cada letra con su ancho y sin contorno. Botones, fichas, avisos, la ayuda. Es la `default_font` del tema. |
| **Números** | `num_*.png` (`PixelNumber`) | Los dígitos dorados con bisel: dinero, precios y saldos. |

`UIKit.label()` elige entre las dos primeras sola: un texto de 42 px o más (y
de color claro) es un título; uno con `outline` es un cartel (también título);
lo demás es texto. Los **botones** van siempre con la de texto
(`UIKit.TEXT_ONLY`). Ningún texto baja de `UIKit.MIN_SIZE` (14 px, ×2): por
debajo no se leía nada. El texto del juego se escribe como se habla: frase en
minúscula con su mayúscula inicial, tildes y signos de abrir («¡Nueva mascota!»).

Las dos letras salen de `tools/make_font.py` con los patrones de
`tools/font_patterns.py` (mayúsculas 5×7, minúsculas 5×9 con descenso, 2 filas
encima para las tildes). Se escalan solo a múltiplos enteros de 7 px
(`scaling_mode=1` + `UIKit.FONT_STEP`), así que nunca salen borrosas, y como
cada letra tiene su ancho, `UIKit.text_width` mide con la fuente de verdad.

**El anillo de espera se dibuja en tiempo real.** El sprite `ui_timer_fill` es
solo un cuarto de anillo (el generador lo hizo así a propósito: "el juego lo gira
cuatro veces"), y estirarlo deforma el chaflán. `TimerRing` pinta en su lugar
celda a celda sobre la misma rejilla de 16×16 del sprite `ui_timer_track`, con
los mismos colores. Sale un anillo pixel a pixel de verdad.

**El anillo se dibuja DETRÁS del paquete**, y ese es el arreglo, no un detalle.
El sprite `ui_timer_track` es un disco con un agujero: medido píxel a píxel, su
banda pintada va de 36 a 137 px de un lienzo de 256. El paquete, además, no es un
cuadrado: su parte pintada es un rectángulo de 128×248 **centrado en el mismo
punto** que el anillo. Puesto delante, la banda del anillo cruza el paquete de
lado a lado lo grande que sea (era el fallo que se veía: el círculo tapaba el
paquete entero). Detrás, el paquete se come la mitad de dentro del anillo y solo
se ven los arcos que sobresalen por los lados, que es lo que se quiere de un
anillo de espera. Hay un check que lo fija: el anillo tiene que ir *antes* que el
dibujo en el árbol.

**Y el anillo mide 400 px, no 320.** La parte de color va de 6 a 7,6 celdas de
radio (de 16): a 320 empezaba a 120 px del centro y las esquinas del sobre (hasta
143 px en el tramo del perfecto, el de cartas; 158 las zapatillas) tapaban justo
donde hay que pulsar. A 400 empieza a 150 y el tramo perfecto se ve entero en
todos los sobres. Más grande (432) se come el anillo del vecino con la mesa
llena. Como aun así es más ancho que la casilla, el sobre que empieza a cargar
pasa delante de los demás (`move_to_front()` en `start_opening()`).

---

## Para desarrollo

```bash
G=/ruta/a/Godot_v4.7.2-stable_linux.x86_64

# Cuánto dura una partida hasta el primer rebirth. Juega la partida entera con
# los datos de verdad y saca el informe (mediana, dispersión, lo que paga cada
# sobre) y el RITMO (cuándo se abre cada escalón y el rato más largo sin
# comprar ninguna mejora). Hoy: unos 13,5 minutos el jugador normal y 8 el que
# juega rápido, compra bien y pone el PC y los Pinchos. Con `trace buys` saca
# además cada compra de una partida.
$G --headless --path . res://dev/BalanceTest.tscn
# El juego entero (árboles, ascensiones y telaraña): ~24,6 h el normal sin la
# subasta y ~23,3 h comprándola pronto (`sin_subasta`, `sin_mercado` para comparar).
$G --headless --path . res://dev/BalanceTest.tscn ascension

# Prueba de integración: recorre el bucle entero sin ratón y dice qué falla.
$G --headless --path . res://dev/SmokeTest.tscn     # sale con 0 si todo pasa

# Prueba del ratón: manda clics de verdad a los botones.
# smoke_test llama a los métodos a mano, así que no pasa por la interfaz; esta
# comprueba justo eso (menú, tienda, cerrar y la mesa).
$G --headless --path . res://dev/InputTest.tscn     # sale con 0 si todo pasa

# Un PNG de cada pantalla en user://shots/, para revisar la interfaz.
$G --rendering-driver opengl3 --path . res://dev/Screenshots.tscn
```

Si se acaba de añadir una escena o un `class_name` nuevo, Godot tiene que
importar antes (`$G --headless --path . --import`) o los dos tests se caen con
`Could not find type "LockerPanel"` y parece un fallo del juego cuando el que
falta es el paso de la importación.

`smoke_test` toca cientos de cosas que se pueden romper sin que se note
mirando capturas: que la escalera de los veinte sobres suba en precio, en botín, en
resistencia y **en dibujo** (los tres escalones de un tipo ya no comparten
sprite, y el arte de cada uno tiene que traer sus tres tramos de daño), que
**ningún sobre de un escalón baje del precio más alto del anterior** (con los
escalones cruzados, comprar la electrónica o las zapatillas del escalón 1 no
tenía ningún sentido), que **cada sobre pague de media entre un 30 y un 45 % más de lo que
cuesta** y que **su resistencia vaya con la raíz de su precio** (la curva de la
que sale cuánto dura la partida), y que **la partida dure lo que tiene que durar**
(el test vuelve a medirla con `dev/balance.gd`: el jugador normal llega al primer
rebirth entre 12 y 26 minutos, el que juega y compra bien al menos un minuto
antes, y con el PC y los Pinchos antes que haciendo clic), que el
sobre inicial no cobre nunca y los demás sí, que las veinte filas de la columna
caben sin pisarse, que la columna tenga su **fondo opaco** y que vaya **detrás**
de los sobres, que el anillo avance y que se dibuje
**detrás** del paquete, que cada redonda del botón saque su **número de daño**
(naranja el golpe normal y amarillo el crítico, encima del paquete y con el daño
que toca), que los items de la tienda sean **diez cajas** en rejilla que no se
pisen, que al pulsar una se abra su **ficha** con la descripción larga y los
números del efecto de ahora y del nivel siguiente (y que esos números se
repinten al comprar), que se compre desde esa misma ficha, que los items suban
el daño y aceleren la carga, que el
precio de un item suba con cada nivel y desaparezca en el tope, que el PC y los
Pinchos no se puedan pagar dos veces (y que la tienda los marque con COMPRADO y
con el rótulo COMPRA ÚNICA, con puntos de nivel solo en los ocho que los tienen),
que una caja necesite varios golpes, que la mesa no pase de 8, que con la mesa llena no se cobre el sobre, que la tienda ya no venda sobres ni lleve título ni el rótulo del daño y sí la moneda del contador, que la moneda de los ajustes no salga gigante, que GUARDAR meta el
objeto en el inventario sin pasar por la mesa (y VENDER lo cobre), que con la
venta automática el objeto no llegue ni a la mesa, que un clic arranque un solo
paquete y que el cupo sea el de la mesa (el que dice `Game.open_count()`, con el
que espera entrando en cuanto se suelta un hueco), que la apertura automática
se encienda solo con los
Pinchos y la compra automática solo con el PC, que los Pinchos no toquen la mesa con la
apertura apagada, que la compra automática compre solo lo marcado en su mini
menú y coja el más barato de lo marcado, que arrastrar un sobre no lo abra y que
no se pueda sacar de la mesa, que **cada tipo de botín dé su bonus** (cartas el
daño, vinilos el dinero, zapatillas la velocidad y electrónica el rebirth) y que
ese bonus vaya de un **2 % en la nota 1 a un 25 % en la 10**, que la probabilidad
de crítico sea de un **5 % por nivel** del Ojo verde, que el armario tenga
**exactamente los huecos de su nivel** (con dos, el tercer objeto no entra) y que
exponer **saque el objeto del inventario** y devolverlo lo devuelva, que el
inventario sea de **50 huecos** y ya no esté en la pantalla de partida, que la
vitrina de la partida enseñe lo expuesto, que **el texto no se dibuje encima de
un objeto** (el check que cazó un solape de verdad en el panel del armario), que
**las monedas de rebirth no den dinero por sí solas** (el cambio de fondo: antes
cada una subía un 5 % el valor de todo lo que vendes, para siempre, y el rebirth
se acumulaba sin que hubiera nada que decidir), que el árbol de mejoras traiga
**una mejora en el centro y cuatro caminos en diagonal** —de los que **tres
siguen dos nodos más**, en su diagonal, colgando cada uno del anterior—, que los
cuatro del primer anillo
**cuesten lo que dice SkillTree** y que no se abran hasta comprar el centro, que
cada uno dé **lo suyo** (+20 % de daño, +20 % de velocidad, +2 huecos de armario
y +30 % de daño de los Pinchos) y que el del armario dé huecos **de verdad**
(expuestos, no un número en un rótulo), que **pulsar un nodo no compre nada por
sí solo** sino que abra su **ficha** —con su explicación larga entera, la de los
cinco, que tiene que caber en su hueco de cuatro líneas— y que desde ahí el botón
COMPRAR cobre lo mismo que el nodo, que el árbol **no se pierda al
reiniciar** la partida y que **el centro y el primer anillo quepan de una vez** en
la pantalla al abrirla (por debajo de la barra del rebirth) y que **el fondo se
alcance arrastrando**, que la barra del rebirth
prometa **las mismas monedas que da** el rebirth y que el multiplicador de la
Electrónica entre en el premio, que esa barra se mida **también con el requisito
sin cumplir** (la línea de lo que falta es la más larga de la pantalla y con el
requisito cumplido está vacía: medirla entonces no medía nada), que la chapa del rebirth
esté en la barra de la partida **junto a la tienda** y que el menú ya no sepa
abrirlo (el rebirth se hace jugando, no en la pantalla de empezar) **ni lleve
moneda en el pie**, que un objeto del inventario se pueda vender **de uno en uno**
con el clic derecho (ese y solo ese, con el resto del inventario quieto), que la
tienda cierre, que se guarde el fichero, que ningún sprite ni ningún sonido se
quede fuera de su índice, que nada que no merezca ficha se quede en la mesa,
que la golden rain marque los sobres que se compran (y TORMENTA DORADA la alargue
10 s), que un holo valga el doble, y que la compra automática de la tienda compre
solo lo desbloqueado, lo más barato primero, y respete el botón AUTO…

`input_test` manda clics y arrastres de verdad, que es lo que `smoke_test` no
puede hacer: pasa por el sistema de interfaz para pulsar GUARDAR y VENDER en la
tarjeta, para comprar un sobre en la columna de la izquierda, para pulsar una
caja de la tienda y comprar desde la ficha que abre, para agarrar un objeto de la
mesa y moverlo, para abrir el mini menú de la compra automática y marcar y
desmarcar un sobre en su lista, para abrir el armario desde su botón de la barra
exponer un objeto y devolverlo a su sitio y vender otro con el **clic derecho**
(el gesto que no se ve y que por eso hay que probar con el ratón de verdad), y
para abrir el árbol de mejoras desde la chapa REBIRTH de la barra (que está junto
a la tienda), **arrastrar el árbol** con el ratón, **comprar un nodo** con un clic
y reiniciar la partida desde el botón de la barra.

### Cambiar el equilibrio

Todo está en `scripts/data/loot_db.gd`, y solo ahí: precios, resistencia (`hp`),
daño, items, qué cae en cada paquete y cuánto vale. Añadir un objeto nuevo es
añadir una fila a la lista `loot` de un paquete; no hay que tocar la interfaz.

Dos reglas mandan sobre el precio de los sobres, y las dos se comprueban en
`smoke_test`, así que no se pueden romper sin que salte:

1. **Ningún sobre de un escalón es más barato que los del anterior.** El jugador
   no ve el `vmult` ni el id: ve la columna de precios, y con dos escalones
   cruzados el de arriba se come al de abajo (no se compra ni la electrónica ni
   las zapatillas del escalón 1 si un sobre de oro cuesta menos). Al tocar un
   precio hay que mirar el TECHO del escalón anterior, no solo los precios de su
   tipo.
2. **Cada sobre paga de media entre un 30 y un 45 % más de lo que cuesta**, en cualquier
   escalón. Por eso el `vmult` NO es el mismo número para los veinte: lo que paga
   un sobre es lo que valen los objetos de su tabla, y el escalón multiplica ese
   total, así que un sobre que cuesta tres veces más que otro del mismo escalón
   tiene que multiplicar tres veces menos para pagar lo mismo por dinero. El
   SOBRES es el que más multiplica (su tabla es la que menos vale y su precio no
   puede bajar del techo del escalón de abajo) y el ELECTRÓNICA el que menos. Lo
   que decide si sigue cuadrando es `LootDB.pack_payout()`: la media de la tabla
   con la nota media y el `VALUE_SCALE`, por el `vmult`. Mover un precio sin
   mover su `vmult` es un timo (`el sobre caro paga menos de lo que cuesta`) y
   saltarse los baratos vuelve a ser lo racional si el de arriba paga más por
   dinero.

   **Ese margen ES toda la progresión del juego**, y es el número que estaba
   roto. Con el 350 % que había, el capital se multiplicaba por 4,5 en cada
   sobre, no había forma de gastarlo (la tienda no da para tanto) y la partida se
   terminaba en dos minutos: un PSA 10, o cualquier golpe de suerte, **era** la
   partida, y el resto de los objetos no valían para nada. Con un 39 % (un 44 %
   en los tres de pago del escalón 1, que es donde más se nota al empezar) el
   dinero crece despacio, cada sobre cuenta y la tienda compite de verdad con la
   columna por el mismo dinero.

   **Ojo: la media no es lo que nota el jugador.** Como compra el sobre más caro
   que le llega, se juega casi todo su dinero en cada uno, y lo que cuenta es el
   sobre *típico*. Si la tabla de notas o de botín está muy cargada en las
   colas, la media puede pagar un 39 % mientras la mitad de los sobres dan
   pérdidas: eso pasaba, y eran minutos enteros sin avanzar. Los `vmult` se
   calculan con la tabla de notas de ahora, así que tocar `GRADE_WEIGHTS` o
   `GRADE_MULT` obliga a recalcularlos.
3. **La resistencia va con la raíz del precio** (`hp = 21,5 × √precio`), que es
   la otra mitad de lo mismo: el rato que dura una partida es la vida de los
   sobres partida por el daño del jugador, así que subir la vida es alargar la
   partida y bajar el exponente (vida más cerca del precio) hace que los sobres
   caros paguen más por segundo. Es la curva que se toca cuando la partida dura
   demasiado o demasiado poco, y el smoke test la comprueba sobre los veinte
   sobres (con el 21,5 escrito a mano en el test, para que una tabla y una
   constante malas las dos no pasen la prueba juntas).

Con esas tres reglas cuadradas, **cuánto dura una partida hasta el primer
rebirth no se estima: se mide**. De eso se encarga `dev/balance.gd`, que juega la
partida entera —comprar, golpear, cobrar, subir de escalón, comprar mejoras— con
las fórmulas y los datos de verdad:

```bash
$G --headless --path . res://dev/BalanceTest.tscn
```

Hoy (medido el 2026-11-12) dice que un jugador normal (un clic cada 0,35 s, la
tarjeta leída, y pagando mejoras cuando le caben en el bolsillo) llega al primer
rebirth en **unos trece minutos y medio** (mediana de 25 partidas; el 80 %
central va de 10,0 a 17,5); que el que juega rápido y compra bien —gastando a
tirones de una quinta parte del dinero en vez de vaciarse en cada mejora— lo
hace en **unos nueve**; y que con el PC y los Pinchos, en **unos ocho**. **Sin
dado** (el botín en su media) salen 20,7 / 11,3 / 9,2: el test de humo exige al
normal sin dado entre 12 y 26 minutos, y el propio simulador da por buena la
mediana con dado si cae entre 12 y 19.

El informe dice también **el ritmo**, que es lo que el minuto final no enseña: en
qué minuto se abre por primera vez cada sobre (hoy zapatillas al 1,0, electrónica
al 2,5, juguetes al 2,6, SOBRES ORO al 3,5, VINILOS ORO al 5,3, JUGUETES ORO al
8,4 y SOBRES LUJO al 10,1), cuándo cae la primera mejora (a los 40 segundos) y
el rato más largo sin comprar ninguna (1,5 minutos de mediana, 2,7 el peor). Una partida de quince minutos con diez seguidos sin
nada que comprar se hace larga aunque el total salga en la banda, y eso era lo
que pasaba antes: la electrónica llegaba al minuto 10 y había partidas con 10
minutos sin una sola mejora. Desde que la barra va a 1,65 s por
golpe cada golpe pesa más, así que el clic ya no decide la partida —el que juega
rápido gana un par de minutos, no cinco— y lo que manda es subir el daño pronto
sin comerse el dinero que hace falta para sobres: por eso el óptimo de gasto se
movió del 12 % al 20 % de golpe. El informe entero (la mediana, el 80 % central,
lo que paga cada sobre y cuánto tarda cada escalón) sale al ejecutarlo, y
`dev/README.md` explica cómo se lee.

---

## Qué falta

**Variedad de botín** — ya está resuelta. Cada objeto tiene su dibujo propio y
cada sobre va por temas: cartas, vinilos, zapatillas, electrónica (que además
absorbió los relojes, los lingotes y los cables para que ningún objeto se quede
sin sobre del que salir) y juguetes. La cámara de fotos ya está (en la
electrónica); queda el violín, en `Sprites/PROMPTS.md`.

> Lo que había era peor de lo que parecía: los sobres de vinilos y de zapatillas
> tenían cuatro filas apuntando al mismo PNG, así que abrir 200 cajas era una
> ruleta de una cara con cuatro precios. Electronica y varios compartían
> dibujo entre filas de distinta rareza.

**Las cartas ya se desgastan**, y además son cuatro dibujos distintos y no uno
teñido por rareza, que es lo que había antes. El desgaste de carta es otro
código (`apply_card_wear()`): roce de borde, humedad, esquina doblada, pliegue y
mancha de anillo.

**Sonido** — ya está: dieciséis WAV que genera `tools/make_sounds.py` (quince efectos y
una música en bucle que ya no suena), la música de fondo de **Stream Cafe** (una
hora en OGG, con su crédito en Ajustes > CREDITOS) y los deslizadores de MÚSICA y SONIDOS enchufados a
los buses de verdad. Ver `Sounds/README.md`. **Un rasgado por material** (2026-11-23):
`sfx_rip_<tipo>` para cartas (aluminio que cruje), vinilos (plástico y funda que
resbala), zapatillas (tapa de cartón y golpe), electrónica (blíster a chasquidos) y
juguetes (cinta); `table_element.gd` lo elige por el tipo del botín del sobre, con un
5 % de variación de tono para que no canse. `sfx_rip` queda para lo que no tenga tipo.

**Letras** — ya está: tres letras (títulos, texto y los números de sprite), ver
«Tres letras en todo el juego».

**El armario, la vitrina y el rebirth** — ya están. El armario deja de ser un
adorno: expone objetos (uno por hueco de su nivel, de 1 a 8), cada uno da el
bonus de su tipo según su nota PSA, y su panel lleva el inventario al lado (50
huecos) con la vitrina a la vista en la pantalla de partida. Y la chapa REBIRTH
de la barra ya reinicia la partida a cambio de monedas, que se gastan en el árbol
de mejoras.

**Sistemas del documento que no están** — el árbol de habilidades **ya está** (es
el árbol del rebirth: la mejora del centro, cuatro caminos de números —tres de
ellos estirados dos anillos más— y la rama de calidad de vida con el auto
guardar; estirar un camino es añadir una fila a `SkillTree.NODES`). Los
**encargos** hacen de logros cortos (con premio según la dificultad), y los
eventos de mercado son el VIP y la hora feliz. El **salón de la fama** ya guarda récords de la cuenta, pero solo
los tuyos (falta un servidor para comparar). Faltan **logros permanentes** (de
la cuenta, no de la partida).

**Equilibrio pendiente** — las **zapatillas** del armario son las flojas: con
varios sobres a la vez, lo que limita es el clic y no la carga, así que más
velocidad apenas se nota. Arreglarlo es cambiar qué hacen, no un número. Y el
"sin dado" del jugador normal va en 20,7 min con la banda del test en 26, pero
con dado (13,5) ya roza el 12 de abajo.

**Extras de la interfaz** — los deslizadores de volumen de los ajustes ya mueven
sus buses, y la casilla de venta automática enciende y apaga el ajuste. Falta
cambiar de **idioma** (el selector se quitó: solo hay español). El botón de empezar de
cero ya está (2026-11-23): **Reiniciar** en Ajustes, con dos clics (el primero
lo cambia por «¿Seguro?»). Llama a `Game.reset_progress()`, que es `hard_reset()` pero
se queda con el volumen, la pantalla y las fichas, y deja una copia del guardado en
`user://packtycoon_borrada.json` por si fue sin querer. Al lado, **Temblor sí/no**
(`Game.screen_shake`, va en el guardado): apagado no tiembla la mesa ni hay hitstop,
para quien se marea. Los botones de esa columna miden 240 para que el texto quepa a 21 px.

**Animaciones** (2026-11-23, revisadas con la skill game-feel): el temblor de la mesa va
en tiempo real (antes se quedaba torcido durante el hitstop); dos hitstops en el mismo
golpe (dorado que rompe un jefe) ya no se cortan, solo devuelve la velocidad el último;
`UIKit.punch` y `UIKit.shake` matan su tween anterior (dos ventas rápidas peleaban por la
escala); y el crítico mueve un poco la mesa, como mucho cada 0,25 s.


## Guardado, copia y tiempo fuera

- La partida va en `user://packtycoon.json`. **Antes de cada guardado** se copia
  la anterior a `packtycoon.json.bak`, y si el guardado falta o no se puede leer
  se carga la copia.
- **Las pruebas y las capturas** (las escenas de `res://dev/`) guardan en
  `packtycoon_test.json`: ya no pueden borrar la partida de verdad (el test de humo
  hace `hard_reset()`, y el 2026-11-10 se llevó una por delante).
- **Con el juego cerrado no se gana nada.** Hubo un pago por el tiempo fuera
  (el 10 % del ritmo de la partida, con los Pinchos) y se quitó el 2026-11-17:
  no hacía falta.
