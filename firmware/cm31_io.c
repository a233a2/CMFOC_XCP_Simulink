/* CMFOC 3.1 board services for Simulink-generated C. No bridge enable here. */
#include <stddef.h>
#include "cm31_io.h"
#ifdef CM31_PROJECT
#include "bsp_pwm_adc.h"
#include "CM31_Task.h"
#else
#include "cm31_scheduler.h"
#endif
#include "bsp_board.h"
#include "enc_abz.h"

static const bsp_adc_sample_t *frame;
static uint32_t zero_u,zero_v;
static uint8_t read_channel,write_channel;
#ifndef CM31_PROJECT
static bool committed;
#endif

void cm31_sample(unsigned axis,const bsp_adc_sample_t *sample,uint32_t offset_u,uint32_t offset_v)
{
    frame=sample;
    zero_u=offset_u;
    zero_v=offset_v;
    read_channel=axis<2 ? (uint8_t)(axis+1) : 0;
#ifdef CM31_PROJECT
    write_channel=read_channel;
#ifndef CM31_KINCO_BENCH
    CM31_Task_step();
#endif
    write_channel=0;
#else
    CM31_Read_U.Channel=read_channel;
    CM31_Read_step();
#endif
    read_channel=0;
    frame=NULL;
}

void cm31_adc(uint8_t channel,float *phys)
{
    if(!frame || !channel || channel!=read_channel){
        phys[0]=phys[1]=phys[2]=0;
        return;
    }
    phys[0]=((float)frame->raw_u-zero_u)*BSP_PHASE_A_PER_COUNT;
    phys[1]=((float)frame->raw_v-zero_v)*BSP_PHASE_A_PER_COUNT;
    phys[2]=frame->vbus_raw*(BSP_BUS_MV_PER_COUNT*0.001f);
}
int32_t cm31_count(uint8_t channel)
{
    return channel==1 || channel==2 ? enc_abz_read_count(channel-1U) : 0;
}
uint32_t cm31_index(uint8_t channel)
{
    return channel==1 || channel==2 ? g_abz_diag[channel-1U].z_pulses : 0;
}
void cm31_led(uint8_t state)
{
    bsp_led_set(state==1);
}

/* Only the protected path in axis.c may open one write window. */
#ifndef CM31_PROJECT
bool cm31_submit(unsigned axis,const float duty[3])
{
    if(axis>=2 || !duty){return false;}
    CM31_Write_U.Channel=(uint8_t)(axis+1);
    for(unsigned i=0;i<3;i++){CM31_Write_U.Duty[i]=duty[i];}
    committed=false;
    write_channel=CM31_Write_U.Channel;
    CM31_Write_step();
    write_channel=0;
    return committed && CM31_Write_Y.Accepted==1;
}
#endif
uint8_t cm31_pwm(uint8_t channel,float a,float b,float c)
{
    const uint8_t expected=write_channel;
    write_channel=0;
    if(!expected || channel!=expected){return 0;}
    if(!(a>=.124f && a<=.876f && b>=.124f && b<=.876f && c>=.124f && c<=.876f)){return 0;}
    const unsigned axis=channel-1U;
    if(!bsp_bridge_check_write_window(axis,NULL,NULL)){return 0;}
    bsp_bridge_set_duties(axis,a,b,c);
    #ifndef CM31_PROJECT
    committed=true;
    #endif
    return 1;
}
