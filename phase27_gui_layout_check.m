function report = phase27_gui_layout_check(mode)
%PHASE27_GUI_LAYOUT_CHECK GUI navigation and figure-integrity regression.
%   phase27_gui_layout_check('contract') - no graphics / no physics
%   phase27_gui_layout_check('gui')      - constructs GUI views, NO SOLVERS
%
% This test verifies the GUI contract and detects overcommitted fixed grid
% columns on the tested UI dimensions. It does not certify pixel-perfect
% appearance on all screens and does not validate STEVE physical results.
if nargin<1,mode='contract';end
mode=lower(char(mode));
assert(any(strcmp(mode,{'contract','gui'})),'Use contract or gui');
project=fileparts(mfilename('fullpath'));
main=fileread(fullfile(project,'+STEVE_App','MainApp.m'));
full=fileread(fullfile(project,'+STEVE_App','+views','FullCycleWorkspace.m'));
assert(~contains(main,"'publication_results'") && ...
    ~contains(main,"Publication Results & Data"), ...
    'STEVE:Phase27:Navigation','Publication Results tab is still exposed.');
assert(contains(main,'exportVisiblePlots') && ...
       contains(main,'exportVisiblePlotData') && ...
       contains(main,'this.fitWorkspace()'), ...
    'STEVE:Phase27:ExportMenu','Missing integrated export/resize actions.');
assert(contains(full,'exportCurrentFigure') && ...
       contains(full,"c.ColumnWidth = {'1x','1x','1x'}"), ...
    'STEVE:Phase27:FullCycle','Readable responsive controls or in-tab export missing.');
assert(isfile(fullfile(project,'+STEVE_App','+graphics','PlotQuality.m')), ...
    'STEVE:Phase27:PlotQuality','Missing central plot quality helper.');
old=phase26_explicit_run_gui_check('contract');
assert(old.passed,'STEVE:Phase27:RunGate', ...
    'Prior explicit-run contract did not pass.');
report=struct('passed',true,'mode',mode, ...
    'publicationResultsTabRemoved',true,'plotExportIntegrated',true, ...
    'originalNavigationContractPassed',true,'guiConstruction','UNVERIFIED', ...
    'physicalValidationPerformed',false);
if strcmp(mode,'gui')
    fig=[];
    try
        backend=STEVE_App.services.BackendService('',project);
        theme=STEVE_App.graphics.Theme.palette();
        fig=uifigure('Visible','off','Position',[100 100 1180 820], ...
            'Name','Phase 27 passive layout regression');
        panel=uipanel(fig,'Position',[15 15 1140 770]);
        workspace=STEVE_App.views.FullCycleWorkspace(panel,backend,theme);
        workspace.build();
        drawnow;
        STEVE_App.graphics.PlotQuality.fitGrids(panel);
        ax=findall(panel,'-isa','matlab.ui.control.UIAxes');
        assert(numel(ax)==1,'STEVE:Phase27:Axes', ...
            'Full Cycle workspace must contain one controlled plot axes.');
        assert(isempty(STEVE_App.graphics.PlotQuality.dataAxes(panel)), ...
            'STEVE:Phase27:PrematurePlot', ...
            'Full Cycle workspace rendered computed data before Run.');
        buttons=findall(panel,'-isa','matlab.ui.control.Button');
        texts=string({buttons.Text});
        assert(any(contains(texts,'RUN FULL CYCLES')) && ...
               any(contains(texts,'Plot PNG/PDF')), ...
               'STEVE:Phase27:Controls', ...
               'Run and plot-export controls are not both available.');
        issues=STEVE_App.graphics.PlotQuality.gridOverflows(panel);
        assert(isempty(issues),'STEVE:Phase27:FixedWidthOverflow', ...
            'At least one fixed-width grid does not fit at 1180 x 820.');
        report.guiConstruction='PASS: Full Cycle controls, empty plot and grid fit';
    catch ME
        if ~isempty(fig) && isvalid(fig),delete(fig);end
        rethrow(ME);
    end
    if ~isempty(fig) && isvalid(fig),delete(fig);end
end
fprintf('Phase27 %s: %s. Runtime physical validation NOT performed.\n', ...
    upper(mode),report.guiConstruction);
end
