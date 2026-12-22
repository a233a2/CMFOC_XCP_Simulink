#include <assert.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <math.h>
#include <stdio.h>
#define CM31_ABZ_AXES
#define CM31_NATIVE_ABZ
#define __disable_irq() ((void)0)
#define __enable_irq() ((void)0)
#include "../firmware/project/calibration.h"
static void send(unsigned seq,float a,float b){
    float p[28]={123,(float)seq,a,b};
    unsigned x=1,y=0;
    for(unsigned i=0;i<26*sizeof(float);i++){
        x=(x+((unsigned char*)p)[i])%65521u;y=(y+x)%65521u;
    }
    p[26]=(float)x;p[27]=(float)y;project_calibrate(p);
}
int main(void){
    reset_calibration();send(1,1,2);assert(status==1 && applied==1);
    send(2,1.04f,2.08f);
#ifdef CM31_PI_PERCENT
    assert(status==1 && applied==2 && kp==1.04f && ki==2.08f);
    send(3,1.01f,2.16f);
    assert(status==-3 && applied==2 && kp==1.04f && ki==2.08f);
    send(4,1.01f,NAN);assert(status==-3 && applied==2 && kp==1.04f);
#else
    assert(status==-3 && applied==1 && kp==1 && ki==2);
#endif
    reset_calibration();assert(kp==1 && ki==2 && !applied);
    puts("PI firmware PASS");
}
