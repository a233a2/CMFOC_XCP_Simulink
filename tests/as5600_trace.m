function rows=as5600_trace(a,v,ports)
% 仅分析已记录的数据。测试字 1101、1102… 对应 ports 的各段。
x=matrix(a,29);y=matrix(v,4);
assert(size(x,1)>1 && isequal(a.Time(:),v.Time(:)),'两组遥测时间不一致。');
assert(all(x(:,1)==0 & x(:,15)==0),'记录中存在非零模式或桥臂使能。');
fprintf('Bus %.2f V | frames %d | max dt %.3f ms | faults %.0f | errors %.0f\n',...
    median(x(:,7)),size(x,1),1000*max(diff(a.Time)),max(x(:,14)),max(x(:,17)));
rows=zeros(numel(ports),8);
for k=1:numel(ports)
    z=y(x(:,19)==1100+k,:);
    assert(~isempty(z),'缺少第 %d 段回读。',k);
    good=z(:,3)==1 & z(:,4)==32;
    angle=nan;span=nan;
    if any(good)
        angle=median(z(good,2));
        degrees=unwrap(z(good,1)*2*pi/4096)*180/pi;
        span=max(degrees)-min(degrees);
    end
    rows(k,:)=[k ports(k) size(z,1) nnz(good) nnz(z(:,4)==64) nnz(z(:,4)==128) angle span];
end
rows=array2table(rows,'VariableNames',{'Segment','Port','Frames','Valid','BusError','Off','MedianDeg','SpanDeg'});
disp(rows)
end

function d=matrix(v,width)
if size(v.Data,1)==numel(v.Time)
    d=reshape(v.Data,[],width);
else
    d=reshape(v.Data,width,[]).';
end
d=double(d);
assert(size(d,1)==numel(v.Time));
end
