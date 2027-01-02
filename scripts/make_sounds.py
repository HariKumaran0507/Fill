"""Writes the two nudge chimes (44.1 kHz) and the silent alarm sound (8 kHz) as 16-bit mono LPCM CAF files.

Standard library only.
"""
import math
import struct
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "FillApp" / "Resources"
LITTLE_ENDIAN = 2  # kCAFLinearPCMFormatFlagIsLittleEndian; integer samples leave the float bit clear.


def drop(buffer, start, freq, level, decay, attack=0.02):
    """Adds one water droplet: a sine that glides up into its note, with a soft attack."""
    first = int(start * RATE)
    phase = 0.0
    for i in range(first, len(buffer)):
        t = (i - first) / RATE
        pitch = freq * (1 - 0.25 * math.exp(-t / 0.025))
        phase += 2 * math.pi * pitch / RATE
        rise = 0.5 - 0.5 * math.cos(math.pi * min(t / attack, 1))
        tone = math.sin(phase) + 0.15 * math.sin(2 * phase) * math.exp(-t / (decay * 0.4))
        buffer[i] += level * rise * math.exp(-t / decay) * tone


def chime(seconds, drops, peak_db):
    buffer = [0.0] * int(seconds * RATE)
    for args in drops:
        drop(buffer, *args)
    fade = int(0.08 * RATE)  # ends on exactly zero, so there is no click
    for i in range(fade):
        buffer[-1 - i] *= 0.5 - 0.5 * math.cos(math.pi * i / fade)
    scale = 32767 * 10 ** (peak_db / 20) / max(abs(x) for x in buffer)
    return [int(x * scale) for x in buffer]  # truncation cannot exceed the peak


def chunk(kind, body):
    return kind + struct.pack(">q", len(body)) + body


def caf(samples, rate=RATE):
    description = struct.pack(">d4sIIIII", rate, b"lpcm", LITTLE_ENDIAN, 2, 1, 1, 16)
    data = struct.pack(">I", 0) + struct.pack("<%dh" % len(samples), *samples)  # edit count, samples
    return b"caff" + struct.pack(">HH", 1, 0) + chunk(b"desc", description) + chunk(b"data", data)


def check(path, samples, rate=RATE, longest=1.5):
    """Parses the file back and checks the header, length, peak and silent ends."""
    raw = path.read_bytes()
    assert raw[:8] == b"caff\x00\x01\x00\x00"
    chunks, at = {}, 8
    while at < len(raw):
        kind, size = struct.unpack_from(">4sq", raw, at)
        chunks[kind] = raw[at + 12:at + 12 + size]
        assert len(chunks[kind]) == size
        at += 12 + size
    assert struct.unpack(">d4sIIIII", chunks[b"desc"]) == (rate, b"lpcm", LITTLE_ENDIAN, 2, 1, 1, 16)
    body = chunks[b"data"][4:]
    read = list(struct.unpack("<%dh" % (len(body) // 2), body))
    assert read == samples
    loudest = max(abs(x) for x in read)
    peak = 20 * math.log10(loudest / 32768) if loudest else -math.inf
    seconds = len(read) / rate
    assert seconds < longest and peak <= -3 and read[0] == 0 and read[-1] == 0
    print(f"{path.name}: {seconds:.2f} s, peak {peak:.2f} dBFS, ends {read[0]} {read[-1]}, {len(raw)} bytes")


# (start s, Hz, level, decay s)
CHIMES = {
    "nudge-soft.caf": (1.0, [(0.0, 659.3, 0.8, 0.22), (0.17, 987.8, 0.6, 0.28)], -8),
    "nudge-firm.caf": (1.3, [(0.0, 784.0, 0.9, 0.2), (0.15, 1046.5, 0.9, 0.2), (0.32, 1318.5, 1.0, 0.33)], -3.5),
}

# The alarm should only vibrate. Long, because some iOS versions play a custom alarm sound once; the cap is 30 s.
SILENT_RATE = 8000
SILENT_SECONDS = 29

if __name__ == "__main__":
    for name, (seconds, drops, peak_db) in CHIMES.items():
        samples = chime(seconds, drops, peak_db)
        (OUT / name).write_bytes(caf(samples))
        check(OUT / name, samples)
    silence = [0] * (SILENT_SECONDS * SILENT_RATE)
    (OUT / "nudge-silent.caf").write_bytes(caf(silence, SILENT_RATE))
    check(OUT / "nudge-silent.caf", silence, SILENT_RATE, longest=30)
