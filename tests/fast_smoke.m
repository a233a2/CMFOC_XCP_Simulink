function fast_smoke
% 独立验证快环各块的物理量、端口顺序及 PWM 透传。
lib='CMFOC31_lib';m='cm31_fast_smoke';
load_system(lib);
new_system(m);
cleanup=onCleanup(@()close_system(m,0));
set_param(m,'Solver','FixedStepDiscrete','FixedStep','0.00005','StopTime','0',...
    'SaveOutput','on','OutputSaveName','yout','SaveFormat','Dataset');
add_block('built-in/Constant',[m '/Frame'],'Value','single(1:9)','SampleTime','0.00005');
add_block('built-in/Constant',[m '/ABC'],'Value','single([.25 .5 .75])','SampleTime','0.00005');
names={'Phase ADC','Rotor feedback','References','Fast inputs','PWM ABC'};
expected={ [1 2],3,4,5,6,7,8,9,[1 2],3,4,5,6,7,8,9,[.25 .5 .75] };
n=0;
for i=1:5
    name=names{i};
    add_block([lib '/' name],[m '/' name]);
    src='Frame/1';if i==5,src='ABC/1';end
    add_line(m,src,[name '/1']);
    ph=get_param([m '/' name],'PortHandles');
    for j=1:numel(ph.Outport)
        n=n+1;out=sprintf('out%d',n);
        add_block('built-in/Outport',[m '/' out],'Port',num2str(n));
        add_line(m,sprintf('%s/%d',name,j),[out '/1']);
    end
end
result=sim(m,'ReturnWorkspaceOutputs','on');
assert(n==numel(expected));
for i=1:n
    assert(isequal(result.yout{i}.Values.Data(:)',single(expected{i})));
end
disp('FAST IO PASS');
end
