%% STEVE DIGITAL TWIN
%  Phase 13H-G
%  Two-Volume / Finite-Conductance Gas-Side Diagnostic
%
%  Structural anchor:
%
%       fFast       = 0.80
%       qResidual   = 0.50 mol/kg
%
%  This point was selected because Phase 13H-T2 showed:
%
%       qRemoved = 0.622 mol/kg
%       experimental qWork = 0.628 mol/kg
%
%       source timing ~21.7 min
%
%  while pressure magnitude remained too large.
%
%  Phase 13H-G asks whether a finite gas-side conductance and
%  secondary sensor/pump volume can reconcile measured pressure
%  without destroying regeneration amount or early evacuation.
%
%  No parameter is frozen automatically.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13H-G - Two-Volume Gas-Side Diagnostic\n');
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


%% Phase 11 conditional parameters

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


%% Slow population diagnostic structure

p.model.kLDFActivationEnergy = ...
    0;


p.model.heatAdsorption = ...
    70000;


%% Frozen Phase 13A pump

p.model.nominalPumpSpeed = ...
    1.02457554e-05;


p.fault.vacuumEffectivenessNominal = ...
    1.0;


%% Frozen Phase 13F thermal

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


%% ========================================================================
%  PHASE 13H-T2 STRUCTURAL ANCHOR
% =========================================================================

fastFraction = ...
    0.80;


specifiedResidualLoading = ...
    0.50;


fastHeat_kJ_mol = ...
    120.0;


fastHeat_J_mol = ...
    fastHeat_kJ_mol * ...
    1000;


fastAffinityScale = ...
    0.10;


fastKineticMultiplier = ...
    20.0;


fprintf( ...
    'Structural anchor fFast      : %.3f\n', ...
    fastFraction);


fprintf( ...
    'Structural anchor qResidual  : %.3f mol/kg\n', ...
    specifiedResidualLoading);


fprintf( ...
    'Fast |dH|                    : %.3f kJ/mol\n', ...
    fastHeat_kJ_mol);


fprintf( ...
    'Fast affinity scale          : %.3f\n', ...
    fastAffinityScale);


fprintf( ...
    'Fast kinetic multiplier      : %.3f\n\n', ...
    fastKineticMultiplier);


%% ========================================================================
%  GAS-SIDE GRID
% =========================================================================

secondaryVolumeRatios = ...
    [ ...
    0.25
    0.50
    1.00
    2.00 ...
    ];


conductanceRatios = ...
    [ ...
    0.01
    0.03
    0.10
    0.30
    1.00
    3.00 ...
    ];


nVolume = ...
    numel(secondaryVolumeRatios);


nConductance = ...
    numel(conductanceRatios);


nCandidates = ...
    nVolume * ...
    nConductance;


