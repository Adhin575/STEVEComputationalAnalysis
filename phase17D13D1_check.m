function report = phase17D13D1_check()
%PHASE17D13D1_CHECK STEVE coupled-physics limiting case and cycle inventory audit.
% Synthetic verification ONLY; never use these values for experimental claims.
% Requires installed Phase 17D-13A/B/C source files. No production edits.
% Tests: weak Ergun resistance, transport limit, 10/20/40 grids, and
% accounting for missing gas-state handoff in the reduced-order cycle.
%
fprintf('\nSTEVE 17D-13D.1 | Limiting cases and cycle inventory audit\n');
report = struct();
report.provenance = 'SYNTHETIC verification-only; no calibrated properties';
report.findings = {};
p = STEVE_DigitalTwin.verification.verificationParameters();
p.adsorption.duration = 180;
p.model.axialDispersion = 1e-5;         % synthetic m^2/s
p.model.adsorptionTemperatureKineticsEnabled = true;
p.model.kLDFTref = p.adsorption.T_in;
p.model.kLDFActivationEnergy = 2e4; % synthetic J/mol
p.model.pressureCouplingEnabled = true;
t = linspace(0,180,181);
arg = {'TimeVector',t};

% Three-grid quantitative trend, not a formal observed order-of-accuracy.
nGrid = [10 20 40];
curves = zeros(numel(t),numel(nGrid));
pressures = zeros(numel(nGrid),2);
for j = 1:numel(nGrid)
    pj = p; pj.numerics.nAxialCells = nGrid(j);
    rj = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(pj,arg{:});
    assert(all(isfinite(rj.normalizedOutlet(:))), 'Nonfinite breakthrough');
    assert(all(isfinite(rj.pressureDrop_Pa(:))), 'Nonfinite pressure drop');
    curves(:,j) = interp1(rj.t(:),rj.normalizedOutlet(:),t(:),'linear');
    pressures(j,:) = [min(rj.pressureDrop_Pa(:)),max(rj.pressureDrop_Pa(:))];
end
err10_20 = sqrt(mean((curves(:,1)-curves(:,2)).^2));
err20_40 = sqrt(mean((curves(:,2)-curves(:,3)).^2));
ratio = err10_20/max(err20_40,eps);
report.grid = struct('cells',nGrid,'rms10to20',err10_20, ...
    'rms20to40',err20_40,'differenceRatio',ratio, ...
    'pressureDropRange_Pa',pressures);
fprintf('GRID | RMS 10/20 %.8g | RMS 20/40 %.8g | ratio %.5g\n', ...
    err10_20,err20_40,ratio);
if err20_40 >= err10_20
    report.findings{end+1} = 'WARN: successive breakthrough differences are not decreasing';
else
    report.findings{end+1} = 'INFO: successive grid differences decrease; convergence order not established';
end

% Independent Ergun weakening while holding all other physics fixed.
% A large pellet diameter drives the Ergun viscous and inertial loss down.
% This tests pressure -> inlet pressure; it does NOT assume agreement with
% a separate legacy volumetric-flow discretization.
pWeak = p;
pWeak.model.pelletDiameter = 100*p.model.pelletDiameter;
weak = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(pWeak,arg{:});
nominal = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p,arg{:});
assert(max(weak.pressureDrop_Pa(:)) < max(nominal.pressureDrop_Pa(:)), ...
    'Pressure drop failed to decrease under weaker Ergun resistance');
assert(all(weak.pressureFace_Pa(:)>0),'Invalid weak-resistance pressure');
report.resistance = struct('nominalMaxDrop_Pa',max(nominal.pressureDrop_Pa(:)), ...
    'weakMaxDrop_Pa',max(weak.pressureDrop_Pa(:)));
fprintf('ERGUN | nominal max %.9g Pa | weak max %.9g Pa\n', ...
    report.resistance.nominalMaxDrop_Pa,report.resistance.weakMaxDrop_Pa);

% Compare transport formulations with identical dispersion and kinetics.
% Difference in the weak-resistance case is reported, not silently
% treated as a defective pressure solver or an achieved zero-loss limit.
pLegacy = p;
pLegacy.model.pressureCouplingEnabled = false;
legacy = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(pLegacy,arg{:});
legacyCurve = interp1(legacy.t(:),legacy.normalizedOutlet(:),t(:));
weakCurve = interp1(weak.t(:),weak.normalizedOutlet(:),t(:));
nomCurve = interp1(nominal.t(:),nominal.normalizedOutlet(:),t(:));
report.transport = struct('weakVsLegacyRMS',sqrt(mean((weakCurve-legacyCurve).^2)), ...
    'nominalVsLegacyRMS',sqrt(mean((nomCurve-legacyCurve).^2)));
