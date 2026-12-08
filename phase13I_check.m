%% STEVE DIGITAL TWIN
%  Phase 13I - Held-Out Nominal Regeneration Validation
%
%  Purpose:
%
%  Perform STRICT held-out validation of the nominal regeneration model
%  using Cycles 5-7 only.
%
%  Calibration / structural-development cycles:
%
%       2-4
%
%  Held-out validation cycles:
%
%       5-7
%
%  No parameter fitting, profiling, optimization, or adjustment is
%  permitted in this phase.
%
%  IMPORTANT INTERPRETATION:
%
%  The sorption parameter pair used here:
%
%       E_k          = 0 kJ/mol
%       |Delta H|    = 70 kJ/mol
%
%  is the lowest-composite calibration-grid point from Phase 13H.
%
%  It is used here as a CONDITIONAL reference nominal model.
%
%  It is NOT claimed to be an independently identified physical
%  material-property pair.
%
%  Phase 13H-R / K / T / T2 / G demonstrated remaining structural
%  inadequacy of the reduced-order regeneration model.
%
%  Phase 13I therefore quantifies held-out predictive performance and
%  the residual structural discrepancy.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13I - Held-Out Nominal Regeneration Validation\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  SELECT EXPERIMENTAL DATA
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
%  LOAD / CLEAN DATA
% =========================================================================

raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV(filePath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        filePath);


%% ========================================================================
%  HELD-OUT VALIDATION CYCLES ONLY
% =========================================================================

validationCycleNumbers = ...
    [5 6 7];


nCycles = ...
    numel(validationCycleNumbers);


cycles = ...
    cell(nCycles,1);


for iCycle = 1:nCycles

    cycles{iCycle} = ...
        STEVE_DigitalTwin.data.extractCycle( ...
            data, ...
            validationCycleNumbers(iCycle));

end


fprintf( ...
    'Held-out validation cycles : %s\n\n', ...
    mat2str(validationCycleNumbers));


%% ========================================================================
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  PHASE 11 CONDITIONAL ADSORPTION PARAMETERS
%
%  These remain conditional because qS was not structurally identified.
% =========================================================================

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


%% ========================================================================
%  PHASE 13H CALIBRATION-SELECTED CONDITIONAL REFERENCE PAIR
%
%  DO NOT interpret as independently identified material properties.
% =========================================================================

p.model.kLDFActivationEnergy = ...
    0.0;


p.model.heatAdsorption = ...
    70000.0;


%% ========================================================================
%  FROZEN PHASE 13A VACUUM PARAMETER
% =========================================================================

p.model.nominalPumpSpeed = ...
    1.02457554e-05;


p.fault.vacuumEffectivenessNominal = ...
    1.0;


%% ========================================================================
%  FROZEN PHASE 13F EFFECTIVE THERMAL MODEL
% =========================================================================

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


includeExplicitSorptionHeat = ...
    false;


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
    'Conditional E_k           : %.3f kJ/mol\n', ...
    p.model.kLDFActivationEnergy / 1000);


fprintf( ...
    'Conditional |dH|          : %.3f kJ/mol\n', ...
    p.model.heatAdsorption / 1000);


fprintf( ...
    'Explicit sorption heat    : OFF\n');


fprintf( ...
    'PARAMETER REFITTING       : DISABLED\n\n');


%% ========================================================================
%  RUN HELD-OUT VALIDATION
% =========================================================================

results = ...
    cell(nCycles,1);


fprintf('------------------------------------------------------------\n');
fprintf('Running held-out Cycles 5-7 with NO parameter refit\n');
fprintf('------------------------------------------------------------\n');


for iCycle = 1:nCycles

    fprintf( ...
        'Running held-out Cycle %d ...\n', ...
        validationCycleNumbers(iCycle));


    results{iCycle} = ...
        STEVE_DigitalTwin.analysis.regeneration.solveMeasuredDutyCyclicState( ...
            p, ...
            cycles{iCycle}, ...
            effectiveHeaterPower_W, ...
            includeExplicitSorptionHeat);

end


%% ========================================================================
%  STORAGE
% =========================================================================

temperatureRMSE_K = ...
    nan(nCycles,1);


temperatureMAE_K = ...
    nan(nCycles,1);


