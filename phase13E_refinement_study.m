function report = phase13E_refinement_study(varargin)
%PHASE13E_REFINEMENT_STUDY Higher-FIDELITY Phase 13E, not an axial grid study.
%
% report = phase13E_refinement_study('Cycle',3)
%
% Displays EXACTLY TWO figures, matching Phase 13E:
%  1. Pressure timing (log axis), measured / original / higher-fidelity
%  2. Bed temperature timing, measured / original / higher-fidelity
%
% No files or folders are written. Numeric reports stay in MATLAB workspace.
% No axial-grid refinement and no arbitrary relabeling of solver accuracy.
%
% Physics added to the original Phase 13E provisional model:
%  - distinct heater/wall (Tw) and sorbent (Tb) thermal states;
%  - two gas inventories/pressures: bed and downstream manifold;
%  - finite gas-line conductance and conserved CO2 / other-gas inventories;
%  - optional finite, temperature-activated OTHER-gas release reservoir.
%    This is an EXPLORATORY mechanism, NOT established water chemistry.
%
% Calibration is performed on experimental Cycles 2 and 4 only by default;
% Cycle 3 is NOT used in coefficient fitting. Independent Cycles 5-7 can
% also be reported for validation (not additionally plotted).
%
% The original Phase 13E model is retained as a reference. The new model
% cannot be called more accurate until independent comparison confirms it.
% 'Higher-fidelity' means additional resolved physical states, NOT a
% proven higher formal finite-difference order. ODE15s uses variable-order
% integration; tightening its tolerances tests numerical, not model-form,
% error. The outgassing composition, manifold volume and leak parameters
% are uncertain and require physical measurements for unique inference.
%
% Name/value options:
% 'Cycle'            3     Display this experimental cycle
% 'TrainingCycles'   [2 4] Calibrate on these cycles (NOT display Cycle)
% 'ValidationCycles' [5 6 7] Additional unplotted holdouts, [] disables
% 'CSVFile'          ''    Merged nominal CSV in '+experimental data'
% 'Calibrate'        true  Set false to see uncalibrated physical baseline
% 'ShowOriginal'     true  Overlay original Phase 13E curves
% 'MaxFunEvals'      240   Maximum evaluations for each calibration stage
%
% REQUIRES existing +STEVE_DigitalTwin package and MATLAB ODE solvers.
% No Optimization Toolbox required (uses base-MATLAB fminsearch).

ip = inputParser;
addParameter(ip,'Cycle',3,@(x)isscalar(x)&&isnumeric(x)&&isfinite(x)&&x>=1&&x==fix(x));
addParameter(ip,'TrainingCycles',[2 4],@(x)isnumeric(x)&&isvector(x)&&all(x>=1)&&all(x==fix(x)));
addParameter(ip,'ValidationCycles',[5 6 7],@(x)isnumeric(x)&&isvector(x)&&all(x>=1)&&all(x==fix(x)));
addParameter(ip,'CSVFile','',@(x)ischar(x)||(isstring(x)&&isscalar(x)));
addParameter(ip,'Calibrate',true,@(x)islogical(x)&&isscalar(x));
addParameter(ip,'ShowOriginal',true,@(x)islogical(x)&&isscalar(x));
addParameter(ip,'MaxFunEvals',240,@(x)isnumeric(x)&&isscalar(x)&&x>=20);
parse(ip,varargin{:});
opt = ip.Results;
train = unique(opt.TrainingCycles(:)','stable');
assert(~ismember(opt.Cycle,train), ...
    'Displayed Cycle must NOT be in the training cycles: preserve an independent comparison.');
assert(~any(ismember(opt.ValidationCycles,train)), ...
    'Training and independent validation cycles must not overlap.');

root = fileparts(mfilename('fullpath'));
csvfile = char(opt.CSVFile);
if isempty(csvfile)
    matches = dir(fullfile(root,'+experimental data','*merged*.csv'));
    assert(numel(matches)==1, ['Expected one merged nominal CSV next to the ' ...
      'project or pass ''CSVFile'',fullPath explicitly.']);
    csvfile = fullfile(matches(1).folder,matches(1).name);
end
assert(isfile(csvfile), 'Merged CSV is unavailable: %s',csvfile);
[~,filename,ext] = fileparts(csvfile);
assert(strcmpi(ext,'.csv')&&contains(lower(filename),'merged'), ...
    'This study requires the nominal merged experimental CSV.');

p = STEVE_DigitalTwin.config.defaultParameters();
STEVE_DigitalTwin.config.validateParameters(p);
% Use exactly the provisional Phase 13E coefficients, NOT a hidden new fit.
p.model.qSaturation = 20;
p.model.langmuirBref = 8.78915717e-03;
p.model.langmuirTref = 294;
p.model.kLDF = 1.53241493e-05;

% Shared capacity-informed Phase 11 adsorption reference (thermal/fault inputs unchanged).
p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);

