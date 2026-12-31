package skwd

import (
	"encoding/binary"
	"fmt"
	"math/bits"
)

// rustDefaultHashString reproduces Rust's std::hash::DefaultHasher::new()
// output for a &str (SipHash-1-3 with k0 = 0, k1 = 0, hashing []byte(s)
// followed by the 0xff string terminator).
//
// Upstream source: skwd-deck crates/skwd-wall-core/src/infrastructure/paths/layout.rs
// (`thumb_name`). Isolated here so any upstream hash or naming change only
// requires updating this file.
func rustDefaultHashString(s string) uint64 {
	const (
		c0 = 0x736f6d6570736575
		c1 = 0x646f72616e646f6d
		c2 = 0x6c7967656e657261
		c3 = 0x7465646279746573
	)

	v0, v1, v2, v3 := uint64(c0), uint64(c1), uint64(c2), uint64(c3)

	sipRound := func() {
		v0 += v1
		v1 = bits.RotateLeft64(v1, 13)
		v1 ^= v0
		v0 = bits.RotateLeft64(v0, 32)
		v2 += v3
		v3 = bits.RotateLeft64(v3, 16)
		v3 ^= v2
		v0 += v3
		v3 = bits.RotateLeft64(v3, 21)
		v3 ^= v0
		v2 += v1
		v1 = bits.RotateLeft64(v1, 17)
		v1 ^= v2
		v2 = bits.RotateLeft64(v2, 32)
	}

	// Rust's str::hash writes the UTF-8 bytes followed by a single 0xff byte.
	data := make([]byte, len(s)+1)
	copy(data, s)
	data[len(s)] = 0xff

	fullBlocks := len(data) / 8
	for i := 0; i < fullBlocks; i++ {
		m := binary.LittleEndian.Uint64(data[i*8:])
		v3 ^= m
		sipRound()
		v0 ^= m
	}

	var tail uint64
	rem := data[fullBlocks*8:]
	for i, b := range rem {
		tail |= uint64(b) << (uint(i) * 8)
	}
	tail |= uint64(len(data)&0xff) << 56

	v3 ^= tail
	sipRound()
	v0 ^= tail

	v2 ^= 0xff
	sipRound()
	sipRound()
	sipRound()

	return v0 ^ v1 ^ v2 ^ v3
}

// sourceThumbName mirrors upstream skwd-deck thumb_name(abs) for files outside
// the primary paths.wallpaper directory: "source-<hex>".
func sourceThumbName(abs string) string {
	return fmt.Sprintf("source-%x", rustDefaultHashString(abs))
}