fprintf('TRANSPORT | weak-Ergun vs legacy RMS %.9g; nominal vs legacy RMS %.9g\n', ...
    report.transport.weakVsLegacyRMS,report.transport.nominalVsLegacyRMS);
report.findings{end+1} = ['LIMITATION: zero-Ergun-resistance pressure limit and ' ...
    'legacy breakthrough equivalence are different requirements, because ' ...
    'the coupled and legacy models use different gas-advection assumptions'];

% Short cycle; document exactly what the reduced-order transition discards.
state = STEVE_DigitalTwin.model.cycleManager.initializeCycleState(p);
cycle = STEVE_DigitalTwin.model.cycleManager.runSingleCycle(p,state, ...
    'AdsorptionTimeVector',linspace(0,60,61), ...
    'DesorptionTimeVector',linspace(0,60,61));
Cend = cycle.adsorption.C(:,end);
Cnext = cycle.nextState.C(:);
voidVolume = cycle.adsorption.geometry.cellGasVoidVolume;
if ~isscalar(voidVolume)
    assert(numel(voidVolume)==numel(Cend),'Unexpected gas void volumes');
    gasBefore = sum(voidVolume(:).*Cend(:));
    gasAfterReset = sum(voidVolume(:).*Cnext(:));
else
    gasBefore = voidVolume*sum(Cend);
    gasAfterReset = voidVolume*sum(Cnext);
end
assert(isfinite(gasBefore) && gasBefore>=-1e-12, 'Invalid adsorption-end inventory');
assert(isfinite(gasAfterReset) && gasAfterReset>=-1e-12, 'Invalid next gas inventory');
assert(numel(cycle.nextState.q)==numel(Cend),'Loading grid mismatch');
assert(numel(cycle.nextState.T)==numel(Cend),'Temperature grid mismatch');
report.cycle = struct('adsorptionEndGasCO2_mol',gasBefore, ...
    'nextAdsorptionInitialGasCO2_mol',gasAfterReset, ...
    'differenceAcrossUnmodeledDesorptionAndReset_mol',gasBefore-gasAfterReset, ...
    'nextGasResetToZero',all(Cnext==0), ...
    'nextSolidStatesFinite',all(isfinite(cycle.nextState.q)) && ...
    all(isfinite(cycle.nextState.T)));
fprintf('CYCLE | gas CO2 at adsorption end %.9g mol; next cycle %.9g mol\n', ...
    gasBefore,gasAfterReset);
report.findings{end+1} = ['LIMITATION: the reported gas-inventory difference crosses ' ...
    'unmodeled desorption gas transport. It is NOT a measured purge amount ' ...
    'or a full-cycle conservation residual. The gas fate is unaccounted for.'];

% Human-readable report saved where invoked, not into any GUI cache.
report.overall = 'PASS: probes executed; LIMITATIONS: transport equivalence and gas handoff unresolved';
out = fullfile(pwd,'phase17D13D1_report.txt');
fid = fopen(out,'w');
if fid>=0
    cleaner = onCleanup(@() fclose(fid));
    fprintf(fid,'STEVE 17D-13D.1 | SYNTHETIC VERIFICATION\n');
    fprintf(fid,'10/20 RMS %.12g | 20/40 RMS %.12g | ratio %.12g\n',err10_20,err20_40,ratio);
    fprintf(fid,'Nominal Ergun max drop Pa %.12g | weak %.12g\n', ...
        report.resistance.nominalMaxDrop_Pa,report.resistance.weakMaxDrop_Pa);
    fprintf(fid,'Weak vs legacy breakthrough RMS %.12g\n',report.transport.weakVsLegacyRMS);
    fprintf(fid,'Adsorption-end gas mol %.12g | next-cycle gas mol %.12g\n',gasBefore,gasAfterReset);
    for j=1:numel(report.findings),fprintf(fid,'%s\n',report.findings{j});end
    clear cleaner
end
fprintf('13D.1 PROBES COMPLETE; full cycle conservation remains UNVERIFIED.\n');
fprintf('Report: %s\n',out);
end
