%% STEVE DIGITAL TWIN
%  Phase 13E - Thermal / Pressure Timing Diagnostic
%
%  Purpose:
%
%  Directly compare experimental and modeled:
%
%       T(t)
%       P(t)
%       pressure peak magnitude
%       pressure peak timing
%       CO2-release timing
%
%  No fitting occurs in this phase.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13E - Thermal / Pressure Timing Diagnostic\n');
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
%  LOAD DATA
% =========================================================================

raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV(filePath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        filePath);


cycleNumbers = ...
    [2 3 4];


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


%% Phase 13B diagnostic fast-kinetics setting

p.model.kLDFActivationEnergy = ...
    40000;


%% Frozen Phase 13A vacuum parameter

p.model.nominalPumpSpeed = ...
    1.02457554e-05;


p.fault.vacuumEffectivenessNominal = ...
    1.0;


%% Provisional thermal model

p.model.sorbentCp = ...
    900;


p.model.gasCpMolar = ...
    29.1;


p.model.wallThermalCapacitance = ...
    40;


p.model.UA = ...
    0.20;


p.model.heaterEfficiency = ...
    1.0;


p.desorption.nominalHeaterPower = ...
    120;


p.desorption.heaterRampRate = ...
    5 / 60;


p.desorption.heaterKp = ...
    25;


%% Diagnostic equilibrium point from Phase 13D

diagnosticHeat_kJ_mol = ...
    64;


diagnosticHeat_J_mol = ...
    diagnosticHeat_kJ_mol * 1000;


fprintf( ...
    'Frozen Phase 13A pump speed : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'Diagnostic E_k              : %.3f kJ/mol\n', ...
    p.model.kLDFActivationEnergy / 1000);


fprintf( ...
    'Diagnostic |dH|             : %.3f kJ/mol\n\n', ...
    diagnosticHeat_kJ_mol);


%% ========================================================================
%  RUN DIAGNOSTICS
% =========================================================================

results = ...
    cell(numel(cycles),1);


for k = 1:numel(cycles)

    results{k} = ...
        STEVE_DigitalTwin.analysis.regeneration.timingDiagnostic( ...
            p, ...
            cycles{k}, ...
            diagnosticHeat_J_mol);

end


%% ========================================================================
%  SUMMARY TABLE
% =========================================================================

fprintf('--- PHASE 13E GLOBAL TIMING SUMMARY ------------------------\n\n');


fprintf( ...
    ['Cycle    T-RMSE[K]    T-Bias[K]    P-RMSE[mmHg]    ' ...
     'Ppeak-exp    Ppeak-model    tpeak-exp[min]    tpeak-model[min]\n']);


fprintf( ...
    ['-------------------------------------------------------------------' ...
     '---------------------------------------------\n']);


for k = 1:numel(cycles)

    r = ...
        results{k};


    fprintf( ...
        ['%3d       %8.3f      %+8.3f        %10.3f       ' ...
         '%9.3f      %11.3f        %9.3f          %9.3f\n'], ...
        cycleNumbers(k), ...
        r.temperatureRMSE_K, ...
        r.temperatureBias_K, ...
        r.pressureRMSE_mmHg, ...
        r.pressurePeakExperimental_mmHg, ...
        r.pressurePeakModel_mmHg, ...
        r.pressurePeakTimeExperimental_s / 60, ...
        r.pressurePeakTimeModel_s / 60);

end


%% ========================================================================
%  TEMPERATURE SAMPLE TABLE
% =========================================================================

fprintf('\n');
fprintf('--- TEMPERATURE TIMING DIAGNOSTIC --------------------------\n');


for k = 1:numel(cycles)

    r = ...
        results{k};


    fprintf( ...
        '\nCycle %d\n', ...
        cycleNumbers(k));


    fprintf( ...
        'Time[min]      Texp[C]      Tmodel[C]      Error[K]\n');


    fprintf( ...
        '--------------------------------------------------\n');


    for j = 1:numel(r.sampleTimes_min)

        errorK = ...
            r.temperatureModelSample_C(j) ...
            - r.temperatureExperimentSample_C(j);


        fprintf( ...
            '%8.1f      %8.3f       %9.3f      %+9.3f\n', ...
            r.sampleTimes_min(j), ...
            r.temperatureExperimentSample_C(j), ...
            r.temperatureModelSample_C(j), ...
            errorK);

    end

