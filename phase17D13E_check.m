function report = phase17D13E_check()
%PHASE17D13E_CHECK Static integration checks and optional data smoke test.
% MATLAB GUI still requires manual launch/visual inspection.
workspace = which('STEVE_App.views.PhysicsWorkspace');
service = which('STEVE_App.services.PhysicsVisualizationService');
assert(~isempty(workspace) && ~isempty(service), 'GUI class files not on MATLAB path.');
w = fileread(workspace);
s = fileread(service);
assert(contains(w,'buildAdvancedCoupling') && contains(w,'ADVANCED COUPLING'), ...
    'Advanced coupling GUI code not installed.');
assert(contains(w,'BACK: PRESSURE LOSS') && contains(w,'restorePressureLoss'), ...
    'Back navigation not installed.');
assert(contains(s,'getAdvancedCouplingData') && ...
    contains(s,'verification.verificationParameters'), ...
    'Synthetic coupled-physics service not installed.');
% Verify physical solver fields directly, without constructing UI.
p = STEVE_DigitalTwin.verification.verificationParameters();
p.adsorption.duration = min(p.adsorption.duration, 1200);
p.numerics.nAxialCells = 10;
p.model.axialDispersion = 1e-5;
p.model.pressureCouplingEnabled = true;
p.model.adsorptionTemperatureKineticsEnabled = true;
p.model.kLDFTref = p.adsorption.T_in;
p.model.kLDFActivationEnergy = 20000;
r = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p, ...
    'TimeVector', linspace(0,p.adsorption.duration,241));
assert(isfield(r,'pressureFace_Pa') && isfield(r,'pressureDrop_Pa'));
assert(all(isfinite(r.pressureDrop_Pa(:))) && all(r.pressureFace_Pa(:)>0));
assert(isfield(r,'physics') && r.physics.pressureDropCoupled && ...
    r.physics.axialDispersionEnabled && r.physics.adsorptionTemperatureKineticsEnabled);
report = struct('staticIntegration',true,'combinedDataSmokeTest',true, ...
    'guiVisualInspection','PENDING', 'parameterProvenance','SYNTHETIC VERIFICATION ONLY');
fprintf('PASS | GUI integration source contracts and combined solver output.\n');
fprintf('PENDING | Launch STEVE, open Physics > Pressure Loss > ADVANCED COUPLING, inspect and resize.\n');
end
