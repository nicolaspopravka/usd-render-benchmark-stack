"""Query Xvfb for GLX independently of Qt and usdrecord."""
import ctypes as c

x11 = c.CDLL("libX11.so.6")
x11.XOpenDisplay.restype = c.c_void_p
display = c.c_void_p(x11.XOpenDisplay(None))
if not display:
    raise SystemExit("Cannot open X display")
gl = c.CDLL("libGL.so.1")
major, minor = c.c_int(), c.c_int()
if not gl.glXQueryVersion(display, c.byref(major), c.byref(minor)):
    raise SystemExit("GLX unavailable")
print("GLX", major.value, minor.value)
x11.XCloseDisplay(display)
