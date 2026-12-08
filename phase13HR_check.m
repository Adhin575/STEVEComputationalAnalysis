%% STEVE DIGITAL TWIN
%  Phase 13H-R - Absolute-Loading Structural Refinement
%
%  Purpose:
%
%  Determine whether the delayed / excessive regeneration-pressure
%  pulse is caused primarily by the absolute loading implied by the
%  cyclic fixed-point formulation.
%
%  No calibration occurs.
%
%  No new parameter is frozen.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13H-R - Absolute-Loading Structural Refinement\n');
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

pBase = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(pBase);


%% Phase 11 conditional adsorption parameters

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


%% ========================================================================
%  TWO SORPTION CASES
% =========================================================================

caseNames = ...
    { ...
    '13G diagnostic 40/64'
    '13H boundary optimum 0/70'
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


%% ========================================================================
%  SPECIFIED RESIDUAL-LOADING PROFILE
% =========================================================================

qResidualCandidates = ...
    [ ...
    0
    0.01
    0.05
    0.10
    0.25
    0.50
    1.00
    2.00
    5.00
    10.00 ...
    ];


nCases = ...
    numel(caseNames);


nResidual = ...
    numel(qResidualCandidates);


nCycles = ...
    numel(cycles);


results = ...
    cell(nCases,nResidual,nCycles);


%% ========================================================================
%  RUN PROFILE
% =========================================================================

fprintf( ...
    'Residual-loading candidates [mol/kg]: %s\n\n', ...
    mat2str(qResidualCandidates));


for iCase = 1:nCases

    p = ...
        pBase;


    p.model.kLDFActivationEnergy = ...
        Ek_kJ_mol(iCase) * ...
        1000;


    p.model.heatAdsorption = ...
        heat_kJ_mol(iCase) * ...
        1000;


    fprintf('\n');
    fprintf('------------------------------------------------------------\n');
    fprintf('%s\n',caseNames{iCase});
    fprintf('E_k = %.1f kJ/mol, |dH| = %.1f kJ/mol\n', ...
        Ek_kJ_mol(iCase), ...
        heat_kJ_mol(iCase));
    fprintf('------------------------------------------------------------\n');


    for iResidual = 1:nResidual

        fprintf( ...
            'Running qResidual = %.4f mol/kg ...\n', ...
            qResidualCandidates(iResidual));


        for iCycle = 1:nCycles

            results{iCase,iResidual,iCycle} = ...
                STEVE_DigitalTwin.analysis.regeneration.simulateSpecifiedResidualState( ...
                    p, ...
                    cycles{iCycle}, ...
                    effectiveHeaterPower_W, ...
                    qResidualCandidates(iResidual));

        end

    end

end


%% ========================================================================
%  AGGREGATE STORAGE
% =========================================================================

meanPRMSE = ...
    nan(nCases,nResidual);


meanLogPRMSE = ...
    nan(nCases,nResidual);


meanPeakPressureError = ...
    nan(nCases,nResidual);


meanPeakTimeError = ...
    nan(nCases,nResidual);


meanPeakModel = ...
    nan(nCases,nResidual);


meanPeakTimeModel = ...
    nan(nCases,nResidual);


meanQRemoved = ...
    nan(nCases,nResidual);


meanMaxSource = ...
    nan(nCases,nResidual);


meanSourceTime = ...
    nan(nCases,nResidual);


meanTRMSE = ...
    nan(nCases,nResidual);


%% ========================================================================
%  AGGREGATE
% =========================================================================

for iCase = 1:nCases

    for iResidual = 1:nResidual

        r = ...
            results(iCase,iResidual,:);


        r = ...
            r(:);


        meanPRMSE(iCase,iResidual) = ...
            mean(cellfun(@(x) x.pressureRMSE_mmHg,r));


        meanLogPRMSE(iCase,iResidual) = ...
            mean(cellfun(@(x) x.lateLogPressureRMSE,r));


        meanPeakPressureError(iCase,iResidual) = ...
            mean(cellfun(@(x) x.peakPressureAbsError_mmHg,r));


        meanPeakTimeError(iCase,iResidual) = ...
            mean(cellfun(@(x) x.peakTimeAbsError_min,r));


        meanPeakModel(iCase,iResidual) = ...
            mean(cellfun(@(x) x.pressurePeakModel_mmHg,r));


        meanPeakTimeModel(iCase,iResidual) = ...
            mean(cellfun(@(x) x.pressurePeakTimeModel_min,r));


        meanQRemoved(iCase,iResidual) = ...
            mean(cellfun(@(x) x.qRemoved_mol_kg,r));


        meanMaxSource(iCase,iResidual) = ...
            mean(cellfun(@(x) x.maximumSorptionSource_mol_s,r));


        meanSourceTime(iCase,iResidual) = ...
            mean(cellfun(@(x) x.maximumSorptionSourceTime_min,r));


        meanTRMSE(iCase,iResidual) = ...
            mean(cellfun(@(x) x.temperatureRMSE_K,r));

    end

end


%% ========================================================================
%  PRINT TABLES
% =========================================================================

for iCase = 1:nCases

    fprintf('\n');
    fprintf('============================================================\n');
    fprintf('%s\n',caseNames{iCase});
    fprintf('============================================================\n\n');


    fprintf( ...
        ['qResidual   qBefore*     T-RMSE    P-RMSE   LogP-RMSE   ' ...
         'PeakModel   PeakTime   PeakPErr   PeakTErr   qRemoved\n']);


    fprintf( ...
        [' mol/kg      mol/kg        K        mmHg                 ' ...
         'mmHg         min        mmHg        min       mol/kg\n']);


    fprintf( ...
        ['-------------------------------------------------------------' ...
         '------------------------------------------------\n']);


    for iResidual = 1:nResidual

        meanQWork = ...
            mean( ...
                cellfun( ...
                    @(x) x.qWork_mol_kg, ...
                    reshape( ...
                        results(iCase,iResidual,:), ...
                        [],1)));


        qBeforeMean = ...
            qResidualCandidates(iResidual) ...
            + meanQWork;


        fprintf( ...
            ['%8.3f    %8.3f      %7.3f    %7.3f     %8.4f    ' ...
             '%8.3f    %8.3f    %8.3f    %8.3f    %8.4f\n'], ...
            qResidualCandidates(iResidual), ...
            qBeforeMean, ...
            meanTRMSE(iCase,iResidual), ...
            meanPRMSE(iCase,iResidual), ...
            meanLogPRMSE(iCase,iResidual), ...
            meanPeakModel(iCase,iResidual), ...
            meanPeakTimeModel(iCase,iResidual), ...
            meanPeakPressureError(iCase,iResidual), ...
            meanPeakTimeError(iCase,iResidual), ...
            meanQRemoved(iCase,iResidual));

    end

end


%% ========================================================================
%  BEST PRESSURE POINT WITHIN EACH STRUCTURAL PROFILE
% =========================================================================

fprintf('\n');
fprintf('--- STRUCTURAL REFINEMENT MINIMA ---------------------------\n');


for iCase = 1:nCases

    structuralObjective = ...
        meanLogPRMSE(iCase,:) ...
        + ...
        meanPeakTimeError(iCase,:) / 20 ...
        + ...
        meanPeakPressureError(iCase,:) / 20;


    [bestObjective,bestIndex] = ...
        min(structuralObjective);


    fprintf('\n%s\n',caseNames{iCase});


    fprintf( ...
        'Lowest diagnostic objective qResidual : %.6f mol/kg\n', ...
        qResidualCandidates(bestIndex));


    fprintf( ...
        'Corresponding mean qBefore           : %.6f mol/kg\n', ...
        qResidualCandidates(bestIndex) ...
        + mean( ...
            cellfun( ...
                @(x) x.qWork_mol_kg, ...
                reshape(results(iCase,bestIndex,:),[],1))));


    fprintf( ...
        'Mean pressure RMSE                   : %.6f mmHg\n', ...
        meanPRMSE(iCase,bestIndex));


    fprintf( ...
        'Mean pressure peak                   : %.6f mmHg\n', ...
        meanPeakModel(iCase,bestIndex));


    fprintf( ...
        'Mean pressure-peak time              : %.6f min\n', ...
        meanPeakTimeModel(iCase,bestIndex));


    fprintf( ...
        'Mean peak-pressure abs error         : %.6f mmHg\n', ...
        meanPeakPressureError(iCase,bestIndex));


    fprintf( ...
        'Mean peak-time abs error             : %.6f min\n', ...
        meanPeakTimeError(iCase,bestIndex));


    fprintf( ...
        'Mean regenerated amount              : %.6f mol/kg\n', ...
        meanQRemoved(iCase,bestIndex));


    fprintf( ...
        'Diagnostic objective                 : %.6f\n', ...
        bestObjective);

end


%% ========================================================================
%  SOURCE-TIMING TABLE
% =========================================================================

fprintf('\n');
fprintf('--- DESORPTION SOURCE TIMING -------------------------------\n\n');


for iCase = 1:nCases

    fprintf('%s\n',caseNames{iCase});


    fprintf( ...
        'qResidual    MaxSource [mol/s]    SourcePeakTime [min]\n');


    fprintf( ...
        '-----------------------------------------------------\n');


    for iResidual = 1:nResidual

        fprintf( ...
            '%8.3f      %.6e            %8.3f\n', ...
            qResidualCandidates(iResidual), ...
            meanMaxSource(iCase,iResidual), ...
            meanSourceTime(iCase,iResidual));

    end


    fprintf('\n');

end


%% ========================================================================
%  FIGURE 1 - PEAK PRESSURE VS ABSOLUTE LOADING
% =========================================================================

figure(1);


for iCase = 1:nCases

    plot( ...
        qResidualCandidates, ...
        meanPeakModel(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


yline( ...
    mean( ...
        cellfun( ...
            @(x) x.pressurePeakExperimental_mmHg, ...
            reshape(results(1,1,:),[],1))), ...
    '--', ...
    'Experimental peak');


xlabel('Specified residual loading [mol/kg]');

ylabel('Mean modeled pressure peak [mmHg]');


title( ...
    'Phase 13H-R - Pressure Peak Sensitivity to Absolute Loading');


legend( ...
    [ ...
    caseNames
    {'Experimental peak'} ...
    ], ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 2 - PEAK TIME VS ABSOLUTE LOADING
% =========================================================================

figure(2);


for iCase = 1:nCases

    plot( ...
        qResidualCandidates, ...
        meanPeakTimeModel(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


yline( ...
    mean( ...
        cellfun( ...
            @(x) x.pressurePeakTimeExperimental_min, ...
            reshape(results(1,1,:),[],1))), ...
    '--', ...
    'Experimental peak time');


xlabel('Specified residual loading [mol/kg]');

ylabel('Mean modeled peak time [min]');


title( ...
    'Phase 13H-R - Pressure Peak Timing vs Absolute Loading');


legend( ...
    [ ...
    caseNames
    {'Experimental peak time'} ...
    ], ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 3 - PRESSURE RMSE
% =========================================================================

figure(3);


for iCase = 1:nCases

    semilogx( ...
        qResidualCandidates + 1e-4, ...
        meanPRMSE(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


xlabel('Specified residual loading [mol/kg]');

ylabel('Mean pressure RMSE [mmHg]');


title( ...
    'Phase 13H-R - Pressure Error vs Absolute Loading');


legend( ...
    caseNames, ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 4 - DESORPTION SOURCE PEAK TIME
% =========================================================================

figure(4);


for iCase = 1:nCases

    plot( ...
        qResidualCandidates, ...
        meanSourceTime(iCase,:), ...
        '-o', ...
        'LineWidth', ...
        1.5);


    hold on;

end


xlabel('Specified residual loading [mol/kg]');

ylabel('Peak CO_2 source time [min]');


title( ...
    'Phase 13H-R - Desorption Source Timing');


legend( ...
    caseNames, ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13H-R STRUCTURAL REFINEMENT EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    ['This diagnostic does NOT impose cyclic closure and does NOT ' ...
     'identify a physical residual loading.\n']);


fprintf( ...
    ['Its purpose is to determine whether absolute sorbent loading ' ...
     'controls the excessive delayed pressure pulse.\n']);


fprintf( ...
    ['No parameter is frozen in Phase 13H-R.\n']);


fprintf('============================================================\n\n');