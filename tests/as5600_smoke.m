function as5600_smoke
% 只使用仿真输入。覆盖角度回绕、两个总线、错误状态与掩码。
load_system('CMFOC31_lib');
m='test_cm31_as';new_system(m);cleanup=onCleanup(@()close_system(m,0));
set_param(m,'Solver','FixedStepDiscrete','FixedStep','0.001','StopTime','0',...
    'SaveOutput','on','OutputSaveName','yout','SaveFormat','Dataset');
p=[m '/Sensor'];
add_block('CMFOC31_lib/Board AS5600',p);
add_block('built-in/Constant',[m '/Channel'],'Value','uint8(0)');
add_block('built-in/Constant',[m '/Sample'],'Value','single([1024 32])');
add_block('built-in/Outport',[m '/Data']);
add_line(m,'Channel/1','Sensor/1');add_line(m,'Sample/1','Sensor/2');add_line(m,'Sensor/1','Data/1');
check([0 0 0 128]);
set_param([m '/Channel'],'Value','uint8(1)');
check([1024 90 1 32]);
set_param(p,'ZeroCount','2048');
check([1024 270 1 32]);
set_param(p,'ReverseDir','on','PortSelect','2');
set_param([m '/Channel'],'Value','uint8(0)');
check([1024 90 1 32]);
set_param(p,'ZeroCount','4095','ReverseDir','off');
set_param([m '/Sample'],'Value','single([0 32])');
check([0 360/4096 1 32]);
for status=[0 40 48 64 128]
    set_param([m '/Sample'],'Value',sprintf('single([11 %d])',status));
    check([11 0 0 status]);
end
set_param([m '/Sample'],'Value','single([4096 32])');
check([0 0 0 64]);
bad=false;
try
    set_param(p,'ZeroCount','4096');sim(m);
catch
    bad=true;
end
assert(bad,'越界零位未拦截');
disp('AS5600 MASK AND NORMAL PASS')
    function check(expected)
        s=sim(m,'ReturnWorkspaceOutputs','on');
        assert(isequal(s.yout{1}.Values.Data(:)',single(expected)));
    end
end
