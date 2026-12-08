classdef PublicationResultsWorkspace < handle
    %PUBLICATIONRESULTSWORKSPACE Journal plots and tables inside STEVE GUI.
    % No physics is duplicated. phase23_run_all is the authoritative batch,
    % with PNG/PDF figures, MAT histories, and CSV data read from one run.
    % Only actual files can be viewed/exported. Synthetic smoke results are
    % prominently distinguished from full nominal/held-out results.
    properties (Access=private)
        Parent
        Root
        Status
        PathLabel
        Mode
        FigurePicker
        FigureImage
        FigureInfo
        TablePicker
        DataAxes
        DataTable
        DataInfo
        Series1
        Series2
        SummaryArea
        Folder = ''
        FigureItems = struct('name',{},'png',{},'pdf',{},'label',{})
        TableItems = struct('name',{},'path',{})
        SelectedTable = table()
    end
    methods
        function obj=PublicationResultsWorkspace(parent)
            obj.Parent=parent;
        end
        function build(obj)
            obj.Root=uigridlayout(obj.Parent,[3 1]);
            obj.Root.RowHeight={64,43,'1x'};
            obj.Root.ColumnWidth={'1x'};
            obj.Root.RowSpacing=7;obj.Root.Padding=[10 10 10 10];
            top=uigridlayout(obj.Root,[2 6]);
            top.RowHeight={21,30};top.ColumnWidth={190,145,170,150,110,'1x'};
            top.ColumnSpacing=7;top.Padding=[0 0 0 0];
            uilabel(top,'Text','Analysis mode','FontWeight','bold');
            obj.Mode=uidropdown(top,'Items',{'Quick check (synthetic)','Full results (nominal + fault)'}, ...
                'Value','Full results (nominal + fault)');
            obj.Mode.Layout.Row=2;obj.Mode.Layout.Column=1;
            r=uibutton(top,'Text','RUN & GENERATE PLOTS', ...
                'ButtonPushedFcn',@(~,~)obj.runAnalysis());
            r.Layout.Row=2;r.Layout.Column=2;
            b=uibutton(top,'Text','Open existing run', ...
                'ButtonPushedFcn',@(~,~)obj.chooseRun());
            b.Layout.Row=2;b.Layout.Column=3;
            b=uibutton(top,'Text','Latest saved run', ...
                'ButtonPushedFcn',@(~,~)obj.openLatest());
            b.Layout.Row=2;b.Layout.Column=4;
            b=uibutton(top,'Text','Reset view', ...
                'ButtonPushedFcn',@(~,~)obj.clearLoaded());
            b.Layout.Row=2;b.Layout.Column=5;
            obj.PathLabel=uilabel(top,'Text','Run or select a results folder', ...
                'FontSize',10,'FontColor',[0.33 0.38 0.43]);
            obj.PathLabel.Layout.Row=2;obj.PathLabel.Layout.Column=6;
            obj.Status=uilabel(obj.Root,'Text', ...
                ['No result loaded. Full mode runs 6 x 160 minutes, frozen nominal ' ...
                'validation, numerical tests and physical vacuum faults.'], ...
                'FontWeight','bold','FontSize',11);
            tabs=uitabgroup(obj.Root);
            plotTab=uitab(tabs,'Title','PUBLICATION FIGURES');
            dataTab=uitab(tabs,'Title','SOURCE DATA & METRICS');
            qaTab=uitab(tabs,'Title','AUDIT & VALIDATION STATUS');
            obj.buildFigures(plotTab);
            obj.buildData(dataTab);
            q=uigridlayout(qaTab,[2 1]);q.RowHeight={32,'1x'};q.Padding=[8 8 8 8];
            uilabel(q,'Text',['Read this report before using figures as validation. ' ...
                'Synthetic pump-fault predictions are NOT experimental observations.']);
            obj.SummaryArea=uitextarea(q,'Editable','off','Value',{'No results loaded.'}, ...
                'FontName','Consolas');
            % Do not auto-load a saved run on navigation. Historical data
            % must be opened by an explicit user action.
        end
        function runAnalysis(obj)
            obj.clearLoaded();
            if strcmp(obj.Mode.Value,'Quick check (synthetic)'),mode='smoke';else,mode='full';end
            root=STEVE_App.services.PublicationResultsService.resultsRoot();
            if ~isfolder(root),mkdir(root);end
            timeStamp=datestr(now,'yyyymmdd_HHMMSS');
            output=fullfile(root,['GUI_' upper(mode) '_' timeStamp]);
            index=1;
            while isfolder(output)
                index=index+1;output=fullfile(root, ...
                    sprintf('GUI_%s_%s_%d',upper(mode),timeStamp,index));
            end
            obj.Status.Text=['Executing ' mode ' MATLAB physics/results pipeline. MATLAB may be busy.'];
            drawnow;
            try
                answer=phase23_run_all(mode,'OutputDirectory',output, ...
                    'GenerateFigures',true,'RunOnsetSweep',strcmp(mode,'full'), ...
                    'IncludeRegenerationValidation',strcmp(mode,'full'));
                obj.loadRun(output);
                obj.Status.Text=sprintf([ ...
                    '%s completed. Acceptance: %d PASS, %d FAIL, %d UNVERIFIED. Figures: %s'], ...
                    upper(mode),answer.acceptance.counts.passed, ...
                    answer.acceptance.counts.failed, ...
                    answer.acceptance.counts.unverified, ...
                    answer.run.status.figureGeneration);
                if answer.acceptance.counts.failed>0 || ...
                        ~startsWith(answer.run.status.figureGeneration,'PASS')
                    uialert(obj.window(), ...
                        'Some acceptance checks failed or figures were not all generated. Inspect the Audit tab and output folder.', ...
                        'Review results before publication','Icon','warning');
                end
            catch ME
                if STEVE_App.services.PublicationResultsService.isResultsFolder(output)
                    obj.loadRun(output);
                end
                obj.Status.Text=['Analysis FAILED: ' ME.message];
                uialert(obj.window(),getReport(ME,'basic','hyperlinks','off'), ...
                    'Analysis did not complete','Icon','error');
            end
        end
        function clearLoaded(obj)
            % Reset presentation only; never remove source files on disk.
            obj.Folder='';
            obj.FigureItems=struct('name',{},'png',{},'pdf',{},'label',{});
            obj.TableItems=struct('name',{},'path',{});
            obj.SelectedTable=table();
            obj.PathLabel.Text='No run selected';
            obj.PathLabel.Tooltip='';
            obj.FigurePicker.Items={'No figures loaded'};
            obj.FigureImage.ImageSource='';
            obj.FigureInfo.Text='No run loaded; no image displayed.';
            obj.TablePicker.Items={'No data loaded'};
            obj.Series1.Items={'None'};
            obj.Series2.Items={'None'};
            obj.DataTable.Data=table();
            cla(obj.DataAxes);
            title(obj.DataAxes,'No analysis result loaded');
            obj.DataInfo.Text='No table loaded';
            obj.SummaryArea.Value={'No results loaded.'};
            obj.Status.Text=['No results loaded. Click RUN & GENERATE PLOTS, ' ...
                'Open existing run, or Latest saved run.'];
        end
        function chooseRun(obj)
            root=STEVE_App.services.PublicationResultsService.resultsRoot();
            if ~isfolder(root),mkdir(root);end
            folder=uigetdir(root,'Select a Phase 23 results run directory');
            if isequal(folder,0),return;end
            if ~STEVE_App.services.PublicationResultsService.isResultsFolder(folder)
                uialert(obj.window(),'Selected folder is not a recognized STEVE results run.', ...
                    'Invalid results folder');return
            end
            obj.loadRun(folder);
        end
        function openLatest(obj,quiet)
            if nargin<2,quiet=false;end
            folders=STEVE_App.services.PublicationResultsService.discover();
            if isempty(folders)
                if ~quiet,obj.Status.Text='No saved run found. Run analysis to generate plots.';end
                return
            end
            obj.loadRun(folders{1});
        end
        function loadRun(obj,folder)
            obj.Folder=folder;
            obj.FigureItems=STEVE_App.services.PublicationResultsService.figures(folder);
            obj.TableItems=STEVE_App.services.PublicationResultsService.tables(folder);
            obj.PathLabel.Text=folder;
            obj.PathLabel.Tooltip=folder;
            if isempty(obj.FigureItems)
                obj.FigurePicker.Items={'No PNG figures generated'};
                obj.FigureImage.ImageSource='';
                obj.FigureInfo.Text='No exported figure PNGs. Check the Audit tab.';
            else
                obj.FigurePicker.Items={obj.FigureItems.label};
                obj.FigurePicker.Value=obj.FigurePicker.Items{1};
                obj.showFigure();
            end
            if isempty(obj.TableItems)
                obj.TablePicker.Items={'No CSV files available'};
                obj.SelectedTable=table();obj.DataTable.Data=table();
                obj.DataInfo.Text='No generated CSV files available';
                cla(obj.DataAxes);
            else
                obj.TablePicker.Items={obj.TableItems.name};
                preferred=find(contains({obj.TableItems.name},'complete_histories.csv'),1);
                if isempty(preferred),preferred=1;end
                obj.TablePicker.Value=obj.TablePicker.Items{preferred};
                obj.loadData();
            end
            report=STEVE_App.services.PublicationResultsService.readSummary(folder);
            obj.SummaryArea.Value=splitlines(string(report));
            provenance='Run provenance unknown';
            if contains(lower(report),'mode: smoke')
                provenance='SYNTHETIC smoke diagnostics';
            elseif contains(lower(report),'mode: full')
                provenance='Full-model run; check held-out accuracy';
            end
            obj.Status.Text=sprintf(['EXPLICITLY LOADED RUN (may differ from active GUI inputs): ' ...
                '%s | %d figure(s), %d CSV table(s). Read audit before citing.'], ...
                provenance,numel(obj.FigureItems),numel(obj.TableItems));
        end
        function buildFigures(obj,parent)
            grid1=uigridlayout(parent,[3 1]);
            grid1.RowHeight={38,'1x',43};grid1.ColumnWidth={'1x'};
            grid1.Padding=[8 8 8 8];grid1.RowSpacing=6;
            ctr=uigridlayout(grid1,[1 5]);
            ctr.ColumnWidth={100,'1x',85,85,125};ctr.Padding=[0 0 0 0];
            uilabel(ctr,'Text','Figure:');
            obj.FigurePicker=uidropdown(ctr,'Items',{'No figures loaded'}, ...
                'ValueChangedFcn',@(~,~)obj.showFigure());
            uibutton(ctr,'Text','Previous','ButtonPushedFcn',@(~,~)obj.shiftFigure(-1));
            uibutton(ctr,'Text','Next','ButtonPushedFcn',@(~,~)obj.shiftFigure(1));
            uibutton(ctr,'Text','Open output folder','ButtonPushedFcn',@(~,~)obj.openFolder());
            obj.FigureImage=uiimage(grid1,'ScaleMethod','fit');
            foot=uigridlayout(grid1,[1 4]);foot.ColumnWidth={'1x',160,160,165};
            foot.Padding=[0 0 0 0];
            obj.FigureInfo=uilabel(foot,'Text','No plot selected','FontSize',10);
            uibutton(foot,'Text','Export displayed PNG', ...
                'ButtonPushedFcn',@(~,~)obj.exportFigure('png'));
            uibutton(foot,'Text','Export vector PDF', ...
                'ButtonPushedFcn',@(~,~)obj.exportFigure('pdf'));
            uibutton(foot,'Text','Open full-resolution', ...
                'ButtonPushedFcn',@(~,~)obj.openFigure());
        end
        function buildData(obj,parent)
            g=uigridlayout(parent,[3 1]);
            g.RowHeight={40,'1x',210};g.Padding=[8 8 8 8];g.RowSpacing=6;
            header=uigridlayout(g,[1 7]);
            header.ColumnWidth={55,'2x',140,80,70,'1x',120};
            header.Padding=[0 0 0 0];
            uilabel(header,'Text','CSV:');
            obj.TablePicker=uidropdown(header,'Items',{'No data loaded'}, ...
                'ValueChangedFcn',@(~,~)obj.loadData());
            uibutton(header,'Text','Export source CSV','ButtonPushedFcn',@(~,~)obj.exportSourceCSV());
            uilabel(header,'Text','Plot Y:');
            obj.Series1=uidropdown(header,'Items',{'None'}, ...
                'ValueChangedFcn',@(~,~)obj.drawData());
            obj.Series2=uidropdown(header,'Items',{'None'}, ...
                'ValueChangedFcn',@(~,~)obj.drawData());
            obj.DataInfo=uilabel(header,'Text','CSV values only','FontSize',10);
            obj.DataAxes=uiaxes(g);grid(obj.DataAxes,'on');
            title(obj.DataAxes,'Select a generated table');
            obj.DataTable=uitable(g,'Data',table(),'ColumnSortable',true);
        end
        function showFigure(obj)
            if isempty(obj.FigureItems),return;end
            i=find(strcmp({obj.FigureItems.label},obj.FigurePicker.Value),1);
            if isempty(i),return;end
            item=obj.FigureItems(i);
            if isfile(item.png)
                obj.FigureImage.ImageSource=item.png;
                if ~isempty(item.pdf)
                    typeLabel='vector PDF available';
                else
                    typeLabel='PNG only';
                end
                obj.FigureInfo.Text=sprintf('%s | generated image; %s',item.name,typeLabel);
            else
                obj.FigureImage.ImageSource='';
                obj.FigureInfo.Text='Source image missing. No substitute plotted.';
            end
        end
        function shiftFigure(obj,dir)
            if isempty(obj.FigureItems),return;end
            ii=find(strcmp({obj.FigureItems.label},obj.FigurePicker.Value),1);
            if isempty(ii),ii=1;end
            ii=max(1,min(numel(obj.FigureItems),ii+dir));
            obj.FigurePicker.Value=obj.FigureItems(ii).label;obj.showFigure();
        end
        function loadData(obj)
            if isempty(obj.TableItems),return;end
            ix=find(strcmp({obj.TableItems.name},obj.TablePicker.Value),1);
            if isempty(ix),return;end
            try
                [t,preview]=STEVE_App.services.PublicationResultsService.readTable( ...
                    obj.TableItems(ix).path,200);
                obj.SelectedTable=t;
                obj.DataTable.Data=preview;
                names=t.Properties.VariableNames;
                numeric=names(varfun(@isnumeric,t,'OutputFormat','uniform'));
                if isempty(numeric)
                    obj.Series1.Items={'None'};
                    obj.Series1.Value='None';
                    obj.Series2.Items={'None'};
                    obj.Series2.Value='None';
                else
                    obj.Series1.Items=numeric;
                    a=find(contains(lower(numeric),'nominalloading'),1);
                    if isempty(a),a=1;end
                    obj.Series1.Value=numeric{a};
                    obj.Series2.Items=[{'None'} numeric];
                    b=find(contains(lower(numeric),'faultloading'),1);
                    if isempty(b),obj.Series2.Value='None';else,obj.Series2.Value=numeric{b};end
                end
                obj.DataInfo.Text=sprintf('%d rows / %d variables (first 200 shown)',height(t),width(t));
                obj.drawData();
            catch ME
                obj.SelectedTable=table();obj.DataTable.Data=table();
                cla(obj.DataAxes);obj.DataInfo.Text=['CSV read failed: ' ME.message];
                uialert(obj.window(),getReport(ME,'basic','hyperlinks','off'),'Data read error');
            end
        end
        function drawData(obj)
            ax=obj.DataAxes;cla(ax);
            t=obj.SelectedTable;
            if isempty(t) || height(t)==0,return;end
            names=t.Properties.VariableNames;
            if ismember('time_min',names)
                x=t.time_min(:);xlabel(ax,'Time (min)');
            elseif ismember('Cycle',names)
                x=t.Cycle(:);xlabel(ax,'Cycle number');
            elseif ismember('cycle',names)
                x=t.cycle(:);xlabel(ax,'Cycle number');
            else
                x=(1:height(t)).';xlabel(ax,'Row index');
            end
            ix=unique(round(linspace(1,height(t),min(height(t),2000))));
            hold(ax,'on');
            series={obj.Series1.Value,obj.Series2.Value};
            styles={'-','--'};
            for k=1:2
                name=series{k};
                if strcmp(name,'None') || ~ismember(name,names),continue;end
                y=t.(name);
                if ~isnumeric(y),continue;end
                plot(ax,x(ix),y(ix),styles{k},'LineWidth',1.5, ...
                    'DisplayName',strrep(name,'_',' '));
            end
            grid(ax,'on');legend(ax,'show','Location','best');
            title(ax,obj.TablePicker.Value,'Interpreter','none');
            ylabel(ax,'Original CSV units (see column names)');
            hold(ax,'off');
        end
        function exportFigure(obj,kind)
            if isempty(obj.FigureItems),obj.warnNo('figure');return;end
            i=find(strcmp({obj.FigureItems.label},obj.FigurePicker.Value),1);
            if isempty(i),return;end
            source=obj.FigureItems(i).(kind);
            if isempty(source) || ~isfile(source)
                uialert(obj.window(),['No source ' upper(kind) ' exists for this figure.'], ...
                    'Export unavailable');return
            end
            obj.exportCopy(source,['*.' kind]);
        end
        function exportSourceCSV(obj)
            if isempty(obj.TableItems),obj.warnNo('CSV');return;end
            i=find(strcmp({obj.TableItems.name},obj.TablePicker.Value),1);
            if isempty(i),return;end
            obj.exportCopy(obj.TableItems(i).path,'*.csv');
        end
        function exportCopy(obj,source,filter)
            [~,base,ext]=fileparts(source);
            [file,path]=uiputfile(filter,'Export unmodified source file',[base ext]);
            if isequal(file,0),return;end
            try
                [ok,msg]=copyfile(source,fullfile(path,file),'f');
                assert(ok,'STEVE:GUI:ExportFailed','%s',msg);
                obj.Status.Text=['Exported exact source file: ' fullfile(path,file)];
            catch ME
                uialert(obj.window(),ME.message,'Export failed');
            end
        end
        function openFigure(obj)
            if isempty(obj.FigureItems),return;end
            i=find(strcmp({obj.FigureItems.label},obj.FigurePicker.Value),1);
            if ~isempty(i) && isfile(obj.FigureItems(i).png)
                winopen(obj.FigureItems(i).png);
            end
        end
        function openFolder(obj)
            if ~isempty(obj.Folder) && isfolder(obj.Folder)
                winopen(obj.Folder);
            end
        end
        function warnNo(obj,what)
            uialert(obj.window(),['No ' what ' results loaded. Run the analysis first.'],'No results');
        end
        function fig=window(obj)
            fig=ancestor(obj.Parent,'figure');
        end
    end
end
