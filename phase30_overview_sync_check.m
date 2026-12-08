function report = phase30_overview_sync_check(mode)
%PHASE30_OVERVIEW_SYNC_CHECK Mission Overview reflects active GUI settings.
%   report = phase30_overview_sync_check('contract')
%   report = phase30_overview_sync_check('gui')
%
% Contract: check all operator-editable Overview fields, successful edit
% notifications, rejected edits, scenario presets and Reset Defaults.
% GUI: additionally build the actual application, verify a live Overview
% card update and verify reopening the Overview after editing another tab.
% No simulation or experimental validation is performed by this test.

if nargin < 1, mode = 'contract'; end
mode = lower(char(mode));
assert(any(strcmp(mode,{'contract','gui'})), ...
    'STEVE:Phase30:InvalidMode','Choose contract or gui.');
root = fileparts(mfilename('fullpath'));
backend = STEVE_App.services.BackendService(root,root);
initial = backend.getMissionOverviewData();
assert(~initial.isEdited && strcmp(initial.scenarioLabel,'Nominal'), ...
    'STEVE:Phase30:InitialState','Default Overview state is incorrect.');

% Check each displayed operator-editable parameter against its numerical
% runtime counterpart, without modifying any other initialization state.
keys = {'flowStdSLPM','inletCO2_percent','inletTemperature_K', ...
    'inletPressure_kPa','adsorptionDuration_min', ...
    'regenerationDuration_min','nAxialCells','vacuumEffectiveness'};
values = [9.2,0.5,299,104,75,85,3,0.6];
fields = {'flowStdSLPM','CO2_percent','inletTemperature_K', ...
    'inletPressure_kPa','adsorptionDuration_min', ...
    'regenerationDuration_min','nAxialCells', ...
    'nominalVacuumEffectiveness'};
changedEvents = 0;
listener = addlistener(backend,'ConfigurationChanged',@(~,~) onChanged());
for i = 1:numel(keys)
    result = backend.setConfigurationValue(keys{i},values(i));
    assert(result.success, 'STEVE:Phase30:EditRejected', ...
        'A valid edit was rejected: %s',keys{i});
    overview = backend.getMissionOverviewData();
    actual = overview.(fields{i});
    assert(abs(actual-values(i)) <= 1e-9 * max(1,abs(values(i))), ...
        'STEVE:Phase30:StaleOverview', ...
        'Overview did not reflect the new value of %s.',keys{i});
    assert(overview.isEdited, 'STEVE:Phase30:EditStatus', ...
        'Modified settings are not identified in the Overview.');
    p = backend.getConfiguredCyclicParameters();
    assert(isequaln(overview.parameters,p), ...
        'STEVE:Phase30:DifferentPhysics', ...
        'Overview and cyclic model use different parameter snapshots.');
end
assert(changedEvents==numel(keys), ...
    'STEVE:Phase30:MissingEvent', ...
    'Accepted edits must each raise exactly one change notification.');

% Reject invalid edits without modifying data or emitting a false update.
before = backend.getMissionOverviewData();
eventCount = changedEvents;
rejected = backend.setConfigurationValue('nAxialCells',1.5);
assert(~rejected.success && changedEvents==eventCount, ...
    'STEVE:Phase30:RejectedEditEvent', ...
    'Rejected edits must not be published as configuration changes.');
assert(isequaln(backend.getMissionOverviewData(),before), ...
    'STEVE:Phase30:RejectedEditState', ...
    'Rejected edits must not mutate the Overview.');

% Preset application must also update the same Overview configuration.
preset = backend.applyScenarioPreset('vacuum_degradation');
assert(preset.success && changedEvents==eventCount+1, ...
    'STEVE:Phase30:ScenarioNotification', ...
    'Scenario preset did not trigger an update.');
configured = backend.getMissionOverviewData();
assert(strcmp(configured.scenarioLabel,'Vacuum Degradation') && ...
    abs(configured.nominalVacuumEffectiveness-0.733905)<1e-8 && ...
    configured.nAxialCells==3, ...
    'STEVE:Phase30:PresetMapping', ...
    'Scenario selection lost another setting or failed to update Overview.');

backend.resetConfigurationDraft();
reset = backend.getMissionOverviewData();
assert(changedEvents==eventCount+2 && ~reset.isEdited && ...
    strcmp(reset.scenarioLabel,initial.scenarioLabel) && ...
    isequaln(reset.parameters,initial.parameters), ...
    'STEVE:Phase30:ResetMapping', ...
    'Reset Defaults did not restore the original Overview and runtime settings.');
delete(listener);

report = struct('passed',true,'mode',mode,'testedEditableKeys',{keys}, ...
    'successfulEditNotifications',numel(keys), ...
    'presetAndResetVerified',true, ...
    'guiSynchronization','NOT RUN', ...
    'simulationExecuted',false, ...
    'experimentalValidationPerformed',false);

if strcmp(mode,'gui')
    state = STEVE_App.model.AppState();
    backendGUI = STEVE_App.services.BackendService(root,root);
    controller = STEVE_App.Controller(state,backendGUI);
    app = [];
    try
        app = STEVE_App.MainApp(controller,state);
        app.Figure.Visible = 'off';
        % The initial Overview is already mounted. Check reactive changes.
        result = backendGUI.setConfigurationValue('nAxialCells',3);
        assert(result.success, 'STEVE:Phase30:GUIEdit','The GUI edit failed.');
        drawnow;
        assert(containsLabel(app.WorkspaceContentPanel,'3 cells'), ...
            'STEVE:Phase30:LiveCard', ...
            'The visible Overview numerical model card did not refresh.');
        % Edit while another configuration tab is active, then navigate back.
        controller.navigate('boundary_conditions','Boundary Conditions');
        result = backendGUI.setConfigurationValue('flowStdSLPM',9.2);
        assert(result.success,'STEVE:Phase30:OtherTabEdit', ...
            'The boundary-condition edit failed.');
        controller.navigate('mission_overview','Mission Overview');
        drawnow;
        assert(containsLabel(app.WorkspaceContentPanel,'9.20') && ...
            containsLabel(app.WorkspaceContentPanel,'3 cells'), ...
            'STEVE:Phase30:NavigationCard', ...
            'Overview did not show current flow and axial-cell settings.');
        backendGUI.resetConfigurationDraft();
        drawnow;
        defaultCells = initial.nAxialCells;
        assert(containsLabel(app.WorkspaceContentPanel, ...
            sprintf('%d cells',defaultCells)), ...
            'STEVE:Phase30:GUIReset', ...
            'Visible Overview did not update after Reset Defaults.');
        report.guiSynchronization = ...
            'PASS: visible changes, tab navigation, and reset';
    catch ME
        if ~isempty(app) && isvalid(app.Figure)
            app.onCloseRequest();
        end
        rethrow(ME);
    end
    if ~isempty(app) && isvalid(app.Figure)
        app.onCloseRequest();
    end
end
fprintf('Phase 30 Overview sync (%s): PASS. MATLAB GUI: %s.\n', ...
    upper(mode), report.guiSynchronization);

    function onChanged()
        changedEvents = changedEvents + 1;
    end
end

function present = containsLabel(parent,expected)
labels = findall(parent,'-isa','matlab.ui.control.Label');
present = false;
for j = 1:numel(labels)
    if strcmp(char(string(labels(j).Text)),expected)
        present = true;
        return;
    end
end
end
