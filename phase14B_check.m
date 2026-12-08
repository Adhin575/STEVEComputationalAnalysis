%% STEVE DIGITAL TWIN
%  Phase 14B - Degraded Vacuum Severity Characterization
%
%  Purpose:
%
%  Phase 14A verified the fault mechanism:
%
%       S_eff = alpha_v * S_nom
%
%  and demonstrated physically correct monotonic behavior.
%
%  Phase 14B now characterizes:
%
%       1. sensitivity of candidate fault indicators
%       2. near-nominal / incipient fault behavior
%       3. severity progression
%       4. diagnostic ranking of observable signatures
%
%  IMPORTANT:
%
%  This is NOT experimental fault calibration.
%
%  No particular alpha_v is identified as the real STEVE fault severity.
%
%  Initial pre-regeneration loading is fixed at the nominal cyclic
%  state for each cycle, exactly as in Phase 14A.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 14B - Vacuum Fault Severity Characterization\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  SELECT DATA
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
%  DEVELOPMENT CYCLES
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
%  PARAMETERS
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


%% Phase 13 conditional regeneration reference

p.model.kLDFActivationEnergy = ...
    0.0;


p.model.heatAdsorption = ...
    70000.0;


%% Frozen Phase 13A pump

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
    'Nominal pump speed        : %.6f L/min\n', ...
    p.model.nominalPumpSpeed * 1000 * 60);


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
%  NOMINAL PRE-REGENERATION STATES
%
%  Resolve each nominal cyclic state ONCE.
%
%  These pre-regeneration loadings are then held fixed across the
%  complete fault sweep.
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
        'Nominal cyclic solution did not converge.');


    nominalInitialLoading(iCycle) = ...
        rNom.qResidual_mol_kg ...
        + rNom.qWork_mol_kg;

end


fprintf('\n');


for iCycle = 1:nCycles

    fprintf( ...
        'Cycle %d nominal qBefore : %.6f mol/kg\n', ...
        cycleNumbers(iCycle), ...
        nominalInitialLoading(iCycle));

end


%% ========================================================================
%  DENSE FAULT-SEVERITY GRID
% =========================================================================

alphaCandidates = ...
    [ ...
    1.00
    0.95
    0.90
    0.80
    0.70
    0.60
    0.50
    0.40
    0.30
    0.20
    0.10 ...
    ];


nAlpha = ...
    numel(alphaCandidates);


fprintf('\n');


