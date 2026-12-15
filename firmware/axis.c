/* CMFOC3.1 M1 only. ADC1/2 -> Simulink ERT -> guarded TIMER0 update.
 * M2 gate pins stay GPIO low. Virtual mode uses the same ERT step but no PWM. */
#include "axis.h"
#include "bsp_board.h"
#include "bsp_pwm_adc.h"
#include "enc_abz.h"
#include "cm31_config.h"
#include "CM31_M1_FOC.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define PI_F 3.141592654f
#define DT 0.00005f
#define CPR CM31_CPR
#define PP CM31_POLEPAIRS
#define EL_RAD (2.0f*PI_F*PP/CPR)
#define U CM31_M1_FOC_U.Signals
#define Y CM31_M1_FOC_Y
enum { OFF, VIRTUAL, PHYSICAL };
enum { IDLE=1, ALIGN=3, SWEEP=4, CLOSED=8, DONE=9, TRIP=10 };
enum { ADC_BAD=1, BUS_BAD, PHASE_OC, DRIVER, TIMING, ALIGN_BAD, ENCODER, SPEED, LEASE, BAD_VALUE, THERMAL };
volatile uint32_t adc_count;
static volatile struct {
    float mode, rpm, lease;
    uint32_t update, renew;
} cmd;
static volatile struct {
    uint32_t state, fault, peak, mode, z, calibrated, offset_u, offset_v;
    int32_t count, direction;
    float bus, ia, ib, rpm, actual_rpm, id, iq, iqref, sim_ia;
} mon;
static uint32_t start_count, last_count, align_count, last_z, age, stalled;
static float ref, sim_d, sim_q, sim_theta, sim_rad, last_lease;
static bool armed, session_ready;
static uint32_t bad_bus;

void axis_off(void)
{
    __disable_irq();
    cmd.mode=0; cmd.lease=0; cmd.rpm=0; cmd.renew=0;
    bsp_bridge_disable_all();
    armed=false; session_ready=false;
    __enable_irq();
}
void axis_command(float mode,float rpm,float lease)
{
    __disable_irq();
    uint32_t now=bsp_millis();
    if (lease!=cmd.lease) {cmd.renew=now;}
    cmd.lease=lease; cmd.rpm=rpm; cmd.update=now;
    if (mode!=2) {bsp_bridge_disable(0);}
    cmd.mode=mode;
    __enable_irq();
}
static void stop(uint32_t reason)
{
    bsp_bridge_disable_all();
    bsp_bridge_set_zero_duties(0);
    if (!mon.fault) {mon.fault=reason;}
    mon.state=mon.fault?TRIP:DONE;
    armed=false;
    session_ready=false;
}
static void reset_foc(void)
{
    CM31_M1_FOC_initialize();
    sim_d=sim_q=sim_rad=sim_theta=ref=0;
    mon.peak=mon.id=mon.iq=mon.iqref=mon.sim_ia=0;
    age=stalled=bad_bus=0;
}
static void virtual_motor(float s,float c)
{
    float a=Y.DutyABC[0], b=Y.DutyABC[1], d=Y.DutyABC[2];
    float alpha=8.0f*(2*a-b-d), beta=13.85640646f*(b-d);
    float vd=alpha*c+beta*s, vq=beta*c-alpha*s;
    float w=sim_rad*PP;
    float id=sim_d,iq=sim_q;
    sim_d+=DT/(float)CM31_LD*(vd-(float)CM31_RS*id+w*(float)CM31_LQ*iq);
    sim_q+=DT/(float)CM31_LQ*(vq-(float)CM31_RS*iq-w*((float)CM31_LD*id+(float)CM31_FLUX));
    float torque=1.5f*PP*((float)CM31_FLUX+((float)CM31_LD-(float)CM31_LQ)*id)*iq;
    sim_rad+=DT/(float)CM31_INERTIA*(torque-(float)CM31_DRAG*sim_rad);
    sim_theta+=DT*w;
    if(sim_theta>PI_F){sim_theta-=2*PI_F;}
    if(sim_theta< -PI_F){sim_theta+=2*PI_F;}
}