p.model.kLDFTref = 294;
p.model.kLDFActivationEnergy = 40000;
p.model.nominalPumpSpeed = 1.02457554e-05;
p.fault.vacuumEffectivenessNominal = 1;
p.model.sorbentCp = 900;
p.model.gasCpMolar = 29.1;
p.model.wallThermalCapacitance = 40;
p.model.UA = 0.20;
p.model.heaterEfficiency = 1;
p.desorption.nominalHeaterPower = 120;
p.desorption.heaterRampRate = 5/60;
p.desorption.heaterKp = 25;
p.model.heatAdsorption = 64000;

fprintf('\nPHASE 13E: physically extended regeneration comparison\n');
fprintf('Experimental source: %s\n',csvfile);
fprintf('Training cycles: %s | plotted holdout cycle: %d\n',mat2str(train),opt.Cycle);
fprintf('No grid-count changes. No data, figures or MAT files will be saved.\n');
raw = STEVE_DigitalTwin.data.loadSTEVECSV(csvfile);
data = STEVE_DigitalTwin.data.cleanExperimentalData(raw,csvfile);
needed = unique([train(:);opt.Cycle;opt.ValidationCycles(:)],'stable');
D = cell(1,max(needed));
for k=needed(:)'
    cy = STEVE_DigitalTwin.data.extractCycle(data,k);
    assert(cy.hasDesorption,'Cycle %d lacks regeneration measurements.',k);
    D{k} = prepareCycle(cy,p);
end

% Initial guesses and broad engineering screening bounds (NOT confidence
% intervals). Parameters at bounds or poor holdout fit indicate weak
% identifiability, not successful validation.
% Thermal: Hwall-bed [W/K], UA_sorbent [W/K], Cbed multiplier [-].
Tlo = [0.002, 0.001, 0.5];
Thi = [5.0,   3.0,   8.0];
Tinitial = [0.29,0.13,0.88];
% Gas: manifold volume / bed void volume, leak-equivalent base pressure
% [mmHg], finite OTHER-gas loading [mol/kg], other-gas 80 C reference
% release rate [1/s], CO2 LDF rate multiplier [-], and residual
% CO2 loading after the preceding regeneration [mol/kg].
Plo = [0.10,  0.2,  0.0,  1e-5,  0.1,  0.0];
Phi = [15.0, 20.0,  1.0,  0.05,  100,  1.0];
Pinitial = [0.6,6.5,0.12,0.003,2,0.05];

fopt = optimset('Display','off','MaxIter',round(opt.MaxFunEvals), ...
    'MaxFunEvals',round(opt.MaxFunEvals),'TolX',1e-4,'TolFun',1e-4);
