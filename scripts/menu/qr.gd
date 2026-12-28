class_name Qr
## Turns a link into a QR code, here in the game, so that nobody else gets to see it.
## The smallest square that fits, with the lightest repair level: a screen doesn't get torn.

## For each size: repair bytes in a block, then how many blocks, each with how much data.
const SIZES := [
	[7, 1, 19], [10, 1, 34], [15, 1, 55], [20, 1, 80], [26, 1, 108],
	[18, 2, 68], [20, 2, 78], [24, 2, 97], [30, 2, 116], [18, 2, 68, 2, 69]]
## Where the small squares go, along both sides.
const MARKS := [[], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34], [6, 22, 38], [6, 24, 42], [6, 26, 46], [6, 28, 50]]
## Phones need this much empty space round the code to find it.
const QUIET := 4


## A small picture, one pixel to a square. Blow it up without smoothing. Null if the
## text is too long, which is 271 letters.
static func picture(text: String, dark := Color.BLACK, light := Color.WHITE) -> ImageTexture:
	var rows := squares(text)
	if rows.is_empty():
		return null
	var wide := rows.size() + QUIET * 2
	var made := Image.create(wide, wide, false, Image.FORMAT_RGB8)
	made.fill(light)
	for y in rows.size():
		for x in rows.size():
			if rows[y][x]:
				made.set_pixel(x + QUIET, y + QUIET, dark)
	return ImageTexture.create_from_image(made)


## Rows of 1 for dark and 0 for light.
static func squares(text: String) -> Array[PackedByteArray]:
	var bytes := text.to_utf8_buffer()
	for i in SIZES.size():
		var head := 4 + (8 if i < 9 else 16)
		if head + bytes.size() * 8 <= _room(SIZES[i]) * 8:
			return _best_mask(i + 1, _blocks(SIZES[i], _data(bytes, SIZES[i], head - 4)))
	return []


static func _room(kind: Array) -> int:
	var sum := 0
	for i in range(1, kind.size(), 2):
		sum += kind[i] * kind[i + 1]
	return sum


# --- What it says ---------------------------------------------------------

static func _data(bytes: PackedByteArray, kind: Array, count_bits: int) -> PackedByteArray:
	var bits := PackedByteArray()
	_push(bits, 4, 4)
	_push(bits, bytes.size(), count_bits)
	for each in bytes:
		_push(bits, each, 8)
	var room := _room(kind)
	for i in mini(4, room * 8 - bits.size()):
		bits.append(0)
	while bits.size() % 8:
		bits.append(0)
	var made := PackedByteArray()
	for i in range(0, bits.size(), 8):
		var value := 0
		for k in 8:
			value = value * 2 + bits[i + k]
		made.append(value)
	var filler := 0xEC
	while made.size() < room:
		made.append(filler)
		filler = 0x11 if filler == 0xEC else 0xEC
	return made


static func _push(bits: PackedByteArray, value: int, many: int) -> void:
	for i in range(many - 1, -1, -1):
		bits.append((value >> i) & 1)


## Adds the repair bytes, and shuffles the blocks together.
static func _blocks(kind: Array, data: PackedByteArray) -> PackedByteArray:
	var parts: Array[PackedByteArray] = []
	var repairs: Array[PackedByteArray] = []
	var at := 0
	for i in range(1, kind.size(), 2):
		for k: int in kind[i]:
			parts.append(data.slice(at, at + kind[i + 1]))
			repairs.append(_repair(parts[-1], kind[0]))
			at += kind[i + 1]
	var made := PackedByteArray()
	for i in parts[-1].size():
		for part in parts:
			if i < part.size():
				made.append(part[i])
	for i: int in kind[0]:
		for repair in repairs:
			made.append(repair[i])
	return made


## Reed-Solomon, in the field that QR codes use.
static func _repair(data: PackedByteArray, many: int) -> PackedByteArray:
	var by := PackedByteArray()
	by.resize(many)
	by[many - 1] = 1
	var root := 1
	for i in many:
		for k in many:
			by[k] = _times(by[k], root) ^ (by[k + 1] if k + 1 < many else 0)
		root = _times(root, 2)
	var left := PackedByteArray()
	left.resize(many)
	for each in data:
		var lead := each ^ left[0]
		left.remove_at(0)
		left.append(0)
		for k in many:
			left[k] = left[k] ^ _times(by[k], lead)
	return left


static func _times(a: int, b: int) -> int:
	var made := 0
	for i in range(7, -1, -1):
		made = (made << 1) ^ ((made >> 7) * 0x11D)
		made ^= ((b >> i) & 1) * a
	return made


# --- Where it goes --------------------------------------------------------

