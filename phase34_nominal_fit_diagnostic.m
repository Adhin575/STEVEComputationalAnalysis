function report = phase34_nominal_fit_diagnostic(varargin)
%PHASE34_NOMINAL_FIT_DIAGNOSTIC Traceable comparison of frozen and legacy fits.
% This does NOT calibrate or change the governing equations. Only nominal
% merged data are loaded. Cycles 5-7 are held out and never optimized on.
% It reveals whether archived calibration is better than the older hardcoded
% GUI coefficients and identifies the early-switching residual separately.
% Usage: report = phase34_nominal_fit_diagnostic();
%        report = phase34_nominal_fit_diagnostic('MakePlots',false);

projectRoot = fileparts(mfilename('fullpath'));
parser = inputParser;
addParameter(parser,'SaveDirectory',fullfile(projectRoot,'AUDIT','PHASE34_FIT_DIAGNOSTIC'));
addParameter(parser,'MakePlots',true,@(x)islogical(x) && isscalar(x));
parse(parser,varargin{:});
out = parser.Results.SaveDirectory;
if ~isfolder(out), mkdir(out); end

file = fullfile(projectRoot,'nominal_fit.mat');
assert(isfile(file),'STEVE:Phase34:FitMissing','nominal_fit.mat is unavailable.');
loaded = load(file,'study'); study = loaded.study;
assert(study.fit.converged && ...
    isequal(study.calibrationCycles(:).',[2 3 4]) && ...
    isequal(study.validationCycles(:).',[5 6 7]) && ...
    isfield(study,'usedHoldoutToTune') && ~study.usedHoldoutToTune, ...
    'STEVE:Phase34:FitInvalid','The archive lacks an independent frozen nominal fit.');
source = STEVE_DigitalTwin.data.locateNominalCSV(projectRoot);
[~,srcBase,srcExt] = fileparts(source);
[~,fitBase,fitExt] = fileparts(char(study.sourceFile));
assert(strcmpi([srcBase srcExt],[fitBase fitExt]), ...
    'STEVE:Phase34:DataMismatch','Fit and measured merged dataset do not match.');

raw = STEVE_DigitalTwin.data.loadSTEVECSV(source);
data = STEVE_DigitalTwin.data.cleanExperimentalData(raw,source);
pFrozen = study.calibratedParameters;
backend = STEVE_App.services.BackendService(projectRoot,projectRoot);
pLegacy = backend.getConfiguredAdsorptionParameters();

IDs = [5;6;7]; n = numel(IDs);
archivedRMSE = nan(n,1); legacyRMSE = nan(n,1);
archivedSustainedRMSE = nan(n,1); legacySustainedRMSE = nan(n,1);
archivedCapacity_mol_kg = nan(n,1);
measuredApparentCapacity_mol_kg = nan(n,1);
results = cell(n,1);
for k=1:n
    cycle = STEVE_DigitalTwin.data.extractCycle(data,IDs(k));
    frozen = STEVE_DigitalTwin.validation.validateAdsorptionCycle(pFrozen,cycle,600);
    legacy = STEVE_DigitalTwin.validation.validateAdsorptionCycle(pLegacy,cycle,600);
    archivedRMSE(k) = frozen.globalRMSE;
    legacyRMSE(k) = legacy.globalRMSE;
    archivedSustainedRMSE(k) = frozen.sustainedRMSE;
    legacySustainedRMSE(k) = legacy.sustainedRMSE;
    archivedCapacity_mol_kg(k) = frozen.qModel;
    measuredApparentCapacity_mol_kg(k) = frozen.qExperimental;
    results{k} = struct('cycle',IDs(k),'measured',frozen.measuredNormalizedOutlet, ...
        'time_s',frozen.time,'frozen',frozen.sim.normalizedOutlet, ...
        'legacy',legacy.sim.normalizedOutlet);
end
comparison = table(IDs,archivedRMSE,legacyRMSE, ...
    archivedSustainedRMSE,legacySustainedRMSE, ...
    archivedCapacity_mol_kg,measuredApparentCapacity_mol_kg, ...
    'VariableNames',{'Cycle','FrozenRMSE','LegacyRMSE', ...
    'FrozenSustainedRMSE','LegacySustainedRMSE', ...
    'FrozenModelCapacity_mol_kg','MeasuredApparentCapacity_mol_kg'});
writetable(comparison,fullfile(out,'holdout_comparison.csv'));
report = struct('sourceFile',source,'comparison',comparison, ...
    'calibrationCycles',[2 3 4],'validationCycles',[5 6 7], ...
    'fit',study.fit,'frozenParameters',pFrozen.model, ...
    'legacyParameters',pLegacy.model,'results',{results}, ...
    'validationTuned',false,'experimentalFaultValidation',false, ...
    'interpretation',['Frozen and legacy parameter sets evaluated without ' ...
      'recalibrating. Near-bound fit and uncertain residual loading mean ' ...
      'that a smaller error is not proof of physical model validity. ' ...
      'The first 10 min contains unmodeled switching/analyzer dynamics.']);
save(fullfile(out,'diagnostic.mat'),'report','-v7.3');
if parser.Results.MakePlots
    fig = figure('Name','STEVE nominal frozen-versus-legacy holdout', ...
        'Color','w','Visible','off','Position',[100 100 1130 920]);
    cleanUp = onCleanup(@()close(fig)); %#ok<NASGU>
    tl=tiledlayout(fig,3,1,'TileSpacing','compact','Padding','compact');
    for k=1:n
        a=nexttile(tl); h=results{k};
        plot(a,h.time_s/60,h.measured,'.','Color',[0 0.45 0.70], ...
            'MarkerSize',4,'DisplayName','Measured (nominal)');hold(a,'on');
        plot(a,h.time_s/60,h.frozen,'-','Color',[0.88 0.38 0.05], ...
            'LineWidth',1.7,'DisplayName','Frozen 2-4 fit');
        plot(a,h.time_s/60,h.legacy,'--','Color',[0.35 0.35 0.35], ...
            'LineWidth',1.3,'DisplayName','Legacy hardcoded coefficients');
        xline(a,10,':','10-min calibration cutoff', ...
            'HandleVisibility','off');
        xlim(a,[0 80]);ylabel(a,'C_{out}/C_{in}');
        title(a,sprintf('Held-out nominal Cycle %d | frozen RMSE %.3f; legacy %.3f', ...
            IDs(k),archivedRMSE(k),legacyRMSE(k)));
        grid(a,'on');set(a,'FontSize',11);
        if k==1,legend(a,'Location','northeast');end
    end
    xlabel(tl,'Adsorption time [min]');
    title(tl,'STEVE: measured data versus two frozen predictive parameter sets');
    exportgraphics(fig,fullfile(out,'frozen_vs_legacy_holdout.png'),'Resolution',300);
    exportgraphics(fig,fullfile(out,'frozen_vs_legacy_holdout.pdf'),'ContentType','vector');
end
fprintf('Phase34: frozen and legacy fits evaluated on held-out nominal Cycles 5-7.\n');
disp(comparison);
fprintf('Not a new model calibration; no improvement is asserted before reading the metrics.\n');
end
