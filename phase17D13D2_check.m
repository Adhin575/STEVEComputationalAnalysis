function report = phase17D13D2_check()
%PHASE17D13D2_CHECK Synthetic verification of cycle gas-transition accounting.
% Does NOT claim desorption gas inventory or full-cycle mass conservation.
fprintf('\nSTEVE 17D-13D.2 | Gas transition accounting verification\n');
helper = @STEVE_DigitalTwin.model.cycleManager.gasTransitionAccounting;

% Deterministic arithmetic and input validation independent of the solver.
a = helper([1;2], [0;0], 0.25);
assert(abs(a.adsorptionEndGasCO2_mol - 0.75) < 1e-12);
assert(a.nextAdsorptionInitialGasCO2_mol == 0);
assert(abs(a.unresolvedGasInventoryDifference_mol - 0.75) < 1e-12);
assert(~a.isFullCycleCO2MassClosure && ~a.isModeledPurge);
b = helper([1;2], [0.5;1], [0.1;0.2]);
assert(abs(b.unresolvedGasInventoryDifference_mol - 0.25) < 1e-12);
try
    helper([1;2], [0], 0.25);
    error('STEVE:Test:ExpectedError', 'Mismatched input was accepted.');
catch ME
    if strcmp(ME.identifier, 'STEVE:Test:ExpectedError'), rethrow(ME); end
end
fprintf('PASS | direct bookkeeping, unequal volumes and invalid size\n');

p = STEVE_DigitalTwin.verification.verificationParameters();
p.model.axialDispersion = 0;
p.model.pressureCouplingEnabled = false;
p.model.adsorptionTemperatureKineticsEnabled = false;
state = STEVE_DigitalTwin.model.cycleManager.initializeCycleState(p);
tads = linspace(0, 60, 61);
tdes = linspace(0, 60, 61);
cycle = STEVE_DigitalTwin.model.cycleManager.runSingleCycle( ...
    p, state, 'AdsorptionTimeVector', tads, 'DesorptionTimeVector', tdes);
g = cycle.adsorption.geometry.cellGasVoidVolume;
C = cycle.adsorption.C(:,end);
expected = g * sum(C);
a = cycle.gasTransitionAccounting;
assert(abs(a.adsorptionEndGasCO2_mol-expected) < 1e-10 * max(1, abs(expected)));
assert(all(cycle.nextState.C == 0));
assert(a.nextAdsorptionInitialGasCO2_mol == 0);
assert(~a.isModeledPurge && ~a.isFullCycleCO2MassClosure);
fprintf('PASS | single-cycle accounting, adsorption-end gas %.9g mol\n', expected);

% The two-cycle driver must preserve the per-cycle records and sum them.
r = STEVE_DigitalTwin.model.cycleManager.runCycles( ...
    p, 2, 'InitialState', state, 'AdsorptionTimeVector', tads, ...
    'DesorptionTimeVector', tdes);
assert(numel(r.gasTransitionAccounting) == 2);
sumDifference = sum(cellfun(@(x) x.unresolvedGasInventoryDifference_mol, ...
    r.gasTransitionAccounting));
assert(abs(sumDifference-r.gasTransitionSummary.sumUnresolvedGasInventoryDifference_mol) ...
    < 1e-10 * max(1, abs(sumDifference)));
assert(~r.gasTransitionSummary.isFullCycleCO2MassClosure);
fprintf('PASS | two-cycle aggregation, unresolved sum %.9g mol\n', sumDifference);

report = struct('passed', true, 'singleCycleGasEnd_mol', expected, ...
    'twoCycleUnresolvedDifference_mol', sumDifference, ...
    'fullCycleClosureVerified', false, ...
    'interpretation', r.gasTransitionSummary.interpretation);
filename = fullfile(pwd, 'phase17D13D2_report.txt');
fid = fopen(filename, 'w');
if fid < 0
    warning('STEVE:ReportWrite', 'Could not write report: %s', filename);
else
    cleaner = onCleanup(@() fclose(fid));
    fprintf(fid, 'STEVE 17D-13D.2 | SYNTHETIC VERIFICATION\n');
    fprintf(fid, 'Single-cycle gas at adsorption end: %.12g mol\n', expected);
    fprintf(fid, 'Two-cycle unresolved gas difference: %.12g mol\n', sumDifference);
    fprintf(fid, 'Full-cycle CO2 closure: NOT VERIFIED\n');
    fprintf(fid, '%s\n', report.interpretation);
end
fprintf('13D.2 TESTS PASSED | full desorption gas conservation UNVERIFIED\n');
fprintf('Report: %s\n', filename);
end
