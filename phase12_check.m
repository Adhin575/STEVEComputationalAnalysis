%% STEVE DIGITAL TWIN
%  Phase 12 - Independent Nominal Adsorption Validation
%
%  Calibration:
%
%       Dataset : 20220122.csv
%       Cycles  : 2, 3, 4
%
%  Validation:
%
%       Dataset : 20220122.csv
%       Cycles  : 5, 6, 7
%
%  IMPORTANT:
%
%  NO parameter fitting is permitted in Phase 12.
%
%  The conditional Phase 11 parameter set is frozen and tested against
%  previously unused cycles.
%
%  Phase 11 established that qSaturation is not uniquely identifiable.
%  Therefore qS = 20 mol/kg is NOT interpreted as an independently
%  measured material saturation capacity. It is the lowest-objective
%  tested profile location carried forward for predictive validation.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 12 - Independent Nominal Adsorption Validation\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  SELECT VALIDATION DATASET
% =========================================================================

fprintf('Select 20220122.csv.\n');


[fileName,pathName] = ...
    uigetfile( ...
        {'*.csv','CSV Files (*.csv)'}, ...
        'Select 20220122.csv');


if isequal(fileName,0)

    error( ...
        'STEVE_DigitalTwin:FileSelectionCancelled', ...
        'Validation data selection was cancelled.');

end


filePath = ...
    fullfile( ...
        pathName, ...
        fileName);


fprintf('\nValidation data:\n%s\n\n', filePath);


%% ========================================================================
%  LOAD AND CLEAN
% =========================================================================

raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV( ...
        filePath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        filePath);


%% ========================================================================
%  INDEPENDENT VALIDATION CYCLES
%
%  These cycles were not used during Phase 11 calibration.
% =========================================================================

validationCycleNumbers = ...
    [5 6 7];


cycles = ...
    cell( ...
        numel(validationCycleNumbers), ...
        1);


for k = 1:numel(validationCycleNumbers)

    cycles{k} = ...
        STEVE_DigitalTwin.data.extractCycle( ...
            data, ...
            validationCycleNumbers(k));

end


fprintf( ...
    'Independent validation cycles: %s\n\n', ...
    mat2str(validationCycleNumbers));


%% ========================================================================
%  BASE PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  FROZEN PHASE 11 PARAMETER SET
%
%  DO NOT MODIFY OR OPTIMIZE THESE VALUES DURING PHASE 12.
% =========================================================================

p.model.qSaturation = ...
    20.000000;
% [mol/kg]
%
% Lowest-objective TESTED profile location.
% NOT uniquely identified saturation capacity.


p.model.langmuirBref = ...
    8.78915717e-03;
% [1/Pa]
%
% Conditional best fit at qS = 20 mol/kg.


p.model.kLDF = ...
    1.53241493e-05;
% [1/s]
%
% Conditional best fit at qS = 20 mol/kg.


p.model.langmuirTref = ...
    294.0;
% [K]


p.model.heatAdsorption = ...
    25000;
% [J/mol]


p.model.sorbentCp = ...
    900;
% [J/(kg*K)]


p.model.gasCpMolar = ...
    29.1;
% [J/(mol*K)]


p.model.wallThermalCapacitance = ...
    40;
% [J/K]


p.model.UA = ...
    0.20;
% [W/K]


p.model.heaterEfficiency = ...
    1.0;


%% SHARED PHASE-11 CAPACITY-INFORMED REFERENCE (NO VALIDATION REFIT)
[p,reference] = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);
fprintf('Shared Phase 11 reference: qS=%.3f, bRef=%.6g, kLDF=%.6g.\n', ...
    p.model.qSaturation,p.model.langmuirBref,p.model.kLDF);
fprintf('Calibration source: %s | heldout NOT used to select parameters.\n', ...
    reference.sourceFile);

%% ========================================================================
%  PARAMETER FREEZE CHECK
% =========================================================================

frozenParameters = ...
    [ ...
    p.model.qSaturation, ...
    p.model.langmuirBref, ...
    p.model.kLDF, ...
    p.model.langmuirTref, ...
    p.model.heatAdsorption, ...
    p.model.sorbentCp, ...
    p.model.gasCpMolar, ...
    p.model.wallThermalCapacitance, ...
    p.model.UA, ...
    p.model.heaterEfficiency ...
    ];


assert( ...
    all(isfinite(frozenParameters)), ...
    'Phase 12 setup error: frozen model parameters are not finite.');


