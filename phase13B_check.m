%% STEVE DIGITAL TWIN
%  Phase 13B - Temperature-Dependent Desorption Kinetics Diagnostic
%
%  Purpose:
%
%  Determine whether regeneration is strongly limited by the
%  temperature dependence of the LDF kinetic coefficient.
%
%  This is a PARAMETER PROFILE, not a calibration.
%
%  Frozen:
%
%       Phase 13A nominal effective pump speed
%
%       S_nom = 1.02457554e-05 m^3/s
%
%  Conditional adsorption parameters from Phase 11 are retained.
%
%  No degraded-vacuum fault is introduced:
%
%       alpha_v = 1


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13B - Temperature-Dependent Kinetics Diagnostic\n');
fprintf('============================================================\n\n');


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
% [mol/kg]
%
% Conditional profile point from Phase 11.
% NOT an independently identified physical saturation capacity.


p.model.langmuirBref = ...
    8.78915717e-03;
% [1/Pa]


p.model.langmuirTref = ...
    294.0;
% [K]


p.model.heatAdsorption = ...
    25000;
% [J/mol]
%
% Diagnostic baseline only.
% This value is NOT frozen by Phase 13B.


p.model.kLDF = ...
    1.53241493e-05;

% Shared capacity-informed Phase 11 adsorption reference (thermal/fault inputs unchanged).
p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);

% [1/s]


p.model.kLDFTref = ...
    294.0;
% [K]


%% ========================================================================
%  PROVISIONAL THERMAL PARAMETERS
%
%  These are used only to provide a representative heated-regeneration
%  trajectory for this kinetic sensitivity test.
%
%  They are NOT calibrated or frozen by Phase 13B.
% =========================================================================

p.model.sorbentCp = ...
    900;
% [J/(kg K)]


p.model.gasCpMolar = ...
    29.1;
% [J/(mol K)]


p.model.wallThermalCapacitance = ...
    40;
% [J/K]


p.model.UA = ...
    0.20;
% [W/K]


p.model.heaterEfficiency = ...
    1.0;


%% ========================================================================
%  PROVISIONAL HEATER PARAMETERS
% =========================================================================

p.desorption.nominalHeaterPower = ...
    120;
% [W]


p.desorption.heaterRampRate = ...
    5 / 60;
% [K/s]


p.desorption.heaterKp = ...
    25;
% [W/K]


%% ========================================================================
%  FROZEN PHASE 13A VACUUM PARAMETER
% =========================================================================

p.model.nominalPumpSpeed = ...
    1.02457554e-05;
% [m^3/s]


p.fault.vacuumEffectivenessNominal = ...
    1.0;


fprintf( ...
    'Frozen Phase 13A pump speed : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'Frozen Phase 13A pump speed : %.6f L/min\n\n', ...
    p.model.nominalPumpSpeed * ...
    60 * ...
    1000);


%% ========================================================================
%  DIAGNOSTIC INITIAL CONDITIONS
% =========================================================================

initialLoading = ...
    0.628120;
% [mol/kg]
%
% Represents the experimentally observed cyclic CO2 working-capacity
% scale. In Phase 13B this is a diagnostic initial releasable loading,
% not yet an identified absolute sorbent loading.


initialTemperature = ...
    294.0;
% [K]


initialPressure = ...
    101325;
% [Pa]


initialCO2MoleFraction = ...
    0.003;


%% ========================================================================
%  ACTIVATION-ENERGY PROFILE
% =========================================================================

Ek_kJ_mol = ...
    [ ...
     0
    10
    20
    30
    40
    50
    60 ...
    ];


Ek_J_mol = ...
    Ek_kJ_mol * ...
    1000;


