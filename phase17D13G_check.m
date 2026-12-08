function report = phase17D13G_check()
%PHASE17D13G_CHECK Tests runtime adapter -> enhanced adsorption solver.
% Uses synthetic verification parameters ONLY; no measured-duty cycle needed.
fprintf('STEVE 17D-13G | Live adsorption adapter test\n');
p = STEVE_DigitalTwin.verification.verificationParameters();
p.model.axialDispersion = 1e-5; % synthetic [m^2/s]
p.model.pressureCouplingEnabled = true;
p.model.adsorptionTemperatureKineticsEnabled = true;
p.model.kLDFTref = p.adsorption.T_in;
p.model.kLDFActivationEnergy = 20000; % synthetic [J/mol]
expected = STEVE_VHAB.runtime.livePhysicsSettings(p);
assert(expected.axialDispersionEnabled && ...
    expected.pressureCouplingEnabled && expected.temperatureKineticsEnabled);
adapter = STEVE_VHAB.runtime.AdsorptionAdapter(p);
state = STEVE_VHAB.runtime.RuntimeState(p);
state.setMode('ADSORPTION');
% setAdsorptionState uses the runtime's existing spatial dimensions.
snap = state.snapshot();
state.setAdsorptionState(zeros(size(snap.C_mol_m3)), ...
    zeros(size(snap.q_mol_kg)), ...
    p.adsorption.T_in*ones(size(snap.T_K)));
result = adapter.advance(state, 5);
assert(isfield(result,'physics'));
assert(result.physics.axialDispersionEnabled && ...
    result.physics.pressureDropCoupled && ...
    result.physics.adsorptionTemperatureKineticsEnabled);
assert(~isempty(adapter.lastResult) && adapter.propagationCount == 1);
assert(all(isfinite(result.C(:))) && all(isfinite(result.T(:))));
fprintf('PASS | live runtime adapter propagated all three switches\n');
% Negative configuration validation: enable pressure without coefficients.
pBad = p;
pBad.model.pelletDiameter = NaN;
rejected = false;
try
    STEVE_VHAB.runtime.livePhysicsSettings(pBad);
catch
    rejected = true;
end
assert(rejected,'Expected missing pressure coefficient to be rejected.');
fprintf('PASS | invalid enabled-physics inputs rejected\n');
report = struct('adapterPassed',true,'invalidInputPassed',true, ...
    'liveSessionTested',false,'guiTelemetryTested',false, ...
    'provenance','Synthetic verification only');
fprintf('PENDING | LiveSimulationSession measured-duty run and GUI telemetry\n');
end
