/* CMFOC3.1 interleaved M1 speed and M2 torque control. */
#include "axis.h"
#include "cm31_scheduler.h"
#include "bsp_board.h"
#include "bsp_pwm_adc.h"
#include "enc_abz.h"
#include "cm31_config.h"
#include "CM31_M1_FOC.h"
#include "CM31_M2_FOC.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

#include "CM31_M1_SMO.h"
#include "CM31_M2_SMO.h"
#include "profile.h"
static const profile_t disabled_profile={0};
static volatile profile_t selected;
#define use_smo (selected.id==2)
#define DRIVE(axis,field) (use_smo ? CM31_##axis##_SMO_##field : CM31_##axis##_FOC_##field)
#define PI_F 3.141592654f
#define DT 0.00005f
#define CPR CM31_CPR
#define PP CM31_POLEPAIRS
#define EL_RAD (2.0f*PI_F*PP/CPR)
#define U DRIVE(M1,U.Signals)

enum { OFF, VIRTUAL, PHYSICAL, CONTINUOUS, CALIBRATE, DYNO };
enum { IDLE=1, ALIGN=3, SWEEP=4, CLOSED=8, DONE=9, TRIP=10 };
enum { ADC_BAD=1, BUS_BAD, PHASE_OC, DRIVER, TIMING, ALIGN_BAD, ENCODER, SPEED, LEASE, BAD_VALUE, THERMAL };
volatile uint32_t adc_count;
static volatile struct {
    float mode, rpm, lease, load;
    uint32_t update, renew;
} cmd;
static volatile struct {
    uint32_t state, fault, peak, mode, z, calibrated, offset_u, offset_v;
    int32_t count, direction;
    float bus, ia, ib, rpm, actual_rpm, id, iq, iqref, sim_ia;
} mon;
static uint32_t start_count, last_count, align_count, last_z, age, stalled;
static float dyno_speed;
static float ref, sim_d, sim_q, sim_theta, sim_rad, last_lease;
static bool armed, session_ready;
static uint32_t bad_bus;

static void stop(uint32_t reason);
/* M2 executes on the interleaved ADC0 event. Its independent ERT instance
 * receives signed iq directly. Calibration moves M2 alone, with M1 off. */
static struct {
    uint32_t ticks, prev, zero, sweep, at_m1, anchor, anchor1, offsetU, offsetV;
    int32_t count, orient, shaft;
    float ia, ib, speed, iq, id, request;
    bool active, valid;
} load;

static void load_disable(void)
{
    bsp_bridge_disable(1);
    load.active=false;
    load.request=0;
}

/* Sweep a quarter electrical turn into the reference before measuring
   the half-turn. Breaks the static anti-aligned equilibrium. 250 ms
   bias, 600 ms approach, 250 ms settle. No change to watchdog time. */
static float seat_angle(uint32_t tick)
{
    float x=fminf(1.0f,fmaxf(0.0f,((float)tick-5000.0f)/12000.0f));
    return -0.5f*PI_F*(1.0f-x*x*(3.0f-2.0f*x));
}

