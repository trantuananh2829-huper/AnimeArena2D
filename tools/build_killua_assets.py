"""Bake Killua's Chimera Ant outfit. Run: python tools/build_killua_assets.py

Original pixel clusters and poses; no source textures, fonts or randomness.
The standing pose is run frame zero. The engine's 'kick' slot is an open palm.
"""
from math import hypot
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / 'assets' / 'sprites' / 'killua'
MOVES = {'run': 6, 'dash': 2, 'attack_hook1': 3, 'attack_hook2': 3,
         'attack_straight': 3, 'attack_kick': 4}
# Forward vector on the floor; project depth at half height onto the sprite.
DIRECTIONS = ((0, 1), (.707, .707), (1, 0), (.707, -.707), (0, -1),
              (-.707, -.707), (-1, 0), (-.707, .707))
INK = '#23223e'
HAIR, SILVER, ICE, WHITE = '#737ca8', '#abb9da', '#d7e4f4', '#fbfcff'
SKIN_D, SKIN, LIGHT = '#b77877', '#efad96', '#ffdac1'
SHIRT_D, SHIRT, LINEN = '#8d95b8', '#cedbea', '#f4f9fa'
DENIM_D, DENIM, BLUE = '#303760', '#414f94', '#617dc5'
BOOT, LEATHER, SOLE = '#43335d', '#786293', '#afa6c5'
EYE, IRIS = '#24428b', '#48a8fa'


def outlined(image):
    alpha = image.getchannel('A').filter(ImageFilter.MaxFilter(3))
    result = Image.new('RGBA', image.size, INK)
    result.putalpha(alpha)
    result.alpha_composite(image)
    return result


def head(view):
    """Five separately faced ink silhouettes, mirrored only for westward gaze."""
    im = Image.new('RGBA', (27, 24))
    d = ImageDraw.Draw(im)
    p = d.polygon
    # The cap is deliberately wide at the temples, with broken, swept tufts.
    p([(1,11),(5,10),(2,5),(8,7),(7,2),(11,5),(14,1),(15,4),(20,1),
       (19,5),(24,3),(22,8),(26,7),(23,12),(25,13),(21,15),(22,18),
       (18,18),(16,21),(10,20),(7,21),(6,17),(3,18),(4,14)], HAIR)
    face = [(6,11),(17,8),(21,11),(21,16),(18,20),(14,22),(9,20),(7,17)]
    if view in (1, 2):
        face = [(8,11),(21,9),(22,12),(22,14),(24,16),(22,17),(21,20),
                (17,22),(12,21),(9,18)]
    if view < 3:
        p(face, SKIN_D)
        p([(x+1 if x < 12 else x, y-1 if y >= 18 else y) for x,y in face], LIGHT)
        if view < 2:
            for x,y in ([(8,15),(16,15)] if not view else [(12,15),(19,14)]):
                d.line((x,y-1,x+3,y), fill=INK)
                d.line((x,y,x+3,y), fill=WHITE)
                d.line((x+2,y,x+2,y+2), fill=EYE)
                d.point((x+2,y+2), fill=IRIS)
        else:
            d.line((17,14,21,13), fill=INK)
            d.line((19,15,21,14), fill=WHITE)
            d.line((20,14,20,16), fill=EYE)
            d.point((20,16), fill=IRIS)
        x = (14,18,20)[view]
        d.line((x,19,x+1,19), fill=SKIN_D)
    # Large interlocking locks, not a radial ring of spikes.
    fringe = [ [(22,12),(19,14),(20,10),(15,15),(15,11),(11,16),(11,12),
                (7,15),(6,18),(5,14)],
               [(24,10),(21,13),(21,9),(17,14),(17,11),(12,16),(12,12),
                (8,17),(7,19),(5,14)],
               [(24,10),(21,13),(20,10),(16,15),(15,11),(10,17),(10,13),
                (6,19),(4,16)],
               [(23,12),(20,16),(20,12),(16,19),(15,15),(11,21),(10,17),
                (6,19),(5,15)],
               [(23,13),(21,17),(20,14),(17,20),(16,17),(12,22),(11,18),
                (7,21),(6,17),(4,17)] ][view]
    crown = [(2,11),(7,10),(3,6),(9,8),(8,3),(12,6),(14,2),(15,6),
             (19,2),(18,7),(23,4),(21,9),(25,8)]
    p(crown+fringe, SILVER)
    p(crown+[(21,11),(19,10),(16,13),(17,9),(12,13),(13,9),(8,13),
             (9,10),(5,12)], ICE)
    p([(4,6),(10,9),(9,4),(12,7),(14,3),(15,7),(19,3),(17,9),
       (21,7),(18,10),(14,10),(11,12),(12,9),(8,10)], WHITE)
    if view in (1,2,3):
        p([(8,15),(10,14),(11,15),(10,18),(9,18)], SKIN)
        d.point((9,16), fill=SKIN_D)
    return im