fprintf( ...
    'V2/Vvoid candidates     : %s\n', ...
    mat2str(secondaryVolumeRatios.'));


fprintf( ...
    'C12/Snom candidates     : %s\n', ...
    mat2str(conductanceRatios.'));


fprintf( ...
    'Total candidate pairs   : %d\n', ...
    nCandidates);


fprintf( ...
    'Total direct simulations: %d\n\n', ...
    nCandidates * nCycles);


%% ========================================================================
%  STORAGE
% =========================================================================

results = ...
    cell( ...
        nVolume, ...
        nConductance, ...
        nCycles);


meanTRMSE = ...
    nan(nVolume,nConductance);


meanPRMSE = ...
    nan(nVolume,nConductance);


meanLogPRMSE = ...
    nan(nVolume,nConductance);


meanPeakP = ...
    nan(nVolume,nConductance);


meanPeakTime = ...
    nan(nVolume,nConductance);


meanPeakPErr = ...
    nan(nVolume,nConductance);


meanPeakTErr = ...
    nan(nVolume,nConductance);


meanSourceTime = ...
    nan(nVolume,nConductance);


meanQRemoved = ...
    nan(nVolume,nConductance);


meanQRelativeError = ...
    nan(nVolume,nConductance);


meanT20Error_s = ...
    nan(nVolume,nConductance);


%% ========================================================================
%  RUN
% =========================================================================

for iVolume = 1:nVolume

    for iConductance = 1:nConductance

        fprintf( ...
            'Running V2/Vvoid = %.2f, C12/Snom = %.3f ...\n', ...
            secondaryVolumeRatios(iVolume), ...
            conductanceRatios(iConductance));


        for iCycle = 1:nCycles

            results{iVolume,iConductance,iCycle} = ...
                STEVE_DigitalTwin.analysis.regeneration.simulateTwoVolumeTwoPopulationState( ...
                    p, ...
                    cycles{iCycle}, ...
                    effectiveHeaterPower_W, ...
                    specifiedResidualLoading, ...
                    fastFraction, ...
                    fastHeat_J_mol, ...
                    fastAffinityScale, ...
                    fastKineticMultiplier, ...
                    secondaryVolumeRatios(iVolume), ...
                    conductanceRatios(iConductance));

        end

    end

end


%% ========================================================================
%  AGGREGATE
% =========================================================================

for iVolume = 1:nVolume

    for iConductance = 1:nConductance

        r = ...
            reshape( ...
                results(iVolume,iConductance,:), ...
                [], ...
                1);


        meanTRMSE(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.temperatureRMSE_K,r));


        meanPRMSE(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.pressureRMSE_mmHg,r));


        meanLogPRMSE(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.lateLogPressureRMSE,r));


        meanPeakP(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.pressurePeakModel_mmHg,r));


        meanPeakTime(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.pressurePeakTimeModel_min,r));


        meanPeakPErr(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.peakPressureAbsError_mmHg,r));


        meanPeakTErr(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.peakTimeAbsError_min,r));


        meanSourceTime(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.totalSourcePeakTime_min,r));


        meanQRemoved(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.qRemoved_mol_kg,r));


        meanQRelativeError(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.workingCapacityRelativeError,r));


        meanT20Error_s(iVolume,iConductance) = ...
            mean(cellfun(@(x) x.t20AbsError_s,r));

    end

end


%% ========================================================================
%  EXPERIMENTAL REFERENCES
% =========================================================================

reference = ...
    reshape(results(1,1,:),[],1);


experimentalPeakP = ...
    mean( ...
        cellfun( ...
            @(x) x.pressurePeakExperimental_mmHg, ...
            reference));


experimentalPeakTime = ...
    mean( ...
        cellfun( ...
            @(x) x.pressurePeakTimeExperimental_min, ...
            reference));


experimentalQWork = ...
    mean( ...
        cellfun( ...
            @(x) x.qWork_mol_kg, ...
            reference));


fprintf('\n');
fprintf('Experimental mean peak pressure : %.6f mmHg\n', ...
    experimentalPeakP);


fprintf('Experimental mean peak time     : %.6f min\n', ...
    experimentalPeakTime);


fprintf('Experimental mean qWork         : %.6f mol/kg\n\n', ...
    experimentalQWork);


%% ========================================================================
%  OBJECTIVE
%
%  Includes preservation of early evacuation behavior.
% =========================================================================

objective = ...
    meanLogPRMSE ...
    + ...
    meanPeakTErr / 20 ...
    + ...
    meanPeakPErr / 20 ...
    + ...
    meanQRelativeError ...
    + ...
    meanT20Error_s / 30;


%% ========================================================================
%  ACCEPTABILITY WINDOWS
% =========================================================================

sourceTimingAcceptable = ...
    abs( ...
        meanSourceTime ...
        - experimentalPeakTime) <= 5;


pressureTimingAcceptable = ...
    abs( ...
        meanPeakTime ...
        - experimentalPeakTime) <= 5;


peakMagnitudeAcceptable = ...
    abs( ...
        meanPeakP ...
        - experimentalPeakP) <= 5;


