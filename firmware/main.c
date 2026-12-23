#include "bsp_board.h"
#include "bsp_pwm_adc.h"
#include "axis.h"
#include "cm31_as5600.h"
#ifdef CM31_PROJECT
#include "project_model.h"
#include "cm31_params.h"
#ifdef CM31_ENCODER_OFFSET
#include "project/encoder_read.h"
#endif
#if CM31_COUNT > 0
#include <string.h>
_Static_assert(sizeof(PROJECT_INPUT.Applied)==27*sizeof(float),"Applied width");
_Static_assert(sizeof(OUT.Packet)==28*sizeof(float),"Packet width");
void project_calibrate(const float *packet);
void project_feedback(float *v);
#endif
_Static_assert(sizeof(PROJECT_INPUT.Board)==12*sizeof(float),"Board width");
_Static_assert(sizeof(OUT.Request)==4*sizeof(float),"Request width");
#else
#include "CM31_M1_XCP.h"
#endif
#include "ext_mode.h"
#include "xcp_platform_custom.h"
#include <stddef.h>

#ifndef CM31_PROJECT
#define XCP_MODEL CM31_M1_XCP_M
#define PARAM CM31_M1_XCP_P
#define OUT CM31_M1_XCP_Y
#endif
extern volatile uint32_t cmfoc3_uart_rx_errors, cmfoc3_uart_rx_overflows;
extern volatile uint32_t cmfoc3_uart_tx_drain_timeouts, cmfoc3_uart_rx_frame_errors;
volatile uint32_t steps, missed, rejected, submitted, last_error, sessions, phase;
static uint32_t tick, last_adc, last_feed, temp_time;
static bool active, pending;
static extmodeSimulationTime_T daq_time;

static void fatal(void)
{
    __disable_irq();
    bsp_bridge_disable_all();
    bsp_motor_gpios_safe_off();
    for(;;){__NOP();}
}
void HardFault_Handler(void){fatal();}
void MemManage_Handler(void){fatal();}
void BusFault_Handler(void){fatal();}
void UsageFault_Handler(void){fatal();}
void NMI_Handler(void){fatal();}

