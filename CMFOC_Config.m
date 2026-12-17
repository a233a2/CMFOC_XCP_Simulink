function cfg=CMFOC_Config(profile)
% 按绝对路径在函数工作区读取参数，避免同名脚本串用。
profile=upper(char(profile));
assert(isrow(profile)&&ismember(string(profile),["ABZ","SMO"]));
cm31ReadOnly=true; %#ok<NASGU>
run(fullfile(fileparts(mfilename('fullpath')),'Examples',profile,'PreRUN.m'));
end