end


%% ========================================================================
%  PRESSURE SAMPLE TABLE
% =========================================================================

fprintf('\n');
fprintf('--- PRESSURE TIMING DIAGNOSTIC -----------------------------\n');


for k = 1:numel(cycles)

    r = ...
        results{k};


    fprintf( ...
        '\nCycle %d\n', ...
        cycleNumbers(k));


    fprintf( ...
        'Time[min]      Pexp[mmHg]      Pmodel[mmHg]\n');


    fprintf( ...
        '---------------------------------------------\n');


    for j = 1:numel(r.sampleTimes_min)

        fprintf( ...
            '%8.1f       %10.4f        %10.4f\n', ...
            r.sampleTimes_min(j), ...
            r.pressureExperimentSample_mmHg(j), ...
            r.pressureModelSample_mmHg(j));

    end

end


%% ========================================================================
%  CO2 RELEASE PEAK
% =========================================================================

fprintf('\n');
fprintf('--- MODEL CO2 RELEASE TIMING -------------------------------\n\n');


fprintf( ...
    'Cycle      pCO2-peak [mmHg]      tCO2-peak [min]\n');


fprintf( ...
    '-----------------------------------------------\n');


for k = 1:numel(cycles)

    r = ...
        results{k};


    fprintf( ...
        '%3d           %10.3f             %9.3f\n', ...
        cycleNumbers(k), ...
        r.pCO2Peak_mmHg, ...
        r.pCO2PeakTime_s / 60);

end


%% ========================================================================
%  FIGURES
% =========================================================================

for k = 1:numel(cycles)

    r = ...
        results{k};


    sim = ...
        r.simulation;


    %% Temperature

    figure(2*k - 1);


    plot( ...
        r.tExperiment_s / 60, ...
        r.temperatureExperiment_C, ...
        '.', ...
        'MarkerSize', ...
        5);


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
            'Phase 13E - Temperature Timing, Cycle %d', ...
            cycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Model', ...
        'Location', ...
        'best');


    grid on;


    %% Pressure

    figure(2*k);


    semilogy( ...
        r.tExperiment_s / 60, ...
        r.pressureExperiment_mmHg, ...
        '.', ...
        'MarkerSize', ...
        5);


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


    xline( ...
        r.pressurePeakTimeExperimental_s / 60, ...
        '--', ...
        'Experimental peak');


    xline( ...
        r.pressurePeakTimeModel_s / 60, ...
        ':', ...
        'Model peak');


    xlabel('Desorption time [min]');

    ylabel('Bed pressure [mmHg]');


    title( ...
        sprintf( ...
            'Phase 13E - Pressure Timing, Cycle %d', ...
            cycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Model', ...
        '20 mmHg', ...
        'Experimental peak', ...
        'Model peak', ...
        'Location', ...
        'best');


    grid on;

end


%% ========================================================================
%  AGGREGATE DIAGNOSTIC
% =========================================================================

temperatureRMSE = ...
    cellfun( ...
        @(r) r.temperatureRMSE_K, ...
        results);


pressureRMSE = ...
    cellfun( ...
        @(r) r.pressureRMSE_mmHg, ...
        results);


peakTimeError_min = ...
    cellfun( ...
        @(r) ...
        abs( ...
            r.pressurePeakTimeModel_s ...
            - r.pressurePeakTimeExperimental_s ...
            ) / 60, ...
        results);


fprintf('\n');
fprintf('--- PHASE 13E INTERPRETATION METRICS -----------------------\n');


fprintf( ...
    'Mean temperature RMSE      : %.3f K\n', ...
    mean(temperatureRMSE));


fprintf( ...
    'Mean pressure RMSE         : %.3f mmHg\n', ...
    mean(pressureRMSE));


fprintf( ...
    'Mean pressure peak-time err: %.3f min\n', ...
    mean(peakTimeError_min));


%% ========================================================================
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13E TIMING DIAGNOSTIC EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    ['Phase 13E does not calibrate or freeze E_k or |Delta H|.\n' ...
     'It determines which subsystem must be corrected next.\n']);


fprintf('============================================================\n\n');