function name=CMFOC_Compiler
% 仅注册本会话的 CMFOC 工具链，源码版兼容原 MathWorks 工具链。
root=fileparts(mfilename('fullpath'));
bin=fullfile(root,'tools','arm-gcc','bin');
if ~isfolder(fileparts(bin))
    name='GNU Tools for ARM Embedded Processors';
    if ~any(strcmp(coder.make.getToolchains,name)),name='';end
    return
end
name='CMFOC Arm GCC 15.2.1';
assert(isfile(fullfile(bin,'arm-none-eabi-gcc.exe')),'请重新解压完整包，内置 GCC 不完整。');
persistent registered
if isequal(registered,bin),return,end
tc=coder.make.ToolchainInfo('BuildArtifact','gmake makefile','SupportedLanguages',{'C'});
tc.Name=name;
for attr={'RequiresBatchFile','RequiresCommandFile','SupportsDoubleQuotes','TransformPathsWithSpaces'}
    tc.addAttribute(attr{1},true);
end
tc.addMacro('SHELL','%SystemRoot%/system32/cmd.exe');
for key={'C Compiler','Linker','Archiver'}
    t=tc.getBuildTool(key{1});
    t.setPath(strrep(bin,'\','/'));
    t.setCommand('arm-none-eabi-gcc');
    switch key{1}
        case 'C Compiler'
            t.setDirective('CompileFlag','-c');
            t.setDirective('IncludeSearchPath','-I');
            t.setDirective('PreprocessorDefine','-D');
            t.setDirective('PreprocessFile','-E');
            t.setFileExtension('Object','.o');
        case 'Linker'
            t.setDirective('Library','-l');
            t.setDirective('LibrarySearchPath','-L');
            t.setFileExtension('Executable','.elf');
            t.setFileExtension('Shared Library','.so');
        case 'Archiver'
            t.setCommand('arm-none-eabi-ar');
            t.setFileExtension('Static Library','.a');
    end
    if ~strcmp(key{1},'Archiver')
        t.setDirective('OutputFlag','-o');
        t.setDirective('Debug','-g');
    end
end
for mode={'Faster Runs','Faster Builds','Debug'}
    cfg=tc.getBuildConfiguration(mode{1});
    cfg.setOption('C Compiler','-c -ffunction-sections -fdata-sections');
    cfg.setOption('Linker','-Wl,--gc-sections -Wl,-Map=$(PRODUCT_NAME).map');
    cfg.setOption('Archiver','rcs');
end
d=fullfile(root,'local');if ~isfolder(d),mkdir(d);end
save(fullfile(d,'cm31gcc.mat'),'tc');
addpath(fullfile(root,'tools','cm31registry'),'-begin');
RTW.TargetRegistry.getInstance('reset');
assert(any(strcmp(coder.make.getToolchains,name)),'CMFOC GCC 注册失败。');
registered=bin;
end
