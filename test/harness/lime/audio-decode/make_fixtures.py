#!/usr/bin/env python3
"""Writes the audio decode fixtures in test/fixtures/media/decode.

Each file holds a short deterministic signal in one of the formats Lime 8.4 decodes through SDL_sound, and each
varies something a decoder must handle: chunk order, AIFC, sample width, channel count, header length, an unknown
data length, and real FLAC compression. The FLAC files are encoded with the system libFLAC through ctypes, so no
Python package or header is needed: `libFLAC.so.14` (libFLAC 1.5) must be loadable. Rerunning gives the same bytes.
"""

import ctypes
import ctypes.util
import math
import struct
from pathlib import Path

OUT = Path(__file__).resolve().parents[3] / "fixtures" / "media" / "decode"


def signal(frames, channels, rate, bits, seed=1):
    """Interleaved signed integer samples: a tone per channel with a little deterministic noise."""
    state = seed
    peak = (1 << (bits - 1)) - 1
    samples = []
    for n in range(frames):
        for c in range(channels):
            state = (state * 1103515245 + 12345) & 0x7FFFFFFF
            noise = ((state >> 8) % 2001 - 1000) / 1000.0
            value = 0.6 * math.sin(2 * math.pi * (330 + 220 * c) * n / rate) + 0.05 * noise
            samples.append(max(-peak - 1, min(peak, int(round(value * peak)))))
    return samples


def chunk(name, body):
    return name + struct.pack(">I", len(body)) + body


def extended(value):
    """An IEEE 754 80-bit extended number, as AIFF stores its sample rate."""
    exponent = 16383 + int(math.floor(math.log2(value)))
    mantissa = int(value * (1 << (63 - (exponent - 16383))))
    return struct.pack(">HQ", exponent, mantissa)


def pcm_be(samples, bits):
    if bits == 8:
        return bytes((s & 0xFF) for s in samples)
    return b"".join(struct.pack(">h", s) for s in samples)


def aiff(path, rate, channels, bits, samples, aifc=False, offset=0, compression=True):
    frames = len(samples) // channels
    common = struct.pack(">hIh", channels, frames, bits) + extended(rate)
    # SDL_sound 2 reads the compression type in the wrong byte order, so it refuses any COMM chunk that names one,
    # even NONE; without it, the 18-byte COMM of plain AIFF, it takes the samples as uncompressed
    if aifc and compression:
        name = b"not compressed"
        common += b"NONE" + bytes([len(name)]) + name + (b"\0" if (len(name) + 1) % 2 else b"")
    sound = struct.pack(">II", offset, 0) + b"\x55" * offset + pcm_be(samples, bits)
    body = (b"AIFC" if aifc else b"AIFF")
    # An annotation before the common chunk, so a reader must walk the chunks
    body += chunk(b"ANNO", b"lime fixture")
    if aifc:
        body += chunk(b"FVER", struct.pack(">I", 0xA2805140))
    body += chunk(b"COMM", common) + chunk(b"SSND", sound)
    path.write_bytes(b"FORM" + struct.pack(">I", len(body)) + body)


def mulaw(sample):
    """G.711 mu-law encoding of a signed 16-bit sample."""
    bias, clip = 0x84, 32635
    sign = 0x80 if sample < 0 else 0
    sample = min(abs(sample), clip) + bias
    exponent = 7
    mask = 0x4000
    while exponent > 0 and not sample & mask:
        exponent -= 1
        mask >>= 1
    mantissa = (sample >> (exponent + 3)) & 0x0F
    return ~(sign | (exponent << 4) | mantissa) & 0xFF


