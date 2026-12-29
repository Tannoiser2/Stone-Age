// Uso: gcc -O3 -o cerca tools/cerca_seme.c; ./cerca <giocatori> <20 carte del bot come k*2+(d>0)> [da] [a]
// Serve solo per le partite salvate prima che il seme fosse nel file (dal 29/12/2026 è in fine.seme).
// Cerca il seme di una partita di Stone Age: rifà con il generatore PCG di Godot i mescolamenti di nuova()
// e confronta il mazzo del bot (l'ultimo mescolato, salvato intatto) con quello del salvataggio.
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#define MUL 6364136223846793005ULL
#define INC_DEF 1442695040888963407ULL
typedef struct { uint64_t s, inc; } pcg;
static inline uint32_t nx(pcg *r){ uint64_t o=r->s; r->s=o*MUL+r->inc; uint32_t x=((o>>18)^o)>>27; uint32_t rot=o>>59; return (x>>rot)|(x<<((-rot)&31)); }
static void semina(pcg *r, uint64_t seed){ r->s=0; r->inc=(INC_DEF<<1)|1; nx(r); r->s+=seed; nx(r); }
int main(int argc,char**argv){
  int ncarte=36, ntess=28, ng=atoi(argv[1]);
  // mazzo atteso del bot: 20 coppie, codificate come (k*2 + (d>0))
  int att[20]; for(int i=0;i<20;i++) att[i]=atoi(argv[2+i]);
  uint64_t da = argc>22? strtoull(argv[22],0,10):0, a = argc>23? strtoull(argv[23],0,10):4294967296ULL;
  int salti = (ncarte-1) + (ntess-1) + 1;  // randi prima del mazzo del bot
  // avanzare l'LCG di 'salti' passi: s' = A*s + C
  uint64_t A=1,C=0; for(int i=0;i<salti;i++){ C=C*MUL+((INC_DEF<<1)|1); A*=MUL; }
  int base[20]; for(int k=1,i=0;k<=10;k++){ base[i++]=k*2+0; base[i++]=k*2+1; }
  for(uint64_t seed=da; seed<a; seed++){
    pcg r; semina(&r,seed); r.s = A*r.s + C;
    int v[20]; memcpy(v,base,sizeof v); int ok=1;
    for(int i=19;i>0;i--){ int j=nx(&r)%(i+1); int t=v[i]; v[i]=v[j]; v[j]=t; if(v[i]!=att[i]){ok=0;break;} }
    if(ok && v[0]==att[0]) { printf("%llu\n",(unsigned long long)seed); fflush(stdout); }
  }
  return 0;
}
