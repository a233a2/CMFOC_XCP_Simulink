function CMFOC_Open(profile,mode)
% CMFOC_Open('ABZ') 或 CMFOC_Open('SMO','normal')，不自动运行。
if nargin<2,mode='external';end
mode=validatestring(mode,{'normal','external','foc'});
folder=CMFOC_Select(profile);
if strcmp(mode,'external'),CMFOC_Check(folder,true);end
open_system(fullfile(folder,'CM31_M1_XCP.slx'));
if ~strcmp(mode,'external'),cm31_mode(mode);end
end
