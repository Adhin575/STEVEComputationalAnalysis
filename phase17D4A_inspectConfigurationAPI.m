%% ========================================================================
% PHASE 17D-4A
%
% STEVE DIGITAL TWIN
%
% Configuration API Inspection
%
% Purpose:
%
%   Inspect all current parameter groups and classify parameters before
%   exposing any of them to the GUI.
%
% No GUI files are modified.
% No STEVE physics are modified.
% ========================================================================

clear
clc
close all
clear functions
rehash


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17D-4A - Configuration API Inspection\n');
fprintf('============================================================\n\n');


%% ========================================================================
% INITIALIZATION
% ========================================================================

projectFolder = ...
    fullfile( ...
        pwd, ...
        'user', ...
        'PROJECT');


assert( ...
    isfolder(projectFolder), ...
    'Phase17D4A:ProjectFolderMissing', ...
    ['Run this script from V-HAB-main. ' ...
     'user/PROJECT could not be located.']);


addpath(projectFolder);

rehash;


vhab.init;


fprintf('[PASS] V-HAB initialized.\n\n');


%% ========================================================================
% LOAD DEFAULT PARAMETERS
% ========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


fprintf('[PASS] Default STEVE parameter structure loaded.\n\n');


%% ========================================================================
% TOP-LEVEL STRUCTURE
% ========================================================================

fprintf('============================================================\n');
fprintf(' TOP-LEVEL PARAMETER GROUPS\n');
fprintf('============================================================\n\n');


topFields = ...
    fieldnames(p);


disp(topFields);


requiredGroups = ...
    { ...
    'constants', ...
    'bed', ...
    'adsorption', ...
    'desorption', ...
    'numerics', ...
    'fault', ...
    'model' ...
    };


topLevelPass = ...
    all( ...
        isfield( ...
            p, ...
            requiredGroups));


fprintf( ...
    '\nRequired parameter groups pass      : %d\n', ...
    topLevelPass);


%% ========================================================================
% PRINT PARAMETER GROUPS
% ========================================================================

groupNames = ...
    { ...
    'constants', ...
    'bed', ...
    'adsorption', ...
    'desorption', ...
    'numerics', ...
    'fault', ...
    'model' ...
    };


for iGroup = 1:numel(groupNames)

    groupName = ...
        groupNames{iGroup};


    fprintf('\n');
    fprintf('============================================================\n');
    fprintf(' p.%s\n',upper(groupName));
    fprintf('============================================================\n\n');


    groupData = ...
        p.(groupName);


    names = ...
        fieldnames(groupData);


    for iField = 1:numel(names)

        fieldName = ...
            names{iField};


        value = ...
            groupData.(fieldName);


        fprintf( ...
            '%-35s : %s\n', ...
            ['p.' groupName '.' fieldName], ...
            localValueText(value));

    end

end


%% ========================================================================
% EXPLICIT GUI CLASSIFICATION
%
% Category definitions:
%
% USER INPUT
%   Legitimate operating/scenario control.
%
% SCENARIO CONTROL
%   Fault/degradation control.
%
% REFERENCE / LOCKED
%   Physical geometry or project-definition quantity.
%
% CALIBRATED / LOCKED
%   Identified effective parameter. Must not appear as an arbitrary user
%   knob in the normal simulation interface.
%
% NUMERICAL / ADVANCED
%   Solver/model discretization parameter. May later be exposed in an
%   advanced configuration section.
% ========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PROPOSED GUI PARAMETER CLASSIFICATION\n');
fprintf('============================================================\n\n');