def au(path, rate, channels, encoding, data, header=24, unknown_length=False):
    size = 0xFFFFFFFF if unknown_length else len(data)
    head = b".snd" + struct.pack(">IIIII", header, size, encoding, rate, channels)
    path.write_bytes(head + b"lime" * ((header - 24) // 4) + data)


def voc_block(kind, body, size=None):
    size = len(body) if size is None else size
    return bytes([kind]) + struct.pack("<I", size)[:3] + body


def voc(path, blocks, terminate=True):
    version = 0x010A
    head = b"Creative Voice File\x1a" + struct.pack("<HHH", 26, version, (~version + 0x1234) & 0xFFFF)
    path.write_bytes(head + b"".join(blocks) + (b"\0" if terminate else b""))


def unsigned8(samples):
    return bytes((s + 128) & 0xFF for s in samples)


class FlacEncoder:
    def __init__(self):
        name = ctypes.util.find_library("FLAC") or "libFLAC.so.14"
        self.lib = ctypes.CDLL(name)
        self.lib.FLAC__stream_encoder_new.restype = ctypes.c_void_p
        for function in ("set_channels", "set_bits_per_sample", "set_sample_rate", "set_compression_level", "set_blocksize"):
            getattr(self.lib, "FLAC__stream_encoder_" + function).argtypes = [ctypes.c_void_p, ctypes.c_uint]
        self.lib.FLAC__stream_encoder_init_file.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_void_p, ctypes.c_void_p]
        self.lib.FLAC__stream_encoder_process_interleaved.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_int32), ctypes.c_uint]
        self.lib.FLAC__stream_encoder_finish.argtypes = [ctypes.c_void_p]
        self.lib.FLAC__stream_encoder_delete.argtypes = [ctypes.c_void_p]

    def write(self, path, rate, channels, bits, samples, level, block):
        encoder = self.lib.FLAC__stream_encoder_new()
        self.lib.FLAC__stream_encoder_set_channels(encoder, channels)
        self.lib.FLAC__stream_encoder_set_bits_per_sample(encoder, bits)
        self.lib.FLAC__stream_encoder_set_sample_rate(encoder, rate)
        self.lib.FLAC__stream_encoder_set_compression_level(encoder, level)
        self.lib.FLAC__stream_encoder_set_blocksize(encoder, block)
        if self.lib.FLAC__stream_encoder_init_file(encoder, str(path).encode(), None, None) != 0:
            raise SystemExit(f"libFLAC could not start {path}")
        data = (ctypes.c_int32 * len(samples))(*samples)
        if not self.lib.FLAC__stream_encoder_process_interleaved(encoder, data, len(samples) // channels):
            raise SystemExit(f"libFLAC could not encode {path}")
        self.lib.FLAC__stream_encoder_finish(encoder)
        self.lib.FLAC__stream_encoder_delete(encoder)


def c_div(a, b):
    """C's integer division, which truncates toward zero."""
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b > 0) else -q