def segment(d, a, b, wa, wb, color):
    x, y = a
    dx, dy = b[0]-x, b[1]-y
    length = hypot(dx, dy) or 1
    nx, ny = -dy / length, dx / length
    d.polygon([(round(px+nx*w), round(py+ny*w)) for (px,py),w in
               ((a,wa),(b,wb),(b,-wb),(a,-wa))], fill=color)


def frame(move, i, row):
    fx, fy = DIRECTIONS[row]
    view = min(row, 8-row)
    im = Image.new('RGBA', (64, 64))
    d = ImageDraw.Draw(im)

    def point(side, forward, height):
        return (round(31.5 + side*fy + forward*fx),
                round(56 + .38*(forward*fy-side*fx) - height))

    # Each pair is ankle reach / heel lift; passing and contact are not mirrors.
    if move == 'run':
        lead, trail = [((2,0),(-2,0)), ((8,1),(-7,4)), ((2,0),(-5,8)),
                       ((-4,2),(4,0)), ((-8,4),(8,1)), ((-5,8),(2,0))][i]
        lean = (1,3,4,2,3,4)[i]
        drop = (0,1,-1,0,1,-1)[i]
    elif move == 'dash':
        lead, trail = [((5,2),(-9,1)), ((9,1),(-13,6))][i]
        lean, drop = [(7,8),(10,5)][i]
    else:
        lead, trail = (3,0), (-4,0)
        if move == 'attack_hook2':
            lead, trail = trail, lead
        lean = (-2,5,2,0)[i]
        drop = (3,1,0,1)[i]
        if move == 'attack_kick':
            lean, drop = [(-3,5),(3,3),(7,1),(1,2)][i]
    feet = {-1: lead, 1: trail}
    hips = point(0, 0, 16-drop*.6)
    shoulders = point(0, lean, 29-drop)
    hx, hy = point(0, lean*1.25, 32-drop)
    # Sort by camera depth instead of flipping the attacking hand on western rows.
    order = sorted(feet, key=lambda s: feet[s][0]*fy-s*fx*5)
    for s in order:
        stride, lift = feet[s]
        hip = point(s*3, 0, 16-drop*.6)
        knee = point(s*4, 2+stride*.75+lift*.42, 9+lift*.7-drop*.25)
        ankle = point(s*4, stride, 2+lift)
        toe = point(s*4, stride+2.5, lift)
        segment(d, knee, ankle, 2.4, 1.5, SKIN_D)
        segment(d, (knee[0],knee[1]-1), ankle, 1.4, .6, LIGHT)
        segment(d, hip, knee, 3.3, 3.1, DENIM_D)
        segment(d, hip, (knee[0],knee[1]-2), 2.6, 2.5, DENIM)
        d.line((hip[0]-1, hip[1], knee[0]-1,knee[1]-3), fill=BLUE)
        ax,ay = ankle
        tx,ty = toe
        d.polygon([(ax-2,ay-3),(ax+1,ay-3),(ax+2,ay),(tx+2,ty),
                   (tx+2,ty+1),(tx-2,ty+1),(ax-2,ay+1)], fill=BOOT)
        d.line((ax-1,ay-2,ax+1,ay-2), fill=LEATHER)
        d.line((tx-1,ty+1,tx+1,ty+1), fill=SOLE)

    active_side = 1 if move in ('attack_hook2','attack_kick') else -1

    def arm(s):
        shoulder = point(s*4.4, lean, 28-drop)
        if move == 'run':
            stride, lift = feet[s]
            elbow = (s*6, lean-2-stride*.67, 22-drop+lift*.1)
            hand = (s*6.5, lean+1-stride, 23-drop+max(0,-stride)*.47)
        elif move == 'dash':
            elbow = (s*6, lean-7, 21-drop)
            hand = (s*7, lean-13-i*2, 23-drop+s*2)
        elif s != active_side:
            elbow, hand = (s*6,lean-2,21-drop), (s*5,lean+3,26-drop)
        else:
            # (outward elbow, reach, height, outward wrist, reach, height)
            keys = {
                'attack_hook1': [(8,-2,22,8,1,26),(10,6,28,2,14,29),(7,5,25,-1,8,28)],
                'attack_hook2': [(7,-3,19,6,-2,21),(9,5,22,3,12,32),(6,4,24,2,7,29)],
                'attack_straight': [(6,-4,24,5,0,27),(4,10,27,4,20,28),(5,4,25,5,10,27)],
                'attack_kick': [(7,-5,20,5,-2,23),(6,3,23,4,8,25),
                                (5,11,26,5,21,28),(6,2,22,5,6,25)]}
            e,r,z,w,t,h = keys[move][i]
            elbow, hand = (s*e,r,z-drop), (s*w,t,h-drop)
        el, end = point(*elbow), point(*hand)
        segment(d, shoulder, el, 2, 1.6, SKIN_D)
        segment(d, el, end, 1.7, 1.1, SKIN_D)
        segment(d, shoulder, el, 1.2, .7, SKIN)
        segment(d, el, end, 1.1, .7, LIGHT)
        x,y = end
        if move == 'attack_kick' and s == active_side and i in (1,2):
            sign = -1 if fx < 0 else 1
            d.polygon([(x-2,y+1),(x-2,y-2),(x-2+sign,y-4),(x+sign,y-5),
                       (x+2,y-4),(x+2,y),(x,y+1)], fill=LIGHT)
            d.line((x+sign,y-3,x+sign,y-1), fill=SKIN)
            d.point((x-2*sign,y-2), fill=LIGHT)
        else:
            d.rectangle((x-1,y-1,x+1,y+1), fill=SKIN)
            d.line((x-1,y-1,x+1,y-1), fill=LIGHT)

    near = -1 if fx>0 else 1
    front_arms = [near] if fx else ([] if fy<0 else [-1,1])
    if move.startswith('attack') and fy>=0 and active_side not in front_arms:
        front_arms.append(active_side)
    for s in (-1,1):
        if s not in front_arms:
            arm(s)

    x,y = hips
    u,v = shoulders
    width = 5 if view != 2 else 4
    d.polygon([(x-4,y-2),(x+4,y-2),(x+5,y+3),(x,y+4),(x-5,y+3)], fill=DENIM)
    d.polygon([(u-width,v),(u-2,v-1),(u+3,v-1),(u+width,v),(u+width-1,v+4),
               (x+4,y-3),(x+5,y),(x+1,y+1),(x-5,y),(u-width+1,v+4)], fill=SHIRT_D)
    d.polygon([(u-width+1,v),(u+2,v),(u+width-1,v+3),(x+2,y-3),(x+4,y-1),
               (x-4,y-1),(u-width+2,v+5)], fill=SHIRT)
    d.polygon([(u-width+1,v),(u,v+1),(u+2,v+3),(x,y-4),(x-3,y-2),
               (u-width+2,v+5)], fill=LINEN)
    if fy>0:
        d.line((u-2,v,u,v+2,u+2,v+1), fill=SHIRT_D)
    for s in front_arms:
        if fy >= 0 and s == active_side and move.startswith('attack'):
            continue
        arm(s)
    face = head(view).resize((23, 20), Image.Resampling.NEAREST)
    if fx<0:
        face = face.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    im.alpha_composite(face, (hx-11,hy-16))
    if active_side in front_arms and fy>=0 and move.startswith('attack'):
        arm(active_side)
    return outlined(im)