static void load_sample(const bsp_adc_sample_t *s)
{
    cm31_sample(1,s,load.offsetU,load.offsetV);
    uint32_t count=(uint32_t)CM31_Read_Y.Count;
    load.count=(int32_t)count;
    if(++load.ticks%20U==0){
        int32_t diff=(int32_t)(count-load.prev);
        load.prev=count;
        load.speed+=0.3f*(diff*(60000.0f/CPR)-load.speed);
    }
    if(load.ticks<=256){
        load.offsetU+=s->raw_u; load.offsetV+=s->raw_v;
        if(load.ticks==256){
            load.offsetU=(load.offsetU+128)/256;
            load.offsetV=(load.offsetV+128)/256;
        }
        return;
    }
    load.ia=CM31_Read_Y.Physical[0];
    load.ib=CM31_Read_Y.Physical[1];
    bool cal=mon.mode==CALIBRATE;
    if(!armed || cmd.mode!=mon.mode || (!cal && (mon.mode!=DYNO || mon.state!=CLOSED))){
        load_disable();
        bsp_bridge_set_duties(1,.5f,.5f,.5f);
        load.id=load.iq=0;
        return;
    }
    if(!bsp_fault_pin_is_ok() || !(GPIO_ISTAT(GPIOA)&GPIO_PIN_6) || bsp_bridge_brk_flag_get(1) ||
       (load.active && !bsp_bridge_is_poen_active(1))){stop(DRIVER);return;}
    if(load.offsetU<1700 || load.offsetU>2400 || load.offsetV<1700 || load.offsetV>2400){stop(ADC_BAD);return;}
    if(s->interval_ticks<BSP_CORE_HZ/25000U || s->interval_ticks>3U*(BSP_CORE_HZ/50000U)){stop(TIMING);return;}
    const float trip=(!cal && cmd.rpm==1200)?CM31_FASTBRAKETRIPA:(!cal && cmd.rpm==600)?CM31_BRAKETRIPA:CM31_TRIPA;
    if(fabsf(load.ia)>=trip || fabsf(load.ib)>=trip || fabsf(load.ia+load.ib)>=trip){stop(PHASE_OC);return;}
    if(bsp_temp_get_c10(1)<0 || bsp_temp_get_c10(1)>750){stop(THERMAL);return;}
    if(mon.bus<22 || mon.bus>25.5f){stop(BUS_BAD);return;}
    if(fabsf(load.speed)>(cal?110.0f:fmaxf(110,ref+75))){stop(SPEED);return;}
    float theta=0,id=0,iq=0;
    if(cal){
        id=CM31_ALIGNA*fminf(1,age/12000.0f)*fmaxf(0,fminf(1,(32-fabsf(load.speed))/22));
        if(age<22000){
            theta=seat_angle(age);
            load.sweep=count;
            if(age==21999 && (load.id<0.24f || fabsf(load.speed)>10)){stop(ALIGN_BAD);return;}
        }else{
            mon.state=SWEEP;
            theta=PI_F*fminf(1,(age-22000)/23000.0f);
            if(age>=50000){
                int32_t delta=(int32_t)(count-load.sweep);
                if(abs(delta)<920 || abs(delta)>2290 || fabsf(load.speed)>12 || load.id<0.25f){stop(ENCODER);return;}
                load.orient=delta>0?1:-1;load.zero=count;load.valid=true;
                stop(0);return;
            }
        }
    }else{
        const bool fast=cmd.rpm==1200;
        const bool high=fast || cmd.rpm==600;
        if(!load.valid || !(cmd.load>=0 && cmd.load<=(fast?(float)CM31_FASTBRAKEA:high?(float)CM31_BRAKEMAXA:.20f))){stop(BAD_VALUE);return;}
        int32_t d1=mon.direction*(int32_t)((uint32_t)mon.count-load.anchor1);
        int32_t d2=load.shaft*(int32_t)(count-load.anchor);
        if(abs(d1-d2)>90 || (!load.active && fabsf(load.speed)>15)){stop(ENCODER);return;}
        theta=PI_F+EL_RAD*(load.orient*((int32_t)(count-load.zero)%CPR));
    if(use_smo){
        if(high && cmd.load>0 && (fabsf(mon.sim_ia-mon.rpm)>35 || ref<cmd.rpm-1 || fabsf(mon.rpm-ref)>50 || mon.bus>25)){stop(BAD_VALUE);return;}
    }else{
        if(high && cmd.load>0 && (ref<cmd.rpm-1 || fabsf(mon.rpm-ref)>50 || mon.bus>25)){stop(BAD_VALUE);return;}
    }
        float target=(mon.rpm>150 && ref>=180 && fabsf(mon.rpm-ref)<50)?cmd.load:0;
        float step=fast?DT*CM31_FASTSLEW:high?DT*CM31_BRAKESLEW:.001f;
        load.request+=fmaxf(-step,fminf(step,target-load.request));
        iq=-load.shaft*load.orient*load.request;
    }
    float *u=DRIVE(M2,U.Signals);
    u[0]=load.ia;u[1]=load.ib;u[2]=mon.bus;u[3]=theta;u[4]=0;u[5]=iq;u[6]=id;u[7]=0;u[8]=1;
    DRIVE(M2,step());
    load.id=DRIVE(M2,Y.CurrentDQ)[0];
    load.iq=DRIVE(M2,Y.CurrentDQ)[1]*(cal?1:-load.shaft*load.orient);
    float *d=DRIVE(M2,Y.DutyABC);
    for(unsigned i=0;i<3;i++){if(!(d[i]>=.124f && d[i]<=.876f)){stop(BAD_VALUE);return;}}
    if(!cm31_submit(1,d)){stop(TIMING);return;}
    if(!load.active){bsp_bridge_enable(1);load.active=true;}
}

