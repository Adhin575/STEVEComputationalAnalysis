%% STEVE DIGITAL TWIN
%  Phase 13C - High-Temperature Equilibrium Diagnostic
%
%  Purpose:
%
%  Determine whether the regeneration deficit observed in Phase 13B
%  is controlled primarily by the high-temperature equilibrium relation.
%
%  Frozen:
%
%       Phase 13A nominal effective pump speed
%
%           S_nom = 1.02457554e-05 m^3/s
%
%  Diagnostic only:
%
%       E_k = 40 kJ/mol
%
%  E_k is used only to place the kinetics in the Phase 13B plateau
%  regime. It is NOT frozen as a physical parameter.
%
%  No heat-of-adsorption value is calibrated in Phase 13C.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 13C - High-Temperature Equilibrium Diagnostic\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  PHASE 11 CONDITIONAL ADSORPTION PARAMETERS
% =========================================================================

p.model.qSaturation = ...
    20.0;
% [mol/kg]


p.model.langmuirBref = ...
    8.78915717e-03;
% [1/Pa]


p.model.langmuirTref = ...
    294.0;
% [K]


p.model.kLDF = ...
    1.53241493e-05;

% Shared capacity-informed Phase 11 adsorption reference (thermal/fault inputs unchanged).
p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);

% [1/s]


p.model.kLDFTref = ...
    294.0;
% [K]


%% ========================================================================
%  PHASE 13B DIAGNOSTIC KINETIC SETTING
%
%  40 kJ/mol lies well inside the kinetic-plateau region observed in
%  Phase 13B.
%
%  THIS VALUE IS NOT FROZEN.
% =========================================================================

p.model.kLDFActivationEnergy = ...
    40000;
% [J/mol]


%% ========================================================================
%  PROVISIONAL THERMAL MODEL
%
%  This is still the same diagnostic thermal model used in Phase 13B.
%  Phase 13C is isolating equilibrium sensitivity only.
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


p.desorption.nominalHeaterPower = ...
    120;


p.desorption.heaterRampRate = ...
    5 / 60;


p.desorption.heaterKp = ...
    25;


%% ========================================================================
%  FROZEN PHASE 13A VACUUM PARAMETER
% =========================================================================

p.model.nominalPumpSpeed = ...
    1.02457554e-05;


p.fault.vacuumEffectivenessNominal = ...
    1.0;


fprintf( ...
    'Frozen Phase 13A pump speed : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'Frozen Phase 13A pump speed : %.6f L/min\n', ...
    p.model.nominalPumpSpeed * 60 * 1000);


fprintf( ...
    'Diagnostic kinetic E_k      : %.3f kJ/mol\n\n', ...
    p.model.kLDFActivationEnergy / 1000);


%% ========================================================================
%  INITIAL CONDITIONS
% =========================================================================

initialLoading = ...
    0.628120;
% [mol/kg]
%
% Diagnostic releasable cyclic-loading scale.
% NOT yet interpreted as absolute end-of-adsorption loading.


initialTemperature = ...
    294.0;
% [K]


initialPressure = ...
    101325;
% [Pa]


initialCO2MoleFraction = ...
    0.003;


%% ========================================================================
%  EQUILIBRIUM PROFILE
% =========================================================================

heat_kJ_mol = ...
    [ ...
    25
    30
    35
    40
    45
    50
    55
    60 ...
    ];


heat_J_mol = ...
    heat_kJ_mol * ...
    1000;


