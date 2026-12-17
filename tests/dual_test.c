extern void mexErrMsgTxt(const char *);
extern int mexPrintf(const char *,...);
#include "../firmware/axis.c"
#define CHECK(x) do { if(!(x)) mexErrMsgTxt(#x); } while(0)
static void advance(int steps, float mode,float rpm,float *p)
{
    bsp_adc_sample_t adc={2048,2048,2400,1,9600};
    int i;
    for(i=0;i<steps;i++){
        if(i%20==0) axis_command(mode,rpm,0,0,p);
        sample(1,&adc);sample(0,&adc);
    }
}
void run_dual(void)
{
    float a[]={1,.014f,.36f}, b[]={2,.007f,.22f}, z[]={0,0,0}, bad[]={2,.03f,.2f}, v[29];
    int i;
    axis_off();
    advance(400,0,0,z);
    advance(40,1,30,z);
    CHECK(!armed && mon.fault==BAD_VALUE);
    advance(40,0,0,bad);
    CHECK(!armed && !selected.id);
    for(i=0;i<3;i++){
        float *p=i==1?b:a;
        float rpm=i==1?300:30;
        advance(200,0,0,p);
        axis_snapshot(v);
        CHECK(v[26]==p[0] && v[27]==p[1] && v[28]==p[2]);
        advance(60000,1,rpm,p);
        mexPrintf("Virtual %.0f rpm -> %.3f, fault %u\n",rpm,mon.rpm,mon.fault);
        CHECK(armed && !mon.fault && fabsf(mon.rpm-rpm)<2);
        advance(40,1,rpm,i==1?a:b);
        CHECK(!armed && !selected.id && mon.fault==BAD_VALUE);
        advance(100,0,0,z);
    }
    a[1]=.012f;
    advance(100,0,0,a);
    CHECK(CM31_M1_FOC_Kp==a[1]);
    axis_off();
    CHECK(!selected.id && !armed);
}
