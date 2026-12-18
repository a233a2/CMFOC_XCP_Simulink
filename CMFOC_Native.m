function [board,connection]=CMFOC_Native(port)
% R2024b 原生接口预览。仅构造对象，不持久注册，不探测板子。
if nargin==0,port=CMFOC_Port;end
assert(~isempty(regexp(port,'^COM[1-9][0-9]*$','once')));
root=fileparts(mfilename('fullpath'));fw=fullfile(root,'firmware');
board=target.create('Board','Name','CMFOC31 Diagnostic Preview',...
    'Processors',target.get('Processor','ARM Compatible-ARM Cortex-M'));
svc=target.create('ExecutionService','Name','CM31 Diagnostic Launcher');
api=target.create('APIImplementation','Name','CM31 DAPLink',...
    'API',target.get('API','ExecutionTool'));
api.BuildDependencies=target.create('MATLABDependencies');
api.BuildDependencies.Classes={'CMFOC_ExecutionTool'};
svc.APIImplementation=api;
board.Tools.ExecutionTools=svc;
dep=target.create('BuildDependencies','SourceFiles',{fullfile(fw,'rtiostream_gd32.c')},...
    'IncludePaths',{fw,fullfile(fw,'bsp')});
stream=target.create('APIImplementation','Name','CM31 UART','API',target.get('API','rtiostream'),...
    'BuildDependencies',dep);
board.CommunicationInterfaces=target.create('CommunicationInterface','Name','CM31 CH343',...
    'Channel','RS232Channel','APIImplementations',stream);
platform=target.create('XCPPlatformAbstraction','Name','CM31 Bare Metal');
platform.BuildDependencies.Defines={'XCP_CUSTOM_PLATFORM','XCP_SERIAL_HEADER_FORMAT=4','XCP_SERIAL_TAIL_FORMAT=2'};
platform.BuildDependencies.IncludePaths={fw};
transport=target.create('XCPSerialTransport','Name','CM31 Serial XCP');
xcp=target.create('XCP','Name','CM31 XCP','XCPTransport',transport,'XCPPlatformAbstraction',platform);
link=target.create('XCPExternalModeConnectivity','Name','CM31 External','XCP',xcp);
board.CommunicationProtocolStacks=target.create('ExternalMode','Name','CM31 External Mode','Connectivities',link);
connection=target.create('TargetConnection','Name',['CM31 ' port],'Target',board,'CommunicationType','RS232Channel');
connection.CommunicationChannel.Name=port;
connection.CommunicationChannel.BaudRate=6000000;
end
