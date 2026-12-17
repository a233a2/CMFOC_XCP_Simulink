#pragma once
#include <stdbool.h>
extern int writes,window,last_axis;
typedef struct {int raw_u,raw_v,vbus_raw,adc_pair_ok,interval_ticks;} bsp_adc_sample_t;
#define bsp_bridge_disable_all()
#define bsp_bridge_disable(x)
#define bsp_bridge_enable(x) mexErrMsgTxt("Unexpected PWM enable")
#define bsp_bridge_set_duties(a,b,c,d) do{writes++;last_axis=(a);}while(0)
#define bsp_bridge_set_zero_duties(a)
#define bsp_bridge_is_poen_active(a) false
#define bsp_bridge_brk_flag_get(a) false
#define bsp_bridge_check_write_window(a,b,c) window
#define bsp_pwm_adc_init(a,b,c)
#define bsp_pwm_start_m1()