fprintf( ...
    'E_k candidates [kJ/mol]: %s\n\n', ...
    mat2str(Ek_kJ_mol.'));


%% ========================================================================
%  REFERENCE-TEMPERATURE CHECK
%
%  Every activation-energy value must preserve:
%
%       k(Tref) = kRef
% =========================================================================

fprintf( ...
    '--- REFERENCE-TEMPERATURE KINETIC CHECK --------------------\n');


for k = 1:numel(Ek_J_mol)

    kAtReference = ...
        STEVE_DigitalTwin.core.adsorption.temperatureRateConstant( ...
            p.model.kLDF, ...
            p.model.kLDFTref, ...
            p.model.kLDFTref, ...
            Ek_J_mol(k));


    assert( ...
        abs(kAtReference - p.model.kLDF) ...
        < 1e-12 * max(1,p.model.kLDF), ...
        'k(Tref) does not equal kRef.' );

end


fprintf( ...
    '[PASS] All candidates preserve k(Tref) = kRef\n\n');


%% ========================================================================
%  RUN PROFILE
% =========================================================================

fprintf('Running kinetic activation-energy profile...\n\n');


profile = ...
    STEVE_DigitalTwin.analysis.regeneration.kineticActivationProfile( ...
        p, ...
        Ek_J_mol, ...
        initialLoading, ...
        initialTemperature, ...
        initialPressure, ...
        initialCO2MoleFraction);


%% ========================================================================
%  RESULTS
% =========================================================================

fprintf( ...
    '--- PHASE 13B KINETIC PROFILE RESULTS ----------------------\n\n');


fprintf( ...
    [' E_k       k(Ttarget)      qFinal       Removed       ' ...
     'Regen       t50       t90\n']);


fprintf( ...
    ['kJ/mol        1/s          mol/kg       mol/kg          %%' ...
     '        min       min\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '-----------------\n']);


for k = 1:numel(Ek_kJ_mol)

    fprintf( ...
        ['%5.1f     %.6e     %.6f     %.6f      %7.3f     ' ...
         '%8.3f  %8.3f\n'], ...
        profile.activationEnergy_kJ_mol(k), ...
        profile.kTarget_1_s(k), ...
        profile.finalLoading_mol_kg(k), ...
        profile.loadingRemoved_mol_kg(k), ...
        100 * profile.regenerationFraction(k), ...
        profile.t50_s(k) / 60, ...
        profile.t90_s(k) / 60);

end


%% ========================================================================
%  VACUUM RESPONSE
% =========================================================================

fprintf('\n');
fprintf('--- VACUUM RESPONSE ----------------------------------------\n\n');


fprintf( ...
    [' E_k        t20 [s]       Pmin [mmHg]       ' ...
     'Pfinal [mmHg]\n']);


fprintf( ...
    '-------------------------------------------------------------\n');


for k = 1:numel(Ek_kJ_mol)

    fprintf( ...
        '%5.1f      %8.3f         %10.5f          %10.5f\n', ...
        profile.activationEnergy_kJ_mol(k), ...
        profile.t20_s(k), ...
        profile.minimumPressure_mmHg(k), ...
        profile.finalPressure_mmHg(k));

end


%% ========================================================================
%  THERMAL RESPONSE
% =========================================================================

fprintf('\n');
fprintf('--- THERMAL RESPONSE ---------------------------------------\n\n');


fprintf( ...
    ' E_k        Tmax [C]        Tfinal [C]\n');


fprintf( ...
    '-------------------------------------------\n');


for k = 1:numel(Ek_kJ_mol)

    fprintf( ...
        '%5.1f       %9.3f        %9.3f\n', ...
        profile.activationEnergy_kJ_mol(k), ...
        profile.maximumTemperature_C(k), ...
        profile.finalTemperature_C(k));

end


%% ========================================================================
%  PLATEAU DIAGNOSTIC
%
%  Compare the final two profile cases.
% =========================================================================

regen = ...
    profile.regenerationFraction;


plateauDifference_percentPoints = ...
    100 * ...
    abs( ...
        regen(end) ...
        - regen(end-1));


fprintf('\n');
fprintf('--- KINETIC-LIMITATION DIAGNOSTIC --------------------------\n');


fprintf( ...
    ['Change in regeneration between E_k = %.1f and %.1f ' ...
     'kJ/mol : %.6f percentage points\n'], ...
    Ek_kJ_mol(end-1), ...
    Ek_kJ_mol(end), ...
    plateauDifference_percentPoints);


if plateauDifference_percentPoints < 0.1

    fprintf('\n');
    fprintf( ...
        ['Interpretation: regeneration has reached an effective ' ...
         'kinetic plateau.\n']);


    fprintf( ...
        ['Increasing the temperature dependence of k_LDF further ' ...
         'is unlikely to solve the regeneration deficit.\n']);


    fprintf( ...
        ['The dominant limitation should next be investigated in ' ...
         'the high-temperature equilibrium model.\n']);

else

    fprintf('\n');
    fprintf( ...
        ['Interpretation: regeneration remains sensitive to the ' ...
         'kinetic activation-energy profile.\n']);


    fprintf( ...
        ['Do not yet classify the regeneration model as ' ...
         'equilibrium-limited.\n']);

end


%% ========================================================================
%  BASIC CHECKS
% =========================================================================

assert( ...
    all(isfinite(profile.kTarget_1_s)), ...
    'Non-finite kinetic coefficients were produced.');


assert( ...
    all(profile.kTarget_1_s > 0), ...
    'Non-positive kinetic coefficient was produced.');


assert( ...
    all(isfinite(profile.finalLoading_mol_kg)), ...
    'Non-finite final loading was produced.');


assert( ...
    all(profile.finalLoading_mol_kg >= 0), ...
    'Negative final sorbent loading was produced.');


assert( ...
    all(profile.regenerationFraction >= 0), ...
    'Negative regeneration fraction was produced.');


assert( ...
    all(profile.regenerationFraction <= 1 + 1e-6), ...
    'Regeneration fraction exceeds unity.');


fprintf('\n');
fprintf('[PASS] Phase 13B kinetic states are finite and physical\n');


%% ========================================================================
%  FIGURE 1 - KINETIC COEFFICIENT
% =========================================================================

figure(1);


semilogy( ...
    profile.activationEnergy_kJ_mol, ...
    profile.kTarget_1_s, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('Kinetic activation energy E_k [kJ/mol]');

ylabel('k_{LDF}(T_{target}) [1/s]');


title( ...
    'Phase 13B - Temperature-Dependent LDF Kinetics');


grid on;


%% ========================================================================
%  FIGURE 2 - REGENERATION FRACTION
% =========================================================================

figure(2);


plot( ...
    profile.activationEnergy_kJ_mol, ...
    100 * ...
    profile.regenerationFraction, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('Kinetic activation energy E_k [kJ/mol]');

ylabel('Regeneration fraction [%]');


title( ...
    'Phase 13B - Kinetic Sensitivity of Regeneration');


grid on;


%% ========================================================================
%  FIGURE 3 - FINAL LOADING
% =========================================================================

figure(3);


plot( ...
    profile.activationEnergy_kJ_mol, ...
    profile.finalLoading_mol_kg, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('Kinetic activation energy E_k [kJ/mol]');

ylabel('Final sorbent loading [mol/kg]');


title( ...
    'Phase 13B - Final Loading vs Kinetic Activation Energy');


grid on;


%% ========================================================================
%  FIGURE 4 - LOADING HISTORIES
% =========================================================================

figure(4);


for k = 1:numel(Ek_kJ_mol)

    sim = ...
        profile.simulations{k};


    plot( ...
        sim.t / 60, ...
        sim.meanLoading, ...
        'LineWidth', ...
        1.2);


    hold on;

end


xlabel('Regeneration time [min]');

ylabel('Mean sorbent loading [mol/kg]');


title( ...
    'Phase 13B - Loading Histories');


legend( ...
    compose( ...
        'E_k = %.0f kJ/mol', ...
        Ek_kJ_mol), ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 5 - PRESSURE HISTORIES
% =========================================================================

figure(5);


for k = 1:numel(Ek_kJ_mol)

    sim = ...
        profile.simulations{k};


    semilogy( ...
        sim.t / 60, ...
        sim.pressure_mmHg, ...
        'LineWidth', ...
        1.2);


    hold on;

end


yline( ...
    20, ...
    '--', ...
    '20 mmHg');


xlabel('Regeneration time [min]');

ylabel('Bed pressure [mmHg]');


title( ...
    'Phase 13B - Dynamic Vacuum Response');


legend( ...
    compose( ...
        'E_k = %.0f kJ/mol', ...
        Ek_kJ_mol), ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13B KINETIC DIAGNOSTIC EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'Frozen nominal pump speed : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'Reference LDF coefficient : %.8e 1/s\n', ...
    p.model.kLDF);


fprintf( ...
    'Reference temperature     : %.3f K\n', ...
    p.model.kLDFTref);


fprintf( ...
    'Profile range             : %.1f to %.1f kJ/mol\n', ...
    min(Ek_kJ_mol), ...
    max(Ek_kJ_mol));


fprintf( ...
    ['No kinetic activation-energy value is frozen by ' ...
     'Phase 13B.\n']);


fprintf('============================================================\n\n');