static void service(void)
{
    uint32_t now=bsp_millis();
    if(now-last_feed>=5 && last_adc!=adc_count){
        last_adc=adc_count;last_feed=now;bsp_board_watchdog_feed();
    }
    if(now-temp_time>=100){bsp_temp_update_10hz();temp_time=now;}
    if(!active || now==tick){return;}
    missed+=now-tick-1;tick=now;
    daq_time=rtmGetT(XCP_MODEL);
#ifdef CM31_PROJECT
#if defined(CM31_M1_AS5600) || defined(CM31_AS_DRIVE)
    cm31_m1_poll();
#endif
    axis_snapshot(PROJECT_INPUT.Board);
#if CM31_COUNT > 0
    project_feedback(PROJECT_INPUT.Applied);
#ifdef CM31_ENCODER_OFFSET
    encoder_read(PROJECT_INPUT.Applied + CM31_ENCODER_OFFSET,now);
#endif
#endif
    cm31_as_window(true);
    PROJECT_STEP();
    cm31_as_close();
    project_request(OUT.Request);
#if CM31_COUNT > 0
    project_calibrate(OUT.Packet);
#endif
#else
    float *v=CM31_M1_XCP_U.Board;
    axis_snapshot(v);
    v[16]=cmfoc3_uart_rx_errors+cmfoc3_uart_rx_overflows+cmfoc3_uart_rx_frame_errors+
        cmfoc3_uart_tx_drain_timeouts+rejected+missed;
    /* In idle only, channel 20 is the active-low LED pin readback. */
    if(v[0]==0){v[19]=(GPIO_ISTAT(BSP_LED_PORT)&BSP_LED_PIN)?0.0f:1.0f;}
    v[17]=steps;v[18]=OUT.EchoCmd;
    cm31_as_window(v[0]==0 && v[14]==0 && PARAM.Mode_Value==0);
    CM31_M1_XCP_step();
    cm31_as_close();
    axis_command(OUT.ModeCmd,OUT.SpeedCmd,OUT.LeaseCmd,OUT.LoadCmd,OUT.ProfileCmd);
#endif
    /* Every XCP step produces one DAQ sample. Count unserved events. */
    if(pending){rejected++;}
    ++steps;
    pending=true;
}
void cmfoc3_xcp_sleep(uint32_T sec,uint32_T us)
{
    uint64_t left=(uint64_t)sec*BSP_CORE_HZ+(uint64_t)us*(BSP_CORE_HZ/1000000U);
    while(left){
        uint32_t n=left>INT32_MAX?INT32_MAX:(uint32_t)left;
        uint32_t start=bsp_dwt_cycles();
        while(bsp_dwt_cycles()-start<n){service();}
        left-=n;
    }
}
static void check(extmodeErrorCode_T s)
{
    if(s!=EXTMODE_SUCCESS && s!=EXTMODE_EMPTY && s!=EXTMODE_BUSY){last_error=(uint32_t)s;}
}
int main(void)
{
    bsp_board_early_init();
    if(!bsp_board_clock_and_timers_init(NULL)){fatal();}
    phase=1;
    axis_init();
    if(!bsp_board_watchdog_init()){fatal();}
    for(;;){
        axis_off();
        bsp_led_off();
#ifdef CM31_PROJECT
#if defined(CM31_ABZ_AXES) || defined(CM31_DUAL_VIRTUAL)
        PROJECT_PARAMS.M1_Enable_Value=PROJECT_PARAMS.M2_Enable_Value=0;
        memset(&XCP_MODEL->Timing,0,sizeof XCP_MODEL->Timing);
#endif
        PROJECT_INIT();
#if CM31_COUNT > 0
        memset(PROJECT_PARAMS.Calibration_Value,0,sizeof PROJECT_PARAMS.Calibration_Value);
#endif
#if !defined(CM31_M1_AS5600) && !defined(CM31_AS_DRIVE)
        project_start();
#endif
#else
        PARAM.LED2_Value=0;PARAM.ASPort_Value=0;
        cm31_as_window(false);
        PARAM.LoadA_Value=0;PARAM.Mode_Value=0;PARAM.Lease_Value=0;PARAM.Speedrpm_Value=30;PARAM.Testword_Value=0;
        for(int i=0;i<3;i++){PARAM.Profile_Value[i]=0;}
        CM31_M1_XCP_initialize();
#endif
        if(extmodeInit(XCP_MODEL->extModeInfo,&rtmGetTFinal(XCP_MODEL))!=EXTMODE_SUCCESS){fatal();}
        phase=2;
        check(extmodeWaitForHostRequest(EXTMODE_WAIT_FOREVER));
#if defined(CM31_M1_AS5600) || defined(CM31_AS_DRIVE)
        /* Start the sensor watchdog only after the host starts servicing J5. */
        cm31_m1_reset();
        project_start();
#endif
#if defined(CM31_ENCODER_OFFSET) && !defined(CM31_READ_ABZ)
        encoder_reset(bsp_millis());
#endif
        sessions++;phase=3;
        steps=missed=submitted=rejected=0;
        tick=bsp_millis()-1;active=true;pending=false;
        while(!extmodeStopRequested() && !extmodeSimulationComplete() &&
             !rtmGetStopRequested(XCP_MODEL) && !rtmGetErrorStatus(XCP_MODEL)){
            service();
            if(pending){
                pending=false;
                extmodeErrorCode_T s=extmodeEvent(0,daq_time);
                if(s==EXTMODE_SUCCESS){submitted++;}else{rejected++;check(s);}
            }
            check(extmodeBackgroundRun());
        }
        active=false;axis_off();bsp_led_off();phase=4;
#ifdef CM31_PROJECT
        PROJECT_END();
#else
        CM31_M1_XCP_terminate();
#endif
        if(extmodeReset()!=EXTMODE_SUCCESS){fatal();}
    }
}
