#pragma once
#include <stdint.h>
#include <stdbool.h>
/* One aligned sample published by foreground, consumed at 20 kHz.
 * Never run an I2C transaction or busy-wait in the ADC interrupt. */
typedef struct {
    uint32_t count;
    uint16_t raw, age;
    uint8_t seq, good;
} cm31_tracker;
static inline bool cm31_track(cm31_tracker *t,uint32_t word)
{
    uint8_t seq=(uint8_t)(word>>24);
    if(!seq || ((word>>16)&255u)!=32u){
        t->good=0;t->seq=seq;return false;
    }
    if(t->seq==seq){
        if(t->age<1000u)t->age++;
        if(t->age>=60u)t->good=0;
        return t->good>=8u;
    }
    uint16_t raw=(uint16_t)(word&4095u);
    int delta=(int)((raw-t->raw+6144)&4095)-2048;
    t->seq=seq;t->age=0;t->raw=raw;
    if(!t->good){t->count=raw;t->good=1;return false;}
    if(delta>32 || delta< -32){t->good=0;return false;}
    t->count+=(uint32_t)delta;
    if(t->good<8u)t->good++;
    return t->good>=8u;
}
