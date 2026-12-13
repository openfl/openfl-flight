import argparse
import ctypes as c
import os
from pathlib import Path
import socket
import ssl
import struct
import subprocess
import tempfile
import time
import zlib


def amf(value):
    if isinstance(value, str):
        data = value.encode("utf-8")
        return b"\x02" + len(data).to_bytes(2, "big") + data
    if value is None:
        return b"\x05"
    if isinstance(value, bool):
        return bytes([1, int(value)])
    if isinstance(value, (int, float)):
        return b"\x00" + struct.pack(">d", value)
    if isinstance(value, dict):
        fields = b"".join(
            len(key.encode()).to_bytes(2, "big") + key.encode() + amf(item) for key, item in value.items())
        return b"\x03" + fields + b"\x00\x00\x09"
    raise ValueError(type(value))


def unpack_amf(payload):
    position = 0

    def take(size):
        nonlocal position
        block = payload[position:position + size]
        assert len(block) == size
        position += size
        return block

    def string():
        return take(int.from_bytes(take(2), "big")).decode("utf-8")

    def item():
        kind = take(1)[0]
        if kind == 0:
            return struct.unpack(">d", take(8))[0]
        if kind == 1:
            return take(1)[0] != 0
        if kind == 2:
            return string()
        if kind in (5, 6):
            return None
        if kind in (3, 8):
            if kind == 8:
                take(4)
            result = {}
            while True:
                name = string()
                if not name:
                    assert take(1) == b"\x09"
                    return result
                result[name] = item()
        if kind == 12:
            return take(int.from_bytes(take(4), "big")).decode("utf-8")
        raise ValueError(f"Unsupported fixture AMF marker {kind}")

    values = []
    while position < len(payload):
        values.append(item())
    return values


def exact(peer, size):
    data = bytearray()
    while len(data) < size:
        block = peer.recv(size - len(data))
        if not block:
            if not data:
                raise EOFError()
            raise RuntimeError("RTMP connection ended in a message")
        data.extend(block)
    return bytes(data)


def packet(channel, kind, stream, payload, width, timestamp=0):
    extended = timestamp >= 0xffffff
    stamp = min(timestamp, 0xffffff).to_bytes(3, "big")
    extra = timestamp.to_bytes(4, "big") if extended else b""
    header = (bytes([channel]) + stamp + len(payload).to_bytes(3, "big") + bytes([kind])
              + stream.to_bytes(4, "little") + extra)
    chunks = [header + payload[:width]]
    for offset in range(width, len(payload), width):
        chunks.append(bytes([0xc0 | channel]) + extra + payload[offset:offset + width])
    return chunks


def command(width, stream, name, transaction=0, *args):
    payload = b"".join(amf(arg) for arg in (name, transaction, *args))
    return packet(3, 20, stream, payload, width)


def receive(peer, width):
    channel = exact(peer, 1)[0]
    assert 2 <= channel < 64, channel
    header = exact(peer, 11)
    timestamp = int.from_bytes(header[:3], "big")
    size = int.from_bytes(header[3:6], "big")
    kind = header[6]
    stream = int.from_bytes(header[7:], "little")
    if timestamp == 0xffffff:
        timestamp = int.from_bytes(exact(peer, 4), "big")
    payload = bytearray(exact(peer, min(size, width)))
    while len(payload) < size:
        assert exact(peer, 1) == bytes([0xc0 | channel])
        if timestamp >= 0xffffff:
            assert int.from_bytes(exact(peer, 4), "big") == timestamp
        payload += exact(peer, min(size - len(payload), width))
    return kind, stream, timestamp, bytes(payload)