static void run_step(bool real, uint32_t count)
{
    float theta=0, idref=0, c=1, s=0;
    if (real) {
        uint32_t now=bsp_millis();
        if (now-cmd.update>40 || now-cmd.renew>400 || !(cmd.lease>=1 && cmd.lease<=65535)) {stop(LEASE);return;}
        if (!(cmd.rpm>0 && cmd.rpm<=CM31_MAXRPM)) {stop(BAD_VALUE);return;}
        if (age>=20U*CM31_TRIALMS) {stop(0);return;}
        if (!bsp_fault_pin_is_ok() || !(GPIO_ISTAT(GPIOB)&GPIO_PIN_12) || bsp_bridge_brk_flag_get(0) ||
            (age>0 && !bsp_bridge_is_poen_active(0))) {stop(DRIVER);return;}
        if (!(mon.bus>=22 && mon.bus<=26)) {
            if (age==0 || ++bad_bus>=3 || mon.bus>27 || mon.bus<20){stop(BUS_BAD);return;}
        } else {bad_bus=0;}
        if (fabsf(mon.ia)>=CM31_TRIPA || fabsf(mon.ib)>=CM31_TRIPA ||
            fabsf(mon.ia+mon.ib)>=CM31_TRIPA) {stop(PHASE_OC);return;}
        /* Limit follows the ramp. Preserve the original alignment envelope. */
        float ceiling=fmaxf(110.0f,ref+75.0f);
        if (fabsf(mon.actual_rpm)>ceiling || abs((int32_t)(count-start_count))>CPR*31) {stop(SPEED);return;}
        if (bsp_temp_get_c10(0)>750 || bsp_temp_get_c10(0)<0) {stop(THERMAL);return;}
        /* 1.10 s ramp/hold on d. Move the d-axis by 180 electrical degrees
           to measure sign, then capture a second zero before closing speed. */
        if(age<22000) {
            idref=(float)CM31_ALIGNA*fminf(1,age/12000.0f);
            if(age==21999) {
                if(mon.id<0.24f || fabsf(mon.iq)>0.16f || fabsf(mon.actual_rpm)>10){stop(ALIGN_BAD);return;}
                align_count=count;
            }
        } else if(age<50000) {
            mon.state=SWEEP; idref=(float)CM31_ALIGNA;
            theta=PI_F*fminf(1,(age-22000)/23000.0f);
            if(age==49999) {
                int32_t delta=(int32_t)(count-align_count);
                if(abs(delta)<920 || abs(delta)>2290 || fabsf(mon.actual_rpm)>12 || mon.id<0.25f){stop(ENCODER);return;}
                mon.direction=delta>0?1:-1; align_count=count;
            }
        } else {
            mon.state=CLOSED;
            theta=PI_F+EL_RAD*(float)(mon.direction*((int32_t)(count-align_count)%CPR));
            idref=(float)CM31_ALIGNA*fmaxf(0,1-(age-50000)/4000.0f);
            if (ref>12 && (mon.rpm<2 || fabsf(mon.rpm-ref)>30)) {
                if(++stalled>5000){stop(ENCODER);return;}
            } else {stalled=0;}
        }
        /* Before the sign is known, use speed magnitude only. Remove
           synchronizing torque at 32 rpm instead of forcing a moving shaft. */
        if (mon.state!=CLOSED) {
            float limit=(32.0f-fabsf(mon.actual_rpm))/22.0f;
            idref*=fmaxf(0.0f,fminf(1.0f,limit));
        }
        mon.rpm=mon.direction*mon.actual_rpm;
        U[0]=mon.ia; U[1]=mon.ib; U[2]=mon.bus;
    } else {
        theta=sim_theta; c=cosf(theta); s=sinf(theta);
        U[0]=c*sim_d-s*sim_q;
        U[1]=-0.5f*U[0]+0.8660254f*(s*sim_d+c*sim_q);
        U[2]=24; mon.sim_ia=U[0]; mon.rpm=sim_rad*(60/(2*PI_F));
    }
    bool closed=mon.state==CLOSED;
    /* Slow initial torque transfer, then 340 rpm/s, including deceleration. */
    float change=real?(age<56000U?0.005f:0.017f):0.01f;
    if(closed){ref+=fmaxf(-change,fminf(change,cmd.rpm-ref));}
    U[3]=theta; U[4]=mon.rpm; U[5]=ref; U[6]=idref; U[7]=closed; U[8]=1;
    CM31_M1_FOC_step();
    mon.id=Y.CurrentDQ[0]; mon.iq=Y.CurrentDQ[1]; mon.iqref=Y.IqRefA;
    for(unsigned i=0;i<3;i++) {
        if(!(Y.DutyABC[i]>=0.22f && Y.DutyABC[i]<=0.78f)){stop(BAD_VALUE);return;}
    }
    if(real){
        if(!bsp_bridge_check_write_window(0,NULL,NULL)){stop(TIMING);return;}
        bsp_bridge_set_duties(0,Y.DutyABC[0],Y.DutyABC[1],Y.DutyABC[2]);
        if(!age){bsp_bridge_enable(0);}
    } else {virtual_motor(s,c);}
    age++;
}

