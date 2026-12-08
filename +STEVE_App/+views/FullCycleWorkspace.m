classdef FullCycleWorkspace < handle
    %FULLCYCLEWORKSPACE Complete 80+80 min cycles using authoritative solver data.
    % Uses dynamic vacuum in both scenarios; no synthetic fault curves.
    properties (Access=private)
        Parent
        Backend
        Theme
        Inputs = struct()
        Ax
        Table
        Status
        Study = []
        PlotNames
    end
    methods
        function obj = FullCycleWorkspace(parent,backend,theme,varargin)
            obj.Parent = parent;
            obj.Backend = backend;
            obj.Theme = theme;
        end
        function build(obj)
            % Phase 28: three readable control columns instead of five
            % narrow text cells. Full labels remain visible and each value
            % occupies its own row; no simulation starts on construction.
            g = uigridlayout(obj.Parent,[3 1]);
            g.RowHeight = {190,74,'1x'};
            setappdata(g,'STEVEFullCycleLayout',true);
            g.ColumnWidth = {'1x'};
            g.Padding = [9 9 9 9];
            g.RowSpacing = 7;
            c = uigridlayout(g,[6 3]);
            c.RowHeight = {25,30,25,30,25,30};
            c.ColumnWidth = {'1x','1x','1x'};
            c.RowSpacing = 2;
            c.ColumnSpacing = 12;
            c.Padding = [5 5 5 5];
            p = obj.Backend.getConfiguredCyclicParameters();
            obj.Inputs.mode = obj.dropdown(c,1,'Operation', ...
                {'Nominal','Vacuum degraded'},'Nominal',1);
            obj.Inputs.count = obj.number(c,2,'Cycles (1-25)',6,[1 25],1);
            obj.Inputs.alpha = obj.number(c,3,'Vacuum alpha (0-1)',0.5,[0 1],1);
            obj.Inputs.onset = obj.number(c,1,'Fault onset cycle',4,[1 25],3);
            obj.Inputs.duration = obj.number(c,2,'Fault duration',25,[1 25],3);
            obj.Inputs.pump = obj.number(c,3,'Pump speed scale',1,[0.01 10],3);
            obj.Inputs.heater = obj.number(c,1,'Heater efficiency', ...
                p.model.heaterEfficiency,[0 1],5);
            obj.PlotNames = { ...
                'Outlet CO2 concentration','Normalized breakthrough', ...
                'Mean sorbent loading','Axial loading profile', ...
                'Axial temperature profile','Bed temperature', ...
                'Regeneration pressure','Heater power', ...
                'Residual loading / cycle','Working capacity / cycle', ...
                'Regeneration effectiveness / cycle', ...
                'Nominal vs fault differences', 'CO2 pumped / cycle', ...
                'Breakthrough time / cycle', 'Peak bed temperature / cycle'};
            plotLabel = uilabel(c,'Text','Displayed plot','FontSize',11);
            plotLabel.Layout.Row = 5;
            plotLabel.Layout.Column = [2 3];
            obj.Inputs.plot = uidropdown(c,'Items',obj.PlotNames, ...
                'Value',obj.PlotNames{3});
            obj.Inputs.plot.Layout.Row = 6;
            obj.Inputs.plot.Layout.Column = [2 3];
            obj.Inputs.plot.Tooltip = obj.PlotNames{3};
            obj.Inputs.plot.ValueChangedFcn = @(src,~)obj.onPlotSelection(src);
            % Actions and status have their own readable rows, rather than
            % squeezing the run status into a 50-pixel column.
            bar = uigridlayout(g,[2 4]);
            bar.RowHeight = {29,30};
            bar.ColumnWidth = {'1x','1x','1x','1x'};
            bar.ColumnSpacing = 8;
            bar.RowSpacing = 5;
            bar.Padding = [4 4 4 4];
            obj.Status = uilabel(bar,'Text', ...
                'Ready. Each cycle: 80 min adsorption + 80 min regeneration.', ...
                'FontSize',10,'WordWrap','on');
            obj.Status.Layout.Row = 1;
            obj.Status.Layout.Column = [1 3];
            go = uibutton(bar,'Text','RUN FULL CYCLES', ...
                'ButtonPushedFcn',@(~,~)obj.run());
            go.Layout.Row = 1; go.Layout.Column = 4;
            exportMat = uibutton(bar,'Text','Raw MAT', ...
                'ButtonPushedFcn',@(~,~)obj.exportMAT());
            exportMat.Layout.Row = 2; exportMat.Layout.Column = 1;
            exportCsv = uibutton(bar,'Text','History CSV', ...
                'ButtonPushedFcn',@(~,~)obj.exportCSV());
            exportCsv.Layout.Row = 2; exportCsv.Layout.Column = 2;
            exportMetrics = uibutton(bar,'Text','Metrics CSV', ...
                'ButtonPushedFcn',@(~,~)obj.exportMetrics());
            exportMetrics.Layout.Row = 2; exportMetrics.Layout.Column = 3;
            figButton = uibutton(bar,'Text','Plot PNG/PDF', ...
                'ButtonPushedFcn',@(~,~)obj.exportCurrentFigure());
            figButton.Layout.Row = 2; figButton.Layout.Column = 4;
            % Plot and metric-table views share this SAME analysis workspace,
            % each receiving the available content region. This prevents
            % tiny, clipped plots when a laptop window is not tall enough
            % for a large plot and a large table simultaneously.
            detailTabs = uitabgroup(g);
            plotTab = uitab(detailTabs,'Title','PLOT');
            dataTab = uitab(detailTabs,'Title','CYCLE METRICS');
            plotGrid = uigridlayout(plotTab,[1 1]);
            plotGrid.RowHeight = {'1x'};
            plotGrid.ColumnWidth = {'1x'};
            plotGrid.Padding = [10 10 10 10];
            obj.Ax = uiaxes(plotGrid);
            STEVE_App.graphics.PlotQuality.apply(obj.Ax);
            title(obj.Ax,'Run complete cycles to generate physical histories');
            tableGrid = uigridlayout(dataTab,[1 1]);
            tableGrid.RowHeight = {'1x'};
            tableGrid.ColumnWidth = {'1x'};
            tableGrid.Padding = [8 8 8 8];
            obj.Table = uitable(tableGrid,'ColumnSortable',true);
            obj.Table.FontSize = 10;
            obj.Table.ColumnWidth = 'auto';
            obj.Table.Data = table();
            names = {'mode','count','alpha','onset','duration','pump','heater'};
            for k = 1:numel(names)
                obj.Inputs.(names{k}).ValueChangedFcn = @(~,~)obj.invalidate();
            end
        end
        function invalidate(obj)
            % Changes in local Full Cycle controls also invalidate the
            % backend result used by Packed-Bed Explorer.
            obj.Backend.clearFullCycleComparisonCache();
            obj.Study = [];
            cla(obj.Ax);
            title(obj.Ax,'Inputs changed - rerun the complete physics simulation');
            obj.Table.Data = table();
            obj.Status.Text = 'Inputs changed. Click Run to update.';
            obj.Status.Tooltip = obj.Status.Text;
        end
        function run(obj)
            obj.invalidate();
            n = round(obj.Inputs.count.Value);
            onset = round(obj.Inputs.onset.Value);
            dur = round(obj.Inputs.duration.Value);
            if onset > n && strcmp(obj.Inputs.mode.Value,'Vacuum degraded')
                uialert(ancestor(obj.Parent,'figure'), ...
                    'Fault onset must be no later than the last simulated cycle.', ...
                    'Invalid fault onset');
                return
            end
            if strcmp(obj.Inputs.mode.Value,'Nominal')
                alpha = 1;
                onset = 1;
            else
                alpha = obj.Inputs.alpha.Value;
            end
            obj.Status.Text = sprintf('Computing %d x 160-minute cycles...',n);
            obj.Status.Tooltip = obj.Status.Text;
            drawnow;
            try
                study = obj.Backend.runCompleteCycleComparison(n,alpha,onset,dur, ...
                    obj.Inputs.pump.Value,obj.Inputs.heater.Value);
                obj.Study = study;
                obj.Table.Data = obj.metricsTable();
                if n > 1
                    steady = study.nominal.cyclicSteadyState.reachedSteadyState;
                    steadyLabel = 'not yet';
                    if steady,steadyLabel='yes (<1%%)';end
                else
                    steadyLabel = 'N/A';
                end
                obj.Status.Text = sprintf('Complete: %d cycles (%.0f min); CSS: %s. Model only.', ...
                    n,study.nominal.totalDuration_s/60,steadyLabel);
                obj.Status.Tooltip = obj.Status.Text;
                obj.draw();
            catch ME
                obj.Status.Text = 'Simulation failed. See error dialog.';
                obj.Status.Tooltip = obj.Status.Text;
                uialert(ancestor(obj.Parent,'figure'), ...
                    getReport(ME,'basic','hyperlinks','off'), ...
                    'Full-cycle simulation failed');
            end
        end
        function draw(obj)
            if isempty(obj.Study) || ~isvalid(obj.Ax),return;end
            ax = obj.Ax;
            cla(ax);hold(ax,'on');grid(ax,'on');
            st = obj.Study;
            plotKind = obj.Inputs.plot.Value;
            isFault = strcmp(obj.Inputs.mode.Value,'Vacuum degraded');
            nominal = st.nominal;
            degraded = st.degraded;
            hn = STEVE_DigitalTwin.analysis.cycles.concatenateHistories(nominal);
            hd = STEVE_DigitalTwin.analysis.cycles.concatenateHistories(degraded);
            t = hn.t/60;tf = hd.t/60;
            useCycles = any(strcmp(plotKind,{ ...
                'Residual loading / cycle','Working capacity / cycle', ...
                'Regeneration effectiveness / cycle','Nominal vs fault differences', ...
                'CO2 pumped / cycle','Breakthrough time / cycle', ...
                'Peak bed temperature / cycle'}));
            spatial = contains(plotKind,'Axial');
            if strcmp(plotKind,'Outlet CO2 concentration')
                obj.lines(ax,t,hn.Cout_mol_m3,tf,hd.Cout_mol_m3,isFault);
                ylabel(ax,'Outlet CO2 [mol/m^3], adsorption only');
            elseif strcmp(plotKind,'Normalized breakthrough')
                obj.lines(ax,t,hn.normalizedOutlet,tf,hd.normalizedOutlet,isFault);
                ylabel(ax,'Outlet CO2 mole fraction / inlet CO2 mole fraction');
            elseif strcmp(plotKind,'Mean sorbent loading')
                obj.lines(ax,t,hn.meanLoading,tf,hd.meanLoading,isFault);
                ylabel(ax,'Mean sorbent loading [mol/kg]');
            elseif strcmp(plotKind,'Bed temperature')
                obj.lines(ax,t,hn.meanTemperature,tf,hd.meanTemperature,isFault);
                ylabel(ax,'Mean bed temperature [K]');
            elseif strcmp(plotKind,'Regeneration pressure')
                pn = hn.pressure_mmHg; pf = hd.pressure_mmHg;
                pn(~strcmp(hn.phase,'desorption')) = NaN;
                pf(~strcmp(hd.phase,'desorption')) = NaN;
                obj.lines(ax,t,pn,tf,pf,isFault);
                ylabel(ax,'Regeneration absolute pressure [mmHg]');
            elseif strcmp(plotKind,'Heater power')
                obj.lines(ax,t,hn.heaterPower,tf,hd.heaterPower,isFault);
                ylabel(ax,'Heater command [W]');
            elseif spatial
                % Last adsorption phase: representative start, midpoint and end.
                choice = nominal.cycles{end};
                if strcmp(plotKind,'Axial loading profile')
                    z = choice.adsorption.z(:);
                    vals = choice.adsorption.q;
                    unit = 'Sorbent loading [mol/kg]';
                else
                    z = choice.adsorption.z(:);
                    vals = choice.adsorption.T;
                    unit = 'Bed temperature [K]';
                end
                indices = unique([1,round(size(vals,2)/2),size(vals,2)]);
                for j = 1:numel(indices)
                    i = indices(j);
                    plot(ax,z,vals(:,i),'-o', ...
                        'DisplayName',sprintf('Adsorption t=%.1f min',choice.adsorption.t(i)/60));
                end
                des = choice.desorption;
                if strcmp(plotKind,'Axial loading profile')
                    dv = des.q;
                else
                    dv = des.T;
                end
                indicesDes = unique([1,round(size(dv,2)/2),size(dv,2)]);
                for j=1:numel(indicesDes)
                    i=indicesDes(j);
                    plot(ax,z,dv(:,i),'--', ...
                        'DisplayName',sprintf('Desorption t=%.1f min',des.t(i)/60));
                end
                xlabel(ax,'Axial coordinate [m]'); ylabel(ax,unit);
            elseif useCycles
                m = st.summary;
                kk = [m.cycle];
                switch plotKind
                    case 'Residual loading / cycle'
                        a=[m.nominalResidualLoading_mol_kg];b=[m.faultResidualLoading_mol_kg];
                        unit='Residual loading [mol/kg]';
                    case 'Working capacity / cycle'
                        a=[m.nominalWorkingCapacity_mol_kg];b=[m.faultWorkingCapacity_mol_kg];
                        unit='Working capacity [mol/kg]';
                    case 'Regeneration effectiveness / cycle'
                        a=[m.nominalRegenerationEffectiveness];b=[m.faultRegenerationEffectiveness];
                        unit='Regeneration effectiveness [-]';
                    case 'Nominal vs fault differences'
                        a=zeros(size(kk)); b=[m.faultResidualLoading_mol_kg]-[m.nominalResidualLoading_mol_kg];
                        unit='Residual loading difference (fault - nominal) [mol/kg]';
                    case 'CO2 pumped / cycle'
                        a=[m.nominalCO2Removed_mol];b=[m.faultCO2Removed_mol];
                        unit='Regeneration CO2 pumped [mol]';
                    case 'Breakthrough time / cycle'
                        a=[m.nominalBreakthrough_s]/60;b=[m.faultBreakthrough_s]/60;
                        unit='5% sustained breakthrough time [min; NaN = no sustained crossing]';
                    otherwise
                        a=[m.nominalPeakTemperature_K];b=[m.faultPeakTemperature_K];
                        unit='Peak regeneration bed temperature [K]';
                end
                obj.lines(ax,kk,a,kk,b,isFault);
                xlabel(ax,'Cycle number'); ylabel(ax,unit);
            end
            if ~spatial && ~useCycles
                xlabel(ax,'Elapsed time [min]');
                durationMin = (nominal.parameters.adsorption.duration+ ...
                    nominal.parameters.desorption.duration)/60;
                for i = 1:nominal.nCycles
                    xline(ax,(i-1)*durationMin+ ...
                        nominal.parameters.adsorption.duration/60,':','HandleVisibility','off');
                    if i<nominal.nCycles
                        xline(ax,i*durationMin,'--','HandleVisibility','off');
                    end
                end
                xlim(ax,[0 nominal.totalDuration_s/60]);
            end
            title(ax,plotKind,'Interpreter','none');
            if ~isempty(findobj(ax,'Type','line'))
                legend(ax,'show','Location','best','FontSize',9,'Box','off');
            end
            STEVE_App.graphics.PlotQuality.apply(ax);
            hold(ax,'off');
        end
        function tab = metricsTable(obj)
            m = obj.Study.summary;
            rn = [m.nominalResidualLoading_mol_kg].';
            rf = [m.faultResidualLoading_mol_kg].';
            cn = [m.nominalWorkingCapacity_mol_kg].';
            cf = [m.faultWorkingCapacity_mol_kg].';
            tab = table([m.cycle].',[m.alpha].',rn,rf,rf-rn, ...
                cn,cf,cf-cn,[NaN;diff(cn)],[NaN;diff(rn)], ...
                [m.nominalRegenerationEffectiveness].', ...
                [m.faultRegenerationEffectiveness].', ...
                ([m.faultRegenerationEffectiveness]-[m.nominalRegenerationEffectiveness]).', ...
                [m.nominalFinalPressure_Pa].',[m.faultFinalPressure_Pa].', ...
                ([m.faultFinalPressure_Pa]-[m.nominalFinalPressure_Pa]).', ...
                [m.nominalPeakPressure_Pa].',[m.faultPeakPressure_Pa].', ...
                [m.nominalMinimumPressure_Pa].',[m.faultMinimumPressure_Pa].', ...
                [m.nominalBreakthrough_s].',[m.faultBreakthrough_s].', ...
                [m.nominalCO2Removed_mol].',[m.faultCO2Removed_mol].', ...
                ([m.faultCO2Removed_mol]-[m.nominalCO2Removed_mol]).', ...
                'VariableNames',{'Cycle','Alpha','NominalResidual_mol_kg', ...
                'FaultResidual_mol_kg','DeltaResidual_mol_kg', ...
                'NominalCapacity_mol_kg','FaultCapacity_mol_kg','DeltaCapacity_mol_kg', ...
                'DeltaNominalCapacityPrev_mol_kg','DeltaNominalResidualPrev_mol_kg', ...
                'NominalEffectiveness','FaultEffectiveness','DeltaEffectiveness', ...
                'NominalPfinal_Pa','FaultPfinal_Pa','DeltaPfinal_Pa', ...
                'NominalPmax_Pa','FaultPmax_Pa','NominalPmin_Pa','FaultPmin_Pa', ...
                'NominalBreakthrough_s','FaultBreakthrough_s', ...
                'NominalCO2Pumped_mol','FaultCO2Pumped_mol','DeltaCO2Pumped_mol'});
        end
        function exportCurrentFigure(obj)
            % Same authoritative axes as the on-screen simulation plot.
            if isempty(obj.Study),obj.noResult();return;end
            [file,folder] = uiputfile({'*.png','300 dpi PNG'; ...
                '*.pdf','Vector PDF'},'Export displayed model plot', ...
                'STEVE_current_simulation.png');
            if isequal(file,0),return;end
            try
                STEVE_App.graphics.PlotQuality.exportAxes(obj.Ax,fullfile(folder,file));
            catch ME
                uialert(ancestor(obj.Parent,'figure'),ME.message,'Plot export failed');
            end
        end
        function exportMAT(obj)
            if isempty(obj.Study),obj.noResult();return;end
            [f,p] = uiputfile('*.mat','Export complete authoritative simulation','STEVE_full_cycles.mat');
            if isequal(f,0),return;end
            study = obj.Study; %#ok<NASGU>
            save(fullfile(p,f),'study','-v7.3');
        end
        function exportCSV(obj)
            if isempty(obj.Study),obj.noResult();return;end
            [f,p] = uiputfile('*.csv','Export full history','STEVE_full_cycle_history.csv');
            if isequal(f,0),return;end
            a = obj.asHistoryTable(obj.Study.nominal,'Nominal');
            if strcmp(obj.Inputs.mode.Value,'Vacuum degraded')
                b = obj.asHistoryTable(obj.Study.degraded,'Vacuum degraded');
                a = [a;b];
            end
            writetable(a,fullfile(p,f));
        end
        function exportMetrics(obj)
            if isempty(obj.Study),obj.noResult();return;end
            [f,p] = uiputfile('*.csv','Export full cycle metrics','STEVE_cycle_metrics.csv');
            if isequal(f,0),return;end
            writetable(struct2table(obj.Study.summary),fullfile(p,f));
        end
    end
    methods(Access=private)
        function onPlotSelection(obj,src)
            src.Tooltip = char(string(src.Value));
            obj.draw();
        end
        function c = dropdown(obj,parent,column,label,items,selection,row)
            lbl=uilabel(parent,'Text',label,'FontSize',11, ...
                'WordWrap','on','Tooltip',label);
            lbl.Layout.Row=row;lbl.Layout.Column=column;
            c=uidropdown(parent,'Items',items,'Value',selection, ...
                'Tooltip',['Selected: ' char(string(selection))]);
            c.Layout.Row=row+1;c.Layout.Column=column;
        end
        function c = number(obj,parent,column,label,value,limits,row)
            lbl=uilabel(parent,'Text',label,'FontSize',11, ...
                'WordWrap','on','Tooltip',label);
            lbl.Layout.Row=row;lbl.Layout.Column=column;
            c=uieditfield(parent,'numeric','Value',value,'Limits',limits);
            c.Layout.Row=row+1;c.Layout.Column=column;
        end
        function lines(obj,ax,t,a,tf,b,isFault)
            plot(ax,t,a,'Color',[0.00 0.36 0.61],'LineWidth',1.8,'DisplayName','Nominal');
            if isFault
                plot(ax,tf,b,'--','Color',[0.82 0.33 0.08], ...
                    'LineWidth',1.8,'DisplayName','Vacuum degraded');
            end
        end
        function tbl = asHistoryTable(obj,res,caseName)
            h=STEVE_DigitalTwin.analysis.cycles.concatenateHistories(res);
            n=numel(h.t);
            tbl=table(repmat({caseName},n,1),h.cycle(:),h.phase(:),h.t(:)/60, ...
                h.Cout_mol_m3(:),h.normalizedOutlet(:),h.meanLoading(:), ...
                h.meanTemperature(:),h.pressure_mmHg(:),h.heaterPower(:), ...
                'VariableNames',{'Scenario','Cycle','Phase','Time_min', ...
                'OutletCO2_mol_m3','NormalizedBreakthrough', ...
                'MeanLoading_mol_kg','BedTemperature_K', ...
                'Pressure_mmHg','HeaterPower_W'});
        end
        function noResult(obj)
            uialert(ancestor(obj.Parent,'figure'),'Run a simulation before exporting.', ...
                'No calculated result');
        end
    end
end
