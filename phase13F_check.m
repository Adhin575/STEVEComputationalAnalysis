%% STEVE DIGITAL TWIN
%  Phase 13F - Measured-Duty Effective Thermal Calibration
%
%  Calibration:
%
%       Cycles 2, 3, 4
%
%  Independent holdout validation:
%
%       Cycles 5, 6, 7
%
%  Fitted parameters:
%
%       PheaterEff
%       UA
%
%  Fixed thermal quantities:
%
%       sorbent Cp = 900 J/(kg K)
%       gas Cp     = 29.1 J/(mol K)
%       wall C     = 40 J/K
%
%  Explicit sorption heat is NOT included.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13F - Measured-Duty Thermal Calibration\n');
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


fprintf('\nSelected file:\n%s\n\n', ...
    filePath);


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
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% Fixed effective thermal-capacitance parameters

p.model.sorbentCp = ...
    900;


p.model.gasCpMolar = ...
    29.1;


p.model.wallThermalCapacitance = ...
    40;


%% ========================================================================
%  CYCLES
% =========================================================================

calibrationCycleNumbers = ...
    [2 3 4];


validationCycleNumbers = ...
    [5 6 7];


calibrationCycles = ...
    cell(numel(calibrationCycleNumbers),1);


validationCycles = ...
    cell(numel(validationCycleNumbers),1);


for k = 1:numel(calibrationCycleNumbers)

    calibrationCycles{k} = ...
        STEVE_DigitalTwin.data.extractCycle( ...
            data, ...
            calibrationCycleNumbers(k));

end


for k = 1:numel(validationCycleNumbers)

    validationCycles{k} = ...
        STEVE_DigitalTwin.data.extractCycle( ...
            data, ...
            validationCycleNumbers(k));

end


fprintf( ...
    'Calibration cycles : %s\n', ...
    mat2str(calibrationCycleNumbers));


fprintf( ...
    'Holdout cycles     : %s\n\n', ...
    mat2str(validationCycleNumbers));


%% ========================================================================
%  VERIFY MEASURED DUTY SIGNALS
% =========================================================================

fprintf('--- HEATER-DUTY INPUT CHECK -------------------------------\n');


allCycles = ...
    [ ...
    calibrationCycles
    validationCycles ...
    ];


allCycleNumbers = ...
    [ ...
    calibrationCycleNumbers ...
    validationCycleNumbers ...
    ];


for k = 1:numel(allCycles)

    duty = ...
        allCycles{k}.desorption.heaterDutyCycle_percent;


    finiteDuty = ...
        duty(isfinite(duty));


    assert( ...
        ~isempty(finiteDuty), ...
        sprintf( ...
            'No valid heater-duty data exist for Cycle %d.', ...
            allCycleNumbers(k)));


    fprintf( ...
        'Cycle %d : duty range = %.3f to %.3f %%\n', ...
        allCycleNumbers(k), ...
        min(finiteDuty), ...
        max(finiteDuty));

end


fprintf('\n[PASS] Measured heater-duty histories available\n\n');


%% ========================================================================
%  CALIBRATE ON CYCLES 2-4
% =========================================================================

fprintf('--- CALIBRATING EFFECTIVE THERMAL MODEL -------------------\n\n');


fit = ...
    STEVE_DigitalTwin.analysis.thermal.calibrateMeasuredHeaterThermal( ...
        p, ...
        calibrationCycles);


PheaterEff = ...
    fit.effectiveHeaterPower_W;


UAeff = ...
    fit.UA_W_K;


fprintf('\n');
fprintf('--- FITTED EFFECTIVE THERMAL PARAMETERS -------------------\n');


fprintf( ...
    'Effective full-duty heater coefficient : %.8f W\n', ...
    PheaterEff);


fprintf( ...
    'Effective UA                           : %.8f W/K\n', ...
    UAeff);


fprintf( ...
    'Calibration objective                 : %.8f K^2\n', ...
    fit.objective_K2);


fprintf( ...
    'Optimizer exit flag                   : %d\n', ...
    fit.exitflag);


%% ========================================================================
%  CALIBRATION METRICS
% =========================================================================

cal = ...
    fit.calibrationDetails;


fprintf('\n');
fprintf('--- CALIBRATION PERFORMANCE -------------------------------\n\n');


fprintf( ...
    'Cycle      RMSE[K]      MAE[K]       Bias[K]\n');


fprintf( ...
    '----------------------------------------------\n');


for k = 1:numel(calibrationCycleNumbers)

    fprintf( ...
        '%3d       %9.4f    %9.4f     %+9.4f\n', ...
        calibrationCycleNumbers(k), ...
        cal.cycleRMSE_K(k), ...
        cal.cycleMAE_K(k), ...
        cal.cycleBias_K(k));

end


fprintf('\n');


fprintf( ...
    'Mean calibration RMSE : %.6f K\n', ...
    mean(cal.cycleRMSE_K));


fprintf( ...
    'Mean calibration MAE  : %.6f K\n', ...
    mean(cal.cycleMAE_K));


fprintf( ...
    'Mean calibration bias : %+.6f K\n', ...
    mean(cal.cycleBias_K));


%% ========================================================================
%  HOLDOUT VALIDATION
% =========================================================================

nValidation = ...
    numel(validationCycles);


validationRMSE = ...
    nan(nValidation,1);


validationMAE = ...
    nan(nValidation,1);