capacityAcceptable = ...
    meanQRelativeError <= 0.20;


earlyVacuumAcceptable = ...
    meanT20Error_s <= 10;


jointlyAcceptable = ...
    sourceTimingAcceptable ...
    & pressureTimingAcceptable ...
    & peakMagnitudeAcceptable ...
    & capacityAcceptable ...
    & earlyVacuumAcceptable;


%% ========================================================================
%  COMPLETE GRID
% =========================================================================

fprintf('--- PHASE 13H-G COMPLETE GRID ------------------------------\n\n');


fprintf( ...
    ['V2/Vvoid  C12/Snom   T-RMSE  P-RMSE   LogP   PeakP   ' ...
     'PeakTime  SourceTime  qRemoved  qErrRel  t20Err[s]      J\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '---------------------------------------------------------------\n']);


for iVolume = 1:nVolume

    for iConductance = 1:nConductance

        fprintf( ...
            [' %6.2f    %7.3f    %6.3f  %7.3f  %6.3f  %7.3f   ' ...
             '%7.3f    %7.3f    %7.4f   %7.3f    %7.3f    %7.3f\n'], ...
            secondaryVolumeRatios(iVolume), ...
            conductanceRatios(iConductance), ...
            meanTRMSE(iVolume,iConductance), ...
            meanPRMSE(iVolume,iConductance), ...
            meanLogPRMSE(iVolume,iConductance), ...
            meanPeakP(iVolume,iConductance), ...
            meanPeakTime(iVolume,iConductance), ...
            meanSourceTime(iVolume,iConductance), ...
            meanQRemoved(iVolume,iConductance), ...
            meanQRelativeError(iVolume,iConductance), ...
            meanT20Error_s(iVolume,iConductance), ...
            objective(iVolume,iConductance));

    end

end


%% ========================================================================
%  BEST COMPOSITE
% =========================================================================

[bestObjective,linearBest] = ...
    min(objective(:));


[iVolumeBest,iConductanceBest] = ...
    ind2sub( ...
        size(objective), ...
        linearBest);


fprintf('\n');
fprintf('--- BEST COMPOSITE GAS-SIDE CANDIDATE ---------------------\n');


fprintf( ...
    'V2/Vvoid                       : %.6f\n', ...
    secondaryVolumeRatios(iVolumeBest));


fprintf( ...
    'C12/Snom                       : %.6f\n', ...
    conductanceRatios(iConductanceBest));


fprintf( ...
    'Composite objective            : %.6f\n', ...
    bestObjective);


fprintf( ...
    'Mean T-RMSE                    : %.6f K\n', ...
    meanTRMSE(iVolumeBest,iConductanceBest));


fprintf( ...
    'Mean P-RMSE                    : %.6f mmHg\n', ...
    meanPRMSE(iVolumeBest,iConductanceBest));


fprintf( ...
    'Mean late logP RMSE            : %.6f\n', ...
    meanLogPRMSE(iVolumeBest,iConductanceBest));


fprintf( ...
    'Mean pressure peak             : %.6f mmHg\n', ...
    meanPeakP(iVolumeBest,iConductanceBest));


fprintf( ...
    'Experimental pressure peak     : %.6f mmHg\n', ...
    experimentalPeakP);


fprintf( ...
    'Mean pressure-peak time        : %.6f min\n', ...
    meanPeakTime(iVolumeBest,iConductanceBest));


fprintf( ...
    'Mean source-peak time          : %.6f min\n', ...
    meanSourceTime(iVolumeBest,iConductanceBest));


fprintf( ...
    'Experimental peak time         : %.6f min\n', ...
    experimentalPeakTime);


fprintf( ...
    'Mean regenerated amount        : %.6f mol/kg\n', ...
    meanQRemoved(iVolumeBest,iConductanceBest));


fprintf( ...
    'Experimental working capacity  : %.6f mol/kg\n', ...
    experimentalQWork);


fprintf( ...
    'Relative capacity error        : %.6f\n', ...
    meanQRelativeError(iVolumeBest,iConductanceBest));


fprintf( ...
    'Mean early t20 error           : %.6f s\n', ...
    meanT20Error_s(iVolumeBest,iConductanceBest));


%% ========================================================================
%  JOINT ACCEPTABILITY
% =========================================================================

fprintf('\n');
fprintf('--- JOINT ACCEPTABILITY SEARCH -----------------------------\n');


nJoint = ...
    sum(jointlyAcceptable(:));


fprintf( ...
    'Source timing criterion      : <= 5 min error\n');


fprintf( ...
    'Pressure timing criterion    : <= 5 min error\n');


fprintf( ...
    'Peak pressure criterion      : <= 5 mmHg error\n');


fprintf( ...
    'Regenerated capacity criterion: <= 20%% relative error\n');


fprintf( ...
    'Early t20 criterion          : <= 10 s error\n');


fprintf( ...
    'Jointly acceptable candidates: %d of %d\n', ...
    nJoint, ...
    nCandidates);


if nJoint > 0

    acceptableObjective = ...
        objective;


    acceptableObjective(~jointlyAcceptable) = ...
        Inf;


    [bestAcceptObjective,linearAccept] = ...
        min(acceptableObjective(:));


    [iVolumeAccept,iConductanceAccept] = ...
        ind2sub( ...
            size(acceptableObjective), ...
            linearAccept);


    fprintf('\n');
    fprintf('BEST JOINTLY ACCEPTABLE GAS-SIDE CANDIDATE\n');


    fprintf( ...
        'V2/Vvoid          : %.6f\n', ...
        secondaryVolumeRatios(iVolumeAccept));


    fprintf( ...
        'C12/Snom          : %.6f\n', ...
        conductanceRatios(iConductanceAccept));


    fprintf( ...
        'Pressure peak     : %.6f mmHg\n', ...
        meanPeakP(iVolumeAccept,iConductanceAccept));


    fprintf( ...
        'Pressure peak time: %.6f min\n', ...
        meanPeakTime(iVolumeAccept,iConductanceAccept));


    fprintf( ...
        'Source peak time  : %.6f min\n', ...
        meanSourceTime(iVolumeAccept,iConductanceAccept));


    fprintf( ...
        'qRemoved          : %.6f mol/kg\n', ...
        meanQRemoved(iVolumeAccept,iConductanceAccept));


    fprintf( ...
        't20 error         : %.6f s\n', ...
        meanT20Error_s(iVolumeAccept,iConductanceAccept));


    fprintf( ...
        'Objective         : %.6f\n', ...
        bestAcceptObjective);

else

    fprintf('\n');
    fprintf( ...
        ['NO gas-side candidate simultaneously satisfies early ' ...
         'evacuation, source timing, pressure timing,\n' ...
         'pressure magnitude, and regenerated-capacity criteria.\n']);

end


%% ========================================================================
%  PER-CYCLE BEST
% =========================================================================

fprintf('\n');
fprintf('--- BEST COMPOSITE: PER-CYCLE DETAILS ---------------------\n\n');


fprintf( ...
    ['Cycle  T-RMSE  P-RMSE  PeakExp  PeakModel  tExp  tModel  ' ...
     'SourceTime  qWork  qRemoved  t20Err[s]\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '--------------------------------------------\n']);


for iCycle = 1:nCycles

    r = ...
        results{ ...
            iVolumeBest, ...
            iConductanceBest, ...
            iCycle};


    fprintf( ...
        ['%3d    %6.3f  %7.3f   %7.3f   %8.3f  %6.3f  %7.3f   ' ...
         '%8.3f  %6.4f   %7.4f   %7.3f\n'], ...
        cycleNumbers(iCycle), ...
        r.temperatureRMSE_K, ...
        r.pressureRMSE_mmHg, ...
        r.pressurePeakExperimental_mmHg, ...
        r.pressurePeakModel_mmHg, ...
        r.pressurePeakTimeExperimental_min, ...
        r.pressurePeakTimeModel_min, ...
        r.totalSourcePeakTime_min, ...
        r.qWork_mol_kg, ...
        r.qRemoved_mol_kg, ...
        r.t20AbsError_s);

end


%% ========================================================================
%  STRUCTURAL DECISION
% =========================================================================

fprintf('\n');
fprintf('--- PHASE 13H-G STRUCTURAL DECISION ------------------------\n');


if nJoint > 0

    fprintf( ...
        ['RESULT: The two-volume finite-conductance gas-side model ' ...
         'can simultaneously preserve early pump-down and approach\n' ...
         'regeneration timing, magnitude, and capacity constraints.\n']);


    fprintf( ...
        ['This supports the gas-side structural extension. A narrow ' ...
         'final nominal calibration can now precede Phase 13I.\n']);

else

    fprintf( ...
        ['RESULT: The two-volume gas-side extension does not resolve ' ...
         'the remaining nominal-regeneration inconsistency within\n' ...
         'the tested physically interpretable range.\n']);


    fprintf( ...
        ['No additional structural complexity should be added before ' ...
         'Phase 13I. Freeze the best defensible nominal formulation\n' ...
         'and carry the residual model discrepancy into held-out validation.\n']);

end


%% ========================================================================
%  PHASE 17D-12G: EXPORT PRECOMPUTED IDENTIFIABILITY SWEEP FOR GUI
% =========================================================================
% These are conditional diagnostic response maps; they are not a
% covariance matrix and do not imply formal statistical identifiability.
identifiability = struct( ...
    'conductanceRatios', conductanceRatios, ...
    'secondaryVolumeRatios', secondaryVolumeRatios, ...
    'meanPRMSE', meanPRMSE, ...
    'meanPeakP', meanPeakP, ...
    'meanPeakTime', meanPeakTime, ...
    'meanT20Error_s', meanT20Error_s, ...
    'source', 'Phase 13H-G conditional parameter sweep');
exportPath = fullfile(fileparts(mfilename('fullpath')), ...
    'phase13HG_identifiability_results.mat');
save(exportPath, 'identifiability');
fprintf('GUI diagnostic export saved: %s\n', exportPath);

%% ========================================================================
%  FIGURES
% =========================================================================

figure(1);


imagesc( ...
    conductanceRatios, ...
    secondaryVolumeRatios, ...
    meanPRMSE);


axis xy;


colorbar;


xlabel('C_{12}/S_{nom}');

ylabel('V_2/V_{void}');


title('Phase 13H-G - Mean Pressure RMSE [mmHg]');


figure(2);


imagesc( ...
    conductanceRatios, ...
    secondaryVolumeRatios, ...
    meanPeakP);


axis xy;


colorbar;


xlabel('C_{12}/S_{nom}');

ylabel('V_2/V_{void}');


title('Phase 13H-G - Mean Pressure Peak [mmHg]');


figure(3);


imagesc( ...
    conductanceRatios, ...
    secondaryVolumeRatios, ...
    meanPeakTime);


axis xy;


colorbar;


xlabel('C_{12}/S_{nom}');

ylabel('V_2/V_{void}');


title('Phase 13H-G - Mean Pressure-Peak Time [min]');


figure(4);


imagesc( ...
    conductanceRatios, ...
    secondaryVolumeRatios, ...
    meanT20Error_s);


axis xy;


colorbar;


xlabel('C_{12}/S_{nom}');

ylabel('V_2/V_{void}');


title('Phase 13H-G - Early 20 mmHg Crossing Error [s]');


fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13H-G GAS-SIDE DIAGNOSTIC EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'No V2 or C12 parameter is frozen automatically.\n');


fprintf('============================================================\n\n');