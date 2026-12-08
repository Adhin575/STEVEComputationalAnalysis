%% STEVE DIGITAL TWIN
%  Phase 7 - Nominal Thermal-Vacuum Regeneration
%
%  Phase 7 uses:
%
%       prescribed vacuum pressure
%       temperature-ramp heater controller
%       Langmuir equilibrium
%       LDF reversible kinetics
%       desorption thermal coupling
%
%  Dynamic pumping-speed pressure physics is NOT implemented yet.

clear;
clc;
close all;


%% ========================================================================
%  HEADER
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 7 - Nominal Thermal-Vacuum Regeneration\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  LOAD PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();

STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  VERIFICATION-ONLY SORPTION PARAMETERS
% =========================================================================

p.model.qSaturation = 1.0;

p.model.langmuirBref = 1.0e-3;

p.model.langmuirTref = 294.0;

p.model.heatAdsorption = 25000;

p.model.kLDF = 1.0e-2;


%% ========================================================================
%  VERIFICATION-ONLY THERMAL PARAMETERS
% =========================================================================

p.model.sorbentCp = 900;

p.model.gasCpMolar = 29.1;

p.model.wallThermalCapacitance = 40;

p.model.UA = 0.20;

p.model.heaterEfficiency = 1.0;


fprintf('Verification-only sorption and thermal parameters loaded.\n');
fprintf('These are NOT calibrated STEVE values.\n\n');


%% ========================================================================
%  STEP 1 - GENERATE END-OF-ADSORPTION STATE
%
%  This provides physically continuous initial conditions for regeneration.
% =========================================================================

adsorptionTime = ...
    linspace( ...
        0, ...
        p.adsorption.duration, ...
        4801);


adsorptionResult = ...
    STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal( ...
        p, ...
        'HeaterPower', ...
        0, ...
        'TimeVector', ...
        adsorptionTime);


qInitialDesorption = ...
    adsorptionResult.q(:,end);


TInitialDesorption = ...
    adsorptionResult.T(:,end);


fprintf('End-of-adsorption state generated.\n');


%% ========================================================================
%  STEP 2 - RUN 80-MIN NOMINAL REGENERATION
% =========================================================================

desorptionTime = ...
    linspace( ...
        0, ...
        p.desorption.duration, ...
        4801);


result = ...
    STEVE_DigitalTwin.model.desorptionCycle.simulatePrescribedVacuum( ...
        p, ...
        'InitialLoading', ...
        qInitialDesorption, ...
        'InitialTemperature', ...
        TInitialDesorption, ...
        'InitialPressure', ...
        p.adsorption.P_in, ...
        'TargetPressure', ...
        p.desorption.nominalPressureMax, ...
        'VacuumTimeConstant', ...
        120, ...
        'CO2MoleFractionProxy', ...
        p.adsorption.yCO2_in, ...
        'TemperatureRampRate', ...
        5/60, ...
        'HeaterKp', ...
        25, ...
        'MaxHeaterPower', ...
        p.desorption.nominalHeaterPower, ...
        'TargetTemperature', ...
        p.desorption.targetTemperature, ...
        'TimeVector', ...
        desorptionTime);


%% ========================================================================
%  TEST 1 - STATE DIMENSIONS
% =========================================================================

N = ...
    p.numerics.nAxialCells;


assert( ...
    size(result.q,1) == N && ...
    size(result.T,1) == N, ...
    'Test 1 failed: desorption state dimensions are incorrect.');


fprintf('[PASS] Test 1 - q-T regeneration state dimensions are correct\n');


%% ========================================================================
%  TEST 2 - PRESSURE FALLS TOWARD VACUUM TARGET
% =========================================================================

assert( ...
    result.pressure(end) < ...
    result.pressure(1), ...
    'Test 2 failed: regeneration pressure did not decrease.');


assert( ...
    abs( ...
        result.pressure(end) ...
        - p.desorption.nominalPressureMax) ...
    / p.desorption.nominalPressureMax ...
    < 1e-6, ...
    'Test 2 failed: final pressure did not approach target vacuum.');


fprintf('[PASS] Test 2 - Pressure approaches nominal vacuum target\n');


%% ========================================================================
%  TEST 3 - TEMPERATURE RISES
% =========================================================================

assert( ...
    max(result.meanTemperature) > ...
    result.meanTemperature(1), ...
    'Test 3 failed: bed did not heat during regeneration.');


fprintf('[PASS] Test 3 - Heater raises bed temperature\n');


%% ========================================================================
%  TEST 4 - TARGET TEMPERATURE REACHED
% =========================================================================

finalTemperatureError = ...
    abs( ...
        result.meanTemperature(end) ...
        - p.desorption.targetTemperature);


