function report = phase32_adsorption_capacity_audit(varargin)
%PHASE32_ADSORPTION_CAPACITY_AUDIT Compare Phase 4's synthetic sorption
% test with the actual nominal merged STEVE measurements, without fitting
% or changing any physical parameter to obtain a desired breakthrough.
%
% report = phase32_adsorption_capacity_audit();
% report = phase32_adsorption_capacity_audit('GenerateFigures',false);
%
% Important scientific limitations:
% * Phase 4's qSat=1 mol/kg is SYNTHETIC, not measured 13X capacity.
% * Measured (inlet minus outlet) CO2 provides an APPARENT net inventory
%   change; it is not an independently measured equilibrium sorbent capacity.
% * Cyclic initial loading, tubing dead volume, instrument calibration, and
%   pressure/temperature transients can affect that apparent inventory.
% * A pointwise outlet ratio is not a conventional breakthrough time when
%   its measured transient decreases after switching phases.
%
parser = inputParser;
root = fileparts(mfilename('fullpath'));
addParameter(parser,'SaveDirectory',fullfile(root,'AUDIT','PHASE32_CAPACITY_AUDIT'));
addParameter(parser,'GenerateFigures',true,@(x)islogical(x)&&isscalar(x));
addParameter(parser,'IncludeExperimental',true,@(x)islogical(x)&&isscalar(x));
parse(parser,varargin{:});
outDir = char(parser.Results.SaveDirectory);
if ~isfolder(outDir), mkdir(outDir); end

% 1. EXACT Phase 4 numerical model, kept intentionally synthetic.
p = STEVE_DigitalTwin.verification.verificationParameters();
STEVE_DigitalTwin.config.validateParameters(p);
sim = STEVE_DigitalTwin.model.adsorptionCycle.simulateIsothermal(p);
closure = STEVE_DigitalTwin.analysis.adsorption.massClosure(sim);
assert(abs(closure.relativeResidual) < 1e-5, ...
    'STEVE:Phase32:Conservation', ...
    'Synthetic Phase 4 adsorption mass balance failed: %g',closure.relativeResidual);

M = p.bed.sorbentMass;
qStarAtInlet = STEVE_DigitalTwin.core.equilibrium.langmuirLoading( ...
    sim.inlet.pCO2,p.adsorption.T_in,p.model.qSaturation, ...
    p.model.langmuirBref,p.model.langmuirTref, ...
    p.model.heatAdsorption,p.constants.R);
targetMinutes = [45;80];
nFeed = sim.flow.nDotCO2 .* targetMinutes .* 60;
feedBound = nFeed ./ M;
qMean = mean(sim.q,1).';
phase4Mean45 = interp1(sim.t,qMean,2700,'linear');
phase4Ratio45 = interp1(sim.t,sim.normalizedOutlet,2700,'linear');
assert(phase4Mean45 >= 0 && phase4Mean45 <= feedBound(1)*(1+1e-5), ...
    'STEVE:Phase32:InletBudget', '45-minute synthetic average loading exceeds incoming CO2.');

report = struct();
report.sourceCode = 'phase4_check + verificationParameters + simulateIsothermal';
report.phase4ParameterProvenance = 'SYNTHETIC VERIFICATION VALUES; NOT VALIDATED 13X CAPACITY';
report.qSaturationSynthetic_mol_kg = p.model.qSaturation;
report.langmuirBrefSynthetic_Pa_inv = p.model.langmuirBref;
report.kLDFSynthetic_s_inv = p.model.kLDF;
report.inletPartialPressure_Pa = sim.inlet.pCO2;
report.inletEquilibriumLoadingSynthetic_mol_kg = qStarAtInlet;
report.phase4MeanLoading45_mol_kg = phase4Mean45;
report.phase4OutletRatio45 = phase4Ratio45;
report.phase4MeanLoading80_mol_kg = qMean(end);
report.feedBound45_mol_kg = feedBound(1);
report.feedBound80_mol_kg = feedBound(2);
report.feedCO2_45mol = nFeed(1);
report.feedCO2_80mol = nFeed(2);
report.phase4MassClosure = closure;
report.phase4BreakthroughThresholds = [0.05 0.50 0.95];
report.phase4BreakthroughMinutes = nan(1,3);
for k=1:3
    report.phase4BreakthroughMinutes(k) = ...
        STEVE_DigitalTwin.analysis.adsorption.breakthroughTime( ...
        sim.t,sim.normalizedOutlet,report.phase4BreakthroughThresholds(k))/60;
