#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Pack the sounds of the Rust core of Color without loss (Color 1.4).

  python3 -I emballer-les-sons.py [--verifier]

Reads every prototypes/native-swift-rust/core/sons/<key>.wav — mono, 16 bits,
44 100 Hz, its 44-byte header the one every WAV file of the core has — and
writes prototypes/native-swift-rust/core/sons/emballes/<key>.son, the same
samples packed without loss. The cores of the stores (feature `deflate`)
compile these files in instead of the WAV files and unpack each sound the
first time it is asked for: the same bytes, to the last one (a test of the
core holds every packed sound to its WAV file). The WAV files stay the ones
that are listened to, reviewed and checked.

The packing is that of FLAC's fixed predictors, written here from its idea:
each block of 4096 samples is predicted from the samples before it by a
polynomial of order 0 to 4 (the one that costs the fewest bits); what the
prediction misses, folded to a whole number (0, −1, 1, −2, 2… become 0, 1,
2, 3, 4…), is written in Rice codes, with a parameter for every 256 samples
(the one that costs the fewest bits). On the 71 sounds of Color 1.3: 49 % of
the WAV files.

A .son file: the four bytes CSON, the version (1), the number of samples
(four bytes, little-endian), then the bits, the first one the highest of its
byte: for each block, its order (3 bits); for each part of 256 samples of
the block, its parameter k (5 bits); for each sample, the quotient of its
folded residual by 2^k in unary (as many 0 as it says, then a 1) and the k
low bits of it. The last byte is completed with zeros.

--verifier   writes nothing; exit code 1 when a .son file is not what would
             be written (or is missing, or one is left over)