validationBias = ...
    nan(nValidation,1);


validationSimulations = ...
    cell(nValidation,1);


fprintf('\n');
fprintf('--- HELD-OUT THERMAL VALIDATION ---------------------------\n\n');


fprintf( ...
    'Cycle      RMSE[K]      MAE[K]       Bias[K]\n');


fprintf( ...
    '----------------------------------------------\n');


for k = 1:nValidation

    sim = ...
        STEVE_DigitalTwin.model.thermalCalibration.simulateMeasuredHeaterThermal( ...
            p, ...
            validationCycles{k}, ...
            PheaterEff, ...
            UAeff);


    validationSimulations{k} = ...
        sim;


    residual = ...
        sim.temperature_K ...
        - sim.experimentalTemperature_K;


    validationRMSE(k) = ...
        sqrt(mean(residual.^2));


    validationMAE(k) = ...
        mean(abs(residual));


    validationBias(k) = ...
        mean(residual);


    fprintf( ...
        '%3d       %9.4f    %9.4f     %+9.4f\n', ...
        validationCycleNumbers(k), ...
        validationRMSE(k), ...
        validationMAE(k), ...
        validationBias(k));

end


fprintf('\n');


fprintf( ...
    'Mean holdout RMSE : %.6f K\n', ...
    mean(validationRMSE));


fprintf( ...
    'Mean holdout MAE  : %.6f K\n', ...
    mean(validationMAE));


fprintf( ...
    'Mean holdout bias : %+.6f K\n', ...
    mean(validationBias));


%% ========================================================================
%  PHYSICAL / NUMERICAL CHECKS
% =========================================================================

assert( ...
    isfinite(PheaterEff) && ...
    PheaterEff > 0, ...
    'Effective heater coefficient is invalid.');


assert( ...
    isfinite(UAeff) && ...
    UAeff > 0, ...
    'Effective UA is invalid.');


assert( ...
    fit.exitflag > 0, ...
    'Thermal calibration optimizer did not report successful convergence.');


assert( ...
    all(isfinite(validationRMSE)), ...
    'Non-finite holdout thermal error produced.');


fprintf('\n');
fprintf('[PASS] Effective heater coefficient is positive\n');
fprintf('[PASS] Effective UA is positive\n');
fprintf('[PASS] Thermal optimization converged\n');
fprintf('[PASS] Holdout metrics are finite\n');


%% ========================================================================
%  FIGURES - CALIBRATION
% =========================================================================

for k = 1:numel(calibrationCycles)

    sim = ...
        cal.simulations{k};


    figure(k);


    plot( ...
        sim.t_s / 60, ...
        sim.experimentalTemperature_C, ...
        '.', ...
        'MarkerSize', ...
        5);


    hold on;


    plot( ...
        sim.t_s / 60, ...
        sim.temperature_C, ...
        'LineWidth', ...
        1.5);


    xlabel('Desorption time [min]');

    ylabel('Mean bed temperature [C]');


    title( ...
        sprintf( ...
            'Phase 13F - Thermal Calibration, Cycle %d', ...
            calibrationCycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Measured-duty model', ...
        'Location', ...
        'best');


    grid on;

end


%% ========================================================================
%  FIGURES - HOLDOUT
% =========================================================================

for k = 1:numel(validationCycles)

    sim = ...
        validationSimulations{k};


    figure(k + numel(calibrationCycles));


    plot( ...
        sim.t_s / 60, ...
        sim.experimentalTemperature_C, ...
        '.', ...
        'MarkerSize', ...
        5);


    hold on;


    plot( ...
        sim.t_s / 60, ...
        sim.temperature_C, ...
        'LineWidth', ...
        1.5);


    xlabel('Desorption time [min]');

    ylabel('Mean bed temperature [C]');


    title( ...
        sprintf( ...
            'Phase 13F - Held-Out Thermal Validation, Cycle %d', ...
            validationCycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Measured-duty model', ...
        'Location', ...
        'best');


    grid on;

end


%% ========================================================================
%  SUMMARY BAR PLOT
% =========================================================================

figure(7);


allRMSE = ...
    [ ...
    cal.cycleRMSE_K(:)
    validationRMSE(:) ...
    ];


bar( ...
    allCycleNumbers, ...
    allRMSE);


hold on;


xline( ...
    4.5, ...
    '--', ...
    'Calibration / holdout');


xlabel('Cycle');

ylabel('Temperature RMSE [K]');


title( ...
    'Phase 13F - Thermal Model Error by Cycle');


grid on;


%% ========================================================================
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13F THERMAL CALIBRATION EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'Effective heater coefficient : %.8f W\n', ...
    PheaterEff);


fprintf( ...
    'Effective UA                 : %.8f W/K\n', ...
    UAeff);


fprintf( ...
    'Mean calibration RMSE        : %.6f K\n', ...
    mean(cal.cycleRMSE_K));


fprintf( ...
    'Mean holdout RMSE            : %.6f K\n', ...
    mean(validationRMSE));


fprintf('\n');


fprintf( ...
    ['Interpret PheaterEff as an EFFECTIVE reduced-order thermal ' ...
     'input coefficient,\nnot as the physical heater nameplate rating.\n']);


fprintf( ...
    ['Explicit sorption heat is intentionally excluded from this ' ...
     'effective thermal calibration.\n']);


fprintf('============================================================\n\n');