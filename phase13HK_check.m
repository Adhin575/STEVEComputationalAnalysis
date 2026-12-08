%% STEVE DIGITAL TWIN
%  Phase 13H-K - Desorption-Specific Kinetic Timescale Diagnostic
%
%  Purpose:
%
%  Test whether the regeneration timing deficiency can be corrected
%  by allowing an effective desorption-specific LDF multiplier:
%
%       k_des(T) = gamma_k * k_adsorption_based(T)
%
%  This is a STRUCTURAL DIAGNOSTIC.
%
%  gamma_k is NOT frozen automatically.
%
%  Two structural anchor states from Phase 13H-R are tested:
%
%  Case A:
%       E_k = 40 kJ/mol
%       |dH| = 64 kJ/mol
%       qResidual = 0 mol/kg
%
%  Case B:
%       E_k = 0 kJ/mol
%       |dH| = 70 kJ/mol
%       qResidual = 2 mol/kg
%
%  Calibration cycles:
%       2, 3, 4
%
%  Explicit sorption heat remains OFF.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13H-K - Desorption-Specific Kinetic Diagnostic\n');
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


%% ========================================================================
%  BASE PARAMETERS
% =========================================================================

pBase = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(pBase);


%% Phase 11 conditional sorption parameters

pBase.model.qSaturation = ...
    20.0;


pBase.model.langmuirBref = ...
    8.78915717e-03;


pBase.model.langmuirTref = ...
    294.0;


pBase.model.kLDF = ...
    1.53241493e-05;

% Shared capacity-informed Phase 11 adsorption reference (thermal/fault inputs unchanged).
pBase = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(pBase);



pBase.model.kLDFTref = ...
    294.0;


%% Frozen Phase 13A vacuum

pBase.model.nominalPumpSpeed = ...
    1.02457554e-05;


pBase.fault.vacuumEffectivenessNominal = ...
    1.0;


%% Frozen Phase 13F thermal model

pBase.model.sorbentCp = ...
    900;


pBase.model.gasCpMolar = ...
    29.1;


pBase.model.wallThermalCapacitance = ...
    40;


pBase.model.UA = ...
    0.08136885;


effectiveHeaterPower_W = ...
    15.48460158;


fprintf( ...
    'Frozen nominal pump speed : %.8e m^3/s\n', ...
    pBase.model.nominalPumpSpeed);


fprintf( ...
    'Effective heater input    : %.8f W\n', ...
    effectiveHeaterPower_W);


fprintf( ...
    'Effective UA              : %.8f W/K\n', ...
    pBase.model.UA);


fprintf( ...
    'Explicit sorption heat    : OFF\n\n');


%% ========================================================================
%  STRUCTURAL ANCHOR CASES
% =========================================================================

caseNames = ...
    { ...
    'Case A: 40/64, qResidual = 0'
    'Case B: 0/70, qResidual = 2'
    };


Ek_kJ_mol = ...
    [ ...
    40
     0 ...
    ];


heat_kJ_mol = ...
    [ ...
    64
    70 ...
    ];


qResidualCase = ...
    [ ...
    0
    2 ...
    ];


%% ========================================================================
%  DESORPTION KINETIC MULTIPLIER PROFILE
% =========================================================================

gammaCandidates = ...
    [ ...
      0.25
      0.50
      1.00
      2.00
      5.00
     10.00
     20.00
     50.00
    100.00 ...
    ];


nCases = ...
    numel(caseNames);


nGamma = ...
    numel(gammaCandidates);


nCycles = ...
    numel(cycles);


