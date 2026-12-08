classdef CheckerFigureService < handle
    %CHECKERFIGURESERVICE Capture checker figures for the existing GUI.
    % A checker is run only on explicit request. Legacy checker scripts are
    % executed in an isolated function workspace from a temporary copy with
    % standalone 'close all' statements suppressed; ORIGINALS ARE UNCHANGED.
    % The main uifigure and unrelated figures are never intentionally closed.
    % Numeric plot content + axes units determine duplicate signatures.

    properties (SetAccess = private)
        ProjectRoot
        OutputFolder = ''
        Entries = struct('title',{},'source',{},'sources',{}, ...
            'png',{},'fig',{},'signature',{},'createdAt',{},'classification',{})
        RunLog = struct('checker',{},'status',{},'message',{},'newPlots',{},'duplicates',{})
    end

    methods
        function obj = CheckerFigureService()
            obj.ProjectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
        end

        function catalog = catalog(obj)
            files = dir(fullfile(obj.ProjectRoot,'phase*_check.m'));
            extra = [dir(fullfile(obj.ProjectRoot,'phase32_adsorption_capacity_audit.m')); ...
                     dir(fullfile(obj.ProjectRoot,'phase34_nominal_fit_diagnostic.m'))];
            files = [files; extra];
            catalog = repmat(struct('name','','hasPlotCode',false, ...
                'requiresFileSelection',false,'isFunction',false),numel(files),1);
            for i=1:numel(files)
                [~,name]=fileparts(files(i).name);
                source=fileread(fullfile(obj.ProjectRoot,files(i).name));
                code=regexprep(source,'(?m)^\s*%[^\n\r]*','');
                catalog(i).name = name;
                catalog(i).hasPlotCode = ~isempty(regexp(code, ...
                    '(?<![\w.])(figure|tiledlayout|subplot|plot|surf|imagesc|scatter|bar|histogram)\s*\(', 'once'));
                catalog(i).requiresFileSelection = contains(code,'uigetfile(') || ...
                    contains(code,'uiputfile(') || ~isempty(regexp(code,'(?<![\w.])input\s*\(','once'));
                catalog(i).isFunction = ~isempty(regexp(code, '^\s*function\b','once'));
            end
        end

        function clear(obj)
            % Reset the GUI's CURRENT checker results. Old saved runs on
            % disk remain separate and are never relabeled as current.
            obj.Entries = struct('title',{},'source',{},'sources',{}, ...
                'png',{},'fig',{},'signature',{},'createdAt',{},'classification',{});
            obj.RunLog = struct('checker',{},'status',{},'message',{},'newPlots',{},'duplicates',{});
            obj.OutputFolder = '';
        end

        function outcome = run(obj,name,accumulate)
            if nargin<3,accumulate=false;end
            if ~accumulate, obj.clear();end
            catalog=obj.catalog();
            matches=find(strcmp({catalog.name},char(name)));
            assert(numel(matches)==1,'STEVE:CheckerFigures:UnknownChecker', ...
                'Unknown checker: %s',char(name));
            item=catalog(matches);
            obj.ensureOutputFolder();
            original=fullfile(obj.ProjectRoot,[item.name '.m']);
            before=findall(groot,'Type','figure');
            oldVisibility=get(groot,'DefaultFigureVisible');
            restoreVisibility=onCleanup(@()set(groot,'DefaultFigureVisible',oldVisibility)); %#ok<NASGU>
            set(groot,'DefaultFigureVisible','off');
            message=''; status='PASS';
            tmpFile='';
            try
                if any(strcmp(item.name,{'phase32_adsorption_capacity_audit', ...
                    'phase34_nominal_fit_diagnostic'}))
                    % These audited functions intentionally save and close
                    % their figures. Import actual exports, never redraw data.
                    % Capture its real exported image, not a fake replot.
                    artifactDir=fullfile(obj.OutputFolder,[item.name '_outputs']);
                    feval(item.name,'SaveDirectory',artifactDir, ...
                        'GenerateFigures',true);
                elseif item.isFunction
                    % Do not guess arguments for checker functions. They
                    % execute their declared no-argument/default contract.
                    feval(item.name);
                else
                    % Run the unmodified physical calculations but prevent
                    % its legacy "close all" from closing the application.
                    content=fileread(original);
                    content=regexprep(content, ...
                        '(?m)^[ \t]*close[ \t]+all(?:[ \t]+(?:hidden|force))*[ \t]*;?[ \t]*(?:%[^\r\n]*)?$', ...
                        '% GUI figure capture: close all suppressed');
                    % Keep temporary script next to the original for any
                    % relative paths or local-function resolution.
                    tmpFile=[tempname(obj.ProjectRoot) '.m'];
                    STEVE_App.services.CheckerFigureService.writeSource(tmpFile,content);
                    % Script-level "clear" acts only in this helper scope.
                    STEVE_App.services.CheckerFigureService.executeInOwnWorkspace(tmpFile);
                end
                message='Checker completed.';
            catch ME
                status='FAIL';
                message=getReport(ME,'basic','hyperlinks','off');
            end
            if ~isempty(tmpFile) && isfile(tmpFile),delete(tmpFile);end
            newFigures=findall(groot,'Type','figure');
            newFigures=newFigures(~ismember(newFigures,before));
            nNew=0; nDuplicate=0;
            captureErrors={};
            if any(strcmp(item.name,{'phase32_adsorption_capacity_audit', ...
                    'phase34_nominal_fit_diagnostic'}))
                if strcmp(item.name,'phase32_adsorption_capacity_audit')
                    pngName='phase32_capacity_comparison.png';
                else
                    pngName='frozen_vs_legacy_holdout.png';
                end
                figurePng=fullfile(obj.OutputFolder, ...
                    [item.name '_outputs'],pngName);
                if isfile(figurePng)
                    try
                        [added,duplicate]=obj.captureSavedPng(figurePng,item.name);
                        nNew=nNew+double(added);
                        nDuplicate=nDuplicate+double(duplicate);
                    catch ME
                        captureErrors{end+1}=ME.message; %#ok<AGROW>
                    end
                end
            end
            for k=numel(newFigures):-1:1
                fig=newFigures(k);
                try
                    [added,duplicate]=obj.capture(fig,item.name);
                    nNew=nNew+double(added);
                    nDuplicate=nDuplicate+double(duplicate);
                catch ME
                    captureErrors{end+1}=ME.message; %#ok<AGROW>
                end
                if isgraphics(fig),delete(fig);end
            end
            if ~isempty(captureErrors)
                status='FAIL';
                message=sprintf('%s\nFigure capture errors: %s',message,strjoin(captureErrors,'; '));
            end
            if nNew==0 && nDuplicate==0 && strcmp(status,'PASS')
                message='Checker completed; this execution did not produce a new graphics figure.';
            end
            outcome=struct('checker',item.name,'status',status, ...
                'message',message,'newPlots',nNew,'duplicates',nDuplicate);
            obj.RunLog(end+1)=outcome;
            obj.writeManifest();
        end

        function outcomes = runBatch(obj,callback)
            % Only automatic, non-interactive SCRIPT checkers. Legacy
            % experimental checkers with file dialogs must be run singly.
            if nargin<2,callback=[];end
            obj.clear();
            c=obj.catalog();
            eligible=c([c.hasPlotCode] & ~[c.requiresFileSelection] & ~[c.isFunction]);
            outcomes=cell(numel(eligible),1);
            for i=1:numel(eligible)
                if ~isempty(callback)
                    callback(sprintf('Running %s (%d/%d)',eligible(i).name,i,numel(eligible)));
                end
                outcomes{i}=obj.run(eligible(i).name,true);
            end
        end

        function writeManifest(obj)
            if isempty(obj.OutputFolder),return;end
            if ~isempty(obj.Entries)
                e=obj.Entries;
                t=table(string({e.title})',string({e.source})', ...
                    string(cellfun(@(s)strjoin(s,' | '),{e.sources},'UniformOutput',false))', ...
                    string({e.classification})',string({e.png})',string({e.fig})', ...
                    'VariableNames',{'Title','FirstChecker','AllCheckers','Provenance','PNG','FigureMATLAB'});
                writetable(t,fullfile(obj.OutputFolder,'figure_manifest.csv'));
            end
            if ~isempty(obj.RunLog)
                r=obj.RunLog;
                rl=table(string({r.checker})',string({r.status})',string({r.message})', ...
                    [r.newPlots]',[r.duplicates]', ...
                    'VariableNames',{'Checker','Status','Message','NewPlots','Duplicates'});
                writetable(rl,fullfile(obj.OutputFolder,'checker_run_log.csv'));
            end
        end
    end

    methods (Access = private)
        function ensureOutputFolder(obj)
            if ~isempty(obj.OutputFolder),return;end
            stamp=datestr(now,'yyyymmdd_HHMMSS');
            base=fullfile(obj.ProjectRoot,'CHECKER_GUI_RESULTS');
            if ~exist(base,'dir'),mkdir(base);end
            folder=fullfile(base,['run_' stamp]);
            idx=1;
            while exist(folder,'dir')
                idx=idx+1;
                folder=fullfile(base,sprintf('run_%s_%d',stamp,idx));
            end
            mkdir(folder);
            obj.OutputFolder=folder;
        end

        function [added,duplicate]=captureSavedPng(obj,png,source)
            % Some published checkers save their actual figures then close
            % them. Import the saved figure, preserving its provenance.
            added=false;duplicate=false;
            fid=fopen(png,'rb');
            assert(fid>=0,'STEVE:CheckerFigures:PngRead','Could not open %s',png);
            c=onCleanup(@()fclose(fid)); %#ok<NASGU>
            raw=fread(fid,Inf,'*uint8');
            md=java.security.MessageDigest.getInstance('SHA-256');
            md.update(typecast(raw,'int8'));
            signature=['PNG_' lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]))];
            idx=find(strcmp({obj.Entries.signature},signature),1);
            if ~isempty(idx)
                if ~any(strcmp(obj.Entries(idx).sources,source))
                    obj.Entries(idx).sources{end+1}=source;
                end
                duplicate=true;return;
            end
            dest=fullfile(obj.OutputFolder, ...
                sprintf('checker_figure_%03d.png',numel(obj.Entries)+1));
            [ok,msg]=copyfile(png,dest);
            assert(ok,'STEVE:CheckerFigures:PngCopy','%s',msg);
            if strcmp(source,'phase34_nominal_fit_diagnostic')
                entryTitle='Frozen fit and legacy parameters versus held-out nominal data';
                entryProvenance=['Experimental nominal measurements vs two frozen ' ...
                    'models; diagnostic only; fit quality not guaranteed'];
            else
                entryTitle='Measured nominal versus synthetic Phase 4 capacity audit';
                entryProvenance=['Measured CO2 and apparent uptake compared with ' ...
                    'synthetic Phase 4; not a calibrated model'];
            end
            obj.Entries(end+1)=struct( ...
                'title',entryTitle, ...
                'source',source,'sources',{{source}},'png',dest,'fig','', ...
                'signature',signature,'createdAt',datestr(now,31), ...
                'classification',entryProvenance);
            added=true;
        end

        function [added,duplicate]=capture(obj,fig,source)
            added=false;duplicate=false;
            signature=STEVE_App.services.CheckerFigureService.figureSignature(fig);
            index=find(strcmp({obj.Entries.signature},signature),1);
            if ~isempty(index)
                if ~any(strcmp(obj.Entries(index).sources,source))
                    obj.Entries(index).sources{end+1}=source;
                end
                duplicate=true;
                return;
            end
            titleText='';
            a=findall(fig,'Type','axes');
            for k=1:numel(a)
                s=get(a(k).Title,'String');
                if iscell(s),s=strjoin(string(s),' ');end
                if ~isempty(s),titleText=char(string(s));break;end
            end
            if isempty(titleText)
                titleText=char(string(get(fig,'Name')));
            end
            if isempty(titleText),titleText=sprintf('Figure %d',numel(obj.Entries)+1);end
            basename=sprintf('checker_figure_%03d',numel(obj.Entries)+1);
            pngFile=fullfile(obj.OutputFolder,[basename '.png']);
            figFile=fullfile(obj.OutputFolder,[basename '.fig']);
            try
                exportgraphics(fig,pngFile,'Resolution',240,'BackgroundColor','white');
            catch
                print(fig,pngFile,'-dpng','-r240');
            end
            savefig(fig,figFile);
            kind='Checker output (verification/diagnostic; not automatically experimental validation)';
            if strcmp(source,'phase4_check')
                kind='SYNTHETIC verification parameters, NOT calibrated STEVE';
            elseif strcmp(source,'phase32_adsorption_capacity_audit')
                kind='Measured nominal data versus synthetic Phase 4; NOT calibrated prediction';
            end
            entry=struct('title',titleText,'source',source,'sources',{{source}}, ...
                'png',pngFile,'fig',figFile,'signature',signature, ...
                'createdAt',datestr(now,31),'classification',kind);
            obj.Entries(end+1)=entry;
            added=true;
        end
    end

    methods (Static)
        function executeInOwnWorkspace(filename)
            % Legacy script's clear/clc cannot clear MainApp or the
            % capture service's local variables in its caller.
            run(filename);
        end

        function writeSource(filename,content)
            fid=fopen(filename,'w');
            assert(fid>=0,'STEVE:CheckerFigures:Write','Cannot write temporary checker copy.');
            c=onCleanup(@()fclose(fid)); %#ok<NASGU>
            fwrite(fid,content,'char');
        end

        function signature=figureSignature(fig)
            % Include plotted data, axis units and graphical type rather
            % than the figure name/phase title. This merges repeated
            % scientific figures without merging different datasets.
            md=java.security.MessageDigest.getInstance('SHA-256');
            allAxes=flipud(findall(fig,'Type','axes'));
            count=0;
            for a=1:numel(allAxes)
                ax=allAxes(a);
                for name={'XLabel','YLabel','ZLabel'}
                    txt=get(ax.(name{1}),'String');
                    STEVE_App.services.CheckerFigureService.updateText(md,txt);
                end
                h=flipud(findall(ax));
                for j=1:numel(h)
                    part=h(j);
                    if isequal(part,ax),continue;end
                    propNames={'XData','YData','ZData','CData','UData','VData','Values','BinCounts'};
                    available=propNames(cellfun(@(pr)isprop(part,pr),propNames));
                    if isempty(available),continue;end
                    count=count+1;
                    STEVE_App.services.CheckerFigureService.updateText(md,get(part,'Type'));
                    for x=1:numel(available)
                        prop=available{x};
                        STEVE_App.services.CheckerFigureService.updateText(md,prop);
                        v=get(part,prop);
                        if isnumeric(v) || islogical(v)
                            STEVE_App.services.CheckerFigureService.updateText(md, ...
                                sprintf('%s %s',class(v),mat2str(size(v))));
                            if ~isreal(v)
                                v=[real(v(:));imag(v(:))];
                            end
                            raw=typecast(double(v(:)),'uint8');
                            md.update(typecast(raw,'int8'));
                        elseif ischar(v) || isstring(v) || iscellstr(v)
                            STEVE_App.services.CheckerFigureService.updateText(md,v);
                        end
                    end
                end
            end
            if count==0
                % For text/annotation-only plots use a title-based key.
                STEVE_App.services.CheckerFigureService.updateText(md,get(fig,'Name'));
                for a=1:numel(allAxes)
                    STEVE_App.services.CheckerFigureService.updateText(md, ...
                        get(allAxes(a).Title,'String'));
                end
            end
            h=typecast(md.digest(),'uint8');
            signature=lower(reshape(dec2hex(h,2).',1,[]));
        end

        function updateText(md,textValue)
            if iscell(textValue),textValue=strjoin(string(textValue),' ');end
            txt=char(string(textValue));
            md.update(typecast(uint8(unicode2native(txt,'UTF-8')),'int8'));
        end
    end
end