fprintf( ...
    'Vacuum effectiveness profile : %s\n', ...
    mat2str(alphaCandidates.'));


fprintf( ...
    'Total fixed-state simulations: %d\n\n', ...
    nAlpha * nCycles);


%% ========================================================================
%  STORAGE
% =========================================================================

results = ...
    cell(nAlpha,nCycles);


qRemoved = ...
    nan(nAlpha,nCycles);


regenerationFraction = ...
    nan(nAlpha,nCycles);


minimumPressure = ...
    nan(nAlpha,nCycles);


postPumpPeak = ...
    nan(nAlpha,nCycles);


postPumpPeakTime = ...
    nan(nAlpha,nCycles);


latePressure = ...
    nan(nAlpha,nCycles);


finalPressure = ...
    nan(nAlpha,nCycles);


sourcePeakTime = ...
    nan(nAlpha,nCycles);


timeTo20_s = ...
    nan(nAlpha,nCycles);


reached20 = ...
    false(nAlpha,nCycles);


%% ========================================================================
%  RUN FAULT PROFILE
% =========================================================================

fprintf('------------------------------------------------------------\n');
fprintf('Running Phase 14B severity sweep\n');
fprintf('------------------------------------------------------------\n');


for iAlpha = 1:nAlpha

    alphaV = ...
        alphaCandidates(iAlpha);


    fprintf( ...
        'Running alpha_v = %.2f ...\n', ...
        alphaV);


    for iCycle = 1:nCycles

        r = ...
            STEVE_DigitalTwin.analysis.regeneration.simulateFixedInitialLoadingVacuumFault( ...
                p, ...
                cycles{iCycle}, ...
                effectiveHeaterPower_W, ...
                nominalInitialLoading(iCycle), ...
                alphaV);


        results{iAlpha,iCycle} = ...
            r;


        qRemoved(iAlpha,iCycle) = ...
            r.qRemoved_mol_kg;


        regenerationFraction(iAlpha,iCycle) = ...
            r.regenerationFraction;


        minimumPressure(iAlpha,iCycle) = ...
            r.minimumPressure_mmHg;


        postPumpPeak(iAlpha,iCycle) = ...
            r.postPumpPeak_mmHg;


        postPumpPeakTime(iAlpha,iCycle) = ...
            r.postPumpPeakTime_min;


        latePressure(iAlpha,iCycle) = ...
            r.meanLatePressure_mmHg;


        finalPressure(iAlpha,iCycle) = ...
            r.finalPressure_mmHg;


        sourcePeakTime(iAlpha,iCycle) = ...
            r.sourcePeakTime_min;


        timeTo20_s(iAlpha,iCycle) = ...
            r.timeTo20mmHg_s;


        reached20(iAlpha,iCycle) = ...
            r.reached20mmHg;

    end

end


%% ========================================================================
%  AGGREGATE MEANS
% =========================================================================

meanQRemoved = ...
    mean(qRemoved,2);


meanMinimumPressure = ...
    mean(minimumPressure,2);


meanPostPumpPeak = ...
    mean(postPumpPeak,2);


meanPostPumpPeakTime = ...
    mean(postPumpPeakTime,2);


meanLatePressure = ...
    mean(latePressure,2);


meanFinalPressure = ...
    mean(finalPressure,2);


meanSourcePeakTime = ...
    mean(sourcePeakTime,2);


meanTimeTo20_s = ...
    nan(nAlpha,1);


fractionReaching20 = ...
    mean(reached20,2);


for iAlpha = 1:nAlpha

    validTime = ...
        isfinite(timeTo20_s(iAlpha,:));


    if any(validTime)

        meanTimeTo20_s(iAlpha) = ...
            mean( ...
                timeTo20_s(iAlpha,validTime));

    end

end


%% ========================================================================
%  NOMINAL REFERENCE VALUES
% =========================================================================

nominalQRemoved = ...
    meanQRemoved(1);


nominalMinimumPressure = ...
    meanMinimumPressure(1);


nominalPostPumpPeak = ...
    meanPostPumpPeak(1);


nominalLatePressure = ...
    meanLatePressure(1);


nominalFinalPressure = ...
    meanFinalPressure(1);


nominalSourcePeakTime = ...
    meanSourcePeakTime(1);


nominalTimeTo20_s = ...
    meanTimeTo20_s(1);


%% ========================================================================
%  NORMALIZED FAULT SIGNATURES
% =========================================================================

retainedRegeneration = ...
    meanQRemoved / ...
    nominalQRemoved;


regenerationLoss = ...
    1 ...
    - retainedRegeneration;


minimumPressureRatio = ...
    meanMinimumPressure / ...
    nominalMinimumPressure;


peakPressureRatio = ...
    meanPostPumpPeak / ...
    nominalPostPumpPeak;


latePressureRatio = ...
    meanLatePressure / ...
    nominalLatePressure;


finalPressureRatio = ...
    meanFinalPressure / ...
    nominalFinalPressure;


timeTo20Ratio = ...
    meanTimeTo20_s / ...
    nominalTimeTo20_s;


sourceDelay_min = ...
    meanSourcePeakTime ...
    - nominalSourcePeakTime;


peakDelay_min = ...
    meanPostPumpPeakTime ...
    - meanPostPumpPeakTime(1);


%% ========================================================================
%  NOMINAL CYCLE-TO-CYCLE VARIABILITY
%
%  This is NOT a statistical confidence interval.
%
%  It is simply the model response spread created by using Cycles 2-4.
% =========================================================================

nominalQRemovedCV = ...
    std(qRemoved(1,:)) / ...
    mean(qRemoved(1,:));


nominalPminCV = ...
    std(minimumPressure(1,:)) / ...
    mean(minimumPressure(1,:));


nominalPpeakCV = ...
    std(postPumpPeak(1,:)) / ...
    mean(postPumpPeak(1,:));


nominalLatePressureCV = ...
    std(latePressure(1,:)) / ...
    mean(latePressure(1,:));


nominalT20CV = ...
    std(timeTo20_s(1,:)) / ...
    mean(timeTo20_s(1,:));


fprintf('\n');
fprintf('--- NOMINAL MODEL REPEATABILITY ----------------------------\n');


fprintf( ...
    'qRemoved nominal CV       : %.6f\n', ...
    nominalQRemovedCV);


fprintf( ...
    'Pmin nominal CV           : %.6f\n', ...
    nominalPminCV);


fprintf( ...
    'Ppeak nominal CV          : %.6f\n', ...
    nominalPpeakCV);


fprintf( ...
    'Late-pressure nominal CV  : %.6f\n', ...
    nominalLatePressureCV);


fprintf( ...
    't20 nominal CV            : %.6f\n', ...
    nominalT20CV);


%% ========================================================================
%  MAIN SEVERITY TABLE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 14B FAULT-SEVERITY CHARACTERIZATION\n');
fprintf('============================================================\n\n');


fprintf( ...
    ['alpha  Pump[L/min]  t20[s]  t20Ratio  PminRatio  ' ...
     'PpeakRatio  PlateRatio  RegenRetained  RegenLoss\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '-------------------------------------------\n']);


for iAlpha = 1:nAlpha

    pump_L_min = ...
        alphaCandidates(iAlpha) * ...
        p.model.nominalPumpSpeed * ...
        1000 * ...
        60;


    fprintf( ...
        [' %.2f     %7.4f    %7.2f    %7.3f     %7.3f     ' ...
         '%7.3f      %7.3f       %7.4f       %7.4f\n'], ...
        alphaCandidates(iAlpha), ...
        pump_L_min, ...
        meanTimeTo20_s(iAlpha), ...
        timeTo20Ratio(iAlpha), ...
        minimumPressureRatio(iAlpha), ...
        peakPressureRatio(iAlpha), ...
        latePressureRatio(iAlpha), ...
        retainedRegeneration(iAlpha), ...
        regenerationLoss(iAlpha));

end


%% ========================================================================
%  NEAR-NOMINAL SENSITIVITY
%
%  Use alpha_v = 0.95 to estimate the local response to a 5% loss in
%  effective pumping capability.
%
%  Normalized sensitivity magnitude:
%
%       S = | (y_fault/y_nom - 1) / (alpha_fault - 1) |
%
%  Larger S means the observable changes more strongly per fractional
%  loss in pump effectiveness.
% =========================================================================

iLocal = ...
    find( ...
        abs(alphaCandidates - 0.95) < 1e-12, ...
        1);


assert( ...
    ~isempty(iLocal), ...
    'alpha_v = 0.95 is required for local sensitivity analysis.');


deltaAlpha = ...
    alphaCandidates(iLocal) ...
    - 1;


sensitivity_t20 = ...
    abs( ...
        (timeTo20Ratio(iLocal) - 1) / ...
        deltaAlpha);


sensitivity_Pmin = ...
    abs( ...
        (minimumPressureRatio(iLocal) - 1) / ...
        deltaAlpha);


sensitivity_Ppeak = ...
    abs( ...
        (peakPressureRatio(iLocal) - 1) / ...
        deltaAlpha);


sensitivity_Plate = ...
    abs( ...
        (latePressureRatio(iLocal) - 1) / ...
        deltaAlpha);


sensitivity_qRemoved = ...
    abs( ...
        (retainedRegeneration(iLocal) - 1) / ...
        deltaAlpha);


indicatorNames = ...
    { ...
    'Time to 20 mmHg'
    'Minimum pressure'
    'Post-pump pressure peak'
    'Late pressure'
    'Regenerated amount' ...
    };


indicatorSensitivity = ...
    [ ...
    sensitivity_t20
    sensitivity_Pmin
    sensitivity_Ppeak
    sensitivity_Plate
    sensitivity_qRemoved ...
    ];


[sortedSensitivity,sortIndex] = ...
    sort( ...
        indicatorSensitivity, ...
        'descend');


fprintf('\n');
fprintf('--- NEAR-NOMINAL FAULT SENSITIVITY ------------------------\n');


fprintf( ...
    'Based on alpha_v = 0.95 relative to alpha_v = 1.00\n\n');


fprintf( ...
    'Rank   Indicator                         Sensitivity\n');


fprintf( ...
    '---------------------------------------------------\n');


for iRank = 1:numel(sortIndex)

    fprintf( ...
        '%2d     %-30s  %10.6f\n', ...
        iRank, ...
        indicatorNames{sortIndex(iRank)}, ...
        sortedSensitivity(iRank));

end


%% ========================================================================
%  FIRST 10% AND 25% RESPONSE LEVELS
%
%  Characterize how much vacuum degradation is required before each
%  observable changes by at least 10% or 25% from nominal.
%
%  No claim is made that these are detection thresholds.
% =========================================================================

relativeChange_t20 = ...
    abs(timeTo20Ratio - 1);


relativeChange_Pmin = ...
    abs(minimumPressureRatio - 1);


relativeChange_Ppeak = ...
    abs(peakPressureRatio - 1);


relativeChange_Plate = ...
    abs(latePressureRatio - 1);


relativeChange_qRemoved = ...
    abs(retainedRegeneration - 1);


responseMatrix = ...
    [ ...
    relativeChange_t20, ...
    relativeChange_Pmin, ...
    relativeChange_Ppeak, ...
    relativeChange_Plate, ...
    relativeChange_qRemoved ...
    ];


thresholdLevels = ...
    [ ...
    0.10
    0.25 ...
    ];


thresholdAlpha = ...
    nan(numel(indicatorNames),numel(thresholdLevels));


for iIndicator = 1:numel(indicatorNames)

    for iThreshold = 1:numel(thresholdLevels)

        idx = ...
            find( ...
                responseMatrix(:,iIndicator) ...
                >= thresholdLevels(iThreshold), ...
                1, ...
                'first');


        if ~isempty(idx)

            thresholdAlpha(iIndicator,iThreshold) = ...
                alphaCandidates(idx);

        end

    end

end


fprintf('\n');
fprintf('--- RESPONSE-LEVEL CHARACTERIZATION ------------------------\n\n');


fprintf( ...
    ['Indicator                         First alpha with >=10%% change' ...
     '   First alpha with >=25%% change\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '----------------------------------\n']);


for iIndicator = 1:numel(indicatorNames)

    fprintf( ...
        '%-32s', ...
        indicatorNames{iIndicator});


    if isfinite(thresholdAlpha(iIndicator,1))

        fprintf( ...
            '        %.2f', ...
            thresholdAlpha(iIndicator,1));

    else

        fprintf( ...
            '        NOT REACHED');

    end


    if isfinite(thresholdAlpha(iIndicator,2))

        fprintf( ...
            '                       %.2f\n', ...
            thresholdAlpha(iIndicator,2));

    else

        fprintf( ...
            '                       NOT REACHED\n');

    end

end


%% ========================================================================
%  ENGINEERING SEVERITY MARKERS
%
%  These are descriptive engineering markers ONLY.
%
%  They are NOT experimentally calibrated fault-classification thresholds.
%
%  Marker A: 5% regeneration loss
%  Marker B: 10% regeneration loss
%  Marker C: 20% regeneration loss
% =========================================================================

regenerationLossTargets = ...
    [ ...
    0.05
    0.10
    0.20 ...
    ];


alphaAtRegenerationLoss = ...
    nan(size(regenerationLossTargets));


for iTarget = 1:numel(regenerationLossTargets)

    target = ...
        regenerationLossTargets(iTarget);


    idx = ...
        find( ...
            regenerationLoss >= target, ...
            1, ...
            'first');


    if isempty(idx)

        continue;

    end


    if idx == 1

        alphaAtRegenerationLoss(iTarget) = ...
            alphaCandidates(idx);

    else

        alpha1 = ...
            alphaCandidates(idx-1);


        alpha2 = ...
            alphaCandidates(idx);


        loss1 = ...
            regenerationLoss(idx-1);


        loss2 = ...
            regenerationLoss(idx);


        alphaAtRegenerationLoss(iTarget) = ...
            alpha1 ...
            + ...
            (target - loss1) * ...
            (alpha2 - alpha1) / ...
            (loss2 - loss1);

    end

end


fprintf('\n');
fprintf('--- ENGINEERING SEVERITY MARKERS ---------------------------\n');


fprintf( ...
    ['These markers are descriptive model-based severity levels, ' ...
     'not validated diagnostic thresholds.\n\n']);


for iTarget = 1:numel(regenerationLossTargets)

    if isfinite(alphaAtRegenerationLoss(iTarget))

        fprintf( ...
            ['%.0f%% regeneration-loss marker occurs near ' ...
             'alpha_v = %.4f\n'], ...
            100 * regenerationLossTargets(iTarget), ...
            alphaAtRegenerationLoss(iTarget));

    else

        fprintf( ...
            ['%.0f%% regeneration-loss marker not reached ' ...
             'within tested alpha range.\n'], ...
            100 * regenerationLossTargets(iTarget));

    end

end


%% ========================================================================
%  FIND ALPHA FOR PRESSURE / EVACUATION MARKERS
%
%  Again, these are characterization points rather than validated
%  fault-detection thresholds.
% =========================================================================

iT20Double = ...
    find( ...
        timeTo20Ratio >= 2, ...
        1, ...
        'first');


iPeakDouble = ...
    find( ...
        peakPressureRatio >= 2, ...
        1, ...
        'first');


iLateDouble = ...
    find( ...
        latePressureRatio >= 2, ...
        1, ...
        'first');


fprintf('\n');
fprintf('--- MAJOR FAULT-SIGNATURE MARKERS --------------------------\n');


if ~isempty(iT20Double)

    fprintf( ...
        'Time-to-20 doubles by alpha_v     : %.2f\n', ...
        alphaCandidates(iT20Double));

else

    fprintf( ...
        'Time-to-20 never doubles in tested range.\n');

end


if ~isempty(iPeakDouble)

    fprintf( ...
        'Post-pump pressure doubles by alpha_v: %.2f\n', ...
        alphaCandidates(iPeakDouble));

else

    fprintf( ...
        'Post-pump pressure never doubles in tested range.\n');

end


if ~isempty(iLateDouble)

    fprintf( ...
        'Late pressure doubles by alpha_v  : %.2f\n', ...
        alphaCandidates(iLateDouble));

else

    fprintf( ...
        'Late pressure never doubles in tested range.\n');

end


%% ========================================================================
%  MONOTONICITY VERIFICATION
%
%  Reverse arrays so pump effectiveness increases from severe -> nominal.
% =========================================================================

qAscending = ...
    flipud(meanQRemoved);


pMinAscending = ...
    flipud(meanMinimumPressure);


pPeakAscending = ...
    flipud(meanPostPumpPeak);


pLateAscending = ...
    flipud(meanLatePressure);


t20Ascending = ...
    flipud(meanTimeTo20_s);


tolQ = ...
    1e-4;


tolP = ...
    0.1;


tolTime = ...
    1.0;


qMonotonic = ...
    all( ...
        diff(qAscending) ...
        >= -tolQ);


pMinMonotonic = ...
    all( ...
        diff(pMinAscending) ...
        <= tolP);


pPeakMonotonic = ...
    all( ...
        diff(pPeakAscending) ...
        <= tolP);


pLateMonotonic = ...
    all( ...
        diff(pLateAscending) ...
        <= tolP);


t20Monotonic = ...
    all( ...
        diff(t20Ascending) ...
        <= tolTime);


fprintf('\n');
fprintf('--- PHASE 14B MONOTONICITY CHECK ---------------------------\n');


fprintf( ...
    'qRemoved improves with alpha_v         : %d\n', ...
    qMonotonic);


fprintf( ...
    'Minimum pressure improves with alpha_v : %d\n', ...
    pMinMonotonic);


fprintf( ...
    'Pressure peak improves with alpha_v    : %d\n', ...
    pPeakMonotonic);


fprintf( ...
    'Late pressure improves with alpha_v    : %d\n', ...
    pLateMonotonic);


fprintf( ...
    'Time-to-20 improves with alpha_v       : %d\n', ...
    t20Monotonic);


%% ========================================================================
%  DIAGNOSTIC RECOMMENDATION
% =========================================================================

fprintf('\n');
fprintf('--- PHASE 14B DIAGNOSTIC INTERPRETATION --------------------\n');


fprintf( ...
    ['Near-nominal sensitivity ranking identifies the observables ' ...
     'that respond most strongly to small losses of effective\n' ...
     'vacuum pumping performance.\n\n']);


fprintf( ...
    ['Pressure-based and evacuation-time indicators should generally ' ...
     'be favored for early degraded-vacuum detection because\n' ...
     'working-capacity loss develops more gradually.\n']);


fprintf('\n');


fprintf( ...
    ['Recommended primary early indicators for Phase 14C:\n' ...
     '  1. time to reach 20 mmHg\n' ...
     '  2. minimum achieved pressure\n' ...
     '  3. late-pressure amplification\n']);


fprintf('\n');


fprintf( ...
    ['Regenerated amount should remain a consequence / severity metric ' ...
     'rather than the primary incipient-fault detector.\n']);


%% ========================================================================
%  FIGURE 1 - NORMALIZED FAULT SIGNATURES
% =========================================================================

figure(1);


plot( ...
    alphaCandidates, ...
    timeTo20Ratio, ...
    'o-', ...
    'LineWidth', ...
    1.5);


hold on;


plot( ...
    alphaCandidates, ...
    minimumPressureRatio, ...
    's-', ...
    'LineWidth', ...
    1.5);


plot( ...
    alphaCandidates, ...
    latePressureRatio, ...
    '^-', ...
    'LineWidth', ...
    1.5);


plot( ...
    alphaCandidates, ...
    retainedRegeneration, ...
    'd-', ...
    'LineWidth', ...
    1.5);


xlabel('Vacuum effectiveness, \alpha_v');


ylabel('Normalized response');


title( ...
    'Phase 14B - Normalized Degraded-Vacuum Signatures');


legend( ...
    't_{20}/t_{20,nom}', ...
    'P_{min}/P_{min,nom}', ...
    'P_{late}/P_{late,nom}', ...
    'q_{removed}/q_{removed,nom}', ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 2 - REGENERATION LOSS
% =========================================================================

figure(2);


plot( ...
    alphaCandidates, ...
    100 * regenerationLoss, ...
    'o-', ...
    'LineWidth', ...
    1.5);


yline( ...
    5, ...
    '--', ...
    '5% loss');


yline( ...
    10, ...
    '--', ...
    '10% loss');


yline( ...
    20, ...
    '--', ...
    '20% loss');


xlabel('Vacuum effectiveness, \alpha_v');


ylabel('Regeneration loss [%]');


title( ...
    'Phase 14B - Regeneration Severity');


grid on;


%% ========================================================================
%  FIGURE 3 - TIME TO VACUUM THRESHOLD
% =========================================================================

figure(3);


plot( ...
    alphaCandidates, ...
    meanTimeTo20_s, ...
    'o-', ...
    'LineWidth', ...
    1.5);


xlabel('Vacuum effectiveness, \alpha_v');


ylabel('Time to 20 mmHg [s]');


title( ...
    'Phase 14B - Vacuum Pump-Down Fault Signature');


grid on;


%% ========================================================================
%  FIGURE 4 - PRESSURE AMPLIFICATION
% =========================================================================

figure(4);


plot( ...
    alphaCandidates, ...
    peakPressureRatio, ...
    'o-', ...
    'LineWidth', ...
    1.5);


hold on;


plot( ...
    alphaCandidates, ...
    latePressureRatio, ...
    's-', ...
    'LineWidth', ...
    1.5);


yline( ...
    1, ...
    '--', ...
    'Nominal');


xlabel('Vacuum effectiveness, \alpha_v');


ylabel('Pressure amplification relative to nominal');


title( ...
    'Phase 14B - Pressure Amplification');


legend( ...
    'Post-pump peak', ...
    'Late pressure', ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FINAL
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 14B SEVERITY CHARACTERIZATION EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'Fault mechanism: S_eff = alpha_v * S_nom\n');


fprintf( ...
    'Initial loading remains fixed at nominal cycle-specific state.\n');


fprintf( ...
    'No alpha_v value was fitted to experimental fault data.\n');


fprintf( ...
    'No fault-detection threshold is frozen in this phase.\n');


fprintf( ...
    ['Severity markers are engineering characterization points only ' ...
     'until fault-data validation is performed.\n']);


fprintf('============================================================\n\n');