fprintf('[PASS] Frozen Phase 11 parameter set loaded\n');

fprintf( ...
    '       qS profile location : %.6f mol/kg\n', ...
    p.model.qSaturation);

fprintf( ...
    '       Conditional bRef    : %.8e 1/Pa\n', ...
    p.model.langmuirBref);

fprintf( ...
    '       Conditional kLDF    : %.8e 1/s\n\n', ...
    p.model.kLDF);


%% ========================================================================
%  RUN INDEPENDENT VALIDATION
%
%  There is deliberately no call to fminsearch or any optimizer here.
% =========================================================================

fprintf('Running independent validation...\n\n');


validation = ...
    STEVE_DigitalTwin.validation.runNominalAdsorptionValidation( ...
        p, ...
        cycles);


%% ========================================================================
%  PER-CYCLE VALIDATION RESULTS
% =========================================================================

fprintf('--- PHASE 12 PER-CYCLE VALIDATION RESULTS -------------------\n\n');


fprintf( ...
    ['Cycle   Global RMSE   Sustained RMSE   Sustained MAE   ' ...
     'Bias       qExp       qModel     Cap.Err\n']);


fprintf( ...
    ['                                                          ' ...
     '     mol/kg     mol/kg       %%\n']);


fprintf( ...
    ['--------------------------------------------------------------' ...
     '-------------------------\n']);


for k = 1:numel(cycles)

    fprintf( ...
        ['%3d      %.6f        %.6f        %.6f    ' ...
         '%+.6f   %.6f   %.6f   %+.3f\n'], ...
        validationCycleNumbers(k), ...
        validation.globalRMSE(k), ...
        validation.sustainedRMSE(k), ...
        validation.sustainedMAE(k), ...
        validation.sustainedBias(k), ...
        validation.qExperimental(k), ...
        validation.qModel(k), ...
        100 * validation.capacityRelativeError(k));

end


%% ========================================================================
%  REGIONAL RMSE
% =========================================================================

fprintf('\n');
fprintf('--- REGIONAL NORMALIZED CO2 RMSE ----------------------------\n\n');


fprintf( ...
    'Cycle       10-30 min       30-60 min       60-80 min\n');


fprintf( ...
    '--------------------------------------------------------------\n');


for k = 1:numel(cycles)

    fprintf( ...
        '%3d         %.6f          %.6f          %.6f\n', ...
        validationCycleNumbers(k), ...
        validation.regionalRMSE(k,1), ...
        validation.regionalRMSE(k,2), ...
        validation.regionalRMSE(k,3));

end


%% ========================================================================
%  AGGREGATE VALIDATION RESULTS
% =========================================================================

fprintf('\n');
fprintf('--- AGGREGATE INDEPENDENT VALIDATION ------------------------\n');


fprintf( ...
    'Mean global RMSE               : %.8f\n', ...
    validation.meanGlobalRMSE);


fprintf( ...
    'Mean sustained RMSE            : %.8f\n', ...
    validation.meanSustainedRMSE);


fprintf( ...
    'Mean sustained MAE             : %.8f\n', ...
    validation.meanSustainedMAE);


fprintf( ...
    'Mean sustained bias            : %+.8f\n', ...
    validation.meanSustainedBias);


fprintf('\n');


fprintf( ...
    'Mean experimental qWorking     : %.6f mol/kg\n', ...
    validation.meanQExperimental);


fprintf( ...
    'Std experimental qWorking      : %.6f mol/kg\n', ...
    validation.stdQExperimental);


fprintf( ...
    'Mean model qWorking            : %.6f mol/kg\n', ...
    validation.meanQModel);


fprintf( ...
    'Mean working-capacity error    : %+.3f %%\n', ...
    100 * validation.meanCapacityRelativeError);


fprintf( ...
    'Maximum |capacity error|       : %.3f %%\n', ...
    100 * validation.maxAbsCapacityRelativeError);


fprintf('\n');


fprintf( ...
    'Mean regional RMSE 10-30 min   : %.8f\n', ...
    validation.meanRegionalRMSE(1));


fprintf( ...
    'Mean regional RMSE 30-60 min   : %.8f\n', ...
    validation.meanRegionalRMSE(2));


fprintf( ...
    'Mean regional RMSE 60-80 min   : %.8f\n', ...
    validation.meanRegionalRMSE(3));