temperatureBias_K = ...
    nan(nCycles,1);


pressureRMSE_mmHg = ...
    nan(nCycles,1);


pressureMAE_mmHg = ...
    nan(nCycles,1);


pressureBias_mmHg = ...
    nan(nCycles,1);


lateLogPressureRMSE = ...
    nan(nCycles,1);


peakExperimental_mmHg = ...
    nan(nCycles,1);


peakModel_mmHg = ...
    nan(nCycles,1);


peakPressureAbsError_mmHg = ...
    nan(nCycles,1);


peakTimeExperimental_min = ...
    nan(nCycles,1);


peakTimeModel_min = ...
    nan(nCycles,1);


peakTimeAbsError_min = ...
    nan(nCycles,1);


qWork_mol_kg = ...
    nan(nCycles,1);


qRemoved_mol_kg = ...
    nan(nCycles,1);


qResidual_mol_kg = ...
    nan(nCycles,1);


qClosure_mol_kg = ...
    nan(nCycles,1);


qRemovalRelativeError = ...
    nan(nCycles,1);


converged = ...
    false(nCycles,1);


%% Regional pressure metrics

earlyPressureRMSE_mmHg = ...
    nan(nCycles,1);


middlePressureRMSE_mmHg = ...
    nan(nCycles,1);


latePressureRMSE_mmHg = ...
    nan(nCycles,1);


%% ========================================================================
%  EXTRACT GLOBAL METRICS
% =========================================================================

for iCycle = 1:nCycles

    r = ...
        results{iCycle};


    converged(iCycle) = ...
        r.converged;


    temperatureRMSE_K(iCycle) = ...
        r.temperatureRMSE_K;


    temperatureMAE_K(iCycle) = ...
        r.temperatureMAE_K;


    temperatureBias_K(iCycle) = ...
        r.temperatureBias_K;


    pressureRMSE_mmHg(iCycle) = ...
        r.pressureRMSE_mmHg;


    pressureMAE_mmHg(iCycle) = ...
        r.pressureMAE_mmHg;


    pressureBias_mmHg(iCycle) = ...
        r.pressureBias_mmHg;


    lateLogPressureRMSE(iCycle) = ...
        r.lateLogPressureRMSE;


    peakExperimental_mmHg(iCycle) = ...
        r.pressurePeakExperimental_mmHg;


    peakModel_mmHg(iCycle) = ...
        r.pressurePeakModel_mmHg;


    peakPressureAbsError_mmHg(iCycle) = ...
        abs( ...
            r.pressurePeakModel_mmHg ...
            - r.pressurePeakExperimental_mmHg);


    peakTimeExperimental_min(iCycle) = ...
        r.pressurePeakTimeExperimental_s / ...
        60;


    peakTimeModel_min(iCycle) = ...
        r.pressurePeakTimeModel_s / ...
        60;


    peakTimeAbsError_min(iCycle) = ...
        abs( ...
            r.pressurePeakTimeModel_s ...
            - r.pressurePeakTimeExperimental_s ...
            ) / ...
        60;


    qWork_mol_kg(iCycle) = ...
        r.qWork_mol_kg;


    qRemoved_mol_kg(iCycle) = ...
        r.qRemoved_mol_kg;


    qResidual_mol_kg(iCycle) = ...
        r.qResidual_mol_kg;


    qClosure_mol_kg(iCycle) = ...
        r.closure_mol_kg;


    qRemovalRelativeError(iCycle) = ...
        abs( ...
            r.qRemoved_mol_kg ...
            - r.qWork_mol_kg ...
            ) / ...
        max(r.qWork_mol_kg,eps);

end


%% ========================================================================
%  REGIONAL PRESSURE ERROR
%
%  Region definitions:
%
%       Early : 0-10 min
%       Middle: 10-40 min
%       Late  : 40 min-end
%
%  These are diagnostic regions, not fitted windows.
% =========================================================================

