def lin(c):
    c = c / 255
    return c/12.92 if c <= 0.04045 else ((c+0.055)/1.055)**2.4
def lum(hexs):
    h=hexs.lstrip('#'); r,g,b=[int(h[i:i+2],16) for i in (0,2,4)]
    return 0.2126*lin(r)+0.7152*lin(g)+0.0722*lin(b)
def ratio(a,b):
    la,lb=lum(a),lum(b); hi,lo=max(la,lb),min(la,lb); return (hi+0.05)/(lo+0.05)
def blend(fg,bg,a):
    f=fg.lstrip('#'); b=bg.lstrip('#')
    return '#'+''.join(f'{round(int(f[i:i+2],16)*a+int(b[i:i+2],16)*(1-a)):02X}' for i in (0,2,4))
def darken(c,t): return blend('#000000',c,t)
def lighten(c,t): return blend('#FFFFFF',c,t)
print('RIR foreground selection (Flutter estimateBrightness threshold ~0.15):')
for name,c in [('0 red','#EF4444'),('1 orange','#F97316'),('2 amber','#F59E0B'),('3 yellow','#FACC15'),('4 green','#22C55E'),('5 green','#16A34A'),('6 blue','#3B82F6')]:
    L=lum(c); is_light=(L+0.05)**2>0.15
    fg='#1C1917' if is_light else '#FFFFFF'
    print(f'{name:10s} {c} L={L:.3f} fg={"dark" if is_light else "white":5s} ratio={ratio(fg,c):.2f}')
print()
print('Dark pills (lightened 22% then 10% over #1C1C1E):')
for name,c in [('primary','#3B82F6'),('tertiary','#4ADE80'),('amber','#FBBF24')]:
    fg=lighten(c,0.22); bg=blend(fg,'#1C1C1E',0.10)
    print(f'{name:10s} fg={fg} bg={bg} ratio={ratio(fg,bg):.2f}')
print()
print('Other:')
for name,a,b in [('tertiary deload text on page','#16A34A','#F5F5F5'),('error text on page','#DC2626','#F5F5F5'),('white on #16A34A','#FFFFFF','#16A34A'),('onTertiaryContainer light on tint','#166534','#E8F5EC')]:
    print(f'{name:42s} {ratio(a,b):.2f}')
