extern void mexErrMsgTxt(const char *);
extern int mexPrintf(const char *,...);
#include "../firmware/axis.c"
#include "../firmware/cm31_io.h"
int writes,window=1,last_axis,led;
mock_diag g_abz_diag[2];
int32_t counts[2]={0,-20000001};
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
    bsp_adc_sample_t frame={2050,2045,2400,1,9600};
    float duty[]={.3f,.6f,.4f};
    g_abz_diag[1].z_pulses=73;
    cm31_sample(1,&frame,2048,2048);
    CHECK(CM31_Read_Y.Count==-20000001 && CM31_Read_Y.Index==73);
    counts[1]=0;
    CHECK(fabsf(CM31_Read_Y.Physical[0]-.02f)<1e-5f && fabsf(CM31_Read_Y.Physical[1]+.03f)<1e-5f);
    CHECK(fabsf(CM31_Read_Y.Physical[2]-24)<1e-4f);
    CHECK(!cm31_pwm(1,.3f,.6f,.4f) && !writes);
    CHECK(cm31_submit(1,duty) && last_axis==1 && writes==1);
    CHECK(!cm31_pwm(2,.3f,.6f,.4f));
    window=0;CHECK(!cm31_submit(0,duty));window=1;
    duty[0]=.9f;CHECK(!cm31_submit(1,duty));
    duty[0]=(float)NAN;CHECK(!cm31_submit(0,duty) && writes==1);
    CHECK(!cm31_submit(2,duty));
    cm31_led(1);CHECK(led);cm31_led(0);CHECK(!led);
    mexPrintf("BSP MOCK PASS\n");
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
        float tune[]={p[0],p[1]*.95f,p[2]*.95f};
        advance(2000,1,rpm,tune);axis_snapshot(v);
        CHECK(armed && !mon.fault && v[27]==tune[1] && v[28]==tune[2]);
        CHECK((i==1?CM31_M1_SMO_Kp:CM31_M1_FOC_Kp)==tune[1]);
        CHECK((i==1?CM31_M1_SMO_Ki:CM31_M1_FOC_Ki)==tune[2]*.001f);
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
