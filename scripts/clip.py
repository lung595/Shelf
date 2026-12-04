#!/usr/bin/env python3
# Owns the clipboard for copied files: one selection that offers the file list, the plain path
# and, for one picture, its real bytes, each under its own type. wl-copy and DMS's copyFile
# serve one payload under every type, which is why a copied video once claimed to be a JPEG.
# Speaks the data-control protocol over the Wayland socket itself: no dependency but python3
# (gi, when there, adds the PNG twin of a picture and the document portal's key for Flatpak apps).
# Forks once the selection is taken: the parent exits 0, the child serves until another copy
# replaces it. Silent, so no path reaches the journal. Run by run/Files.qml (copy()).
# Usage: python3 -I clip.py < job.json   (the job is core/Clip.js's job())
# Exit codes: 0 taken, 2 bad job, 3 no Wayland or no data-control, 5 no file left.
import json, os, socket, struct, sys, threading

# Past these a picture gets no PNG twin: converting it would take seconds and its memory
MAX_PIXELS = 32 * 1000 * 1000
MAX_BYTES = 64 * 1024 * 1024
# The portal takes one open file per path: past this the open-file limit is near
MAX_PORTAL = 64


# A picture's true type from its first bytes, whatever its extension says; "" for anything else
def sniff(head):
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if head.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if head[:6] in (b"GIF87a", b"GIF89a"):
        return "image/gif"
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return "image/webp"
    if head[:2] == b"BM" and head[6:10] == b"\0\0\0\0":
        return "image/bmp"
    return ""


# The picture's offers: its bytes under its true type, and image/png converted on the first ask.
# The file stays open, so a picture deleted after the copy still pastes. Nothing is offered that
# cannot be served: a video named .jpg, a folder or an unreadable file gives no offer at all.
def picture(path):
    fd = -1
    try:
        # NONBLOCK: a pipe named like a picture must not hang the copy
        fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC | os.O_NONBLOCK)
        head = os.pread(fd, 16, 0)
        size = os.fstat(fd).st_size
    except OSError:
        # A folder named like a picture opens and then refuses the read
        if fd >= 0:
            os.close(fd)
        return []
    real = sniff(head)
    offers = [{"types": [real], "fd": fd}] if real else []
    if real != "image/png" and size <= MAX_BYTES:
        try:
            import gi
            gi.require_version("GdkPixbuf", "2.0")
            from gi.repository import GdkPixbuf
            # Through /proc: the open file, even once its name is gone
            via = "/proc/self/fd/%d" % fd
            known, width, height = GdkPixbuf.Pixbuf.get_file_info(via)
            if known and 0 < width * height <= MAX_PIXELS:
                offers.append({"types": ["image/png"], "png": via, "lock": threading.Lock()})
        except Exception:
            pass
    if not offers:
        os.close(fd)
    return offers


# The document portal's key, which lets a sandboxed (Flatpak) app open the files; None without
# the portal. The key lives as long as this process, which is as long as the selection.
def transfer(paths):
    try:
        import gi
        gi.require_version("Gio", "2.0")
        from gi.repository import Gio, GLib
        N, P, I = "org.freedesktop.portal.Documents", "/org/freedesktop/portal/documents", "org.freedesktop.portal.FileTransfer"
        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        opts = {"writable": GLib.Variant("b", False), "autostop": GLib.Variant("b", False)}
        key = bus.call_sync(N, P, I, "StartTransfer", GLib.Variant("(a{sv})", (opts,)), GLib.VariantType("(s)"), 0, 2000, None).unpack()[0]
        fds = Gio.UnixFDList()
        for path in paths:
            fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC)
            fds.append(fd)
            os.close(fd)
        bus.call_with_unix_fd_list_sync(N, P, I, "AddFiles", GLib.Variant("(saha{sv})", (key, list(range(len(paths))), {})), None, 0, 2000, fds, None)
        # The connection is the key's owner: it must not be collected
        return key, bus
    except Exception:
        return None, None


# One reader's ask, on its own thread: the text, the open file's bytes, or the PNG twin
def serve(offer, fd):
    try:
        with os.fdopen(fd, "wb") as out:
            if "text" in offer:
                out.write(offer["text"].encode())
            elif "fd" in offer:
                at = 0
                # pread: two readers at once never share an offset
                while chunk := os.pread(offer["fd"], 1 << 20, at):
                    out.write(chunk)
                    at += len(chunk)
            else:
                with offer["lock"]:
                    if "bytes" not in offer:
                        from gi.repository import GdkPixbuf
                        # Turned as its EXIF says: PNG has no such tag, a phone's photo would paste sideways
                        offer["bytes"] = GdkPixbuf.Pixbuf.new_from_file(offer["png"]).apply_embedded_orientation().save_to_bufferv("png", [], [])[1]
                out.write(offer["bytes"])
    except Exception:
        # A reader that left early, a picture that would not convert: nothing to say
        pass


