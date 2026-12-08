%% STEVE DIGITAL TWIN
%  Phase 13G - Coupled Measured-Duty Regeneration Validation
%
%  Purpose:
%
%  Reinsert the calibrated Phase 13F thermal model into the full
%  dynamic vacuum + sorption model.
%
%  Two variants are tested:
%
%       A) Effective thermal model, explicit sorption heat OFF
%
%       B) Effective thermal model, explicit sorption heat ON
%
%  Cycles 2-7 are evaluated.
%
%  No sorption parameters are calibrated in this phase.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13G - Coupled Measured-Duty Regeneration\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  SELECT DATA
% =========================================================================

fprintf('Select 20220122.csv.\n');


[fileName,pathName] = ...
    uigetfile( ...
        {'*.csv','CSV Files (*.csv)'}, ...
        'Select 20220122.csv');


if isequal(fileName,0)

    error( ...
        'STEVE_DigitalTwin:FileSelectionCancelled', ...
        'Experimental data selection was cancelled.');

end


filePath = ...
    fullfile(pathName,fileName);


%% ========================================================================
%  LOAD / CLEAN
% =========================================================================

raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV(filePath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        filePath);


%% ========================================================================
%  CYCLES
% =========================================================================

cycleNumbers = ...
    [2 3 4 5 6 7];


cycles = ...
    cell(numel(cycleNumbers),1);


for k = 1:numel(cycleNumbers)

    cycles{k} = ...
        STEVE_DigitalTwin.data.extractCycle( ...
            data, ...
            cycleNumbers(k));

end


%% ========================================================================
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% Phase 11 conditional sorption parameters

p.model.qSaturation = ...
    20.0;


p.model.langmuirBref = ...
    8.78915717e-03;


p.model.langmuirTref = ...
    294.0;


p.model.kLDF = ...
    1.53241493e-05;

% Shared capacity-informed Phase 11 adsorption reference (thermal/fault inputs unchanged).
p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);



p.model.kLDFTref = ...
    294.0;


%% Phase 13B / 13D diagnostic values

p.model.kLDFActivationEnergy = ...
    40000;
% [J/mol]


p.model.heatAdsorption = ...
    64000;
% [J/mol]


%% Frozen Phase 13A pump

p.model.nominalPumpSpeed = ...
    1.02457554e-05;


p.fault.vacuumEffectivenessNominal = ...
    1.0;


%% Frozen Phase 13F effective thermal model

p.model.sorbentCp = ...
    900;


p.model.gasCpMolar = ...
    29.1;


p.model.wallThermalCapacitance = ...
    40;


p.model.UA = ...
    0.08136885;


effectiveHeaterPower_W = ...
    15.48460158;


fprintf( ...
    'Frozen nominal pump speed : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'Effective heater input    : %.8f W\n', ...
    effectiveHeaterPower_W);


fprintf( ...
    'Effective UA              : %.8f W/K\n', ...
    p.model.UA);


fprintf( ...
    'Diagnostic E_k            : %.3f kJ/mol\n', ...
    p.model.kLDFActivationEnergy / 1000);


fprintf( ...
    'Diagnostic |dH|           : %.3f kJ/mol\n\n', ...
    p.model.heatAdsorption / 1000);


%% ========================================================================
%  STORAGE
% =========================================================================

nCycles = ...
    numel(cycles);


resultsA = ...
    cell(nCycles,1);


resultsB = ...
    cell(nCycles,1);


%% ========================================================================
%  VARIANT A
% =========================================================================

fprintf('------------------------------------------------------------\n');
fprintf('A: Effective thermal model - sorption heat OFF\n');
fprintf('------------------------------------------------------------\n');


for k = 1:nCycles

    resultsA{k} = ...
        STEVE_DigitalTwin.analysis.regeneration.solveMeasuredDutyCyclicState( ...
            p, ...
            cycles{k}, ...
            effectiveHeaterPower_W, ...
            false);

end


%% ========================================================================
%  VARIANT B
% =========================================================================

fprintf('\n');
fprintf('------------------------------------------------------------\n');
fprintf('B: Explicit sorption heat ON\n');
fprintf('------------------------------------------------------------\n');


for k = 1:nCycles

    resultsB{k} = ...
        STEVE_DigitalTwin.analysis.regeneration.solveMeasuredDutyCyclicState( ...
            p, ...
            cycles{k}, ...
            effectiveHeaterPower_W, ...
            true);

end


%% ========================================================================
%  PRINT FUNCTION
% =========================================================================

printVariant = ...
    @(name,results) localPrintResults( ...
        name, ...
        results, ...
        cycleNumbers);


%% ========================================================================
%  TABLES
% =========================================================================

printVariant( ...
    'A: Effective thermal model - sorption heat OFF', ...
    resultsA);


printVariant( ...
    'B: Explicit sorption heat ON', ...
    resultsB);


%% ========================================================================
%  AGGREGATE COMPARISON
% =========================================================================

TA = ...
    cellfun(@(r) r.temperatureRMSE_K,resultsA);


TB = ...
    cellfun(@(r) r.temperatureRMSE_K,resultsB);


PA = ...
    cellfun(@(r) r.pressureRMSE_mmHg,resultsA);


PB = ...
    cellfun(@(r) r.pressureRMSE_mmHg,resultsB);


logPA = ...
    cellfun(@(r) r.lateLogPressureRMSE,resultsA);


logPB = ...
    cellfun(@(r) r.lateLogPressureRMSE,resultsB);


fprintf('\n');
fprintf('--- PHASE 13G AGGREGATE COMPARISON ------------------------\n\n');


fprintf( ...
    'Metric                          Variant A        Variant B\n');