static func _best_mask(version: int, data: PackedByteArray) -> Array[PackedByteArray]:
	var best: Array[PackedByteArray] = []
	var least := INF
	for mask in 8:
		var made := _draw(version, data, mask)
		var bad := _badness(made)
		if bad < least:
			least = bad
			best = made
	return best


static func _draw(version: int, data: PackedByteArray, mask: int) -> Array[PackedByteArray]:
	var wide := version * 4 + 17
	# 2 is for squares that nobody has claimed yet.
	var rows: Array[PackedByteArray] = []
	for y in wide:
		var row := PackedByteArray()
		row.resize(wide)
		row.fill(2)
		rows.append(row)
	for i in wide:
		rows[6][i] = 1 - i % 2
		rows[i][6] = 1 - i % 2
	for corner: Vector2i in [Vector2i(3, 3), Vector2i(wide - 4, 3), Vector2i(3, wide - 4)]:
		for y in range(-4, 5):
			for x in range(-4, 5):
				var at := corner + Vector2i(x, y)
				if at.x >= 0 and at.y >= 0 and at.x < wide and at.y < wide:
					var far := maxi(absi(x), absi(y))
					rows[at.y][at.x] = int(far != 2 and far != 4)
	var marks: Array = MARKS[version - 1]
	for my: int in marks:
		for mx: int in marks:
			if (mx == 6 and my == 6) or (mx == 6 and my == wide - 7) or (mx == wide - 7 and my == 6):
				continue
			for y in range(-2, 3):
				for x in range(-2, 3):
					rows[my + y][mx + x] = int(maxi(absi(x), absi(y)) != 1)
	_labels(rows, version, mask)
	var bit := 0
	var up := true
	var right := wide - 1
	while right > 0:
		if right == 6:
			right -= 1
		for i in wide:
			var y := wide - 1 - i if up else i
			for x: int in [right, right - 1]:
				if rows[y][x] != 2:
					continue
				var on := (data[bit >> 3] >> (7 - bit % 8)) & 1 if bit < data.size() * 8 else 0
				bit += 1
				rows[y][x] = on ^ int(_masked(mask, x, y))
		up = not up
		right -= 2
	return rows


## The repair level and the mask, twice over, and the size on the bigger ones.
static func _labels(rows: Array[PackedByteArray], version: int, mask: int) -> void:
	var wide := rows.size()
	var said := 1 << 3 | mask
	var rest := said
	for i in 10:
		rest = (rest << 1) ^ ((rest >> 9) * 0x537)
	var bits := (said << 10 | rest) ^ 0x5412
	for i in 15:
		var on := (bits >> i) & 1
		if i < 6:
			rows[i][8] = on
		elif i < 8:
			rows[i + 1][8] = on
		elif i == 8:
			rows[8][7] = on
		else:
			rows[8][14 - i] = on
		if i < 8:
			rows[8][wide - 1 - i] = on
		else:
			rows[wide - 15 + i][8] = on
	rows[wide - 8][8] = 1
	if version < 7:
		return
	rest = version
	for i in 12:
		rest = (rest << 1) ^ ((rest >> 11) * 0x1F25)
	bits = version << 12 | rest
	for i in 18:
		var on := (bits >> i) & 1
		rows[i / 3][wide - 11 + i % 3] = on
		rows[wide - 11 + i % 3][i / 3] = on


static func _masked(mask: int, x: int, y: int) -> bool:
	match mask:
		0: return (x + y) % 2 == 0
		1: return y % 2 == 0
		2: return x % 3 == 0
		3: return (x + y) % 3 == 0
		4: return (x / 3 + y / 2) % 2 == 0
		5: return x * y % 2 + x * y % 3 == 0
		6: return (x * y % 2 + x * y % 3) % 2 == 0
	return ((x + y) % 2 + x * y % 3) % 2 == 0


## Long stripes, solid patches and anything like a corner confuse a phone.
static func _badness(rows: Array[PackedByteArray]) -> float:
	var wide := rows.size()
	var bad := 0.0
	var dark := 0
	for i in wide:
		var across := ""
		var down := ""
		for k in wide:
			across += str(rows[i][k])
			down += str(rows[k][i])
			dark += rows[i][k]
			if i and k and rows[i][k] == rows[i - 1][k] and rows[i][k] == rows[i][k - 1] and rows[i][k] == rows[i - 1][k - 1]:
				bad += 3
		for line: String in [across, down]:
			var run := 1
			for k in range(1, wide + 1):
				if k < wide and line[k] == line[k - 1]:
					run += 1
					continue
				if run >= 5:
					bad += run - 2
				run = 1
			bad += 40 * (line.count("10111010000") + line.count("00001011101"))
	return bad + 10 * floorf(absf(dark * 20.0 / (wide * wide) - 10.0))
