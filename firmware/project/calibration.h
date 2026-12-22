#pragma once
/* Single writer (foreground), single reader (ADC IRQ). Generated slots are
 * exported single globals of CM31_Task, not copies of its parameter values. */
#define CM31_DEFINE_SLOTS
#include "cm31_params.h"
#if CM31_COUNT > 0
static uint32_t applied;
static int status;
static float defaults[CM31_COUNT];
static bool captured;

static void reset_calibration(void)
{
    for(unsigned i=0;i<CM31_COUNT;i++){
        if(!captured)defaults[i]=*slots[i];
        *slots[i]=defaults[i];
    }
    captured=true;applied=0;status=0;
}
void project_feedback(float *v)
{
    v[0]=(float)status;v[1]=(float)CM31_SCHEMA;v[2]=(float)applied;
    for(unsigned i=0;i<24;i++)v[i+3]=i<CM31_COUNT?*slots[i]:0;
#ifdef CM31_WATCH
    uint32_t mask=__get_PRIMASK();
    __disable_irq();
    cm31_watch(v);
    if(!mask)__enable_irq();
#endif
}
void project_calibrate(const float *packet)
{
    float p[28];
    memcpy(p,packet,sizeof p);
    if(p[0]==0 && p[1]==0)return;
    if(p[0]!=(float)CM31_SCHEMA){status=-1;return;}
    if(!(p[1]>=1 && p[1]<=16777215 && (float)(uint32_t)p[1]==p[1])){status=-2;return;}
    const uint32_t seq=(uint32_t)p[1];
    if(seq==applied && status==1)return;
    const unsigned char *bytes=(const unsigned char *)p;
    uint32_t a=1,b=0;
    for(unsigned i=0;i<26*sizeof(float);i++){
        a=(a+bytes[i])%65521U;
        b=(b+a)%65521U;
    }
    if(p[26]!=(float)a || p[27]!=(float)b){status=-2;return;}
    if(seq==applied){status=1;return;}
    for(unsigned i=0;i<CM31_COUNT;i++){
        if(!(p[i+2]>=limits[i][0] && p[i+2]<=limits[i][1])){status=-3;return;}
    }
#ifdef CM31_ABZ_AXES
    /* Bounds always refer to boot values, never the last write. */
    for(unsigned i=0;i<CM31_COUNT;i++){
#if defined(CM31_NATIVE_ABZ) && defined(CM31_PI_PERCENT)
        _Static_assert(CM31_PI_PERCENT>=1 && CM31_PI_PERCENT<=10,"PI percentage");
        const float delta=fabsf(defaults[i])*(CM31_PI_PERCENT/100.0f);
        if(!(p[i+2]>=defaults[i]-delta && p[i+2]<=defaults[i]+delta)){status=-3;return;}
#else
        if(p[i+2]!=defaults[i]){status=-3;return;}
#endif
    }
#endif
    __disable_irq();
    for(unsigned i=0;i<CM31_COUNT;i++)*slots[i]=p[i+2];
    __enable_irq();
    applied=seq;status=1;
}
#else
static void reset_calibration(void){}
#endif
