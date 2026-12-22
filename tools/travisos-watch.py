#!/usr/bin/env python3
"""Debug recorder for one test session: screenshot + health line every 10 s.
Stays on this machine (~/.cache/travisos-watch). Stops after 30 minutes.
Screenshots are skipped while a sign-in or payment page is open."""
import ctypes, glob, hashlib, os, re, struct, subprocess, sys, time, zlib

OUT = os.path.expanduser('~/.cache/travisos-watch')
os.makedirs(OUT, mode=0o700, exist_ok=True)
MINUTES = int(sys.argv[1]) if len(sys.argv) > 1 else 30
PRIVATE = re.compile(r'sign.?in|log.?in|password|account|verify|payment|billing|checkout|microsoft', re.I)
os.environ['DISPLAY'] = ':0'
os.environ['XAUTHORITY'] = os.path.expanduser('~/.Xauthority')
X = ctypes.CDLL('libX11.so.6')


class XImage(ctypes.Structure):
    _fields_ = [('width', ctypes.c_int), ('height', ctypes.c_int), ('xoffset', ctypes.c_int),
                ('format', ctypes.c_int), ('data', ctypes.c_void_p), ('byte_order', ctypes.c_int),
                ('bitmap_unit', ctypes.c_int), ('bitmap_bit_order', ctypes.c_int),
                ('bitmap_pad', ctypes.c_int), ('depth', ctypes.c_int), ('bytes_per_line', ctypes.c_int)]


X.XOpenDisplay.restype = ctypes.c_void_p
X.XDefaultRootWindow.restype = ctypes.c_ulong
X.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X.XDisplayWidth.argtypes = X.XDisplayHeight.argtypes = [ctypes.c_void_p, ctypes.c_int]
X.XGetImage.restype = ctypes.POINTER(XImage)
X.XGetImage.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int, ctypes.c_uint,
                        ctypes.c_uint, ctypes.c_ulong, ctypes.c_int]
X.XCloseDisplay.argtypes = [ctypes.c_void_p]
X.XFree.argtypes = [ctypes.c_void_p]


def sh(cmd):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=5).stdout.strip()
    except subprocess.TimeoutExpired:
        return ''


def title():
    win = re.search(r'0x[0-9a-f]+', sh('xprop -root _NET_ACTIVE_WINDOW') or '')
    if not win:
        return ''
    m = re.search(r'= "(.*)"', sh(f'xprop -id {win.group(0)} _NET_WM_NAME WM_NAME'))
    return m.group(1) if m else ''


def shot(path, last):
    d = X.XOpenDisplay(None)
    if not d:
        return last, 'no screen'
    try:
        w, h = X.XDisplayWidth(d, 0), X.XDisplayHeight(d, 0)
        img = X.XGetImage(d, X.XDefaultRootWindow(d), 0, 0, w, h, 0xffffffff, 2)
        if not img:
            return last, 'capture failed'
        bpl = img.contents.bytes_per_line
        raw = ctypes.string_at(img.contents.data, bpl * h)
        libc.free(img.contents.data)
        X.XFree(img)
    finally:
        X.XCloseDisplay(d)
    dig = hashlib.md5(raw).hexdigest()
    if dig == last:
        return last, 'same'
    rgb = bytearray(w * h * 3)
    rgb[0::3], rgb[1::3], rgb[2::3] = raw[2::4], raw[1::4], raw[0::4]
    rows = b''.join(b'\0' + rgb[y * w * 3:(y + 1) * w * 3] for y in range(h))

    def chunk(t, b):
        return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b))
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(rows, 1)) + chunk(b'IEND', b''))
    return dig, os.path.basename(path)


libc = ctypes.CDLL('libc.so.6')
libc.free.argtypes = [ctypes.c_void_p]


def cpu():
    v = [int(x) for x in open('/proc/stat').readline().split()[1:9]]
    return sum(v), v[3] + v[4]


def rd(pattern):
    vals = []
    for p in glob.glob(pattern):
        try:
            vals.append(int(open(p).read()))
        except (OSError, ValueError):
            pass
    return max(vals) if vals else 0


log = open(f'{OUT}/log.txt', 'a', buffering=1)
log.write(f'== start {time.ctime()}\n')
end, last, prev = time.time() + MINUTES * 60, '', cpu()
while time.time() < end and not os.path.exists(f'{OUT}/stop'):
    t0 = time.time()
    name = title()
    if PRIVATE.search(name):
        pic = 'skipped (private page)'
        name = '(sign-in or account page)'
    else:
        last, pic = shot(f'{OUT}/{time.strftime("%H%M%S")}.png', last)
    now = cpu()
    use = 100 - 100 * (now[1] - prev[1]) // max(1, now[0] - prev[0])
    prev = now
    avail = int(re.search(r'MemAvailable:\s+(\d+)', open('/proc/meminfo').read()).group(1)) // 1024
    mice = sh("grep -cE '^N: Name=.*(Mouse|X68HE Keyboard)' /proc/bus/input/devices")
    top = sh("ps -eo comm --sort=-pcpu | sed -n 2p")
    log.write(f'{time.strftime("%H:%M:%S")} cpu={use}% core={rd("/sys/class/hwmon/hwmon*/temp[23]_input")//1000} '
              f'gpu={rd("/sys/bus/pci/devices/0000:02:00.0/hwmon/hwmon*/temp1_input")//1000} '
              f'fan={rd("/sys/devices/platform/applesmc.768/fan1_input")} free={avail}M ext_inputs={mice} top={top} '
              f'win="{name[:60]}" pic={pic}\n')
    time.sleep(max(1, 10 - (time.time() - t0)))
log.write(f'== stop {time.ctime()}\n')
