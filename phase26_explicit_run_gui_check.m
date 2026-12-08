function report = phase26_explicit_run_gui_check(mode)
%PHASE26_EXPLICIT_RUN_GUI_CHECK Passive-navigation regression.
%   phase26_explicit_run_gui_check('contract')  % does not run physics
%   phase26_explicit_run_gui_check('gui')       % creates GUI workspaces
%
% Tests result provenance and explicit-only methods. A PASS here is NOT
% experimental validation, end-to-end V-HAB, or acceptance of physics.
if nargin<1,mode='contract';end
mode=lower(char(mode));
assert(any(strcmp(mode,{'contract','gui'})), ...
    'STEVE:Phase26:Mode','Use contract or gui');
project=fileparts(mfilename('fullpath'));
backend=STEVE_App.services.BackendService('',project);
% A passive read in a new session must fail rather than simulate.
blocked=false;
try
    backend.getPackedBedExplorerData('existing');
catch ME
    blocked=strcmp(ME.identifier,'STEVE:GUI:NoExplorerResults');
end
assert(blocked,'STEVE:Phase26:ImplicitSolve', ...
    'Empty session unexpectedly supplied a Packed-Bed Explorer result.');
cache=backend.getSavedSensitivityResults();
assert(isempty(fieldnames(cache)), ...
    'STEVE:Phase26:ImplicitSensitivity', ...
    'A fresh backend must not contain sensitivity simulation results.');
% An invalid edit must not create fake results or invoke a solver.
invalid = backend.setConfigurationValue('invalidParameter',1);
assert(~invalid.success && isempty(fieldnames(backend.getSavedSensitivityResults())), ...
    'STEVE:Phase26:RejectedEdit', ...
    'Rejected configuration edit changed the result provenance.');
% The source routes must not call a solver or silently load a past run.
main=fileread(fullfile(project,'+STEVE_App','MainApp.m'));
sensitivity=fileread(fullfile(project,'+STEVE_App','+views','SensitivityWorkspace.m'));
publication=fileread(fullfile(project,'+STEVE_App','+views','PublicationResultsWorkspace.m'));
assert(contains(main,"this.buildPackedBedExplorer();") && ...
    contains(main,"if nargin<2,action='initial';end"), ...
    'STEVE:Phase26:ExplorerEntry','Explorer navigation must be passive.');
assert(contains(sensitivity,"if nargin<2,action='initial';end") && ...
    contains(sensitivity,"this.buildLanding();"), ...
    'STEVE:Phase26:SensitivityEntry','Sensitivity navigation must be passive.');
assert(~contains(publication,'obj.openLatest(true);') && ...
    contains(publication,'function clearLoaded(obj)'), ...
    'STEVE:Phase26:PublicationEntry', ...
    'Publication results must not auto-load a saved run.');
report=struct('passed',true,'mode',mode,'noImplicitPackedBedSolve',blocked, ...
    'noImplicitSensitivityCache',true,'guiConstruction','UNVERIFIED', ...
    'experimentalValidationPerformed',false,'vhabIntegrationVerified',false);
if strcmp(mode,'gui')
    fig=[];
    try
        fig=uifigure('Visible','off','Position',[100 100 1200 850], ...
            'Name','STEVE Phase26 GUI smoke');
        panel=uipanel(fig,'Position',[1 1 1150 800]);
        theme=STEVE_App.graphics.Theme.palette();
        sensitivityView=STEVE_App.views.SensitivityWorkspace(panel,backend,theme);
        sensitivityView.buildOverview();
        drawnow;
        assert(~isempty(findall(panel,'Type','uibutton')), ...
            'STEVE:Phase26:NoRunControl','Sensitivity run buttons missing.');
        delete(panel.Children);
        publicationView=STEVE_App.views.PublicationResultsWorkspace(panel);
        publicationView.build();
        publicationView.clearLoaded();
        drawnow;
        report.guiConstruction='PASS: passive sensitivity/publication layouts';
    catch ME
        if ~isempty(fig) && isvalid(fig),delete(fig);end
        rethrow(ME);
    end
    if ~isempty(fig) && isvalid(fig),delete(fig);end
end
fprintf('Phase26 PASS: no implicit solver calls; GUI %s.\n', ...
    report.guiConstruction);
end
