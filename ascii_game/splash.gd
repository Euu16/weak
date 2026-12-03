extends Control
## Intro del estudio.
## 1) El tallo sube y la flor se abre desde el centro.
## 2) La rosa se desvanece (los caracteres pierden densidad y se van con el viento).
## 3) El logo aparece, brilla y se desvanece.

signal finished

## Escena a cargar cuando termine la intro (ej: res://main_menu.tscn). Vacio = no hace nada.
@export_file("*.tscn") var next_scene := ""

const ART = preload("res://art_data.gd")
const RAMP := " .:-=+*#%@"   # de menos a mas denso (igual que el arte)

# ---------- Colores (rosados) ----------
const BG := Color("0a0a0f")
const ROSE_DIM := Color("d0508f")      # caracteres ligeros
const ROSE_BRIGHT := Color("ff9fd2")   # caracteres densos
const LOGO_DIM := Color("e0559c")
const LOGO_BRIGHT := Color("ff70b8")
const LOGO_SHINE := Color("ffe0ef")    # destello que cruza el logo

# ---------- Tamano en pantalla ----------
const ROSE_HEIGHT_FRAC := 0.86   # la rosa ocupa este % del alto
const LOGO_WIDTH_FRAC := 0.80    # el logo ocupa este % del ancho

# ---------- Tiempos (segundos) ----------
const SPLIT_ROW := 28            # fila donde termina la flor y empieza el tallo/hojas
const T_START := 0.6
const STEM_TIME := 1.8           # cuanto tarda en subir el tallo
const T_HEAD := T_START + STEM_TIME
const BLOOM_TIME := 2.4          # cuanto tarda en abrirse la flor
const GROW_CELL := 0.7           # cuanto tarda cada caracter en pasar de '.' a su forma final
const HOLD_ROSE := 1.0
const T_FADE := T_HEAD + BLOOM_TIME + GROW_CELL + HOLD_ROSE
const FADE_SPREAD := 1.6         # duracion del desvanecimiento entre el primer y el ultimo caracter
const FADE_CELL := 0.9
const FADE_DRIFT := 5.0          # cuanto se alejan los caracteres (en alturas de linea)
const T_LOGO := T_FADE + 1.4
const LOGO_REVEAL := 1.5
const LOGO_HOLD := 2.0
const T_LOGO_FADE := T_LOGO + LOGO_REVEAL + GROW_CELL + LOGO_HOLD
const LOGO_FADE_TIME := 0.9
const T_END := T_LOGO_FADE + 0.3 + LOGO_FADE_TIME

class Cell:
	var r: int
	var c: int
	var lvl: int
	var birth: float
	var death: float
	var phase: float
	var drift: Vector2

var font: Font
var t := 0.0
var done := false

var rose_cells: Array[Cell] = []
var rose_w := 0
var rose_h := 0
var rose_fs := 12
var rose_cell := Vector2(8, 14)

var logo_cells: Array[Cell] = []
var logo_w := 0
var logo_h := 0
var logo_fs := 12
var logo_cell := Vector2(8, 14)


func _ready() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Menlo", "DejaVu Sans Mono", "Courier New", "monospace"])
	f.font_weight = 700   # negrita: los caracteres se ven mas solidos y brillantes
	font = f
	seed(12345)  # misma animacion siempre; quita esta linea para que cambie cada vez
	_build_rose()
	_build_logo()
	resized.connect(_update_layout)
	_update_layout()


func _unhandled_input(event: InputEvent) -> void:
	# Cualquier tecla o clic salta la intro
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		_finish()


func _process(delta: float) -> void:
	if done:
		return
	t += delta
	if t >= T_END:
		_finish()
	queue_redraw()


func _finish() -> void:
	if done:
		return
	done = true
	finished.emit()
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)
	else:
		queue_redraw()


# ---------- Preparacion de los datos ----------

func _new_cell(r: int, c: int, ch: String) -> Cell:
	var cell := Cell.new()
	cell.r = r
	cell.c = c
	cell.lvl = RAMP.find(ch)
	cell.phase = randf() * TAU
	cell.drift = Vector2(randf_range(0.2, 1.0), -randf_range(0.3, 1.0))
	return cell


func _build_rose() -> void:
	var rows: Array = ART.ROSE
	rose_h = rows.size()
	var sx := 0.0
	var sy := 0.0
	var n := 0
	for r in rose_h:
		var line: String = rows[r]
		rose_w = maxi(rose_w, line.length())
		for c in line.length():
			if line[c] == " ":
				continue
			rose_cells.append(_new_cell(r, c, line[c]))
			# centro de la flor = promedio de los caracteres densos de la parte alta
			if r < SPLIT_ROW and RAMP.find(line[c]) >= 5:
				sx += c
				sy += r
				n += 1
	var center := Vector2(sx / maxf(n, 1.0), sy / maxf(n, 1.0))

	# Distancia al centro (las celdas son ~2 veces mas altas que anchas)
	var max_d := 0.001
	for cell in rose_cells:
		if cell.r < SPLIT_ROW:
			cell.birth = Vector2((cell.c - center.x) * 0.5, cell.r - center.y).length()
			max_d = maxf(max_d, cell.birth)

	for cell in rose_cells:
		if cell.r < SPLIT_ROW:
			# la flor se abre desde el centro hacia afuera
			cell.birth = T_HEAD + cell.birth / max_d * BLOOM_TIME
		else:
			# el tallo y las hojas suben desde abajo
			cell.birth = T_START + float(rose_h - 1 - cell.r) / float(rose_h - 1 - SPLIT_ROW) * STEM_TIME
		cell.birth += randf() * 0.25
		# al desvanecerse, primero se va lo de arriba
		cell.death = T_FADE + float(cell.r) / rose_h * FADE_SPREAD * 0.6 + randf() * FADE_SPREAD * 0.4


