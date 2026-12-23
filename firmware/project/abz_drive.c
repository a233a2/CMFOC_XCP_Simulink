/* CMFOC3.1 interleaved M1 speed and M2 torque control. */
#include "axis.h"
#include "bsp_board.h"
#include "bsp_pwm_adc.h"
#include "enc_abz.h"
#include "cm31_config.h"
#include "CM31_Task.h"
#include "CM31_Load.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define PI_F 3.141592654f
#define DT 0.00005f
#include "calibration.h"
#include "axis_config.h"
#include "run_policy.h"
#ifdef CM31_AS_DRIVE
#include "cm31_as5600.h"
#include "as_tracker.h"
_Static_assert(CPR==4096 && !PAIR_ALLOWED,"AS5600 single axis only");
static cm31_tracker magnetic;
static volatile bool sensor_ready;
static unsigned seat_hold;
#endif
static uint32_t elapsed_ticks,travel_ticks,phase_prev,phase2_prev;
static int phase_pos,phase2_pos;
static int64_t coupling_error;
#define EL_RAD2 (2.0f*PI_F*PP2/CPR2)
#define EL_RAD (2.0f*PI_F*PP/CPR)
#define U CM31_Task_U.Signals
#define Y CM31_Task_Y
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
static volatile bool armed;
static bool session_ready;
static uint32_t bad_bus;

static void stop(uint32_t reason);
/* M2 executes on the interleaved ADC0 event. Its independent ERT instance
 * receives signed iq directly. Calibration moves M2 alone, with M1 off. */
static volatile struct {
    uint32_t ticks, prev, zero, sweep, at_m1, anchor, anchor1, offsetU, offsetV;
    int32_t count, orient, shaft;
    float ia, ib, speed, iq, id, request;
    bool active, valid;
} load;

static bool sweep_ok(int32_t delta,int counts,int pairs)
{
    float ratio=fabsf((float)delta)*(2.0f*pairs/counts);
    return ratio>=0.552f && ratio<=1.374f;
}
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

#ifndef CM31_AS_DRIVE
static void load_sample(const bsp_adc_sample_t *s)
{
    uint32_t count=TIMER_CNT(TIMER4);
    load.count=(int32_t)count;
    if(load.ticks>=2000000000u)load.ticks=20000u;
    if(++load.ticks%20U==0){
        int32_t diff=(int32_t)(count-load.prev);
        load.prev=count;
        load.speed+=0.3f*(diff*(60000.0f/CPR2)-load.speed);
    }
    if(load.ticks<=256){
        load.offsetU+=s->raw_u; load.offsetV+=s->raw_v;
        if(load.ticks==256){
            load.offsetU=(load.offsetU+128)/256;
            load.offsetV=(load.offsetV+128)/256;
        }
        return;
    }
    load.ia=((float)s->raw_u-load.offsetU)*BSP_PHASE_A_PER_COUNT;
    load.ib=((float)s->raw_v-load.offsetV)*BSP_PHASE_A_PER_COUNT;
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
    const float trip=CM31_TRIPA;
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
            if(age==21999 && (load.id<(.24f/.70f*CM31_ALIGNA) || fabsf(load.speed)>10)){stop(ALIGN_BAD);return;}
        }else{
            mon.state=SWEEP;
            theta=PI_F*fminf(1,(age-22000)/23000.0f);
            if(age>=50000){
                int32_t delta=(int32_t)(count-load.sweep);
                if(!sweep_ok(delta,CPR2,PP2) || fabsf(load.speed)>12 || load.id<(.25f/.70f*CM31_ALIGNA)){stop(ENCODER);return;}
                load.orient=delta>0?1:-1;load.zero=count;load.valid=true;
                stop(0);return;
            }
        }
    }else{
        if(!load.valid || !(cmd.load>=0 && cmd.load<=LOAD_MAX)){stop(BAD_VALUE);return;}
        uint32_t other=(uint32_t)mon.count;
        int64_t d1=(int32_t)(other-load.anchor1),d2=(int32_t)(count-load.anchor);
        coupling_error+=d1*mon.direction*CPR2-d2*load.shaft*CPR;
        load.anchor1=other;load.anchor=count;
        if(fabsf((float)coupling_error)>.009f*CPR*CPR2 || (!load.active && fabsf(load.speed)>15)){stop(ENCODER);return;}
        phase2_pos=phase_add(phase2_pos,count,phase2_prev,CPR2);phase2_prev=count;
        if(phase2_pos<0){stop(ENCODER);return;}
        theta=PI_F+EL_RAD2*(load.orient*phase2_pos);
        if(cmd.load>0 && (ref<cmd.rpm-1 || fabsf(mon.rpm-ref)>50 || mon.bus>25)){stop(BAD_VALUE);return;}
        float target=(mon.rpm>150 && ref>=PAIR_MIN && fabsf(mon.rpm-ref)<50)?cmd.load:0;
        float step=.0001f;
        load.request+=fmaxf(-step,fminf(step,target-load.request));
        iq=-load.shaft*load.orient*load.request;
    }
    float *u=CM31_Load_U.Signals;
    u[0]=load.ia;u[1]=load.ib;u[2]=mon.bus;u[3]=theta;u[4]=0;u[5]=iq;u[6]=id;u[7]=0;u[8]=1;
    CM31_Load_step();
    load.id=CM31_Load_Y.CurrentDQ[0];
    load.iq=CM31_Load_Y.CurrentDQ[1]*(cal?1:-load.shaft*load.orient);
    float *d=CM31_Load_Y.DutyABC;
    for(unsigned i=0;i<3;i++){if(!(d[i]>=.124f && d[i]<=.876f)){stop(BAD_VALUE);return;}}
    if(!bsp_bridge_check_write_window(1,NULL,NULL)){stop(TIMING);return;}
    bsp_bridge_set_duties(1,d[0],d[1],d[2]);
    if(!load.active){bsp_bridge_enable(1);load.active=true;}
}
#endif