"""
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOUNDS = ROOT / 'prototypes' / 'native-swift-rust' / 'core' / 'sons'
PACKED = SOUNDS / 'emballes'
RATE = 44_100
BLOCK = 4096
PART = 256
MAX_K = 20


def wav_header(frames):
    """The 44-byte header of a mono 16-bit WAV file at RATE."""
    return (b'RIFF' + struct.pack('<I', 36 + 2 * frames) + b'WAVEfmt '
            + struct.pack('<IHHIIHH', 16, 1, 1, RATE, 2 * RATE, 2, 16)
            + b'data' + struct.pack('<I', 2 * frames))


def samples_of(path):
    data = path.read_bytes()
    frames = (len(data) - 44) // 2
    if len(data) != 44 + 2 * frames or data[:44] != wav_header(frames):
        raise SystemExit(f'{path.name}: not the WAV file of a sound of the core')
    return list(struct.unpack(f'<{frames}h', data[44:]))


def prediction(history, order):
    """What a polynomial of `order` predicts from the last samples."""
    a, b, c, d = history[-1], history[-2], history[-3], history[-4]
    if order == 0:
        return 0
    if order == 1:
        return a
    if order == 2:
        return 2 * a - b
    if order == 3:
        return 3 * a - 3 * b + c
    return 4 * a - 6 * b + 4 * c - d


def predicted(history, n, order):
    """What a polynomial of `order` predicts for history[n] from the four
    samples before it."""
    if order == 0:
        return 0
    a = history[n - 1]
    if order == 1:
        return a
    b = history[n - 2]
    if order == 2:
        return 2 * a - b
    c = history[n - 3]
    if order == 3:
        return 3 * a - 3 * b + c
    return 4 * a - 6 * b + 4 * c - history[n - 4]


def folded(residual):
    return residual * 2 if residual >= 0 else -residual * 2 - 1


def best_parameter(values):
    """The Rice parameter that writes `values` in the fewest bits: the
    smallest one, on a tie. Past the best one the cost only grows back."""
    best = None
    for k in range(MAX_K + 1):
        bits = sum(value >> k for value in values) + (1 + k) * len(values)
        if best is None or bits < best[0]:
            best = (bits, k)
        elif bits > best[0]:
            break
    return best


class Bits:
    def __init__(self):
        self.bytes = bytearray()
        self.value = 0
        self.count = 0

    def put(self, value, width):
        self.value = (self.value << width) | value
        self.count += width
        while self.count >= 8:
            self.count -= 8
            self.bytes.append((self.value >> self.count) & 0xff)
        self.value &= (1 << self.count) - 1

    def unary(self, quotient):
        for _ in range(quotient):
            self.put(0, 1)
        self.put(1, 1)

    def finish(self):
        if self.count:
            self.bytes.append((self.value << (8 - self.count)) & 0xff)
            self.value = self.count = 0
        return bytes(self.bytes)


def pack(samples):
    out = Bits()
    history = [0, 0, 0, 0] + samples
    for start in range(0, len(samples), BLOCK):
        end = min(len(samples), start + BLOCK)
        best = None
        for order in range(5):
            values = [folded(history[n] - predicted(history, n, order))
                      for n in range(4 + start, 4 + end)]
            parts = [best_parameter(values[at:at + PART]) for at in range(0, len(values), PART)]
            bits = 3 + sum(5 + part_bits for part_bits, _ in parts)
            if best is None or bits < best[0]:
                best = (bits, order, values, [k for _, k in parts])
        _, order, values, parameters = best
        out.put(order, 3)
        for part, k in enumerate(parameters):
            out.put(k, 5)
            low = (1 << k) - 1
            for value in values[part * PART:(part + 1) * PART]:
                # The quotient in unary — its zeros, then a 1 — and the k low
                # bits, in one write.
                quotient = value >> k
                out.put((1 << k) | (value & low), quotient + 1 + k)
    return b'CSON' + bytes([1]) + struct.pack('<I', len(samples)) + out.finish()


def unpack(data):
    """The samples of a .son file: what the core does, for the check."""
    if data[:5] != b'CSON\x01':
        raise ValueError('not a packed sound')
    frames = struct.unpack('<I', data[5:9])[0]
    # The bits as a text of 0 and 1: a unary number is found at once.
    bits = ''.join(f'{byte:08b}' for byte in data[9:])
    at = 0

    def take(count):
        nonlocal at
        value = int(bits[at:at + count], 2) if count else 0
        at += count
        return value

    history = [0, 0, 0, 0]
    for start in range(0, frames, BLOCK):
        end = min(frames, start + BLOCK)
        order = take(3)
        for part in range(start, end, PART):
            k = take(5)
            for _ in range(part, min(end, part + PART)):
                one = bits.index('1', at)
                quotient = one - at
                at = one + 1
                value = (quotient << k) | take(k)
                residual = value // 2 if value % 2 == 0 else -(value + 1) // 2
                history.append(prediction(history, order) + residual)
    return history[4:]


def main(arguments):
    check = arguments == ['--verifier']
    if arguments and not check:
        raise SystemExit(__doc__)
    wanted = {}
    for wav in sorted(SOUNDS.glob('*.wav')):
        samples = samples_of(wav)
        packed = pack(samples)
        if unpack(packed) != samples:
            raise SystemExit(f'{wav.name}: the packing loses something')
        wanted[wav.stem + '.son'] = packed
    present = {path.name for path in PACKED.glob('*.son')} if PACKED.is_dir() else set()
    differing = [name for name, packed in wanted.items()
                 if not (PACKED / name).is_file() or (PACKED / name).read_bytes() != packed]
    extra = sorted(present - set(wanted))
    total = sum(len(packed) for packed in wanted.values())
    wav_total = sum(path.stat().st_size for path in SOUNDS.glob('*.wav'))
    if check:
        for name in differing:
            print(f'{name}: not what would be written')
        for name in extra:
            print(f'{name}: no WAV file packs into it')
        print(f'{len(wanted)} sounds, {total} bytes packed for {wav_total}')
        return 1 if differing or extra else 0
    PACKED.mkdir(exist_ok=True)
    for name in differing:
        (PACKED / name).write_bytes(wanted[name])
    for name in extra:
        print(f'{name}: left over, no WAV file packs into it: to remove by hand')
    print(f'{len(wanted)} sounds, {total} bytes packed for {wav_total} '
          f'({100 * total / wav_total:.1f} %); {len(differing)} written')
    return 1 if extra else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
