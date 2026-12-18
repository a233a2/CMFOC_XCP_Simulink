function [frame,keys]=CMFOC_Packet(schema,values,id,seq)
% 两个 16 位尾字段校验前 26 个 single 的原始字节。目标通过后才整组应用。
keys=fieldnames(schema);n=numel(keys);
assert(n>0&&n<=24&&numel(values)==n);
validateattributes(id,{'numeric'},{'integer','positive','scalar','<=',16777215});
validateattributes(seq,{'numeric'},{'integer','positive','scalar','<=',16777215});
frame=zeros(1,28,'single');frame(1:2)=[id seq];
for i=1:n
    limits=schema.(keys{i});
    frame(i+2)=values(i);
    assert(frame(i+2)>=limits(1)&&frame(i+2)<=limits(2),'%s 超出范围。',keys{i});
end
a=1;b=0;
for v=typecast(frame(1:26),'uint8')
    a=mod(a+double(v),65521);b=mod(b+a,65521);
end
frame(27:28)=[a b];
end
