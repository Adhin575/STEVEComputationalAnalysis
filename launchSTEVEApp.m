function app = launchSTEVEApp()
% STEVE CO2 Removal Digital Twin
%
% Phase 17D-1
% Application Backbone + Navigation Shell
%
% This launcher:
%
%   1. Locates the V-HAB project from its own filesystem location.
%   2. Adds user/PROJECT to the MATLAB path.
%   3. Initializes V-HAB.
%   4. Constructs the STEVE application state/service/controller/view.
%
% No STEVE physics equations are implemented here.

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE CO2 REMOVAL DIGITAL TWIN\n');
fprintf(' Phase 17D-1 - Application Backbone\n');
fprintf('============================================================\n\n');


%% ====================================================================
% LOCATE PROJECT / OPTIONAL FULL V-HAB INSTALLATION
% =====================================================================

launcherFile = mfilename('fullpath');
projectFolder = fileparts(launcherFile);

% Original layout: <V-HAB root>/user/PROJECT/launchSTEVEApp.m.
% The bundled PROJECT may also run without the external V-HAB core:
% the STEVE GUI and its packaged runtime adapters are self-contained.
userFolder = fileparts(projectFolder);
candidateVHABRoot = fileparts(userFolder);
fullVHABAvailable = isfolder(fullfile(candidateVHABRoot,'core'));

if fullVHABAvailable
    vhabRoot = candidateVHABRoot;
else
    vhabRoot = projectFolder;
end

fprintf('Launcher location : %s\n', launcherFile);
fprintf('Project folder    : %s\n', projectFolder);
fprintf('Runtime root      : %s\n', vhabRoot);
fprintf('Full V-HAB core   : %d\n\n', fullVHABAvailable);

assert(isfolder(projectFolder), ...
    'STEVE_App:Launcher:ProjectFolderMissing', ...
    'The STEVE project folder is missing.');

%% ====================================================================
% PATH / V-HAB INITIALIZATION
% =====================================================================

addpath(projectFolder);
if fullVHABAvailable
    addpath(vhabRoot);
end
rehash;

originalFolder = pwd;
if fullVHABAvailable
    try
        cd(vhabRoot);
        vhab.init;
        fprintf('[PASS] Full V-HAB initialized successfully.\n');
    catch ME
        cd(originalFolder);
        fprintf('V-HAB initialization failed: %s\n', ME.message);
        rethrow(ME);
    end
else
    % Do not present a standalone GUI session as a verified V-HAB run.
    warning('STEVE_App:Launcher:StandaloneMode', ...
        ['The external V-HAB core was not found. Launching the ' ...
        'standalone STEVE GUI with its internal STEVE_VHAB adapters; ' ...
        'full V-HAB integration is unavailable in this mode.']);
    cd(projectFolder);
end

%% ====================================================================
% CONSTRUCT APPLICATION LAYERS
% =====================================================================

state = ...
    STEVE_App.model.AppState();


backendService = ...
    STEVE_App.services.BackendService( ...
    vhabRoot, ...
    projectFolder);


controller = ...
    STEVE_App.Controller( ...
    state, ...
    backendService);


app = ...
    STEVE_App.MainApp( ...
    controller, ...
    state);


controller.attachApp(app);


%% ====================================================================
% FINAL
% =====================================================================

fprintf('\n');
fprintf('[PASS] Application state constructed.\n');
fprintf('[PASS] Backend service constructed.\n');
fprintf('[PASS] Controller constructed.\n');
fprintf('[PASS] Main GUI constructed.\n');
fprintf('\n');

fprintf('============================================================\n');
fprintf(' APPLICATION LAUNCHED\n');
fprintf('============================================================\n\n');

end
