classdef CheckerFiguresWorkspace < handle
    %CHECKERFIGURESWORKSPACE Browse legacy checkers' *actual* MATLAB figures.
    % Embedded in the existing Verification & Validation / Physics
    % Verification workspace; it is not a separate publication-results tab.
    % Checker execution is explicit. Nothing runs or loads on navigation.

    properties (Access = private)
        Parent
        Theme
        Service
        CheckerDropdown
        FigureList
        FigurePanel
        FigureTitle
        Status
        Provenance
        RunButton
        BatchButton
        AddButton
        ExportButton
        OpenFigureButton
        Catalog
    end

    methods
        function obj=CheckerFiguresWorkspace(parent,theme)
            obj.Parent=parent;
            obj.Theme=theme;
            obj.Service=STEVE_App.services.CheckerFigureService();
        end

        function build(obj)
            g=uigridlayout(obj.Parent,[4 2]);
            g.RowHeight={70,112,'1x',102};
            g.ColumnWidth={285,'1x'};
            g.Padding=[10 10 10 10];
            g.RowSpacing=8;
            g.ColumnSpacing=8;
            g.Scrollable='on';

            intro=uilabel(g,'Text', ...
                ['CHECKER FIGURES | Run a phase check to generate actual MATLAB plots. ' ...
                'No checker runs automatically. Duplicate numerical figures are shown once.'], ...
                'WordWrap','on','FontWeight','bold','FontSize',12);
            intro.Layout.Row=1; intro.Layout.Column=[1 2];
            intro.FontColor=obj.Theme.Text;

            % Two rows avoid seven fixed-width controls collapsing at 125%
            % Windows scaling. A checker selector remains fully readable.
            controls=uigridlayout(g,[2 4]);
            controls.Layout.Row=2;controls.Layout.Column=[1 2];
            controls.ColumnWidth={'2x','1x',146,132};
            controls.RowHeight={'1x','1x'};
            controls.Padding=[0 2 0 2];
            controls.ColumnSpacing=8; controls.RowSpacing=6;
            obj.Catalog=obj.Service.catalog();
            names={obj.Catalog.name};
            obj.CheckerDropdown=uidropdown(controls,'Items',names, ...
                'Value',names{find(strcmp(names,'phase4_check'),1)}, ...
                'Tooltip','Select a checker. Some historical checks request experimental CSV files.');
            obj.CheckerDropdown.Layout.Row=1;
            obj.CheckerDropdown.Layout.Column=[1 2];
            obj.RunButton=uibutton(controls,'push','Text','Run selected', ...
                'ButtonPushedFcn',@(~,~)obj.runSelected(false));
            obj.RunButton.Layout.Row=1; obj.RunButton.Layout.Column=3;
            obj.AddButton=uibutton(controls,'push','Text','Add selected', ...
                'Tooltip','Run another checker and keep unique figures already in the gallery.', ...
                'ButtonPushedFcn',@(~,~)obj.runSelected(true));
            obj.AddButton.Layout.Row=1; obj.AddButton.Layout.Column=4;
            obj.BatchButton=uibutton(controls,'push','Text','Run eligible batch', ...
                'Tooltip','Only noninteractive plotting scripts; interactive checks must be run separately.', ...
                'ButtonPushedFcn',@(~,~)obj.runBatch());
            obj.BatchButton.Layout.Row=2; obj.BatchButton.Layout.Column=1;
            clearBtn=uibutton(controls,'push','Text','Clear gallery', ...
                'ButtonPushedFcn',@(~,~)obj.clearGallery());
            clearBtn.Layout.Row=2; clearBtn.Layout.Column=2;
            obj.ExportButton=uibutton(controls,'push','Text','Export PNG', ...
                'Enable','off','ButtonPushedFcn',@(~,~)obj.exportSelected());
            obj.OpenFigureButton=uibutton(controls,'push','Text','Open .fig', ...
                'Enable','off','ButtonPushedFcn',@(~,~)obj.openSelected());
            obj.ExportButton.Layout.Row=2;obj.ExportButton.Layout.Column=3;
            obj.OpenFigureButton.Layout.Row=2;obj.OpenFigureButton.Layout.Column=4;

            left=uipanel(g,'Title','Unique generated figures (current checker run)', ...
                'BackgroundColor',obj.Theme.Panel,'ForegroundColor',obj.Theme.Accent);
            left.Layout.Row=3;left.Layout.Column=1;
            lg=uigridlayout(left,[1 1]);lg.Padding=[7 7 7 7];
            obj.FigureList=uilistbox(lg,'Items',{'No figures generated yet'}, ...
                'ValueChangedFcn',@(~,~)obj.showSelected(), ...
                'Tooltip','Each unique numerical figure appears once; source checker(s) are recorded below.');
            obj.FigureList.Enable='off';

            obj.FigurePanel=uipanel(g,'Title','Generated figure preview', ...
                'BackgroundColor',[1 1 1],'ForegroundColor',[0.12 0.18 0.24]);
            obj.FigurePanel.Layout.Row=3;obj.FigurePanel.Layout.Column=2;
            obj.showEmpty();

            footer=uigridlayout(g,[2 1]);
            footer.Layout.Row=4;footer.Layout.Column=[1 2];
            footer.RowHeight={46,44};footer.Padding=[0 0 0 0];
            obj.Status=uilabel(footer,'Text', ...
                'Ready — select a checker and click Run selected.', ...
                'WordWrap','on','FontColor',obj.Theme.Text,'FontSize',11);
            obj.Provenance=uilabel(footer,'Text', ...
                ['Synthetic verification figures are not experimental STEVE validation. ' ...
                'Prior session outputs are not loaded automatically.'], ...
                'WordWrap','on','FontColor',obj.Theme.TextSecondary,'FontSize',10);
        end

        function clearGallery(obj)
            obj.Service.clear();
            obj.refreshList();
            obj.Status.Text='Cleared current checker figures. Nothing will be plotted until Run.';
        end

        function runSelected(obj,accumulate)
            if nargin<2,accumulate=false;end
            name=obj.CheckerDropdown.Value;
            if ~accumulate
                obj.Service.clear();
                obj.refreshList();
            end
            obj.setBusy(true);
            obj.Status.Text=['Running ' name ' ...'];
            drawnow;
            try
                outcome=obj.Service.run(name,accumulate);
                obj.refreshList();
                obj.Status.Text=sprintf('%s: %s | %d unique figure(s), %d duplicate(s).', ...
                    name,outcome.status,outcome.newPlots,outcome.duplicates);
                if strcmp(outcome.status,'FAIL')
                    obj.showError(outcome.message,name);
                end
            catch ME
                obj.Status.Text=['Checker failed: ' ME.message];
                obj.showError(getReport(ME,'basic','hyperlinks','off'),name);
            end
            obj.setBusy(false);
        end

        function runBatch(obj)
            obj.Service.clear();
            obj.refreshList();
            obj.setBusy(true);
            obj.Status.Text='Running eligible noninteractive checker scripts ...';
            drawnow;
            try
                outcomes=obj.Service.runBatch(@(msg)obj.updateProgress(msg));
                fails=sum(cellfun(@(r)strcmp(r.status,'FAIL'),outcomes));
                obj.refreshList();
                obj.Status.Text=sprintf( ...
                    'Batch complete: %d checker(s), %d failure(s), %d unique figure(s).', ...
                    numel(outcomes),fails,numel(obj.Service.Entries));
                if fails>0
                    details=cellfun(@(r)sprintf('%s: %s',r.checker,r.message), ...
                        outcomes(cellfun(@(r)strcmp(r.status,'FAIL'),outcomes)), ...
                        'UniformOutput',false);
                    obj.showError(strjoin(details,newline),'Checker batch failures');
                end
            catch ME
                obj.Status.Text=['Batch failed: ' ME.message];
                obj.showError(getReport(ME,'basic','hyperlinks','off'),'Checker batch');
            end
            obj.setBusy(false);
        end

        function updateProgress(obj,msg)
            if isvalid(obj.Status)
                obj.Status.Text=msg;
                drawnow limitrate;
            end
        end

        function setBusy(obj,yes)
            flag='on';
            if yes,flag='off';end
            obj.RunButton.Enable=flag;
            obj.BatchButton.Enable=flag;
            obj.AddButton.Enable=flag;
        end

        function refreshList(obj)
            e=obj.Service.Entries;
            if isempty(e)
                obj.FigureList.Items={'No figures generated yet'};
                obj.FigureList.Value=obj.FigureList.Items{1};
                obj.FigureList.Enable='off';
                obj.ExportButton.Enable='off';
                obj.OpenFigureButton.Enable='off';
                obj.showEmpty();
                return;
            end
            items=cell(1,numel(e));
            for k=1:numel(e)
                items{k}=sprintf('%02d  %s',k,e(k).title);
            end
            obj.FigureList.Items=items;
            obj.FigureList.Value=items{1};
            obj.FigureList.Enable='on';
            obj.ExportButton.Enable='on';
            obj.OpenFigureButton.Enable='on';
            obj.showSelected();
        end

        function showEmpty(obj)
            delete(obj.FigurePanel.Children);
            g=uigridlayout(obj.FigurePanel,[1 1]);
            uilabel(g,'Text', ...
                'No checker output — Run selected checker to create a plot.', ...
                'HorizontalAlignment','center','FontColor',[0.25 0.30 0.34], ...
                'WordWrap','on');
        end

        function index=selectedIndex(obj)
            index=[];
            if isempty(obj.Service.Entries),return;end
            textValue=obj.FigureList.Value;
            parts=regexp(textValue,'^\s*(\d+)','tokens','once');
            if isempty(parts),return;end
            index=str2double(parts{1});
            if ~isscalar(index)||index<1||index>numel(obj.Service.Entries)
                index=[];
            end
        end

        function showSelected(obj)
            index=obj.selectedIndex();
            if isempty(index),obj.showEmpty();return;end
            entry=obj.Service.Entries(index);
            delete(obj.FigurePanel.Children);
            g=uigridlayout(obj.FigurePanel,[2 1]);
            g.RowHeight={35,'1x'};
            g.Padding=[8 8 8 8];
            head=uilabel(g,'Text',entry.title,'WordWrap','on', ...
                'FontWeight','bold','FontColor',[0.12 0.18 0.24]);
            head.Tooltip=entry.title;
            uiimage(g,'ImageSource',entry.png,'ScaleMethod','fit');
            if isfile(entry.fig)
                obj.OpenFigureButton.Enable='on';
            else
                obj.OpenFigureButton.Enable='off';
            end
            obj.Provenance.Text=sprintf('Source checker(s): %s | %s', ...
                strjoin(entry.sources,', '),entry.classification);
            obj.Provenance.Tooltip=obj.Provenance.Text;
        end

        function exportSelected(obj)
            idx=obj.selectedIndex();if isempty(idx),return;end
            e=obj.Service.Entries(idx);
            [name,folder]=uiputfile('*.png','Export checker plot', ...
                [e.source '_plot.png']);
            if isequal(name,0),return;end
            [ok,msg]=copyfile(e.png,fullfile(folder,name));
            if ~ok,obj.showError(msg,'Export failed');end
        end

        function openSelected(obj)
            idx=obj.selectedIndex();if isempty(idx),return;end
            e=obj.Service.Entries(idx);
            if ~isfile(e.fig)
                obj.showError('The editable MATLAB figure file is missing.', ...
                    'Figure missing');return;
            end
            openfig(e.fig,'new','visible');
        end

        function showError(obj,message,header)
            fig=ancestor(obj.Parent,'figure');
            if isgraphics(fig)
                uialert(fig,message,header);
            else
                warning('STEVE:CheckerGallery:Failure','%s: %s',header,message);
            end
        end
    end
end
