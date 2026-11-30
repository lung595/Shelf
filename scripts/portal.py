#!/usr/bin/env python3
# Hands files to the document portal for a drag into a Flatpak app: prints the transfer key,
# then stays alive 60 s, since the portal drops the key when its sender leaves. Silent on
# failure, so no path reaches the journal. Run by ShelfDaemon.qml (hand()).
# Usage: python3 -I portal.py FILE...
try:
    import os, sys, gi
    gi.require_version('Gio', '2.0')
    from gi.repository import Gio, GLib
    N, P, I = 'org.freedesktop.portal.Documents', '/org/freedesktop/portal/documents', 'org.freedesktop.portal.FileTransfer'
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    opts = {'writable': GLib.Variant('b', False), 'autostop': GLib.Variant('b', False)}
    key = bus.call_sync(N, P, I, 'StartTransfer', GLib.Variant('(a{sv})', (opts,)), GLib.VariantType('(s)'), 0, 2000, None).unpack()[0]
    fds = Gio.UnixFDList()
    for path in sys.argv[1:]:
        fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC)
        fds.append(fd)
        os.close(fd)
    bus.call_with_unix_fd_list_sync(N, P, I, 'AddFiles', GLib.Variant('(saha{sv})', (key, list(range(len(sys.argv) - 1)), {})), None, 0, 2000, fds, None)
    print(key, flush=True)
    loop = GLib.MainLoop()
    GLib.timeout_add_seconds(60, loop.quit)
    loop.run()
except Exception:
    pass