fprintf( ...
    'gamma_k candidates : %s\n', ...
    mat2str(gammaCandidates.'));


fprintf( ...
    'Total direct simulations : %d\n\n', ...
    nCases * nGamma * nCycles);


results = ...
    cell(nCases,nGamma,nCycles);


%% ========================================================================
%  RUN PROFILE
% =========================================================================

for iCase = 1:nCases

    p = ...
        pBase;


    p.model.kLDFActivationEnergy = ...
        Ek_kJ_mol(iCase) * 1000;


    p.model.heatAdsorption = ...
        heat_kJ_mol(iCase) * 1000;


    fprintf('\n');
    fprintf('------------------------------------------------------------\n');
    fprintf('%s\n',caseNames{iCase});
    fprintf('------------------------------------------------------------\n');


    fprintf( ...
        'E_k       = %.3f kJ/mol\n', ...
        Ek_kJ_mol(iCase));


    fprintf( ...
        '|dH|      = %.3f kJ/mol\n', ...
        heat_kJ_mol(iCase));


    fprintf( ...
        'qResidual = %.6f mol/kg\n\n', ...
        qResidualCase(iCase));


    for iGamma = 1:nGamma

        gammaK = ...
            gammaCandidates(iGamma);


        fprintf( ...
            'Running gamma_k = %8.3f ...\n', ...
            gammaK);


        for iCycle = 1:nCycles

            results{iCase,iGamma,iCycle} = ...
                STEVE_DigitalTwin.analysis.regeneration.simulateSpecifiedResidualState( ...
                    p, ...
                    cycles{iCycle}, ...
                    effectiveHeaterPower_W, ...
                    qResidualCase(iCase), ...
                    gammaK);

        end

    end

end


%% ========================================================================
%  AGGREGATE STORAGE
% =========================================================================

meanTemperatureRMSE = ...
    nan(nCases,nGamma);


meanPressureRMSE = ...
    nan(nCases,nGamma);


meanLogPressureRMSE = ...
    nan(nCases,nGamma);


meanPressurePeak = ...
    nan(nCases,nGamma);


meanPressurePeakTime = ...
    nan(nCases,nGamma);


meanPeakPressureError = ...
    nan(nCases,nGamma);


meanPeakTimeError = ...
    nan(nCases,nGamma);


meanSourcePeakTime = ...
    nan(nCases,nGamma);


meanMaximumSource = ...
    nan(nCases,nGamma);


meanQRemoved = ...
    nan(nCases,nGamma);


meanQAfter = ...
    nan(nCases,nGamma);


%% ========================================================================
%  AGGREGATE
% =========================================================================

for iCase = 1:nCases

    for iGamma = 1:nGamma

        r = ...
            reshape( ...
                results(iCase,iGamma,:), ...
                [], ...
                1);


        meanTemperatureRMSE(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.temperatureRMSE_K, ...
                    r));


        meanPressureRMSE(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.pressureRMSE_mmHg, ...
                    r));


        meanLogPressureRMSE(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.lateLogPressureRMSE, ...
                    r));


        meanPressurePeak(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.pressurePeakModel_mmHg, ...
                    r));


        meanPressurePeakTime(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.pressurePeakTimeModel_min, ...
                    r));


        meanPeakPressureError(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.peakPressureAbsError_mmHg, ...
                    r));


        meanPeakTimeError(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.peakTimeAbsError_min, ...
                    r));


        meanSourcePeakTime(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.maximumSorptionSourceTime_min, ...
                    r));


        meanMaximumSource(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.maximumSorptionSource_mol_s, ...
                    r));


        meanQRemoved(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.qRemoved_mol_kg, ...
                    r));


        meanQAfter(iCase,iGamma) = ...
            mean( ...
                cellfun( ...
                    @(x) x.qAfter_mol_kg, ...
                    r));

    end

end


%% ========================================================================
%  EXPERIMENTAL REFERENCE
% =========================================================================

experimentalPeakPressure = ...
    mean( ...
        cellfun( ...
            @(x) x.pressurePeakExperimental_mmHg, ...
            reshape(results(1,1,:),[],1)));


experimentalPeakTime = ...
    mean( ...
        cellfun( ...
            @(x) x.pressurePeakTimeExperimental_min, ...
            reshape(results(1,1,:),[],1)));


fprintf('\n');
fprintf('Experimental mean pressure peak : %.6f mmHg\n', ...
    experimentalPeakPressure);


fprintf('Experimental mean peak time     : %.6f min\n', ...
    experimentalPeakTime);


%% ========================================================================
%  PRINT PROFILE TABLES
% =========================================================================

