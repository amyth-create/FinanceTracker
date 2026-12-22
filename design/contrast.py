# contrast gate (open-design craft/color.md): body 4.5:1, large/UI 3:1
import re,sys
def lum(h):
    h=h.lstrip('#'); r,g,b=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    f=lambda c: c/12.92 if c<=0.03928 else ((c+0.055)/1.055)**2.4
    return .2126*f(r)+.7152*f(g)+.0722*f(b)
def cr(a,b):
    la,lb=sorted([lum(a),lum(b)],reverse=True); return (la+.05)/(lb+.05)
css=open(sys.argv[1]).read().split('*/',1)[1]
bad=0
for mode,blk in zip(['light','dark'],re.findall(r'\{([^}]*)\}',css)):
    t=dict(re.findall(r'--([\w-]+):(#[0-9A-Fa-f]{6})\b',blk))
    print(mode)
    for fg,bg,minimum in [('text-primary','bg',4.5),('text-secondary','bg',4.5),('text-muted','bg',4.5),('text-muted','bg-card',4.5),('text-muted','bg-elevated',4.5),('income','bg-card',4.5),('income','bg',4.5),('expense','bg-card',4.5),('expense','bg',4.5),('on-accent','accent',4.5),('accent-ink','accent-dim',4.5),('accent-ink','bg-card',4.5),('on-ink','ink',4.5),('warning','bg-card',4.5),('info','bg-card',4.5),('text-secondary','bg-elevated',4.5)]:
        v=cr(t[fg],t[bg]); ok=v>=minimum; bad+=not ok
        print(f"  {fg:15s} on {bg:12s} {v:5.2f} {'ok' if ok else 'FAIL (<%s)'%minimum}")
print('failures:',bad)
