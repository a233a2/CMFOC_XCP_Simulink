extern void mexErrMsgTxt(const char *);
extern int mexPrintf(const char *,...);
#include "enc_abz.h"
#include "../firmware/project/task.c"
int writes,window=1,last_axis,led;
mock_diag g_abz_diag[2];
int32_t counts[2]={123,456};
#define CHECK(x) do{if(!(x))mexErrMsgTxt(#x);}while(0)
void test_irq(void)
{
    float tune[4]={2,3,1,10},out[12];
    bsp_adc_sample_t frame={2048,2048,2400,1,9600};
    axis_init();project_start();project_request(tune);
    for(unsigned n=0;n<256;++n)sample(AXIS_INDEX,&frame);
    for(unsigned n=0;n<CARRIER/1000;++n){
        sample(1-AXIS_INDEX,&frame);sample(AXIS_INDEX,&frame);
    }
    axis_snapshot(out);
    CHECK(out[0]==7 && fabsf(out[6]-24)<1e-4f && out[7]==counts[AXIS_INDEX]);
    CHECK(out[8]==TASK_HZ/1000 && out[11]==1);
    tune[1]=4;
    project_request(tune);
    for(unsigned n=0;n<CARRIER/TASK_HZ;++n)sample(AXIS_INDEX,&frame);
    axis_snapshot(out);CHECK(out[0]==9 && out[2]==4);
    tune[1]=(float)NAN;project_request(tune);
    for(unsigned n=0;n<CARRIER/TASK_HZ;++n)sample(AXIS_INDEX,&frame);
    axis_snapshot(out);CHECK(out[0]==9 && !writes);
    frame.adc_pair_ok=0;sample(AXIS_INDEX,&frame);
    axis_snapshot(out);CHECK(out[11]==-1);
    axis_off();CHECK(!running);
    mexPrintf("PROJECT IRQ PASS M%u %u Hz 7 -> 9, NaN rejected\n",1+AXIS_INDEX,TASK_HZ);
}