for iCycle = 1:nCycles

    r = ...
        results{iCycle};


    sim = ...
        r.simulation;


    tModel_min = ...
        sim.t / ...
        60;


    PExpOnModelGrid = ...
        interp1( ...
            r.tExperiment_s / 60, ...
            r.pressureExperiment_mmHg, ...
            tModel_min, ...
            'linear', ...
            NaN);


    PModel = ...
        sim.pressure_mmHg;


    valid = ...
        isfinite(PExpOnModelGrid) & ...
        isfinite(PModel);


    earlyMask = ...
        valid & ...
        tModel_min >= 0 & ...
        tModel_min < 10;


    middleMask = ...
        valid & ...
        tModel_min >= 10 & ...
        tModel_min < 40;


    lateMask = ...
        valid & ...
        tModel_min >= 40;


    if any(earlyMask)

        earlyResidual = ...
            PModel(earlyMask) ...
            - PExpOnModelGrid(earlyMask);


        earlyPressureRMSE_mmHg(iCycle) = ...
            sqrt( ...
                mean( ...
                    earlyResidual.^2));

    end


    if any(middleMask)

        middleResidual = ...
            PModel(middleMask) ...
            - PExpOnModelGrid(middleMask);


        middlePressureRMSE_mmHg(iCycle) = ...
            sqrt( ...
                mean( ...
                    middleResidual.^2));

    end


    if any(lateMask)

        lateResidual = ...
            PModel(lateMask) ...
            - PExpOnModelGrid(lateMask);


        latePressureRMSE_mmHg(iCycle) = ...
            sqrt( ...
                mean( ...
                    lateResidual.^2));

    end

end


%% ========================================================================
%  PER-CYCLE VALIDATION TABLE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' HELD-OUT NOMINAL REGENERATION VALIDATION\n');
fprintf('============================================================\n\n');


fprintf( ...
    ['Cycle Conv  T-RMSE  T-Bias   P-RMSE  LogP-RMSE  ' ...
     'PeakExp  PeakModel  tExp  tModel  qWork  qRemoved  qResidual\n']);


