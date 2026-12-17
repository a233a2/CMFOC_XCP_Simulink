function cm31_io_model(m)
% 将可拖放驱动块连接到 ADC 中断调用的两个 ERT 入口。无独立定时器。
assert(ismember(string(m),["CM31_Read","CM31_Write"]) && ~bdIsLoaded(m));
load_system('CMFOC31_lib');
new_system(m);
set_param(m,'SystemTargetFile','ert.tlc','TargetLang','C','GenCodeOnly','on',...
    'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','0.00005',...
    'EnableMultiTasking','off','ProdHWDeviceType','ARM Compatible->ARM Cortex-M',...
    'HardwareBoard','CMFOC31','TargetOS','BareBoardExample','StopTime','inf',...
    'DefaultParameterBehavior','Inlined','SignalLogging','off','GenerateSampleERTMain','on');
add_block('built-in/Inport',[m '/Channel'],'OutDataTypeStr','uint8','SampleTime','0.00005','Position',[15 70 45 90]);
if strcmp(m,'CM31_Read')
    add_block('CMFOC31_lib/Board ADC',[m '/ADC'],'Position',[260 40 425 140]);
    add_block('CMFOC31_lib/Board ABZ',[m '/ABZ'],'Position',[260 215 425 335]);
    add_line(m,'Channel/1','ADC/1','autorouting','on');
    add_line(m,'Channel/1','ABZ/1','autorouting','on');
    inputs={'single([0 0 24])','int32(0)','uint32(0)'};
    ends={'ADC/2','ABZ/2','ABZ/3'};
    ys=[115 275 315];
    for k=1:3
        n=sprintf('Plant%d',k);y=ys(k);
        add_block('built-in/Constant',[m '/' n],'Value',inputs{k},'Position',[88 y-14 190 y+14]);
        add_line(m,[n '/1'],ends{k},'autorouting','on');
    end
    outputs={'Physical','Count','Index'};src={'ADC/1','ABZ/1','ABZ/2'};ys=[90 245 305];
else
    add_block('CMFOC31_lib/Board PWM',[m '/PWM'],'Position',[260 50 425 140]);
    add_block('built-in/Inport',[m '/Duty'],'PortDimensions','3','SampleTime','0.00005',...
        'OutDataTypeStr','single','Position',[15 108 45 128]);
    add_line(m,'Channel/1','PWM/1','autorouting','on');
    add_line(m,'Duty/1','PWM/2','autorouting','on');
    outputs={'Accepted'};src={'PWM/1'};ys=95;
end
for k=1:numel(outputs)
    n=outputs{k};y=ys(k);
    add_block('built-in/Outport',[m '/' n],'Position',[545 y-8 575 y+8]);
    add_line(m,src{k},[n '/1'],'autorouting','on');
end
end
