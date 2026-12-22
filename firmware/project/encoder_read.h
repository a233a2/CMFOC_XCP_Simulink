#pragma once
#ifndef CM31_NO_DRIVE
#error Diagnostic encoder sampling requires both bridges disabled
#endif
#ifdef CM31_READ_ABZ
#include "axis_config.h"
#include "enc_abz.h"
#endif
_Static_assert(CM31_ENCODER_OFFSET+4<=27,"encoder frame overflow");
#ifndef CM31_READ_ABZ
static uint32_t last_read;
static unsigned next_bus;
static float sample_cache[4]={-1,128,-1,128};
static void encoder_reset(uint32_t now)
{
    cm31_as_window(false);
    last_read=now-10u;next_bus=0;
    sample_cache[0]=sample_cache[2]=-1;
    sample_cache[1]=sample_cache[3]=128;
}
#endif
static void encoder_read(float *v,uint32_t now)
{
#ifdef CM31_READ_ABZ
    (void)now;
    const int32_t cpr[2]={CPR,CPR2};
    for(unsigned i=0;i<2;i++){
        const int32_t raw=enc_abz_read_count(i);
        int32_t rem=raw%cpr[i];
        if(rem<0)rem+=cpr[i];
        v[2*i]=rem*(360.f/cpr[i]);
        v[2*i+1]=(float)raw;
    }
#else
    /* Alternate buses outside the ADC interrupt. Never present an invalid angle as zero. */
    if(now-last_read>30u)encoder_reset(now);
    if(now-last_read>=10u){
        last_read=now;
        cm31_as_window(true);
        uint32_t word=cm31_as5600(next_bus+1);
        cm31_as_close();
        uint32_t status=word>>16;
        sample_cache[2*next_bus]=status==32u?(word&4095u)*(360.f/4096.f):-1.f;
        sample_cache[2*next_bus+1]=(float)status;
        next_bus^=1u;
    }
    for(unsigned i=0;i<4;i++)v[i]=sample_cache[i];
#endif
}
