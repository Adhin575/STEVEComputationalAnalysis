function report=phase33_checker_gallery_check(mode)
%PHASE33_CHECKER_GALLERY_CHECK GUI checker-plot wiring and fingerprint check.
%   report = phase33_checker_gallery_check('contract')
%   report = phase33_checker_gallery_check('gui')
%   report = phase33_checker_gallery_check('phase4')
% 'contract' tests file inventory and plot fingerprint without running STEVE.
% 'gui' also verifies an empty, on-demand embedded gallery in a uifigure.
% 'phase4' executes the REAL Phase 4 checker, captures its actual figures.
% No output is claimed verified unless MATLAB executes the selected mode.
if nargin<1,mode='contract';end
mode=lower(char(mode));
assert(ismember(mode,{'contract','gui','phase4'}), ...
    'STEVE:Phase33:Mode','Use contract, gui or phase4.');
service=STEVE_App.services.CheckerFigureService();
ct=service.catalog();
assert(numel(ct)>=80,'STEVE:Phase33:Inventory','Checker inventory incomplete.');
assert(any(strcmp({ct.name},'phase4_check')) && ...
    any(strcmp({ct.name},'phase32_adsorption_capacity_audit')), ...
    'STEVE:Phase33:Catalog','Phase 4 or Phase 32 not in catalog.');
assert(ct(strcmp({ct.name},'phase4_check')).hasPlotCode, ...
    'STEVE:Phase33:Plot','Phase 4 plot source missing.');
assert(isempty(service.Entries) && isempty(service.OutputFolder), ...
    'STEVE:Phase33:PrematurePlot','Gallery initialized with results.');

% Deduplicate identical numerical curves even when figure titles differ.
f1=figure('Visible','off');
f2=figure('Visible','off');
f3=figure('Visible','off');
c=onCleanup(@()deleteValid([f1 f2 f3])); %#ok<NASGU>
x=linspace(0,80,101); y=1-exp(-x/24);
a1=axes(f1);plot(a1,x,y);xlabel(a1,'Time [min]');ylabel(a1,'CO2 ratio');title(a1,'Check 1');
a2=axes(f2);plot(a2,x,y);xlabel(a2,'Time [min]');ylabel(a2,'CO2 ratio');title(a2,'Check 2');
a3=axes(f3);plot(a3,x,y*0.8);xlabel(a3,'Time [min]');ylabel(a3,'CO2 ratio');title(a3,'Check 3');
h1=STEVE_App.services.CheckerFigureService.figureSignature(f1);
h2=STEVE_App.services.CheckerFigureService.figureSignature(f2);
h3=STEVE_App.services.CheckerFigureService.figureSignature(f3);
assert(strcmp(h1,h2) && ~strcmp(h1,h3), ...
    'STEVE:Phase33:Dedup','Numerical figure signatures do not distinguish data.');

report=struct('mode',mode,'passed',true, ...
    'checkerFiles',numel(ct),'plotBearingFiles',sum([ct.hasPlotCode]), ...
    'guiConstructed',false,'simulationExecuted',false, ...
    'capturedFigures',0,'notes','Contract/fingerprint checks only');
if strcmp(mode,'gui')
    before=numel(findall(groot,'Type','figure'));
    ui=uifigure('Visible','off','Position',[100 100 1150 720]);
    cleanupGUI=onCleanup(@()deleteValid(ui)); %#ok<NASGU>
    tab=uitabgroup(ui);
    gallery=uitab(tab,'Title','Checker figures');
    viewer=STEVE_App.views.CheckerFiguresWorkspace(gallery, ...
        STEVE_App.graphics.Theme.palette()); %#ok<NASGU>
    viewer.build();
    drawnow;
    assert(numel(findall(groot,'Type','figure'))==before+1, ...
        'STEVE:Phase33:AutoRun','Navigating to the gallery ran a checker.');
    report.guiConstructed=true;
    report.notes='Gallery UI built with no simulation and no checker figures.';
elseif strcmp(mode,'phase4')
    deleteValid([f1 f2 f3]);
    outcome=service.run('phase4_check');
    assert(strcmp(outcome.status,'PASS') && outcome.newPlots>0, ...
        'STEVE:Phase33:Phase4', ...
        'Phase 4 checker failed to run/capture: %s',outcome.message);
    report.simulationExecuted=true;
    report.capturedFigures=numel(service.Entries);
    report.outputFolder=service.OutputFolder;
    report.notes='Real Phase 4 figures captured; synthetic verification only.';
end
fprintf('Phase 33 checker gallery (%s): PASS, %d checker entries.\n', ...
    upper(mode),numel(ct));
end

function deleteValid(handles)
for k=1:numel(handles)
    if isgraphics(handles(k)),delete(handles(k));end
end
end
