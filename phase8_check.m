%% STEVE DIGITAL TWIN
%  Phase 8 - Multi-Cycle Adsorption / Desorption Manager
%
%  Objectives:
%
%   1. connect adsorption and regeneration automatically
%   2. preserve q and T between half-cycles
%   3. run multiple complete 160-minute cycles
%   4. verify cycle-to-cycle memory
%   5. generate per-cycle performance metrics
%
%  IMPORTANT:
%
%  Parameters remain verification-only.
%
%  This is NOT yet calibrated STEVE performance.

clear;
clc;
close all;


%% ========================================================================
%  HEADER
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 8 - Multi-Cycle Manager\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  VERIFICATION-ONLY SORPTION PARAMETERS
% =========================================================================

p.model.qSaturation = ...
    1.0;


p.model.langmuirBref = ...
    1.0e-3;


p.model.langmuirTref = ...
    294.0;


p.model.heatAdsorption = ...
    25000;


p.model.kLDF = ...
    1.0e-2;


%% ========================================================================
%  VERIFICATION-ONLY THERMAL PARAMETERS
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


fprintf('Verification-only sorption and thermal parameters loaded.\n');
fprintf('These are NOT calibrated STEVE values.\n\n');


%% ========================================================================
%  NUMBER OF COMPLETE CYCLES
%
%  Three cycles are particularly useful because the STEVE anomaly
%  experiments use early nominal cycles as a baseline before faults.
% =========================================================================

nCycles = ...
    3;


%% ========================================================================
%  INITIAL STATE
% =========================================================================

initialState = ...
    STEVE_DigitalTwin.model.cycleManager.initializeCycleState( ...
        p, ...
        'InitialLoading', ...
        0, ...
        'InitialTemperature', ...
        p.adsorption.T_in, ...
        'InitialGasConcentration', ...
        0);


%% ========================================================================
%  RUN MULTIPLE CYCLES
% =========================================================================

result = ...
    STEVE_DigitalTwin.model.cycleManager.runCycles( ...
        p, ...
        nCycles, ...
        'InitialState', ...
        initialState);


%% ========================================================================
%  TEST 1 - NUMBER OF CYCLES
% =========================================================================

assert( ...
    result.nCycles == nCycles, ...
    'Test 1 failed: incorrect number of cycles returned.');


assert( ...
    numel(result.cycles) == nCycles, ...
    'Test 1 failed: cycle storage is incomplete.');


fprintf('[PASS] Test 1 - Requested number of complete cycles executed\n');


%% ========================================================================
%  TEST 2 - ADSORPTION TO DESORPTION LOADING CONTINUITY
% =========================================================================

for k = 1:nCycles

    cycle = ...
        result.cycles{k};


    qAdsEnd = ...
        cycle.adsorption.q(:,end);


    qDesStart = ...
        cycle.desorption.q(:,1);


    errorQ = ...
        max( ...
            abs( ...
                qAdsEnd ...
                - qDesStart));


    assert( ...
        errorQ < 1e-12, ...
        ['Test 2 failed: adsorption -> desorption ' ...
         'loading state is discontinuous.']);

end


fprintf('[PASS] Test 2 - Adsorption-to-desorption loading continuity holds\n');


%% ========================================================================
%  TEST 3 - ADSORPTION TO DESORPTION TEMPERATURE CONTINUITY
% =========================================================================

for k = 1:nCycles

    cycle = ...
        result.cycles{k};


    TAdsEnd = ...
        cycle.adsorption.T(:,end);


    TDesStart = ...
        cycle.desorption.T(:,1);


    errorT = ...
        max( ...
            abs( ...
                TAdsEnd ...
                - TDesStart));


    assert( ...
        errorT < 1e-12, ...
        ['Test 3 failed: adsorption -> desorption ' ...
         'temperature state is discontinuous.']);

end


fprintf('[PASS] Test 3 - Adsorption-to-desorption temperature continuity holds\n');


%% ========================================================================
%  TEST 4 - DESORPTION TO NEXT ADSORPTION LOADING CONTINUITY
% =========================================================================

