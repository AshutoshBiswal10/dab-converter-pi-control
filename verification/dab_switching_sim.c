/* Switching-level simulation of the improved DAB closed loop (same structure as dab_cl_improved.slx).
   env: FS LR DT TC TEST KP KI TSTOP DEC OUT
   TEST 0 = open loop phi = 30 deg, 1 = Vref 400->500->400, 2 = Vin 800->900->800, 3 = load 80->100->80 */
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
static double E(const char*k,double d){const char*v=getenv(k);return v?atof(v):d;}
int main(void){
  double fs=E("FS",1e5), Lr=E("LR",220e-6), dt=E("DT",2e-8), Tc=E("TC",1/fs), Kp=E("KP",0.0066), Ki=E("KI",1.1);
  int test=(int)E("TEST",1); double Tstop=E("TSTOP",0.3); long dec=(long)E("DEC",50); const char*out=getenv("OUT");
  const double RL=1.0, Ron=0.1, n=2, C=104.17e-6, Rsn=1e5, Ts=1/fs, h=dt/2;
  double iL=0, vo=0, I=0, phih=M_PI/6, vo_d=0; long N=(long)llround(Tstop/dt), kc=(long)llround(Tc/dt);
  FILE*f=fopen(out,"w"); fprintf(f,"t,vref,vo,il,phi_deg,vin,R,vL,iC,vS5,vS7,vS6,vS8,io\n");
  for(long k=0;k<=N;k++){
    double t=k*dt, vin=800, R=80, vref=400; int win=(t>=0.1&&t<0.2);
    if(test==1) vref=400+100*win;
    if(test==2) vin=800+100*win;
    if(test==3) R = win? 100 : 1/(1/100.0+1/400.1);
    if(test!=0 && k%kc==0){                     /* discrete PI, Forward Euler, clamping */
      double e=vref-vo_d, up=Kp*e+I, u=up; int sat=0;
      if(up>M_PI/2){u=M_PI/2; sat=(e>0);} else if(up<0){u=0; sat=(e<0);}
      if(!sat) I+=Ki*Tc*e;
      if(k%(long)llround(Ts/dt)==0 || 1) phih=u;  /* ZOH at Tc (= Ts) */
    }
    double r1=fmod(t+h,Ts), x2=t+h-phih*Ts/(2*M_PI); double r2=x2-Ts*floor(x2/Ts);
    int pg=r1<Ts/2, sg=r2<Ts/2; double vp=pg?vin:-vin, s=sg?1:-1;
    double Req=RL+2*Ron+n*n*2*Ron, vL=vp-n*s*vo-RL*iL;
    double io=n*s*iL, iC=io-vo/R-2*vo/Rsn;
    if(k%dec==0) fprintf(f,"%.8f,%.1f,%.5f,%.4f,%.4f,%.0f,%.3f,%.2f,%.4f,%.1f,%.1f,%.1f,%.1f,%.4f\n",t,vref,vo,iL,phih*180/M_PI,vin,R,vL,iC,
       sg?0:vo, sg?vo:0, sg?vo:0, sg?0:vo, vo/R);
    vo_d=vo;
    iL+=(vp-n*s*vo-Req*iL)/Lr*dt; vo+=iC/C*dt;
  }
  fclose(f); return 0;
}