for iCase = 1:nCases

    fprintf('\n');
    fprintf('============================================================\n');
    fprintf('%s\n',caseNames{iCase});
    fprintf('============================================================\n\n');


    fprintf( ...
        ['gamma_k    T-RMSE    P-RMSE    LogP-RMSE    PeakP     ' ...
         'PeakTime    SourceTime    PeakPErr    PeakTErr    qRemoved\n']);


    fprintf( ...
        ['              K        mmHg                   mmHg       ' ...
         'min          min          mmHg         min        mol/kg\n']);


    fprintf( ...
        ['-------------------------------------------------------------' ...
         '---------------------------------------------------------\n']);


    for iGamma = 1:nGamma

        fprintf( ...
            ['%7.2f    %7.3f    %7.3f      %8.4f    %8.3f    ' ...
             '%8.3f      %8.3f      %8.3f      %8.3f     %8.4f\n'], ...
            gammaCandidates(iGamma), ...
            meanTemperatureRMSE(iCase,iGamma), ...
            meanPressureRMSE(iCase,iGamma), ...
            meanLogPressureRMSE(iCase,iGamma), ...
            meanPressurePeak(iCase,iGamma), ...
            meanPressurePeakTime(iCase,iGamma), ...
            meanSourcePeakTime(iCase,iGamma), ...
            meanPeakPressureError(iCase,iGamma), ...
            meanPeakTimeError(iCase,iGamma), ...
            meanQRemoved(iCase,iGamma));

    end

end


%% ========================================================================
%  TIMING-ONLY MINIMUM
% =========================================================================

fprintf('\n');
fprintf('--- SOURCE-TIMING MINIMA ----------------------------------\n');


for iCase = 1:nCases

    sourceTimingError = ...
        abs( ...
            meanSourcePeakTime(iCase,:) ...
            - experimentalPeakTime);


    [minimumTimingError,bestTimingIndex] = ...
        min(sourceTimingError);


    fprintf('\n%s\n',caseNames{iCase});


    fprintf( ...
        'Best timing gamma_k              : %.6f\n', ...
        gammaCandidates(bestTimingIndex));


    fprintf( ...
        'Mean CO2 source-peak time        : %.6f min\n', ...
        meanSourcePeakTime(iCase,bestTimingIndex));


    fprintf( ...
        'Experimental pressure-peak time  : %.6f min\n', ...
        experimentalPeakTime);


    fprintf( ...
        'Source timing difference         : %.6f min\n', ...
        minimumTimingError);


    fprintf( ...
        'Pressure-peak time at this gamma : %.6f min\n', ...
        meanPressurePeakTime(iCase,bestTimingIndex));


    fprintf( ...
        'Pressure peak at this gamma      : %.6f mmHg\n', ...
        meanPressurePeak(iCase,bestTimingIndex));


    fprintf( ...
        'Pressure RMSE at this gamma      : %.6f mmHg\n', ...
        meanPressureRMSE(iCase,bestTimingIndex));


    fprintf( ...
        'Regenerated amount               : %.6f mol/kg\n', ...
        meanQRemoved(iCase,bestTimingIndex));

end


%% ========================================================================
%  COMPOSITE DIAGNOSTIC
%
%  This remains diagnostic only.
% =========================================================================

diagnosticObjective = ...
    meanLogPressureRMSE ...
    + ...
    meanPeakTimeError / 20 ...
    + ...
    meanPeakPressureError / 20;


fprintf('\n');
fprintf('--- COMPOSITE DIAGNOSTIC MINIMA ---------------------------\n');


for iCase = 1:nCases

    [bestObjective,bestIndex] = ...
        min(diagnosticObjective(iCase,:));


    fprintf('\n%s\n',caseNames{iCase});


    fprintf( ...
        'Best composite gamma_k       : %.6f\n', ...
        gammaCandidates(bestIndex));


    fprintf( ...
        'Composite objective          : %.6f\n', ...
        bestObjective);


    fprintf( ...
        'Mean pressure RMSE           : %.6f mmHg\n', ...
        meanPressureRMSE(iCase,bestIndex));


    fprintf( ...
        'Mean pressure peak           : %.6f mmHg\n', ...
        meanPressurePeak(iCase,bestIndex));


    fprintf( ...
        'Mean pressure-peak time      : %.6f min\n', ...
        meanPressurePeakTime(iCase,bestIndex));


    fprintf( ...
        'Mean source-peak time        : %.6f min\n', ...
        meanSourcePeakTime(iCase,bestIndex));


    fprintf( ...
        'Mean regenerated amount      : %.6f mol/kg\n', ...
        meanQRemoved(iCase,bestIndex));

