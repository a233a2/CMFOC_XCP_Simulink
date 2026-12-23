/* Offline test. Run the generated controllers and production supervisor against
 * a simulated surface PMSM, converting commanded duty back to phase voltages.
 * The fixture replaces only board I/O. No debugger or serial port is used. */
#include <assert.h>
#include <stdio.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#define BSP_CORE_HZ 192000000u
#define BSP_OFFSET_SAMPLES 256
#define BSP_PHASE_A_PER_COUNT (-3.3f/(4095.f*20.f*.010f))
#define BSP_BUS_MV_PER_COUNT (3300.f*13.4f/4095.f)
#define CM31_AS_DRIVE
#define CM31_NATIVE_ABZ
#define CM31_ABZ_AXES
#define __enable_irq() ((void)0)
#define __disable_irq() ((void)0)
#define __get_PRIMASK() 0
#define TIMER_CNT(x) 0
#define GPIO_ISTAT(x) 65535
#define GPIO_PIN_6 64
#define GPIO_PIN_12 4096
#define bsp_bridge_brk_flag_get(a) false
#define bsp_fault_pin_is_ok() true
#define bsp_bridge_check_write_window(a,b,c) true
#define bsp_temp_get_c10(a) 250
#define bsp_pwm_adc_init(a,b,c) ((void)0)
#define bsp_pwm_start_m1() ((void)0)
#define bsp_dwt_cycles() 0
typedef struct {unsigned interval_ticks,raw_u,raw_v,vbus_raw;bool adc_pair_ok;} bsp_adc_sample_t;
static uint32_t step,word;
static bool pwm;
static float duty[3];
static void bsp_bridge_disable_all(void){pwm=false;}
static void bsp_bridge_disable(int i){if(!i)pwm=false;}
static void bsp_bridge_enable(int i){assert(i==0);pwm=true;}
static void bsp_bridge_set_zero_duties(int i){(void)i;}
static void bsp_bridge_set_duties(int i,float a,float b,float c){
    assert(i==0);duty[0]=a;duty[1]=b;duty[2]=c;
}
#define bsp_bridge_is_poen_active(i) pwm
#define bsp_millis() (step/20u)
#define cm31_m1_word() word
#include "../firmware/project/abz_drive.c"
int main(int argc,char **argv){
    double angle=argc>1?atof(argv[1]):0,omega=0,id=0,iq=0,mean=0;
    int sign=argc>2?atoi(argv[2]):1;
    unsigned seq=0;
    bsp_adc_sample_t s={9600,2048,2048,2223,true};
    float r[4]={0,30,0,0};
    project_start();
    for(step=0;step<240100;step++){
        if(step%20==0){
            if(step<240000){
                seq=seq%255+1;
                int raw=(int)round(sign*angle*4096/(2*M_PI));
                word=(seq<<24)|(32u<<16)|(raw&4095);
            }
            if(step%1600==0){status=1;applied++;}
            if(step>=4000)r[0]=1;
            project_request(r);
        }
        double c=cos(7*angle),sn=sin(7*angle);
        double a=c*id-sn*iq,b=sn*id+c*iq;
        s.raw_u=lround(2048+a/BSP_PHASE_A_PER_COUNT);
        s.raw_v=lround(2048+(-.5*a+.8660254*b)/BSP_PHASE_A_PER_COUNT);
        sample(0,&s);
        if(argc>3 && atoi(argv[3]) && step%1000==0)printf("%.2f a %.3f rpm %.2f/%.2f iq %.3f id %.3f ref %.2f\n",step*DT,angle,omega*30/M_PI,mon.rpm,iq,id,ref);
        if(step<240000 && (mon.fault || latched)){
            printf("failed t=%.4f fault=%u latch=%u speed=%.2f actual=%.2f iq=%.3f id=%.3f\n",step*DT,mon.fault,latched,mon.actual_rpm,omega*30/M_PI,iq,id);return 1;
        }
        if(!CM31_CONTINUOUS && step==4800u+20u*CM31_TRIALMS){
            assert(!pwm && mon.state==DONE && !armed);
            printf("timed stop at %u active ticks\n",step-4800u);
            return 0;
        }
        if(step>=240000 && mon.fault==ENCODER){
            printf("12 s mean(last second) %.3f rpm, stale trip after %u ticks\n",mean,step-240000);
            assert(!pwm && fabs(mean-30)<1 && step<=240060);return 0;
        }
        double va=pwm?8*(2*duty[0]-duty[1]-duty[2]):0;
        double vb=pwm?24*(duty[1]-duty[2])/sqrt(3):0;
        double di=(c*va+sn*vb-7.8*id+7*omega*.00425*iq)/.00425;
        double dq=(-sn*va+c*vb-7.8*iq-7*omega*(.00425*id+.0055))/.00425;
        id+=di*DT;iq+=dq*DT;
        omega+=DT*(1.5*7*.0055*iq-1.5e-5*omega)/2.5e-6;
        angle+=omega*DT;
        if(step>=220000 && step<240000)mean+=omega*30/M_PI/20000;
        if(step==239999)assert(pwm && mon.state==CLOSED);
    }
    return 2;
}
