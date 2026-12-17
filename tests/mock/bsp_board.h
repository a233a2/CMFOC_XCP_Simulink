#pragma once
#include <stdbool.h>
extern int led;
#define bsp_led_set(v) (led=(v))
#define inline __inline
#define __disable_irq()
#define __enable_irq()
#define GPIO_ISTAT(x) 1
#define GPIO_PIN_12 1
#define GPIO_PIN_6 1
#define RCU_APB2EN 1
#define RCU_APB2EN_TIMER7EN 1
#define TIMER_CNT(x) 0
#define BSP_CORE_HZ 192000000U
#define BSP_BUS_MV_PER_COUNT 10
#define BSP_PHASE_A_PER_COUNT 0.01f
#define BSP_OFFSET_SAMPLES 256
#define bsp_millis() 0
#define bsp_dwt_cycles() 0
#define bsp_fault_pin_is_ok() true
#define bsp_temp_get_c10(x) 250
