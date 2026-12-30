#!/usr/bin/env python3
"""Original vector actors. No source image sampling, tracing or external assets."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1] / 'assets/escher'

def hero(direction=3, pose=0, captured=False):
    flip = direction in (0, 2)
    back = direction < 2
    arm = [-2, -9, 2][pose]
    stride = [2, 10, -2][pose]
    # All limbs are independently articulated across the three atlas poses.
    return f'''<g transform="translate({80 if flip else 0},0) scale({-1 if flip else 1},1)" stroke="#302a26" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round">
    <path d="M34 63 Q28 72 {27-stride} 81 L{32-stride} 87 Q39 84 40 77 L46 65Z" fill="#4a4941"/>
    <path d="M44 61 Q49 70 {52+stride} 75 L{50+stride} 83 Q43 84 40 75 L35 64Z" fill="#626052"/>
    <path d="M{27-stride} 80 q-9 0 -10 5 q0 5 15 3 l3 -5" fill="#3b352e"/>
    <path d="M{51+stride} 76 q8 -2 11 2 q3 5 -12 7 l-3 -4" fill="#3b352e"/>
    <path d="M30 38 Q34 33 44 36 L50 64 Q43 70 30 65 L24 60Z" fill="#b58a3e"/>
    <path d="M33 39 Q37 50 31 63 M43 39 L46 62 M28 58 Q37 62 48 59" fill="none" stroke="#f0d599" stroke-width="1"/>
    <path d="M30 40 Q22 46 17 {39+arm} L10 {29+arm}" fill="none" stroke="#302a26" stroke-width="10"/>
    <path d="M30 40 Q22 46 17 {39+arm} L10 {29+arm}" fill="none" stroke="#c59a4e" stroke-width="7"/>
    <path d="M45 40 Q54 42 58 {34+arm} L63 {25+arm}" fill="none" stroke="#302a26" stroke-width="10"/>
    <path d="M45 40 Q54 42 58 {34+arm} L63 {25+arm}" fill="none" stroke="#c59a4e" stroke-width="7"/>
    <g fill="none" stroke="#f0ce98" stroke-width="2.1">
    <path d="M10 {29+arm} l-6 -4 m6 4 l-4 -8 m4 8 l1 -9 m-1 9 l5 -7 m-5 7 l6 -2"/>
    <path d="M63 {25+arm} l-2 -8 m2 8 l3 -9 m-3 9 l7 -6 m-7 6 l9 -1 m-9 1 l5 4"/>
    </g>
    <path d="M34 34 L34 39 Q38 43 42 38 L42 31" fill="#dfb77c"/>
    <path d="M30 22 Q29 12 42 13 Q53 15 51 26 L55 28 L50 31 Q47 39 38 33 Q32 32 30 22Z" fill="{'#bfa171' if back else '#efd09b'}"/>
    <path d="M31 24 Q27 15 34 12 L40 6 L50 20 Q39 18 31 24Z" fill="#c49b4e"/>
    <path d="M39 7 L35 1 L32 10 M31 22 Q41 17 50 20" fill="none" stroke="#e5c87e" stroke-width="2"/>
    <path d="M32 25 Q36 20 38 26 Q38 30 35 29" fill="#d8af78"/>
    {'' if back else '<path d="M43 24 l3 -1 M43 29 Q46 32 49 28" fill="none"/><circle cx="46" cy="24" r="1" fill="#272624"/>'}
    <path d="M36 44 L39 60 M39 46 h2 m-2 5 h2 m-2 5 h2" stroke="#473c2a" stroke-width="1"/>
    <path d="M27 47 l3 5 m-3 0 l3 5 m13 -2 l3 3 m-5 -7 l3 3" stroke="#644f32" stroke-width=".7"/>
    {'<path d="M26 18 l-5 -5 M56 16 l5 -6 M25 31 l-7 1" stroke="#ffdf83" stroke-width="2"/>' if captured else ''}
    </g>'''

def monk(direction=3, pose=0):
    flip = direction in (0, 2)
    step = [0, 7, -2][pose]
    return f'''<g transform="translate({80 if flip else 0},0) scale({-1 if flip else 1},1)" stroke="#272a2b" stroke-width="1.5" stroke-linejoin="round">
    <path d="M30 76 l{-8-step} 9 q-1 4 11 2 l7 -9 M46 74 l{6+step} 8 q8 4 12 0 l-9 -9" fill="#817d6e"/>
    <path d="M30 31 Q24 42 24 55 L18 76 Q39 87 61 74 Q50 49 48 31Z" fill="#9b9e94"/>
    <path d="M32 37 Q29 56 25 74 M39 38 L34 77 M45 37 Q46 61 55 74" fill="none" stroke="#d3d3ba" stroke-width="1.5"/>
    <path d="M31 34 Q20 39 21 48 L38 55 L42 49 L30 43" fill="#b2b4a8"/>
    <path d="M44 35 Q52 36 54 43 L62 {45-step} L58 {51-step} L45 46" fill="#a6aa9e"/>
    <path d="M58 {45-step} l9 -2 l2 4 l-9 4 M37 49 l8 3 l-2 5 l-7 -3" fill="#c5b897"/>
    <path d="M28 32 Q24 21 32 11 Q38 5 44 13 Q53 23 48 36 L38 42Z" fill="#b8b9aa"/>
    <path d="M32 31 Q28 24 36 17 Q45 18 46 30 L38 36Z" fill="#262d2d"/>
    <path d="M34 30 Q35 24 42 23 L44 29 L40 34Z" fill="#746f5c"/>
    <path d="M28 31 Q32 37 39 38 M30 14 Q22 26 28 33" fill="none" stroke="#eeead0" stroke-width="1"/>
    <path d="M25 52 Q40 57 51 51 M39 55 L41 73 l-3 -1 l1 -17" fill="none" stroke="#d6caa3" stroke-width="2"/>
    <path d="M22 69 l5 5 m3 -11 l-3 9 m15 -10 l2 11 m5 -7 l4 7" fill="none" stroke="#555e59" stroke-width=".8"/>
    </g>'''

def svg(body, width, height):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">{body}</svg>\n'

def main():
    ROOT.mkdir(exist_ok=True)
    body=[]
    for kind, fn in enumerate((hero, monk)):
        for direction in range(4):
            for pose in range(3):
                body.append(f'<g transform="translate({(direction*3+pose)*80},{kind*96})"><g transform="translate(8,17.6) scale(.8)">{fn(direction,pose)}</g></g>')
    (ROOT/'actors.svg').write_text(svg(''.join(body),960,192))
    (ROOT/'capture.svg').write_text(svg('<g transform="translate(8,17.6) scale(.8)">'+hero(3,2,True)+'</g>',80,96))
    body='<path d="M8 156 L128 94 L248 156 L128 222Z" fill="#8059b5" stroke="#f1d78d" stroke-width="3"/><path d="M8 156 L128 222 L128 250 L8 184Z" fill="#729a96"/><path d="M128 222 L248 156 L248 184 L128 250Z" fill="#303d43"/>'
    body+=f'<g transform="translate(28,4) scale(2.5)">{hero(3,1)}</g>'
    (ROOT/'icon.svg').write_text(svg(body,256,256))

if __name__=='__main__': main()
