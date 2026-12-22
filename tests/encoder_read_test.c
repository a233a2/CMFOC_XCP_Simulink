#include <assert.h>
#include <stdint.h>
#include <stdbool.h>
#include <stdio.h>
#define CM31_NO_DRIVE
#define CM31_ENCODER_OFFSET 16
static unsigned reads;
static void cm31_as_window(bool idle){(void)idle;}
static void cm31_as_close(void){}
static uint32_t cm31_as5600(unsigned axis){
    assert(axis==1+reads%2);
    return ++reads==1 ? (32u<<16)|1024u : reads==2 ? (64u<<16) : (40u<<16)|100u;
}
#include "../firmware/project/encoder_read.h"
int main(void){
    float data[4];
    encoder_read(data,1);assert(data[0]==-1 && data[3]==128);
    encoder_read(data,10);assert(data[0]==90 && data[1]==32);
    encoder_read(data,19);assert(reads==1);
    encoder_read(data,20);assert(data[2]==-1 && data[3]==64 && data[0]==90);
    encoder_read(data,30);assert(data[0]==-1 && data[1]==40);
    reads=0;encoder_read(data,80);assert(data[3]==128 && data[0]==90);
    reads=0;encoder_reset(81);encoder_read(data,81);assert(data[3]==128 && data[0]==90);
    puts("AS5600 polling PASS");
}