classification = { ...


    % ---------------------------------------------------------------
    % Operating boundary conditions
    % ---------------------------------------------------------------

    'p.adsorption.flowStdSLPM', ...
    'USER INPUT', ...
    'Inlet standard volumetric flow rate';

    'p.adsorption.yCO2_in', ...
    'USER INPUT', ...
    'Inlet CO2 mole fraction';

    'p.adsorption.T_in', ...
    'USER INPUT', ...
    'Inlet gas temperature';

    'p.adsorption.P_in', ...
    'USER INPUT', ...
    'Inlet pressure';

    'p.adsorption.duration', ...
    'USER INPUT', ...
    'Adsorption half-cycle duration';

    'p.desorption.duration', ...
    'USER INPUT', ...
    'Regeneration half-cycle duration';


    % ---------------------------------------------------------------
    % Scenario / operating fault controls
    % ---------------------------------------------------------------

    'p.fault.vacuumEffectivenessNominal', ...
    'SCENARIO CONTROL', ...
    'Vacuum effectiveness alpha_v';

    'effectiveHeaterPower_W', ...
    'SCENARIO CONTROL', ...
    'Effective heater power supplied to RegenerationAdapter';


    % ---------------------------------------------------------------
    % Bed geometry / fixed project configuration
    % ---------------------------------------------------------------

    'p.bed.length', ...
    'REFERENCE / LOCKED', ...
    'Physical testbed geometry';

    'p.bed.innerDiameter', ...
    'REFERENCE / LOCKED', ...
    'Physical testbed geometry';

    'p.bed.sorbentMass', ...
    'REFERENCE / LOCKED', ...
    'Installed sorbent mass';

    'p.bed.voidFraction', ...
    'REFERENCE / LOCKED', ...
    'Measured/reference packed-bed void fraction';


    % ---------------------------------------------------------------
    % Calibrated adsorption parameters
    % ---------------------------------------------------------------

    'p.model.qSaturation', ...
    'CALIBRATED / LOCKED', ...
    'Conditional fitted saturation parameter';

    'p.model.langmuirBref', ...
    'CALIBRATED / LOCKED', ...
    'Calibrated Langmuir affinity';

    'p.model.kLDF', ...
    'CALIBRATED / LOCKED', ...
    'Calibrated LDF coefficient';


    % ---------------------------------------------------------------
    % Thermal / regeneration calibration
    % ---------------------------------------------------------------

    'p.model.UA', ...
    'CALIBRATED / LOCKED', ...
    'Effective heat-loss coefficient';

    'p.model.nominalPumpSpeed', ...
    'CALIBRATED / LOCKED', ...
    'Effective nominal vacuum pumping speed';

    'p.model.wallThermalCapacitance', ...
    'CALIBRATED / LOCKED', ...
    'Effective thermal capacitance contribution';


    % ---------------------------------------------------------------
    % Material / model reference
    % ---------------------------------------------------------------

    'p.model.pelletDiameter', ...
    'REFERENCE / LOCKED', ...
    'Packed-bed material parameter';

    'p.model.gasViscosity', ...
    'REFERENCE / LOCKED', ...
    'Gas transport property';

    'p.model.axialDispersion', ...
    'REFERENCE / LOCKED', ...
    'Axial dispersion parameter';

    'p.model.heatAdsorption', ...
    'REFERENCE / LOCKED', ...
    'Adsorption heat magnitude';


    % ---------------------------------------------------------------
    % Numerical configuration
    % ---------------------------------------------------------------

    'p.numerics.nAxialCells', ...
    'NUMERICAL / ADVANCED', ...
    'Finite-volume spatial discretization';

    'p.numerics.adsorptionDuration', ...
    'DERIVED / LOCKED', ...
    'Derived numerical adsorption duration';

    'p.numerics.desorptionDuration', ...
    'DERIVED / LOCKED', ...
    'Derived numerical regeneration duration';

    'p.numerics.fullCycleDuration', ...
    'DERIVED / LOCKED', ...
    'Derived full-cycle duration';

    };


fprintf( ...
    '%-42s %-24s %s\n', ...
    'Parameter', ...
    'GUI classification', ...
    'Reason');


fprintf( ...
    '%s\n', ...
    repmat('-',1,110));


for iRow = 1:size(classification,1)

    fprintf( ...
        '%-42s %-24s %s\n', ...
        classification{iRow,1}, ...
        classification{iRow,2}, ...
        classification{iRow,3});

end


%% ========================================================================
% CHECK CRITICAL CONFIGURATION FIELDS
% ========================================================================

boundaryFieldPass = ...
    isfield(p.adsorption,'flowStdSLPM') ...
    && ...
    isfield(p.adsorption,'yCO2_in') ...
    && ...
    isfield(p.adsorption,'T_in') ...
    && ...
    isfield(p.adsorption,'P_in') ...
    && ...
    isfield(p.adsorption,'duration');


regenerationFieldPass = ...
    isfield(p.desorption,'duration') ...
    && ...
    isfield(p.desorption,'targetTemperature') ...
    && ...
    isfield(p.desorption,'nominalPressureMax_mmHg') ...
    && ...
    isfield(p.desorption,'nominalHeaterPower');


faultFieldPass = ...
    isfield(p.fault,'vacuumEffectivenessNominal');


numericalFieldPass = ...
    isfield(p.numerics,'nAxialCells');


modelFieldPass = ...
    isfield(p.model,'qSaturation') ...
    && ...
    isfield(p.model,'langmuirBref') ...
    && ...
    isfield(p.model,'kLDF') ...
    && ...
    isfield(p.model,'axialDispersion') ...
    && ...
    isfield(p.model,'UA') ...
    && ...
    isfield(p.model,'nominalPumpSpeed');


%% ========================================================================
% CURRENT DEFAULT FINITENESS
%
% Some calibrated fields are intentionally NaN in defaultParameters and
% are populated by validated runtime adapters.
% That is NOT a failure of this phase.
% ========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' DEFAULT VALUE FINITENESS\n');
fprintf('============================================================\n\n');


modelNames = ...
    fieldnames(p.model);


finiteModelCount = ...
    0;


nonFiniteModelCount = ...
    0;