assert( ...
    finalTemperatureError < 2.0, ...
    'Test 4 failed: final mean temperature is too far from target.');


fprintf('[PASS] Test 4 - Bed approaches regeneration temperature target\n');


%% ========================================================================
%  TEST 5 - NET DESORPTION OCCURS
% =========================================================================

assert( ...
    result.meanLoading(end) < ...
    result.meanLoading(1), ...
    'Test 5 failed: sorbent loading did not decrease.');


fprintf('[PASS] Test 5 - Net CO2 desorption occurs\n');


%% ========================================================================
%  TEST 6 - LOADING REMAINS PHYSICAL
% =========================================================================

assert( ...
    all(result.q(:) >= -1e-10), ...
    'Test 6 failed: negative sorbent loading encountered.');


assert( ...
    all(result.q(:) <= p.model.qSaturation * (1 + 1e-6)), ...
    'Test 6 failed: loading exceeded saturation capacity.');


fprintf('[PASS] Test 6 - Sorbent loading remains physically bounded\n');


%% ========================================================================
%  TEST 7 - FINAL LOADING APPROACHES LOW-PRESSURE EQUILIBRIUM
% =========================================================================

finalMeanQ = ...
    result.meanLoading(end);


finalMeanQStar = ...
    result.qStarMean(end);


assert( ...
    finalMeanQ > finalMeanQStar, ...
    ['Test 7 failed: final loading crossed below the ' ...
     'prescribed equilibrium state.']);


relativeEquilibriumGap = ...
    (finalMeanQ - finalMeanQStar) / ...
    max(result.meanLoading(1),1e-12);


assert( ...
    relativeEquilibriumGap < 0.02, ...
    ['Test 7 failed: regeneration did not approach ' ...
     'low-pressure equilibrium sufficiently.']);


fprintf('[PASS] Test 7 - Regeneration approaches low-pressure equilibrium\n');


%% ========================================================================
%  TEST 8 - DESORPTION CONSUMES SORPTION ENERGY
% =========================================================================

energy = ...
    STEVE_DigitalTwin.analysis.regeneration.energyClosure(result);


assert( ...
    energy.sorptionEnergy < 0, ...
    'Test 8 failed: desorption did not consume sorption energy.');


fprintf('[PASS] Test 8 - Desorption thermal sign is correct\n');


%% ========================================================================
%  TEST 9 - REGENERATION ENERGY CLOSURE
% =========================================================================

fprintf('\n');
fprintf('--- REGENERATION ENERGY-CLOSURE DIAGNOSTIC -----------------\n');

fprintf( ...
    'Heater energy              : %.6f J\n', ...
    energy.heaterEnergy);

fprintf( ...
    'Sorption energy            : %.6f J\n', ...
    energy.sorptionEnergy);

fprintf( ...
    'Environmental heat loss    : %.6f J\n', ...
    energy.lossEnergy);

fprintf( ...
    'Net thermal input          : %.6f J\n', ...
    energy.netInputEnergy);

fprintf( ...
    'Stored-energy change       : %.6f J\n', ...
    energy.deltaStoredEnergy);

fprintf( ...
    'Energy residual            : %.8e J\n', ...
    energy.residual);

fprintf( ...
    'Relative energy residual   : %.8e\n\n', ...
    energy.relativeResidual);


assert( ...
    abs(energy.relativeResidual) < 1e-4, ...
    'Test 9 failed: regeneration energy balance does not close.');


fprintf('[PASS] Test 9 - Regeneration thermal energy balance closes\n');


%% ========================================================================
%  TEST 10 - REGENERATION PERFORMANCE METRICS
% =========================================================================

metrics = ...
    STEVE_DigitalTwin.analysis.regeneration.regenerationMetrics(result);


assert( ...
    metrics.molesDesorbed > 0, ...
    'Test 10 failed: calculated desorbed CO2 is not positive.');


assert( ...
    metrics.effectiveness > 0 && ...
    metrics.effectiveness <= 1.01, ...
    'Test 10 failed: regeneration effectiveness is invalid.');


fprintf('[PASS] Test 10 - Regeneration performance metrics are physical\n');


%% ========================================================================
%  REPORT
% =========================================================================

fprintf('\n');
fprintf('--- NOMINAL REGENERATION RESULTS ----------------------------\n');

fprintf( ...
    'Initial mean loading        : %.6f mol/kg\n', ...
    metrics.initialMeanLoading);

fprintf( ...
    'Final mean loading          : %.6f mol/kg\n', ...
    metrics.finalMeanLoading);

fprintf( ...
    'Final equilibrium loading   : %.6f mol/kg\n', ...
    metrics.finalEquilibriumLoading);