end

fprintf('\nPHASE 32 CAPACITY AUDIT (synthetic Phase 4 vs measured nominal)\n');
fprintf('  Synthetic qSat = %.3g mol/kg, inlet qStar = %.6g mol/kg\n', ...
    p.model.qSaturation,qStarAtInlet);
fprintf('  CO2 feed bounds: 45 min = %.5f, 80 min = %.5f mol/kg\n',feedBound);
fprintf('  Synthetic Phase 4: 45-min mean q = %.5f mol/kg, C_out/C_in = %.5f\n', ...
    phase4Mean45,phase4Ratio45);
fprintf('  Synthetic threshold times [5, 50, 95]%% = %s min\n', ...
    mat2str(report.phase4BreakthroughMinutes,5));

% 2. The actual MERGED nominal dataset, never an anomalous CSV.
if parser.Results.IncludeExperimental
    source = STEVE_DigitalTwin.data.locateNominalCSV(root);
    raw = STEVE_DigitalTwin.data.loadSTEVECSV(source);
    data = STEVE_DigitalTwin.data.cleanExperimentalData(raw,source);
    reports = struct('cycle',{},'measuredMedianFlow_SLPM',{}, ...
        'measuredMedianInletCO2MoleFraction',{},'outletRatio45',{}, ...
        'outletRatio80',{},'apparentRetained45_mol_kg',{}, ...
        'apparentRetained80_mol_kg',{},'measuredIn80_mol',{}, ...
        'measuredOut80_mol',{});
    histories = cell(3,1);
    ids=[5 6 7];
    standardMolPerLiter = p.constants.P_std * p.constants.L_to_m3 / ...
        (p.constants.R * p.constants.T_std);
    for k=1:numel(ids)
        mask = data.cycleNumber==ids(k) & data.phase=="adsorption";
        if isfield(data,'quality'),mask=mask & data.quality.sampleValid;end
        t=data.time(mask);t=t(:)-t(find(isfinite(t),1,'first'));
        fin=data.flowUpstream_SLPM(mask);fout=data.flowDownstream_SLPM(mask);
        yin=data.yCO2_in(mask);yout=data.yCO2_out(mask);
        assert(numel(t)>100 && all(diff(t)>0), ...
            'STEVE:Phase32:MissingCycle','Missing/nonmonotonic cycle %d data',ids(k));
        valid = isfinite(fin)&isfinite(fout)&isfinite(yin)&isfinite(yout) & ...
            fin>=0&fout>=0&yin>=0&yout>=0;
        assert(all(valid), 'STEVE:Phase32:InvalidSamples', ...
            'Cycle %d includes invalid nominal flow or CO2 samples; do not silently impute.',ids(k));
        nin = standardMolPerLiter .* fin .* yin ./ 60;
        nout = standardMolPerLiter .* fout .* yout ./ 60;
        nCumIn = cumtrapz(t,nin);
        nCumOut = cumtrapz(t,nout);
        apparentQ = (nCumIn-nCumOut)./M;
        medianY = median(yin,'omitnan');
        ratio = yout ./ medianY;
        assert(t(end)>=4800,'STEVE:Phase32:ShortCycle', ...
            'Cycle %d is shorter than the nominal 80 min.',ids(k));
        reports(k).cycle = ids(k);
        reports(k).measuredMedianFlow_SLPM = median(fin,'omitnan');
        reports(k).measuredMedianInletCO2MoleFraction = medianY;
        reports(k).outletRatio45 = interp1(t,ratio,2700,'linear');
        reports(k).outletRatio80 = interp1(t,ratio,4800,'linear');
        reports(k).apparentRetained45_mol_kg = interp1(t,apparentQ,2700,'linear');
        reports(k).apparentRetained80_mol_kg = interp1(t,apparentQ,4800,'linear');
        reports(k).measuredIn80_mol = interp1(t,nCumIn,4800,'linear');
        reports(k).measuredOut80_mol = interp1(t,nCumOut,4800,'linear');
        histories{k} = struct('cycle',ids(k),'time_min',t/60, ...
            'outletRatio',ratio,'apparentDeltaLoading_mol_kg',apparentQ);
        fprintf('  Measured cycle %d: ratio(45/80)=(%.4f, %.4f); ', ...
            ids(k),reports(k).outletRatio45,reports(k).outletRatio80);
        fprintf('apparent net uptake(45/80)=(%.4f, %.4f) mol/kg\n', ...
            reports(k).apparentRetained45_mol_kg,reports(k).apparentRetained80_mol_kg);
    end
    report.mergedSourceFile = source;
    report.measuredHeldout = reports;
    report.apparentUptakeCaveat = ...
        ['Integrated measured inlet minus outlet gas CO2; includes unmodeled ' ...
         'gas accumulation/dead-volume/sensor effects; NOT measured saturation capacity.'];
    T = struct2table(reports);
    writetable(T,fullfile(outDir,'heldout_measured_capacity_audit.csv'));
