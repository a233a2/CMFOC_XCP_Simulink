#ifndef CM31_AS5600_H
#define CM31_AS5600_H
#include <stdint.h>
#include <stdbool.h>
/* Only the foreground panel may open a read window. */
void cm31_as_window(bool idle);
void cm31_as_close(void);
uint32_t cm31_as5600(uint8_t channel);
#endif
