function io_smoke
% Normal 模式验证四个板级模块。未连接设备。
load_system('CMFOC31_lib');
m='cm31_io_smoke';new_system(m);
cleanup=onCleanup(@()close_system(m,0));
set_param(m,'Solver','FixedStepDiscrete','FixedStep','0.00005','StopTime','0',...
    'SaveOutput','on','OutputSaveName','yout','SaveFormat','Dataset');
blocks={'ADC','ABZ','PWM','LED'};
values={{'uint8(1)','single([1 -2 24])'},...
        {'uint8(2)','int32(-20000001)','uint32(73)'},...
        {'uint8(1)','single([.2 .4 .6])'},{'single(1)'}};
n=0;
for i=1:4
    name=blocks{i};
    add_block(['CMFOC31_lib/Board ' name],[m '/' name]);
    for k=1:numel(values{i})
        key=sprintf('src%d_%d',i,k);
        add_block('built-in/Constant',[m '/' key],'Value',values{i}{k});
        add_line(m,[key '/1'],sprintf('%s/%d',name,k));
    end
    for k=1:1+(i==2)
        n=n+1;out=sprintf('out%d',n);
        add_block('built-in/Outport',[m '/' out],'Port',num2str(n));
        add_line(m,sprintf('%s/%d',name,k),[out '/1']);
    end
end
s=sim(m,'ReturnWorkspaceOutputs','on');
expected={single([1 -2 24]),int32(-20000001),uint32(73),uint8(1),uint8(1)};
for k=1:5
    assert(isequal(s.yout{k}.Values.Data(:)',expected{k}));
end
set_param([m '/src3_2'],'Value','single([0 NaN .5])');
set_param([m '/src4_1'],'Value','single(0)');
s=sim(m,'ReturnWorkspaceOutputs','on');
assert(s.yout{4}.Values.Data==0 && s.yout{5}.Values.Data==0);
disp('DRIVER NORMAL PASS')
end
