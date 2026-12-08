function report = phase22_regeneration_thermal_validation(mode, varargin)
%PHASE22_REGENERATION_THERMAL_VALIDATION Independent nominal heater study.
%   ('refit') fit effective full-duty heater power [W] and UA [W/K]
%   on nominal desorption cycles 2-4, hold 5-7 out.
%   ('frozen') re-evaluate pre-fitted Phase 22 thermal fit on cycles 5-7.
% Measured heater duty is an exogenous forcing; this is NOT blind prediction
% of heater control, nor spatial thermocouple validation.
if nargin<1 || isempty(mode),mode='refit';end
mode=lower(char(mode));
assert(any(strcmp(mode,{'frozen','refit'})), ...
    'STEVE:Phase22:InvalidThermalMode','Use refit or frozen.');
folder=fileparts(mfilename('fullpath'));
parser=inputParser;
addParameter(parser,'NominalFitFile',fullfile(folder,'nominal_fit.mat'));
addParameter(parser,'FrozenThermalFile',fullfile(folder,'AUDIT','PHASE22_RESULTS', ...
    'phase22_regeneration_thermal.mat'));
addParameter(parser,'SaveDirectory',fullfile(folder,'AUDIT','PHASE22_RESULTS'));
parse(parser,varargin{:});
loaded=load(parser.Results.NominalFitFile,'study');
assert(loaded.study.fit.converged && ~loaded.study.usedHoldoutToTune, ...
    'STEVE:Phase22:MissingFrozenAdsorptionFit', ...
    'Frozen merged-CSV adsorption study must have converged without held-out tuning.');
p=loaded.study.calibratedParameters;
source=STEVE_DigitalTwin.data.locateNominalCSV(folder);
raw=STEVE_DigitalTwin.data.loadSTEVECSV(source);
data=STEVE_DigitalTwin.data.cleanExperimentalData(raw,source);
calIDs=[2 3 4];valIDs=[5 6 7];
if strcmp(mode,'refit')
    training=cell(numel(calIDs),1);
    for j=1:numel(calIDs)
        training{j}=STEVE_DigitalTwin.data.extractCycle(data,calIDs(j));
        assert(training{j}.hasDesorption);
    end
    fit=STEVE_DigitalTwin.analysis.thermal.calibrateMeasuredHeaterThermal(p,training);
    assert(fit.exitflag>0 && isfinite(fit.objective_K2) && fit.objective_K2<1e20, ...
        'STEVE:Phase22:UnconvergedThermal','Thermal calibration not converged; do not validate/commit.');
else
    frozen=load(parser.Results.FrozenThermalFile,'report');
    fit=frozen.report.fit;
    assert(fit.exitflag>0 && isequal(frozen.report.calibrationCycles,calIDs), ...
        'STEVE:Phase22:BadFrozenThermal','Saved thermal fit must be converged on cycles 2-4.');
end
assert(fit.effectiveHeaterPower_W>=1 && fit.effectiveHeaterPower_W<=1000 && ...
    fit.UA_W_K>=1e-3 && fit.UA_W_K<=10, ...
    'STEVE:Phase22:ThermalOutOfBounds','Calibrated thermal parameters violate screening bounds.');
results=cell(3,1);
metrics=repmat(struct('cycle',NaN,'RMSE_K',NaN,'MAE_K',NaN, ...
    'bias_K',NaN,'transitionRMSE_K',NaN,'interiorRMSE_K',NaN, ...
    'heaterDutyInputAvailable',false),3,1);
for j=1:3
    c=STEVE_DigitalTwin.data.extractCycle(data,valIDs(j));
    assert(c.hasDesorption);
    sim=STEVE_DigitalTwin.model.thermalCalibration.simulateMeasuredHeaterThermal(...
        p,c,fit.effectiveHeaterPower_W,fit.UA_W_K);
    m=STEVE_DigitalTwin.validation.scoreSignal(sim.t_s,...
        sim.temperature_K,c.desorption.time,c.desorption.temperatureMean_K);
    metrics(j).cycle=valIDs(j);metrics(j).RMSE_K=m.RMSE;
    metrics(j).MAE_K=m.MAE;metrics(j).bias_K=m.bias;
    metrics(j).transitionRMSE_K=m.transitionRMSE;
    metrics(j).interiorRMSE_K=m.interiorRMSE;
    metrics(j).heaterDutyInputAvailable=all(isfinite(sim.heaterDutyFraction));
    results{j}=struct('sim',sim,'score',m);
end
report=struct('sourceFile',source,'mode',mode,'fit',fit,'holdout',results, ...
    'metrics',metrics,'calibrationCycles',calIDs,'validationCycles',valIDs, ...
    'optimizationMethod','fminsearch log(heaterEffectivePower,UA)', ...
    'initialParameters',[15;.08], 'lowerBounds',[1;1e-3], ...
    'upperBounds',[1000;10], 'units',{{'W','W/K'}}, ...
    'objective','Mean squared error of mean TC temperatures under observed heater duty', ...
    'heaterDutyIsMeasuredInput',true,'unmeasuredHeaterWiringValidated',false, ...
    'TCMeanNotColocated',true,'measurementUncertaintyProvided',false, ...
    'vacuumFaultExperimentallyValidated',false);
out=parser.Results.SaveDirectory;
if ~isfolder(out),mkdir(out);end
save(fullfile(out,'phase22_regeneration_thermal.mat'),'report','-v7.3');
writetable(struct2table(metrics),fullfile(out,'phase22_thermal_heldout.csv'));
fprintf('Nominal measured-duty thermal validation on cycles %s, RMSE(K): %s\n', ...
    mat2str(valIDs),mat2str([metrics.RMSE_K],6));
fprintf('Mean-TC comparison only; not full thermocouple spatial validation.\n');
end
