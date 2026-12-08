function result = phase34_gui_layout_check(mode)
%PHASE34_GUI_LAYOUT_CHECK Structural and optional graphical regression.
% Use 'contract' for lightweight source contracts, 'gui' for MATLAB UI
% inspection of a checker viewer. This never executes STEVE physics.
if nargin < 1, mode='contract'; end
mode=lower(char(mode));
assert(ismember(mode,{'contract','gui'}), ...
    'STEVE:Phase34:Mode','Mode must be contract or gui.');
projectRoot=fileparts(mfilename('fullpath'));
v=fileread(fullfile(projectRoot,'+STEVE_App','+views','ValidationWorkspace.m'));
s=fileread(fullfile(projectRoot,'+STEVE_App','+views','SensitivityWorkspace.m'));
c=fileread(fullfile(projectRoot,'+STEVE_App','+views','CheckerFiguresWorkspace.m'));
p=fileread(fullfile(projectRoot,'+STEVE_App','+services','ValidationService.m'));
assert(contains(v,'group = uitabgroup(container)') && ...
    contains(v,'group.Layout.Row = 1'), ...
    'STEVE:Phase34:CheckerLayout','Physics checker tabgroup not grid anchored.');
assert(contains(s,'shortParameterLabels') && contains(s,'315') && ...
    contains(s,"root.Scrollable = 'on'"), ...
    'STEVE:Phase34:SensitivityLayout','Sensitivity plots lack size/label safeguards.');
assert(contains(c,'controls=uigridlayout(g,[2 4])'), ...
    'STEVE:Phase34:CheckerControls','Checker controls are not in two readable rows.');
assert(contains(p,"fitFile = fullfile(projectInfo.projectFolder,'nominal_fit.mat')"), ...
    'STEVE:Phase34:FitSource','Validation GUI still uses legacy fit silently.');
result=struct('passed',true,'mode',mode,'graphicalTestPerformed',false, ...
    'matlabPhysicsExecuted',false);
if strcmp(mode,'gui')
    f=uifigure('Visible','off','Position',[100 100 1180 760]);
    cleanup=onCleanup(@()delete(f)); %#ok<NASGU>
    grid=uigridlayout(f,[1 1]);
    t=uitabgroup(grid);
    gallery=uitab(t,'Title','Physics verification');
    viewer=STEVE_App.views.CheckerFiguresWorkspace(gallery, ...
        STEVE_App.graphics.Theme.palette()); %#ok<NASGU>
    viewer.build();
    drawnow;
    allGrids=findall(gallery,'-isa','matlab.ui.container.GridLayout');
    assert(~isempty(allGrids),'STEVE:Phase34:GUI','No checker grid was built.');
    assert(numel(findall(gallery,'Type','Axes'))==0, ...
        'STEVE:Phase34:AutoPlot','Checker preview drew plots before Run.');
    result.graphicalTestPerformed=true;
end
fprintf('Phase34 GUI layout (%s) source/UI checks passed; MATLAB solver not run.\n',mode);
end
