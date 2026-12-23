#include <assert.h>
#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include "../firmware/project/as_tracker.h"
#define CM31_TRIALMS 5500
#define PAIR_MS 10000
#include "../firmware/project/run_policy.h"
#define SINGLE_RPM 30
#define PAIR_MIN 180
#define CM31_MAXRPM 300
#define LOAD_MAX 0.2f
#define PAIR_ALLOWED 0
enum { PHYSICAL=2,CALIBRATE=4,DYNO=5 };
#include "../firmware/project/axis_sequence.h"
static uint32_t word(unsigned seq,unsigned angle){
    return (seq<<24)|(32u<<16)|(angle&4095u);
}
int main(void){
    cm31_tracker t={0};
    assert(!cm31_track(&t,0));
    for(unsigned i=1;i<=8;i++)assert(cm31_track(&t,word(i,4091+i))==(i==8));
    assert(t.count==4099);
    assert(cm31_track(&t,word(9,4095)) && t.count==4095);
    for(int i=0;i<59;i++)assert(cm31_track(&t,word(9,4095)));
    assert(!cm31_track(&t,word(9,4095)));
    for(int i=10;i<18;i++)cm31_track(&t,word(i,1000));
    assert(!cm31_track(&t,word(18,2100)));
    assert(!cm31_track(&t,(19u<<24)|(64u<<16)));
    assert(!cm31_track(&t,(20u<<24)|(40u<<16)));
    assert(phase_add(0,1,UINT32_MAX,10000)==2);
    assert(phase_add(0,UINT32_MAX,1,10000)==9998);
    assert(phase_add(4095,0,UINT32_MAX,4096)==0);
    assert(next_age(1000000)==1000000);
    assert(!trial_end(false,109999) && !trial_end(true,199999));
    assert(trial_end(false,110000)==!CM31_CONTINUOUS);
    assert(trial_end(true,200000)==!CM31_CONTINUOUS);
    k21_session s={0};float r[4]={0,30,0,0};
    uint32_t now=UINT32_MAX-200;
    for(unsigned i=0;i<1000000;i++,now+=80){
        if(i==1)r[0]=1;
        k21_output out=k21_step(&s,now,r,true,1+i%65535,false,false,false,i<3,i>=3);
        assert(out.mode==(i<2?0:PHYSICAL));
    }
    assert(!k21_step(&s,now+401,r,true,1,false,false,false,true,true).mode && s.phase==K_TRIP);
    assert(!k21_step(&s,now+402,r,true,2,false,false,false,true,true).mode);
    puts("tracker / duration / rollover / lease PASS");
}