%% ========================================================================
%  BASIC VALIDATION INTEGRITY CHECKS
%
%  These verify that the calculation executed correctly.
%
%  We intentionally do NOT impose arbitrary model-accuracy thresholds here.
% =========================================================================

assert( ...
    all(isfinite(validation.globalRMSE)), ...
    'Phase 12 failed: non-finite global RMSE.');


assert( ...
    all(isfinite(validation.sustainedRMSE)), ...
    'Phase 12 failed: non-finite sustained RMSE.');


assert( ...
    all(isfinite(validation.qExperimental)), ...
    'Phase 12 failed: non-finite experimental working capacity.');


assert( ...
    all(isfinite(validation.qModel)), ...
    'Phase 12 failed: non-finite modeled working capacity.');


assert( ...
    all(validation.qExperimental > 0), ...
    'Phase 12 failed: invalid experimental working capacity.');


assert( ...
    all(validation.qModel > 0), ...
    'Phase 12 failed: invalid modeled working capacity.');


fprintf('\n');
fprintf('[PASS] Phase 12 validation calculations are finite and physical\n');


%% ========================================================================
%  FIGURES 1-3
%
%  Independent model-vs-experiment validation cycles.
% =========================================================================

for k = 1:numel(cycles)

    r = ...
        validation.results{k};


    figure(k);


    plot( ...
        r.time / 60, ...
        r.measuredNormalizedOutlet, ...
        '.', ...
        'MarkerSize', ...
        6);


    hold on;


    plot( ...
        r.sim.t / 60, ...
        r.sim.normalizedOutlet, ...
        'LineWidth', ...
        1.5);


    xline( ...
        10, ...
        '--', ...
        'Validation window start', ...
        'LabelVerticalAlignment', ...
        'middle');


    xlabel('Adsorption time [min]');

    ylabel('C_{out}/C_{in}');


    title( ...
        sprintf( ...
            'Phase 12 - Independent Validation Cycle %d', ...
            validationCycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Frozen Phase 11 model', ...
        'Validation window start', ...
        'Location', ...
        'best');


    grid on;

end


%% ========================================================================
%  FIGURE 4 - WORKING CAPACITY
% =========================================================================

figure(4);


x = ...
    1:numel(cycles);


bar( ...
    x, ...
    [ ...
    validation.qExperimental, ...
    validation.qModel ...
    ]);


xticks(x);

xticklabels( ...
    string(validationCycleNumbers));


xlabel('Validation cycle');

ylabel('Working capacity [mol/kg]');


title( ...
    'Phase 12 - Experimental vs Predicted Working Capacity');


legend( ...
    'Experiment', ...
    'Frozen model', ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 5 - GLOBAL VS SUSTAINED RMSE
% =========================================================================

figure(5);


bar( ...
    x, ...
    [ ...
    validation.globalRMSE, ...
    validation.sustainedRMSE ...
    ]);


xticks(x);

xticklabels( ...
    string(validationCycleNumbers));


xlabel('Validation cycle');

ylabel('Normalized outlet CO_2 RMSE');


title( ...
    'Phase 12 - Global and Sustained Validation RMSE');


legend( ...
    'Global', ...
    'After 10 min', ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 6 - REGIONAL RMSE
% =========================================================================

figure(6);


bar( ...
    x, ...
    validation.regionalRMSE);


xticks(x);

xticklabels( ...
    string(validationCycleNumbers));


xlabel('Validation cycle');

ylabel('Normalized outlet CO_2 RMSE');


title( ...
    'Phase 12 - Regional Validation RMSE');


legend( ...
    '10-30 min', ...
    '30-60 min', ...
    '60-80 min', ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 12 INDEPENDENT NOMINAL VALIDATION EXECUTED\n');
fprintf('============================================================\n');

fprintf( ...
    'Validation cycles               : %s\n', ...
    mat2str(validationCycleNumbers));


fprintf( ...
    'Mean sustained CO2 RMSE         : %.8f\n', ...
    validation.meanSustainedRMSE);


fprintf( ...
    'Mean experimental qWorking      : %.6f mol/kg\n', ...
    validation.meanQExperimental);


fprintf( ...
    'Mean predicted qWorking         : %.6f mol/kg\n', ...
    validation.meanQModel);


fprintf( ...
    'Mean working-capacity error     : %+.3f %%\n', ...
    100 * validation.meanCapacityRelativeError);


fprintf( ...
    'Maximum |working-capacity error|: %.3f %%\n', ...
    100 * validation.maxAbsCapacityRelativeError);


fprintf('============================================================\n\n');