static void sample(unsigned axis,const bsp_adc_sample_t *s)
{
    if(axis!=0){return;}
    uint32_t entry=bsp_dwt_cycles();
    uint32_t count=TIMER_CNT(TIMER1);
    mon.count=(int32_t)count;
    mon.z=g_abz_diag[0].z_pulses;
    mon.bus=s->vbus_raw*(BSP_BUS_MV_PER_COUNT*0.001f);
    adc_count++;
    if(adc_count%20==0){
        int32_t diff=(int32_t)(count-last_count);
        last_count=count;
        mon.actual_rpm+=0.30f*((float)diff*(60000.0f/CPR)-mon.actual_rpm);
    }
    if(!s->adc_pair_ok){stop(ADC_BAD);return;}
    if(mon.calibrated<BSP_OFFSET_SAMPLES){
        mon.offset_u+=s->raw_u;mon.offset_v+=s->raw_v;
        if(++mon.calibrated==BSP_OFFSET_SAMPLES){
            mon.offset_u=(mon.offset_u+128)/256;mon.offset_v=(mon.offset_v+128)/256;
        }
        return;
    }
    if(mon.offset_u<1700 || mon.offset_u>2400 || mon.offset_v<1700 || mon.offset_v>2400){stop(ADC_BAD);return;}
    mon.ia=((float)s->raw_u-mon.offset_u)*BSP_PHASE_A_PER_COUNT;
    mon.ib=((float)s->raw_v-mon.offset_v)*BSP_PHASE_A_PER_COUNT;
    if(cmd.mode==0) {
        if(armed){stop(0);}
        bsp_bridge_set_duties(0,0.5f,0.5f,0.5f);
        mon.state=IDLE;mon.mode=0;mon.fault=0;mon.rpm=mon.actual_rpm;
        mon.id=mon.iq=mon.iqref=mon.sim_ia=0;
        last_lease=cmd.lease;
        session_ready=(cmd.lease==0);
        return;
    }
    if(!armed){
        if(!session_ready){return;}
        if(cmd.mode==2 && cmd.lease==last_lease){return;}
        session_ready=false;
        if(cmd.mode!=1 && cmd.mode!=2){stop(BAD_VALUE);return;}
        if(cmd.mode==2 && (fabsf(mon.actual_rpm)>3 || fabsf(mon.ia)>0.1f || fabsf(mon.ib)>0.1f)){stop(ALIGN_BAD);return;}
        reset_foc(); start_count=count;last_z=mon.z;
        mon.mode=(uint32_t)cmd.mode;mon.direction=1;
        mon.state=mon.mode==PHYSICAL?ALIGN:CLOSED;
        armed=true;
    }
    if(cmd.mode!=(float)mon.mode || !(cmd.rpm>=0 && cmd.rpm<=CM31_MAXRPM)){stop(BAD_VALUE);return;}
    if(mon.mode==PHYSICAL && (s->interval_ticks<8000 || s->interval_ticks>12000 ||
        mon.z-last_z>32U)){stop(TIMING);return;}
    run_step(mon.mode==PHYSICAL,count);
    const uint32_t elapsed=bsp_dwt_cycles()-entry;
    if(elapsed>mon.peak){mon.peak=elapsed;}
}

void axis_snapshot(float *v)
{
    __disable_irq();
    v[0]=mon.mode;v[1]=cmd.rpm;v[2]=mon.rpm;v[3]=mon.actual_rpm;
    v[4]=mon.count;v[5]=mon.z;v[6]=mon.bus;v[7]=mon.ia;v[8]=mon.ib;
    v[9]=mon.id;v[10]=mon.iq;v[11]=mon.iqref;v[12]=mon.state;v[13]=mon.fault;
    v[14]=(bsp_bridge_is_poen_active(0)?1:0)+
        (((RCU_APB2EN & RCU_APB2EN_TIMER7EN)!=0 && bsp_bridge_is_poen_active(1))?2:0);
    v[15]=mon.peak*0.005f;v[19]=mon.sim_ia;
    __enable_irq();
}
void axis_init(void)
{
    enc_abz_ensure_init(0);
    bsp_pwm_adc_init(sample,20000,500);
    bsp_bridge_disable_all();
    bsp_pwm_start_m1();
}
