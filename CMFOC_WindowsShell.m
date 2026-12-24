function status=CMFOC_WindowsShell(command)
% MATLAB 从 PowerShell 7 启动时可继承同名但不兼容的模块。仅为子进程指定系统模块。
ps=fullfile(getenv('SystemRoot'),'System32','WindowsPowerShell','v1.0');
old=getenv('PSModulePath');
restore=onCleanup(@()setenv('PSModulePath',old));
setenv('PSModulePath',fullfile(ps,'Modules'));
status=system(['"' fullfile(ps,'powershell.exe') '" -NoProfile -NonInteractive -Command "' command '"'],'-echo');
end
