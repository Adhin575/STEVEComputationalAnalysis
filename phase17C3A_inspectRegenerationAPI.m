%% STEVE DIGITAL TWIN
%  Phase 17C-3A - Regeneration / Vacuum-Fault API Inspection
%
%  Purpose:
%
%  Identify the correct existing validated regeneration function for
%  stateful V-HAB integration.
%
%  No STEVE physics are modified by this script.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17C-3A - Regeneration API Inspection\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  INITIALIZE PROJECT PATH
% =========================================================================

projectPath = ...
    fullfile( ...
        pwd, ...
        'user', ...
        'PROJECT');


assert( ...
    isfolder(projectPath), ...
    'PROJECT folder was not found.');


addpath(projectPath);

rehash;


%% ========================================================================
%  REQUIRED FUNCTION CANDIDATES
% =========================================================================

candidateFunctions = ...
    { ...
    'STEVE_DigitalTwin.model.desorptionCycle.simulateDynamicVacuum'
    'STEVE_DigitalTwin.model.desorptionCycle.simulateMeasuredDutyVacuum'
    'STEVE_DigitalTwin.analysis.regeneration.simulateFixedInitialLoadingVacuumFault'
    'STEVE_DigitalTwin.analysis.regeneration.simulateSpecifiedResidualState'
    };


fprintf('--- FUNCTION RESOLUTION ------------------------------------\n\n');


resolvedPaths = ...
    cell(size(candidateFunctions));


for k = 1:numel(candidateFunctions)

    resolvedPaths{k} = ...
        which(candidateFunctions{k});


    fprintf( ...
        '%-90s : %d\n', ...
        candidateFunctions{k}, ...
        ~isempty(resolvedPaths{k}));


    if ~isempty(resolvedPaths{k})

        fprintf( ...
            '   %s\n', ...
            resolvedPaths{k});

    end


    fprintf('\n');

end


%% ========================================================================
%  PRINT SOURCE FOR CORE DESORPTION FUNCTIONS
% =========================================================================

coreFunctions = ...
    { ...
    'STEVE_DigitalTwin.model.desorptionCycle.simulateDynamicVacuum'
    'STEVE_DigitalTwin.model.desorptionCycle.simulateMeasuredDutyVacuum'
    };


fprintf('\n');
fprintf('============================================================\n');
fprintf(' CORE REGENERATION FUNCTION SOURCES\n');
fprintf('============================================================\n\n');


for k = 1:numel(coreFunctions)

    functionPath = ...
        which(coreFunctions{k});


    fprintf('\n');
    fprintf('------------------------------------------------------------\n');
    fprintf('%s\n',coreFunctions{k});
    fprintf('------------------------------------------------------------\n\n');


    if isempty(functionPath)

        fprintf('<FUNCTION NOT FOUND>\n\n');

        continue;

    end


    fprintf( ...
        'FILE:\n%s\n\n', ...
        functionPath);


    fileText = ...
        fileread(functionPath);


    fprintf('%s\n',fileText);

end


%% ========================================================================
%  PRINT SOURCE FOR VALIDATED VACUUM-FAULT FUNCTION
% =========================================================================

faultFunction = ...
    'STEVE_DigitalTwin.analysis.regeneration.simulateFixedInitialLoadingVacuumFault';


faultPath = ...
    which(faultFunction);


fprintf('\n');
fprintf('============================================================\n');
fprintf(' VALIDATED VACUUM-FAULT FUNCTION SOURCE\n');
fprintf('============================================================\n\n');


if isempty(faultPath)

    fprintf('<FUNCTION NOT FOUND>\n');

else

    fprintf( ...
        'FILE:\n%s\n\n', ...
        faultPath);


    faultText = ...
        fileread(faultPath);


    fprintf('%s\n',faultText);

end


%% ========================================================================
%  PARAMETER STRUCTURE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' REGENERATION PARAMETER STRUCTURE\n');
fprintf('============================================================\n\n');


p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


fprintf('p.desorption fields:\n');

disp(fieldnames(p.desorption));


fprintf('p.fault fields:\n');

disp(fieldnames(p.fault));


fprintf('p.model fields:\n');

disp(fieldnames(p.model));


%% ========================================================================
%  IMPORTANT FROZEN PARAMETERS
% =========================================================================

fprintf('\n');
fprintf('--- CURRENT VALUES -----------------------------------------\n\n');


fieldsToReport = ...
    { ...
    'nominalPumpSpeed'
    'sorbentCp'
    'gasCpMolar'
    'wallThermalCapacitance'
    'UA'
    'qSaturation'
    'langmuirBref'
    'langmuirTref'
    'heatAdsorption'
    'kLDF'
    'kLDFTref'
    'kLDFActivationEnergy'
    };


for k = 1:numel(fieldsToReport)

    fieldName = ...
        fieldsToReport{k};


    if isfield(p.model,fieldName)

        value = ...
            p.model.(fieldName);


        fprintf( ...
            'p.model.%-28s = %g\n', ...
            fieldName, ...
            value);

    end

end


if isfield(p.fault,'vacuumEffectivenessNominal')

    fprintf( ...
        'p.fault.vacuumEffectivenessNominal = %g\n', ...
        p.fault.vacuumEffectivenessNominal);

end


%% ========================================================================
%  COMPLETE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17C-3A INSPECTION COMPLETE\n');
fprintf('============================================================\n\n');

fprintf( ...
    ['No regeneration model code or physics were changed.\n' ...
     'The output above will determine the correct stateful V-HAB\n' ...
     'regeneration adapter architecture.\n\n']);