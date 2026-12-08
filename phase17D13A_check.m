function report = phase17D13A_check()
%PHASE17D13A_CHECK Axial dispersion flux and legacy RHS regression tests.
% Run from a MATLAB session where the STEVE_DigitalTwin package is on path.

fprintf('\nSTEVE Phase 17D-13A: conservative dispersion tests\n');
f = @STEVE_DigitalTwin.model.adsorptionCycle.axialDispersionFlux;
g.crossSectionArea = 0.012;
g.voidFraction = 0.4;
g.cellLength = 0.05;
g.cellGasVoidVolume = g.crossSectionArea*g.voidFraction*g.cellLength;
C = [1; 2; 7; 3; 0];
D = 2e-5;
[net, faces] = f(C,D,g);
assert(numel(net)==numel(C) && numel(faces)==numel(C)+1);
assert(faces(1)==0 && faces(end)==0);
assert(abs(sum(net)) < 1e-12, 'Internal dispersion is not conservative.');
assert(all(f(C,0,g)==0), 'Zero-dispersion limit failed.');
assert(all(f(3*ones(5,1),D,g)==0), 'Uniform-state dispersion must vanish.');
% Forward Euler transport-only test at stable timestep: mass conservation.
dt = 0.1;
Cnew = C + dt*net/g.cellGasVoidVolume;
assert(abs(sum(Cnew-C)*g.cellGasVoidVolume)<1e-12);
assert(min(Cnew)>=-1e-12, 'Diffusion test created negative concentrations.');
% A negative D must be rejected.
caught = false;
try
    f(C,-1,g);
catch ME
    caught = strcmp(ME.identifier,'STEVE_DigitalTwin:InvalidAxialDispersion');
end
assert(caught, 'Negative dispersion was not rejected.');
fprintf('PASS: internal-flux conservation, boundary conditions, zero limit, uniform field, and input checks.\n');

% Optional full-solver equivalence, only when an initialized valid
% parameter structure is supplied explicitly to this function's caller.
% DefaultParameters typically includes unset (NaN) calibrated coefficients,
% so it is NOT safe to force a full simulation with those defaults.
report = struct('fluxConservation',true,'zeroDispersion',true, ...
    'uniformState',true,'inputValidation',true, ...
    'fullSolverRegression','NOT RUN: requires configured calibrated parameters', ...
    'VHabRuntime','NOT RUN: requires local MATLAB/V-HAB');
fprintf('NOTE: full solver regression and V-HAB runtime checks remain pending.\n');
end
