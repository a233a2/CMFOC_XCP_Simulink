#pragma once
#include "bsp_pwm_adc.h"
#include "CM31_Read.h"
#include "CM31_Write.h"
/* Scheduler only. Both generated entry points run inside the same ADC IRQ. */
void cm31_sample(unsigned axis,const bsp_adc_sample_t *sample,uint32_t offset_u,uint32_t offset_v);
bool cm31_submit(unsigned axis,const float duty[3]);
