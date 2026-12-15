function generate_code
folder=fileparts(mfilename('fullpath'));
cfg=PreRUN;
for model={'CM31_M1_FOC','CM31_M1_XCP'}
    m=model{1};
    load_system(fullfile(folder,[m '.slx']));
    set_param(m,'SimulationMode','normal','GenCodeOnly','on');
    slbuild(m);
    path=fullfile(folder,'build','generated',[m '_ert_rtw']);
    info=load(fullfile(path,'buildInfo.mat'),'buildInfo').buildInfo;
    src=replace(string(info.getSourceFiles(true,true)),'$(START_DIR)',fileparts(path));
    inc=replace(string(info.getIncludePaths(true)),'$(START_DIR)',fileparts(path));
    details=struct('sources',src,'includes',inc,'defines',string(info.getDefines()),'model',m,'release',version('-release'));
    writelines(jsonencode(details,'PrettyPrint',true),fullfile(folder,'build',[m '.json']));
    close_system(m,0);
end
writelines(jsonencode(cfg,'PrettyPrint',true),fullfile(folder,'build','config.json'));
end