if opt.Calibrate
    fprintf('Fitting thermal parameters on cycles %s...\n',mat2str(train));
    funT = @(u) thermalObjective(decode(u,Tlo,Thi),D,train,p);
    uT = encode(Tinitial,Tlo,Thi);
    [uT,fitObjT,exitT] = fminsearch(funT,uT,fopt);
    thetaT = decode(uT,Tlo,Thi);
    fprintf('Fitting gas transport / finite outgassing parameters...\n');
    funP = @(u) pressureObjective(decode(u,Plo,Phi),thetaT,D,train,p);
    uP = encode(Pinitial,Plo,Phi);
    [uP,fitObjP,exitP] = fminsearch(funP,uP,fopt);
    thetaP = decode(uP,Plo,Phi);
else
    thetaT = Tinitial;
    thetaP = Pinitial;
    fitObjT=NaN;fitObjP=NaN;exitT=NaN;exitP=NaN;
end
if opt.Calibrate && (exitT<=0 || exitP<=0)
    warning('STEVE:HigherFidelity:CalibrationNotConverged', ...
       ['One or both bounded fminsearch stages reached a stopping limit. ' ...
       'Inspect the fitted bounds and consider a larger MaxFunEvals.']);
end

fprintf('Thermal parameters [Hwb UA CbedMultiplier]: %s\n',mat2str(thetaT,5));
fprintf(['Pressure parameters [Vman/Vvoid Pbackground_mmHg OtherGas_q0 ' ...
  'OtherGas_k353 CO2rateMultiplier ResidualCO2]: %s\n'],mat2str(thetaP,5));

% Holdout simulation is fully predictive for T(t), P(t), given measured
% phase-start states and adsorption-integrated loading. Neither measured
% regeneration pressure nor temperature is used as the later boundary.
target = D{opt.Cycle};
sim = simulateCoupled(target,thetaT,thetaP,p,target.tGraph);
orig = [];
if opt.ShowOriginal
    fprintf('Computing the unchanged Phase 13E diagnostic baseline...\n');
    baseCycle = STEVE_DigitalTwin.data.extractCycle(data,opt.Cycle);
    base = STEVE_DigitalTwin.analysis.regeneration.timingDiagnostic(p,baseCycle,64000);
    orig = base.simulation;
end

% Accuracy at the EXACT SAME experimental data timestamps (no resampling
% dependent weighting by the plotting grid, no artificial extrapolation).
[improvedT,improvedP] = errorMetrics(sim,target);
originalT=NaN; originalP=NaN;
if ~isempty(orig)
    originalT = sqrt(mean((interp1(orig.t,orig.meanTemperature_K,target.tExp,'linear',NaN) ...
                 -target.TExp).^2,'omitnan'));
    originalPa = interp1(orig.t,orig.pressure_Pa,target.tExp,'linear',NaN);
    originalP = sqrt(mean(((originalPa-target.PExp)/133.322368421).^2,'omitnan'));
end
fprintf('\nHoldout Cycle %d (entire desorption, independently compared):\n',opt.Cycle);
fprintf('  Temperature RMSE: original %.3f K | extended %.3f K\n',originalT,improvedT);
fprintf('  Pressure RMSE:    original %.3f mmHg | extended %.3f mmHg\n',originalP,improvedP);
if isfinite(originalT) && isfinite(originalP)
    if improvedT>=originalT || improvedP>=originalP
        warning('STEVE:HigherFidelity:NoImprovement', ...
          ['The expanded model did NOT improve both independent metrics. ' ...
           'Do not present it as validated or more accurate.']);
    end
end

% Strictly optional external holdout checks (NO additional plots).
other = opt.ValidationCycles(:)';
other = other(other~=opt.Cycle);
validationRows = zeros(numel(other),3);
for j=1:numel(other)
    vv = D{other(j)};
    pred = simulateCoupled(vv,thetaT,thetaP,p,vv.tFit);
    [tr,pr] = errorMetrics(pred,vv);
    validationRows(j,:)=[other(j),tr,pr];
    fprintf('  Additional holdout Cycle %d: T RMSE %.3f K, P RMSE %.3f mmHg\n', ...
        other(j),tr,pr);
end