for k = 1:nCycles-1

    cycleCurrent = ...
        result.cycles{k};


    cycleNext = ...
        result.cycles{k+1};


    qDesEnd = ...
        cycleCurrent.desorption.q(:,end);


    qNextAdsStart = ...
        cycleNext.adsorption.q(:,1);


    errorQ = ...
        max( ...
            abs( ...
                qDesEnd ...
                - qNextAdsStart));


    assert( ...
        errorQ < 1e-12, ...
        ['Test 4 failed: desorption -> next adsorption ' ...
         'loading is discontinuous.']);

end


fprintf('[PASS] Test 4 - Desorption-to-next-adsorption loading continuity holds\n');


%% ========================================================================
%  TEST 5 - TEMPERATURE MEMORY BETWEEN CYCLES
% =========================================================================

for k = 1:nCycles-1

    cycleCurrent = ...
        result.cycles{k};


    cycleNext = ...
        result.cycles{k+1};


    TDesEnd = ...
        cycleCurrent.desorption.T(:,end);


    TNextAdsStart = ...
        cycleNext.adsorption.T(:,1);


    errorT = ...
        max( ...
            abs( ...
                TDesEnd ...
                - TNextAdsStart));


    assert( ...
        errorT < 1e-12, ...
        ['Test 5 failed: desorption -> next adsorption ' ...
         'temperature is discontinuous.']);

end


fprintf('[PASS] Test 5 - Cycle-to-cycle temperature memory is preserved\n');


%% ========================================================================
%  COMPUTE METRICS
% =========================================================================

metrics = ...
    cell( ...
        nCycles, ...
        1);


for k = 1:nCycles

    metrics{k} = ...
        STEVE_DigitalTwin.analysis.cycles.cycleMetrics( ...
            result.cycles{k});

end


%% ========================================================================
%  TEST 6 - POSITIVE ADSORPTION WORKING CAPACITY
% =========================================================================

workingCapacity = ...
    zeros(nCycles,1);


for k = 1:nCycles

    workingCapacity(k) = ...
        metrics{k}.adsorptionWorkingCapacity;

end


assert( ...
    all(workingCapacity > 0), ...
    'Test 6 failed: a cycle has non-positive adsorption working capacity.');


fprintf('[PASS] Test 6 - Every cycle has positive adsorption working capacity\n');


%% ========================================================================
%  TEST 7 - POSITIVE REGENERATION REMOVAL
% =========================================================================

regenRemoved = ...
    zeros(nCycles,1);


for k = 1:nCycles

    regenRemoved(k) = ...
        metrics{k}.regenerationLoadingRemoved;

end


assert( ...
    all(regenRemoved > 0), ...
    'Test 7 failed: a cycle has non-positive regeneration removal.');


fprintf('[PASS] Test 7 - Every cycle removes CO2 during regeneration\n');


%% ========================================================================
%  TEST 8 - RESIDUAL LOADING PHYSICAL
% =========================================================================

residualLoading = ...
    zeros(nCycles,1);


for k = 1:nCycles

    residualLoading(k) = ...
        metrics{k}.residualLoading;

end


assert( ...
    all(residualLoading >= 0), ...
    'Test 8 failed: residual loading became negative.');


assert( ...
    all(residualLoading <= p.model.qSaturation), ...
    'Test 8 failed: residual loading exceeded saturation capacity.');


fprintf('[PASS] Test 8 - Residual loading remains physically bounded\n');


%% ========================================================================
%  TEST 9 - NOMINAL CYCLES APPROACH REPEATABILITY
%
%  The verification system should move toward a repeatable cyclic state.
%  Compare residual loading change from Cycle 2 to Cycle 3.
% =========================================================================

if nCycles >= 3

    repeatabilityError = ...
        abs( ...
            residualLoading(end) ...
            - residualLoading(end-1));


    assert( ...
        repeatabilityError < 5e-3, ...
        ['Test 9 failed: nominal cycles are not approaching ' ...
         'repeatable residual loading.']);

else

    repeatabilityError = ...
        NaN;

end


fprintf('[PASS] Test 9 - Nominal cycles approach repeatable behavior\n');

%% ========================================================================
%  TEST 10 - CONTINUOUS HISTORY
% =========================================================================