class ShortenWriter:
    """Writes a Shorten stream the way SDL_sound's SDL_sound_shn.c reads it back.

    The writer keeps the decoder's state (history, running means, bit shift) and writes each residual as the
    difference between the wanted value and what the decoder will predict, so the decoded stream is exact. `blocks`
    is a list of commands: ("diff", n, resn), ("qlpc", coefficients, resn), ("zero",), ("bitshift", n) and
    ("blocksize", n); each "diff", "qlpc" and "zero" takes the next block of values for every channel in turn.
    """

    def __init__(self, version, datatype, nchan, blocksize=256, maxnlpc=0, nmean=0):
        self.version, self.datatype, self.nchan = version, datatype, nchan
        self.blocksize, self.maxnlpc = blocksize, maxnlpc
        self.nmean = nmean if version > 0 else -1
        self.bits = []
        self.bitshift = 0
        self.nwrap = max(maxnlpc, 3)
        self.history = [[0] * self.nwrap for _ in range(nchan)]
        mean = {2: 0x80, 4: 0x8000, 6: 0x8000}.get(datatype, 0)
        self.offset = [[mean] * max(1, self.nmean) for _ in range(nchan)]

    def put(self, value, count):
        for bit in range(count - 1, -1, -1):
            self.bits.append((value >> bit) & 1)

    def uvar(self, value, nbin):
        self.bits.extend([0] * (value >> nbin))
        self.bits.append(1)
        self.put(value & ((1 << nbin) - 1), nbin)

    def var(self, value, nbin):
        self.uvar((value << 1) if value >= 0 else ((~value) << 1) | 1, nbin + 1)

    def uint(self, value, nbit):
        if self.version == 0:
            self.uvar(value, nbit)
        else:
            width = value.bit_length()
            self.uvar(width, 2)
            self.uvar(value, width)

    def header(self, channels, rate, bits):
        self.uint(self.datatype, 4)
        self.uint(self.nchan, 0)
        if self.version > 0:
            self.uint(self.blocksize, int(math.log(256) / math.log(2)))
            self.uint(self.maxnlpc, 2)
            self.uint(self.nmean, 0)
            self.uint(0, 1)  # no extra bytes to skip
        width = bits // 8
        riff = (b"RIFF" + struct.pack("<I", 36) + b"WAVE" + b"fmt " + struct.pack("<IHHIIHH", 16, 1, channels, rate, rate * channels * width, channels * width, bits)
                + b"data" + struct.pack("<I", 1000 * channels * width))
        self.uvar(9, 2)  # VERBATIM
        self.uvar(len(riff), 5)
        for byte in riff:
            self.uvar(byte, 8)

    def mean_offset(self, chan):
        if self.nmean == 0:
            return self.offset[chan][0]
        total = 0 if self.version < 2 else c_div(self.nmean, 2)
        for value in self.offset[chan][: max(0, self.nmean)]:
            total += value
        if self.version < 2:
            return c_div(total, self.nmean)
        shifted = c_div(total, self.nmean)
        return shifted if self.bitshift == 0 else (shifted >> (self.bitshift - 1)) >> 1

    def block(self, command, values):
        """values: one list of blocksize values per channel, as the decoder holds them before its bit shift."""
        for chan in range(self.nchan):
            history = self.history[chan]
            wanted = values[chan]
            coffset = self.mean_offset(chan)
            kind = command[0]
            if kind == "zero":
                self.uvar(8, 2)
                block = [0] * self.blocksize
            elif kind == "diff":
                order, resn = command[1], command[2]
                self.uvar(order, 2)
                self.uvar(resn + (1 if self.version == 0 else 0), 3)
                block = []
                for i in range(self.blocksize):
                    past = (history + block)[-3:]
                    p1, p2, p3 = past[-1], past[-2], past[-3]
                    guess = (coffset, p1, 2 * p1 - p2, 3 * (p1 - p2) + p3)[order]
                    self.var(wanted[i] - guess, resn)
                    block.append(wanted[i])
            else:  # qlpc
                coefficients, resn = command[1], command[2]
                self.uvar(7, 2)
                self.uvar(resn + (1 if self.version == 0 else 0), 3)
                self.uvar(len(coefficients), 2)
                for value in coefficients:
                    self.var(value, 5)
                work = [v - coffset for v in history[-len(coefficients):]] if coefficients else []
                lpcqoffset = (1 << 5) if self.version > 1 else 0
                block = []
                for i in range(self.blocksize):
                    total = lpcqoffset + sum(coefficients[j] * work[-1 - j] for j in range(len(coefficients)))
                    target = wanted[i] - coffset
                    self.var(target - (total >> 5), resn)
                    work.append(target)
                    block.append(wanted[i])
            if self.nmean > 0:
                total = 0 if self.version < 2 else c_div(self.blocksize, 2)
                total += sum(block)
                self.offset[chan] = self.offset[chan][1:] + [c_div(total, self.blocksize) << (self.bitshift if self.version >= 2 else 0)]
            self.history[chan] = (history + block)[-self.nwrap:]

    def command(self, command):
        if command[0] == "bitshift":
            self.uvar(6, 2)
            self.uvar(command[1], 2)
            self.bitshift = command[1]
        elif command[0] == "blocksize":
            self.uvar(5, 2)
            self.uint(command[1], int(math.log(self.blocksize) / math.log(2)))
            self.blocksize = command[1]

    def finish(self, quit=True):
        if quit:
            self.uvar(4, 2)
        while len(self.bits) % 32:
            self.bits.append(0)
        data = bytearray()
        for start in range(0, len(self.bits), 8):
            data.append(int("".join(map(str, self.bits[start:start + 8])), 2))
        return bytes(data)


def shorten(path, version, datatype, channels, rate, bits, commands, values, nmean=0, maxnlpc=0, blocksize=256, quit=True, prefix=b""):
    """values: one list of decoder values per channel, taken a block at a time by the commands that need samples."""
    writer = ShortenWriter(version, datatype, channels, blocksize, maxnlpc, nmean)
    writer.header(channels, rate, bits)
    position = 0
    for command in commands:
        if command[0] in ("diff", "qlpc", "zero"):
            size = writer.blocksize
            writer.block(command, [channel[position:position + size] for channel in values])
            position += size
        else:
            writer.command(command)
    path.write_bytes(prefix + b"ajkg" + bytes([version]) + writer.finish(quit))


