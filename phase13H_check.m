%% STEVE DIGITAL TWIN
%  Phase 13H - Joint Sorption-Timing Identification Profile
%
%  Purpose:
%
%  Jointly profile:
%
%       E_k
%       |Delta H_ads|
%
%  using nominal regeneration calibration Cycles 2-4.
%
%  Frozen:
%
%       Phase 13A effective pump speed
%       Phase 13F effective thermal model
%       explicit sorption heat OFF
%
%  Conditional:
%
%       Phase 11 qS, bRef, kRef
%
%  This phase does NOT automatically freeze the lowest-objective point.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13H - Joint Sorption-Timing Profile\n');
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
%  CALIBRATION CYCLES ONLY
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
    'Phase 13H calibration cycles : %s\n\n', ...
    mat2str(cycleNumbers));


%% ========================================================================
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  PHASE 11 CONDITIONAL SORPTION PARAMETERS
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
    'Explicit sorption heat    : OFF\n\n');


%% ========================================================================
%  JOINT PROFILE GRID
% =========================================================================

Ek_kJ_mol = ...
    [ ...
     0
    10
    20
    30
    40 ...
    ];


heat_kJ_mol = ...
    [ ...
    45
    50
    55
    60
    65
    70 ...
    ];


Ek_J_mol = ...
    Ek_kJ_mol * 1000;


heat_J_mol = ...
    heat_kJ_mol * 1000;


