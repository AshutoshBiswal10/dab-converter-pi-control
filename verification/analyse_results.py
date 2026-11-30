import numpy as np, sys
def settle(t,vo,vr,t0,t1,band):
    m=(t>=t0)&(t<t1); err=np.abs(vo[m]-vr[m]); o=np.where(err>band)[0]
    return (t[m][o[-1]]-t0)*1e3 if len(o) else 0.0
for f in sys.argv[1:]:
    d=np.genfromtxt(f,delimiter=',',names=True,usecols=(0,1,2,3,4)); t,vo,vr,il,ph=d['t'],d['vo'],d['vref'],d['il'],d['phi_deg']
    m0=t<0.1; ss=(t>=0.09)&(t<0.1)
    out=f"{f}: startup pk {vo[m0].max():.1f} settle±2V {settle(t,vo,vr,0,0.1,2):.1f}ms iLstart {np.abs(il[t<0.005]).max():.1f} | ss {vo[ss].mean():.2f} rip {np.ptp(vo[ss]):.3f} phi {ph[ss].mean():.2f} iLpk {np.abs(il[ss]).max():.2f}"
    for t0,t1 in ((0.1,0.2),(0.2,0.3)):
        m=(t>=t0)&(t<t1); ise=np.trapezoid((vr[m]-vo[m])**2,t[m])
        band=2 if vr[m][0]!=400 or vr[m].max()>400 or (t0==0.2 and vr[(t>=0.15)&(t<0.2)].max()>400) else 1
        out+=f"\n   [{t0}] ISE {ise:.2f} max {vo[m].max():.1f} min {vo[m].min():.1f} settle±{band}V {settle(t,vo,vr,t0,t1,band):.1f}ms phi_end {ph[(t>=t1-0.01)&(t<t1)].mean():.2f} phi_max {ph[m].max():.1f}"
    print(out)
