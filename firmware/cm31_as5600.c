#include "cm31_as5600.h"
#include "bsp_board.h"

/* J5 PB6/7 and J6 PB10/11. No sensor configuration writes or OTP commands. */
typedef struct {
    uint32_t dev;
    rcu_periph_enum clk;
    rcu_periph_reset_enum rst;
    uint32_t pins;
} bus_t;
static const bus_t buses[2]={
    {I2C0,RCU_I2C0,RCU_I2C0RST,GPIO_PIN_6|GPIO_PIN_7},
    {I2C1,RCU_I2C1,RCU_I2C1RST,GPIO_PIN_10|GPIO_PIN_11}
};
#define AS_ERROR (64U<<16)
#define AS_OFF   (128U<<16)
#define AS_TIMEOUT ((BSP_CORE_HZ/1000000U)*500U)
#define AS_ERRORS (I2C_STAT0_BERR|I2C_STAT0_LOSTARB|I2C_STAT0_AERR|I2C_STAT0_OUERR)
static bool allowed;
static uint8_t previous;
static uint32_t stamp,packet;

static void setup(const bus_t *b)
{
    rcu_periph_clock_enable(RCU_GPIOB);
    rcu_periph_clock_enable(b->clk);
    rcu_periph_reset_enable(b->rst);
    rcu_periph_reset_disable(b->rst);
    gpio_af_set(GPIOB,GPIO_AF_4,b->pins);
    gpio_output_options_set(GPIOB,GPIO_OTYPE_OD,GPIO_OSPEED_50MHZ,b->pins);
    gpio_mode_set(GPIOB,GPIO_MODE_AF,GPIO_PUPD_NONE,b->pins);
    const uint32_t mhz=BSP_APB1_HZ/1000000U;
    I2C_CTL1(b->dev)=mhz;
    I2C_RT(b->dev)=3U*mhz/10U+1U;
    I2C_CKCFG(b->dev)=I2C_CKCFG_FAST|((BSP_APB1_HZ+599999U)/600000U);
    I2C_CTL0(b->dev)=I2C_CTL0_I2CEN|I2C_CTL0_ACKEN;
}
static bool wait_flag(uint32_t dev,uint32_t flag,uint32_t start)
{
    while(bsp_dwt_cycles()-start<AS_TIMEOUT){
        const uint32_t s=I2C_STAT0(dev);
        if(s&AS_ERRORS)return false;
        if(s&flag)return true;
    }
    return false;
}
static bool address(uint32_t dev,uint32_t start,uint8_t rw)
{
    I2C_CTL0(dev)|=I2C_CTL0_START;
    if(!wait_flag(dev,I2C_STAT0_SBSEND,start))return false;
    I2C_DATA(dev)=(0x36U<<1)|rw;
    if(!wait_flag(dev,I2C_STAT0_ADDSEND,start))return false;
    (void)I2C_STAT0(dev);
    (void)I2C_STAT1(dev);
    return true;
}
/* Read STATUS + RAW_ANGLE in a single 3-byte burst. No polling in ADC IRQ. */
static uint32_t read_sample(uint32_t dev)
{
    const uint32_t start=bsp_dwt_cycles();
    while(I2C_STAT1(dev)&I2C_STAT1_I2CBSY){
        if(bsp_dwt_cycles()-start>=AS_TIMEOUT)return AS_ERROR;
    }
    I2C_CTL0(dev)|=I2C_CTL0_ACKEN;
    if(!address(dev,start,0))return AS_ERROR;
    I2C_DATA(dev)=0x0BU;
    if(!wait_flag(dev,I2C_STAT0_BTC,start)||!address(dev,start,1))return AS_ERROR;
    if(!wait_flag(dev,I2C_STAT0_BTC,start))return AS_ERROR;
    I2C_CTL0(dev)&=~I2C_CTL0_ACKEN;
    const uint32_t status=I2C_DATA(dev)&0x38U;
    if(!wait_flag(dev,I2C_STAT0_BTC,start))return AS_ERROR;
    I2C_CTL0(dev)|=I2C_CTL0_STOP;
    const uint32_t hi=I2C_DATA(dev)&15U;
    const uint32_t lo=I2C_DATA(dev)&255U;
    return (status<<16)|(hi<<8)|lo;
}
void cm31_as_window(bool idle)
{
    allowed=idle;
    if(!idle)previous=0;
}
void cm31_as_close(void){allowed=false;}
uint32_t cm31_as5600(uint8_t channel)
{
    if(!allowed || __get_IPSR())return AS_OFF;
    if(channel<1 || channel>2){previous=0;return AS_OFF;}
    allowed=false;
    const uint32_t now=bsp_millis();
    if(previous && now-stamp<10U)return previous==channel ? packet : AS_OFF;
    const bus_t *b=&buses[channel-1];
    if(previous!=channel)setup(b);
    stamp=now;
    previous=channel;
    packet=read_sample(b->dev);
    if(packet==AS_ERROR){
        I2C_CTL0(b->dev)|=I2C_CTL0_STOP;
        setup(b);
    }
    return packet;
}

#if defined(CM31_PROJECT) && (defined(CM31_NO_DRIVE) || defined(CM31_AS_DRIVE))
/* One foreground producer. The fast ADC task reads one aligned word. */
static volatile uint32_t m1_word;
uint32_t cm31_m1_word(void){return m1_word;}
static volatile float m1_observer_duty[3];
static uint8_t m1_seq;
void cm31_m1_reset(void)
{
    m1_seq=0;
    m1_word=0;
    setup(&buses[0]);
}
void cm31_m1_poll(void)
{
    const bus_t *b=&buses[0];
    uint32_t sample=read_sample(b->dev);
    if(sample==AS_ERROR){
        I2C_CTL0(b->dev)|=I2C_CTL0_STOP;
        setup(b);
    }
    if(++m1_seq==0)m1_seq=1;
    m1_word=((uint32_t)m1_seq<<24)|sample;
}
uint32_t cm31_m1_sample(float a,float b,float c)
{
    m1_observer_duty[0]=a;
    m1_observer_duty[1]=b;
    m1_observer_duty[2]=c;
    return m1_word;
}
#endif
