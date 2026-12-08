%% STEVE DIGITAL TWIN
%  Phase 17A - V-HAB Framework Smoke Test
%
%  Purpose:
%
%  Verify that:
%
%       1. MATLAB is running from the V-HAB repository root.
%       2. V-HAB can initialize correctly.
%       3. V-HAB core folders are placed on the MATLAB path.
%       4. user/PROJECT is placed on the MATLAB path.
%       5. Important V-HAB classes are visible.
%       6. The existing STEVE_DigitalTwin package is visible.
%       7. Existing STEVE parameters can still be constructed.
%
%  No V-HAB physical model is created in this step.
%  No STEVE physics are modified.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17A - V-HAB Framework Smoke Test\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  CURRENT MATLAB DIRECTORY
% =========================================================================

rootDirectory = ...
    pwd;


fprintf('Current MATLAB directory:\n');
fprintf('%s\n\n',rootDirectory);


%% ========================================================================
%  EXPECTED V-HAB ROOT STRUCTURE
% =========================================================================

requiredRootItems = ...
    { ...
    'vhab.m'
    'core'
    'lib'
    'user' ...
    };


rootChecks = ...
    false(numel(requiredRootItems),1);


fprintf('--- V-HAB ROOT STRUCTURE -----------------------------------\n');


for iItem = 1:numel(requiredRootItems)

    itemName = ...
        requiredRootItems{iItem};


    itemPath = ...
        fullfile( ...
            rootDirectory, ...
            itemName);


    rootChecks(iItem) = ...
        isfile(itemPath) ...
        || ...
        isfolder(itemPath);


    fprintf( ...
        '%-15s : %d\n', ...
        itemName, ...
        rootChecks(iItem));

end


fprintf('\n');


if ~all(rootChecks)

    error( ...
        ['MATLAB Current Folder must be set to the root of ' ...
         'V-HAB-main before running Phase 17A.']);

end


fprintf('[PASS] Expected V-HAB root structure detected.\n\n');


%% ========================================================================
%  PROJECT DIRECTORY
% =========================================================================

projectPath = ...
    fullfile( ...
        rootDirectory, ...
        'user', ...
        'PROJECT');


fprintf('--- PROJECT DIRECTORY --------------------------------------\n');


fprintf('Expected PROJECT path:\n');
fprintf('%s\n\n',projectPath);


projectFolderExists = ...
    isfolder(projectPath);


fprintf( ...
    'PROJECT folder exists : %d\n\n', ...
    projectFolderExists);


assert( ...
    projectFolderExists, ...
    ['PROJECT folder was not found at ' ...
     'V-HAB-main/user/PROJECT.']);


fprintf('[PASS] PROJECT folder detected.\n\n');


%% ========================================================================
%  CHECK V-HAB LAUNCHER
% =========================================================================

fprintf('--- V-HAB LAUNCHER -----------------------------------------\n');


vhabPath = ...
    which('vhab');


fprintf('vhab resolved to:\n');
fprintf('%s\n\n',vhabPath);


assert( ...
    ~isempty(vhabPath), ...
    ['MATLAB cannot locate vhab.m. ' ...
     'Check that Current Folder is V-HAB-main.']);


fprintf('[PASS] V-HAB launcher found.\n\n');


%% ========================================================================
%  INITIALIZE V-HAB
% =========================================================================

fprintf('--- INITIALIZING V-HAB -------------------------------------\n\n');


try

    vhab.init();


    initializationPass = ...
        true;


catch ME

    initializationPass = ...
        false;


    fprintf('\n');
    fprintf('V-HAB initialization failed.\n');
    fprintf('Identifier : %s\n',ME.identifier);
    fprintf('Message    : %s\n\n',ME.message);


    rethrow(ME);

end


assert( ...
    initializationPass, ...
    'V-HAB initialization did not complete successfully.');


fprintf('\n');
fprintf('[PASS] vhab.init() completed successfully.\n\n');


%% ========================================================================
%  ADD PROJECT FOLDER
%
%  V-HAB normally adds the top-level user directory.
%
%  Our project is stored one level deeper:
%
%       user/PROJECT
%
%  Therefore we add PROJECT explicitly.
% =========================================================================

fprintf('--- ADDING PROJECT TO MATLAB PATH --------------------------\n');


if ~contains(path,projectPath)

    addpath(projectPath);

end


rehash;


projectOnPath = ...
    contains( ...
        path, ...
        projectPath);


fprintf( ...
    'PROJECT on MATLAB path : %d\n\n', ...
    projectOnPath);