def serve(peer, media, child, uri):
    client = exact(peer, 1537)
    assert client[0] == 3 and client[5:9] == b"\x00" * 4
    server = bytes(8) + bytes(index % 256 for index in range(1528))
    peer.sendall(b"\x03")
    time.sleep(0.025)
    peer.sendall(server[:650])
    time.sleep(0.025)
    peer.sendall(server[650:])
    assert exact(peer, 1536) == server
    peer.sendall(client[1:])

    width = 128
    kind, stream, _, payload = receive(peer, width)
    assert (kind, stream) == (20, 0)
    method, transaction, properties, token = unpack_amf(payload)
    assert (method, transaction, properties["app"], properties["objectEncoding"], token) == ("connect", 1, "live", 0, "fixture")
    assert properties["tcUrl"] == uri

    receive_width = 64
    peer.sendall(b"".join(packet(2, 1, 0, struct.pack(">I", receive_width), 128)))
    peer.sendall(b"".join(packet(2, 5, 0, struct.pack(">I", 128), receive_width)))
    application = command(receive_width, 0, "_result", 1, None, {
        "code": "NetConnection.Connect.Success", "level": "status", "description": "Loopback host accepted connection."})
    assert len(application) > 1
    peer.sendall(application[0])
    peer.sendall(b"".join(packet(2, 4, 0, struct.pack(">HI", 6, 0x12345678), receive_width)))
    peer.sendall(b"".join(application[1:]))

    seen = set()
    streams = 0
    barrier = None
    while True:
        try:
            kind, stream, timestamp, payload = receive(peer, width)
        except EOFError:
            break
        if kind == 1:
            width = int.from_bytes(payload, "big")
            assert width == 4096
            seen.add("outbound chunk size")
            continue
        if kind == 3:
            assert len(payload) == 4 and int.from_bytes(payload, "big") > 0
            seen.add("acknowledgement")
            continue
        if kind == 4:
            assert payload == struct.pack(">HI", 7, 0x12345678)
            seen.add("pong")
            continue
        values = unpack_amf(payload)
        method = values[0]
        if kind == 18:
            assert stream == 1
            if method == "@setDataFrame":
                assert values == ["@setDataFrame", "onMetaData", {"title": "Test"}]
            elif method == "bulk":
                assert values == ["bulk", "x" * (6 * 1024 * 1024)]
            else:
                assert values == ["message", "é", 42]
            seen.add(method)
            continue
        assert kind == 20, kind
        _, transaction, reserved, *args = values
        assert reserved is None
        if method == "createStream":
            streams += 1
            assert stream == 0 and streams in (1, 2, 3)
            peer.sendall(b"".join(command(receive_width, 0, "_result", transaction, None, streams)))
        elif method == "publish":
            assert stream == 1 and args == ["stream", "live"]
            peer.sendall(b"".join(command(receive_width, 1, "onStatus", 0, None, {
                "code": "NetStream.Publish.Start", "level": "status"})))
            time.sleep(0.12)
        elif method == "sum":
            assert stream == 0 and args == [40, 2]
            peer.sendall(b"".join(command(receive_width, 0, "_result", transaction, None, 42)))
        elif method == "barrier":
            assert stream == 0 and not args
            barrier = transaction
        elif method == "play":
            assert stream == (1 if media else 2) and args == ["stream", -2, -1, True]
            peer.sendall(b"".join(command(receive_width, stream, "onStatus", 0, None, {
                "code": "NetStream.Play.Start", "level": "status"})))
            if media:
                send_media(peer, receive_width, child, stream)
                continue
            peer.sendall(b"".join(packet(5, 18, stream, amf("fail"), receive_width)))
            message = b"".join(amf(value) for value in ("message", "é", 42))
            wire = b"".join(packet(5, 18, 2, message, receive_width, timestamp=0x1000010))
            for offset in range(0, len(wire), 5):
                peer.sendall(wire[offset:offset + 5])
                time.sleep(0.004)
        elif method == "deleteStream":
            assert stream == 0 and args in ([1], [2], [3])
            seen.add(f"delete {int(args[0])}")
        else:
            raise AssertionError(values)
        seen.add(method)
        if barrier is not None and "delete 3" in seen:
            peer.sendall(b"".join(command(receive_width, 0, "_result", barrier, None, None)))
            barrier = None

    needed = {"outbound chunk size", "acknowledgement", "pong", "delete 1"}
    if not media:
        needed.update(["publish", "@setDataFrame", "message", "bulk", "sum", "play", "delete 2", "delete 3", "barrier"])
    assert needed <= seen, seen


def screen(keyframe):
    result = bytes([0x13 if keyframe else 0x23]) + struct.pack(">HH", 19, 18)
    bottom_left = (0, 0, 255) if keyframe else None
    bottom_right = (255, 0, 0) if keyframe else (0, 255, 255)
    top_left = (0, 255, 0) if keyframe else None
    top_right = (255, 255, 255) if keyframe else None
    for color, pixels in [(bottom_left, 16*16), (bottom_right, 3*16), (top_left, 16*2), (top_right, 3*2)]:
        compressed = b"" if color is None else zlib.compress(bytes(color) * pixels)
        result += len(compressed).to_bytes(2, "big") + compressed
    return result


def tag(kind, timestamp, data):
    return (bytes([kind]) + len(data).to_bytes(3, "big") + timestamp.to_bytes(3, "big")
            + bytes(4) + data + (11 + len(data)).to_bytes(4, "big"))


def send_media(peer, width, child, stream):
    pcm_bytes = b"\x3f" + struct.pack("<hh", 16384, -8192) * 1024
    data = tag(9, 0, screen(True)) + tag(8, 0, pcm_bytes) + tag(8, 23, pcm_bytes)
    peer.sendall(b"".join(packet(6, 22, stream, data, width)))
    wait_for_pixels(child, [0x00ff00, 0xffffff, 0xff0000, 0x0000ff])
    peer.sendall(b"".join(packet(6, 9, stream, screen(False), width, timestamp=100)))
    wait_for_pixels(child, [0x00ff00, 0xffffff, 0xff0000, 0xffff00])
    time.sleep(0.12)
    peer.sendall(b"".join(packet(5, 18, stream, amf("finish"), width)))


