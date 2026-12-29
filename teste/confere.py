# uso: confere.py registro.log soma.npy  (compara cada byte que chegou no DAC com o que o compilador previu)
import sys, numpy as np
s=np.load(sys.argv[2]); v=[];t=[];ad=None
for l in open(sys.argv[1]):
    q=l.split()
    if q[0]!='Y':continue
    f,c,p,x=map(int,q[1:5])
    if p==0: ad=x
    elif p==1 and ad==42: v.append(x);t.append(f*896040+c)
v=np.array(v);t=np.array(t); print('amostras no DAC',len(v),'iguais ao previsto:',int((v==np.resize(s,len(v))).sum()),'de',len(v))
d=np.diff(t)/15; print('ciclos do Z80 entre amostras: media %.1f, 1%% %.0f, 99%% %.0f, maximo %.0f; acima de 1,5x: %d'%(d.mean(),*np.percentile(d,[1,99]),d.max(),(d>1.5*269).sum()))
print('taxa %.0f Hz'%(3579545/d.mean()))
