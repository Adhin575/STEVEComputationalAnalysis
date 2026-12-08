%% STEVE DIGITAL TWIN
%  Phase 6 - Packed-Bed Pressure Model
%
%  This phase verifies:
%
%   1. ideal-gas density
%   2. Ergun viscous term
%   3. Ergun inertial term
%   4. axial pressure profile
%   5. total bed pressure drop
%   6. flow sensitivity
%   7. particle-size sensitivity
%
%  IMPORTANT:
%
%  Pellet diameter and gas viscosity assigned below are
%  VERIFICATION-ONLY values.
%
%  They are NOT yet final calibrated STEVE parameters.

clear;
clc;
close all;


%% ========================================================================
%  HEADER
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 6 - Packed-Bed Pressure Model\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  LOAD BASE PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();

STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  VERIFICATION-ONLY PRESSURE PARAMETERS
%
%  DO NOT COPY THESE INTO defaultParameters.m AS FINAL VALUES.
% =========================================================================

p.model.pelletDiameter = ...
    2.0e-3;
% [m]

p.model.gasViscosity = ...
    1.80e-5;
% [Pa*s]


fprintf('Verification-only pressure parameters loaded.\n');
fprintf('These are NOT final calibrated STEVE values.\n\n');


%% ========================================================================
%  SUPPORTING STRUCTURES
% =========================================================================

g = ...
    STEVE_DigitalTwin.core.geometry.bedGeometry(p);


flow = ...
    STEVE_DigitalTwin.analysis.firstPrinciples.flowRates(p);


inlet = ...
    STEVE_DigitalTwin.analysis.firstPrinciples.inletGasState(p);


transport = ...
    STEVE_DigitalTwin.analysis.firstPrinciples.transportScales( ...
        p, ...
        g, ...
        flow);


flow.Q_actual = ...
    transport.Q_actual;


flow.Q_actual_L_per_min = ...
    transport.Q_actual_L_per_min;


%% ========================================================================
%  TEST 1 - MIXTURE MOLECULAR WEIGHT
% =========================================================================

MWmix = ...
    STEVE_DigitalTwin.core.pressure.mixtureMolecularWeight(p);


assert( ...
    MWmix > 0.028 && ...
    MWmix < 0.030, ...
    'Test 1 failed: gas mixture molecular weight is unexpected.');


fprintf('[PASS] Test 1 - Mixture molecular weight is physically reasonable\n');


%% ========================================================================
%  TEST 2 - IDEAL GAS DENSITY
% =========================================================================

rhoInlet = ...
    STEVE_DigitalTwin.core.pressure.idealGasDensity( ...
        p.adsorption.P_in, ...
        p.adsorption.T_in, ...
        MWmix, ...
        p.constants.R);


assert( ...
    rhoInlet > 1.0 && ...
    rhoInlet < 1.3, ...
    'Test 2 failed: inlet gas density is physically unreasonable.');


fprintf('[PASS] Test 2 - Ideal-gas density is physically reasonable\n');


%% ========================================================================
%  TEST 3 - ZERO-VELOCITY ERGUN LIMIT
% =========================================================================

zeroErgun = ...
    STEVE_DigitalTwin.core.pressure.ergunGradient( ...
        p.model.gasViscosity, ...
        rhoInlet, ...
        0, ...
        p.bed.voidFraction, ...
        p.model.pelletDiameter);


assert( ...
    abs(zeroErgun.total) < 1e-14, ...
    'Test 3 failed: zero flow produced pressure loss.');


fprintf('[PASS] Test 3 - Zero velocity gives zero Ergun pressure loss\n');


%% ========================================================================
%  TEST 4 - POSITIVE ERGUN CONTRIBUTIONS
% =========================================================================

u = ...
    transport.superficialVelocity;


ergunNominal = ...
    STEVE_DigitalTwin.core.pressure.ergunGradient( ...
        p.model.gasViscosity, ...
        rhoInlet, ...
        u, ...
        p.bed.voidFraction, ...
        p.model.pelletDiameter);


assert( ...
    ergunNominal.viscous > 0, ...
    'Test 4 failed: viscous Ergun contribution is not positive.');


assert( ...
    ergunNominal.inertial > 0, ...
    'Test 4 failed: inertial Ergun contribution is not positive.');


assert( ...
    abs( ...
        ergunNominal.total ...
        - ergunNominal.viscous ...
        - ergunNominal.inertial) ...
    < 1e-10, ...
    'Test 4 failed: Ergun terms do not sum correctly.');


fprintf('[PASS] Test 4 - Ergun viscous and inertial terms are positive\n');


%% ========================================================================
%  NOMINAL PRESSURE PROFILE
% =========================================================================

profile = ...
    STEVE_DigitalTwin.core.pressure.pressureProfile( ...
        p, ...
        g, ...
        flow);