void axis_off(void)
{
    __disable_irq();
    cmd.mode=0; cmd.lease=0; cmd.rpm=0; cmd.renew=0;
    bsp_bridge_disable_all();
    armed=false; session_ready=false;
    selected=disabled_profile;load.valid=false;load.active=false;cmd.load=0;
    __enable_irq();
}
void axis_command(float mode,float rpm,float lease,float amps,const float profile[3])
{
    __disable_irq();
    uint32_t now=bsp_millis();
#ifdef CM31_NO_DRIVE
    if(!(mode==0 || mode==1) || lease!=0 || amps!=0){
        stop(BAD_VALUE);cmd.mode=0;__enable_irq();return;
    }
#endif
    profile_t next={profile[0],profile[1],profile[2]};
    bool idle=!armed && cmd.mode==0 && mode==0 && lease==0 && amps==0;
    /* Same virtual controller only. Never hot-switch algorithms or tune a live bridge. */
    bool tuning=armed && cmd.mode==1 && mon.mode==1 && mode==1 && lease==0 && amps==0 &&
        selected.id!=0 && selected.id==next.id;
    profile_result action=profile_check(selected,next,idle || tuning);
    if(action==REJECT || (action==APPLY && !(fabsf(mon.actual_rpm)<3 && fabsf(load.speed)<3))){
        stop(BAD_VALUE);
        selected=disabled_profile;
        load.valid=false;
        cmd.mode=mode;
        __enable_irq();
        return;
    }
    if(action==APPLY){
        load.valid=false;
        selected=next;
        if(use_smo){
            CM31_M1_SMO_Kp=next.kp;
            CM31_M1_SMO_Ki=next.ki*0.001f;
        }else if(next.id==1){
            CM31_M1_FOC_Kp=next.kp;
            CM31_M1_FOC_Ki=next.ki*0.001f;
        }
    }
    if (lease!=cmd.lease) {cmd.renew=now;}
    cmd.lease=lease; cmd.rpm=rpm; cmd.update=now;
    cmd.load=amps;
    if (mode<2 || (armed && mode!=mon.mode)) {bsp_bridge_disable_all();}
    cmd.mode=mode;
    __enable_irq();
}
static void stop(uint32_t reason)
{
    bsp_bridge_disable_all();
    load_disable();
    bsp_bridge_set_zero_duties(0);
    if (!mon.fault) {mon.fault=reason;}
    mon.state=mon.fault?TRIP:DONE;
    armed=false;
    session_ready=false;
}
static void reset_foc(void)
{
    DRIVE(M1,initialize());
    sim_d=sim_q=sim_rad=sim_theta=ref=0;
    mon.peak=mon.id=mon.iq=mon.iqref=mon.sim_ia=0;
    age=stalled=bad_bus=0;
}
static void virtual_motor(float s,float c)
{
    float a=DRIVE(M1,Y.DutyABC)[0], b=DRIVE(M1,Y.DutyABC)[1], d=DRIVE(M1,Y.DutyABC)[2];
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
        if (!(cmd.rpm>0 && cmd.rpm<=CM31_MAXRPM && (cmd.rpm<=600 || mon.mode==DYNO))) {stop(BAD_VALUE);return;}
        if(use_smo && mon.mode!=CALIBRATE && cmd.rpm<250){stop(BAD_VALUE);return;}
        if (mon.mode==DYNO && (!((cmd.rpm>=180 && cmd.rpm<=300) || cmd.rpm==600 || cmd.rpm==1200) || age>=200000)){stop(age>=200000?0:BAD_VALUE);return;}
        if (mon.mode==PHYSICAL && age>=20U*CM31_TRIALMS) {stop(0);return;}
        if (!bsp_fault_pin_is_ok() || !(GPIO_ISTAT(GPIOB)&GPIO_PIN_12) || bsp_bridge_brk_flag_get(0) ||
            (mon.mode!=CALIBRATE && age>0 && !bsp_bridge_is_poen_active(0))) {stop(DRIVER);return;}
        if (!(mon.bus>=22 && mon.bus<=26)) {
            if (age==0 || ++bad_bus>=3 || mon.bus>27 || mon.bus<20){stop(BUS_BAD);return;}
        } else {bad_bus=0;}
        const bool dyno=mon.mode==DYNO && mon.state==CLOSED;
        const float trip=(dyno && cmd.rpm==1200)?CM31_FASTTRIPA:(dyno && cmd.rpm==600)?CM31_DYNOTRIPA:CM31_TRIPA;
        if (fabsf(mon.ia)>=trip || fabsf(mon.ib)>=trip ||
            fabsf(mon.ia+mon.ib)>=trip) {stop(PHASE_OC);return;}
        /* Limit follows the ramp. Preserve the original alignment envelope. */
        float ceiling=fmaxf(110.0f,ref+75.0f);
        if (fabsf(mon.actual_rpm)>ceiling || (mon.mode==PHYSICAL && abs((int32_t)(count-start_count))>CPR*31)) {stop(SPEED);return;}
        if (bsp_temp_get_c10(0)>750 || bsp_temp_get_c10(0)<0) {stop(THERMAL);return;}
        if(mon.mode==CALIBRATE){
            if(age>=51000){stop(TIMING);return;}
            mon.rpm=mon.actual_rpm;
            age++;return;
        }
        /* 1.10 s ramp/hold on d. Move the d-axis by 180 electrical degrees
           to measure sign, then capture a second zero before closing speed. */
        if(age<22000) {
            theta=seat_angle(age);
            idref=(float)CM31_ALIGNA*fminf(1,age/12000.0f);
            if(age==21999) {
                if(mon.id<0.24f || fabsf(mon.iq)>0.16f || fabsf(mon.actual_rpm)>10){stop(ALIGN_BAD);return;}
                align_count=count;load.at_m1=(uint32_t)load.count;
            }
        } else if(age<50000) {
            mon.state=SWEEP; idref=(float)CM31_ALIGNA;
            theta=PI_F*fminf(1,(age-22000)/23000.0f);
            if(age==49999) {
                int32_t delta=(int32_t)(count-align_count);
                if(abs(delta)<920 || abs(delta)>2290 || fabsf(mon.actual_rpm)>12 || mon.id<0.25f){stop(ENCODER);return;}
                mon.direction=delta>0?1:-1; align_count=count;
                if(mon.mode==DYNO){
                    int32_t other=(int32_t)((uint32_t)load.count-load.at_m1);
                    if(!load.valid || abs(abs(other)-abs(delta))>80){stop(ENCODER);return;}
                    load.shaft=other>0?1:-1;
                    load.anchor=(uint32_t)load.count;load.anchor1=count;
                }
            }
        } else {
            mon.state=CLOSED;
            theta=use_smo ? PI_F : PI_F+EL_RAD*(float)(mon.direction*((int32_t)(count-align_count)%CPR));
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
        U[2]=24; mon.rpm=sim_rad*(60/(2*PI_F));
        if(!use_smo){mon.sim_ia=U[0];}
    }
    bool closed=mon.state==CLOSED;
    /* Slow initial torque transfer, then 340 rpm/s, including deceleration. */
    float change=real?(age<56000U?0.005f:0.017f):0.01f;
    if(closed){ref+=fmaxf(-change,fminf(change,cmd.rpm-ref));}
    U[3]=(use_smo && !real)?0:theta; U[4]=use_smo?0:mon.rpm;
    U[5]=ref; U[6]=idref; U[7]=closed; U[8]=1;
    DRIVE(M1,step());
    if(use_smo){
        mon.sim_ia=CM31_M1_SMO_Y.Estimate;
        if(real && closed && ref>=CM31_SMOTAKEOVER && !(fabsf(CM31_M1_SMO_Y.Estimate-mon.rpm)<65.0f)){stop(12);return;}
    }
    mon.id=DRIVE(M1,Y.CurrentDQ)[0]; mon.iq=DRIVE(M1,Y.CurrentDQ)[1]; mon.iqref=DRIVE(M1,Y.IqRefA);
    for(unsigned i=0;i<3;i++) {
        if(!(DRIVE(M1,Y.DutyABC)[i]>=0.124f && DRIVE(M1,Y.DutyABC)[i]<=0.876f)){stop(BAD_VALUE);return;}
    }
    if(real){
        if(!cm31_submit(0,DRIVE(M1,Y.DutyABC))){stop(TIMING);return;}
        if(!age){bsp_bridge_enable(0);}
    } else {virtual_motor(s,c);}
    if(age<1000000U || mon.mode!=CONTINUOUS){age++;}
}

