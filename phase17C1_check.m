%% STEVE DIGITAL TWIN
%  Phase 17C-1 - Runtime State Interface Check
%
%  This test verifies the STEVE_VHAB.runtime.RuntimeState object
%  independently of the full V-HAB simulation.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17C-1 - Runtime State Interface Check\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


fprintf('[PASS] STEVE parameters loaded and validated.\n\n');


%% ========================================================================
%  CONSTRUCT RUNTIME
% =========================================================================

runtime = ...
    STEVE_VHAB.runtime.RuntimeState(p);


assert( ...
    runtime.initialized, ...
    'Runtime object did not initialize.');


fprintf('[PASS] Runtime object constructed.\n\n');


%% ========================================================================
%  INITIAL SNAPSHOT
% =========================================================================

s0 = ...
    runtime.snapshot();


fprintf('--- INITIAL STATE -------------------------------------------\n');

fprintf('Mode                : %s\n',s0.mode);
fprintf('Cycle               : %d\n',s0.cycleIndex);
fprintf('alpha_v             : %.6f\n',s0.alpha_v);
fprintf('Simulation time     : %.3f s\n',s0.simulationTime_s);
fprintf('Mode elapsed time   : %.3f s\n',s0.modeElapsedTime_s);
fprintf('Mean q              : %.8f mol/kg\n',s0.meanLoading_mol_kg);
fprintf('Mean T              : %.6f K\n',s0.meanTemperature_K);
fprintf('Pressure            : %.6f Pa\n',s0.P_Pa);
fprintf('nCO2                : %.10e mol\n\n',s0.nCO2_mol);


%% ========================================================================
%  SIZE CHECK
% =========================================================================

assert( ...
    numel(s0.q_mol_kg) == p.numerics.nAxialCells, ...
    'Incorrect number of axial q states.');


assert( ...
    numel(s0.T_K) == p.numerics.nAxialCells, ...
    'Incorrect number of axial temperature states.');


fprintf( ...
    '[PASS] Runtime contains %d axial q and T states.\n\n', ...
    p.numerics.nAxialCells);


%% ========================================================================
%  MODE CHECK
% =========================================================================

runtime.setMode( ...
    'ADSORPTION');


runtime.updateTime( ...
    10);


s1 = ...
    runtime.snapshot();


assert( ...
    strcmp(s1.mode,'ADSORPTION'), ...
    'ADSORPTION mode was not stored correctly.');


assert( ...
    abs(s1.modeElapsedTime_s - 10) < 1e-12, ...
    'Mode elapsed time is incorrect.');


fprintf('[PASS] Adsorption-mode state persistence verified.\n\n');


%% ========================================================================
%  VACUUM FAULT PARAMETER CHECK
% =========================================================================

alphaTest = ...
    0.733905;


runtime.setVacuumEffectiveness( ...
    alphaTest);


s2 = ...
    runtime.snapshot();


assert( ...
    abs(s2.alpha_v - alphaTest) < 1e-12, ...
    'Vacuum effectiveness was not stored correctly.');


fprintf( ...
    '[PASS] Vacuum-effectiveness state stored: alpha_v = %.6f\n\n', ...
    s2.alpha_v);


%% ========================================================================
%  MODE TRANSITION CHECK
% =========================================================================

runtime.updateTime( ...
    20);


runtime.setMode( ...
    'REGENERATION');


runtime.updateTime( ...
    30);


s3 = ...
    runtime.snapshot();


assert( ...
    strcmp(s3.mode,'REGENERATION'), ...
    'REGENERATION mode was not stored correctly.');


assert( ...
    abs(s3.modeElapsedTime_s - 10) < 1e-12, ...
    'Regeneration elapsed time is incorrect.');


fprintf('[PASS] Adsorption-to-regeneration mode transition verified.\n\n');


%% ========================================================================
%  CYCLE INDEX CHECK
% =========================================================================

runtime.setCycleIndex( ...
    2);


s4 = ...
    runtime.snapshot();


assert( ...
    s4.cycleIndex == 2, ...
    'Cycle index was not stored correctly.');


fprintf('[PASS] Cycle-state persistence verified.\n\n');


%% ========================================================================
%  PHYSICAL STATE UPDATE CHECK
%
%  Numerical perturbations only.
%  These are NOT physical model predictions.
% =========================================================================

qTest = ...
    s4.q_mol_kg ...
    + ...
    0.01;


TTest = ...
    s4.T_K ...
    + ...
    1.0;


PTest = ...
    50000;


nCO2Test = ...
    0.9 * ...
    s4.nCO2_mol;


runtime.setPhysicalState( ...
    qTest, ...
    TTest, ...
    PTest, ...
    nCO2Test);


s5 = ...
    runtime.snapshot();


assert( ...
    max(abs(s5.q_mol_kg - qTest)) < 1e-12, ...
    'q state was not updated correctly.');


assert( ...
    max(abs(s5.T_K - TTest)) < 1e-12, ...
    'T state was not updated correctly.');


assert( ...
    abs(s5.P_Pa - PTest) < 1e-12, ...
    'Pressure state was not updated correctly.');


assert( ...
    abs(s5.nCO2_mol - nCO2Test) < 1e-12, ...
    'CO2 inventory was not updated correctly.');


fprintf('[PASS] Physical-state replacement interface verified.\n\n');


%% ========================================================================
%  FINAL VALIDATION
% =========================================================================

runtime.validateState();


fprintf('[PASS] Final runtime-state validation passed.\n\n');


fprintf('============================================================\n');
fprintf(' PHASE 17C-1 RESULT\n');
fprintf('============================================================\n\n');

fprintf('Runtime object constructed          : 1\n');
fprintf('Axial state dimensions valid        : 1\n');
fprintf('Operating mode persistence          : 1\n');
fprintf('Vacuum fault parameter persistence  : 1\n');
fprintf('Cycle state persistence             : 1\n');
fprintf('Physical state update interface     : 1\n');
fprintf('Runtime validation                  : 1\n');

fprintf('\n');
fprintf('Overall Phase 17C-1 readiness       : 1\n');

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17C-1 RUNTIME INTERFACE CHECK COMPLETE\n');
fprintf('============================================================\n\n');