% ODE integration refinement for the NEW physical model. This is a
% numerical accuracy check without any additional graphs.
ref = simulateCoupled(target,thetaT,thetaP,p,target.tGraph,true);
refineT = sqrt(mean((sim.Tbed_K-ref.Tbed_K).^2));
refineP = sqrt(mean(((sim.pressure_Pa-ref.pressure_Pa)/133.322368421).^2));
fprintf('Tighter-ODE changes: %.4g K temperature; %.4g mmHg pressure (RMS).\n', ...
    refineT,refineP);
if refineT>0.2 || refineP>0.5
    warning('STEVE:HigherFidelity:NumericalRefinement', ...
      ['ODE refinement changes the predicted histories appreciably. ' ...
       'Tighten solver tolerances before interpreting model accuracy.']);
end
% Independent finite-volume gas-CO2 conservation residual. Each mole
% leaving the sorbent enters gas or the integrated pumped-out inventory.
co2Total = p.bed.sorbentMass*sim.loadingCO2_mol_kg + sim.nBedCO2_mol ...
    + sim.nManCO2_mol + sim.pumpedCO2_mol;
co2Closure = max(abs(co2Total-co2Total(1)));
fprintf('Extended model CO2 conservation: max absolute residual %.4g mol.\n',co2Closure);
assert(co2Closure < 1e-5, ...
  'Extended regeneration CO2 mass balance failed: %.5g mol.',co2Closure);

report = struct();
report.cycle = opt.Cycle;
report.trainingCycles = train;
report.validationCycles = other;
report.experimentalSource = csvfile;
report.experimental = target;
report.originalPhase13E = orig;
report.extendedModel = sim;
report.thermalParameters = struct('HwallBed_W_K',thetaT(1), ...
  'UA_W_K',thetaT(2),'bedHeatCapacityMultiplier',thetaT(3));
report.gasParameters = struct('manifoldVoidVolumeRatio',thetaP(1), ...
  'backgroundPressureEquivalent_mmHg',thetaP(2), ...
  'initialOtherGasLoading_mol_kg',thetaP(3), ...
  'otherGasReleaseRateAt353K_s',thetaP(4), ...
  'CO2LDFRateMultiplier',thetaP(5), ...
  'estimatedInitialResidualCO2_mol_kg',thetaP(6));
report.holdoutRMSE = table(originalT,improvedT,originalP,improvedP, ...
  'VariableNames',{'Phase13E_T_K','Extended_T_K', ...
                   'Phase13E_P_mmHg','Extended_P_mmHg'});
report.additionalHoldouts = array2table(validationRows, ...
  'VariableNames',{'Cycle','TemperatureRMSE_K','PressureRMSE_mmHg'});
report.numericalRefinement = struct('TemperatureRMSChange_K',refineT, ...
  'PressureRMSChange_mmHg',refineP);
report.co2ConservationMaxAbsoluteResidual_mol = co2Closure;
report.numericalAccuracyScreenPass = refineT<=0.2 && refineP<=0.5;
report.measurementMapping = ['AI 32 bed-inlet pressure is compared to ' ...
  'the model bed gas compartment; downstream manifold pressure is an ' ...
  'additional latent state whose sensor location requires plumbing review.'];
report.scientificLimitation = ['OTHER-gas source is a conditional ' ...
  'outgassing hypothesis, not identified species. A reduced independent ' ...
  'error does not validate adsorption/desorption chemistry or V-HAB.'];
report.noFilesSaved = true;
report.optimizer = struct('method','bounded logistic transform + fminsearch', ...
    'thermalExitFlag',exitT,'pressureExitFlag',exitP, ...
    'thermalTrainingObjective',fitObjT,'pressureTrainingObjective',fitObjP);
report.identifiabilityWarning = ['Six gas parameters are conditionally ' ...
  'estimated from two training cycles; separate gas species, initial ' ...
  'residual loading and vacuum plumbing are not uniquely identified.'];
