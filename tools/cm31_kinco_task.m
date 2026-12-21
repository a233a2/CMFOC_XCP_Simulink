function cm31_kinco_task(task,m,axis)
% 从 DualFOC 提取可编辑子系统。两路 ADC 错峰进入各自的状态和积分器。
src=[m '/Offline/Fast/'];
loops={'M1 电流环','M2 力矩电流环'};
add_block([src loops{axis}],[task '/Current']);
id=[task '/Current/Id 给定'];
replace_block([task '/Current'],'SearchDepth',1,'Name','Id 给定','Inport','noprompt');
assert(strcmp(get_param(id,'Port'),'4'));
set_param(id,'OutDataTypeStr','single');
add_block('built-in/Inport',[task '/Signals'],'PortDimensions','9','OutDataTypeStr','single');
add_block('built-in/Demux',[task '/Split'],'Outputs','[4 1 1 1 1 1]');
wire('Signals/1','Split/1');wire('Split/1','Current/1');
wire('Split/4','Current/4');wire('Split/6','Current/3');
if axis==1
    add_block([src 'M1 速度环'],[task '/Speed']);
    wire('Split/3','Speed/1');wire('Split/2','Speed/2');wire('Split/5','Speed/3');
    wire('Speed/1','Current/2');
    add_block('built-in/Outport',[task '/IqRefA']);wire('Speed/1','IqRefA/1');
else
    wire('Split/3','Current/2');
    for k=[2 5]
        n=sprintf('Unused%d',k);add_block('built-in/Terminator',[task '/' n]);
        wire(sprintf('Split/%d',k),[n '/1']);
    end
end
add_block('built-in/Outport',[task '/DutyABC']);wire('Current/1','DutyABC/1');
add_block('built-in/Mux',[task '/DQ'],'Inputs','2');
wire('Current/2','DQ/1');wire('Current/3','DQ/2');
add_block('built-in/Outport',[task '/CurrentDQ']);wire('DQ/1','CurrentDQ/1');
add_block('built-in/Terminator',[task '/Ia']);wire('Current/4','Ia/1');
    function wire(a,b)
        add_line(task,a,b);
    end
end
