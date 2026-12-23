#ifndef CM31_AS5600_H
#define CM31_AS5600_H
#include <stdint.h>
#include <stdbool.h>
/* Only the foreground panel may open a read window. */
void cm31_as_window(bool idle);
void cm31_as_close(void);
uint32_t cm31_as5600(uint8_t channel);
#if defined(CM31_PROJECT) && (defined(CM31_NO_DRIVE) || defined(CM31_AS_DRIVE))
void cm31_m1_reset(void);
void cm31_m1_poll(void);
uint32_t cm31_m1_word(void);
uint32_t cm31_m1_sample(float a,float b,float c);
#endif
#endif
