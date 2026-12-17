/* Compile the actual GD32 driver with scripted I2C registers. */
#include "bsp_board.h"
#include <stdint.h>
extern void mexErrMsgTxt(const char *);
extern int mexPrintf(const char *,...);
#define CHECK(x) do {if(!(x))mexErrMsgTxt(#x);}while(0)
static uint32_t stream[6], cursor, ms, cycles, irq, flags, busy, ctl[2], reg, bus;
static uint32_t *data(uint32_t dev)
{
    CHECK(cursor<6);
    bus=dev;
    return &stream[cursor++];
}
#undef bsp_millis
#undef bsp_dwt_cycles
#define bsp_millis() ms
#define bsp_dwt_cycles() (cycles+=192U)
#define __get_IPSR() irq
#define BSP_APB1_HZ 48000000U
#define I2C0 0
#define I2C1 1
#define RCU_I2C0 0
#define RCU_I2C1 1
#define RCU_I2C0RST 0
#define RCU_I2C1RST 1
#define GPIO_PIN_7 2
#define GPIO_PIN_10 4
#define GPIO_PIN_11 8
typedef int rcu_periph_enum,rcu_periph_reset_enum;
#define rcu_periph_clock_enable(a)
#define rcu_periph_reset_enable(a)
#define rcu_periph_reset_disable(a)
#define gpio_af_set(a,b,c)
#define gpio_mode_set(a,b,c,d)
#define gpio_output_options_set(a,b,c,d)
#define I2C_CTL0(x) ctl[x]
#define I2C_CTL1(x) reg
#define I2C_RT(x) reg
#define I2C_CKCFG(x) reg
#define I2C_CKCFG_FAST 128
#define I2C_CTL0_I2CEN 1
#define I2C_CTL0_ACKEN 2
#define I2C_CTL0_START 4
#define I2C_CTL0_STOP 8
#define I2C_STAT0(x) flags
#define I2C_STAT1(x) busy
#define I2C_STAT1_I2CBSY 1
#define I2C_STAT0_SBSEND 1
#define I2C_STAT0_ADDSEND 2
#define I2C_STAT0_BTC 4
#define I2C_STAT0_BERR 8
#define I2C_STAT0_LOSTARB 16
#define I2C_STAT0_AERR 32
#define I2C_STAT0_OUERR 64
#define I2C_DATA(x) (*data(x))
#include "../firmware/cm31_as5600.c"
void run_as5600(void)
{
    flags=7;stream[3]=32;stream[4]=0xfa;stream[5]=0xbc;
    cm31_as_window(false);
    CHECK(cm31_as5600(1)==AS_OFF && !cursor);
    cm31_as_window(true);irq=1;
    CHECK(cm31_as5600(1)==AS_OFF && !cursor);
    irq=0;
    CHECK(cm31_as5600(0)==AS_OFF && !cursor);
    CHECK(cm31_as5600(1)==0x200abc && cursor==6 && bus==0);
    CHECK(stream[0]==0x6c && stream[1]==0xb && stream[2]==0x6d);
    cm31_as_window(true);ms=9;
    CHECK(cm31_as5600(1)==0x200abc && cursor==6);
    cm31_as_window(true);
    CHECK(cm31_as5600(2)==AS_OFF);
    cm31_as_window(true);ms=10;cursor=0;
    CHECK(cm31_as5600(2)==0x200abc && bus==1);
    cm31_as_window(true);ms=20;busy=1;cycles=0;
    CHECK(cm31_as5600(2)==AS_ERROR && cycles<=AS_TIMEOUT+192);
    cm31_as_window(true);ms=30;busy=0;flags=I2C_STAT0_AERR;
    CHECK(cm31_as5600(2)==AS_ERROR);
    cm31_as_window(true);cm31_as_close();
    CHECK(cm31_as5600(2)==AS_OFF);
    mexPrintf("AS5600 BSP MOCK PASS\n");
}
