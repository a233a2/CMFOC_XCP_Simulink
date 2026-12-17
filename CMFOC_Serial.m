function CMFOC_Serial(m,cfg)
elf=strrep(fullfile(fileparts(mfilename('fullpath')),'build','firmware',[m '.elf']),'\','/');
args=sprintf('0, ''%s'', %d, ''%s''',cfg.Port,cfg.Baud,strrep(elf,'''',''''''));
set_param(m,'ExtModeMexArgs',args);
end
