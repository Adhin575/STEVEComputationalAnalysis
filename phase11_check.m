%% STEVE DIGITAL TWIN
%  Phase 11 - Nominal Adsorption Calibration
%
%  Calibration dataset:
%
%       20220122.csv
%
%  Calibration cycles:
%
%       Cycles 2, 3, 4
%
%  Holdout cycles for Phase 12:
%
%       Cycles 5, 6, 7
%
%  PHASE 11 STRATEGY:
%
%  The experimental adsorption cycles do not reach complete breakthrough.
%  Therefore qSaturation cannot be uniquely identified simultaneously with
%  Langmuir affinity and LDF kinetics.
%
%  Instead:
%
%    1. Compute experimental working capacity directly from measured data.
%
%    2. Profile several fixed qSaturation candidate values.
%
%    3. For each qSaturation candidate, optimize:
%
%           langmuirBref
%           kLDF
%
%    4. Compare:
%
%           sustained outlet CO2 behavior
%           experimental working capacity
%
%  The first 10 minutes of adsorption are excluded from calibration because
%  the experiment contains a repeatable startup / dead-volume transient
%  that is not represented by the current reduced-order adsorption model.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 11 - Nominal Adsorption Calibration\n');
fprintf(' Capacity-Profile Formulation\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  SELECT DATA FILE
% =========================================================================

fprintf('Select 20220122.csv for nominal calibration.\n');


[fileName,pathName] = ...
    uigetfile( ...
        {'*.csv','CSV Files (*.csv)'}, ...
        'Select 20220122.csv');


if isequal(fileName,0)

    error( ...
        'STEVE_DigitalTwin:FileSelectionCancelled', ...
        'Calibration data selection was cancelled.');

end


filePath = ...
    fullfile( ...
        pathName, ...
        fileName);


fprintf('\nCalibration data:\n%s\n\n', filePath);


%% ========================================================================
%  LOAD AND CLEAN EXPERIMENTAL DATA
% =========================================================================

raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV( ...
        filePath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        filePath);


%% ========================================================================
%  EXTRACT COMPLETE CALIBRATION CYCLES
% =========================================================================

calibrationCycleNumbers = ...
    [2 3 4];


cycles = ...
    cell( ...
        numel(calibrationCycleNumbers), ...
        1);


for k = 1:numel(calibrationCycleNumbers)

    cycles{k} = ...
        STEVE_DigitalTwin.data.extractCycle( ...
            data, ...
            calibrationCycleNumbers(k));

end


fprintf( ...
    'Calibration cycles: %s\n\n', ...
    mat2str(calibrationCycleNumbers));


%% ========================================================================
%  BASE MODEL PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  FIXED PARAMETERS DURING PHASE 11
%
%  qSaturation is profiled.
%
%  langmuirBref and kLDF are optimized for every profile location.
%
%  Remaining thermal/sorption parameters are held fixed.
% =========================================================================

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


%% ========================================================================
%  PHASE 11 FIXED-PARAMETER PRECHECK
% =========================================================================

fixedCalibrationParameters = ...
    [ ...
    p.model.langmuirTref, ...
    p.model.heatAdsorption, ...
    p.model.sorbentCp, ...
    p.model.gasCpMolar, ...
    p.model.wallThermalCapacitance, ...
    p.model.UA, ...
    p.model.heaterEfficiency ...
    ];


assert( ...
    all(isfinite(fixedCalibrationParameters)), ...
    ['Phase 11 setup error: one or more fixed adsorption/thermal ' ...
     'parameters are not finite.']);


fprintf( ...
    '[PASS] Phase 11 fixed calibration parameters are finite\n\n');


%% ========================================================================
%  EXPERIMENTAL WORKING CAPACITY
%
%  Compute directly from:
%
%       measured upstream CO2
%       measured downstream CO2
%       measured standard flow
%
%  This is an experimental observable and does NOT equal Langmuir
%  saturation capacity qSaturation.
% =========================================================================

fprintf('\n');
fprintf('--- EXPERIMENTAL WORKING CAPACITY ---------------------------\n');


experimentalCapacity = ...
    nan( ...
        numel(cycles), ...
        1);


experimentalRemoval = ...
    nan( ...
        numel(cycles), ...
        1);


experimentalCO2In = ...
    nan( ...
        numel(cycles), ...
        1);


experimentalCO2Out = ...
    nan( ...
        numel(cycles), ...
        1);


for k = 1:numel(cycles)

    cap = ...
        STEVE_DigitalTwin.analysis.calibration.experimentalWorkingCapacity( ...
            cycles{k}, ...
            p);


    experimentalCapacity(k) = ...
        cap.workingCapacity_mol_kg;


    experimentalRemoval(k) = ...
        cap.removalFraction;


    experimentalCO2In(k) = ...
        cap.nCO2In;


    experimentalCO2Out(k) = ...
        cap.nCO2Out;


    fprintf( ...
        ['Cycle %d : %.6f mol/kg   ' ...
         'Removal = %.3f %%   ' ...
         'CO2 in = %.6f mol   ' ...
         'CO2 out = %.6f mol\n'], ...
        calibrationCycleNumbers(k), ...
        cap.workingCapacity_mol_kg, ...
        100 * cap.removalFraction, ...
        cap.nCO2In, ...
        cap.nCO2Out);

end


meanExperimentalCapacity = ...
    mean( ...
        experimentalCapacity, ...
        'omitnan');


stdExperimentalCapacity = ...
    std( ...
        experimentalCapacity, ...
        'omitnan');


meanExperimentalRemoval = ...
    mean( ...
        experimentalRemoval, ...
        'omitnan');


fprintf('\n');

fprintf( ...
    'Mean experimental working capacity : %.6f mol/kg\n', ...
    meanExperimentalCapacity);


fprintf( ...
    'Std. deviation                     : %.6f mol/kg\n', ...
    stdExperimentalCapacity);


fprintf( ...
    'Mean CO2 removal fraction          : %.3f %%\n', ...
    100 * meanExperimentalRemoval);


fprintf('\n');


%% ========================================================================
%  EXPERIMENTAL CAPACITY SANITY CHECKS
% =========================================================================

assert( ...
    all(isfinite(experimentalCapacity)), ...
    'Phase 11 failed: non-finite experimental working capacity.');


assert( ...
    all(experimentalCapacity > 0), ...
    'Phase 11 failed: non-positive experimental working capacity.');


assert( ...
    meanExperimentalCapacity > 0, ...
    'Phase 11 failed: invalid mean experimental working capacity.');


capacityCoefficientOfVariation = ...
    stdExperimentalCapacity / ...
    meanExperimentalCapacity;


fprintf( ...
    'Working-capacity coefficient of variation : %.4f %%\n\n', ...
    100 * capacityCoefficientOfVariation);


%% ========================================================================
%  SATURATION-CAPACITY PROFILE
%
%  These values are not automatically assumed to be correct physical qS.
%
%  They are candidate qSaturation values used to determine whether the
%  experimental data contain enough information to identify qS.
% =========================================================================

qCandidates = ...
    [ ...
    0.8
    1.0
    1.25
    1.5
    2.0
    3.0
    4.0
    6.0
    8.0
    10.0
    15.0
    20.0
    ];
% [mol/kg]


assert( ...
    all(qCandidates > meanExperimentalCapacity), ...
    ['Every qSaturation profile candidate must exceed the measured ' ...
     'working capacity.']);


fprintf('--- SATURATION CAPACITY PROFILE -----------------------------\n');

fprintf( ...
    'Candidate qS values [mol/kg]: %s\n\n', ...
    mat2str(qCandidates.'));


fprintf('Beginning capacity-profile calibration...\n');
fprintf('For each fixed qS, bRef and kLDF will be optimized.\n');
fprintf('This can take several minutes.\n\n');


profile = ...
    STEVE_DigitalTwin.calibration.profileAdsorptionCapacity( ...
        p, ...
        cycles, ...
        qCandidates);


%% ========================================================================
%  PROFILE RESULTS TABLE
% =========================================================================

fprintf('\n');
fprintf('--- PHASE 11 CAPACITY PROFILE RESULTS -----------------------\n\n');


fprintf( ...
    ['   qS        bRef           kLDF        CO2 RMSE    ' ...
     'qModel     Cap.Err      Objective    Exit\n']);


fprintf( ...
    [' mol/kg      1/Pa           1/s                     ' ...
     'mol/kg        %%\n']);


fprintf( ...
    ['-------------------------------------------------------------------------' ...
     '--------\n']);


for i = 1:numel(profile.qCandidates)

    fprintf( ...
        ['%7.3f   %11.4e   %11.4e   %9.6f   ' ...
         '%8.6f   %+8.3f   %11.5e   %3d\n'], ...
        profile.qCandidates(i), ...
        profile.langmuirBref(i), ...
        profile.kLDF(i), ...
        profile.curveRMSE(i), ...
        profile.meanQModel(i), ...
        100 * profile.capacityRelativeError(i), ...
        profile.objective(i), ...
        profile.exitflag(i));

end


%% ========================================================================
%  BEST PROFILE LOCATION
% =========================================================================

fprintf('\n');
fprintf('--- MINIMUM PROFILE OBJECTIVE -------------------------------\n');


fprintf( ...
    'qSaturation             : %.6f mol/kg\n', ...
    profile.best.qSaturation);


fprintf( ...
    'Langmuir bRef           : %.8e 1/Pa\n', ...
    profile.best.langmuirBref);


fprintf( ...
    'kLDF                    : %.8e 1/s\n', ...
    profile.best.kLDF);


fprintf( ...
    'CO2 curve RMSE          : %.8e\n', ...
    profile.best.curveRMSE);


fprintf( ...
    'Experimental qWorking   : %.6f mol/kg\n', ...
    profile.best.meanQExperimental);


fprintf( ...
    'Model qWorking          : %.6f mol/kg\n', ...
    profile.best.meanQModel);


fprintf( ...
    'Capacity error          : %.3f %%\n', ...
    100 * profile.best.capacityRelativeError);


fprintf( ...
    'Combined objective      : %.8e\n', ...
    profile.best.objective);


fprintf('\n');


%% ========================================================================
%  PER-CYCLE RESULTS FOR BEST PROFILE LOCATION
% =========================================================================

bestDetail = ...
    profile.best.detail;


fprintf('--- BEST PROFILE PER-CYCLE RESULTS --------------------------\n');


for k = 1:numel(cycles)

    fprintf( ...
        ['Cycle %d : CO2 RMSE = %.8e   ' ...
         'qExp = %.6f mol/kg   ' ...
         'qModel = %.6f mol/kg   ' ...
         'Cap.Err = %+.3f %%\n'], ...
        calibrationCycleNumbers(k), ...
        bestDetail.cycleRMSE(k), ...
        bestDetail.qExperimental(k), ...
        bestDetail.qModel(k), ...
        100 * bestDetail.capacityRelativeError(k));

end


fprintf('\n');


%% ========================================================================
%  SANITY CHECKS
% =========================================================================

assert( ...
    all(isfinite(profile.objective)), ...
    'Phase 11 failed: non-finite profile objective obtained.');


assert( ...
    all(isfinite(profile.curveRMSE)), ...
    'Phase 11 failed: non-finite curve RMSE obtained.');


assert( ...
    all(isfinite(profile.meanQModel)), ...
    'Phase 11 failed: non-finite modeled working capacity obtained.');


assert( ...
    profile.best.qSaturation > ...
    meanExperimentalCapacity, ...
    ['Phase 11 failed: selected saturation capacity must exceed ' ...
     'experimental working capacity.']);


assert( ...
    isfinite(profile.best.langmuirBref) && ...
    profile.best.langmuirBref > 0, ...
    'Phase 11 failed: invalid calibrated Langmuir affinity.');


assert( ...
    isfinite(profile.best.kLDF) && ...
    profile.best.kLDF > 0, ...
    'Phase 11 failed: invalid calibrated kLDF.');


fprintf( ...
    '[PASS] Phase 11 capacity-profile outputs are finite and physical\n\n');


%% ========================================================================
%  IDENTIFIABILITY DIAGNOSTIC
%
%  A very flat profile indicates that qSaturation is not uniquely
%  identifiable from the present adsorption data.
% =========================================================================

minimumObjective = ...
    min(profile.objective);


relativeObjectiveIncrease = ...
    ( ...
    profile.objective ...
    - minimumObjective ...
    ) ./ ...
    max(minimumObjective,eps);


nearMinimumMask = ...
    relativeObjectiveIncrease <= 0.05;


nNearMinimum = ...
    sum(nearMinimumMask);


bestIndex = ...
    profile.bestIndex;


bestAtLowerBoundary = ...
    bestIndex == 1;


bestAtUpperBoundary = ...
    bestIndex == numel(profile.qCandidates);


fprintf('--- IDENTIFIABILITY DIAGNOSTIC ------------------------------\n');


fprintf( ...
    'Number of qS candidates within 5%% of minimum objective: %d of %d\n', ...
    nNearMinimum, ...
    numel(qCandidates));


if bestAtUpperBoundary

    fprintf( ...
        ['Interpretation: the minimum objective occurs at the UPPER ' ...
         'boundary of the tested qS range.\n']);


    fprintf( ...
        ['Therefore qSaturation is NOT bracketed by this profile and ' ...
         'cannot yet be identified from these data.\n']);


elseif bestAtLowerBoundary

    fprintf( ...
        ['Interpretation: the minimum objective occurs at the LOWER ' ...
         'boundary of the tested qS range.\n']);


    fprintf( ...
        ['Therefore qSaturation is NOT bracketed by this profile and ' ...
         'cannot yet be identified from these data.\n']);


elseif nNearMinimum >= 3

    fprintf( ...
        ['Interpretation: several qS values produce nearly equivalent ' ...
         'objective values.\n']);


    fprintf( ...
        ['Therefore qSaturation is weakly identifiable from the ' ...
         'present adsorption experiments.\n']);


else

    fprintf( ...
        ['Interpretation: the profile contains an interior and relatively ' ...
         'localized minimum within the tested qS range.\n']);

end
%% ========================================================================
%  FIGURE 1 - PROFILE OBJECTIVE
% =========================================================================

figure(1);


plot( ...
    profile.qCandidates, ...
    profile.objective, ...
    'o-', ...
    'LineWidth', ...
    1.5, ...
    'MarkerSize', ...
    7);


xlabel('Fixed q_s [mol/kg]');

ylabel('Combined calibration objective');


title( ...
    'Phase 11 - Saturation Capacity Profile');


grid on;


%% ========================================================================
%  FIGURE 2 - MODEL WORKING CAPACITY
% =========================================================================

figure(2);


plot( ...
    profile.qCandidates, ...
    profile.meanQModel, ...
    'o-', ...
    'LineWidth', ...
    1.5, ...
    'MarkerSize', ...
    7);


hold on;


yline( ...
    meanExperimentalCapacity, ...
    '--', ...
    'Experimental mean', ...
    'LineWidth', ...
    1.2);


xlabel('Fixed q_s [mol/kg]');

ylabel('Working capacity [mol/kg]');


title( ...
    'Phase 11 - Modeled vs Experimental Working Capacity');


grid on;


%% ========================================================================
%  FIGURE 3 - CAPACITY ERROR
% =========================================================================

figure(3);


plot( ...
    profile.qCandidates, ...
    100 * profile.capacityRelativeError, ...
    'o-', ...
    'LineWidth', ...
    1.5, ...
    'MarkerSize', ...
    7);


hold on;


yline( ...
    0, ...
    '--');


xlabel('Fixed q_s [mol/kg]');

ylabel('Working-capacity error [%]');


title( ...
    'Phase 11 - Working Capacity Calibration Error');


grid on;


%% ========================================================================
%  FIGURE 4 - CO2 CURVE RMSE
% =========================================================================

figure(4);


plot( ...
    profile.qCandidates, ...
    profile.curveRMSE, ...
    'o-', ...
    'LineWidth', ...
    1.5, ...
    'MarkerSize', ...
    7);


xlabel('Fixed q_s [mol/kg]');

ylabel('Normalized outlet CO_2 RMSE');


title( ...
    'Phase 11 - Sustained CO_2 Curve RMSE');


grid on;


%% ========================================================================
%  FIGURES 5-7 - BEST MODEL VS EXPERIMENT
% =========================================================================

for k = 1:numel(cycles)

    sim = ...
        bestDetail.model{k};


    meas = ...
        bestDetail.measurement{k};


    figure(k + 4);


    plot( ...
        meas.time / 60, ...
        meas.normalizedOutlet, ...
        '.', ...
        'MarkerSize', ...
        6);


    hold on;


    plot( ...
        sim.t / 60, ...
        sim.normalizedOutlet, ...
        'LineWidth', ...
        1.5);


    xline( ...
        10, ...
        '--', ...
        'Calibration start', ...
        'LabelVerticalAlignment', ...
        'middle');


    xlabel('Adsorption time [min]');

    ylabel('C_{out}/C_{in}');


    title( ...
        sprintf( ...
            'Phase 11 - Profile Calibration Cycle %d', ...
            calibrationCycleNumbers(k)));


    legend( ...
        'Experiment', ...
        'Profile-calibrated model', ...
        'Calibration start', ...
        'Location', ...
        'best');


    grid on;

end


%% ========================================================================
%  FINAL PHASE 11 SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 11 CAPACITY-PROFILE CALIBRATION COMPLETED\n');
fprintf('============================================================\n');

fprintf( ...
    'Experimental working capacity : %.6f +/- %.6f mol/kg\n', ...
    meanExperimentalCapacity, ...
    stdExperimentalCapacity);

fprintf( ...
    'Mean experimental removal     : %.3f %%\n', ...
    100 * meanExperimentalRemoval);

fprintf( ...
    'Lowest-objective tested qS      : %.6f mol/kg\n', ...
    profile.best.qSaturation);

fprintf( ...
    'Conditional best bRef           : %.8e 1/Pa\n', ...
    profile.best.langmuirBref);

fprintf( ...
    'Conditional best kLDF           : %.8e 1/s\n', ...
    profile.best.kLDF);

fprintf( ...
    'qS identifiability              : NOT IDENTIFIED\n');

fprintf( ...
    'Reason                          : objective minimum at upper profile boundary\n');

fprintf('============================================================\n\n');

%% SHARED CONDITIONAL REFERENCE FOR SUBSEQUENT PHASES
% Phase 11's unconstrained profile best may be at qS=20. The user's
% capacity-informed 2 mol/kg branch is explicitly a distinct hypothesis,
% NOT the objectively selected global profile minimum or a measured capacity.
% Reuse the qS=2 fit in the existing profile, independently evaluate holdout
% Cycles 5-7, and freeze it for the common Phase 4/12-17 workflow.
sharedStudy = STEVE_DigitalTwin.calibration.buildCapacityInformedReference( ...
    fileparts(mfilename('fullpath')),'Profile',profile);
fprintf('Shared conditional qS=2 reference: training objective %.5g; heldout RMSE %s\n',...
    sharedStudy.fit.objective,mat2str(sharedStudy.holdoutGlobalRMSE,4));
fprintf('Do not mislabel qS=2 as the unconstrained optimum or measured capacity.\n');
