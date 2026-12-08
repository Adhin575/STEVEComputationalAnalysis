%% STEVE DIGITAL TWIN
%  Phase 1 - Parameter and Geometry Foundation Check
%
%  This script verifies that the Phase 1 infrastructure is functioning.
%
%  It does NOT run adsorption, desorption, thermal, or vacuum simulations.

clear;
clc;


%% ========================================================================
%  HEADER
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 1 - Parameter and Geometry Foundation\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  LOAD AUTHORITATIVE PARAMETERS
% =========================================================================

p = STEVE_DigitalTwin.config.defaultParameters();


%% ========================================================================
%  VALIDATE PARAMETER STRUCTURE
% =========================================================================

STEVE_DigitalTwin.config.validateParameters(p);


%% ========================================================================
%  BUILD GEOMETRY
% =========================================================================

g = STEVE_DigitalTwin.core.geometry.bedGeometry(p);


%% ========================================================================
%  CHECK GEOMETRY CONSISTENCY
% =========================================================================

check = ...
    STEVE_DigitalTwin.core.geometry.geometryConsistency(p, g);


%% ========================================================================
%  DISPLAY GEOMETRY
% =========================================================================

fprintf('\n');
fprintf('--- PACKED-BED GEOMETRY ------------------------------------\n');

fprintf( ...
    'Bed length                : %.6f m\n', ...
    p.bed.length);

fprintf( ...
    'Bed inner diameter        : %.7f m\n', ...
    p.bed.innerDiameter);

fprintf( ...
    'Cross-sectional area      : %.6e m^2\n', ...
    g.crossSectionArea);

fprintf( ...
    'Total bed volume          : %.6e m^3\n', ...
    g.bedVolume);

fprintf( ...
    'Gas void volume           : %.6e m^3\n', ...
    g.gasVoidVolume);

fprintf( ...
    'Solid occupied volume     : %.6e m^3\n', ...
    g.solidVolume);


%% ========================================================================
%  DISPLAY MASS CONSISTENCY
% =========================================================================

fprintf('\n');
fprintf('--- SORBENT MASS CONSISTENCY -------------------------------\n');

fprintf( ...
    'Specified sorbent mass    : %.6f kg\n', ...
    check.specifiedSorbentMass);

fprintf( ...
    'Geometry-based mass       : %.6f kg\n', ...
    check.geometryBasedSorbentMass);

fprintf( ...
    'Absolute difference       : %.6e kg\n', ...
    check.absoluteDifference);

fprintf( ...
    'Percent difference        : %.6f %%\n', ...
    check.percentDifference);


%% ========================================================================
%  DISPLAY NUMERICAL GRID
% =========================================================================

fprintf('\n');
fprintf('--- INITIAL AXIAL DISCRETIZATION ---------------------------\n');

fprintf( ...
    'Number of axial cells     : %d\n', ...
    g.nAxialCells);

fprintf( ...
    'Cell length               : %.6e m\n', ...
    g.cellLength);

fprintf( ...
    'Cell total volume         : %.6e m^3\n', ...
    g.cellVolume);

fprintf( ...
    'Cell gas void volume      : %.6e m^3\n', ...
    g.cellGasVoidVolume);

fprintf( ...
    'Cell solid volume         : %.6e m^3\n', ...
    g.cellSolidVolume);


%% ========================================================================
%  DISPLAY NOMINAL ADSORPTION CONDITIONS
% =========================================================================

fprintf('\n');
fprintf('--- NOMINAL ADSORPTION CONDITIONS --------------------------\n');

fprintf( ...
    'Standard flow rate        : %.2f SLPM\n', ...
    p.adsorption.flowStdSLPM);

fprintf( ...
    'CO2 inlet mole fraction   : %.6f\n', ...
    p.adsorption.yCO2_in);

fprintf( ...
    'O2 inlet mole fraction    : %.6f\n', ...
    p.adsorption.yO2_in);

fprintf( ...
    'N2 inlet mole fraction    : %.6f\n', ...
    p.adsorption.yN2_in);

fprintf( ...
    'Inlet temperature         : %.2f K\n', ...
    p.adsorption.T_in);

fprintf( ...
    'Adsorption duration       : %.0f s (%.1f min)\n', ...
    p.adsorption.duration, ...
    p.adsorption.duration / 60);


%% ========================================================================
%  DISPLAY NOMINAL REGENERATION CONDITIONS
% =========================================================================

fprintf('\n');
fprintf('--- NOMINAL REGENERATION CONDITIONS ------------------------\n');

fprintf( ...
    'Desorption duration       : %.0f s (%.1f min)\n', ...
    p.desorption.duration, ...
    p.desorption.duration / 60);

fprintf( ...
    'Target temperature        : %.2f K (%.2f degC)\n', ...
    p.desorption.targetTemperature, ...
    p.desorption.targetTemperature - 273.15);

fprintf( ...
    'Nominal pressure limit    : %.2f mmHg\n', ...
    p.desorption.nominalPressureMax_mmHg);

fprintf( ...
    'Nominal pressure limit    : %.2f Pa\n', ...
    p.desorption.nominalPressureMax);


%% ========================================================================
%  DISPLAY VACUUM FAULT CONVENTION
% =========================================================================

fprintf('\n');
fprintf('--- VACUUM-FAULT PARAMETER ---------------------------------\n');

fprintf( ...
    'Nominal alpha_v           : %.3f\n', ...
    p.fault.vacuumEffectivenessNominal);


%% ========================================================================
%  CHECK UNKNOWN PARAMETERS
% =========================================================================

fprintf('\n');
fprintf('--- PARAMETERS RESERVED FOR LATER PHASES -------------------\n');

fprintf( ...
    'Pellet diameter           : %g\n', ...
    p.model.pelletDiameter);

fprintf( ...
    'Saturation capacity       : %g\n', ...
    p.model.qSaturation);

fprintf( ...
    'LDF coefficient           : %g\n', ...
    p.model.kLDF);

fprintf( ...
    'Axial dispersion          : %g\n', ...
    p.model.axialDispersion);

fprintf( ...
    'Nominal pump speed        : %g\n', ...
    p.model.nominalPumpSpeed);

fprintf('\n');
fprintf( ...
    'NaN values above are intentional at Phase 1.\n');

fprintf('\n');
fprintf(' PHASE 1 CHECK COMPLETED SUCCESSFULLY\n');