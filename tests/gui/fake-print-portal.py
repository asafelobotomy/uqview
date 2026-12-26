#!/usr/bin/env python3
# A stand-in for the desktop's print window (org.freedesktop.portal.Print) on a test bus: it
# answers PreparePrint at once with the choice in ANSWER (JSON: width, height in mm, orientation,
# pages such as "0-1", cancel), and writes what Print is given to OUT/<title>.pdf.
#
#   fake-print-portal.py OUT ANSWER.json
import json
import os
import sys

from gi.repository import Gio, GLib

OUT, ANSWER = sys.argv[1], sys.argv[2]
XML = """<node><interface name="org.freedesktop.portal.Print">
<method name="PreparePrint"><arg type="s" direction="in"/><arg type="s" direction="in"/>
<arg type="a{sv}" direction="in"/><arg type="a{sv}" direction="in"/><arg type="a{sv}" direction="in"/>
<arg type="o" direction="out"/></method>
<method name="Print"><arg type="s" direction="in"/><arg type="s" direction="in"/>
<arg type="h" direction="in"/><arg type="a{sv}" direction="in"/><arg type="o" direction="out"/></method>
</interface></node>"""
TOKEN = 4711


def answer(conn, sender, handle, code, results):
    conn.emit_signal(sender, handle, "org.freedesktop.portal.Request", "Response",
                     GLib.Variant("(ua{sv})", (code, results)))
    return False


def call(conn, sender, _path, _iface, method, params, invocation):
    options = params.unpack()[-1]
    handle = "/org/freedesktop/portal/desktop/request/%s/%s" % (
        sender[1:].replace(".", "_"), options.get("handle_token", "t"))
    if method == "PreparePrint":
        with open(ANSWER) as f:
            a = json.load(f)
        settings = {"orientation": GLib.Variant("s", a.get("orientation", "portrait"))}
        if a.get("pages"):
            settings["print-pages"] = GLib.Variant("s", "ranges")
            settings["page-ranges"] = GLib.Variant("s", a["pages"])
        setup = {"Width": GLib.Variant("d", a.get("width", 210.0)), "Height": GLib.Variant("d", a.get("height", 297.0)),
                 "Orientation": GLib.Variant("s", a.get("orientation", "portrait")),
                 "MarginTop": GLib.Variant("d", 10.0), "MarginBottom": GLib.Variant("d", 10.0),
                 "MarginLeft": GLib.Variant("d", 10.0), "MarginRight": GLib.Variant("d", 10.0)}
        results = {"settings": GLib.Variant("a{sv}", settings), "page-setup": GLib.Variant("a{sv}", setup),
                   "token": GLib.Variant("u", TOKEN)}
        invocation.return_value(GLib.Variant("(o)", (handle,)))
        GLib.timeout_add(200, answer, conn, sender, handle, 1 if a.get("cancel") else 0, {} if a.get("cancel") else results)
        return
    title, fd_index = params.unpack()[1], params.unpack()[2]
    fd = invocation.get_message().get_unix_fd_list().get(fd_index)
    with os.fdopen(fd, "rb") as src:
        data = src.read()
    ok = options.get("token") == TOKEN
    with open(os.path.join(OUT, title + ".pdf"), "wb") as dst:
        dst.write(data)
    invocation.return_value(GLib.Variant("(o)", (handle,)))
    GLib.timeout_add(100, answer, conn, sender, handle, 0 if ok else 2, {})


def on_bus(conn, _name):
    conn.register_object("/org/freedesktop/portal/desktop", Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], call)


Gio.bus_own_name(Gio.BusType.SESSION, "org.freedesktop.portal.Desktop", Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
GLib.MainLoop().run()
