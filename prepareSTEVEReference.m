function reference = prepareSTEVEReference()
%PREPARESTEVEREFERENCE Refit and freeze capacity-informed adsorption model.
% Requires bundled 20220122.csv. Fits Cycles 2-4; evaluates held-out 5-7.
% Run this once before Phases 4, 12-17 or using the GUI. Later callers
% automatically build the missing reference, but explicit preparation
% makes the calibration and validation provenance visible.
root=fileparts(mfilename('fullpath'));
reference=STEVE_DigitalTwin.calibration.buildCapacityInformedReference(root);
end
