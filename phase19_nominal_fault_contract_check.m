function report = phase19_nominal_fault_contract_check(mode)
%PHASE19_NOMINAL_FAULT_CONTRACT_CHECK Nominal CSV and vacuum-fault checks.
%
% Usage:
%   report = phase19_nominal_fault_contract_check();           % 80 min/phase
%   report = phase19_nominal_fault_contract_check('physical'); % 80 min/phase
%   report = phase19_nominal_fault_contract_check('smoke');    % 40 s/phase
%
% This test checks data-source provenance, chronological cycle availability,
% parameter wiring, fault onset, and a physics-based pumping response.
% It does NOT calibrate the parameters or validate the fault response.
%
% Place this file in the PROJECT root, beside launchSTEVEApp.m.

%% Select the test duration
if nargin < 1 || isempty(mode)
    mode = 'physical';
end
mode = lower(char(mode));
assert(any(strcmp(mode, {'physical','smoke'})), ...
    'STEVE:Phase19:InvalidMode', ...
    'Mode must be ''physical'' or ''smoke''.');

%% Locate the project and sole authorized nominal experimental CSV
projectFolder = fileparts(mfilename('fullpath'));
addpath(projectFolder);

file = STEVE_DigitalTwin.data.locateNominalCSV(projectFolder);
assert(contains(lower(file), 'merged'), ...
    'STEVE:Phase19:WrongSource', ...
    'Only the merged CSV is permitted for nominal data.');

raw = STEVE_DigitalTwin.data.loadSTEVECSV(file);
data = STEVE_DigitalTwin.data.cleanExperimentalData(raw, file);

%% Verify independent chronological calibration/validation cycle split
calibrationCycles = [2 3 4];
validationCycles  = [5 6 7];

assert(isequal(data.calibrationCycles(:).', calibrationCycles) && ...
       isequal(data.validationCycles(:).', validationCycles), ...
    'STEVE:Phase19:InvalidSplit', ...
    'Expected calibration cycles 2-4 and validation cycles 5-7.');

for k = [calibrationCycles validationCycles]
    cycle = STEVE_DigitalTwin.data.extractCycle(data, k);
    assert(cycle.hasDesorption && ...
           numel(cycle.adsorption.time) > 100 && ...
           numel(cycle.desorption.time) > 100, ...
        'STEVE:Phase19:IncompleteCycle', ...
        'Chronological cycle %d is incomplete.', k);
end

%% Obtain a finite provisional physical parameter set from the backend
% The default parameter factory intentionally contains NaN placeholders.
% This phase check is NOT a substitute for merged-CSV calibration.
backend = STEVE_App.services.BackendService( ...
    projectFolder, projectFolder);
p = backend.getConfiguredCyclicParameters();

required = [p.model.qSaturation, ...
            p.model.langmuirBref, ...
            p.model.kLDF, ...
            p.model.heatAdsorption, ...
            p.model.nominalPumpSpeed];
assert(all(isfinite(required)), ...
    'STEVE:Phase19:MissingParameters', ...
    'The provisional physical coefficients must be finite.');

%% Test mode: full physical timing or short wiring-only timing
if strcmp(mode, 'physical')
    p.adsorption.duration = 80 * 60;  % 4800 seconds
    p.desorption.duration = 80 * 60;  % 4800 seconds
    nTimeSamples = 481;              % 10-second output spacing
else
    p.adsorption.duration = 40;       % smoke test only; not real STEVE
    p.desorption.duration = 40;
    nTimeSamples = 21;
end

% Keep shared timing fields synchronized.
p.numerics.adsorptionDuration = p.adsorption.duration;
p.numerics.desorptionDuration = p.desorption.duration;
p.numerics.fullCycleDuration = ...
    p.adsorption.duration + p.desorption.duration;

tAds = linspace(0, p.adsorption.duration, nTimeSamples);
tDes = linspace(0, p.desorption.duration, nTimeSamples);

fprintf('\nPhase 19 mode: %s\n', mode);
fprintf('Adsorption: %.1f min; desorption: %.1f min\n', ...
    p.adsorption.duration/60, p.desorption.duration/60);

%% Compare identical nominal and degraded scenarios
% Cycle 1: alpha_v = 1 (no fault)
% Cycle 2: alpha_v = 0.5 (50%% effective pumping speed)
% Both use the same initial conditions, durations and heater settings.
nCycles = 2;
alphaVacuum = 0.5;
faultOnsetCycle = 2;

study = STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
    p, nCycles, alphaVacuum, faultOnsetCycle, ...
    'AdsorptionTimeVector', tAds, ...
    'DesorptionTimeVector', tDes);

assert(study.degraded.cycles{1}.vacuumEffectiveness == 1 && ...
       study.degraded.cycles{2}.vacuumEffectiveness == alphaVacuum, ...
    'STEVE:Phase19:FaultOnset', ...
    'The effective pumping reduction did not begin at cycle 2.');

assert(strcmp(study.label, ...
    'Physics-Based Simulated Vacuum-Fault Data'), ...
    'STEVE:Phase19:WrongLabel', ...
    'Generated fault predictions must be labeled as simulated.');

%% Check the *trajectory*, not only its final pressure
pNominal = study.nominal.cycles{2}.desorption.pressure_Pa(:);
pDegraded = study.degraded.cycles{2}.desorption.pressure_Pa(:);

assert(isequal(size(pNominal), size(pDegraded)) && ...
       all(isfinite(pNominal)) && all(isfinite(pDegraded)) && ...
       all(pNominal >= 0) && all(pDegraded >= 0), ...
    'STEVE:Phase19:InvalidPressure', ...
    'Pressure histories are incompatible or nonphysical.');

maxPressureDifference_Pa = max(abs(pNominal - pDegraded));
pressureScale_Pa = max([1; abs(pNominal); abs(pDegraded)]);

assert(maxPressureDifference_Pa > 1e-10 * pressureScale_Pa, ...
    'STEVE:Phase19:NoPumpEffect', ...
    'Changing vacuum effectiveness had no detectable pressure effect.');

%% Return explicit scope and provenance
report = struct();
report.result = 'PASS: synthetic integration check only';
report.testMode = mode;
report.source = file;
report.samples = data.nSamples;
report.dataQuality = data.quality;
report.calibrationCycles = calibrationCycles;
report.validationCycles = validationCycles;
report.adsorptionDuration_s = p.adsorption.duration;
report.desorptionDuration_s = p.desorption.duration;
report.faultOnsetCycle = faultOnsetCycle;
report.alphaVacuum = alphaVacuum;
report.maximumPressureDifference_Pa = maxPressureDifference_Pa;
report.nominalFinalPressure_Pa = pNominal(end);
report.degradedFinalPressure_Pa = pDegraded(end);
report.label = study.label;
report.scope = ['Nominal CSV provenance and simulated vacuum-fault ' ...
    'wiring; NOT nominal calibration or experimental fault validation'];

fprintf('PASS: Nominal CSV provenance and dynamic vacuum-fault wiring.\n');
fprintf('Maximum simulated pressure difference: %.6g Pa\n', ...
    maxPressureDifference_Pa);
fprintf('This check is NOT experimental fault validation.\n');

end