for iField = 1:numel(modelNames)

    name = ...
        modelNames{iField};


    value = ...
        p.model.(name);


    if isnumeric(value) && isscalar(value)

        if isfinite(value)

            stateText = ...
                'FINITE';

            finiteModelCount = ...
                finiteModelCount + 1;

        else

            stateText = ...
                'NON-FINITE / RUNTIME-CONFIGURED';

            nonFiniteModelCount = ...
                nonFiniteModelCount + 1;

        end


        fprintf( ...
            '%-35s : %-30s %s\n', ...
            ['p.model.' name], ...
            stateText, ...
            localValueText(value));

    end

end


fprintf('\n');

fprintf( ...
    'Finite default model parameters     : %d\n', ...
    finiteModelCount);


fprintf( ...
    'Runtime-configured/nonfinite fields : %d\n', ...
    nonFiniteModelCount);


%% ========================================================================
% GUI DESIGN CONTRACT
% ========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17D-4 GUI CONFIGURATION CONTRACT\n');
fprintf('============================================================\n\n');


fprintf('NORMAL USER CONTROLS\n');
fprintf('  Inlet flow rate\n');
fprintf('  Inlet CO2 mole fraction\n');
fprintf('  Inlet temperature\n');
fprintf('  Inlet pressure\n');
fprintf('  Adsorption duration\n');
fprintf('  Regeneration duration\n\n');


fprintf('FAULT / SCENARIO CONTROLS\n');
fprintf('  Vacuum effectiveness alpha_v\n');
fprintf('  Heater effectiveness / effective heater power\n\n');


fprintf('LOCKED REFERENCE PARAMETERS\n');
fprintf('  Bed geometry\n');
fprintf('  Sorbent mass\n');
fprintf('  Void fraction\n');
fprintf('  Calibrated Langmuir/LDF parameters\n');
fprintf('  Calibrated thermal/vacuum parameters\n\n');


fprintf('ADVANCED NUMERICAL CONTROLS\n');
fprintf('  Number of axial cells\n');
fprintf('  Other options only if supported by current backend API\n\n');


fprintf('IMPORTANT RULE\n');

fprintf( ...
    ['  A parameter being present in the parameter structure does not ' ...
     'automatically make it a legitimate free GUI input.\n']);


fprintf( ...
    ['  Calibrated and reference parameters must remain visibly ' ...
     'distinguished from operating scenario inputs.\n']);


%% ========================================================================
% OVERALL STATUS
% ========================================================================

overallPass = ...
    topLevelPass ...
    && ...
    boundaryFieldPass ...
    && ...
    regenerationFieldPass ...
    && ...
    faultFieldPass ...
    && ...
    numericalFieldPass ...
    && ...
    modelFieldPass;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17D-4A STATUS\n');
fprintf('============================================================\n');


fprintf( ...
    'Top-level structure pass           : %d\n', ...
    topLevelPass);


fprintf( ...
    'Boundary-condition fields pass     : %d\n', ...
    boundaryFieldPass);


fprintf( ...
    'Regeneration fields pass           : %d\n', ...
    regenerationFieldPass);


fprintf( ...
    'Fault-control fields pass          : %d\n', ...
    faultFieldPass);


fprintf( ...
    'Numerical fields pass              : %d\n', ...
    numericalFieldPass);


fprintf( ...
    'Model parameter fields pass        : %d\n', ...
    modelFieldPass);


fprintf( ...
    'Overall Phase 17D-4A pass          : %d\n', ...
    overallPass);


fprintf('============================================================\n\n');


assert( ...
    overallPass, ...
    'Phase17D4A:VerificationFailure', ...
    'Phase 17D-4A configuration API inspection failed.');


fprintf('============================================================\n');
fprintf(' PHASE 17D-4A CONFIGURATION API VERIFIED\n');
fprintf('============================================================\n\n');


%% ========================================================================
% LOCAL HELPER
% ========================================================================

function textValue = localValueText(value)

    if isnumeric(value)

        if isscalar(value)

            if isnan(value)

                textValue = ...
                    'NaN';

            elseif isinf(value)

                if value > 0
                    textValue = 'Inf';
                else
                    textValue = '-Inf';
                end

            else

                textValue = ...
                    sprintf('%.12g',value);

            end

        else

            sz = ...
                size(value);

            textValue = ...
                sprintf( ...
                    'numeric [%s]', ...
                    strjoin(string(sz),' x '));

        end

    elseif islogical(value)

        if isscalar(value)

            textValue = ...
                sprintf('%d',value);

        else

            textValue = ...
                'logical array';

        end

    elseif ischar(value)

        textValue = ...
            value;

    elseif isstring(value)

        textValue = ...
            char(value);

    elseif isstruct(value)

        textValue = ...
            sprintf( ...
                'struct (%d fields)', ...
                numel(fieldnames(value)));

    else

        textValue = ...
            class(value);

    end

end