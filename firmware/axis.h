#pragma once
#include <stdint.h>
void axis_init(void);
void axis_off(void);
void axis_command(float mode, float rpm, float lease,float amps,const float profile[3]);
void axis_snapshot(float *v);
extern volatile uint32_t adc_count;
