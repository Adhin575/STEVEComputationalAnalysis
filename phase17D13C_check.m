function report = phase17D13C_check()
%PHASE17D13C_CHECK Synthetic verification of adsorption Arrhenius kinetics.
% Does not establish experimental adsorption activation energy.
fprintf('STEVE Phase 17D-13C: adsorption kinetic coupling tests\n');
model = 'STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal';
p = STEVE_DigitalTwin.verification.verificationParameters();
p.model.axialDispersion = 0;
p.model.pressureCouplingEnabled = false;
p.adsorption.duration = 180;
t = linspace(0, p.adsorption.duration, 61);
args = {'TimeVector', t, 'InitialTemperature', p.adsorption.T_in};
% Legacy branch and explicitly disabled branch must agree.
p.model.adsorptionTemperatureKineticsEnabled = false;
a = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p, args{:});
% Zero activation energy must exactly reduce to the constant-k model.
p.model.adsorptionTemperatureKineticsEnabled = true;
p.model.kLDFTref = p.adsorption.T_in;
p.model.kLDFActivationEnergy = 0;
b = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p, args{:});
err = max(abs([a.C(:)-b.C(:); a.q(:)-b.q(:); a.T(:)-b.T(:)]));
assert(err < 1e-7, 'Zero-activation regression mismatch: %g', err);
% Positive synthetic activation energy: check exact reference and trend.
p.model.kLDFActivationEnergy = 2e4; % SYNTHETIC J/mol, not calibrated
Tref = p.model.kLDFTref;
k = STEVE_DigitalTwin.core.adsorption.temperatureRateConstant( ...
    p.model.kLDF, [Tref-10;Tref;Tref+10], Tref, p.model.kLDFActivationEnergy);
assert(abs(k(2)-p.model.kLDF) < 1e-13 && k(1)<k(2) && k(2)<k(3), ...
    'Arrhenius reference/temperature trend failure.');
c = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p,args{:});
assert(all(isfinite([c.C(:);c.q(:);c.T(:)])), 'Nonfinite coupled states.');
assert(c.physics.adsorptionTemperatureKineticsEnabled, 'Kinetics provenance missing.');
% Invalid enabled configuration must be rejected (not silently defaulted).
p.model.kLDFActivationEnergy = NaN;
rejected = false;
try
    STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p,args{:});
catch ME
    rejected = strcmp(ME.identifier,'STEVE_DigitalTwin:InvalidAdsorptionArrheniusParameters');
end
assert(rejected, 'NaN activation energy was not rejected.');
report = struct('passed',true,'zeroActivationMaxAbsError',err, ...
    'syntheticActivationEnergy_J_mol',2e4, ...
    'fullCycleValidated',false,'experimentalCalibrationValidated',false);
fprintf('PASS: disabled baseline; zero activation; T trend; transient solve; invalid inputs.\n');
fprintf('NOTE: full-cycle conservation and V-HAB runtime remain pending.\n');
end