def wait_for_pixels(child, expected):
    x11 = c.CDLL("libX11.so.6")
    x11.XOpenDisplay.restype = c.c_void_p
    x11.XGetImage.restype = c.c_void_p
    x11.XGetGeometry.argtypes = [c.c_void_p, c.c_ulong, c.POINTER(c.c_ulong), c.POINTER(c.c_int), c.POINTER(c.c_int),
                              c.POINTER(c.c_uint), c.POINTER(c.c_uint), c.POINTER(c.c_uint), c.POINTER(c.c_uint)]
    x11.XGetImage.argtypes = [c.c_void_p, c.c_ulong, c.c_int, c.c_int, c.c_uint, c.c_uint, c.c_ulong, c.c_int]
    x11.XGetPixel.restype = c.c_ulong
    x11.XGetPixel.argtypes = [c.c_void_p, c.c_int, c.c_int]
    x11.XDestroyImage.argtypes = [c.c_void_p]
    x11.XCloseDisplay.argtypes = [c.c_void_p]
    display = x11.XOpenDisplay(None)
    assert display
    actual = []
    try:
        for _ in range(190):
            if child.poll() is not None:
                break
            result = subprocess.run(["xdotool", "search", "--onlyvisible", "--pid", str(child.pid)], capture_output=True, text=True)
            if result.stdout:
                window = int(result.stdout.split()[0])
                root = c.c_ulong()
                x0, y0 = c.c_int(), c.c_int()
                width, height, border, depth = [c.c_uint() for _ in range(4)]
                sized = x11.XGetGeometry(display, window, c.byref(root), c.byref(x0), c.byref(y0),
                                         c.byref(width), c.byref(height), c.byref(border), c.byref(depth))
                if not sized or (width.value,height.value) != (128, 96):
                    time.sleep(0.03)
                    continue
                image = x11.XGetImage(display, window, 0, 0, 128, 96, c.c_ulong(-1).value, 2)
                if image:
                    actual = [x11.XGetPixel(image, x, y) & 0xffffff for x,y in [(24, 11), (77, 11), (24, 44), (77, 44)]]
                    x11.XDestroyImage(image)
                    if actual == expected:
                        print("PASS visible RTMP pixels:", " ".join(f"{value:06x}" for value in actual), flush=True)
                        return
            time.sleep(0.03)
    finally:
        x11.XCloseDisplay(display)
    raise AssertionError(f"Expected {expected}, saw {actual}")


def run_session(args, context=None, anchor=None, hostname="127.0.0.1", reject=False):
    with socket.socket() as listener, tempfile.TemporaryDirectory(prefix="openfl-rtmp-") as directory:
        listener.bind(("127.0.0.1", 0))
        listener.listen(1)
        listener.settimeout(10)
        scheme = "rtmps" if context else "rtmp"
        uri = f"{scheme}://{hostname}:{listener.getsockname()[1]}/live"
        environment = os.environ.copy()
        capture = Path(environment.get("SDL_AUDIO_DISK_OUTPUT_FILE", str(Path(directory) / "mixed.f32le")))
        if args.media:
            environment.update(SDL_AUDIO_DRIVER="disk", SDL_AUDIO_DISK_OUTPUT_FILE=str(capture),
                               SDL_AUDIO_FORMAT="F32LE", SDL_AUDIO_CHANNELS="2", SDL_AUDIO_FREQUENCY="44100")
        options = [str(anchor) if anchor else "-", "reject" if reject else "accept"] if context else []
        child = subprocess.Popen([*args.command, uri, *options], env=environment)
        try:
            peer, _ = listener.accept()
            with peer:
                peer.settimeout(10)
                if context:
                    try:
                        secure_peer = context.wrap_socket(peer, server_side=True)
                    except ssl.SSLError as error:
                        assert reject, error
                        print(f"PASS TLS rejection for {hostname}: {error.reason}", flush=True)
                    else:
                        with secure_peer:
                            assert not reject, "An invalid certificate completed the TLS handshake"
                            print(f"PASS authenticated {secure_peer.version()}", flush=True)
                            serve(secure_peer, args.media, child, uri)
                else:
                    serve(peer, args.media, child, uri)
            assert child.wait(timeout=6) == 0
            if args.media:
                frames = list(struct.iter_unpack("<ff", capture.read_bytes()))
                active = [index for index, frame in enumerate(frames) if frame != (0, 0)]
                assert len(active) == 2048 and active[-1] - active[0] == 2047
                assert all(frames[index] == (0.5, -0.25) for index in active)
                print("PASS 2048 contiguous streamed PCM frames")
        finally:
            if child.poll() is None:
                child.terminate()
                child.wait(timeout=6)


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--media", action="store_true")
    mode.add_argument("--tls", action="store_true")
    parser.add_argument("command", nargs="+")
    args = parser.parse_args()
    if args.tls:
        with tempfile.TemporaryDirectory(prefix="openfl-rtmps-") as directory:
            certificate = Path(directory) / "localhost.pem"
            key = Path(directory) / "localhost.key"
            subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                            "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost",
                            "-keyout", str(key), "-out", str(certificate)], check=True, capture_output=True)
            context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            context.load_cert_chain(certificate, key)
            run_session(args, context, certificate, "localhost")
            run_session(args, context, hostname="localhost", reject=True)
            run_session(args, context, certificate, reject=True)
    else:
        run_session(args)
    print("PASS independent RTMP wire checks")


if __name__ == "__main__":
    main()
