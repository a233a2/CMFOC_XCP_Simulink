#include <assert.h>
#include <math.h>
#include <stdio.h>
enum {PHYSICAL=2,CALIBRATE=4,DYNO=5};
#define LOAD_MAX .2f
#define PAIR_ALLOWED 1
#define SINGLE_RPM 30
#define PAIR_MIN 180
#define CM31_MAXRPM 300
#include "../firmware/project/axis_sequence.h"
static k21_session s;
static float r[4];
static unsigned ms,seq;
static k21_output tick(unsigned dt,int renew,int done,int fault,int valid,int quiet,int closed){
    ms+=dt;seq+=renew;
    return k21_step(&s,ms,r,true,seq,done,fault,valid,quiet,closed);
}
#define next() tick(80,1,0,0,0,1,0)
static void idle(void){
    r[0]=r[2]=r[3]=0;r[1]=30;assert(!next().mode && s.phase==K_IDLE);
}
static void start_pair(void){
    idle();r[1]=240;r[2]=1;assert(!next().mode);
    r[0]=1;assert(!next().mode);assert(next().mode==CALIBRATE);
}
int main(void){
    r[0]=1;r[1]=30;assert(!next().mode && s.phase==K_TRIP);
    idle();r[0]=1;assert(!next().mode);
    assert(!tick(1,0,0,0,0,1,0).mode);
    assert(next().mode==PHYSICAL);
    assert(!tick(400,0,0,0,0,1,0).mode && s.phase==K_TRIP);
    assert(!next().mode);
    start_pair();assert(!tick(1,1,1,0,0,1,0).mode && s.phase==K_TRIP);
    start_pair();assert(!tick(1,1,0,1,0,1,0).mode && s.phase==K_TRIP);
    start_pair();r[2]=0;assert(!next().mode && s.phase==K_TRIP);
    start_pair();assert(!tick(1,1,1,0,1,0,0).mode && s.phase==K_SETTLE);
    assert(!tick(320,1,0,0,1,0,0).mode);
    assert(!tick(299,1,0,0,1,1,0).mode);
    assert(tick(2,1,0,0,1,1,0).mode==DYNO);
    r[1]=300;r[3]=.2f;
    assert(tick(80,1,0,0,1,0,1).amps==.2f);
    r[2]=0;assert(!tick(80,1,0,0,1,0,1).amps);
    r[3]=NAN;assert(!tick(80,1,0,0,1,0,1).mode);
    idle();r[0]=1;assert(!next().mode);assert(next().mode==PHYSICAL);
    assert(!tick(80,1,1,0,0,1,0).mode && !next().mode);
    idle();r[0]=1;assert(!next().mode);
    assert(!tick(401,1,0,0,0,1,0).mode && s.phase==K_TRIP);
    start_pair();assert(!tick(80,1,1,0,1,1,0).mode);
    for(int i=0;i<26;i++)assert(!tick(80,1,0,0,1,0,0).mode);
    assert(s.phase==K_TRIP);
    idle();r[1]=300;r[0]=1;assert(!next().mode && !next().mode);
    assert(s.phase==K_TRIP);
    idle();r[0]=1;r[3]=.01f;assert(!next().mode && s.phase==K_TRIP);
    idle();r[0]=1;assert(!next().mode);assert(next().mode==PHYSICAL);
    assert(!tick(1,0,1,0,0,0,0).mode && s.phase==K_FINISHED);
    r[0]=0;assert(!tick(1,1,0,0,0,0,0).mode && s.phase==K_STOPPING);
    idle();assert(s.phase==K_IDLE);
    puts("KINCO SEQUENCE PASS");
}
