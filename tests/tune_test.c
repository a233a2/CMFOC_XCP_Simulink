extern void mexErrMsgTxt(const char *);
extern int mexPrintf(const char *,...);
#include "enc_abz.h"
#include "../firmware/project/task.c"
int writes,window=1,last_axis,led;
mock_diag g_abz_diag[2];
int32_t counts[2];
#define CHECK(x) do{if(!(x))mexErrMsgTxt(#x);}while(0)
static void run(float rpm,float load,int ticks)
{
    bsp_adc_sample_t frame={2048,2048,2400,1,9600};
    float request[4]={rpm,load,0,24};
    project_request(request);
    for(int i=0;i<ticks;i++)sample(AXIS_INDEX,&frame);
}
static void record(float *trace,int first,int end,float rpm,float load)
{
    float v[12];
    for(int i=first;i<end;i++){
        run(rpm,load,20);axis_snapshot(v);
        trace[i]=v[3];trace[2500+i]=v[5];trace[5000+i]=v[1];trace[7500+i]=v[2];
    }
}
void test_tune(const float *good,const float *bad,float *trace)
{
    float reply[27],out[12],partial[28];
    axis_init();project_start();
    run(60,0,256);record(trace,0,1000,60,0);axis_snapshot(out);
    CHECK(fabsf(out[3]-60)<1 && out[11]==1);
    float original=Tune_SpeedKp;
    float first=Tune_CurrentKid;
    memcpy(partial,good,sizeof partial);
    partial[0]+=1;project_calibrate(partial);project_feedback(reply);
    CHECK(reply[0]==-1 && Tune_CurrentKid==first);
    partial[0]=good[0];partial[2]+=1;project_calibrate(partial);project_feedback(reply);
    CHECK(reply[0]==-2 && Tune_SpeedKp==original);
    project_calibrate(bad);project_feedback(reply);
    CHECK(reply[0]==-3 && Tune_CurrentKid==first && Tune_SpeedKp==original);
    project_calibrate(good);project_feedback(reply);
    CHECK(reply[0]==1 && reply[1]==good[0] && reply[2]==good[1]);
    for(int j=0;j<CM31_COUNT;j++)CHECK(reply[3+j]==good[2+j]);
    CHECK(Tune_SpeedKp!=original && Tune_CurrentKid!=first);
    record(trace,1000,1500,120,0);record(trace,1500,2500,120,0.005f);axis_snapshot(out);
    mexPrintf("VIRTUAL FOC %.4f rpm, iq %.5f A, load %.4f Nm\n",out[3],out[1],out[6]);
    CHECK(fabsf(out[3]-120)<1 && out[1]>0 && !writes && out[11]==1);
    axis_off();project_start();project_feedback(reply);
    CHECK(reply[0]==0 && reply[2]==0 && Tune_SpeedKp==original && Tune_CurrentKid==first);
    mexPrintf("CALIBRATION PASS: schema, partial write, bounds, commit and reset\n");
}
