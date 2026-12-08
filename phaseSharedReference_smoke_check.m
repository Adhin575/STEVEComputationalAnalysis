function report = phaseSharedReference_smoke_check()
%PHASESHAREDREFERENCE_SMOKE_CHECK Checks common adsorption source.
% This is a parameter-wiring check, NOT a prediction accuracy check.
projectFolder=fileparts(mfilename('fullpath'));
sourceFile=fullfile(projectFolder,'nominal_adsorption_reference.mat');
assert(isfile(sourceFile),'Run prepareSTEVEReference in PROJECT first.');
p = STEVE_DigitalTwin.config.standaloneReferenceParameters('cyclic');
[p,ref] = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p,'AutoBuild',false);
assert(ref.fit.exitflag>0 && ref.fit.qSaturation==2);
assert(isequal(ref.calibrationCycles,[2 3 4]));
assert(isequal(ref.validationCycles,[5 6 7]));
assert(~ref.usedHoldoutToTune);
assert(all(isfinite(ref.holdoutGlobalRMSE)));
assert(p.model.qSaturation==ref.fit.qSaturation && ...
    p.model.langmuirBref==ref.fit.langmuirBref && ...
    p.model.kLDF==ref.fit.kLDF);
assert(abs(p.model.heatAdsorption-70000)<1e-6 && ...
    abs(p.model.UA-0.08136885)<1e-8, ...
    'Independent regeneration thermal coefficients changed unexpectedly.');
report=struct('sharedFit',ref.fit, 'holdoutRMSE',ref.holdoutGlobalRMSE, ...
    'holdoutCapacityRelativeError',ref.holdoutCapacityRelativeError, ...
    'adsorptionConditionallyFitted',true, ...
    'regenerationRevalidated',false, ...
    'faultExperimentallyValidated',false);
fprintf('[PASS] Common adsorption parameter source and Cycle 2-4/5-7 separation.\n');
fprintf('Holdout RMSE: %s\n',mat2str(ref.holdoutGlobalRMSE,5));
end