assert( ...
    projectOnPath, ...
    'PROJECT could not be added to the MATLAB path.');


fprintf('[PASS] PROJECT added to MATLAB path.\n\n');


%% ========================================================================
%  CHECK V-HAB PATHS
% =========================================================================

corePath = ...
    fullfile( ...
        rootDirectory, ...
        'core');


libPath = ...
    fullfile( ...
        rootDirectory, ...
        'lib');


userPath = ...
    fullfile( ...
        rootDirectory, ...
        'user');


matlabPath = ...
    path;


coreOnPath = ...
    contains( ...
        matlabPath, ...
        corePath);


libOnPath = ...
    contains( ...
        matlabPath, ...
        libPath);


userOnPath = ...
    contains( ...
        matlabPath, ...
        userPath);


fprintf('--- MATLAB PATH CHECK --------------------------------------\n');


fprintf( ...
    'core on MATLAB path    : %d\n', ...
    coreOnPath);


fprintf( ...
    'lib on MATLAB path     : %d\n', ...
    libOnPath);


fprintf( ...
    'user on MATLAB path    : %d\n', ...
    userOnPath);


fprintf( ...
    'PROJECT on MATLAB path : %d\n\n', ...
    projectOnPath);


assert( ...
    coreOnPath ...
    && ...
    libOnPath ...
    && ...
    userOnPath ...
    && ...
    projectOnPath, ...
    'One or more required V-HAB/project folders are missing from the MATLAB path.');


fprintf('[PASS] Required framework and project folders are on the path.\n\n');


%% ========================================================================
%  CHECK IMPORTANT V-HAB CLASSES
% =========================================================================

fprintf('--- CORE V-HAB CLASS VISIBILITY ----------------------------\n');


classNames = ...
    { ...
    'vsys'
    'simulation.infrastructure'
    'matter.store'
    'matter.branch' ...
    };


classPaths = ...
    cell(numel(classNames),1);


classFound = ...
    false(numel(classNames),1);


for iClass = 1:numel(classNames)

    classPaths{iClass} = ...
        which( ...
            classNames{iClass});


    classFound(iClass) = ...
        ~isempty( ...
            classPaths{iClass});


    fprintf( ...
        '%-28s : %d\n', ...
        classNames{iClass}, ...
        classFound(iClass));


    if classFound(iClass)

        fprintf( ...
            '   %s\n', ...
            classPaths{iClass});

    end

end


fprintf('\n');


if all(classFound)

    fprintf('[PASS] Core V-HAB classes are visible.\n');

else

    fprintf('[WARNING] One or more expected V-HAB classes were not found.\n');

end


%% ========================================================================
%  CHECK STEVE DIGITAL TWIN PACKAGE
% =========================================================================

fprintf('\n');
fprintf('--- STEVE DIGITAL TWIN PACKAGE -----------------------------\n');


defaultParametersPath = ...
    which( ...
        'STEVE_DigitalTwin.config.defaultParameters');


fprintf('defaultParameters:\n');
fprintf('%s\n\n',defaultParametersPath);


stevePackageVisible = ...
    ~isempty(defaultParametersPath);


assert( ...
    stevePackageVisible, ...
    ['STEVE_DigitalTwin package is not visible. ' ...
     'Check that +STEVE_DigitalTwin is directly inside user/PROJECT.']);


fprintf('[PASS] STEVE_DigitalTwin package is visible.\n\n');


%% ========================================================================
%  CHECK VALIDATED REGENERATION FUNCTION
% =========================================================================

fprintf('--- VALIDATED STEVE PHYSICS VISIBILITY ---------------------\n');


vacuumFunctionName = ...
    ['STEVE_DigitalTwin.analysis.regeneration.' ...
     'simulateFixedInitialLoadingVacuumFault'];


vacuumFunctionPath = ...
    which( ...
        vacuumFunctionName);


fprintf('simulateFixedInitialLoadingVacuumFault:\n');
fprintf('%s\n\n',vacuumFunctionPath);


validatedPhysicsVisible = ...
    ~isempty(vacuumFunctionPath);


assert( ...
    validatedPhysicsVisible, ...
    ['Validated regeneration function could not be found. ' ...
     'Check the STEVE_DigitalTwin package structure.']);


fprintf('[PASS] Validated STEVE regeneration physics is visible.\n\n');


%% ========================================================================
%  CHECK PARAMETER CONSTRUCTION
% =========================================================================

fprintf('--- STEVE PARAMETER CONSTRUCTION ---------------------------\n');


steveParameterPass = ...
    false;


