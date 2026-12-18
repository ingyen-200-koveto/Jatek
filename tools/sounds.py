import numpy as np, wave, sys, os
SR=44100; out=sys.argv[1]; rng=np.random.default_rng(7)
def save(name,x,loop=False):
    x=np.asarray(x,dtype=np.float64); m=np.max(np.abs(x)) or 1; x=x/m*0.85
    if not loop:
        f=int(SR*0.004); x[:f]*=np.linspace(0,1,f); x[-f*3:]*=np.linspace(1,0,f*3)
    with wave.open(os.path.join(out,name),'wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((x*32767).astype('<i2').tobytes())
def t(d): return np.arange(int(SR*d))/SR
def lp(x,a):  # one-pole lowpass, a in (0,1)
    y=np.empty_like(x); s=0.0
    for i,v in enumerate(x): s+=a*(v-s); y[i]=s
    return y
def hp(x,a): return x-lp(x,a)
def env(n,att,dec):
    e=np.ones(n); a=int(att*SR); 
    if a: e[:a]=np.linspace(0,1,a)
    e[a:]=np.exp(-np.arange(n-a)/(dec*SR)); return e
# footsteps in snow: crunchy granular
for k in range(4):
    n=int(SR*0.22); x=np.zeros(n)
    for _ in range(140):
        p=int(abs(rng.normal(0.06,0.04))*SR); L=rng.integers(30,220)
        if p+L<n: x[p:p+L]+=rng.normal(0,1,L)*np.hanning(L)*rng.uniform(.3,1)
    x=hp(lp(x,0.35),0.02)*env(n,0.01,0.07); save(f'step{k+1}.wav',x)
# pop
tt=t(0.14); f=np.linspace(900,1900,len(tt)); ph=2*np.pi*np.cumsum(f)/SR
save('pop.wav',np.sin(ph)*env(len(tt),0.002,0.04)+0.3*rng.normal(0,1,len(tt))*env(len(tt),0,0.006))
# coin
tt=t(0.35); x=np.sin(2*np.pi*1318*tt)*env(len(tt),0.002,0.08); x[int(.07*SR):]+=np.sin(2*np.pi*1760*tt[:len(tt)-int(.07*SR)])*env(len(tt)-int(.07*SR),0.002,0.12)
save('coin.wav',x)
# grab: needle rustle
n=int(SR*0.45); x=hp(rng.normal(0,1,n),0.25)*env(n,0.03,0.12)*(0.6+0.4*np.sin(2*np.pi*23*t(0.45)))
save('grab.wav',x)
# chomp: grinding
tt=t(0.9); n=len(tt); base=np.sign(np.sin(2*np.pi*55*tt))*0.5+0.5*np.sin(2*np.pi*110*tt)
crunch=np.zeros(n)
for _ in range(400):
    p=rng.integers(0,n-300); L=rng.integers(40,300); crunch[p:p+L]+=rng.normal(0,1,L)*np.hanning(L)
x=(0.5*lp(base,0.2)+0.8*hp(crunch,0.05))*env(n,0.01,0.35); save('chomp.wav',x)
# loops: make seamless by crossfading ends
def loopify(x,fade=0.25):
    f=int(fade*SR); a=x[:f].copy(); b=x[-f:].copy(); w=np.linspace(0,1,f)
    y=x[:-f].copy(); y[:f]=a*w+b*(1-w); return y
tt=t(2.25); m=np.sin(2*np.pi*48*tt)+0.5*np.sin(2*np.pi*96*tt+1)+0.3*np.sign(np.sin(2*np.pi*24*tt))
x=lp(m,0.08)+0.25*lp(rng.normal(0,1,len(tt)),0.05); save('chipper_loop.wav',loopify(x),True)
tt=t(2.25); x=lp(hp(rng.normal(0,1,len(tt)),0.08),0.4)*(0.7+0.3*np.sin(2*np.pi*3*tt)); save('drag_loop.wav',loopify(x),True)
tt=t(10.5); x=lp(rng.normal(0,1,len(tt)),0.012); mod=0.55+0.45*np.sin(2*np.pi*0.11*tt)*np.sin(2*np.pi*0.07*tt+2)
x=x*mod+0.15*lp(hp(rng.normal(0,1,len(tt)),0.3),0.6)*mod; save('wind_loop.wav',loopify(x,0.5),True)
# click
tt=t(0.05); save('click.wav',np.sin(2*np.pi*1200*tt)*env(len(tt),0.001,0.01))
# day end chime
tt=t(1.8); x=sum(np.sin(2*np.pi*f*tt)*env(len(tt),0.005,d) for f,d in [(784,.6),(988,.5),(1175,.45),(1568,.3)])
save('chime.wav',x)
print('ok')
