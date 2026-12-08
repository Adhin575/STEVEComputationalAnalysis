%% STEVE DIGITAL TWIN
%  Phase 14A - Degraded Vacuum Fault Response
%
%  Purpose:
%
%  Introduce the degraded-vacuum fault:
%
%       S_eff = alpha_v * S_nom
%
%  while preserving the same nominal pre-regeneration sorbent state.
%
%  Critical rule:
%
%       NO fault-specific cyclic fixed-point solve.
%
%  Otherwise the initial loading could change with alpha_v and conceal
%  the actual loss of regeneration effectiveness.
%
%  Phase 14A is a fault-response / monotonicity diagnostic.
%
%  It is NOT yet experimental fault validation.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 14A - Degraded Vacuum Fault Response\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  SELECT NOMINAL DATA
% =========================================================================

fprintf('Using bundled nominal experimental baseline (automatic selection).\n');


filePath = STEVE_DigitalTwin.data.locateFaultStudyNominalCSV(fileparts(mfilename('fullpath')));
[~,fileName,ext] = fileparts(filePath);
fileName = [fileName ext];


%% ========================================================================
%  LOAD DATA
% =========================================================================

raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV(filePath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        filePath);


%% ========================================================================
%  REPRESENTATIVE DEVELOPMENT CYCLES
% =========================================================================

cycleNumbers = ...
    [2 3 4];


nCycles = ...
    numel(cycleNumbers);


cycles = ...
    cell(nCycles,1);


for iCycle = 1:nCycles

    cycles{iCycle} = ...
        STEVE_DigitalTwin.data.extractCycle( ...
            data, ...
            cycleNumbers(iCycle));

end


%% ========================================================================
%  NOMINAL PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% Phase 11 conditional adsorption parameters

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


%% Phase 13 calibration-selected conditional regeneration reference

p.model.kLDFActivationEnergy = ...
    0.0;


p.model.heatAdsorption = ...
    70000.0;


%% Frozen Phase 13A nominal pump speed

p.model.nominalPumpSpeed = ...
    1.02457554e-05;


p.fault.vacuumEffectivenessNominal = ...
    1.0;


%% Frozen Phase 13F thermal model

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
    'Explicit sorption heat    : OFF\n\n');


%% ========================================================================
%  STEP 1
%  DETERMINE NOMINAL PRE-REGENERATION LOADING
%
%  This is done ONCE at alpha_v = 1.
%
%  The resulting qBefore for each cycle is then held fixed for every
%  degraded-vacuum simulation.
% =========================================================================

nominalCyclicResults = ...
    cell(nCycles,1);


nominalInitialLoading = ...
    nan(nCycles,1);


fprintf('------------------------------------------------------------\n');
fprintf('Resolving nominal pre-regeneration states\n');
fprintf('------------------------------------------------------------\n');


for iCycle = 1:nCycles

    fprintf( ...
        'Nominal cyclic state: Cycle %d ...\n', ...
        cycleNumbers(iCycle));


    nominalCyclicResults{iCycle} = ...
        STEVE_DigitalTwin.analysis.regeneration.solveMeasuredDutyCyclicState( ...
            p, ...
            cycles{iCycle}, ...
            effectiveHeaterPower_W, ...
            includeExplicitSorptionHeat);


    rNom = ...
        nominalCyclicResults{iCycle};


    assert( ...
        rNom.converged, ...
        'Nominal cyclic-state solution failed to converge.');


    nominalInitialLoading(iCycle) = ...
        rNom.qResidual_mol_kg ...
        + rNom.qWork_mol_kg;

end


fprintf('\n');


for iCycle = 1:nCycles

    fprintf( ...
        ['Cycle %d nominal pre-regeneration loading: ' ...
         '%.6f mol/kg\n'], ...
        cycleNumbers(iCycle), ...
        nominalInitialLoading(iCycle));

end


fprintf('\n');


%% ========================================================================
%  DEGRADED VACUUM PROFILE
% =========================================================================

alphaCandidates = ...
    [ ...
    1.00
    0.80
    0.60
    0.40
    0.20
    0.10 ...
    ];


