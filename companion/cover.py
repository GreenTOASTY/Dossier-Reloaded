"""A still picture of the window while its content is rebuilt, so nobody watches the parts appear one after another
(owner 19.12.2026). Windows draws each part of a window on its own; only another window on top hides that. The picture
never leaves the memory of the graphics system and is gone a moment later."""
import ctypes
from ctypes import wintypes as W
import logging
import sys

log = logging.getLogger("cover")


class Native:
    """The few Windows calls needed, with their types."""

    def __init__(self):
        handle, number, unsigned = ctypes.c_void_p, ctypes.c_int, ctypes.c_uint
        user, gdi, dwm = ctypes.WinDLL("user32"), ctypes.WinDLL("gdi32"), ctypes.WinDLL("dwmapi")
        for library, name, result, args in (
                (user, "GetDC", handle, [handle]), (user, "ReleaseDC", number, [handle, handle]),
                (user, "GetAncestor", handle, [handle, unsigned]), (user, "GetQueueStatus", W.DWORD, [unsigned]),
                (user, "CreateWindowExW", handle, [W.DWORD, W.LPCWSTR, W.LPCWSTR, W.DWORD, number, number, number, number,
                                                   handle, handle, handle, handle]),
                (user, "SendMessageW", handle, [handle, unsigned, handle, handle]),
                (user, "ShowWindow", number, [handle, number]), (user, "UpdateWindow", number, [handle]),
                (user, "DestroyWindow", number, [handle]),
                (gdi, "CreateCompatibleDC", handle, [handle]), (gdi, "CreateCompatibleBitmap", handle, [handle, number, number]),
                (gdi, "SelectObject", handle, [handle, handle]), (gdi, "DeleteObject", number, [handle]),
                (gdi, "DeleteDC", number, [handle]),
                (gdi, "BitBlt", number, [handle, number, number, number, number, handle, number, number, W.DWORD]),
                (dwm, "DwmSetWindowAttribute", number, [handle, W.DWORD, handle, W.DWORD]), (dwm, "DwmFlush", number, [])):
            call = getattr(library, name)
            call.restype, call.argtypes = result, args
            setattr(self, name, call)

    def picture(self, x, y, width, height):
        screen = self.GetDC(None)
        memory = self.CreateCompatibleDC(screen)
        bitmap = self.CreateCompatibleBitmap(screen, width, height)
        before = self.SelectObject(memory, bitmap)
        ok = self.BitBlt(memory, 0, 0, width, height, screen, x, y, 0x00CC0020)     # SRCCOPY
        self.SelectObject(memory, before)
        self.DeleteDC(memory)
        self.ReleaseDC(None, screen)
        if not ok:
            self.DeleteObject(bitmap)
            return None
        return bitmap

    def option(self, window, option, on):
        """13 cloak: not on the screen, but drawn as usual (transparency would make every resize slower).
        3: no fading when the window opens or closes."""
        return self.DwmSetWindowAttribute(window, option, ctypes.byref(ctypes.c_int(bool(on))), 4)


class Cover:
    """hold() before a rebuild; the cover goes by itself when the new content is drawn."""

    def __init__(self, root):
        self.root, self.window, self.bitmap, self.hidden, self.native, self.limit = root, None, None, False, None, None
        if sys.platform == "win32":
            try:
                self.native = Native()
            except (OSError, AttributeError):
                log.warning("no cover on this system", exc_info=True)

    def hold(self, whole=False):
        """whole: the window may change its size or style, so it is hidden together with its frame."""
        root, native = self.root, self.native
        if native is None or self.window or not root.winfo_viewable() or root.state() == "iconic":
            return
        x, y, width, height = root.winfo_rootx(), root.winfo_rooty(), root.winfo_width(), root.winfo_height()
        if whole:
            side, top = x - root.winfo_x(), y - root.winfo_y()
            x, y, width, height = x - side, y - top, width + 2 * side, height + top + side
        self.bitmap = native.picture(x, y, width, height)
        if not self.bitmap:
            return
        # a picture window without a frame that never takes the focus; owned by ours, so it stays directly above it. A
        # hidden window hides the ones it owns as well: then it stands alone and on top for the moment.
        owner = None if whole else native.GetAncestor(root.winfo_id(), 2)
        self.window = native.CreateWindowExW(0x08000080 | (0x8 if whole else 0), "STATIC", None, 0x8000000E,
                                             x, y, width, height, owner, None, None, None)
        if not self.window:
            self.drop()
            return
        native.option(self.window, 3, True)
        native.SendMessageW(self.window, 0x0172, 0, self.bitmap)      # STM_SETIMAGE
        native.ShowWindow(self.window, 8)                             # without activating it
        native.UpdateWindow(self.window)
        native.DwmFlush()
        if whole:
            self.hide(True)
        self.reveal()

    def reveal(self):
        """Shows the window once it is complete; the second timer makes sure that it never stays hidden."""
        self.limit = self.root.after(1500, self.release)
        self.settle(self.release)

    def hide(self, on):
        """Also after a change of the window style: Tk then makes a new window behind the scenes."""
        if self.native and (on or self.hidden):
            self.native.option(self.native.GetAncestor(self.root.winfo_id(), 2), 13, on)
        self.hidden = on

    def painting(self):
        return bool(self.native and self.native.GetQueueStatus(0x20) >> 16 & 0x20)      # QS_PAINT

    def settle(self, done, quiet=0, left=100):
        """Calls done when nothing has been left to draw for a few rounds (a text that wraps moves everything below, so
        one round causes the next)."""
        if self.painting():
            quiet = 0
        if quiet >= 2 or left <= 0:
            done()
        else:
            self.root.after(5, lambda: self.root.after_idle(self.settle, done, quiet + 1, left - 1))

    def release(self):
        if self.limit is None:
            return
        self.root.after_cancel(self.limit)
        self.limit = None
        self.hide(False)
        self.root.after(30, self.drop)      # the screen shows the finished window one picture later

    def drop(self):
        self.hide(False)
        window, self.window = self.window, None
        bitmap, self.bitmap = self.bitmap, None
        if window:
            self.native.DestroyWindow(window)
        if bitmap:
            self.native.DeleteObject(bitmap)
