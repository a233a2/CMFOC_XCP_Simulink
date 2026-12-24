function CMFOC_NativeBuild(info,m)
% R2024b PostCodeGenCommand。沿用原生 GNU Arm makefile，补全快环与无驱动 BSP。
root=fileparts(mfilename('fullpath'));fw=fullfile(root,'firmware');
b=fullfile(fileparts(get_param(m,'FileName')),'.cm31',m);
fast=fullfile(b,'generated','CM31_Task_ert_rtw');
assert(strcmp(get_param(m,'Tag'),'CMFOC31Project') && strcmp(get_param(m,'ExtMode'),'on') && ...
    strcmp(get_param([m '/Offline'],'Commented'),'on') && isfile(fullfile(b,'cm31_params.h')),...
    '请先在独立模型中准备原生外部模式。');
cfg=jsondecode(fileread(fullfile(b,'config.json')));
axes=isfield(cfg,'AxisControl') && cfg.AxisControl;
drive=axes && isfield(cfg,'Drive') && cfg.Drive;
assert(isequaln(cfg,jsondecode(jsonencode(CMFOC_Project('config',fileparts(get_param(m,'FileName')))))),...
    '构建期间参数已变动，请重新准备原生模式。');
if axes
    if cfg.ASDrive,info.addDefines({'CM31_AS_DRIVE'});end
    info.addDefines({'CM31_ABZ_AXES'});
    if isfield(cfg,'NativeDrive') && cfg.NativeDrive,info.addDefines({'CM31_NATIVE_ABZ'});end
    info.addIncludePaths({fullfile(b,'generated','CM31_Load_ert_rtw')});
    info.addSourceFiles('abz_drive.c',fullfile(fw,'project'));
    info.addSourceFiles('CM31_Load.c',fullfile(b,'generated','CM31_Load_ert_rtw'));
else
    if isfield(cfg,'LoadA'),info.addDefines({'CM31_DUAL_VIRTUAL'});end
    info.addSourceFiles('task.c',fullfile(fw,'project'));
end
if ~drive,info.addDefines({'CM31_NO_DRIVE'});end
drivers=fullfile(fw,'Drivers');
info.addIncludePaths({fw,fullfile(fw,'bsp'),fullfile(drivers,'CMSIS','Include'),...
    fullfile(drivers,'CMSIS','GD32F527','Include'),fullfile(drivers,'GD32F527','Include'),b,fast});
info.addDefines({'GD32F527','HXTAL_VALUE=8000000U','CMFOC3_CLOCK_192M','CMFOC_HW_REV_31',...
    'CM31_XCP_SUPERVISOR','CM31_UART_DMA','CM31_PROJECT',...
    'EXTMODE_DISABLE_ARGS_PROCESSING','EXTMODE_DISABLEPRINTF'});
info.removeSourceFiles('ert_main.c');
info.addSourceFiles({'cm31_as5600.c','cm31_io.c','main.c'},fw);
info.addSourceFiles({'bsp_board.c','bsp_pwm_adc.c','enc_abz.c'},fullfile(fw,'bsp'));
for k={'adc','dbg','exti','fwdgt','gpio','misc','rcu','syscfg','timer'}
    info.addSourceFiles(['gd32f527_' k{1} '.c'],fullfile(drivers,'GD32F527','Source'));
end
info.addSourceFiles({'runtime.c','system_gd32f527.c'},fullfile(fw,'Startup'));
meta=jsondecode(fileread(fullfile(b,'CM31_Task.json')));
for f=string(meta.sources(:))'
    [p,n,x]=fileparts(char(f));
    if ~strcmp(n,'ert_main'),info.addSourceFiles([n x],p);end
end
cpu='-mcpu=cortex-m33 -mthumb -mfpu=fpv5-sp-d16 -mfloat-abi=hard';
if strcmp(get_param(m,'Toolchain'),'CMFOC Arm GCC 15.2.1')
    lib=fullfile(root,'tools','arm-gcc','arm-none-eabi','lib','thumb','v8-m.main+fp','hard');
    info.addLinkObjects('libm.a',lib,1000,true,true);
end
waitHeader=strrep(fullfile(root,'tools','cm31_native_wait.h'),'\','/');
info.addCompileFlags([cpu ' -include "' waitHeader '" -O2 -std=c11 -gdwarf-4 -fno-math-errno -ffunction-sections -fdata-sections']);
ld=strrep(fullfile(fw,'Linker','gd32f527xM_flash.ld'),'\','/');
startup=strrep(fullfile(fw,'Startup','startup_gd32f527.S'),'\','/');
info.addLinkFlags([cpu ' -save-temps=obj -nostartfiles --specs=nano.specs --specs=nosys.specs -Wl,--defsym=__stack_size=16384 -Wl,--print-memory-usage -T"' ld '" "' startup '"']);
end
