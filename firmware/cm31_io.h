#pragma once
#include <stdint.h>
/* Public Simulink block ABI. Channels are 1 and 2. */
void cm31_adc(uint8_t channel, float *phys);
int32_t cm31_count(uint8_t channel);
uint32_t cm31_index(uint8_t channel);
uint8_t cm31_pwm(uint8_t channel, float a, float b, float c);
void cm31_led(uint8_t state);