def channels_of(samples, channels, transform=lambda v: v):
    return [[transform(v) for v in samples[c::channels]] for c in range(channels)]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    aiff(OUT / "aiff-16-stereo.aiff", 22050, 2, 16, signal(1500, 2, 22050, 16, 2))
    aiff(OUT / "aifc-8-mono.aifc", 11025, 1, 8, signal(1200, 1, 11025, 8, 3), aifc=True, offset=4)
    aiff(OUT / "aifc-16-mono-short-comm.aifc", 16000, 1, 16, signal(1000, 1, 16000, 16, 11), aifc=True, compression=False)
    tone = signal(1000, 1, 8000, 16, 4)
    au(OUT / "au-mulaw-mono.au", 8000, 1, 1, bytes(mulaw(s) for s in tone))
    au(OUT / "au-linear8-stereo.au", 11025, 2, 2, pcm_be(signal(900, 2, 11025, 8, 5), 8), header=32)
    au(OUT / "au-16-stereo.au", 22050, 2, 3, pcm_be(signal(1100, 2, 22050, 16, 6), 16), unknown_length=True)
    # Without the .snd header: SDL_sound takes a file named .au as 8 kHz mono mu-law
    (OUT / "headerless.au").write_bytes(bytes(mulaw(s) for s in signal(800, 1, 8000, 16, 7)))
    # Truncated part way through a sample: SDL_sound keeps the whole frames it could read
    whole = (OUT / "aiff-16-stereo.aiff").read_bytes()
    (OUT / "aiff-truncated.aiff").write_bytes(whole[: len(whole) - 1001])
    whole = (OUT / "au-16-stereo.au").read_bytes()
    (OUT / "au-truncated.au").write_bytes(whole[: len(whole) - 777])
    # Creative Voice: 8-bit blocks with a text block, a continuation and silence between them
    code = 165  # 1000000 / (256 - 165) Hz
    first, second, third = (unsigned8(signal(n, 1, 10989, 8, seed)) for n, seed in ((700, 12), (300, 13), (400, 14)))
    voc(OUT / "voc-8-mono.voc", [
        voc_block(1, bytes([code, 0]) + first), voc_block(5, b"lime fixture\0"), voc_block(2, second),
        voc_block(3, struct.pack("<HB", 120, code)), voc_block(1, bytes([code, 0]) + third)])
    samples = signal(900, 2, 22050, 16, 15)
    voc(OUT / "voc-16-stereo.voc", [
        voc_block(9, struct.pack("<IBBHI", 22050, 16, 2, 4, 0) + b"".join(struct.pack("<h", v) for v in samples))])
    voc(OUT / "voc-8-data16-mono.voc", [voc_block(9, struct.pack("<IBBHI", 16000, 8, 1, 0, 0) + unsigned8(signal(600, 1, 16000, 8, 16)))])
    # An extended block gives the rate and stereo for the data block after it
    voc(OUT / "voc-extended-stereo.voc", [
        voc_block(8, struct.pack("<HBB", 65536 - 256000000 // (2 * 11025), 0, 1)), voc_block(1, bytes([0, 0]) + unsigned8(signal(500, 2, 11025, 8, 17)))])
    # A second data block at another rate ends the sound there
    voc(OUT / "voc-rate-change.voc", [voc_block(1, bytes([code, 0]) + first), voc_block(1, bytes([156, 0]) + third)])
    # A marker block, which SDL_sound skips by two bytes more than it holds
    voc(OUT / "voc-marker.voc", [voc_block(1, bytes([code, 0]) + second), voc_block(4, struct.pack("<H", 7)), voc_block(1, bytes([code, 0]) + third)])
    # Silence before any data, which leaves no rate
    voc(OUT / "voc-silence-first.voc", [voc_block(3, struct.pack("<HB", 200, code)), voc_block(1, bytes([code, 0]) + third)])
    # A data block longer than the file
    voc(OUT / "voc-truncated.voc", [voc_block(1, bytes([code, 0]) + first, size=2 + len(first) + 500)], terminate=False)
    # Raw samples, which Lime 8.4 asks SDL_sound for with no format, so its raw decoder refuses them
    (OUT / "tone.raw").write_bytes(b"".join(struct.pack("<h", v) for v in signal(500, 1, 22050, 16, 18)))
    # Shorten, as SDL_sound's decoder reads it: each prediction, a running mean, LPC, bit shift and block size changes
    stereo = channels_of(signal(256 * 6, 2, 22050, 16, 19), 2)
    shorten(OUT / "shn-16-stereo.shn", 2, 5, 2, 22050, 16,
            [("diff", 0, 9), ("diff", 1, 8), ("diff", 2, 8), ("diff", 3, 9), ("zero",), ("qlpc", [40, -12], 8)], stereo, nmean=4, maxnlpc=2)
    mono = channels_of(signal(256 * 3 + 100 * 2, 1, 16000, 16, 20), 1, lambda v: v >> 2)
    shorten(OUT / "shn-16-bitshift-mono.shn", 3, 5, 1, 16000, 16,
            [("bitshift", 2), ("diff", 1, 7), ("diff", 2, 7), ("qlpc", [32], 7), ("blocksize", 100), ("diff", 1, 7), ("diff", 0, 9)], mono, nmean=4, maxnlpc=1)
    # Big-endian 16-bit, which SDL_sound writes in the machine's order and labels big-endian
    shorten(OUT / "shn-16be-mono.shn", 1, 3, 1, 11025, 16, [("diff", 1, 8)] * 3, channels_of(signal(256 * 3, 1, 11025, 16, 21), 1), nmean=4)
    # Version 0: no mean, block size 256, the residual size written one higher
    shorten(OUT / "shn-v0-16-mono.shn", 0, 5, 1, 8000, 16, [("diff", 2, 8)] * 2, channels_of(signal(256 * 2, 1, 8000, 16, 22), 1))
    shorten(OUT / "shn-u8-mono.shn", 2, 2, 1, 11025, 8, [("diff", 1, 4)] * 3, channels_of(signal(256 * 3, 1, 11025, 8, 23), 1, lambda v: v + 128), nmean=4)
    shorten(OUT / "shn-s8-stereo.shn", 2, 1, 2, 11025, 8, [("diff", 1, 4)] * 2, channels_of(signal(256 * 2, 2, 11025, 8, 24), 2), nmean=4)
    shorten(OUT / "shn-u16-stereo.shn", 2, 6, 2, 22050, 16, [("diff", 2, 8)] * 2, channels_of(signal(256 * 2, 2, 22050, 16, 25), 2, lambda v: v + 0x8000), nmean=4)
    # mu-law and A-law: SDL_sound encodes the decoded values again and hands the codes over as unsigned 8-bit samples
    shorten(OUT / "shn-ulaw-mono.shn", 2, 7, 1, 8000, 8, [("diff", 1, 6)] * 2, channels_of(signal(256 * 2, 1, 8000, 13, 26), 1), nmean=4)
    shorten(OUT / "shn-alaw-mono.shn", 2, 10, 1, 8000, 8, [("diff", 1, 6)] * 2, channels_of(signal(256 * 2, 1, 8000, 13, 27), 1), nmean=4)
    shorten(OUT / "shn-au1-mono.shn", 2, 0, 1, 8000, 8, [("diff", 1, 5)] * 2, channels_of(signal(256 * 2, 1, 8000, 8, 28), 1), nmean=0)
    shorten(OUT / "shn-au3-mono.shn", 2, 9, 1, 8000, 8, [("diff", 1, 5)] * 2, channels_of(signal(256 * 2, 1, 8000, 8, 29), 1), nmean=0)
    # Data after the magic number found by a search, which SDL_sound makes only for a file named .shn
    shorten(OUT / "shn-prefixed.shn", 2, 5, 1, 22050, 16, [("diff", 1, 8)] * 2, channels_of(signal(256 * 2, 1, 22050, 16, 30), 1), nmean=4, prefix=b"lime")
    # No QUIT command: the decoder runs out of data, which SDL_sound reports as an error
    shorten(OUT / "shn-no-quit.shn", 2, 5, 1, 22050, 16, [("diff", 1, 8)] * 2, channels_of(signal(256 * 2, 1, 22050, 16, 31), 1), nmean=4, quit=False)
    flac = FlacEncoder()
    flac.write(OUT / "flac-16-stereo.flac", 22050, 2, 16, signal(5000, 2, 22050, 16, 8), 8, 1152)
    flac.write(OUT / "flac-24-mono.flac", 44100, 1, 24, signal(3000, 1, 44100, 24, 9), 5, 1024)
    flac.write(OUT / "flac-8-mono.flac", 11025, 1, 8, signal(1500, 1, 11025, 8, 10), 5, 576)


if __name__ == "__main__":
    main()