history = ...
    STEVE_DigitalTwin.analysis.cycles.concatenateHistories( ...
        result);


%% Timeline diagnostic

dtHistory = ...
    diff(history.t);


fprintf('\n');
fprintf('--- CONTINUOUS-TIMELINE DIAGNOSTIC --------------------------\n');

fprintf( ...
    'Number of history samples  : %d\n', ...
    numel(history.t));

fprintf( ...
    'Initial global time        : %.6f s\n', ...
    history.t(1));

fprintf( ...
    'Final global time          : %.6f s\n', ...
    history.t(end));

fprintf( ...
    'Minimum time increment     : %.12f s\n', ...
    min(dtHistory));

fprintf( ...
    'Maximum time increment     : %.12f s\n', ...
    max(dtHistory));

fprintf( ...
    'Non-positive increments    : %d\n\n', ...
    sum(dtHistory <= 0));


%% Strictly increasing time check

assert( ...
    all(dtHistory > 0), ...
    'Test 10 failed: concatenated time history is not strictly increasing.');


fprintf('[PASS] Test 10 - Continuous multi-cycle timeline constructed\n');
%% ========================================================================
%  TEST 10 - CONTINUOUS HISTORY
% =========================================================================

history = ...
    STEVE_DigitalTwin.analysis.cycles.concatenateHistories( ...
        result);


assert( ...
    all(diff(history.t) > 0), ...
    'Test 10 failed: concatenated time history is not strictly increasing.');


fprintf('[PASS] Test 10 - Continuous multi-cycle timeline constructed\n');


%% ========================================================================
%  REPORT CYCLE METRICS
% =========================================================================

fprintf('\n');
fprintf('--- CYCLE-BY-CYCLE PERFORMANCE ------------------------------\n');


for k = 1:nCycles

    fprintf('\n');
    fprintf('Cycle %d\n', k);

    fprintf( ...
        '  Adsorption working capacity : %.6f mol/kg\n', ...
        metrics{k}.adsorptionWorkingCapacity);

    fprintf( ...
        '  Regeneration loading removed: %.6f mol/kg\n', ...
        metrics{k}.regenerationLoadingRemoved);

    fprintf( ...
        '  Residual loading             : %.6f mol/kg\n', ...
        metrics{k}.residualLoading);

    fprintf( ...
        '  CO2 adsorbed                 : %.8f mol\n', ...
        metrics{k}.molesAdsorbed);

    fprintf( ...
        '  CO2 desorbed                 : %.8f mol\n', ...
        metrics{k}.molesDesorbed);

    %% ------------------------------------------------------------------------
    %  5% THRESHOLD
    % -------------------------------------------------------------------------

    if metrics{k}.startupSlip05

        fprintf( ...
            '  Startup 5%% threshold       : %.3f min\n', ...
            metrics{k}.first05 / 60);


        if metrics{k}.recoveryBelow05

            fprintf( ...
                '  Sustained 5%% breakthrough: %.3f min\n', ...
                metrics{k}.tb05 / 60);

        else

            fprintf( ...
                '  Main 5%% breakthrough     : N/A - outlet never recovers below 5%%\n');

        end

    else

        fprintf( ...
            '  5%% breakthrough             : %.3f min\n', ...
            metrics{k}.tb05 / 60);

    end


    %% ------------------------------------------------------------------------
    %  50% THRESHOLD
    % -------------------------------------------------------------------------

    if metrics{k}.startupSlip50

        fprintf( ...
            '  Startup 50%% threshold      : %.3f min\n', ...
            metrics{k}.first50 / 60);


        if metrics{k}.recoveryBelow50

            fprintf( ...
                '  Sustained 50%% breakthrough: %.3f min\n', ...
                metrics{k}.tb50 / 60);

        else

            fprintf( ...
                '  Main 50%% breakthrough    : N/A\n');

        end

    else

        fprintf( ...
            '  50%% breakthrough            : %.3f min\n', ...
            metrics{k}.tb50 / 60);

    end


    %% ------------------------------------------------------------------------
    %  95% THRESHOLD
    % -------------------------------------------------------------------------

    if metrics{k}.startupSlip95

        fprintf( ...
            '  Startup 95%% threshold      : %.3f min\n', ...
            metrics{k}.first95 / 60);


        if metrics{k}.recoveryBelow95

            fprintf( ...
                '  Sustained 95%% breakthrough: %.3f min\n', ...
                metrics{k}.tb95 / 60);

        else

            fprintf( ...
                '  Main 95%% breakthrough    : N/A\n');

        end

    else

        fprintf( ...
            '  95%% breakthrough            : %.3f min\n', ...
            metrics{k}.tb95 / 60);

    end

