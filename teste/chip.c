// Plays the log of teste/roda.c, with its own timing, into Nuked OPN2 (a model of the YM2612 taken from the real chip) and checks that every
// FM and DAC write is in its register before the next one arrives. | Toca o registro no Nuked OPN2 e confere se cada escrita ficou no lugar.
// gcc -O2 -I NUKED -o chip teste/chip.c NUKED/ym3438.c   (https://github.com/nukeykt/Nuked-OPN2)
// ./chip demo.log 1 0        2nd: time scale (0.5 = twice as fast, to see the test fail). 3rd: chip type (0 or 1)
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ym3438.h"
static ym3438_t c; static long long now;
static void to(long long t){short b[2];while(now<t){OPN2_Clock(&c,b);now++;}}
static int chan(int a){return (a&3)+((a>>8)*3);}
static const int slotof[4]={0,6,12,18}; /* 40,44,48,4C -> S1 S3 S2 S4 */
int main(int n,char**v){
 double sh=atof(v[2]); FILE*f=fopen(v[1],"r");char l[99];OPN2_Reset(&c);OPN2_SetChipType(atoi(v[3]));
 int ad=0,ls=0;long long ok=0,bad=0,dok=0,dbad=0,kok=0,kbad=0,last=0,mad=1<<30,mda=1<<30,mfm=1<<30;int pa=-1,pv=0,pd=-1;int fmad=-1;int isad=1;
 int hist[16]={0};
 while(fgets(l,99,f)){unsigned fr,cy,p,x;if(sscanf(l,"Y %u %u %u %u",&fr,&cy,&p,&x)!=4)continue;
  long long m=(long long)fr*896040+cy;long long t=(long long)(m*sh/42.0);if(t<=now)t=now+0;
  to(t);
  if(!(p&1)){
   /* antes de um novo endereco de FM: a escrita anterior tem de estar no lugar */
   if(pa>=0&&!(x==0x27||x==0x2a)){
    int r=pa&255,ch=chan(pa),q=-1,w=-2;
    if(r>=0x30&&r<0xa0&&(r&3)!=3){int s=0;static const int m2[4]={0,1,2,3};int base=(r>>2)&3; /* 0:S1 1:S3 2:S2 3:S4 */ s=ch+(base==0?0:base==1?6:base==2?12:18);
     switch(r&0xf0){case 0x40:q=c.tl[s];w=pv&127;break;case 0x50:q=c.ar[s]|c.ks[s]<<6;w=pv&0xdf;break;case 0x60:q=c.dr[s]|c.am[s]<<7;w=pv&0x9f;break;case 0x70:q=c.sr[s];w=pv&31;break;case 0x80:q=c.rr[s]|(c.sl[s]&15)<<4;w=pv;break;case 0x90:q=c.ssg_eg[s];w=pv&15;break;case 0x30:q=(c.multi[s]==1?0:c.multi[s]>>1)|c.dt[s]<<4;w=pv&0x7f;break;}}
    else if(r>=0xa0&&r<0xa3){q=c.fnum[ch]&255;w=pv;}
    else if(r>=0xa4&&r<0xa7){q=c.reg_a4;w=pv;}
    else if(r>=0xb0&&r<0xb3){q=c.connect[ch]|c.fb[ch]<<3;w=pv&63;}
    else if(r>=0xb4&&r<0xb7){q=c.pan_l[ch]<<7|c.pan_r[ch]<<6;w=pv&0xc0;}
    else if(r==0x28){int k=0;ch=(pv&3)+((pv>>2)&1)*3;static const int o[4]={0,12,6,18};for(int i=0;i<4;i++)k|=c.mode_kon[ch+i*6]<<i;q=0;for(int i=0;i<4;i++)q+=c.mode_kon[ch+i*6];w=__builtin_popcount(pv>>4);}
    if(w!=-2){if(q==w)ok++;else{bad++;if(bad<6)printf("  perdida: reg %03x valor %02x ficou %02x\n",pa,pv,q);}}
    pa=-1;}
   if(pd>=0){if((c.dacdata>>1)==(pd^0x80))dok++;else dbad++;pd=-1;}
   if(isad==0&&m-last<mda)mda=m-last;
   ad=x|(p&2)<<7;isad=1;
  }else{
   if(m-last<mad)mad=m-last;isad=0;
   if(ad==0x2a){pd=x;}else if(ad!=0x27){pa=ad;pv=x;}
  }
  OPN2_Write(&c,p,x);last=m;}
 printf("FM no lugar %lld, perdidas %lld; DAC no lugar %lld, perdidos %lld; menor espera endereco->dado %.0f e dado->endereco %.0f ciclos do 68000\n",ok,bad,dok,dbad,mad/7.,mda/7.);}