nearBound = ((thetaP-Plo)./(Phi-Plo)<0.01) | ((Phi-thetaP)./(Phi-Plo)<0.01);
report.gasParametersNearBounds = nearBound;
if any(nearBound)
    warning('STEVE:HigherFidelity:Identifiability', ...
       'At least one fitted gas parameter is within 1 percent of a bound.');
end

% EXACTLY TWO FIGURES. Keep Phase 13E axes and reference annotations.
figP = figure('Name',sprintf('Phase 13E - Pressure Timing, Cycle %d',opt.Cycle), ...
    'Color',[0.12 0.12 0.12]);
axP = axes('Parent',figP); hold(axP,'on');
semilogy(axP,target.tExp/60,target.PExp/133.322368421,'.', ...
  'Color',[0.35 0.70 0.97],'MarkerSize',3,'DisplayName','Experiment');
if ~isempty(orig)
    semilogy(axP,orig.t/60,max(orig.pressure_mmHg,1e-5), ...
        '-','Color',[0.95 0.50 0.12],'LineWidth',1.45, ...
        'DisplayName','Original Phase 13E');
end
semilogy(axP,sim.t_s/60,max(sim.pressure_Pa/133.322368421,1e-5), ...
   '-','Color',[0.30 0.88 0.54],'LineWidth',2.1, ...
   'DisplayName','Extended model (held-out)');
yline(axP,20,'--','20 mmHg','Color',[0.75 0.75 0.75]);
exMask = target.tExp>=300; mdMask = sim.t_s>=300;
[~,exi] = max(target.PExp(exMask)); eidx=find(exMask);ePeakT=target.tExp(eidx(exi))/60;
[~,mdi] = max(sim.pressure_Pa(mdMask)); midx=find(mdMask);mPeakT=sim.t_s(midx(mdi))/60;
xline(axP,ePeakT,'--','Experimental peak','Color',[0.70 0.70 0.70]);
xline(axP,mPeakT,':','Extended-model peak','Color',[0.30 0.88 0.54]);
fprintf(['Peak pressure after 5 min: measured %.2f mmHg at %.1f min; ' ...
    'extended %.2f mmHg at %.1f min.\n'], ...
    max(target.PExp(exMask))/133.322368421, ePeakT, ...
    max(sim.pressure_Pa(mdMask))/133.322368421, mPeakT);
xlabel(axP,'Desorption time [min]'); ylabel(axP,'Bed pressure [mmHg]');
title(axP,sprintf('Phase 13E - Pressure Timing, Cycle %d',opt.Cycle));
xlim(axP,[0 80]); grid(axP,'on'); set(axP,'YScale','log');
stylePlot(axP); legend(axP,'show','Location','northeast');

figT = figure('Name',sprintf('Phase 13E - Temperature Timing, Cycle %d',opt.Cycle), ...
    'Color',[0.12 0.12 0.12]);
axT = axes('Parent',figT); hold(axT,'on');
plot(axT,target.tExp/60,target.TExp-273.15,'.', ...
    'Color',[0.35 0.70 0.97],'MarkerSize',3,'DisplayName','Experiment');
if ~isempty(orig)
    plot(axT,orig.t/60,orig.meanTemperature_C,'-', ...
       'Color',[0.95 0.50 0.12],'LineWidth',1.45, ...
       'DisplayName','Original Phase 13E');
end
plot(axT,sim.t_s/60,sim.Tbed_K-273.15,'-', ...
  'Color',[0.30 0.88 0.54],'LineWidth',2.1, ...
  'DisplayName','Extended model (held-out)');
xlabel(axT,'Desorption time [min]'); ylabel(axT,'Mean bed temperature [deg C]');
title(axT,sprintf('Phase 13E - Temperature Timing, Cycle %d',opt.Cycle));
xlim(axT,[0 80]); grid(axT,'on');
stylePlot(axT);legend(axT,'show','Location','southeast');
report.figures = [figP figT];
fprintf('\nDisplayed exactly two figures. Nothing saved to disk.\n');
end

