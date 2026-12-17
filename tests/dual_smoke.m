function dual_smoke
% 需要已构建的 ARM 配置头和本机 C 编译器。使用实际 axis.c 和四个 ERT 控制器。
clear dual_test
args={'-Itests/mock','-Ibuild/firmware','tests/dual_mex.c','tests/dual_test.c','tests/as5600_test.c'};
args=[args {'-Ifirmware','firmware/cm31_io.c'}];
for m={'CM31_Read','CM31_Write'}
    d=fullfile('support','ABZ','build','generated',[m{1} '_ert_rtw']);
    args=[args {['-I' d],fullfile(d,[m{1} '.c'])}]; %#ok<AGROW>
end
for p=["ABZ","SMO"]
    suffix='FOC';if p=="SMO",suffix='SMO';end
    for i=1:2
        name=sprintf('CM31_M%d_%s',i,suffix);
        d=fullfile('support',char(p),'build','generated',[name '_ert_rtw']);
        args=[args {['-I' d],fullfile(d,[name '.c'])}]; %#ok<AGROW>
    end
end
mex('-output','dual_test','-outdir','build',args{:});
addpath('build');rehash;dual_test;clear dual_test
disp('DUAL PASS')
end