void axis_off(void)
{
    __disable_irq();
    cmd.mode=0; cmd.lease=0; cmd.rpm=0; cmd.renew=0;
    bsp_bridge_disable_all();
    armed=false; session_ready=false;
    __enable_irq();
}
static void command(float mode,float rpm,float lease,float amps)
{
    __disable_irq();
    uint32_t now=bsp_millis();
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
    memset(&CM31_Task_DW,0,sizeof CM31_Task_DW);
    memset(&CM31_Task_M->Timing,0,sizeof CM31_Task_M->Timing);
    CM31_Task_initialize();
    sim_d=sim_q=sim_rad=sim_theta=ref=0;
    mon.peak=mon.id=mon.iq=mon.iqref=mon.sim_ia=0;
    age=stalled=bad_bus=elapsed_ticks=travel_ticks=0;
#ifdef CM31_AS_DRIVE
    seat_hold=0;
#endif
}
static void run_step(uint32_t count)
{
    float theta=0, idref=0;
    {
        uint32_t now=bsp_millis();
        if (now-cmd.update>40 || now-cmd.renew>400 || !(cmd.lease>=1 && cmd.lease<=65535)) {stop(LEASE);return;}
        if (!(cmd.rpm>0 && cmd.rpm<=CM31_MAXRPM)) {stop(BAD_VALUE);return;}
        if(mon.mode==DYNO && cmd.rpm<PAIR_MIN){stop(BAD_VALUE);return;}
        if((mon.mode==DYNO || mon.mode==PHYSICAL) && trial_end(mon.mode==DYNO,elapsed_ticks)){stop(0);return;}
        elapsed_ticks=next_age(elapsed_ticks);
        if (!bsp_fault_pin_is_ok() || !(GPIO_ISTAT(GPIOB)&GPIO_PIN_12) || bsp_bridge_brk_flag_get(0) ||
            (mon.mode!=CALIBRATE && age>0 && !bsp_bridge_is_poen_active(0))) {stop(DRIVER);return;}
        if (!(mon.bus>=22 && mon.bus<=26)) {
            if (age==0 || ++bad_bus>=3 || mon.bus>27 || mon.bus<20){stop(BUS_BAD);return;}
        } else {bad_bus=0;}
        const float trip=CM31_TRIPA;
        if (fabsf(mon.ia)>=trip || fabsf(mon.ib)>=trip ||
            fabsf(mon.ia+mon.ib)>=trip) {stop(PHASE_OC);return;}
        /* Limit follows the ramp. Preserve the original alignment envelope. */
        float ceiling=fmaxf(110.0f,ref+75.0f);
        if(fabsf(mon.actual_rpm)>ceiling){stop(SPEED);return;}
        if(mon.mode==PHYSICAL){
            if(llabs((int32_t)(count-start_count))>CPR*(CM31_CONTINUOUS?3:31)){stop(SPEED);return;}
            if(CM31_CONTINUOUS && ++travel_ticks>=20000u){
                travel_ticks=0;start_count=count;last_z=mon.z;
            }
        }
        if (bsp_temp_get_c10(0)>750 || bsp_temp_get_c10(0)<0) {stop(THERMAL);return;}
        if(mon.mode==CALIBRATE){
            if(age>=51000){stop(TIMING);return;}
            mon.rpm=mon.actual_rpm;
            age++;return;
        }
        /* 1.10 s ramp/hold on d (+550 ms for J5). Sweep by 180 electrical degrees
           to measure sign, then capture a second zero before closing speed. */
        if(age<22000) {
            theta=seat_angle(age);
            idref=(float)CM31_ALIGNA*fminf(1,age/12000.0f);
            if(age==21999) {
                if(mon.id<(.24f/.70f*CM31_ALIGNA) || fabsf(mon.iq)>0.16f || fabsf(mon.actual_rpm)>10){stop(ALIGN_BAD);return;}
                align_count=count;load.at_m1=(uint32_t)load.count;
            }
        } else if(age<50000) {
            mon.state=SWEEP; idref=(float)CM31_ALIGNA;
            theta=PI_F*fminf(1,(age-22000)/23000.0f);
            if(age==49999) {
                int32_t delta=(int32_t)(count-align_count);
                if(!sweep_ok(delta,CPR,PP) || fabsf(mon.actual_rpm)>12 || mon.id<(.25f/.70f*CM31_ALIGNA)){stop(ENCODER);return;}
                mon.direction=delta>0?1:-1; align_count=count;
                phase_prev=count;phase_pos=0;
                if(mon.mode==DYNO){
                    int32_t other=(int32_t)((uint32_t)load.count-load.at_m1);
                    if(!load.valid || fabsf(fabsf((float)other)/CPR2-fabsf((float)delta)/CPR)>.008f){stop(ENCODER);return;}
                    load.shaft=other>0?1:-1;
                    load.anchor=(uint32_t)load.count;load.anchor1=count;
                    coupling_error=0;phase2_prev=load.anchor;
                    phase2_pos=(int32_t)(load.anchor-load.zero)%CPR2;
                    if(phase2_pos<0)phase2_pos+=CPR2;
                }
            }
        } else {
            mon.state=CLOSED;
            phase_pos=phase_add(phase_pos,count,phase_prev,CPR);phase_prev=count;
            if(phase_pos<0){stop(ENCODER);return;}
            theta=PI_F+EL_RAD*(float)(mon.direction*phase_pos);
            idref=(float)CM31_ALIGNA*fmaxf(0,1-(age-50000)/4000.0f);
            if (ref>8 && (mon.rpm<2 || fabsf(mon.rpm-ref)>30)) {
                if(++stalled>5000){stop(ENCODER);return;}
            } else {stalled=0;}
        }
#ifndef CM31_AS_DRIVE
        /* Before the sign is known, use speed magnitude only. Remove
           synchronizing torque at 32 rpm instead of forcing a moving shaft. */
        if (mon.state!=CLOSED) {
            float limit=(32.0f-fabsf(mon.actual_rpm))/22.0f;
            idref*=fmaxf(0.0f,fminf(1.0f,limit));
        }
#endif
        mon.rpm=mon.direction*mon.actual_rpm;
        U[0]=mon.ia; U[1]=mon.ib; U[2]=mon.bus;
    }
    bool closed=mon.state==CLOSED;
    /* Slow initial torque transfer, then 340 rpm/s, including deceleration. */
    float change=age<56000U?0.005f:0.017f;
    if(closed){ref+=fmaxf(-change,fminf(change,cmd.rpm-ref));}
    U[3]=theta; U[4]=mon.rpm; U[5]=ref; U[6]=idref; U[7]=closed; U[8]=1;
    CM31_Task_step();
    mon.id=Y.CurrentDQ[0]; mon.iq=Y.CurrentDQ[1]; mon.iqref=Y.IqRefA;
    for(unsigned i=0;i<3;i++) {
        if(!(Y.DutyABC[i]>=0.124f && Y.DutyABC[i]<=0.876f)){stop(BAD_VALUE);return;}
    }
    {
        if(!bsp_bridge_check_write_window(0,NULL,NULL)){stop(TIMING);return;}
        bsp_bridge_set_duties(0,Y.DutyABC[0],Y.DutyABC[1],Y.DutyABC[2]);
        if(!age){bsp_bridge_enable(0);}
    }
#ifdef CM31_AS_DRIVE
    /* Fixed extra settle before the sign test, still bounded in continuous mode. */
    if(age==21998u && seat_hold++<11000u)return;
#endif
    age=next_age(age);
}