summary = ...
    STEVE_DigitalTwin.analysis.pressure.pressureSummary( ...
        profile);


%% ========================================================================
%  TEST 5 - PRESSURE DECREASES DOWNSTREAM
% =========================================================================

assert( ...
    all(diff(profile.facePressure) < 0), ...
    'Test 5 failed: pressure does not decrease monotonically downstream.');


fprintf('[PASS] Test 5 - Pressure decreases monotonically downstream\n');


%% ========================================================================
%  TEST 6 - PRESSURE REMAINS PHYSICAL
% =========================================================================

assert( ...
    all(profile.facePressure > 0), ...
    'Test 6 failed: non-positive pressure encountered.');


assert( ...
    profile.outletPressure < profile.inletPressure, ...
    'Test 6 failed: outlet pressure is not below inlet pressure.');


fprintf('[PASS] Test 6 - Pressure profile remains physically valid\n');


%% ========================================================================
%  TEST 7 - PRESSURE-DROP CLOSURE
% =========================================================================

assert( ...
    abs(summary.profileResidual) < 1e-10, ...
    'Test 7 failed: cell pressure drops do not close.');


fprintf('[PASS] Test 7 - Cell pressure drops sum to total bed pressure drop\n');


%% ========================================================================
%  TEST 8 - HIGHER FLOW INCREASES PRESSURE DROP
% =========================================================================

flowHigh = ...
    flow;


flowHigh.Q_actual = ...
    1.50 * ...
    flow.Q_actual;


profileHighFlow = ...
    STEVE_DigitalTwin.core.pressure.pressureProfile( ...
        p, ...
        g, ...
        flowHigh);


assert( ...
    profileHighFlow.deltaPBed > ...
    profile.deltaPBed, ...
    'Test 8 failed: increased flow did not increase pressure drop.');


fprintf('[PASS] Test 8 - Increased flow increases pressure drop\n');


%% ========================================================================
%  TEST 9 - SMALLER PARTICLES INCREASE PRESSURE DROP
% =========================================================================

pSmallParticle = ...
    p;


pSmallParticle.model.pelletDiameter = ...
    0.75 * ...
    p.model.pelletDiameter;


profileSmallParticle = ...
    STEVE_DigitalTwin.core.pressure.pressureProfile( ...
        pSmallParticle, ...
        g, ...
        flow);


assert( ...
    profileSmallParticle.deltaPBed > ...
    profile.deltaPBed, ...
    ['Test 9 failed: smaller particle diameter did not ' ...
     'increase pressure drop.']);


fprintf('[PASS] Test 9 - Smaller particles increase pressure drop\n');


%% ========================================================================
%  TEST 10 - LOWER FLOW REDUCES PRESSURE DROP
% =========================================================================

flowLow = ...
    flow;


flowLow.Q_actual = ...
    0.50 * ...
    flow.Q_actual;


profileLowFlow = ...
    STEVE_DigitalTwin.core.pressure.pressureProfile( ...
        p, ...
        g, ...
        flowLow);


assert( ...
    profileLowFlow.deltaPBed < ...
    profile.deltaPBed, ...
    'Test 10 failed: reduced flow did not reduce pressure drop.');


fprintf('[PASS] Test 10 - Reduced flow reduces pressure drop\n');


%% ========================================================================
%  REPORT
% =========================================================================

fprintf('\n');
fprintf('--- NOMINAL PRESSURE MODEL ----------------------------------\n');


fprintf( ...
    'Mixture molecular weight    : %.8f kg/mol\n', ...
    MWmix);


fprintf( ...
    'Inlet gas density           : %.6f kg/m^3\n', ...
    rhoInlet);


fprintf( ...
    'Superficial velocity        : %.6f m/s\n', ...
    profile.superficialVelocity);


fprintf( ...
    'Pellet diameter             : %.6e m\n', ...
    p.model.pelletDiameter);


fprintf( ...
    'Gas viscosity               : %.6e Pa*s\n', ...
    p.model.gasViscosity);


fprintf( ...
    'Viscous Ergun gradient      : %.6f Pa/m\n', ...
    ergunNominal.viscous);


fprintf( ...
    'Inertial Ergun gradient     : %.6f Pa/m\n', ...
    ergunNominal.inertial);


fprintf( ...
    'Total inlet Ergun gradient  : %.6f Pa/m\n', ...
    ergunNominal.total);


fprintf('\n');
fprintf('--- FULL-BED PRESSURE DROP ----------------------------------\n');


fprintf( ...
    'Inlet pressure              : %.6f Pa\n', ...
    profile.inletPressure);


fprintf( ...
    'Outlet pressure             : %.6f Pa\n', ...
    profile.outletPressure);


fprintf( ...
    'Bed pressure drop           : %.6f Pa\n', ...
    summary.deltaP_Pa);