def own(job, ready):
    paths = [p for p in job.get("paths", []) if isinstance(p, str)]
    there = [p for p in paths if os.path.lexists(p)]
    if paths and not there:
        return 5
    offers = [o for o in job["offers"] if o.get("types") and isinstance(o.get("text"), str)]
    if job.get("image"):
        offers += picture(job["image"])
    key, bus = transfer(there) if 0 < len(there) <= MAX_PORTAL else (None, None)
    if key:
        offers.append({"types": ["application/vnd.portal.filetransfer"], "text": key})
    if not offers:
        return 2

    primary = job.get("primary") is True
    name = os.environ.get("WAYLAND_DISPLAY", "wayland-0")
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        sock.connect(name if name.startswith("/") else os.path.join(os.environ["XDG_RUNTIME_DIR"], name))
    except (OSError, KeyError):
        return 3
    buf, fds = bytearray(), []

    def send(obj, op, *args):
        body = b""
        for a in args:
            if isinstance(a, int):
                body += struct.pack("=I", a)
            else:
                s = a.encode() + b"\0"
                body += struct.pack("=I", len(s)) + s + b"\0" * (-len(s) % 4)
        sock.sendall(struct.pack("=IHH", obj, op, 8 + len(body)) + body)

    # Every message the compositor sends: (object, opcode, body); ends when it closes the socket
    def events():
        while True:
            while len(buf) >= 8:
                obj, op, size = struct.unpack_from("=IHH", buf)
                if len(buf) < size:
                    break
                body = bytes(buf[8:size])
                del buf[:size]
                yield obj, op, body
            try:
                data, anc, _, _ = sock.recvmsg(4096, socket.CMSG_SPACE(16 * 4))
            except OSError:
                return
            if not data:
                return
            for level, kind, raw in anc:
                if level == socket.SOL_SOCKET and kind == socket.SCM_RIGHTS:
                    fds.extend(struct.unpack("=%di" % (len(raw) // 4), raw))
            buf.extend(data)

    def string(body, at=0):
        n = struct.unpack_from("=I", body, at)[0]
        return body[at + 4:at + 4 + n - 1].decode(), at + 4 + n + (-n % 4)

    REG, CB, SEAT, MGR, SRC, DEV, TAKEN = 2, 3, 4, 5, 6, 7, 8
    send(1, 1, REG)   # wl_display.get_registry
    send(1, 0, CB)    # wl_display.sync
    found = {}
    stream = events()
    for obj, op, body in stream:
        if obj == REG and op == 0:
            gid = struct.unpack_from("=I", body)[0]
            iface, at = string(body, 4)
            found.setdefault(iface, (gid, struct.unpack_from("=I", body, at)[0]))
        elif obj == CB:
            break
    # The standard protocol, else wlroots' older one: the same requests in the same order
    mgr = next((i for i in ("ext_data_control_manager_v1", "zwlr_data_control_manager_v1") if i in found), None)
    old = mgr is not None and mgr.startswith("zwlr")
    if not mgr or "wl_seat" not in found or (primary and old and found[mgr][1] < 2):
        return 3
    send(REG, 0, found["wl_seat"][0], "wl_seat", 1, SEAT)
    send(REG, 0, found[mgr][0], mgr, min(found[mgr][1], 2 if old else 1), MGR)
    send(MGR, 0, SRC)         # create_data_source
    send(MGR, 1, DEV, SEAT)   # get_data_device
    for offer in offers:
        for mime in offer["types"]:
            send(SRC, 0, mime)
    send(DEV, 2 if primary else 0, SRC)   # set_primary_selection, set_selection
    send(1, 0, TAKEN)

    readers = []
    for obj, op, body in stream:
        if obj == TAKEN:
            ready(0)
        elif obj == SRC and op == 0 and fds:
            # send: a reader asks for one type, on the pipe that comes with the message
            mime, _ = string(body)
            fd = fds.pop(0)
            offer = next((o for o in offers if mime in o["types"]), None)
            if offer:
                readers.append(threading.Thread(target=serve, args=(offer, fd), daemon=True))
                readers[-1].start()
            else:
                os.close(fd)
        elif obj == SRC and op == 1:
            break   # cancelled: another copy took the selection
        elif obj == DEV and op == 0:
            # Each selection made meanwhile is announced as a new offer: let it go at once
            send(struct.unpack_from("=I", body)[0], 1)
        elif obj == 1 and op == 0:
            return 3   # a protocol error
    # A paste still running ends first, but a reader that stalls never keeps this alive
    for reader in readers:
        reader.join(30)
    return 0


def main():
    try:
        job = json.load(sys.stdin)
        if not isinstance(job, dict) or not isinstance(job.get("offers"), list):
            return 2
    except Exception:
        return 2
    # The child does all of it, D-Bus and Wayland: neither connection survives a fork. The
    # parent only waits for its word, one byte: the exit code.
    back, word = os.pipe()
    if os.fork() > 0:
        os.close(word)
        said = os.read(back, 1)
        return said[0] if said else 3
    os.close(back)
    os.setsid()
    null = os.open(os.devnull, os.O_RDWR)
    for std in (0, 1, 2):
        os.dup2(null, std)
    told = []

    def ready(code):
        if not told:
            told.append(code)
            os.write(word, bytes([code]))
            os.close(word)

    try:
        ready(own(job, ready))
    except Exception:
        ready(3)
    os._exit(0)


if __name__ == "__main__":
    sys.exit(main())