fprintf( ...
    '----------------------------------------------------------\n');


fprintf( ...
    'Mean T-RMSE [K]                %9.4f        %9.4f\n', ...
    mean(TA), ...
    mean(TB));


fprintf( ...
    'Calibration T-RMSE [K]         %9.4f        %9.4f\n', ...
    mean(TA(1:3)), ...
    mean(TB(1:3)));


fprintf( ...
    'Holdout T-RMSE [K]             %9.4f        %9.4f\n', ...
    mean(TA(4:6)), ...
    mean(TB(4:6)));


fprintf( ...
    'Mean P-RMSE [mmHg]             %9.4f        %9.4f\n', ...
    mean(PA), ...
    mean(PB));


fprintf( ...
    'Mean late logP-RMSE            %9.4f        %9.4f\n', ...
    mean(logPA), ...
    mean(logPB));


%% ========================================================================
%  PRESSURE-PEAK COMPARISON
% =========================================================================

fprintf('\n');
fprintf('--- PRESSURE PEAK TIMING ----------------------------------\n\n');


fprintf( ...
    ['Cycle    ExpPeak     A-Peak     B-Peak      ' ...
     'ExpTime     A-Time     B-Time\n']);


fprintf( ...
    ['          mmHg        mmHg       mmHg          ' ...
     'min         min        min\n']);


fprintf( ...
    '----------------------------------------------------------------\n');


for k = 1:nCycles

    a = ...
        resultsA{k};


    b = ...
        resultsB{k};


    fprintf( ...
        ['%3d      %8.3f    %8.3f    %8.3f      ' ...
         '%8.3f    %8.3f    %8.3f\n'], ...
        cycleNumbers(k), ...
        a.pressurePeakExperimental_mmHg, ...
        a.pressurePeakModel_mmHg, ...
        b.pressurePeakModel_mmHg, ...
        a.pressurePeakTimeExperimental_s / 60, ...
        a.pressurePeakTimeModel_s / 60, ...
        b.pressurePeakTimeModel_s / 60);

end


%% ========================================================================
%  BASIC CHECKS
% =========================================================================

assert( ...
    all(isfinite(TA)), ...
    'Variant A produced non-finite thermal metrics.');


assert( ...
    all(isfinite(PA)), ...
    'Variant A produced non-finite pressure metrics.');


assert( ...
    all(isfinite(TB)), ...
    'Variant B produced non-finite thermal metrics.');


assert( ...
    all(isfinite(PB)), ...
    'Variant B produced non-finite pressure metrics.');


fprintf('\n');
fprintf('[PASS] Both Phase 13G variants executed with finite metrics\n');


%% ========================================================================
%  FIGURES - VARIANT A
% =========================================================================

for k = 1:nCycles

    r = ...
        resultsA{k};


    sim = ...
        r.simulation;


    figure(2*k - 1);


    plot( ...
        r.tExperiment_s / 60, ...
        r.temperatureExperiment_C, ...
        '.', ...
        'MarkerSize', ...
        4);


    hold on;


    plot( ...
        sim.t / 60, ...
        sim.meanTemperature_C, ...
        'LineWidth', ...
        1.5);


    xlabel('Desorption time [min]');

    ylabel('Mean bed temperature [C]');


    title( ...
        sprintf( ...
            'Phase 13G Variant A - Temperature, Cycle %d', ...
            cycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Coupled model', ...
        'Location', ...
        'best');


    grid on;


    figure(2*k);


    semilogy( ...
        r.tExperiment_s / 60, ...
        r.pressureExperiment_mmHg, ...
        '.', ...
        'MarkerSize', ...
        4);


    hold on;


    semilogy( ...
        sim.t / 60, ...
        sim.pressure_mmHg, ...
        'LineWidth', ...
        1.5);


    yline( ...
        20, ...
        '--', ...
        '20 mmHg');


    xlabel('Desorption time [min]');

    ylabel('Bed pressure [mmHg]');


    title( ...
        sprintf( ...
            'Phase 13G Variant A - Pressure, Cycle %d', ...
            cycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Coupled model', ...
        '20 mmHg', ...
        'Location', ...
        'best');


    grid on;

end


%% ========================================================================
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13G COUPLED REGENERATION CHECK EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    ['Variant A preserves the Phase 13F effective thermal model ' ...
     'without explicit sorption heat.\n']);


fprintf( ...
    ['Variant B tests whether adding explicit sorption heat improves ' ...
     'or degrades coupled agreement.\n']);


fprintf( ...
    ['No E_k or |Delta H| parameter is frozen in Phase 13G.\n']);


fprintf('============================================================\n\n');


%% ========================================================================
%  LOCAL PRINT FUNCTION
% =========================================================================

function localPrintResults(name,results,cycleNumbers)


fprintf('\n');
fprintf('============================================================\n');
fprintf('%s\n',name);
fprintf('============================================================\n\n');


fprintf( ...
    ['Cycle   Conv   T-RMSE[K]   T-Bias[K]   LogP-RMSE   ' ...
     'P-RMSE[mmHg]   qResidual   Closure\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '----------------------\n']);


for k = 1:numel(results)

    r = ...
        results{k};


    fprintf( ...
        ['%3d      %d      %8.4f    %+8.4f     %8.6f      ' ...
         '%10.4f     %.6f   %+.3e\n'], ...
        cycleNumbers(k), ...
        r.converged, ...
        r.temperatureRMSE_K, ...
        r.temperatureBias_K, ...
        r.lateLogPressureRMSE, ...
        r.pressureRMSE_mmHg, ...
        r.qResidual_mol_kg, ...
        r.closure_mol_kg);

end


end