fprintf( ...
    'Loading removed             : %.6f mol/kg\n', ...
    metrics.loadingRemoved);

fprintf( ...
    'CO2 desorbed                : %.8f mol\n', ...
    metrics.molesDesorbed);

fprintf( ...
    'Initial loading removed     : %.3f %%\n', ...
    100 * metrics.fractionInitialLoadingRemoved);

fprintf( ...
    'Regeneration effectiveness  : %.6f\n', ...
    metrics.effectiveness);


fprintf('\n');
fprintf('--- VACUUM RESPONSE -----------------------------------------\n');

fprintf( ...
    'Initial pressure            : %.3f mmHg\n', ...
    result.pressure_mmHg(1));

fprintf( ...
    'Final pressure              : %.3f mmHg\n', ...
    result.pressure_mmHg(end));


fprintf('\n');
fprintf('--- THERMAL RESPONSE ----------------------------------------\n');

fprintf( ...
    'Initial mean temperature    : %.3f K\n', ...
    result.meanTemperature(1));

fprintf( ...
    'Peak mean temperature       : %.3f K\n', ...
    max(result.meanTemperature));

fprintf( ...
    'Final mean temperature      : %.3f K\n', ...
    result.meanTemperature(end));

fprintf( ...
    'Final temperature command   : %.3f K\n', ...
    result.temperatureCommand(end));

fprintf( ...
    'Maximum heater power        : %.3f W\n', ...
    max(result.heaterPower));


%% ========================================================================
%  FIGURE 1 - VACUUM PRESSURE
% =========================================================================

figure(1);

plot( ...
    result.t / 60, ...
    result.pressure_mmHg, ...
    'LineWidth', ...
    1.5);

hold on;

yline( ...
    p.desorption.nominalPressureMax_mmHg, ...
    '--');

xlabel('Desorption time [min]');
ylabel('Absolute pressure [mmHg]');

title('Phase 7 - Prescribed Nominal Vacuum Response');

grid on;


%% ========================================================================
%  FIGURE 2 - TEMPERATURE AND COMMAND
% =========================================================================

figure(2);

plot( ...
    result.t / 60, ...
    result.meanTemperature, ...
    'LineWidth', ...
    1.5);

hold on;

plot( ...
    result.t / 60, ...
    result.temperatureCommand, ...
    '--', ...
    'LineWidth', ...
    1.5);

xlabel('Desorption time [min]');
ylabel('Temperature [K]');

title('Phase 7 - Regeneration Temperature');

legend( ...
    'Mean bed temperature', ...
    'Commanded temperature', ...
    'Location', ...
    'best');

grid on;


%% ========================================================================
%  FIGURE 3 - HEATER POWER
% =========================================================================

figure(3);

plot( ...
    result.t / 60, ...
    result.heaterPower, ...
    'LineWidth', ...
    1.5);

xlabel('Desorption time [min]');
ylabel('Heater power [W]');

title('Phase 7 - Heater Power Command');

grid on;


%% ========================================================================
%  FIGURE 4 - MEAN LOADING AND EQUILIBRIUM
% =========================================================================

figure(4);

plot( ...
    result.t / 60, ...
    result.meanLoading, ...
    'LineWidth', ...
    1.5);

hold on;

plot( ...
    result.t / 60, ...
    result.qStarMean, ...
    '--', ...
    'LineWidth', ...
    1.5);

xlabel('Desorption time [min]');
ylabel('CO_2 loading [mol/kg]');

title('Phase 7 - CO_2 Regeneration');

legend( ...
    'Mean actual loading q', ...
    'Mean equilibrium loading q^*', ...
    'Location', ...
    'best');

grid on;


%% ========================================================================
%  FIGURE 5 - AXIAL LOADING PROFILES
% =========================================================================

snapshotMinutes = ...
    [0 10 20 40 80];


figure(5);

hold on;


for k = 1:numel(snapshotMinutes)

    targetTime = ...
        snapshotMinutes(k) * 60;


    [~,idx] = ...
        min( ...
            abs( ...
                result.t ...
                - targetTime));


    plot( ...
        result.zNormalized, ...
        result.q(:,idx), ...
        'LineWidth', ...
        1.5, ...
        'DisplayName', ...
        sprintf('%g min', snapshotMinutes(k)));

end


xlabel('Normalized axial position z/L');
ylabel('q [mol CO_2/kg sorbent]');

title('Phase 7 - Axial Loading During Regeneration');

legend('Location','best');

grid on;


%% ========================================================================
%  FINAL STATUS
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 7 NOMINAL REGENERATION MODEL CHECKS PASSED\n');
fprintf('============================================================\n\n');