fprintf( ...
    ['            K        K       mmHg                 ' ...
     'mmHg      mmHg      min    min    mol/kg  mol/kg    mol/kg\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '---------------------------------------------------------------\n']);


for iCycle = 1:nCycles

    fprintf( ...
        ['%3d    %d    %6.3f  %+7.3f   %7.3f   %8.4f   ' ...
         '%7.3f   %8.3f  %6.3f %7.3f  %6.4f   %7.4f   %8.4f\n'], ...
        validationCycleNumbers(iCycle), ...
        converged(iCycle), ...
        temperatureRMSE_K(iCycle), ...
        temperatureBias_K(iCycle), ...
        pressureRMSE_mmHg(iCycle), ...
        lateLogPressureRMSE(iCycle), ...
        peakExperimental_mmHg(iCycle), ...
        peakModel_mmHg(iCycle), ...
        peakTimeExperimental_min(iCycle), ...
        peakTimeModel_min(iCycle), ...
        qWork_mol_kg(iCycle), ...
        qRemoved_mol_kg(iCycle), ...
        qResidual_mol_kg(iCycle));

end


%% ========================================================================
%  REGIONAL PRESSURE TABLE
% =========================================================================

fprintf('\n');
fprintf('--- REGIONAL PRESSURE VALIDATION ---------------------------\n\n');


fprintf( ...
    'Cycle    Early RMSE     Middle RMSE     Late RMSE\n');


fprintf( ...
    '           0-10 min       10-40 min       40-80 min\n');


fprintf( ...
    '           [mmHg]          [mmHg]          [mmHg]\n');


fprintf( ...
    '--------------------------------------------------\n');


for iCycle = 1:nCycles

    fprintf( ...
        '%3d       %9.4f       %9.4f       %9.4f\n', ...
        validationCycleNumbers(iCycle), ...
        earlyPressureRMSE_mmHg(iCycle), ...
        middlePressureRMSE_mmHg(iCycle), ...
        latePressureRMSE_mmHg(iCycle));

end


%% ========================================================================
%  AGGREGATE HELD-OUT METRICS
% =========================================================================

fprintf('\n');
fprintf('--- HELD-OUT AGGREGATE METRICS -----------------------------\n');


fprintf( ...
    'Mean T-RMSE                     : %.6f K\n', ...
    mean(temperatureRMSE_K));


fprintf( ...
    'Mean T-MAE                      : %.6f K\n', ...
    mean(temperatureMAE_K));


fprintf( ...
    'Mean T-bias                     : %+.6f K\n', ...
    mean(temperatureBias_K));


fprintf( ...
    'Mean global P-RMSE              : %.6f mmHg\n', ...
    mean(pressureRMSE_mmHg));


fprintf( ...
    'Mean global P-MAE               : %.6f mmHg\n', ...
    mean(pressureMAE_mmHg));


fprintf( ...
    'Mean global P-bias              : %+.6f mmHg\n', ...
    mean(pressureBias_mmHg));


fprintf( ...
    'Mean late logP-RMSE             : %.6f\n', ...
    mean(lateLogPressureRMSE));


fprintf( ...
    'Mean early P-RMSE [0-10 min]    : %.6f mmHg\n', ...
    mean(earlyPressureRMSE_mmHg));


fprintf( ...
    'Mean middle P-RMSE [10-40 min]  : %.6f mmHg\n', ...
    mean(middlePressureRMSE_mmHg));


fprintf( ...
    'Mean late P-RMSE [40+ min]      : %.6f mmHg\n', ...
    mean(latePressureRMSE_mmHg));


fprintf( ...
    'Mean peak-pressure abs error    : %.6f mmHg\n', ...
    mean(peakPressureAbsError_mmHg));


fprintf( ...
    'Mean peak-time abs error        : %.6f min\n', ...
    mean(peakTimeAbsError_min));


fprintf( ...
    'Mean experimental qWork         : %.6f mol/kg\n', ...
    mean(qWork_mol_kg));


fprintf( ...
    'Mean modeled regenerated amount : %.6f mol/kg\n', ...
    mean(qRemoved_mol_kg));


fprintf( ...
    'Mean q removal relative error   : %.6f %%\n', ...
    100 * mean(qRemovalRelativeError));


fprintf( ...
    'Mean cyclic residual loading    : %.6f mol/kg\n', ...
    mean(qResidual_mol_kg));


fprintf( ...
    'Maximum |cyclic closure|        : %.8e mol/kg\n', ...
    max(abs(qClosure_mol_kg)));


%% ========================================================================
%  CALIBRATION-TO-VALIDATION COMPARISON
%
%  Phase 13H calibration metrics at the selected 0/70 point.
%
%  These are reference values only.
% =========================================================================

calibration_T_RMSE_K = ...
    1.268397;


calibration_P_RMSE_mmHg = ...
    33.408225;


calibration_logP_RMSE = ...
    1.87994291;


calibration_peakTimeError_min = ...
    27.783148;


calibration_peakPressureError_mmHg = ...
    30.118304;


fprintf('\n');
fprintf('--- CALIBRATION VS HELD-OUT VALIDATION ---------------------\n\n');


fprintf( ...
    ['Metric                         Calibration     ' ...
     'Held-out validation\n']);


fprintf( ...
    ['------------------------------------------------------' ...
     '----------------\n']);


fprintf( ...
    'Temperature RMSE [K]             %9.4f          %9.4f\n', ...
    calibration_T_RMSE_K, ...
    mean(temperatureRMSE_K));


fprintf( ...
    'Pressure RMSE [mmHg]             %9.4f          %9.4f\n', ...
    calibration_P_RMSE_mmHg, ...
    mean(pressureRMSE_mmHg));


fprintf( ...
    'Late logP RMSE                   %9.4f          %9.4f\n', ...
    calibration_logP_RMSE, ...
    mean(lateLogPressureRMSE));


fprintf( ...
    'Peak-time abs error [min]        %9.4f          %9.4f\n', ...
    calibration_peakTimeError_min, ...
    mean(peakTimeAbsError_min));


fprintf( ...
    'Peak-pressure abs error [mmHg]   %9.4f          %9.4f\n', ...
    calibration_peakPressureError_mmHg, ...
    mean(peakPressureAbsError_mmHg));


%% ========================================================================
%  REPEATABILITY / GENERALIZATION DIAGNOSTIC
% =========================================================================

pressureRMSE_CV = ...
    std(pressureRMSE_mmHg) / ...
    mean(pressureRMSE_mmHg);


temperatureRMSE_CV = ...
    std(temperatureRMSE_K) / ...
    mean(temperatureRMSE_K);


peakPressureError_CV = ...
    std(peakPressureAbsError_mmHg) / ...
    max(mean(peakPressureAbsError_mmHg),eps);


fprintf('\n');
fprintf('--- HELD-OUT REPEATABILITY --------------------------------\n');


fprintf( ...
    'T-RMSE coefficient of variation       : %.6f\n', ...
    temperatureRMSE_CV);


fprintf( ...
    'P-RMSE coefficient of variation       : %.6f\n', ...
    pressureRMSE_CV);


fprintf( ...
    'Peak-error coefficient of variation   : %.6f\n', ...
    peakPressureError_CV);


%% ========================================================================
%  NUMERICAL VALIDATION
% =========================================================================

assert( ...
    all(converged), ...
    'One or more held-out cyclic solutions did not converge.');


assert( ...
    all(isfinite(temperatureRMSE_K)), ...
    'Non-finite held-out thermal metric detected.');


assert( ...
    all(isfinite(pressureRMSE_mmHg)), ...
    'Non-finite held-out pressure metric detected.');


assert( ...
    max(abs(qClosure_mol_kg)) < 1e-3, ...
    'Held-out cyclic closure exceeds numerical tolerance.');


fprintf('\n');
fprintf( ...
    '[PASS] Held-out simulations converged with acceptable numerical closure.\n');


%% ========================================================================
%  STRUCTURAL VALIDATION INTERPRETATION
% =========================================================================

fprintf('\n');
fprintf('--- PHASE 13I VALIDATION INTERPRETATION --------------------\n');


meanHeldoutTRMSE = ...
    mean(temperatureRMSE_K);


meanHeldoutPRMSE = ...
    mean(pressureRMSE_mmHg);


meanHeldoutPeakTimeError = ...
    mean(peakTimeAbsError_min);


meanHeldoutPeakPressureError = ...
    mean(peakPressureAbsError_mmHg);


fprintf('\n');


if meanHeldoutTRMSE <= 3

    fprintf( ...
        ['THERMAL MODEL: Held-out thermal agreement remains strong. ' ...
         'The effective measured-duty thermal representation\n' ...
         'generalizes satisfactorily to Cycles 5-7.\n']);

else

    fprintf( ...
        ['THERMAL MODEL: Held-out thermal error exceeds the expected ' ...
         'range. Reassess thermal generalization.\n']);

end


fprintf('\n');


if ...
        meanHeldoutPRMSE > 10 || ...
        meanHeldoutPeakTimeError > 5 || ...
        meanHeldoutPeakPressureError > 5

    fprintf( ...
        ['PRESSURE / SORPTION MODEL: Held-out regeneration-pressure ' ...
         'agreement remains structurally inadequate.\n']);


    fprintf( ...
        ['This discrepancy was already identified during calibration ' ...
         'and structural diagnostics; it is not a holdout-only failure.\n']);


    fprintf( ...
        ['Therefore the pressure mismatch should be reported as model-form ' ...
         'discrepancy rather than corrected by further fitting to Cycles 5-7.\n']);

else

    fprintf( ...
        ['PRESSURE / SORPTION MODEL: Held-out pressure behavior lies ' ...
         'within the selected engineering validation range.\n']);

end


%% ========================================================================
%  FIGURES
% =========================================================================

for iCycle = 1:nCycles

    r = ...
        results{iCycle};


    sim = ...
        r.simulation;


    %% Temperature

    figure(2*iCycle - 1);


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
            'Phase 13I Held-Out Temperature - Cycle %d', ...
            validationCycleNumbers(iCycle)));


    legend( ...
        'Experiment', ...
        'Model', ...
        'Location', ...
        'best');


    grid on;


    %% Pressure

    figure(2*iCycle);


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
            'Phase 13I Held-Out Pressure - Cycle %d', ...
            validationCycleNumbers(iCycle)));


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
%  FINAL
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13I HELD-OUT NOMINAL VALIDATION EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'Validation cycles       : 5-7\n');


fprintf( ...
    'Parameter refitting     : NONE\n');


fprintf( ...
    'Explicit sorption heat  : OFF\n');


fprintf( ...
    ['Sorption reference pair: E_k = 0 kJ/mol, |dH| = 70 kJ/mol\n' ...
     '                         conditional / effective only\n']);


fprintf('\n');


fprintf( ...
    ['Phase 13I is a validation characterization, not another ' ...
     'calibration phase.\n']);


fprintf('============================================================\n\n');