end


%% ========================================================================
%  TIMING RESPONSE DIAGNOSTIC
% =========================================================================

fprintf('\n');
fprintf('--- TIMING RESPONSE DIAGNOSTIC ----------------------------\n');


for iCase = 1:nCases

    sourceRange = ...
        max(meanSourcePeakTime(iCase,:)) ...
        - min(meanSourcePeakTime(iCase,:));


    pressurePeakRange = ...
        max(meanPressurePeakTime(iCase,:)) ...
        - min(meanPressurePeakTime(iCase,:));


    fprintf('\n%s\n',caseNames{iCase});


    fprintf( ...
        'Source-peak timing span across gamma : %.6f min\n', ...
        sourceRange);


    fprintf( ...
        'Pressure-peak timing span            : %.6f min\n', ...
        pressurePeakRange);


    fprintf( ...
        'Earliest modeled source peak         : %.6f min\n', ...
        min(meanSourcePeakTime(iCase,:)));


    fprintf( ...
        'Experimental peak time               : %.6f min\n', ...
        experimentalPeakTime);

end


%% ========================================================================
%  FIGURE 1 - SOURCE PEAK TIME
% =========================================================================

figure(1);


for iCase = 1:nCases

    semilogx( ...
        gammaCandidates, ...
        meanSourcePeakTime(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


yline( ...
    experimentalPeakTime, ...
    '--', ...
    'Experimental peak time');


xlabel('\gamma_k');

ylabel('Mean CO_2 source-peak time [min]');


title( ...
    'Phase 13H-K - Desorption Source Timing');


legend( ...
    [ ...
    caseNames
    {'Experimental pressure peak'} ...
    ], ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 2 - PRESSURE PEAK TIME
% =========================================================================

figure(2);


for iCase = 1:nCases

    semilogx( ...
        gammaCandidates, ...
        meanPressurePeakTime(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


yline( ...
    experimentalPeakTime, ...
    '--', ...
    'Experimental peak time');


xlabel('\gamma_k');

ylabel('Mean pressure-peak time [min]');


title( ...
    'Phase 13H-K - Pressure-Peak Timing');


legend( ...
    [ ...
    caseNames
    {'Experimental peak'} ...
    ], ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 3 - PRESSURE PEAK MAGNITUDE
% =========================================================================

figure(3);


for iCase = 1:nCases

    semilogx( ...
        gammaCandidates, ...
        meanPressurePeak(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


yline( ...
    experimentalPeakPressure, ...
    '--', ...
    'Experimental pressure peak');


xlabel('\gamma_k');

ylabel('Mean modeled pressure peak [mmHg]');


title( ...
    'Phase 13H-K - Pressure Peak vs Desorption Kinetics');


legend( ...
    [ ...
    caseNames
    {'Experimental peak'} ...
    ], ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 4 - REGENERATED AMOUNT
% =========================================================================

figure(4);


for iCase = 1:nCases

    semilogx( ...
        gammaCandidates, ...
        meanQRemoved(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


yline( ...
    mean( ...
        cellfun( ...
            @(x) x.qWork_mol_kg, ...
            reshape(results(1,1,:),[],1))), ...
    '--', ...
    'Experimental working capacity');


xlabel('\gamma_k');

ylabel('Mean regenerated amount [mol/kg]');


title( ...
    'Phase 13H-K - Regenerated Amount vs Desorption Kinetics');


legend( ...
    [ ...
    caseNames
    {'Experimental working capacity'} ...
    ], ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FINAL
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13H-K KINETIC DIAGNOSTIC EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    ['gamma_k is a diagnostic multiplier on the adsorption-derived ' ...
     'LDF coefficient.\n']);


fprintf( ...
    ['No desorption-specific kinetic multiplier is frozen in this ' ...
     'phase.\n']);


fprintf( ...
    ['The decision criterion is whether source timing can approach ' ...
     'the experimental ~18 min event.\n']);


fprintf('============================================================\n\n');