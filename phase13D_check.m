%% STEVE DIGITAL TWIN
%  Phase 13D - Cyclic Equilibrium Consistency
%
%  Purpose:
%
%  Replace the diagnostic absolute initial loading assumption with a
%  cyclic fixed-point condition based on experimental working capacity.
%
%  Calibration cycles:
%
%       20220122.csv
%       Cycles 2, 3, 4
%
%  No continuous optimization occurs.
%
%  No heat-of-adsorption value is frozen in this phase.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13D - Cyclic Equilibrium Consistency\n');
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
%  CALIBRATION CYCLES
% =========================================================================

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


fprintf( ...
    'Cyclic-equilibrium calibration cycles: %s\n\n', ...
    mat2str(cycleNumbers));


%% ========================================================================
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  PHASE 11 CONDITIONAL ADSORPTION PARAMETERS
% =========================================================================

p.model.qSaturation = ...
    20.0;


p.model.langmuirBref = ...
    8.78915717e-03;


p.model.kLDF = ...
    1.53241493e-05;

% Shared capacity-informed Phase 11 adsorption reference (thermal/fault inputs unchanged).
p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);



p.model.langmuirTref = ...
    294.0;


p.model.kLDFTref = ...
    294.0;


%% ========================================================================
%  PHASE 13B DIAGNOSTIC KINETIC SETTING
% =========================================================================

p.model.kLDFActivationEnergy = ...
    40000;
% [J/mol]
%
% Diagnostic only.


%% ========================================================================
%  PROVISIONAL THERMAL MODEL
% =========================================================================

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


%% ========================================================================
%  FROZEN PHASE 13A VACUUM PARAMETER
% =========================================================================

p.model.nominalPumpSpeed = ...
    1.02457554e-05;


p.fault.vacuumEffectivenessNominal = ...
    1.0;


fprintf( ...
    'Frozen nominal pump speed : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'Frozen nominal pump speed : %.6f L/min\n', ...
    p.model.nominalPumpSpeed * 60 * 1000);


fprintf( ...
    'Diagnostic kinetic E_k    : %.3f kJ/mol\n\n', ...
    p.model.kLDFActivationEnergy / 1000);


%% ========================================================================
%  EQUILIBRIUM PROFILE
% =========================================================================

heat_kJ_mol = ...
    [ ...
    50
    52
    54
    56
    58
    60
    62
    64 ...
    ];


heat_J_mol = ...
    heat_kJ_mol * 1000;