func _build_logo() -> void:
	var rows: Array = ART.LOGO
	logo_h = rows.size()
	for r in logo_h:
		var line: String = rows[r]
		logo_w = maxi(logo_w, line.length())
		for c in line.length():
			if line[c] == " ":
				continue
			logo_cells.append(_new_cell(r, c, line[c]))
	for cell in logo_cells:
		# aparece barriendo de izquierda a derecha
		cell.birth = T_LOGO + float(cell.c) / logo_w * LOGO_REVEAL + float(cell.r) / logo_h * 0.2 + randf() * 0.3
		cell.death = T_LOGO_FADE + randf() * 0.3


func _update_layout() -> void:
	# Elige el tamano de fuente para que la rosa y el logo quepan en pantalla
	var unit_h := font.get_height(100) / 100.0
	var unit_w := font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
	rose_fs = maxi(6, int(floor(minf(size.y * ROSE_HEIGHT_FRAC / (rose_h * unit_h), size.x * 0.5 / (rose_w * unit_w)))))
	logo_fs = maxi(6, int(floor(minf(size.x * LOGO_WIDTH_FRAC / (logo_w * unit_w), size.y * 0.5 / (logo_h * unit_h)))))
	rose_cell = Vector2(font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, rose_fs).x, font.get_height(rose_fs))
	logo_cell = Vector2(font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, logo_fs).x, font.get_height(logo_fs))


# ---------- Dibujo ----------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if done:
		return
	if t < T_FADE + FADE_SPREAD + FADE_CELL:
		_draw_rose()
	if t >= T_LOGO:
		_draw_logo()


func _smooth(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _draw_rose() -> void:
	var origin := ((size - Vector2(rose_w * rose_cell.x, rose_h * rose_cell.y)) * 0.5).floor()
	var asc := font.get_ascent(rose_fs)
	for cell in rose_cells:
		var g := clampf((t - cell.birth) / GROW_CELL, 0.0, 1.0)
		if g <= 0.0:
			continue
		var f := clampf((t - cell.death) / FADE_CELL, 0.0, 1.0)
		var k := _smooth(g) * (1.0 - f)
		if k <= 0.0:
			continue
		# Crece: sube por la rampa '.' -> ':' -> '+' -> '#' -> '@'. Se desvanece: baja por ella.
		var lvl := maxi(1, roundi(cell.lvl * k))
		# Brillo sutil mientras la rosa esta completa
		if g >= 1.0 and f <= 0.0 and cell.lvl >= 3:
			lvl = clampi(lvl + roundi(sin(t * 2.0 + cell.phase) * 0.6), 1, 9)
		var pos := origin + Vector2(cell.c * rose_cell.x, cell.r * rose_cell.y)
		pos += cell.drift * (f * f * FADE_DRIFT * rose_cell.y)
		var col := ROSE_DIM.lerp(ROSE_BRIGHT, lvl / 9.0)
		col.a = 1.0 - f
		draw_string(font, pos + Vector2(0, asc), RAMP[lvl], HORIZONTAL_ALIGNMENT_LEFT, -1, rose_fs, col)


func _draw_logo() -> void:
	var origin := ((size - Vector2(logo_w * logo_cell.x, logo_h * logo_cell.y)) * 0.5).floor()
	var asc := font.get_ascent(logo_fs)
	# Destello diagonal que cruza el logo cuando ya esta completo
	var t_shine := T_LOGO + LOGO_REVEAL + GROW_CELL * 0.5
	var shine_pos := (t - t_shine) * 150.0 - 30.0
	for cell in logo_cells:
		var g := clampf((t - cell.birth) / GROW_CELL, 0.0, 1.0)
		if g <= 0.0:
			continue
		var f := clampf((t - cell.death) / LOGO_FADE_TIME, 0.0, 1.0)
		var k := _smooth(g) * (1.0 - f)
		if k <= 0.0:
			continue
		var lvl := maxi(1, roundi(cell.lvl * k))
		var col := LOGO_DIM.lerp(LOGO_BRIGHT, lvl / 9.0)
		var shine := clampf(1.0 - absf((cell.c + cell.r * 2.0) - shine_pos) / 9.0, 0.0, 1.0)
		col = col.lerp(LOGO_SHINE, shine * 0.85)
		col.a = 1.0 - f
		var pos := origin + Vector2(cell.c * logo_cell.x, cell.r * logo_cell.y)
		draw_string(font, pos + Vector2(0, asc), RAMP[lvl], HORIZONTAL_ALIGNMENT_LEFT, -1, logo_fs, col)
