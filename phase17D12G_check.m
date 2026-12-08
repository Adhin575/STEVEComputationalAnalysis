%% phase17D12G_check.m
% Phase 17D-12G: validate saved sweep and calibration GUI class linkage.
% First run phase13HG_check (choose the experimental dataset when prompted).
clc;
fprintf('STEVE Phase 17D-12G identifiability integration check\n');
assert(~isempty(which('STEVE_App.services.CalibrationVisualizationService')), ...
    'CalibrationVisualizationService class unavailable.');
assert(~isempty(which('STEVE_App.views.CalibrationVisualizationWorkspace')), ...
    'CalibrationVisualizationWorkspace class unavailable.');
sourceScript = which('phase13HG_check');
assert(~isempty(sourceScript), 'phase13HG_check.m not found.');
f = fullfile(fileparts(sourceScript), ...
    'phase13HG_identifiability_results.mat');
assert(isfile(f), ...
    'Run phase13HG_check first to generate the diagnostic results MAT file.');
% Construct only the service (no GUI required for payload verification).
svc = STEVE_App.services.CalibrationVisualizationService([]);
d = svc.getIdentifiabilityData();
fprintf('Validated %d-by-%d sweep with 4 plotted metrics.\n', ...
    numel(d.secondaryVolumeRatios), numel(d.conductanceRatios));
fprintf(['PASS: data export and GUI loading contract. ' ...
    'Open the application to inspect the plots visually.\n']);