try

    p = ...
        STEVE_DigitalTwin.config.defaultParameters();


    STEVE_DigitalTwin.config.validateParameters(p);


    steveParameterPass = ...
        true;


catch ME

    fprintf('\n');
    fprintf('STEVE parameter construction failed.\n');
    fprintf('Identifier : %s\n',ME.identifier);
    fprintf('Message    : %s\n\n',ME.message);

end


fprintf( ...
    'STEVE parameter construction : %d\n\n', ...
    steveParameterPass);


assert( ...
    steveParameterPass, ...
    ['STEVE parameter package failed after V-HAB initialization.']);


fprintf('[PASS] STEVE parameters construct correctly.\n\n');


%% ========================================================================
%  BASIC STEVE PARAMETER SANITY CHECK
% =========================================================================

fprintf('--- STEVE PARAMETER SANITY CHECK ---------------------------\n');


fprintf( ...
    'Bed length            : %.6f m\n', ...
    p.bed.length);


fprintf( ...
    'Bed inner diameter    : %.8f m\n', ...
    p.bed.innerDiameter);


fprintf( ...
    'Sorbent mass          : %.6f kg\n', ...
    p.bed.sorbentMass);


fprintf( ...
    'Bed void fraction     : %.6f\n', ...
    p.bed.voidFraction);


fprintf('\n');


parameterSanityPass = ...
    isfinite(p.bed.length) ...
    && ...
    p.bed.length > 0 ...
    && ...
    isfinite(p.bed.innerDiameter) ...
    && ...
    p.bed.innerDiameter > 0 ...
    && ...
    isfinite(p.bed.sorbentMass) ...
    && ...
    p.bed.sorbentMass > 0 ...
    && ...
    isfinite(p.bed.voidFraction) ...
    && ...
    p.bed.voidFraction > 0 ...
    && ...
    p.bed.voidFraction < 1;


assert( ...
    parameterSanityPass, ...
    'STEVE parameter sanity check failed.');


fprintf('[PASS] Basic STEVE parameter sanity check passed.\n\n');

%% ========================================================================
%  ENVIRONMENT INFORMATION
% =========================================================================

fprintf('--- ENVIRONMENT --------------------------------------------\n');


fprintf( ...
    'MATLAB version : %s\n', ...
    version);


fprintf( ...
    'Computer       : %s\n', ...
    computer);


fprintf('\n');


%% ========================================================================
%  OVERALL PHASE 17A FRAMEWORK READINESS
% =========================================================================

vhabPathPass = ...
    coreOnPath ...
    && ...
    libOnPath ...
    && ...
    userOnPath;


frameworkPass = ...
    all(rootChecks) ...
    && ...
    projectFolderExists ...
    && ...
    initializationPass ...
    && ...
    vhabPathPass ...
    && ...
    projectOnPath ...
    && ...
    all(classFound) ...
    && ...
    stevePackageVisible ...
    && ...
    validatedPhysicsVisible ...
    && ...
    steveParameterPass ...
    && ...
    parameterSanityPass;


fprintf('============================================================\n');
fprintf(' PHASE 17A FRAMEWORK CHECK\n');
fprintf('============================================================\n\n');


fprintf( ...
    'V-HAB root structure        : %d\n', ...
    all(rootChecks));


fprintf( ...
    'PROJECT folder detected     : %d\n', ...
    projectFolderExists);


fprintf( ...
    'vhab.init successful        : %d\n', ...
    initializationPass);


fprintf( ...
    'V-HAB paths configured      : %d\n', ...
    vhabPathPass);


fprintf( ...
    'PROJECT path configured     : %d\n', ...
    projectOnPath);


fprintf( ...
    'Core V-HAB classes visible  : %d\n', ...
    all(classFound));


fprintf( ...
    'STEVE package visible       : %d\n', ...
    stevePackageVisible);


fprintf( ...
    'Validated physics visible   : %d\n', ...
    validatedPhysicsVisible);


fprintf( ...
    'STEVE parameters valid      : %d\n', ...
    steveParameterPass);


fprintf('\n');


fprintf( ...
    'Overall Phase 17A framework readiness : %d\n', ...
    frameworkPass);


fprintf('\n');


if frameworkPass

    fprintf( ...
        ['The environment is ready for construction of the ' ...
         'first STEVE-specific V-HAB model.\n']);

else

    fprintf( ...
        ['The environment requires correction before any ' ...
         'STEVE V-HAB model is constructed.\n']);

end


fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17A V-HAB FRAMEWORK SMOKE TEST EXECUTED\n');
fprintf('============================================================\n\n');