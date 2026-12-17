#pragma once
#include <stdbool.h>
#include <math.h>

typedef struct { float id, kp, ki; } profile_t;
typedef enum { KEEP, APPLY, REJECT } profile_result;

/* Ki is in A/(rpm*s). Only one complete request is consumed per 1 ms event. */
static inline profile_result profile_check(profile_t old, profile_t next, bool idle)
{
    if (old.id==next.id && old.kp==next.kp && old.ki==next.ki)
        return old.id!=0 || idle ? KEEP : REJECT;
    if (!idle) return REJECT;
    if (next.id==0 && next.kp==0 && next.ki==0) return APPLY;
    if ((next.id==1 || next.id==2) && next.kp>0 && next.kp<=0.02f &&
        next.ki>0 && next.ki<=0.5f) return APPLY;
    return REJECT;
}
