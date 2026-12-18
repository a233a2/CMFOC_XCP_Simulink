classdef CMFOC_ExecutionTool < target.ExecutionTool
    % 仅接受当前独立工程已验证的 ELF。实际下载与复位合并在 startApplication。
    methods
        function err=open(~),err=false;end
        function err=close(~),err=false;end
        function err=loadApplication(self)
            self.checkedModel();err=false;
        end
        function err=unloadApplication(~),err=false;end
        function err=startApplication(self)
            m=self.checkedModel();
            err=~CMFOC_Download(m);
        end
        function err=stopApplication(self)
            % 结束 XCP 会话并保留诊断固件等待下次连接。
            m=self.model();
            if strcmp(get_param(m,'ExtModeConnected'),'on')
                set_param(m,'SimulationCommand','stop');
            end
            err=false;
        end
        function [status,err]=getApplicationStatus(self)
            status=target.ApplicationStatus.Unknown;err=false;
            if isempty(self.Application),return,end
            [~,m]=fileparts(char(self.Application));
            if ~isempty(m)&&bdIsLoaded(m)&&strcmp(get_param(m,'ExtModeConnected'),'on')&&...
                    strcmp(get_param(m,'Tag'),'CMFOC31Project')&&strcmpi(self.path(m),char(self.Application))
                status=target.ApplicationStatus.Running;
            end
        end
    end
    methods (Access=private)
        function f=path(~,m)
            f=fullfile(fileparts(get_param(m,'FileName')),'.cm31',m,[m '.elf']);
        end
        function m=model(self)
            assert(~isempty(self.Application),'未指定 ELF。');
            [~,m]=fileparts(char(self.Application));
            assert(bdIsLoaded(m)&&strcmp(get_param(m,'Tag'),'CMFOC31Project')&&...
                strcmpi(self.path(m),char(self.Application)),'仅支持已打开且匹配的独立诊断项目。');
        end
        function m=checkedModel(self)
            m=self.model();
            CMFOC_Project('check',m);
        end
    end
end
