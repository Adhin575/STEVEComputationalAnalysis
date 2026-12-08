function report = phase22_regeneration_pressure_validation(mode, varargin)
%PHASE22_REGENERATION_PRESSURE_VALIDATION Calibrate S on cycles 2-4 only.
% Fits one effective bed pumping speed [m3/s] from early 300s pressure.
% Frozen adsorption model supplies estimated regeneration initial q and
% yCO2; these quantities are NOT independent solid-loading observations.
% The full predictive desorption model uses assumed heater/kinetic physics.
% This is CONDITIONAL pressure validation, not a pump-curve identification.
if nargin<1 || isempty(mode),mode='refit';end
mode=lower(char(mode));
assert(any(strcmp(mode,{'refit','frozen'})), ...
    'STEVE:Phase22:BadPressureMode','Use refit or frozen.');
root=fileparts(mfilename('fullpath'));
parser=inputParser;
addParameter(parser,'NominalFitFile',fullfile(root,'nominal_fit.mat'));
addParameter(parser,'FrozenPressureFile',fullfile(root,'AUDIT','PHASE22_RESULTS', ...
    'phase22_regeneration_pressure.mat'));
addParameter(parser,'SaveDirectory',fullfile(root,'AUDIT','PHASE22_RESULTS'));
addParameter(parser,'Window_s',300);
parse(parser,varargin{:});
assert(parser.Results.Window_s>30 && parser.Results.Window_s<=4800);
loaded=load(parser.Results.NominalFitFile,'study');
assert(loaded.study.fit.converged && ~loaded.study.usedHoldoutToTune, ...
    'STEVE:Phase22:UnverifiedAdsorptionFit','Use a frozen clean adsorption fit.');
p=loaded.study.calibratedParameters;
% Explicit *assumptions*, not independently calibrated kinetics: no
% Arrhenius temperature acceleration when no activation-energy fit exists.
p.model.kLDFTref=p.model.langmuirTref;
p.model.kLDFActivationEnergy=0;
source=STEVE_DigitalTwin.data.locateNominalCSV(root);
raw=STEVE_DigitalTwin.data.loadSTEVECSV(source);
data=STEVE_DigitalTwin.data.cleanExperimentalData(raw,source);
idsTrain=[2 3 4];idsValid=[5 6 7];
train=cell(3,1);valid=cell(3,1);
for j=1:3
    train{j}=STEVE_DigitalTwin.data.extractCycle(data,idsTrain(j));
    valid{j}=STEVE_DigitalTwin.data.extractCycle(data,idsValid(j));
    assert(train{j}.hasDesorption && valid{j}.hasDesorption);
end
trainStates=STEVE_DigitalTwin.calibration.deriveRegenerationInitialStates(p,train);
valStates=STEVE_DigitalTwin.calibration.deriveRegenerationInitialStates(p,valid);
if strcmp(mode,'refit')
    fit=STEVE_DigitalTwin.calibration.calibrateVacuumPumpSpeed(...
        p,train,parser.Results.Window_s,trainStates);
    assert(fit.converged, 'STEVE:Phase22:PumpFitNotConverged', ...
        'Pump fit did not converge; do not commit or validate.');
else
    loadedPressure=load(parser.Results.FrozenPressureFile,'report');
    fit=loadedPressure.report.fit;
    assert(fit.converged && isequal(loadedPressure.report.calibrationCycles,idsTrain), ...
        'STEVE:Phase22:InvalidPressureFit','Frozen pump fit must be trained on cycles 2-4.');
end
p.model.nominalPumpSpeed=fit.nominalPumpSpeed_m3_s;
[Jval,detail]=STEVE_DigitalTwin.calibration.vacuumPumpObjective(...
    log(fit.nominalPumpSpeed_m3_s),p,valid,parser.Results.Window_s,valStates);
metrics=repmat(struct('cycle',NaN,'RMSE_Pa',NaN,'MAE_Pa',NaN, ...
    'bias_Pa',NaN,'relativeMAE_percent',NaN, ...
    'transitionRMSE_Pa',NaN,'interiorRMSE_Pa',NaN, ...
    'logPressureRMSE',NaN,'timeTo20Measured_s',NaN, ...
    'timeTo20Predicted_s',NaN),3,1);
for j=1:3
    sim=detail.sim{j};m=detail.measured{j};
    score=STEVE_DigitalTwin.validation.scoreSignal(sim.t,sim.pressure_Pa, ...
        m.time,m.pressure_Pa,'RelativeErrors',true, ...
        'TransitionWindow_s',60);
    metrics(j).cycle=idsValid(j);
    metrics(j).RMSE_Pa=score.RMSE;metrics(j).MAE_Pa=score.MAE;
    metrics(j).bias_Pa=score.bias;
    metrics(j).relativeMAE_percent=score.relativeMAE_percent;
    metrics(j).transitionRMSE_Pa=score.transitionRMSE;
    metrics(j).interiorRMSE_Pa=score.interiorRMSE;
    metrics(j).logPressureRMSE=detail.cycleLogRMSE(j);
    metrics(j).timeTo20Measured_s=detail.timeTo20Experimental_s(j);
    metrics(j).timeTo20Predicted_s=detail.timeTo20Model_s(j);
end
report=struct('mode',mode,'sourceFile',source,'fit',fit,'metrics',metrics, ...
    'calibrationCycles',idsTrain,'validationCycles',idsValid, ...
    'validationObjectiveLogPressure',Jval,'validationDetail',detail, ...
    'trainingInitialStates',trainStates,'validationInitialStates',valStates, ...
    'initialSorbentLoadingIsMeasured',false, ...
    'initialGasCompositionIsMeasured',false, ...
    'kineticActivationEnergyAssumption_J_mol',0, ...
    'heaterControllerIsModeledNotMeasuredDuty',true, ...
    'onlyEarlyPumpdownPressureScored',true, ...
    'pressureValidationIsConditional',true, ...
    'measurementUncertaintyProvided',false, ...
    'experimentalFaultValidation',false, ...
    'fitMethod','Nelder-Mead on log effective S, bounded 1e-8 to 1e-3 m3/s');
out=parser.Results.SaveDirectory;
if ~isfolder(out),mkdir(out);end
save(fullfile(out,'phase22_regeneration_pressure.mat'),'report','-v7.3');
writetable(struct2table(metrics),fullfile(out,'phase22_pressure_heldout.csv'));
fprintf('Held-out conditional pump-down pressure RMSE [Pa] %s\n', ...
    mat2str([metrics.RMSE_Pa],6));
fprintf('No physical pump-curve or fault-model experimental validation claimed.\n');
end
