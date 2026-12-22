function encoder_sdi_smoke
addpath('tools');
for abz=[false true]
    cfg=struct('ABZ',abz);
    map=cm31_encoder_map(struct('name',{},'source',{},'port',{},'column',{},'field',{},'task',{}),cfg,10);
    assert(isequal([map.column],14:17));
    t=(0:9)'/1000;
    data=arrayfun(@(w)timeseries(t+w.column,t,'Name',w.name),map,'UniformOutput',false);
    r=Simulink.sdi.createRun('encoder test','vars',data{:});
    clean=onCleanup(@()Simulink.sdi.deleteRun(r));
    run=Simulink.sdi.getRun(r);
    run.Model='EncoderReplay';
    assert(isequal(CMFOC_EncoderNames(run),{map.name}));
    plotted=CMFOC_Waves('EncoderReplay',5,false);
    [rows,cols]=Simulink.sdi.getSubPlotLayout;
    assert(plotted.ID==r && rows==2 && cols==1);
    clear clean
end
disp('ENCODER SDI PASS')
end
