#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include "gpgx/libretro/libretro-common/include/libretro.h"
extern FILE* rglog; extern unsigned int rgframe;
static FILE* wav; static int W,H; static unsigned short img[720*576]; static unsigned btn; static double sr;
static void lg(enum retro_log_level l,const char*f,...){}
static bool env(unsigned c,void*d){ if(c==RETRO_ENVIRONMENT_GET_LOG_INTERFACE){((struct retro_log_callback*)d)->log=lg;return true;} if(c==RETRO_ENVIRONMENT_SET_PIXEL_FORMAT)return true; if(c==RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY||c==RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY){*(const char**)d=".";return true;}
 if(c==RETRO_ENVIRONMENT_GET_VARIABLE){struct retro_variable*v=d; v->value=0; if(!strcmp(v->key,"genesis_plus_gx_no_sprite_limit"))v->value="disabled"; return false;} return false; }
static void vid(const void*d,unsigned w,unsigned h,size_t p){ if(!d)return; W=w;H=h; for(unsigned y=0;y<h;y++)memcpy(img+y*w,(const char*)d+y*p,w*2);}
static void as(short l,short r){short b[2]={l,r};fwrite(b,4,1,wav);} static size_t ab(const short*d,size_t n){fwrite(d,4,n,wav);return n;}
static void ip(void){} static short is(unsigned p,unsigned dev,unsigned i,unsigned id){return p==0&&dev==RETRO_DEVICE_JOYPAD?(id==RETRO_DEVICE_ID_JOYPAD_MASK?btn:(btn>>id)&1):0;}
int main(int c,char**v){ // rom saida quadros [quadro:botao...]
 retro_set_environment(env);retro_set_video_refresh(vid);retro_set_audio_sample(as);retro_set_audio_sample_batch(ab);retro_set_input_poll(ip);retro_set_input_state(is);retro_init();
 FILE*f=fopen(v[1],"rb");fseek(f,0,2);size_t z=ftell(f);rewind(f);void*b=malloc(z);fread(b,1,z,f);fclose(f);
 struct retro_game_info g={v[1],b,z,0}; if(!retro_load_game(&g)){puts("nao carregou");return 1;}
 retro_set_controller_port_device(0,RETRO_DEVICE_JOYPAD);
 struct retro_system_av_info a;retro_get_system_av_info(&a);printf("fps %f sr %f\n",a.timing.fps,a.timing.sample_rate);
 char n[300];snprintf(n,300,"%s.pcm",v[2]);wav=fopen(n,"wb");snprintf(n,300,"%s.log",v[2]);rglog=fopen(n,"w");
 int N=atoi(v[3]); for(int i=0;i<N;i++){ rgframe=i; btn=0; for(int k=4;k<c;k++){int q,bb;if(sscanf(v[k],"%d:%d",&q,&bb)==2&&i>=q&&i<q+6)btn|=1<<bb;}
  retro_run(); if(i==N/2||i==240||i==N-1){snprintf(n,300,"%s-%d.ppm",v[2],i);FILE*o=fopen(n,"wb");fprintf(o,"P6 %d %d 255\n",W,H);for(int j=0;j<W*H;j++){unsigned p=img[j];unsigned char t[3]={(p>>11)<<3,((p>>5)&63)<<2,(p&31)<<3};fwrite(t,1,3,o);}fclose(o);} }
 fclose(wav);fclose(rglog);return 0;}