function D = prepareCycle(cycle,p)
valid = isfinite(cycle.desorption.time) & ...
    isfinite(cycle.desorption.temperatureMean_K) & ...
    isfinite(cycle.desorption.pressure_Pa) & ...
    cycle.desorption.pressure_Pa>0;
t = double(cycle.desorption.time(valid));
Te = double(cycle.desorption.temperatureMean_K(valid));
Pe = double(cycle.desorption.pressure_Pa(valid));
t=t(:)-t(1);Te=Te(:);Pe=Pe(:);
[t,ix]=unique(t,'stable');Te=Te(ix);Pe=Pe(ix);
assert(numel(t)>100 && all(diff(t)>0), ...
    'Insufficient monotonic desorption measurements.');
duration = min(p.desorption.duration,t(end));
use = t<=duration;t=t(use);Te=Te(use);Pe=Pe(use);
cap = STEVE_DigitalTwin.analysis.calibration.experimentalWorkingCapacity(cycle,p);
assert(isfinite(cap.workingCapacity_mol_kg) && cap.workingCapacity_mol_kg>0, ...
    'Need valid independently inferred adsorption uptake for initial loading.');
D = struct(); D.tExp=t; D.TExp=Te; D.PExp=Pe;
D.tFit=(0:60:duration)'; D.tGraph=(0:10:duration)';
if D.tFit(end)<duration,D.tFit(end+1)=duration;end
if D.tGraph(end)<duration,D.tGraph(end+1)=duration;end
D.T0=Te(1);D.P0=Pe(1);
D.qBefore=cap.workingCapacity_mol_kg; % residual fitted on training only
D.workingCapacity=cap.workingCapacity_mol_kg;
D.initialLoadingAssumption = 'Measured adsorption uptake + training-fitted residual loading';
end

function J = thermalObjective(theta,D,train,p)
J=0; try
    for k=train
        target=D{k};s=simulateThermal(target,theta,p,target.tFit);
        experiment=interp1(target.tExp,target.TExp,s.t_s,'linear',NaN);
        err=(s.Tbed_K-experiment)/10;
        err=err(isfinite(err));
        J=J+mean(err.^2);
    end
    J=J/numel(train);
    if ~isfinite(J), J=1e8;end
catch
    J=1e8;
end
end

function J = pressureObjective(theta,thermal,D,train,p)
J=0; try
    for k=train
        target=D{k};s=simulateCoupled(target,thermal,theta,p,target.tFit);
        expP=interp1(target.tExp,target.PExp,s.t_s,'linear',NaN);
        expT=interp1(target.tExp,target.TExp,s.t_s,'linear',NaN);
        okP=expP>0 & s.pressure_Pa>0 & isfinite(expP);
        rr=log(s.pressure_Pa(okP)./expP(okP));
        rT=(s.Tbed_K-expT)/10;
        % Pressure fitting with a modest penalty for degrading the already
        % fitted temperature. Log-pressure avoids one atmospheric sample
        % dominating the low-pressure desorption segment.
        J=J+mean(rr.^2)+0.08*mean(rT.^2,'omitnan');
    end
    J=J/numel(train);
    if ~isfinite(J),J=1e8;end
catch
    J=1e8;
end
end

function sim = simulateThermal(D,th,p,tout)
opts=odeset('RelTol',1e-7,'AbsTol',1e-9,'MaxStep',15);
[t,x]=ode15s(@(t,x) thermalRHS(t,x,D,th,p),tout,[D.T0;D.T0],opts);
sim=struct('t_s',t,'Tbed_K',x(:,1),'Twall_K',x(:,2));
end

