function dual_smoke
% 需要已构建的 ARM 配置头和本机 C 编译器。使用实际 axis.c 和四个 ERT 控制器。
clear dual_test
args={'-Itests/mock','-Ibuild/firmware','tests/dual_mex.c','tests/dual_test.c'};
for p=["ABZ","SMO"]
    suffix='FOC';if p=="SMO",suffix='SMO';end
    for i=1:2
        name=sprintf('CM31_M%d_%s',i,suffix);
        d=fullfile('Examples',char(p),'build','generated',[name '_ert_rtw']);
        args=[args {['-I' d],fullfile(d,[name '.c'])}]; %#ok<AGROW>
    end
end
mex('-output','dual_test','-outdir','build',args{:});
addpath('build');rehash;dual_test;clear dual_test
disp('DUAL PASS')
end