else
    histories = {};
    report.mergedSourceFile = '';
    report.measuredHeldout = [];
end

% 3. Full reproducibility; figures use only raw measurements or real
% numerical states returned by simulateIsothermal, NEVER made-up curves.
save(fullfile(outDir,'phase32_capacity_audit.mat'),'report','sim','histories','-v7.3');
if parser.Results.GenerateFigures
    f=figure('Visible','off','Color','w','Position',[100 100 1000 790]);
    tiledlayout(f,2,1,'Padding','compact','TileSpacing','compact');
    ax=nexttile;
    plot(ax,sim.t/60,sim.normalizedOutlet,'k-','LineWidth',2, ...
        'DisplayName','Synthetic Phase 4 (not calibrated)'); hold(ax,'on');
    colors=lines(3);
    for k=1:numel(histories)
        h=histories{k};plot(ax,h.time_min,h.outletRatio,'-', ...
            'Color',colors(k,:),'LineWidth',1.05, ...
            'DisplayName',sprintf('Measured nominal cycle %d',h.cycle));
    end
    xlim(ax,[0 80]);ylim(ax,[0 1.05]);grid(ax,'on');
    ylabel(ax,'Outlet CO_2 / nominal inlet CO_2 [-]');
    title(ax,'Breakthrough comparison: synthetic vs measured (not calibrated)');
    legend(ax,'Location','best');set(ax,'FontSize',11);
    ax=nexttile;
    plot(ax,sim.t/60,mean(sim.q,1),'k-','LineWidth',2, ...
        'DisplayName','Synthetic Phase 4 mean loading');hold(ax,'on');
    for k=1:numel(histories)
        h=histories{k};plot(ax,h.time_min,h.apparentDeltaLoading_mol_kg,'-', ...
            'Color',colors(k,:),'LineWidth',1.05, ...
            'DisplayName',sprintf('Measured cycle %d apparent uptake',h.cycle));
    end
    plot(ax,targetMinutes,feedBound,'ks--','MarkerFaceColor','w', ...
        'DisplayName','Nominal feed-based upper bounds (zero initial)');
    xlim(ax,[0 80]);grid(ax,'on');
    xlabel(ax,'Time within adsorption [min]');
    ylabel(ax,'CO_2 inventory change / sorbent mass [mol/kg]');
    title(ax,'Integrated CO_2 inventory (measured uptake is NOT q saturation)');
    legend(ax,'Location','northwest');set(ax,'FontSize',11);
    exportgraphics(f,fullfile(outDir,'phase32_capacity_comparison.png'),'Resolution',250);
    exportgraphics(f,fullfile(outDir,'phase32_capacity_comparison.pdf'),'ContentType','vector');
    close(f);
end
fprintf('  Output: %s\n',outDir);
fprintf('  CAUTION: Phase 4 is a synthetic solver check, not material calibration.\n\n');
end
