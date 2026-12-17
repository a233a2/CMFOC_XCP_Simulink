function CMFOC_Verify
% 需要已烧录本版本的主板。只发送 Mode 0 和 1，不写实机心跳。
assert(~bdIsLoaded('CM31_M1_XCP'),'请先关闭模型。');
for p=["ABZ","SMO","ABZ"]
    folder=CMFOC_Select(p);
    CMFOC_Check(folder,true);
    validate_link('idle');
    data=validate_link('virtual');
    assert(all(data(:,15)==0) && all(data(:,14)==0) && all(data(:,17)==0));
    fprintf('LINK PASS %s | PWM off\n',p);
end
end