static void sample(unsigned axis,const bsp_adc_sample_t *s)
{
    if(axis!=0){
#ifdef CM31_AS_DRIVE
        bsp_bridge_disable(1);
        return;
#else
        uint32_t begin=bsp_dwt_cycles();
        load_sample(s);
        uint32_t elapsed=bsp_dwt_cycles()-begin;
        if(elapsed>mon.peak)mon.peak=elapsed;
        return;
#endif
    }
    static uint32_t last_load;
    bool stale=(last_load==load.ticks);last_load=load.ticks;
    if(armed && mon.mode>=CALIBRATE && stale){stop(TIMING);return;}
    uint32_t entry=bsp_dwt_cycles();
#ifdef CM31_AS_DRIVE
    sensor_ready=cm31_track(&magnetic,cm31_m1_word());
    uint32_t count=magnetic.count;
    mon.z=0;
    if((armed || cmd.mode!=0) && (!sensor_ready || cmd.mode!=PHYSICAL)){stop(ENCODER);return;}
#else
    uint32_t count=TIMER_CNT(TIMER1);
    mon.z=g_abz_diag[0].z_pulses;
#endif
    mon.count=(int32_t)count;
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
        if(cmd.mode>=2 && cmd.lease==last_lease){return;}
        session_ready=false;
        if(!(cmd.mode>=1 && cmd.mode<=5 && cmd.mode==(int)cmd.mode)){stop(BAD_VALUE);return;}
        if(cmd.mode>=2 && (fabsf(mon.actual_rpm)>3 || fabsf(mon.ia)>0.1f || fabsf(mon.ib)>0.1f)){stop(ALIGN_BAD);return;}
        if(cmd.mode>=CALIBRATE){
            if(load.ticks<256 || fabsf(load.speed)>3 || fabsf(load.ia)>.1f || fabsf(load.ib)>.1f ||
                cmd.load!=0 || (cmd.mode==DYNO && !load.valid)){stop(ALIGN_BAD);return;}
            if(cmd.mode==CALIBRATE){load.valid=false;}
            memset(&CM31_Load_DW,0,sizeof CM31_Load_DW);
            CM31_Load_initialize();
        }
        dyno_speed=cmd.rpm; reset_foc(); start_count=count;last_z=mon.z;
        mon.mode=(uint32_t)cmd.mode;mon.direction=1;
        mon.state=mon.mode>=PHYSICAL?ALIGN:CLOSED;
        armed=true;
    }
    if(mon.mode==DYNO && cmd.rpm!=dyno_speed && cmd.load>0){stop(BAD_VALUE);return;}
    dyno_speed=cmd.rpm;
    if(cmd.mode!=(float)mon.mode || !(cmd.rpm>=0 && cmd.rpm<=CM31_MAXRPM)){stop(BAD_VALUE);return;}
    if(mon.mode>=PHYSICAL && (s->interval_ticks<BSP_CORE_HZ/25000U || s->interval_ticks>3U*(BSP_CORE_HZ/50000U) ||
        (mon.mode==PHYSICAL && mon.z-last_z>32U))){stop(TIMING);return;}
    run_step(count);
    const uint32_t elapsed=bsp_dwt_cycles()-entry;
    if(elapsed>mon.peak){mon.peak=elapsed;}
}

