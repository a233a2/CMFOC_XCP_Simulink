/* Independent diagnostic project. The panel owns XCP, the ADC IRQ owns Fast. */
#ifndef CM31_NO_DRIVE
#error Standalone projects require bridge-disabled firmware
#endif
#include "axis.h"
#include "bsp_board.h"
#include "bsp_pwm_adc.h"
#include "enc_abz.h"
#include "cm31_config.h"
#include "CM31_Task.h"
#include <math.h>
#include <string.h>
#include "calibration.h"
typedef char check_tune_width[sizeof(CM31_Task_U.Tune)==4*sizeof(float)?1:-1];
typedef char check_data_width[sizeof(CM31_Task_Y.Data)==8*sizeof(float)?1:-1];
extern void cm31_sample(unsigned,const bsp_adc_sample_t *,uint32_t,uint32_t);
volatile uint32_t adc_count;
static volatile bool running;
static uint32_t count,peak,late,cal,u,v,divider;
static int valid;
static void sample(unsigned axis,const bsp_adc_sample_t *s)
{
    if(axis!=AXIS_INDEX)return;
    ++adc_count;
    if(!running)return;
    const uint32_t start=bsp_dwt_cycles();
    if(!s->adc_pair_ok){valid=-1;return;}
    if(cal<BSP_OFFSET_SAMPLES){
        u+=s->raw_u;v+=s->raw_v;
        if(++cal==BSP_OFFSET_SAMPLES){
            u=(u+128U)/256U;v=(v+128U)/256U;
        }
        return;
    }
    if(u<1700 || u>2400 || v<1700 || v>2400){valid=-1;return;}
    if(++divider<CARRIER/TASK_HZ)return;
    divider=0;
    cm31_sample(axis,s,u,v);
    ++count;valid=1;
    const uint32_t elapsed=bsp_dwt_cycles()-start;
    if(elapsed>peak)peak=elapsed;
    if(elapsed>=BSP_CORE_HZ/CARRIER){
        ++late;valid=-2;running=false;
    }
}
void axis_init(void)
{
    enc_abz_ensure_init(0);enc_abz_ensure_init(1);
    bsp_pwm_adc_init(sample,CARRIER,DEAD_NS);
    bsp_bridge_disable_all();bsp_pwm_start_m1();
}
void axis_off(void)
{
    running=false;bsp_bridge_disable_all();
}
void project_start(void)
{
    axis_off();
    count=peak=late=cal=u=v=divider=0;valid=0;
    memset(&CM31_Task_U,0,sizeof CM31_Task_U);
    memset(&CM31_Task_Y,0,sizeof CM31_Task_Y);
#if defined(CM31_M1_AS5600) || defined(CM31_DUAL_VIRTUAL)
    /* ERT assumes zeroed BSS on entry. Clear the latched trip and PI history
       before each new host session with both bridges still disabled. */
    memset(&CM31_Task_DW,0,sizeof CM31_Task_DW);
#endif
#ifdef CM31_DUAL_VIRTUAL
    memset(&CM31_Task_M->Timing,0,sizeof CM31_Task_M->Timing);
#endif
    reset_calibration();
    CM31_Task_initialize();
    running=true;
}
void project_request(const float *r)
{
    for(unsigned i=0;i<4;i++)if(!isfinite(r[i]))return;
    __disable_irq();
    memcpy(CM31_Task_U.Tune,r,4*sizeof(float));
    __enable_irq();
}
void axis_snapshot(float *data)
{
    __disable_irq();
    memcpy(data,CM31_Task_Y.Data,8*sizeof(float));
    data[8]=(float)count;data[9]=peak*(1e6f/BSP_CORE_HZ);
    data[10]=(float)late;data[11]=(float)valid;
    __enable_irq();
}