function dx=thermalRHS(t,x,D,th,p)
Tb=x(1);Tw=x(2);
[h,Qloss,cmult]=deal(th(1),th(2),th(3));
Tcmd=min(D.T0 + p.desorption.heaterRampRate*t,p.desorption.targetTemperature);
Pheat=min(max(p.desorption.heaterKp*(Tcmd-Tw),0),p.desorption.nominalHeaterPower);
Qwall=h*(Tw-Tb);
Cb=p.bed.sorbentMass*p.model.sorbentCp*cmult;
Cw=p.model.wallThermalCapacitance;
dx=[(Qwall-Qloss*(Tb-p.adsorption.T_in))/Cb; ...
    (Pheat-Qwall-0.25*Qloss*(Tw-p.adsorption.T_in))/Cw];
end

function sim = simulateCoupled(D,th,g,p,tout,tight)
if nargin<6,tight=false;end
R=p.constants.R;
V1=pi*(p.bed.innerDiameter^2/4)*p.bed.length*p.bed.voidFraction;
V2=g(1)*V1;
Tman=p.adsorption.T_in;
n1=D.P0*V1/(R*D.T0);
n2=D.P0*V2/(R*Tman);
y0=p.adsorption.yCO2_in;
% States: [Tbed,Twall,qCO2, qOther,
%          nBedCO2,nBedOther,nManCO2,nManOther, pumpedCO2,pumpedOther]
x0=[D.T0;D.T0;D.qBefore+g(6);g(3); ...
    n1*y0;n1*(1-y0);n2*y0;n2*(1-y0);0;0];
if tight
    options=odeset('RelTol',1e-9,'AbsTol',1e-12,'MaxStep',2, ...
        'NonNegative',[3:10]);
else
    options=odeset('RelTol',1e-6,'AbsTol',1e-10,'MaxStep',12, ...
        'NonNegative',[3:10]);
end
rhs=@(t,x) combinedRHS(t,x,D,th,g,p,V1,V2,Tman);
[t,x]=ode15s(rhs,tout,x0,options);
P1=(x(:,5)+x(:,6))*R.*x(:,1)/V1;
P2=(x(:,7)+x(:,8))*R*Tman/V2;
% AI 32 is explicitly the BED-INLET pressure channel in the project data
% mapper. The bed compartment is used for the nominal comparison. The
% manifold pressure is retained separately for plumbing review.
sim=struct('t_s',t,'Tbed_K',x(:,1),'Twall_K',x(:,2), ...
    'pressure_Pa',P1,'bedPressure_Pa',P1,'manifoldPressure_Pa',P2, ...
    'loadingCO2_mol_kg',x(:,3),'loadingOther_mol_kg',x(:,4), ...
    'nBedCO2_mol',x(:,5),'nBedOther_mol',x(:,6), ...
    'nManCO2_mol',x(:,7),'nManOther_mol',x(:,8), ...
    'pumpedCO2_mol',x(:,9),'pumpedOther_mol',x(:,10));
assert(all(isfinite([P1;P2;x(:,1)])) && all(P1>=0) && all(P2>=0), ...
    'Numerical integration produced nonphysical gas inventories.');
end

function dx=combinedRHS(t,x,D,th,g,p,V1,V2,Tman)
R=p.constants.R; ms=p.bed.sorbentMass;
Tb=x(1);Tw=x(2);q=x(3);qOther=x(4);
n=max(x(5:8),0);
n1=n(1)+n(2); n2=n(3)+n(4);
y1=n(1)/max(n1,realmin);y2=n(3)/max(n2,realmin);
P1=n1*R*Tb/V1;P2=n2*R*Tman/V2;
% Temperature-dependent Langmuir and LDF, with unchanged Phase 13E
% reference sorption parameters and a bounded kinetic multiplier.
b=p.model.langmuirBref*exp(p.model.heatAdsorption/R* ...
    (1/Tb-1/p.model.langmuirTref));
qeq=p.model.qSaturation*(b*max(y1*P1,0))/(1+b*max(y1*P1,0));
k=p.model.kLDF*g(5)*exp(p.model.kLDFActivationEnergy/R* ...
    (1/p.model.kLDFTref-1/Tb));
