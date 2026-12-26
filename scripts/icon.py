"""Draws the application icon: the joystick, soft keys and digits of a feature phone."""
import math, sys
import cairocffi as cairo

N = 1024
s = cairo.ImageSurface(cairo.FORMAT_RGB24, N, N)
c = cairo.Context(s)
g = cairo.LinearGradient(0, 0, 0, N)
g.add_color_stop_rgb(0, 0.36, 0.68, 0.75); g.add_color_stop_rgb(1, 0.13, 0.33, 0.42)
c.set_source(g); c.paint()

def rr(x, y, w, h, r):
    c.new_path()
    for cx, cy, a in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        c.arc(cx, cy, r, math.radians(a), math.radians(a + 90))
    c.close_path()

def key(x, y, w, h, r, a=1.0):
    rr(x, y + 10, w, h, r); c.set_source_rgba(0.04, 0.14, 0.19, 0.35 * a); c.fill()
    rr(x, y, w, h, r)
    k = cairo.LinearGradient(0, y, 0, y + h)
    k.add_color_stop_rgba(0, 1, 1, 1, a); k.add_color_stop_rgba(1, 0.86, 0.93, 0.95, a)
    c.set_source(k); c.fill()

# soft keys beside the joystick
key(140, 236, 140, 84, 42); key(744, 236, 140, 84, 42)
# ring
c.arc(512, 366, 206, 0, 2 * math.pi); c.set_source_rgba(0.04, 0.14, 0.19, 0.35); c.fill()
c.arc(512, 354, 206, 0, 2 * math.pi)
k = cairo.LinearGradient(0, 148, 0, 560); k.add_color_stop_rgb(0, 1, 1, 1); k.add_color_stop_rgb(1, 0.84, 0.92, 0.94)
c.set_source(k); c.fill()
c.set_source_rgb(0.16, 0.40, 0.49)
for i in range(4):
    c.save(); c.translate(512, 354); c.rotate(i * math.pi / 2)
    c.move_to(0, -172); c.line_to(32, -134); c.line_to(-32, -134); c.close_path(); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_width(12); c.stroke_preserve(); c.fill(); c.restore()
c.arc(512, 354, 92, 0, 2 * math.pi); c.set_source_rgb(0.98, 0.62, 0.24); c.fill()
# digits
for row in range(2):
    for col in range(3): key(166 + col * 240, 640 + row * 134, 212, 100, 40, 0.94)
s.write_to_png(sys.argv[1])
