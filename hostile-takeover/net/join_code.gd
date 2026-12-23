class_name JoinCode
extends RefCounted
## A short code instead of addresses: the host's internet address, home address and port, with a check letter against typing mistakes.
## Anyone who has the code can work the address out of it, so it is for friends.

const LETTERS := "ABCDEFGHJKMNPQRSTVWXYZ23456789"      # no I, L, O, U, 0 or 1


static func make(outside: String, inside: String, port: int) -> String:
	var bytes: Array[int] = []
	for a: String in [outside, inside]:
		var p := a.split(".")
		for i in 4:
			bytes.append(clampi(int(p[i]), 0, 255) if p.size() == 4 else 0)
	bytes.append(port >> 8)
	bytes.append(port & 255)
	var out := ""
	for i in 17:                          # 80 bits in base 30, one letter at a time by long division
		var left := 0
		for b in bytes.size():
			left = left * 256 + bytes[b]
			bytes[b] = left / LETTERS.length()
			left %= LETTERS.length()
		out = LETTERS[left] + out
	out += _check(out)
	return "%s-%s-%s" % [out.substr(0, 6), out.substr(6, 6), out.substr(12, 6)]


## {"outside","inside","port"}, or {} when it isn't a proper code
static func read(text: String) -> Dictionary:
	var s := ""
	for ch in text.to_upper():
		if LETTERS.contains(ch):
			s += ch
		elif not ch in "- \t\r\n":
			return {}
	if s.length() != 18 or _check(s.left(17)) != s[17]:
		return {}
	var bytes: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	for i in 17:
		var carry := LETTERS.find(s[i])
		for b in range(9, -1, -1):
			carry += bytes[b] * LETTERS.length()
			bytes[b] = carry & 255
			carry >>= 8
		if carry > 0:
			return {}
	var port := bytes[8] * 256 + bytes[9]
	if port < 1024:
		return {}
	return {"outside": _ip(bytes, 0), "inside": _ip(bytes, 4), "port": port}


static func _ip(b: Array[int], at: int) -> String:
	return "" if b[at] == 0 else "%d.%d.%d.%d" % [b[at], b[at + 1], b[at + 2], b[at + 3]]


static func _check(s: String) -> String:
	var n := 7
	for ch in s:
		n = (n * 31 + LETTERS.find(ch) + 1) % 9973
	return LETTERS[n % LETTERS.length()]


## This computer's address on the home network
static func home_address() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10."):
			if best == "" or a.begins_with("192.168."):
				best = a
		elif a.begins_with("172.") and int(a.split(".")[1]) in range(16, 32) and best == "":
			best = a
	return best