dq=k*(qeq-q);
% Finite activated OTHER-gas inventory. Composition is unknown and may
% represent moisture, desorbed residual gases or outgassing; it is NOT
% assumed to be measured H2O. Initial inventory is an adjustable bound.
kother=g(4)*exp(55000/R*(1/353.15-1/Tb));
dqOther=-kother*max(qOther,0);
releaseCO2=-ms*dq;
releaseOther=-ms*dqOther;
% Two connected gas spaces; source is injected into the sorbent-bed side.
S=p.model.nominalPumpSpeed*p.fault.vacuumEffectivenessNominal;
conductance=5*S;  % fixed ratio, not an independently fitted parameter
flow12=conductance*(P1-P2)/(R*(Tb*(P1>=P2)+Tman*(P1<P2)));
yFrom=y1*(flow12>=0)+y2*(flow12<0);
nPump=max(S*max(P2,0)/(R*Tman),0);
nLeak=S*(g(2)*133.322368421)/(R*Tman);
% Gas mass balances: released gas, signed line transport, pump removal,
% and bounded background ingress (no unaccounted CO2 source).
dBedCO2=releaseCO2-flow12*yFrom;
dBedOther=releaseOther-flow12*(1-yFrom);
dManCO2=flow12*yFrom-nPump*y2;
dManOther=flow12*(1-yFrom)-nPump*(1-y2)+nLeak;
% Two-temperature thermal balance; desorption consumes sorption heat.
Tcmd=min(D.T0+p.desorption.heaterRampRate*t,p.desorption.targetTemperature);
Pheat=min(max(p.desorption.heaterKp*(Tcmd-Tw),0),p.desorption.nominalHeaterPower);
Qwall=th(1)*(Tw-Tb);
Cb=ms*p.model.sorbentCp*th(3)+n1*p.model.gasCpMolar;
Cw=p.model.wallThermalCapacitance;
QCO2=ms*p.model.heatAdsorption*dq;
QOther=ms*40000*dqOther;  % conditional latent heat, J/mol
dTb=(Qwall+QCO2+QOther-th(2)*(Tb-p.adsorption.T_in))/Cb;
dTw=(Pheat-Qwall-0.25*th(2)*(Tw-p.adsorption.T_in))/Cw;
dx=[dTb;dTw;dq;dqOther;dBedCO2;dBedOther;dManCO2;dManOther; ...
    nPump*y2;nPump*(1-y2)];
end

function [eT,eP] = errorMetrics(sim,D)
predT=interp1(sim.t_s,sim.Tbed_K,D.tExp,'linear',NaN);
predP=interp1(sim.t_s,sim.pressure_Pa,D.tExp,'linear',NaN);
eT=sqrt(mean((predT-D.TExp).^2,'omitnan'));
eP=sqrt(mean(((predP-D.PExp)/133.322368421).^2,'omitnan'));
end

function u=encode(x,lo,hi)
x=min(max(x,lo+1e-8*(hi-lo)),hi-1e-8*(hi-lo));
z=(x-lo)./(hi-lo);
u=log(z./(1-z));
end
function x=decode(u,lo,hi)
u=max(min(u,40),-40);
x=lo+(hi-lo)./(1+exp(-u));
end
function stylePlot(ax)
set(ax,'Color',[0.12 0.12 0.12],'XColor',[0.93 0.93 0.93], ...
  'YColor',[0.93 0.93 0.93],'GridColor',[0.60 0.60 0.60], ...
  'GridAlpha',0.35,'FontSize',12,'LineWidth',1);
ax.Title.Color=[0.93 0.93 0.93];
ax.XLabel.Color=[0.93 0.93 0.93];
ax.YLabel.Color=[0.93 0.93 0.93];
lg=legend(ax);lg.Color=[0.12 0.12 0.12];lg.TextColor=[0.93 0.93 0.93];
end