fprintf( ...
    'Heat-of-adsorption profile [kJ/mol]: %s\n\n', ...
    mat2str(heat_kJ_mol.'));


%% ========================================================================
%  RUN PROFILE
% =========================================================================

fprintf('Running cyclic equilibrium profile...\n');
fprintf('This requires repeated regeneration simulations.\n\n');


profile = ...
    STEVE_DigitalTwin.analysis.regeneration.cyclicEquilibriumProfile( ...
        p, ...
        cycles, ...
        heat_J_mol);


%% ========================================================================
%  AGGREGATE RESULTS
% =========================================================================

fprintf('--- PHASE 13D AGGREGATE RESULTS ----------------------------\n\n');


fprintf( ...
    [' dH      Converged    qResidual    qBefore     qRemoved    ' ...
     'qWorkExp    Closure      LogP-RMSE    P-RMSE\n']);


fprintf( ...
    ['kJ/mol      all       mol/kg      mol/kg      mol/kg      ' ...
     'mol/kg      mol/kg                    mmHg\n']);


fprintf( ...
    ['-------------------------------------------------------------------' ...
     '------------------------------------\n']);


for k = 1:numel(heat_kJ_mol)

    fprintf( ...
        ['%5.1f       %d       %.6f     %.6f     %.6f     ' ...
         '%.6f    %.3e      %.6f      %.6f\n'], ...
        profile.heatAdsorption_kJ_mol(k), ...
        profile.allCyclesConverged(k), ...
        profile.meanResidualLoading(k), ...
        profile.meanPreRegenLoading(k), ...
        profile.meanRemoval(k), ...
        profile.meanExperimentalWorkingCapacity(k), ...
        profile.meanAbsClosureError(k), ...
        profile.meanLateLogPressureRMSE(k), ...
        profile.meanLatePressureRMSE_mmHg(k));

end


%% ========================================================================
%  PER-CYCLE CONSISTENCY
% =========================================================================

fprintf('\n');
fprintf('--- PER-CYCLE CYCLIC CONSISTENCY ---------------------------\n');


for iHeat = 1:numel(heat_kJ_mol)

    fprintf( ...
        '\nHeat magnitude = %.1f kJ/mol\n', ...
        heat_kJ_mol(iHeat));


    fprintf( ...
        ['Cycle    qResidual    qBefore      qRemoved      qWorkExp    ' ...
         'Closure       LogP-RMSE\n']);


    fprintf( ...
        ['--------------------------------------------------------------' ...
         '-----------------\n']);


    for iCycle = 1:numel(cycleNumbers)

        fprintf( ...
            ['%3d      %.6f     %.6f      %.6f      %.6f    ' ...
             '%+.3e      %.6f\n'], ...
            cycleNumbers(iCycle), ...
            profile.residualLoading(iHeat,iCycle), ...
            profile.preRegenLoading(iHeat,iCycle), ...
            profile.modelRemoval(iHeat,iCycle), ...
            profile.experimentalWorkingCapacity(iHeat,iCycle), ...
            profile.cyclicClosureError(iHeat,iCycle), ...
            profile.lateLogPressureRMSE(iHeat,iCycle));

    end

end


%% ========================================================================
%  LOWEST PRESSURE-ERROR TESTED POINT
% =========================================================================

validCandidate = ...
    profile.allCyclesConverged & ...
    isfinite(profile.meanLateLogPressureRMSE);


assert( ...
    any(validCandidate), ...
    'No cyclic equilibrium candidate converged on all calibration cycles.');


candidateObjective = ...
    profile.meanLateLogPressureRMSE;


candidateObjective(~validCandidate) = ...
    Inf;


[minimumObjective,bestIndex] = ...
    min(candidateObjective);


fprintf('\n');
fprintf('--- LOWEST PRESSURE-ERROR TESTED LOCATION ------------------\n');


fprintf( ...
    'Heat magnitude             : %.3f kJ/mol\n', ...
    profile.heatAdsorption_kJ_mol(bestIndex));


fprintf( ...
    'Mean residual loading      : %.6f mol/kg\n', ...
    profile.meanResidualLoading(bestIndex));


fprintf( ...
    'Mean pre-regeneration load : %.6f mol/kg\n', ...
    profile.meanPreRegenLoading(bestIndex));


fprintf( ...
    'Mean regenerated amount    : %.6f mol/kg\n', ...
    profile.meanRemoval(bestIndex));


fprintf( ...
    'Experimental working cap.  : %.6f mol/kg\n', ...
    profile.meanExperimentalWorkingCapacity(bestIndex));


fprintf( ...
    'Mean closure error         : %.8e mol/kg\n', ...
    profile.meanAbsClosureError(bestIndex));


fprintf( ...
    'Late log-pressure RMSE     : %.8f\n', ...
    minimumObjective);


fprintf( ...
    'Late conventional P RMSE   : %.6f mmHg\n', ...
    profile.meanLatePressureRMSE_mmHg(bestIndex));


%% ========================================================================
%  IDENTIFIABILITY
% =========================================================================

bestAtLowerBoundary = ...
    bestIndex == 1;


bestAtUpperBoundary = ...
    bestIndex == numel(heat_kJ_mol);


relativeIncrease = ...
    (candidateObjective - minimumObjective) ./ ...
    max(minimumObjective,eps);


nearMinimum = ...
    validCandidate & ...
    relativeIncrease <= 0.05;


nNear = ...
    sum(nearMinimum);


fprintf('\n');
fprintf('--- EQUILIBRIUM IDENTIFIABILITY DIAGNOSTIC ----------------\n');


fprintf( ...
    'Candidates within 5%% of minimum pressure error: %d of %d\n', ...
    nNear, ...
    numel(heat_kJ_mol));


if bestAtUpperBoundary

    fprintf( ...
        ['Interpretation: minimum occurs at the UPPER profile boundary.\n' ...
         'The high-temperature equilibrium parameter is not bracketed.\n']);


elseif bestAtLowerBoundary

    fprintf( ...
        ['Interpretation: minimum occurs at the LOWER profile boundary.\n' ...
         'The high-temperature equilibrium parameter is not bracketed.\n']);


elseif nNear >= 3

    fprintf( ...
        ['Interpretation: several equilibrium candidates provide ' ...
         'nearly equivalent pressure agreement.\n']);


    fprintf( ...
        'The effective heat parameter is weakly identifiable.\n');


else

    fprintf( ...
        ['Interpretation: the tested profile contains a relatively ' ...
         'localized interior minimum.\n']);

end


%% ========================================================================
%  BASIC CHECKS
% =========================================================================

assert( ...
    all(isfinite(profile.meanExperimentalWorkingCapacity)), ...
    'Experimental working capacity became non-finite.');


assert( ...
    all(profile.meanExperimentalWorkingCapacity > 0), ...
    'Experimental working capacity must be positive.');


fprintf('\n');
fprintf('[PASS] Phase 13D cyclic-equilibrium profile completed\n');


%% ========================================================================
%  FIGURE 1 - PRESSURE OBJECTIVE
% =========================================================================

figure(1);


plot( ...
    profile.heatAdsorption_kJ_mol, ...
    profile.meanLateLogPressureRMSE, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('Mean late log-pressure RMSE');


title( ...
    'Phase 13D - Late-Regeneration Pressure Error');


grid on;


%% ========================================================================
%  FIGURE 2 - RESIDUAL LOADING
% =========================================================================

figure(2);


plot( ...
    profile.heatAdsorption_kJ_mol, ...
    profile.meanResidualLoading, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('Cyclic residual loading [mol/kg]');


title( ...
    'Phase 13D - Cyclic Residual Sorbent Loading');


grid on;


%% ========================================================================
%  FIGURE 3 - PRE-REGENERATION LOADING
% =========================================================================

figure(3);


plot( ...
    profile.heatAdsorption_kJ_mol, ...
    profile.meanPreRegenLoading, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('Pre-regeneration loading [mol/kg]');


title( ...
    'Phase 13D - Cyclic Pre-Regeneration Loading');


grid on;


%% ========================================================================
%  FIGURES 4-6 - BEST TESTED PRESSURE HISTORY
% =========================================================================

for k = 1:numel(cycles)

    sim = ...
        profile.simulations{bestIndex,k};


    meas = ...
        profile.measuredPressure{bestIndex,k};


    figure(k + 3);


    semilogy( ...
        meas.time / 60, ...
        meas.pressure_mmHg, ...
        '.', ...
        'MarkerSize', ...
        6);


    hold on;


    semilogy( ...
        sim.t / 60, ...
        sim.pressure_mmHg, ...
        'LineWidth', ...
        1.5);


    xline( ...
        profile.lateWindowStart_s / 60, ...
        '--', ...
        'Late evaluation start');


    yline( ...
        20, ...
        '--', ...
        '20 mmHg');


    xlabel('Desorption time [min]');

    ylabel('Bed pressure [mmHg]');


    title( ...
        sprintf( ...
            ['Phase 13D - Cycle %d, ' ...
             '|dH| = %.1f kJ/mol'], ...
            cycleNumbers(k), ...
            profile.heatAdsorption_kJ_mol(bestIndex)));


    legend( ...
        'Experiment', ...
        'Dynamic model', ...
        'Late evaluation start', ...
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
fprintf(' PHASE 13D CYCLIC EQUILIBRIUM PROFILE EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'Lowest-pressure-error tested heat : %.3f kJ/mol\n', ...
    profile.heatAdsorption_kJ_mol(bestIndex));


fprintf( ...
    'Late log-pressure RMSE             : %.8f\n', ...
    minimumObjective);


fprintf( ...
    'Mean cyclic residual loading       : %.6f mol/kg\n', ...
    profile.meanResidualLoading(bestIndex));


fprintf( ...
    'Mean pre-regeneration loading      : %.6f mol/kg\n', ...
    profile.meanPreRegenLoading(bestIndex));


fprintf( ...
    'Mean experimental working capacity : %.6f mol/kg\n', ...
    profile.meanExperimentalWorkingCapacity(bestIndex));


fprintf( ...
    'Frozen Phase 13A pump speed        : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'No heat-of-adsorption value is frozen by Phase 13D.\n');


fprintf('============================================================\n\n');