def portrait():
    # Draw a new bust with room for a longer fringe, iris glints and neckline.
    im = Image.new('RGBA',(48,48),'#242744')
    d = ImageDraw.Draw(im)
    d.polygon([(0,1),(22,1),(1,26)], fill='#394269')
    d.polygon([(47,18),(47,36),(35,47),(20,47)], fill='#334066')
    d.line((2,34,11,25), fill='#657699')
    d.line((36,10,43,3), fill='#657699')
    bust = Image.new('RGBA',im.size)
    b = ImageDraw.Draw(bust)
    p = b.polygon
    p([(12,46),(14,37),(19,34),(20,29),(27,28),(28,33),(35,36),
       (40,39),(43,47),(10,47)], SKIN_D)
    p([(12,47),(15,38),(21,34),(26,31),(27,35),(36,37),(41,47)], SKIN)
    p([(14,38),(17,36),(17,41),(20,45),(24,46),(30,40),(32,35),
       (35,36),(36,41),(39,47),(13,47)], SHIRT)
    p([(15,39),(17,38),(17,42),(20,46),(24,47),(30,42),(33,36),
       (34,36),(33,43),(35,47),(14,47)], LINEN)
    p([(10,19),(30,13),(35,18),(34,22),(36,25),(34,26),(32,31),
       (27,35),(22,35),(15,31),(12,27)], SKIN_D)
    p([(12,19),(30,15),(34,19),(33,23),(35,25),(32,26),(32,30),
       (27,33),(24,34),(17,30),(14,25)], LIGHT)
    # Almond-shaped eyes with dark upper lids; far eye narrows in perspective.
    for x,y,w in ((18,23,7),(29,21,4)):
        p([(x,y),(x+w,y+1),(x+w-1,y+4),(x+2,y+4)], WHITE)
        b.rectangle((x+w-4,y+1,x+w-2,y+4), fill=EYE)
        b.line((x+w-4,y+4,x+w-2,y+4), fill=IRIS)
        b.point((x+w-3,y+1), fill=WHITE)
        b.line((x-1,y-1,x+1,y-1,x+w,y), fill=INK)
    b.line((27,30,30,29), fill=SKIN_D)
    p([(3,22),(8,17),(3,16),(8,13),(4,8),(13,10),(11,3),(17,7),
       (19,1),(23,5),(29,1),(28,6),(36,2),(33,8),(41,6),(37,12),
       (43,12),(36,17),(38,18),(32,21),(32,16),(26,24),(26,18),
       (18,25),(19,19),(14,25),(13,31),(10,27),(9,30),(8,22)], HAIR)
    p([(4,21),(10,16),(5,16),(10,13),(6,9),(14,11),(12,4),(18,8),
       (19,2),(23,7),(28,2),(27,8),(35,3),(31,10),(40,7),(35,14),
       (41,13),(33,19),(33,15),(27,21),(27,16),(20,22),(21,17),
       (15,23),(13,27),(12,21),(9,25),(10,20)], ICE)
    p([(7,9),(15,12),(13,5),(19,10),(19,3),(23,8),(28,3),(25,10),
       (34,4),(29,13),(37,9),(31,15),(26,16),(22,19),(24,14),
       (17,18),(19,14),(12,17),(15,13)], WHITE)
    p([(12,24),(14,23),(15,25),(13,28),(12,27)], SKIN)
    im.alpha_composite(outlined(bust))
    d.rectangle((0,0,47,47), outline='#647ca4')
    return im


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for move, count in MOVES.items():
        sheet = Image.new('RGBA', (64*count,512))
        for row in range(8):
            seen = set()
            for i in range(count):
                cell = frame(move,i,row)
                bounds = cell.getbbox()
                if not bounds or min(bounds[:2])<1 or max(bounds[2:])>63:
                    raise ValueError(f'Empty or clipped: {move}/{row}/{i}: {bounds}')
                if cell.tobytes() in seen:
                    raise ValueError(f'Repeated pose: {move}/{row}/{i}')
                seen.add(cell.tobytes())
                sheet.paste(cell, (64*i,64*row))
        sheet.save(OUT / f'killua_{move}.png')
    portrait().save(OUT / 'killua_portrait.png')


if __name__ == '__main__':
    main()