static void sample(unsigned axis,const bsp_adc_sample_t *s)
{
    if(axis!=0){load_sample(s);return;}
    static uint32_t last_load;
    bool stale=(last_load==load.ticks);last_load=load.ticks;
    if(armed && mon.mode>=CALIBRATE && stale){stop(TIMING);return;}
    uint32_t entry=bsp_dwt_cycles();
    cm31_sample(0,s,mon.offset_u,mon.offset_v);
    uint32_t count=(uint32_t)CM31_Read_Y.Count;
    mon.count=(int32_t)count;
    mon.z=CM31_Read_Y.Index;
    mon.bus=CM31_Read_Y.Physical[2];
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
    mon.ia=CM31_Read_Y.Physical[0];
    mon.ib=CM31_Read_Y.Physical[1];
    if(cmd.mode==0) {
        if(armed){stop(0);}
        bsp_bridge_set_duties(0,0.5f,0.5f,0.5f);
        mon.state=IDLE;mon.mode=0;mon.fault=0;mon.rpm=mon.actual_rpm;
        mon.id=mon.iq=mon.iqref=mon.sim_ia=0;
        last_lease=cmd.lease;
        session_ready=(selected.id!=0 && cmd.lease==0 && cmd.load==0);
        return;
    }
    if(!armed){
        if(!session_ready){return;}
        if(cmd.mode>=2 && cmd.lease==last_lease){return;}
        session_ready=false;
        if(!(cmd.mode>=1 && cmd.mode<=5 && cmd.mode==(int)cmd.mode)){stop(BAD_VALUE);return;}
        if(cmd.mode>=2 && (fabsf(mon.actual_rpm)>3 || fabsf(mon.ia)>0.1f || fabsf(mon.ib)>0.1f)){stop(ALIGN_BAD);return;}
        if(cmd.mode>=CALIBRATE){
            if(load.ticks<256 || fabsf(load.speed)>3 || fabsf(load.ia)>.1f || fabsf(load.ib)>.1f ||
                cmd.load!=0 || (cmd.mode==DYNO && !load.valid)){stop(ALIGN_BAD);return;}
            if(cmd.mode==CALIBRATE){load.valid=false;}
            DRIVE(M2,initialize());
        }
        dyno_speed=cmd.rpm; reset_foc(); start_count=count;last_z=mon.z;
        mon.mode=(uint32_t)cmd.mode;mon.direction=1;
        mon.state=mon.mode>=PHYSICAL?ALIGN:CLOSED;
        armed=true;
    }
    if(mon.mode==DYNO && cmd.rpm!=dyno_speed){stop(BAD_VALUE);return;}
    if(cmd.mode!=(float)mon.mode || !(cmd.rpm>=0 && cmd.rpm<=CM31_MAXRPM)){stop(BAD_VALUE);return;}
    if(mon.mode>=PHYSICAL && (s->interval_ticks<BSP_CORE_HZ/25000U || s->interval_ticks>3U*(BSP_CORE_HZ/50000U) ||
        (mon.mode==PHYSICAL && mon.z-last_z>32U))){stop(TIMING);return;}
    run_step(mon.mode>=PHYSICAL,count);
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
    v[15]=mon.peak*(1.0e6f/BSP_CORE_HZ);v[19]=mon.sim_ia;
    v[20]=load.count; v[21]=load.speed; v[22]=load.request; v[23]=load.iq; v[24]=load.id; v[25]=load.valid;
    v[26]=selected.id; v[27]=selected.kp; v[28]=selected.ki;
    __enable_irq();
}
void axis_init(void)
{
    CM31_Read_initialize();CM31_Write_initialize();
    enc_abz_ensure_init(0);enc_abz_ensure_init(1);
    bsp_pwm_adc_init(sample,20000,500);
    bsp_bridge_disable_all();
    bsp_pwm_start_m1();
}