fprintf( ...
    'Heat-of-adsorption candidates [kJ/mol]: %s\n\n', ...
    mat2str(heat_kJ_mol.'));


%% ========================================================================
%  REFERENCE-TEMPERATURE CHECK
%
%  All candidates must preserve:
%
%       b(Tref) = bRef
% =========================================================================

fprintf( ...
    '--- REFERENCE-TEMPERATURE EQUILIBRIUM CHECK ---------------\n');


Rgas = ...
    8.314462618;


for k = 1:numel(heat_J_mol)

    bAtReference = ...
        p.model.langmuirBref .* ...
        exp( ...
            (heat_J_mol(k) / Rgas) .* ...
            ( ...
            1 / p.model.langmuirTref ...
            - 1 / p.model.langmuirTref ...
            ));


    assert( ...
        abs(bAtReference - p.model.langmuirBref) ...
        < 1e-12 * max(1,p.model.langmuirBref), ...
        'b(Tref) does not equal bRef.' );

end


fprintf( ...
    '[PASS] All candidates preserve bRef at %.2f K\n\n', ...
    p.model.langmuirTref);


%% ========================================================================
%  RUN PROFILE
% =========================================================================

fprintf('Running high-temperature equilibrium profile...\n\n');


profile = ...
    STEVE_DigitalTwin.analysis.regeneration.equilibriumTemperatureProfile( ...
        p, ...
        heat_J_mol, ...
        initialLoading, ...
        initialTemperature, ...
        initialPressure, ...
        initialCO2MoleFraction);


%% ========================================================================
%  EQUILIBRIUM / REGENERATION RESULTS
% =========================================================================

fprintf( ...
    '--- PHASE 13C EQUILIBRIUM PROFILE RESULTS ------------------\n\n');


fprintf( ...
    [' dH        b(Ttarget)       qFinal       qEqFinal      ' ...
     'q-qEq       Removed       Regen\n']);


fprintf( ...
    ['kJ/mol       1/Pa           mol/kg        mol/kg       ' ...
     'mol/kg       mol/kg          %%\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '-----------------------------\n']);


for k = 1:numel(heat_kJ_mol)

    fprintf( ...
        ['%5.1f     %.5e    %.6f     %.6f     %+9.6f     ' ...
         '%.6f       %7.3f\n'], ...
        profile.heatAdsorption_kJ_mol(k), ...
        profile.bTarget_1_Pa(k), ...
        profile.finalLoading_mol_kg(k), ...
        profile.finalEquilibriumLoading_mol_kg(k), ...
        profile.equilibriumGap_mol_kg(k), ...
        profile.loadingRemoved_mol_kg(k), ...
        100 * profile.regenerationFraction(k));

end


%% ========================================================================
%  GAS-PHASE / VACUUM STATE
% =========================================================================

fprintf('\n');
fprintf('--- FINAL GAS-PHASE / VACUUM STATE -------------------------\n\n');


fprintf( ...
    [' dH        yCO2-final      pCO2-final      Pmin       ' ...
     'Pfinal       t20\n']);


fprintf( ...
    ['kJ/mol         %%             mmHg          mmHg       ' ...
     'mmHg          s\n']);


fprintf( ...
    ['-------------------------------------------------------------' ...
     '----------\n']);


for k = 1:numel(heat_kJ_mol)

    fprintf( ...
        ['%5.1f        %9.4f       %10.5f      %8.4f    ' ...
         '%8.4f    %8.3f\n'], ...
        profile.heatAdsorption_kJ_mol(k), ...
        100 * profile.finalYCO2(k), ...
        profile.finalPCO2_mmHg(k), ...
        profile.minimumPressure_mmHg(k), ...
        profile.finalPressure_mmHg(k), ...
        profile.t20_s(k));

end


%% ========================================================================
%  REGENERATION TIMES
% =========================================================================

fprintf('\n');
fprintf('--- REGENERATION TIMES -------------------------------------\n\n');


fprintf( ...
    ' dH          t50 [min]        t90 [min]        t95 [min]\n');


fprintf( ...
    '----------------------------------------------------------\n');


for k = 1:numel(heat_kJ_mol)

    fprintf( ...
        '%5.1f       %10.3f       %10.3f       %10.3f\n', ...
        profile.heatAdsorption_kJ_mol(k), ...
        profile.t50_s(k) / 60, ...
        profile.t90_s(k) / 60, ...
        profile.t95_s(k) / 60);

end


%% ========================================================================
%  THERMAL RESPONSE
% =========================================================================

fprintf('\n');
fprintf('--- THERMAL RESPONSE ---------------------------------------\n\n');


fprintf( ...
    ' dH          Tmax [C]         Tfinal [C]\n');


fprintf( ...
    '---------------------------------------------\n');


for k = 1:numel(heat_kJ_mol)

    fprintf( ...
        '%5.1f        %10.3f         %10.3f\n', ...
        profile.heatAdsorption_kJ_mol(k), ...
        profile.maximumTemperature_C(k), ...
        profile.finalTemperature_C(k));

end


%% ========================================================================
%  PHYSICAL CHECKS
% =========================================================================

assert( ...
    all(isfinite(profile.bTarget_1_Pa)), ...
    'Non-finite high-temperature affinity produced.');


assert( ...
    all(profile.bTarget_1_Pa > 0), ...
    'Non-positive high-temperature affinity produced.');


assert( ...
    all(isfinite(profile.finalLoading_mol_kg)), ...
    'Non-finite final loading produced.');


assert( ...
    all(profile.finalLoading_mol_kg >= 0), ...
    'Negative final loading produced.');


assert( ...
    all(profile.regenerationFraction >= 0), ...
    'Negative regeneration fraction produced.');


assert( ...
    all(profile.regenerationFraction <= 1 + 1e-6), ...
    'Regeneration fraction exceeds one.');


assert( ...
    all( ...
        diff(profile.bTarget_1_Pa) < 0), ...
    ['High-temperature Langmuir affinity should decrease with ' ...
     'increasing adsorption-heat magnitude.']);


fprintf('\n');
fprintf('[PASS] Phase 13C states are finite and physical\n');
fprintf('[PASS] High-temperature affinity decreases with increasing heat magnitude\n');


%% ========================================================================
%  DIAGNOSTIC CROSSINGS
% =========================================================================

index50 = ...
    find( ...
        profile.regenerationFraction >= 0.50, ...
        1, ...
        'first');


index90 = ...
    find( ...
        profile.regenerationFraction >= 0.90, ...
        1, ...
        'first');


index95 = ...
    find( ...
        profile.regenerationFraction >= 0.95, ...
        1, ...
        'first');


fprintf('\n');
fprintf('--- EQUILIBRIUM PROFILE DIAGNOSTIC -------------------------\n');


if isempty(index50)

    fprintf( ...
        'No tested candidate achieves >= 50%% regeneration.\n');

else

    fprintf( ...
        'First candidate achieving >= 50%% regeneration : %.1f kJ/mol\n', ...
        heat_kJ_mol(index50));

end


if isempty(index90)

    fprintf( ...
        'No tested candidate achieves >= 90%% regeneration.\n');

else

    fprintf( ...
        'First candidate achieving >= 90%% regeneration : %.1f kJ/mol\n', ...
        heat_kJ_mol(index90));

end


if isempty(index95)

    fprintf( ...
        'No tested candidate achieves >= 95%% regeneration.\n');

else

    fprintf( ...
        'First candidate achieving >= 95%% regeneration : %.1f kJ/mol\n', ...
        heat_kJ_mol(index95));

end


fprintf('\n');
fprintf( ...
    ['These crossings are diagnostic only; they do NOT calibrate ' ...
     'heatAdsorption.\n']);


%% ========================================================================
%  FIGURE 1 - REGENERATION FRACTION
% =========================================================================

figure(1);


plot( ...
    profile.heatAdsorption_kJ_mol, ...
    100 * profile.regenerationFraction, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('Regeneration fraction [%]');


title( ...
    'Phase 13C - High-Temperature Equilibrium Sensitivity');


grid on;


%% ========================================================================
%  FIGURE 2 - FINAL LOADING / EQUILIBRIUM LOADING
% =========================================================================

figure(2);


plot( ...
    profile.heatAdsorption_kJ_mol, ...
    profile.finalLoading_mol_kg, ...
    '-o', ...
    'LineWidth', ...
    1.5);


hold on;


plot( ...
    profile.heatAdsorption_kJ_mol, ...
    profile.finalEquilibriumLoading_mol_kg, ...
    '--s', ...
    'LineWidth', ...
    1.5);


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('Loading [mol/kg]');


title( ...
    'Phase 13C - Final Loading vs Final Equilibrium Loading');


legend( ...
    'q_{final}', ...
    'q^*_{final}', ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 3 - HIGH-TEMPERATURE AFFINITY
% =========================================================================

figure(3);


semilogy( ...
    profile.heatAdsorption_kJ_mol, ...
    profile.bTarget_1_Pa, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('b(T_{target}) [1/Pa]');


title( ...
    'Phase 13C - High-Temperature Langmuir Affinity');


grid on;


%% ========================================================================
%  FIGURE 4 - FINAL CO2 PARTIAL PRESSURE
% =========================================================================

figure(4);


plot( ...
    profile.heatAdsorption_kJ_mol, ...
    profile.finalPCO2_mmHg, ...
    '-o', ...
    'LineWidth', ...
    1.5);


xlabel('|Delta H_{ads}| [kJ/mol]');

ylabel('Final CO_2 partial pressure [mmHg]');


title( ...
    'Phase 13C - Final Regeneration Gas Composition');


grid on;


%% ========================================================================
%  FIGURE 5 - LOADING HISTORIES
% =========================================================================

figure(5);


for k = 1:numel(heat_kJ_mol)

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
    'Phase 13C - Loading Histories');


legend( ...
    compose( ...
        '|dH| = %.0f kJ/mol', ...
        heat_kJ_mol), ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FIGURE 6 - PRESSURE HISTORIES
% =========================================================================

figure(6);


for k = 1:numel(heat_kJ_mol)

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
    'Phase 13C - Dynamic Vacuum Histories');


legend( ...
    compose( ...
        '|dH| = %.0f kJ/mol', ...
        heat_kJ_mol), ...
    'Location', ...
    'best');


grid on;


%% ========================================================================
%  FINAL SUMMARY
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 13C EQUILIBRIUM PROFILE EXECUTED\n');
fprintf('============================================================\n');


fprintf( ...
    'Frozen nominal pump speed : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);


fprintf( ...
    'Reference b at %.1f K      : %.8e 1/Pa\n', ...
    p.model.langmuirTref, ...
    p.model.langmuirBref);


fprintf( ...
    'Diagnostic kinetic E_k     : %.3f kJ/mol\n', ...
    p.model.kLDFActivationEnergy / 1000);


fprintf( ...
    'Profile range              : %.1f to %.1f kJ/mol\n', ...
    min(heat_kJ_mol), ...
    max(heat_kJ_mol));


fprintf( ...
    'No heat-of-adsorption value is frozen by Phase 13C.\n');


fprintf('============================================================\n\n');