fprintf( ...
    'Bed pressure drop           : %.6f mmHg\n', ...
    summary.deltaP_mmHg);


fprintf( ...
    'Pressure drop / inlet P     : %.6f %%\n', ...
    summary.deltaPPercentOfPin);


fprintf( ...
    'Viscous contribution        : %.3f %%\n', ...
    100 * summary.viscousFraction);


fprintf( ...
    'Inertial contribution       : %.3f %%\n', ...
    100 * summary.inertialFraction);


fprintf('\n');
fprintf('--- SENSITIVITY CHECKS --------------------------------------\n');


fprintf( ...
    '50%% nominal flow deltaP     : %.6f Pa\n', ...
    profileLowFlow.deltaPBed);


fprintf( ...
    '100%% nominal flow deltaP    : %.6f Pa\n', ...
    profile.deltaPBed);


fprintf( ...
    '150%% nominal flow deltaP    : %.6f Pa\n', ...
    profileHighFlow.deltaPBed);


fprintf( ...
    '75%% nominal particle dp     : %.6f Pa\n', ...
    profileSmallParticle.deltaPBed);


%% ========================================================================
%  FIGURE 1 - AXIAL PRESSURE PROFILE
% =========================================================================

figure(1);

plot( ...
    profile.zFaces ./ ...
    p.bed.length, ...
    profile.facePressure ./ 1000, ...
    'LineWidth', ...
    1.5);

xlabel('Normalized axial position z/L');
ylabel('Absolute pressure [kPa]');

title('Phase 6 - Packed-Bed Axial Pressure Profile');

grid on;


%% ========================================================================
%  FIGURE 2 - ERGUN TERM CONTRIBUTIONS
% =========================================================================

figure(2);

plot( ...
    profile.zCells ./ ...
    p.bed.length, ...
    profile.viscousGradient, ...
    'LineWidth', ...
    1.5);

hold on;

plot( ...
    profile.zCells ./ ...
    p.bed.length, ...
    profile.inertialGradient, ...
    '--', ...
    'LineWidth', ...
    1.5);

plot( ...
    profile.zCells ./ ...
    p.bed.length, ...
    profile.totalGradient, ...
    ':', ...
    'LineWidth', ...
    1.5);

xlabel('Normalized axial position z/L');
ylabel('Pressure-loss gradient [Pa/m]');

title('Phase 6 - Ergun Pressure-Loss Contributions');

legend( ...
    'Viscous', ...
    'Inertial', ...
    'Total', ...
    'Location', ...
    'best');

grid on;


%% ========================================================================
%  FIGURE 3 - FLOW-RATE SENSITIVITY
% =========================================================================

flowMultipliers = ...
    linspace(0.25, 1.75, 16);


deltaPFlow = ...
    zeros(size(flowMultipliers));


for k = 1:numel(flowMultipliers)

    flowCase = ...
        flow;


    flowCase.Q_actual = ...
        flowMultipliers(k) * ...
        flow.Q_actual;


    profileCase = ...
        STEVE_DigitalTwin.core.pressure.pressureProfile( ...
            p, ...
            g, ...
            flowCase);


    deltaPFlow(k) = ...
        profileCase.deltaPBed;

end


figure(3);

plot( ...
    flowMultipliers, ...
    deltaPFlow, ...
    'o-', ...
    'LineWidth', ...
    1.5);

xlabel('Flow multiplier [-]');
ylabel('\DeltaP_{bed} [Pa]');

title('Phase 6 - Flow Sensitivity of Bed Pressure Drop');

grid on;


%% ========================================================================
%  FIGURE 4 - PARTICLE-DIAMETER SENSITIVITY
% =========================================================================

dpMultipliers = ...
    linspace(0.5, 1.5, 16);


deltaPDp = ...
    zeros(size(dpMultipliers));


for k = 1:numel(dpMultipliers)

    pCase = ...
        p;


    pCase.model.pelletDiameter = ...
        dpMultipliers(k) * ...
        p.model.pelletDiameter;


    profileCase = ...
        STEVE_DigitalTwin.core.pressure.pressureProfile( ...
            pCase, ...
            g, ...
            flow);


    deltaPDp(k) = ...
        profileCase.deltaPBed;

end


figure(4);

plot( ...
    dpMultipliers, ...
    deltaPDp, ...
    'o-', ...
    'LineWidth', ...
    1.5);

xlabel('Particle-diameter multiplier [-]');
ylabel('\DeltaP_{bed} [Pa]');

title('Phase 6 - Particle-Size Sensitivity of Bed Pressure Drop');

grid on;


%% ========================================================================
%  FINAL STATUS
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 6 PACKED-BED PRESSURE MODEL CHECKS PASSED\n');
fprintf('============================================================\n\n');