nAlpha = ...
    numel(alphaCandidates);


fprintf( ...
    'Vacuum effectiveness candidates alpha_v : %s\n', ...
    mat2str(alphaCandidates.'));


fprintf( ...
    'Total fixed-state fault simulations      : %d\n\n', ...
    nAlpha * nCycles);


%% ========================================================================
%  STORAGE
% =========================================================================

results = ...
    cell( ...
        nAlpha, ...
        nCycles);


meanQRemoved = ...
    nan(nAlpha,1);


meanRegenerationFraction = ...
    nan(nAlpha,1);


meanMinimumPressure = ...
    nan(nAlpha,1);


meanPostPumpPeak = ...
    nan(nAlpha,1);


meanPostPumpPeakTime = ...
    nan(nAlpha,1);


meanFinalPressure = ...
    nan(nAlpha,1);


meanLatePressure = ...
    nan(nAlpha,1);


meanSourcePeakTime = ...
    nan(nAlpha,1);


fractionReaching20mmHg = ...
    nan(nAlpha,1);


meanTimeTo20_s = ...
    nan(nAlpha,1);


%% ========================================================================
%  RUN FAULT GRID
% =========================================================================

fprintf('------------------------------------------------------------\n');
fprintf('Running degraded-vacuum sweep\n');
fprintf('------------------------------------------------------------\n');


for iAlpha = 1:nAlpha

    alphaV = ...
        alphaCandidates(iAlpha);


    fprintf( ...
        'Running alpha_v = %.2f ...\n', ...
        alphaV);


    for iCycle = 1:nCycles

        results{iAlpha,iCycle} = ...
            STEVE_DigitalTwin.analysis.regeneration.simulateFixedInitialLoadingVacuumFault( ...
                p, ...
                cycles{iCycle}, ...
                effectiveHeaterPower_W, ...
                nominalInitialLoading(iCycle), ...
                alphaV);

    end

end


%% ========================================================================
%  AGGREGATE
% =========================================================================

for iAlpha = 1:nAlpha

    r = ...
        reshape( ...
            results(iAlpha,:), ...
            [], ...
            1);


    meanQRemoved(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.qRemoved_mol_kg, ...
                r));


    meanRegenerationFraction(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.regenerationFraction, ...
                r));


    meanMinimumPressure(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.minimumPressure_mmHg, ...
                r));


    meanPostPumpPeak(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.postPumpPeak_mmHg, ...
                r));


    meanPostPumpPeakTime(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.postPumpPeakTime_min, ...
                r));


    meanFinalPressure(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.finalPressure_mmHg, ...
                r));


    meanLatePressure(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.meanLatePressure_mmHg, ...
                r));


    meanSourcePeakTime(iAlpha) = ...
        mean( ...
            cellfun( ...
                @(x) x.sourcePeakTime_min, ...
                r));


    reached20 = ...
        cellfun( ...
            @(x) x.reached20mmHg, ...
            r);


    fractionReaching20mmHg(iAlpha) = ...
        mean(reached20);


    t20 = ...
        cellfun( ...
            @(x) x.timeTo20mmHg_s, ...
            r);


    validT20 = ...
        isfinite(t20);


    if any(validT20)

        meanTimeTo20_s(iAlpha) = ...
            mean(t20(validT20));

    end

end


%% ========================================================================
%  RELATIVE FAULT METRICS
% =========================================================================

qRemovedNominal = ...
    meanQRemoved(1);


retainedRegenerationFraction = ...
    meanQRemoved / ...
    qRemovedNominal;


regenerationLossFraction = ...
    1 ...
    - retainedRegenerationFraction;


pressureAmplification = ...
    meanPostPumpPeak / ...
    meanPostPumpPeak(1);


latePressureAmplification = ...
    meanLatePressure / ...
    meanLatePressure(1);


%% ========================================================================
%  MAIN TABLE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 14A DEGRADED-VACUUM RESPONSE\n');
fprintf('============================================================\n\n');


fprintf( ...
    ['alpha_v  S_eff[L/min]  qRemoved  RetainedRegen  RegenLoss  ' ...
     'Pmin  Ppeak  tPeak  Pfinal  Plate  tSource  Reach20\n']);


