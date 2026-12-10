def lin(c):
    c = c / 255
    return c/12.92 if c <= 0.04045 else ((c+0.055)/1.055)**2.4

def lum(hexs):
    h = hexs.lstrip('#')
    r,g,b = [int(h[i:i+2],16) for i in (0,2,4)]
    return 0.2126*lin(r)+0.7152*lin(g)+0.0722*lin(b)

def ratio(a,b):
    la,lb = lum(a),lum(b)
    hi,lo = max(la,lb),min(la,lb)
    return (hi+0.05)/(lo+0.05)

def blend(fg,bg,alpha):
    f=fg.lstrip('#'); b=bg.lstrip('#')
    out=''
    for i in (0,2,4):
        fv=int(f[i:i+2],16); bv=int(b[i:i+2],16)
        out += f'{round(fv*alpha+bv*(1-alpha)):02X}'
    return '#'+out

def darken(c,t): return blend('#000000',c,t)  # lerp(c, black, t) in sRGB
def lighten(c,t): return blend('#FFFFFF',c,t)

pairs = [
 ('light muted / page', '#6B6B6B', '#F5F5F5'),
 ('light muted / card', '#6B6B6B', '#FFFFFF'),
 ('light muted / field', '#6B6B6B', '#F2F2F2'),
 ('light ink / page', '#0A0A0A', '#F5F5F5'),
 ('light primary / page', '#2563EB', '#F5F5F5'),
 ('light primary / card', '#2563EB', '#FFFFFF'),
 ('light primary / primaryContainer', '#2563EB', '#DBEAFE'),
 ('onPrimaryContainer / primaryContainer', '#1D4ED8', '#DBEAFE'),
 ('white / primary', '#FFFFFF', '#2563EB'),
 ('white / dark-mode primary', '#FFFFFF', '#3B82F6'),
 ('tertiary / page', '#16A34A', '#F5F5F5'),
 ('error / page', '#DC2626', '#F5F5F5'),
 ('line / card', '#E5E5E5', '#FFFFFF'),
 ('outline / card', '#D4D4D4', '#FFFFFF'),
 ('dark muted / surface', '#A3A3A3', '#1C1C1E'),
 ('dark muted / page', '#A3A3A3', '#000000'),
 ('dark ink / surface', '#F5F5F5', '#1C1C1E'),
 ('dark primary / surface', '#3B82F6', '#1C1C1E'),
 ('white / RIR0 red', '#FFFFFF', '#EF4444'),
 ('white / RIR1 orange', '#FFFFFF', '#F97316'),
 ('white / RIR2 amber', '#FFFFFF', '#F59E0B'),
 ('dark ink / RIR2 amber', '#1C1917', '#F59E0B'),
 ('white / RIR5 green', '#FFFFFF', '#16A34A'),
 ('white / RIR6 blue', '#FFFFFF', '#3B82F6'),
 ('dark ink / RIR6 blue', '#1C1917', '#3B82F6'),
 ('white / RIR4 green', '#FFFFFF', '#22C55E'),
 ('dark ink / RIR4 green', '#1C1917', '#22C55E'),
]
for name,fg,bg in pairs:
    print(f'{name:48s} {ratio(fg,bg):.2f}')

print('\n-- tinted pill approximations (10% fg over card) --')
for name,fg in [('primary light (darkened 16%)','#2563EB'),('onPrimaryContainer light (darkened 16%)','#1D4ED8'),('amber light (darkened 16%)','#B45309'),('primary dark (lightened 22%)','#3B82F6'),('tertiary dark (lightened 22%)','#4ADE80')]:
    if 'light' in name:
        fg2 = darken(fg,0.16); bg2 = blend(fg2,'#FFFFFF',0.10)
    else:
        fg2 = lighten(fg,0.22); bg2 = blend(fg2,'#1C1C1E',0.10)
    print(f'{name:48s} fg {fg2} bg {bg2} ratio {ratio(fg2,bg2):.2f}')
