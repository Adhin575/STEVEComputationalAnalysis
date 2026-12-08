
function report = phase18_integrity_check()
%PHASE18_INTEGRITY_CHECK Regression gate for corrected runtime contracts.
% Synthetic FV tests do NOT establish experimental validation.

root = fileparts(mfilename('fullpath'));

if isempty(which('STEVE_DigitalTwin.config.defaultParameters'))
    error('STEVE:Integrity:Path', ...
        'Copy this file to PROJECT root and add PROJECT to the MATLAB path.');
end

report = struct();
report.provenance = ...
    'Synthetic verification; NOT experimental validation';

%% 1. GUI gas composition

backend = STEVE_App.services.BackendService('', root);

result = backend.setConfigurationValue( ...
    'inletCO2_percent', 0.35);

assert(result.success, ...
    'STEVE:Integrity:GUIInput', ...
    'GUI rejected a valid inlet CO2 setting.');

pDraft = backend.getConfiguredDraftParameters();

y = [ ...
    pDraft.adsorption.yCO2_in, ...
    pDraft.adsorption.yO2_in, ...
    pDraft.adsorption.yN2_in];

assert(abs(sum(y)-1) < 1e-12 && all(y >= 0), ...
    'STEVE:Integrity:GasComposition', ...
    'Gas fractions do not sum to unity.');

pBase = STEVE_DigitalTwin.config.defaultParameters();

assert(abs(y(2)/y(3) - ...
    pBase.adsorption.yO2_in/pBase.adsorption.yN2_in) < 1e-12, ...
    'STEVE:Integrity:CarrierRatio', ...
    'O2:N2 ratio was not preserved.');

report.gasCompositionPass = true;

%% 2. Parameter forwarding through adsorption adapter

pRun = backend.getConfiguredCyclicParameters();

a = STEVE_VHAB.runtime.AdsorptionAdapter(pRun);

fields = { ...
    'qSaturation', 'langmuirBref', 'langmuirTref', ...
    'kLDF', 'heatAdsorption', 'sorbentCp', ...
    'gasCpMolar', 'wallThermalCapacitance', ...
    'UA', 'heaterEfficiency'};

for i = 1:numel(fields)

    f = fields{i};

    assert(isequal(a.p.model.(f), pRun.model.(f)), ...
        'STEVE:Integrity:ParameterOverwrite', ...
        'Adapter changed model coefficient %s.', f);

end

configData = backend.getConfigurationData();

assert(configData.calibrated.heatAdsorption_J_mol == ...
    pRun.model.heatAdsorption && ...
    configData.calibrated.UA_W_K == pRun.model.UA && ...
    configData.calibrated.nominalPumpSpeed_m3_s == ...
    pRun.model.nominalPumpSpeed, ...
    'STEVE:Integrity:GUIProvenance', ...
    'GUI reference is not the active cyclic model.');

report.parameterForwardingPass = true;

%% 3. Adsorption mass conservation

p = STEVE_DigitalTwin.verification.verificationParameters();

p.adsorption.duration = 20;
p.model.axialDispersion = 1e-5;

t = linspace(0, 20, 2001).';

% Uncoupled thermal adsorption
rPlain = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal( ...
    p, 'TimeVector', t);

plain = STEVE_DigitalTwin.analysis.adsorption.massClosure(rPlain);

assert(~plain.pressureCoupled && ...
    abs(plain.relativeResidual) < 0.01, ...
    'STEVE:Integrity:UncoupledClosure', ...
    'Uncoupled thermal FV balance exceeds 1 percent.');

% Pressure-coupled adsorption
p.model.pressureCouplingEnabled = true;
p.model.pelletDiameter = 5e-4;

rCoupled = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal( ...
    p, 'TimeVector', t);

coupled = STEVE_DigitalTwin.analysis.adsorption.massClosure(rCoupled);

assert(coupled.pressureCoupled && ...
    abs(coupled.relativeResidual) < 0.01, ...
    'STEVE:Integrity:CoupledClosure', ...
    'Pressure-coupled FV balance exceeds 1 percent.');

assert(all(diff(rCoupled.pressureFace_Pa,1,1)<0,'all'), ...
    'STEVE:Integrity:ErgunPressure', ...
    'Pressure must decrease along the bed.');

assert(all(rCoupled.C(:) >= 0) && ...
    all(rCoupled.q(:) >= 0), ...
    'STEVE:Integrity:NonnegativeState', ...
    'Negative concentration or loading.');

report.uncoupledMassResidual = plain.relativeResidual;
report.coupledMassResidual = coupled.relativeResidual;
report.adsorptionMassClosurePass = true;

%% 4. Runtime state continuity

state = STEVE_VHAB.runtime.RuntimeState(pRun);
state.setMode('ADSORPTION');

ra = STEVE_VHAB.runtime.AdsorptionAdapter(pRun);

stateBefore = state.snapshot();

r = ra.advance(state, 2);

stateAfter = state.snapshot();

assert(max(abs(stateAfter.q_mol_kg - r.q(:,end))) < 1e-10 && ...
    max(abs(stateAfter.C_mol_m3 - r.C(:,end))) < 1e-10 && ...
    max(abs(stateAfter.T_K - r.T(:,end))) < 1e-10, ...
    'STEVE:Integrity:RuntimeContinuity', ...
    'Runtime adapter failed to carry final solver states.');

assert(all(stateAfter.q_mol_kg >= 0) && ...
    any(stateAfter.C_mol_m3 > stateBefore.C_mol_m3), ...
    'STEVE:Integrity:RuntimeBounds', ...
    'Runtime states are nonphysical or did not advance.');

report.runtimeStatePass = true;

%% 5. Completion

report.overall = ...
    'PASS: targeted synthetic and integration checks only';

fprintf('%s\n', report.overall);

end
