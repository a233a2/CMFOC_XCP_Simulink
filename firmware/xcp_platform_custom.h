#ifndef CMFOC3_XCP_PLATFORM_CUSTOM_H
#define CMFOC3_XCP_PLATFORM_CUSTOM_H

#include <stdint.h>
#include "rtwtypes.h"

/* The model and all XCP calls run in main. IRQs service only UART and the tick. */
#define XCP_MUTEX_DEFINE(lock) unsigned char lock
#define XCP_MUTEX_INIT(lock) ((void)(lock))
#define XCP_MUTEX_LOCK(lock) ((void)(lock))
#define XCP_MUTEX_UNLOCK(lock) ((void)(lock))

/* This project uses absolute addresses from the Cortex-M ELF. */
#define XCP_ADDRESS_GET(extension, address) \
    ((extension) == 0U ? (uint8_T *)(uintptr_t)(address) : (uint8_T *)0)

void cmfoc3_xcp_sleep(uint32_T seconds, uint32_T microseconds);
#ifdef CMFOC3_SENSORLESS_MODEL
void cmfoc3_service_supervisor(void);
#endif
#define XCP_SLEEP cmfoc3_xcp_sleep
#define XCP_PRINTF(...) ((void)0)

#endif
