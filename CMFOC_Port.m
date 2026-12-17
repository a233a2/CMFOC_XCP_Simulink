function port=CMFOC_Port(value)
% 仅保存本安装目录的串口号。无串口打开动作。
root=fileparts(mfilename('fullpath'));
file=fullfile(root,'local','port.txt');
if nargin
    port=upper(strtrim(char(value)));
    assert(isrow(port)&&~isempty(regexp(port,'^COM[1-9][0-9]*$','once')),'请输入 COM10 形式的端口。');
    if ~isfolder(fileparts(file)),mkdir(fileparts(file));end
    writelines(string(port),file);
elseif isfile(file)
    port=strtrim(fileread(file));
    assert(~isempty(regexp(port,'^COM[1-9][0-9]*$','once')),'端口文件损坏，请重新设置。');
else
    port='COM10';
end
end
