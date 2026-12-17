function make_library
% 仅供维护者重建通道库。保持与 axis_snapshot 一致。
lib='CMFOC31_lib';
assert(~bdIsLoaded(lib));
new_system(lib,'Library');
cleanup=onCleanup(@()close_system(lib,0));
set_param(lib,'EnableLBRepository','on');
names={'Speed rpm','ABZ counts and Z','Bus V','Phase AB A','DQ and IqRef A',...
    'State Fault PWM','Timing and XCP','Algorithm diagnostic','M2 speed rpm',...
    'M2 brake DQ A','M2 ready','Profile Kp Ki'};
indices={[2 3 4],[5 6],7,[8 9],[10 11 12],[13 14 15],[16 17 18 19],20,22,[23 24 25],26,[27 28 29]};
for k=1:numel(names)
    x=55+240*mod(k-1,3);y=80+115*floor((k-1)/3);
    b=[lib '/' names{k}];
    add_block('simulink/Signal Routing/Selector',b,'NumberOfDimensions','1',...
        'IndexMode','One-based','IndexOptionArray',{'Index vector (dialog)'},...
        'IndexParamArray',{mat2str(indices{k})},'InputPortWidth','29',...
        'BackgroundColor','[0.82 0.93 1]','Position',[x y x+140 y+54]);
    set_param(b,'Description',['M1_FRAME  |  ' mat2str(indices{k})]);
end
a=Simulink.Annotation(lib,'CMFOC 3.1    |    M1_FRAME    ·    29 路 single    ·    输入接 Snapshot 输出');
a.FontSize=13;a.Position=[20 15];
cm31_fast_library(lib);
cm31_driver_library(lib);
save_system(lib,fullfile(fileparts(fileparts(mfilename('fullpath'))),[lib '.slx']));
end
