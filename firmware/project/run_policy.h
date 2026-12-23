#pragma once
/* After startup, age is used only for elapsed-time comparisons. */
static inline uint32_t next_age(uint32_t ticks)
{
    return ticks>=1000000u ? 1000000u : ticks+1u;
}
static inline bool trial_end(bool pair,uint32_t ticks)
{
    return !CM31_CONTINUOUS && ticks>=20u*(pair?PAIR_MS:CM31_TRIALMS);
}
/* Keep electrical phase continuous across 32-bit timer wrap. */
static inline int phase_add(int pos,uint32_t now,uint32_t prev,int cpr)
{
    int64_t step=(int32_t)(now-prev);
    int64_t sum=pos+step;
    if(sum>=cpr)sum-=cpr;
    if(sum<0)sum+=cpr;
    return (sum>=0 && sum<cpr)?(int)sum:-1;
}
