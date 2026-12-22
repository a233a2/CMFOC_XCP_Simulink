#pragma once
#include <stdint.h>
#include <stdbool.h>
/* 1 kHz supervisor. Only fresh host packets may start a sequence.
 * M1 alone = configured speed. For a coupled run arm M2 first, then M1.
 * One disabled dwell separates the two sets of phase-alignment currents. */
enum k21_phase { K_LOCK, K_IDLE, K_WAIT, K_SINGLE, K_ALIGN2, K_SETTLE, K_PAIR, K_STOPPING, K_FINISHED, K_TRIP };
typedef struct { enum k21_phase phase; uint32_t seq,renew,since,still; bool pair; } k21_session;
typedef struct { unsigned mode; float rpm,amps; } k21_output;
static inline k21_output k21_step(k21_session *s,uint32_t now,const float *r,
    bool valid,uint32_t seq,bool done,bool fault,bool oriented,bool quiet,bool closed)
{
    const k21_output off={0,0,0};
    bool fresh=valid && seq && seq!=s->seq;
    bool expired=s->phase!=K_LOCK && now-s->renew>=400;
    if(fresh){s->seq=seq;s->renew=now;}
    if(r[0]==0 && r[2]==0){
        if(fault)s->phase=K_TRIP;
        else if(fresh && quiet)s->phase=K_IDLE;
        else if(s->phase!=K_TRIP && (!quiet || s->phase!=K_IDLE))s->phase=K_STOPPING;
        return off;
    }
    if(s->phase==K_TRIP || s->phase==K_FINISHED || s->phase==K_STOPPING)return off;
    if(!valid || !seq || expired || fault ||
       !(r[2]==0 || r[2]==1) || !(r[3]>=0 && r[3]<=LOAD_MAX))goto trip;
    if(r[0]==0){
        if(s->phase!=K_IDLE || !PAIR_ALLOWED)s->phase=K_STOPPING;
        return off;
    }
    if(done && (s->phase==K_PAIR || s->phase==K_SINGLE)){
        s->phase=K_FINISHED;return off;
    }
    if(r[0]!=1)goto trip;
    if(s->phase==K_IDLE){
        if(!quiet || r[3]!=0)goto trip;
        if(r[2]==1 && !PAIR_ALLOWED)goto trip;
        s->pair=r[2]==1;s->phase=K_WAIT;s->since=now;
        return off;
    }
    if(s->phase==K_WAIT){
        if(!quiet || r[2]!=s->pair || r[3]!=0)goto trip;
        if(!fresh)return off;
        s->phase=s->pair?K_ALIGN2:K_SINGLE;s->since=now;
    }
    if(s->phase==K_SINGLE){
        if(done || r[1]!=SINGLE_RPM || r[2]!=0 || r[3]!=0)goto trip;
        return (k21_output){PHYSICAL,SINGLE_RPM,0};
    }
    if(!(r[1]>=PAIR_MIN && r[1]<=CM31_MAXRPM))goto trip;
    if(s->phase==K_ALIGN2){
        if(r[2]!=1 || r[3]!=0 || now-s->since>3000)goto trip;
        if(!done)return (k21_output){CALIBRATE,SINGLE_RPM,0};
        if(!oriented)goto trip;
        s->since=s->still=now;s->phase=K_SETTLE;
        return off;
    }
    if(s->phase==K_SETTLE){
        if(!oriented || r[2]!=1 || r[3]!=0 || now-s->since>2000)goto trip;
        if(!quiet)s->still=now;
        if(!fresh || now-s->still<300)return off;
        s->phase=K_PAIR;
    }
    if(s->phase==K_PAIR){
        if(done || !oriented || (!closed && (r[2]!=1 || r[3]!=0)))goto trip;
        return (k21_output){DYNO,r[1],r[2]?r[3]:0};
    }
trip:
    s->phase=K_TRIP;
    return off;
}