end


fprintf('\n');
fprintf('--- CYCLIC REPEATABILITY ------------------------------------\n');

fprintf( ...
    'Cycle 2 -> Cycle 3 residual loading change: %.8f mol/kg\n', ...
    repeatabilityError);


%% ========================================================================
%  FIGURE 1 - MULTI-CYCLE OUTLET CO2
% =========================================================================

figure(1);

plot( ...
    history.t / 60, ...
    history.normalizedOutlet, ...
    'LineWidth', ...
    1.3);

xlabel('Elapsed time [min]');
ylabel('C_{out}/C_{in}');

title('Phase 8 - Multi-Cycle CO_2 Breakthrough');

grid on;

ylim([0 1.05]);


%% ========================================================================
%  FIGURE 2 - MEAN BED LOADING
% =========================================================================

figure(2);

plot( ...
    history.t / 60, ...
    history.meanLoading, ...
    'LineWidth', ...
    1.3);

xlabel('Elapsed time [min]');
ylabel('Mean q [mol CO_2/kg]');

title('Phase 8 - Multi-Cycle Mean Sorbent Loading');

grid on;


%% ========================================================================
%  FIGURE 3 - BED TEMPERATURE
% =========================================================================

figure(3);

plot( ...
    history.t / 60, ...
    history.meanTemperature, ...
    'LineWidth', ...
    1.3);

xlabel('Elapsed time [min]');
ylabel('Mean bed temperature [K]');

title('Phase 8 - Multi-Cycle Bed Temperature');

grid on;


%% ========================================================================
%  FIGURE 4 - PRESSURE HISTORY
% =========================================================================

figure(4);

plot( ...
    history.t / 60, ...
    history.pressure_mmHg, ...
    'LineWidth', ...
    1.3);

xlabel('Elapsed time [min]');
ylabel('Absolute pressure [mmHg]');

title('Phase 8 - Multi-Cycle Pressure History');

grid on;


%% ========================================================================
%  FIGURE 5 - RESIDUAL LOADING PER CYCLE
% =========================================================================

cycleNumbers = ...
    (1:nCycles).';


figure(5);

plot( ...
    cycleNumbers, ...
    residualLoading, ...
    'o-', ...
    'LineWidth', ...
    1.5);

xlabel('Cycle number');
ylabel('Residual q after regeneration [mol/kg]');

title('Phase 8 - Residual CO_2 Loading');

grid on;


%% ========================================================================
%  FIGURE 6 - WORKING CAPACITY PER CYCLE
% =========================================================================

figure(6);

plot( ...
    cycleNumbers, ...
    workingCapacity, ...
    'o-', ...
    'LineWidth', ...
    1.5);

xlabel('Cycle number');
ylabel('Adsorption working capacity [mol/kg]');

title('Phase 8 - Working Capacity by Cycle');

grid on;


%% ========================================================================
%  FIGURE 7 - REGENERATION EFFECTIVENESS
% =========================================================================

regenEffectiveness = ...
    zeros(nCycles,1);


for k = 1:nCycles

    regenEffectiveness(k) = ...
        metrics{k}.regenerationEffectiveness;

end


figure(7);

plot( ...
    cycleNumbers, ...
    regenEffectiveness, ...
    'o-', ...
    'LineWidth', ...
    1.5);

xlabel('Cycle number');
ylabel('\eta_{regen} [-]');

title('Phase 8 - Regeneration Effectiveness');

grid on;


%% ========================================================================
%  FINAL STATUS
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 8 MULTI-CYCLE MANAGER CHECKS PASSED\n');
fprintf('============================================================\n\n');