fprintf( ...
    'E_k grid [kJ/mol] : %s\n', ...
    mat2str(Ek_kJ_mol.'));


fprintf( ...
    '|dH| grid [kJ/mol]: %s\n\n', ...
    mat2str(heat_kJ_mol.'));


fprintf( ...
    'Total parameter pairs : %d\n', ...
    numel(Ek_kJ_mol) * ...
    numel(heat_kJ_mol));


fprintf( ...
    'Total cycle solves    : %d\n\n', ...
    numel(Ek_kJ_mol) * ...
    numel(heat_kJ_mol) * ...
    numel(cycleNumbers));


%% ========================================================================
%  RUN JOINT PROFILE
% =========================================================================

fprintf('Running Phase 13H joint profile...\n');
fprintf('This phase may take several minutes.\n\n');


profile = ...
    STEVE_DigitalTwin.analysis.regeneration.jointSorptionTimingProfile( ...
        p, ...
        cycles, ...
        effectiveHeaterPower_W, ...
        Ek_J_mol, ...
        heat_J_mol);


%% ========================================================================
%  PRINT COMPLETE GRID
% =========================================================================

fprintf('\n');
fprintf('--- PHASE 13H COMPLETE GRID --------------------------------\n\n');


fprintf( ...
    [' E_k     |dH|     Conv    T-RMSE    LogP-RMSE    ' ...
     'P-RMSE     PeakTimeErr    PeakPErr     J\n']);


fprintf( ...
    ['kJ/mol  kJ/mol             K                     ' ...
     'mmHg          min          mmHg\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '------------------------------------------\n']);


for iEk = 1:numel(Ek_kJ_mol)

    for iHeat = 1:numel(heat_kJ_mol)

        fprintf( ...
            ['%5.1f    %5.1f      %d      %7.3f      %8.4f    ' ...
             '%8.3f       %8.3f     %8.3f    %8.4f\n'], ...
            Ek_kJ_mol(iEk), ...
            heat_kJ_mol(iHeat), ...
            profile.allCyclesConverged(iEk,iHeat), ...
            profile.meanTemperatureRMSE_K(iEk,iHeat), ...
            profile.meanLateLogPressureRMSE(iEk,iHeat), ...
            profile.meanPressureRMSE_mmHg(iEk,iHeat), ...
            profile.meanPeakTimeAbsError_min(iEk,iHeat), ...
            profile.meanPeakPressureAbsError_mmHg(iEk,iHeat), ...
            profile.compositeObjective(iEk,iHeat));

    end

end


%% ========================================================================
%  VALID CANDIDATES
% =========================================================================

assert( ...
    any(profile.validCandidate(:)), ...
    'No valid Phase 13H parameter combination exists.');


%% ========================================================================
%  LOWEST COMPOSITE OBJECTIVE
% =========================================================================

J = ...
    profile.compositeObjective;


[minimumComposite,linearBest] = ...
    min(J(:));


[bestEkIndex,bestHeatIndex] = ...
    ind2sub( ...
        size(J), ...
        linearBest);


fprintf('\n');
fprintf('--- LOWEST COMPOSITE-OBJECTIVE TESTED POINT ---------------\n');


fprintf( ...
    'E_k                         : %.3f kJ/mol\n', ...
    Ek_kJ_mol(bestEkIndex));


fprintf( ...
    '|Delta H_ads|               : %.3f kJ/mol\n', ...
    heat_kJ_mol(bestHeatIndex));


fprintf( ...
    'Composite objective         : %.8f\n', ...
    minimumComposite);


fprintf( ...
    'Mean temperature RMSE       : %.6f K\n', ...
    profile.meanTemperatureRMSE_K( ...
        bestEkIndex,bestHeatIndex));


fprintf( ...
    'Mean late logP RMSE         : %.8f\n', ...
    profile.meanLateLogPressureRMSE( ...
        bestEkIndex,bestHeatIndex));


fprintf( ...
    'Mean conventional P RMSE    : %.6f mmHg\n', ...
    profile.meanPressureRMSE_mmHg( ...
        bestEkIndex,bestHeatIndex));


fprintf( ...
    'Mean peak-time abs error    : %.6f min\n', ...
    profile.meanPeakTimeAbsError_min( ...
        bestEkIndex,bestHeatIndex));


fprintf( ...
    'Mean peak-pressure abs err. : %.6f mmHg\n', ...
    profile.meanPeakPressureAbsError_mmHg( ...
        bestEkIndex,bestHeatIndex));


fprintf( ...
    'Mean cyclic residual load   : %.6f mol/kg\n', ...
    profile.meanResidualLoading_mol_kg( ...
        bestEkIndex,bestHeatIndex));


fprintf( ...
    'Mean absolute closure       : %.8e mol/kg\n', ...
    profile.meanAbsClosure_mol_kg( ...
        bestEkIndex,bestHeatIndex));


%% ========================================================================
%  INDIVIDUAL METRIC MINIMA
% =========================================================================

fprintf('\n');
fprintf('--- INDIVIDUAL METRIC MINIMA ------------------------------\n');


%% Late log pressure

metric = ...
    profile.meanLateLogPressureRMSE;


metric(~profile.validCandidate) = ...
    Inf;


[valueLogP,indexLinear] = ...
    min(metric(:));


[iEkLogP,iHeatLogP] = ...
    ind2sub(size(metric),indexLinear);


fprintf( ...
    ['Lowest late logP RMSE       : E_k = %.1f, |dH| = %.1f, ' ...
     'value = %.6f\n'], ...
    Ek_kJ_mol(iEkLogP), ...
    heat_kJ_mol(iHeatLogP), ...
    valueLogP);


%% Conventional pressure

metric = ...
    profile.meanPressureRMSE_mmHg;


metric(~profile.validCandidate) = ...
    Inf;


[valueP,indexLinear] = ...
    min(metric(:));


[iEkP,iHeatP] = ...
    ind2sub(size(metric),indexLinear);


fprintf( ...
    ['Lowest conventional P RMSE  : E_k = %.1f, |dH| = %.1f, ' ...
     'value = %.6f mmHg\n'], ...
    Ek_kJ_mol(iEkP), ...
    heat_kJ_mol(iHeatP), ...
    valueP);


%% Peak timing

metric = ...
    profile.meanPeakTimeAbsError_min;


metric(~profile.validCandidate) = ...
    Inf;


[valueTime,indexLinear] = ...
    min(metric(:));


[iEkTime,iHeatTime] = ...
    ind2sub(size(metric),indexLinear);


fprintf( ...
    ['Lowest peak-time error      : E_k = %.1f, |dH| = %.1f, ' ...
     'value = %.6f min\n'], ...
    Ek_kJ_mol(iEkTime), ...
    heat_kJ_mol(iHeatTime), ...
    valueTime);


%% Peak magnitude

metric = ...
    profile.meanPeakPressureAbsError_mmHg;


metric(~profile.validCandidate) = ...
    Inf;


[valuePeak,indexLinear] = ...
    min(metric(:));


[iEkPeak,iHeatPeak] = ...
    ind2sub(size(metric),indexLinear);


fprintf( ...
    ['Lowest peak-pressure error  : E_k = %.1f, |dH| = %.1f, ' ...
     'value = %.6f mmHg\n'], ...
    Ek_kJ_mol(iEkPeak), ...
    heat_kJ_mol(iHeatPeak), ...
    valuePeak);


%% ========================================================================
%  IDENTIFIABILITY DIAGNOSTIC
% =========================================================================

relativeIncrease = ...
    ( ...
    profile.compositeObjective ...
    - minimumComposite ...
    ) ./ ...
    max(minimumComposite,eps);


within5Percent = ...
    profile.validCandidate & ...
    relativeIncrease <= 0.05;


within10Percent = ...
    profile.validCandidate & ...
    relativeIncrease <= 0.10;


nWithin5 = ...
    sum(within5Percent(:));


nWithin10 = ...
    sum(within10Percent(:));


bestAtEkBoundary = ...
    bestEkIndex == 1 || ...
    bestEkIndex == numel(Ek_kJ_mol);


bestAtHeatBoundary = ...
    bestHeatIndex == 1 || ...
    bestHeatIndex == numel(heat_kJ_mol);


fprintf('\n');
fprintf('--- IDENTIFIABILITY DIAGNOSTIC ----------------------------\n');


fprintf( ...
    'Candidates within 5%% of minimum  : %d of %d\n', ...
    nWithin5, ...
    numel(J));


fprintf( ...
    'Candidates within 10%% of minimum : %d of %d\n', ...
    nWithin10, ...
    numel(J));


fprintf( ...
    'Best point on E_k boundary        : %d\n', ...
    bestAtEkBoundary);


fprintf( ...
    'Best point on |dH| boundary       : %d\n', ...
    bestAtHeatBoundary);


if bestAtEkBoundary || ...
        bestAtHeatBoundary

    fprintf('\n');
    fprintf( ...
        ['WARNING: The lowest composite-objective point lies on a ' ...
         'profile boundary.\n']);


    fprintf( ...
        ['The corresponding sorption parameter is not fully ' ...
         'bracketed by this grid.\n']);

end


if nWithin5 >= 4

    fprintf('\n');
    fprintf( ...
        ['Several parameter combinations lie within 5%% of the minimum.\n' ...
         'The joint sorption parameters may be weakly identifiable.\n']);

end


if ...
        iEkLogP ~= iEkP || ...
        iHeatLogP ~= iHeatP || ...
        iEkTime ~= iEkPeak || ...
        iHeatTime ~= iHeatPeak

    fprintf('\n');
    fprintf( ...
        ['Different pressure metrics prefer different parameter ' ...
         'combinations.\n']);


    fprintf( ...
        ['This is evidence of parameter tradeoff and/or model-structure ' ...
         'limitations.\n']);

end


%% ========================================================================
%  BEST TESTED POINT - PER CYCLE
% =========================================================================

fprintf('\n');
fprintf('--- BEST TESTED POINT: PER-CYCLE DETAILS ------------------\n\n');


fprintf( ...
    ['Cycle    Conv    T-RMSE    LogP-RMSE    P-RMSE    ' ...
     'PeakExp    PeakModel    tExp    tModel    Closure\n']);


fprintf( ...
    ['                  K                     mmHg       ' ...
     'mmHg        mmHg       min      min      mol/kg\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '---------------------------------------------\n']);


for iCycle = 1:numel(cycleNumbers)

    r = ...
        profile.results{ ...
            bestEkIndex, ...
            bestHeatIndex, ...
            iCycle};


    fprintf( ...
        ['%3d       %d      %7.3f      %8.4f    %8.3f    ' ...
         '%8.3f    %9.3f    %7.3f   %7.3f   %+.3e\n'], ...
        cycleNumbers(iCycle), ...
        r.converged, ...
        r.temperatureRMSE_K, ...
        r.lateLogPressureRMSE, ...
        r.pressureRMSE_mmHg, ...
        r.pressurePeakExperimental_mmHg, ...
        r.pressurePeakModel_mmHg, ...
        r.pressurePeakTimeExperimental_s / 60, ...
        r.pressurePeakTimeModel_s / 60, ...
        r.closure_mol_kg);

end


%% ========================================================================
%  BASIC NUMERICAL CHECKS
% =========================================================================

assert( ...
    profile.allCyclesConverged( ...
        bestEkIndex,bestHeatIndex), ...
    'Best Phase 13H candidate did not converge on all cycles.');


assert( ...
    isfinite(minimumComposite), ...
    'Phase 13H minimum composite objective is not finite.');


fprintf('\n');
fprintf('[PASS] Phase 13H joint profile completed\n');


%% ========================================================================
%  FIGURE 1 - COMPOSITE OBJECTIVE
% =========================================================================

figure(1);


imagesc( ...
    heat_kJ_mol, ...
    Ek_kJ_mol, ...
    profile.compositeObjective);


axis xy;


colorbar;


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('E_k [kJ/mol]');


title( ...
    'Phase 13H - Composite Sorption-Timing Objective');


hold on;


plot( ...
    heat_kJ_mol(bestHeatIndex), ...
    Ek_kJ_mol(bestEkIndex), ...
    'kx', ...
    'MarkerSize', ...
    14, ...
    'LineWidth', ...
    2);


%% ========================================================================
%  FIGURE 2 - LATE LOG-PRESSURE RMSE
% =========================================================================

figure(2);


imagesc( ...
    heat_kJ_mol, ...
    Ek_kJ_mol, ...
    profile.meanLateLogPressureRMSE);


axis xy;


colorbar;


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('E_k [kJ/mol]');


title( ...
    'Phase 13H - Mean Late Log-Pressure RMSE');


%% ========================================================================
%  FIGURE 3 - PRESSURE RMSE
% =========================================================================

figure(3);


imagesc( ...
    heat_kJ_mol, ...
    Ek_kJ_mol, ...
    profile.meanPressureRMSE_mmHg);


axis xy;


colorbar;


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('E_k [kJ/mol]');


title( ...
    'Phase 13H - Mean Pressure RMSE [mmHg]');


%% ========================================================================
%  FIGURE 4 - PEAK TIME ERROR
% =========================================================================

figure(4);


imagesc( ...
    heat_kJ_mol, ...
    Ek_kJ_mol, ...
    profile.meanPeakTimeAbsError_min);


axis xy;


colorbar;


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('E_k [kJ/mol]');


title( ...
    'Phase 13H - Mean Pressure-Peak Timing Error [min]');


%% ========================================================================
%  FIGURE 5 - PEAK MAGNITUDE ERROR
% =========================================================================

figure(5);


imagesc( ...
    heat_kJ_mol, ...
    Ek_kJ_mol, ...
    profile.meanPeakPressureAbsError_mmHg);


axis xy;


colorbar;


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('E_k [kJ/mol]');


title( ...
    'Phase 13H - Mean Pressure-Peak Magnitude Error [mmHg]');


%% ========================================================================
%  FIGURES 6-8 - BEST CANDIDATE PRESSURE HISTORIES
% =========================================================================

for iCycle = 1:numel(cycleNumbers)

    r = ...
        profile.results{ ...
            bestEkIndex, ...
            bestHeatIndex, ...
            iCycle};


    sim = ...
        r.simulation;


    figure(5 + iCycle);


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
        'Exp peak');


    xline( ...
        r.pressurePeakTimeModel_s / 60, ...
        ':', ...
        'Model peak');


    xlabel('Desorption time [min]');

    ylabel('Bed pressure [mmHg]');


    title( ...
        sprintf( ...
            ['Phase 13H Best Tested Point - Cycle %d\n' ...
             'E_k = %.1f kJ/mol, |dH| = %.1f kJ/mol'], ...
            cycleNumbers(iCycle), ...
            Ek_kJ_mol(bestEkIndex), ...
            heat_kJ_mol(bestHeatIndex)));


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
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13H JOINT SORPTION-TIMING PROFILE EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'Lowest tested composite E_k       : %.3f kJ/mol\n', ...
    Ek_kJ_mol(bestEkIndex));


fprintf( ...
    'Lowest tested composite |dH|      : %.3f kJ/mol\n', ...
    heat_kJ_mol(bestHeatIndex));


fprintf( ...
    'Lowest composite objective        : %.8f\n', ...
    minimumComposite);


fprintf('\n');


fprintf( ...
    ['Do NOT freeze this pair automatically. Inspect the individual ' ...
     'metric minima,\nidentifiability diagnostics, boundary status, ' ...
     'and pressure histories first.\n']);


fprintf('============================================================\n\n');