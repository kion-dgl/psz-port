class_name PSZRetailPRNG
extends RefCounted
## Exact 1:1 Bit-for-Bit Nintendo DS NITRO-SDK 64-bit LCG PRNG from retail DS C reference:
##   FUN_020c1478 (seed init): state = seed, mul = 0x5d588b656c078965ULL, add = 0x269ec3ULL
##   FUN_02030d20 (step):      state = state * mul + add (mod 2^64)
##                             if max == 0: return (u32)(state >> 32)
##                             else:        return (u32)(((state >> 32) * (u64)max) >> 32)
## Uses 16-bit unsigned limb arithmetic so every intermediate stays strictly positive in GDScript signed int64!

const MUL_HI := 0x5D588B65
const MUL_LO := 0x6C078965
const ADD_LO := 0x00269EC3

const MASK16 := 0xFFFF
const MASK32 := 0xFFFFFFFF

var hi: int = 0
var lo: int = 0


func _init(seed_lo: int = 0, seed_hi: int = 0) -> void:
	set_state(seed_lo, seed_hi)


func set_seed(seed_u32: int) -> void:
	## Exact FUN_02078148 / FUN_020c1478(state, (u64)seed_u32)
	hi = 0
	lo = seed_u32 & MASK32


func set_state(seed_lo: int, seed_hi: int = 0) -> void:
	lo = seed_lo & MASK32
	hi = seed_hi & MASK32


func set_state_hex(hex_str: String) -> void:
	var s := hex_str.strip_edges().to_lower()
	if s.begins_with("0x"):
		s = s.substr(2)
	while s.length() < 16:
		s = "0" + s
	hi = ("0x" + s.substr(0, 8)).hex_to_int() & MASK32
	lo = ("0x" + s.substr(8, 8)).hex_to_int() & MASK32


func get_state_hex() -> String:
	return "0x%08x%08x" % [hi & MASK32, lo & MASK32]


static func _mul32_to_hi_lo(a: int, b: int) -> Array[int]:
	## Exact unsigned 32x32 -> [hi32, lo32] using 16-bit limbs (zero int32/int64 sign-extension!).
	var au := a & MASK32
	var bu := b & MASK32
	var a0 := au & MASK16
	var a1 := (au >> 16) & MASK16
	var b0 := bu & MASK16
	var b1 := (bu >> 16) & MASK16

	var p00 := a0 * b0
	var p01 := a0 * b1
	var p10 := a1 * b0
	var p11 := a1 * b1

	var mid := (p00 >> 16) + (p01 & MASK16) + (p10 & MASK16)
	var out_lo := ((p00 & MASK16) | ((mid & MASK16) << 16)) & MASK32
	var out_hi := (p11 + (p01 >> 16) + (p10 >> 16) + (mid >> 16)) & MASK32
	return [out_hi, out_lo]


func next_u32(max_val: int = 0) -> int:
	## Exact 1:1 port of FUN_02030d20(r, max).
	## Pass max_val = 0 for raw upper 32 bits, or max_val = -1 (0xFFFFFFFF) for FUN_020832b4(-1)!
	# state = (hi * 2^32 + lo) * (MUL_HI * 2^32 + MUL_LO) + ADD_LO (mod 2^64)
	var prod_ll := _mul32_to_hi_lo(lo, MUL_LO)
	var prod_hl := _mul32_to_hi_lo(hi, MUL_LO)
	var prod_lh := _mul32_to_hi_lo(lo, MUL_HI)

	var new_lo_sum := prod_ll[1] + ADD_LO
	var carry := (new_lo_sum >> 32) & 1
	lo = new_lo_sum & MASK32
	hi = (prod_ll[0] + prod_hl[1] + prod_lh[1] + carry) & MASK32

	var max_u32 := max_val & MASK32
	if max_u32 == 0:
		return hi
	return _mul32_to_hi_lo(hi, max_u32)[0]
