%% STEVE DIGITAL TWIN
%  Phase 2 - First-Principles Executable Checks
%
%  This script evaluates the analytical quantities derived before
%  transient model development.
%
%  No adsorption solver is executed in this phase.

clear;
clc;


%% ========================================================================
%  HEADER
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 2 - First-Principles Executable Checks\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  LOAD PARAMETERS
% =========================================================================

p = STEVE_DigitalTwin.config.defaultParameters();


%% ========================================================================
%  RUN FIRST-PRINCIPLES ANALYSIS
% =========================================================================

fp = STEVE_DigitalTwin.analysis.firstPrinciples.runChecks(p);


%% ========================================================================
%  GEOMETRY
% =========================================================================

fprintf('--- GEOMETRY ------------------------------------------------\n');

fprintf( ...
    'Cross-sectional area       : %.6e m^2\n', ...
    fp.geometry.crossSectionArea);

fprintf( ...
    'Bed volume                 : %.6e m^3\n', ...
    fp.geometry.bedVolume);

fprintf( ...
    'Gas void volume            : %.6e m^3\n', ...
    fp.geometry.gasVoidVolume);

fprintf( ...
    'Geometry sorbent mass      : %.6f kg\n', ...
    fp.geometryConsistency.geometryBasedSorbentMass);

fprintf( ...
    'Specified sorbent mass     : %.6f kg\n', ...
    fp.geometryConsistency.specifiedSorbentMass);

fprintf( ...
    'Mass closure difference    : %.4f %%\n', ...
    fp.geometryConsistency.percentDifference);


%% ========================================================================
%  NOMINAL FLOW
% =========================================================================

fprintf('\n');
fprintf('--- NOMINAL FLOW --------------------------------------------\n');

fprintf( ...
    'Standard flow              : %.3f SLPM\n', ...
    p.adsorption.flowStdSLPM);

fprintf( ...
    'Standard volumetric flow   : %.6e m^3/s\n', ...
    fp.flow.Q_std);

fprintf( ...
    'Total molar flow           : %.6e mol/s\n', ...
    fp.flow.nDotTotal);

fprintf( ...
    'Total molar flow           : %.6f mol/min\n', ...
    fp.flow.nDotTotal_mol_per_min);

fprintf( ...
    'CO2 molar flow             : %.6e mol/s\n', ...
    fp.flow.nDotCO2);

fprintf( ...
    'CO2 mass flow              : %.6e kg/s\n', ...
    fp.flow.mDotCO2);

fprintf( ...
    'CO2 mass flow              : %.6f mg/s\n', ...
    fp.flow.mDotCO2_mg_per_s);


%% ========================================================================
%  INLET GAS STATE
% =========================================================================

fprintf('\n');
fprintf('--- INLET GAS STATE -----------------------------------------\n');

fprintf( ...
    'CO2 partial pressure       : %.3f Pa\n', ...
    fp.inlet.pCO2);

fprintf( ...
    'CO2 partial pressure       : %.3f mmHg\n', ...
    fp.inlet.pCO2_mmHg);

fprintf( ...
    'Total molar concentration : %.6f mol/m^3\n', ...
    fp.inlet.C_total);

fprintf( ...
    'CO2 inlet concentration   : %.6f mol/m^3\n', ...
    fp.inlet.C_CO2);


%% ========================================================================
%  ADSORPTION-CYCLE CO2 LOAD
% =========================================================================

fprintf('\n');
fprintf('--- CO2 INTRODUCED PER 80-MIN ADSORPTION -------------------\n');

fprintf( ...
    'CO2 per adsorption cycle  : %.6f mol\n', ...
    fp.capacity.nCO2PerAdsorptionCycle);

fprintf( ...
    'CO2 per adsorption cycle  : %.6f g\n', ...
    fp.capacity.mCO2PerAdsorptionCycle_g);

fprintf( ...
    'Required working capacity : %.6f mol/kg\n', ...
    fp.capacity.requiredWorkingCapacity);

fprintf( ...
    'Required working capacity : %.6f g_CO2/kg_13X\n', ...
    fp.capacity.requiredWorkingCapacity_gCO2_per_kg);


%% ========================================================================
%  TRANSPORT SCALES
% =========================================================================

fprintf('\n');
fprintf('--- GAS TRANSPORT SCALES ------------------------------------\n');

fprintf( ...
    'Actual volumetric flow     : %.6e m^3/s\n', ...
    fp.transport.Q_actual);

fprintf( ...
    'Actual volumetric flow     : %.6f L/min\n', ...
    fp.transport.Q_actual_L_per_min);

fprintf( ...
    'Gas residence time         : %.6f s\n', ...
    fp.transport.gasResidenceTime);

fprintf( ...
    'Convective transit time    : %.6f s\n', ...
    fp.transport.convectiveTransitTime);

fprintf( ...
    'Superficial velocity       : %.6f m/s\n', ...
    fp.transport.superficialVelocity);

fprintf( ...
    'Interstitial velocity      : %.6f m/s\n', ...
    fp.transport.interstitialVelocity);

fprintf( ...
    'Adsorption/residence ratio : %.3f\n', ...
    fp.transport.adsorptionToResidenceRatio);


%% ========================================================================
%  INTERPRETATION
% =========================================================================

fprintf('\n');
fprintf('--- PHYSICAL INTERPRETATION ---------------------------------\n');

fprintf( ...
    ['Gas residence time is far shorter than the 4800 s ' ...
     'adsorption period.\n']);

fprintf( ...
    ['Therefore, transient CO2 removal behavior cannot be explained ' ...
     'primarily by gas storage in the bed void volume.\n']);

fprintf( ...
    ['Sorbent uptake kinetics and equilibrium capacity must govern ' ...
     'the much longer adsorption behavior.\n']);


%% ========================================================================
%  FINAL STATUS
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');

if fp.checksPassed

    fprintf(' PHASE 2 FIRST-PRINCIPLES CHECKS PASSED\n');

else

    fprintf(' PHASE 2 CHECK FAILED\n');

end

fprintf('============================================================\n\n');