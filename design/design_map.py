import os; os.makedirs('figures', exist_ok=True)
import numpy as np, matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
# IEEE-friendly output: Times-like font, 8 pt labels, fonts embedded as TrueType (no Type 3)
plt.rcParams.update({'font.family':'serif','font.serif':['Times New Roman','Liberation Serif','TeX Gyre Termes','DejaVu Serif'],
    'mathtext.fontset':'stix','font.size':8,'axes.grid':True,'grid.color':'#d0d0d0','axes.linewidth':0.6,
    'pdf.fonttype':42,'ps.fonttype':42})
n,fs,L,C=2,1e5,220e-6,104.17e-6
pts=[]
for Vin in range(680,921,40):
  for R in range(60,101,10):
    for Vo in (400,450,500):
      P=Vo**2/R; k=P*2*np.pi**2*fs*L/(n*Vin*Vo)
      if k>np.pi**2/4: continue
      phi=(np.pi-np.sqrt(np.pi**2-4*k))/2
      b=n*Vin*(np.pi-2*phi)/(2*np.pi**2*fs*L*C); a=1/(R*C); pts.append((Vin,R,Vo,phi,b,a))
pts=np.array(pts); print(len(pts), pts[:,4].min(), pts[:,4].max(), np.degrees(pts[:,3]).min(), np.degrees(pts[:,3]).max())
def perf(Kp,Ki):
  ts=[];z=[]
  for _,_,_,_,b,a in pts:
    p=np.roots([1,a+Kp*b,Ki*b]); ts.append(4/min(-p.real)*1e3); z.append((a+Kp*b)/(2*np.sqrt(Ki*b)))
  return np.array(ts),np.array(z)
tsN,zN=perf(0.00198,0.504); tsP,zP=perf(0.0066,1.1)
print('nominal-design ts max %.1f, zeta min %.2f; proposed ts max %.1f zeta min %.2f'%(tsN.max(),zN.min(),tsP.max(),zP.min()))
fig,ax=plt.subplots(2,1,figsize=(3.5,3.6))
b=pts[:,4]/1e3
for a_ in ax: a_.tick_params(labelsize=8)
ax[0].scatter(b,tsN,s=7,marker='o',facecolors='none',edgecolors=(0.2,0.4,0.8),lw=0.7,label='Gains tuned at nominal point')
ax[0].scatter(b,tsP,s=7,marker='s',color=(0.85,0.3,0.6),label='Selected gains')
ax[0].axhline(30,color='k',ls='--',lw=0.7,label='30 ms limit')
ax[0].set_ylabel('Settling time (ms)'); ax[0].legend(loc='upper right',fontsize=7,framealpha=1,edgecolor='#444'); ax[0].set_ylim(0,72)
ax[1].scatter(b,zN,s=7,marker='o',facecolors='none',edgecolors=(0.2,0.4,0.8),lw=0.7)
ax[1].scatter(b,zP,s=7,marker='s',color=(0.85,0.3,0.6))
ax[1].axhline(0.69,color='k',ls='--',lw=0.7,label='Minimum damping ratio (0.69)')
ax[1].legend(loc='upper left',fontsize=7,framealpha=1,edgecolor='#444')
ax[1].set_ylabel('Damping ratio'); ax[1].set_ylim(0.5,1.45)
for a_ in ax: a_.set_xlabel('Plant gain, $b$ ($\\times10^3$)')
fig.tight_layout(pad=0.4); fig.savefig('figures/design_map.pdf'); fig.savefig('figures/design_map.png',dpi=600)
