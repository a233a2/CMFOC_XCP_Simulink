function library_smoke
lib='CMFOC31_lib';m='test_cm31_library';
load_system(lib);
assert(strcmp(get_param(lib,'EnableLBRepository'),'on'));
new_system(m);
cleanup=onCleanup(@()close_system(m,0));
set_param(m,'StopTime','0','SaveOutput','on','OutputSaveName','yout','SaveFormat','Dataset');
add_block('built-in/Constant',[m '/Frame'],'Value','single(1:29)');
blocks=find_system(lib,'SearchDepth',1,'BlockType','Selector');
assert(numel(blocks)==12);
for k=1:12
    name=sprintf('ch%d',k);
    add_block(blocks{k},[m '/' name]);
    add_block('built-in/Outport',[m '/out' name]);
    add_line(m,'Frame/1',[name '/1']);
    add_line(m,[name '/1'],['out' name '/1']);
end
result=sim(m,'ReturnWorkspaceOutputs','on');
for k=1:12
    idx=get_param(blocks{k},'IndexParamArray');
    assert(isequal(double(result.yout{k}.Values.Data(:))',str2num(idx{1}))); %#ok<ST2NM>
end
disp('LIBRARY PASS')
end