fprintf( ...
    ['                       mol/kg        frac          frac      ' ...
     'mmHg   mmHg    min    mmHg    mmHg     min      frac\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '--------------------------------------------------------------\n']);


for iAlpha = 1:nAlpha

    S_L_min = ...
        alphaCandidates(iAlpha) * ...
        p.model.nominalPumpSpeed * ...
        1000 * ...
        60;


    fprintf( ...
        [' %5.2f      %7.4f      %7.4f      %7.4f       %7.4f   ' ...
         '%6.3f %7.3f %7.3f %7.3f %7.3f %7.3f   %6.3f\n'], ...
        alphaCandidates(iAlpha), ...
        S_L_min, ...
        meanQRemoved(iAlpha), ...
        retainedRegenerationFraction(iAlpha), ...
        regenerationLossFraction(iAlpha), ...
        meanMinimumPressure(iAlpha), ...
        meanPostPumpPeak(iAlpha), ...
        meanPostPumpPeakTime(iAlpha), ...
        meanFinalPressure(iAlpha), ...
        meanLatePressure(iAlpha), ...
        meanSourcePeakTime(iAlpha), ...
        fractionReaching20mmHg(iAlpha));

end


%% ========================================================================
%  TIME-TO-20 TABLE
% =========================================================================

fprintf('\n');
fprintf('--- VACUUM THRESHOLD RESPONSE ------------------------------\n\n');


fprintf( ...
    'alpha_v    Fraction reaching 20 mmHg    Mean time to 20 mmHg [s]\n');


fprintf( ...
    '--------------------------------------------------------------\n');


for iAlpha = 1:nAlpha

    fprintf( ...
        ' %5.2f              %6.3f                    ', ...
        alphaCandidates(iAlpha), ...
        fractionReaching20mmHg(iAlpha));


    if isfinite(meanTimeTo20_s(iAlpha))

        fprintf( ...
            '%9.3f\n', ...
            meanTimeTo20_s(iAlpha));

    else

        fprintf('NOT REACHED\n');

    end

end


%% ========================================================================
%  PER-CYCLE DETAIL
% =========================================================================

fprintf('\n');
fprintf('--- PER-CYCLE FAULT RESPONSE -------------------------------\n\n');


for iAlpha = 1:nAlpha

    fprintf( ...
        'alpha_v = %.2f\n', ...
        alphaCandidates(iAlpha));


    fprintf( ...
        ['Cycle   qBefore   qRemoved   Pmin    Ppeak    ' ...
         'tPeak    Pfinal   SourceTime\n']);


    fprintf( ...
        ['        mol/kg    mol/kg    mmHg     mmHg     ' ...
         'min      mmHg       min\n']);


    fprintf( ...
        ['-------------------------------------------------------------\n']);


    for iCycle = 1:nCycles

        r = ...
            results{iAlpha,iCycle};


        fprintf( ...
            ['%3d     %7.4f   %7.4f   %7.3f  %8.3f  ' ...
             '%7.3f  %8.3f   %8.3f\n'], ...
            cycleNumbers(iCycle), ...
            r.initialLoading_mol_kg, ...
            r.qRemoved_mol_kg, ...
            r.minimumPressure_mmHg, ...
            r.postPumpPeak_mmHg, ...
            r.postPumpPeakTime_min, ...
            r.finalPressure_mmHg, ...
            r.sourcePeakTime_min);

    end


    fprintf('\n');

end


%% ========================================================================
%  MONOTONICITY CHECKS
%
%  As alpha_v decreases, physically expected fault signatures are:
%
%       pressure increases
%       regeneration performance decreases
%
%  Small numerical deviations are tolerated.
% =========================================================================

alphaDescending = ...
    flipud(alphaCandidates);


qRemovedDescending = ...
    flipud(meanQRemoved);


peakPressureDescending = ...
    flipud(meanPostPumpPeak);


latePressureDescending = ...
    flipud(meanLatePressure);


%% As vacuum effectiveness improves:
%  qRemoved should not systematically decrease.
%  pressure should not systematically increase.

tolQ = ...
    1e-4;


tolP = ...
    0.1;


qMonotonic = ...
    all( ...
        diff(qRemovedDescending) ...
        >= -tolQ);


peakPressureMonotonic = ...
    all( ...
        diff(peakPressureDescending) ...
        <= tolP);


latePressureMonotonic = ...
    all( ...
        diff(latePressureDescending) ...
        <= tolP);


fprintf('--- FAULT PHYSICS CHECK ------------------------------------\n');


fprintf( ...
    'Regeneration improves with vacuum effectiveness : %d\n', ...
    qMonotonic);


fprintf( ...
    'Post-pump peak decreases with better vacuum     : %d\n', ...
    peakPressureMonotonic);


fprintf( ...
    'Late pressure decreases with better vacuum      : %d\n', ...
    latePressureMonotonic);


%% ========================================================================
%  FAULT SEVERITY SUMMARY
% =========================================================================

fprintf('\n');
fprintf('--- FAULT SEVERITY SUMMARY ---------------------------------\n');


for iAlpha = 2:nAlpha

    fprintf( ...
        ['alpha_v = %.2f : regeneration retained = %.2f%%, ' ...
         'post-pump pressure amplification = %.3fx, ' ...
         'late-pressure amplification = %.3fx\n'], ...
        alphaCandidates(iAlpha), ...
        100 * retainedRegenerationFraction(iAlpha), ...
        pressureAmplification(iAlpha), ...
        latePressureAmplification(iAlpha));

end


%% ========================================================================
%  FIGURE 1
% =========================================================================

figure(1);


plot( ...
    alphaCandidates, ...
    retainedRegenerationFraction, ...
    'o-', ...
    'LineWidth', ...
    1.5);


xlabel('Vacuum effectiveness, \alpha_v');

ylabel('Retained regeneration performance');


title( ...
    'Phase 14A - Regeneration Loss Under Degraded Vacuum');


grid on;


%% ========================================================================
%  FIGURE 2
% =========================================================================

figure(2);


plot( ...
    alphaCandidates, ...
    meanPostPumpPeak, ...
    'o-', ...
    'LineWidth', ...
    1.5);


xlabel('Vacuum effectiveness, \alpha_v');

ylabel('Post-pump pressure peak [mmHg]');


title( ...
    'Phase 14A - Pressure Response to Vacuum Degradation');


grid on;


%% ========================================================================
%  FIGURE 3
% =========================================================================

figure(3);


plot( ...
    alphaCandidates, ...
    meanLatePressure, ...
    'o-', ...
    'LineWidth', ...
    1.5);


xlabel('Vacuum effectiveness, \alpha_v');

ylabel('Mean pressure after 40 min [mmHg]');


title( ...
    'Phase 14A - Late Regeneration Pressure');


grid on;


%% ========================================================================
%  FIGURE 4
% =========================================================================

figure(4);


hold on;


for iAlpha = 1:nAlpha

    r = ...
        results{iAlpha,1};


    plot( ...
        r.t_s / 60, ...
        r.pressure_mmHg, ...
        'LineWidth', ...
        1.2, ...
        'DisplayName', ...
        sprintf( ...
            '\\alpha_v = %.2f', ...
            alphaCandidates(iAlpha)));

end


yline( ...
    20, ...
    '--', ...
    '20 mmHg');


xlabel('Desorption time [min]');

ylabel('Pressure [mmHg]');


title( ...
    'Phase 14A - Cycle 2 Degraded-Vacuum Pressure Response');


legend( ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FINAL
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 14A DEGRADED-VACUUM DIAGNOSTIC EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    ['Fault implementation: S_eff = alpha_v * S_nom\n']);


fprintf( ...
    ['Initial pre-regeneration loading held fixed at its nominal ' ...
     'cycle-specific value.\n']);


fprintf( ...
    ['No fault-specific cyclic fixed point was imposed.\n']);


fprintf( ...
    ['No vacuum-fault parameter was calibrated or frozen in this phase.\n']);


fprintf('============================================================\n\n');