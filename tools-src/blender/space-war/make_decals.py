"""座艙／機庫標籤圖集：1024×1024，4 欄×16 列，每格 256×64，白字透明底。python make_decals.py 輸出.png"""
import sys
from PIL import Image, ImageDraw, ImageFont
import glob
def font(sz, bold=True):
    c = glob.glob('/usr/share/fonts/**/DejaVuSansMono-Bold.ttf', recursive=True) + glob.glob('/usr/share/fonts/**/*Bold*.ttf', recursive=True) + glob.glob('/usr/share/fonts/**/*.ttf', recursive=True)
    return ImageFont.truetype(c[0], sz)
T = ['HSS-07', 'AEON DYN', 'CAT III', 'SEQ', 'ARM', 'SAFE', 'BUS A', 'BUS B', 'GEN', 'FUEL', 'O2', 'HYD', 'ECM', 'IFF', 'NAV', 'STB', 'GYRO', 'COOL', 'AUX', 'LMP', 'GAIN', 'TILT', 'RNG', 'SQL',
     'ENGINE BUS', 'LIFE SUPPORT', 'POWER DIST', 'THRUST TRIM', 'COMMS', 'WEAPON SAFE', 'SHIELD GRID', 'MASTER ARM', 'CANOPY LOCK ▸', '◂ CANOPY LOCK', 'NO STEP', 'CAUTION HOT', 'IGNITION', 'AVIONICS', 'EMER PWR', 'FIRE EXT', 'PULL · EJECT', 'RESCUE', 'KEEP CLEAR', 'HIGH VOLTAGE',
     'LAUNCH RAIL 01', 'DECK 07', 'BAY 01', 'BAY 02', 'BAY 03', 'BLAST DOOR', 'HERTA STATION', 'LIFT 01', 'NO ENTRY', 'BRIDGE ACCESS', 'ARMORY', 'CREW ONLY']
im = Image.new('LA', (1024, 1024), (255, 0)); d = ImageDraw.Draw(im)
for i, t in enumerate(T):
    x, y = (i % 4) * 256, (i // 4) * 64; sz = 40
    while d.textlength(t, font=font(sz)) > 236: sz -= 2
    d.text((x + 128, y + 32), t, font=font(sz), fill=(255, 255), anchor='mm')
for k in range(8):   # 60～61：警示斜紋（兩格寬）；62：箭頭；63：編號框
    x0 = 0 + k * 64; d.polygon([(x0, 1023), (x0 + 32, 1023), (x0 + 64, 962), (x0 + 32, 962)], fill=(255, 255))
for k in range(3): x0 = 540 + k * 74; d.polygon([(x0, 968), (x0 + 26, 968), (x0 + 58, 992), (x0 + 26, 1016), (x0, 1016), (x0 + 32, 992)], fill=(255, 255))
d.rectangle((776, 966, 1016, 1018), outline=(255, 255), width=5); d.text((896, 992), '07', font=font(44), fill=(255, 255), anchor='mm')
im.save(sys.argv[1], optimize=True)