void axis_init(void)
{
#ifndef CM31_AS_DRIVE
    enc_abz_ensure_init(0);enc_abz_ensure_init(1);
#endif
    bsp_pwm_adc_init(sample,20000,500);
    bsp_bridge_disable_all();
    bsp_pwm_start_m1();
}

/* A new, validated parameter packet renews the host lease. No auto-rearm.
   Explicit calibration requires M1 off, M2 on, zero speed and zero load,
   plus a calibration-specific packet sequence. */
#ifdef CM31_NATIVE_ABZ
#include "axis_sequence.h"
static k21_session session;
static uint32_t latched;
#endif
static bool idle_seen;
static uint32_t previous;
void project_start(void)
{
    axis_off();
    reset_calibration();
#ifdef CM31_NATIVE_ABZ
    memset(&session,0,sizeof session);
    latched=0;
#endif
    previous=0;
    idle_seen=false;
}
void project_request(const float *r)
{
#ifdef CM31_NO_DRIVE
    (void)r;
    command(0,0,0,0);
#elif defined(CM31_NATIVE_ABZ)
    __disable_irq();
    bool quiet=fabsf(mon.actual_rpm)<3 && mon.calibrated>=256 && mon.bus>=22 && mon.bus<=25.5f;
#ifdef CM31_AS_DRIVE
    quiet=quiet && sensor_ready;
#else
    quiet=quiet && fabsf(load.speed)<3 && load.ticks>=256;
#endif
    bool done=mon.state==DONE, closed=mon.state==CLOSED;
    bool oriented=load.valid;
    uint32_t fault=mon.fault;
    __enable_irq();
    k21_output out=k21_step(&session,bsp_millis(),r,status==1 && applied<=65535,
        applied,done,fault!=0,oriented,quiet,closed);
    if(fault)latched=fault;
    if(session.phase==K_TRIP && !latched)
        latched=(status!=1 || bsp_millis()-session.renew>=400)?LEASE:BAD_VALUE;
    if(session.phase==K_IDLE)latched=0;
    command(out.mode,out.rpm,out.mode?applied:0,out.amps);
#else
    if(r[0]==0 && r[2]==0){
        command(0,0,0,0);
        previous=applied;
        idle_seen=true;
        return;
    }
    if(!idle_seen || status!=1 || !applied || applied>65535 ||
       !(r[0]==0 || r[0]==1) || !(r[2]==0 || r[2]==1) ||
       !(r[3]>=0 && r[3]<=.2f)){
        idle_seen=false;command(0,0,0,0);return;
    }
    if(!cmd.mode && previous==applied)return;
    for(unsigned i=0;i<CM31_COUNT;i++){
        if(*slots[i]!=defaults[i]){
            idle_seen=false;command(0,0,0,0);return;
        }
    }
    unsigned mode=0;
    if(r[0]==0 && r[2]==1 && r[1]==0 && r[3]==0 && applied>=50000)mode=CALIBRATE;
    if(r[0]==1 && applied<50000){
        if(r[1]==30 && r[2]==0 && cmd.mode!=DYNO)mode=PHYSICAL;
        if(r[1]>=180 && r[1]<=300 && load.valid)mode=DYNO;
    }
    if(!mode || (cmd.mode && cmd.mode!=mode)){
        idle_seen=false;command(0,0,0,0);return;
    }
    command(mode,mode==CALIBRATE?30:r[1],applied,r[2]?r[3]:0);
#endif
}
void axis_snapshot(float *v)
{
    __disable_irq();
    v[0]=armed?ref:0; v[1]=mon.rpm; v[2]=mon.iq; v[3]=mon.ia;
    v[4]=-load.request; v[5]=-load.iq; v[6]=mon.id; v[7]=mon.fault;
    v[8]=adc_count; v[9]=mon.peak*(1e6f/BSP_CORE_HZ);
    v[10]=mon.state;v[11]=mon.bus;
#ifdef CM31_NATIVE_ABZ
    if(latched)v[7]=latched;
    if(session.phase==K_LOCK)v[10]=0;
    if(session.phase==K_WAIT)v[10]=2;
    if(session.phase==K_STOPPING)v[10]=7;
    if(session.phase==K_FINISHED)v[10]=DONE;
    if(session.phase==K_TRIP)v[10]=TRIP;
    if(session.phase==K_SETTLE)v[10]=6;
    if(session.phase==K_ALIGN2)v[10]=mon.state==SWEEP?24:23;
#ifdef CM31_AS_DRIVE
    if(!sensor_ready && !latched){v[10]=11;v[7]=ENCODER;}
#endif
#endif
    __enable_irq();
}
