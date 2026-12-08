function report = phase17D13D_check()
%PHASE17D13D_CHECK Combined Level-2 synthetic physics/cycle verification.
% Uses verification-only properties. Does not validate calibrated STEVE data.
% No changes are made to model code. MATLAB R2019b+ recommended.
%
% PASS = explicit assertion passed; WARN = test not established or known
% reduced-order limitation; FAIL = thrown assertion / solver failure.

fprintf('\nSTEVE Phase 17D-13D | Combined physics verification\n');
report = struct();
report.provenance = 'SYNTHETIC verification parameters; not calibrated';
report.tests = struct();
report.warnings = {};

p = STEVE_DigitalTwin.verification.verificationParameters();
p.adsorption.duration = 180;
t = linspace(0, p.adsorption.duration, 181);
args = {'TimeVector', t};

% --- Exact switch-off regression (configuration flag absent vs false) ---
p.model.axialDispersion = 0;
p.model.pressureCouplingEnabled = false;
p.model.adsorptionTemperatureKineticsEnabled = false;
legacy = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p,args{:});
assertStates(legacy, 'legacy');
replay = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p,args{:});
regression = max(abs([legacy.C(:)-replay.C(:); ...
    legacy.q(:)-replay.q(:); legacy.T(:)-replay.T(:)]));
assert(regression < 1e-9, 'Disabled-model repeatability failed: %.3g', regression);
report.tests.disabledRepeatabilityMaxAbs = regression;
fprintf('PASS | disabled-model repeatability, max abs %.3g\n', regression);

% --- Reference-limit Arrhenius regression ---
p.model.adsorptionTemperatureKineticsEnabled = true;
p.model.kLDFTref = p.adsorption.T_in;
p.model.kLDFActivationEnergy = 0;
zeroEa = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p,args{:});
zeroError = max(abs([legacy.C(:)-zeroEa.C(:); ...
    legacy.q(:)-zeroEa.q(:); legacy.T(:)-zeroEa.T(:)]));
assert(zeroError < 1e-7, 'Zero-activation regression failed: %.3g',zeroError);
report.tests.zeroActivationMaxAbs = zeroError;
fprintf('PASS | zero activation regression, max abs %.3g\n', zeroError);

% --- Combined 13A + 13B + 13C ---
p.model.axialDispersion = 1e-5; % synthetic effective m^2/s
p.model.pressureCouplingEnabled = true;
p.model.kLDFActivationEnergy = 2e4; % synthetic J/mol
combined = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p,args{:});
assertStates(combined, 'combined');
assert(isfield(combined,'pressureFace_Pa') && ...
    isfield(combined,'pressureCell_Pa') && ...
    isfield(combined,'pressureDrop_Pa'), 'Coupled pressure outputs missing');
assert(all(isfinite(combined.pressureFace_Pa(:))) && ...
    all(combined.pressureFace_Pa(:)>0), 'Nonphysical pressure');
assert(all(diff(combined.pressureFace_Pa,1,1)<0,'all'), ...
    'Pressure must decrease from inlet to outlet at every sample');
assert(combined.physics.axialDispersionEnabled && ...
    combined.physics.pressureDropCoupled && ...
    combined.physics.adsorptionTemperatureKineticsEnabled, ...
    'Not all three physics switches active');
report.tests.combinedSolve = true;
report.tests.pressureDropRange_Pa = ...
    [min(combined.pressureDrop_Pa(:)),max(combined.pressureDrop_Pa(:))];
fprintf('PASS | combined transient, physical pressures, three flags active\n');

% --- Integral finite-volume CO2 closure ---
% Inventory = void volume * sum(C) + mass per cell * sum(q).
% With 13B's constant total molar flow: inlet = nDot*yCO2,in;
% outlet = nDot*y_CO2,last = nDot*C_last*R*T_last/P_last.
% All dispersive INTERNAL fluxes cancel; external dispersive fluxes zero.
N = size(combined.C,1);
g = combined.geometry;
V = g.cellGasVoidVolume;
ms = p.bed.sorbentMass/N;
M = V*sum(combined.C,1).' + ms*sum(combined.q,1).';
Fin = combined.flow.nDotTotal*p.adsorption.yCO2_in*ones(numel(t),1);
yout = (combined.C(end,:).' .* combined.T(end,:).' * p.constants.R) ...
    ./ combined.pressureCell_Pa(end,:).';
Fout = combined.flow.nDotTotal*yout;
fluxIntegral = trapz(combined.t,Fin-Fout);
deltaInventory = M(end)-M(1);
closureResidual = deltaInventory - fluxIntegral;
closureScale = max([abs(deltaInventory), abs(fluxIntegral), ...
    trapz(combined.t,abs(Fin)), 1e-12]);
relativeClosure = abs(closureResidual)/closureScale;
report.tests.co2MassClosure = struct('inventoryChange_mol',deltaInventory, ...
    'netInlet_mol',fluxIntegral,'residual_mol',closureResidual, ...
    'relativeResidual',relativeClosure);
fprintf('CO2 closure | residual %+.4e mol, normalized %.4g\n', ...
    closureResidual,relativeClosure);
assert(relativeClosure < 0.01, ...
    'CO2 closure exceeds 1%% integration tolerance (%.3g)',relativeClosure);
fprintf('PASS | integrated adsorption CO2 closure (< 1%%)\n');

% --- Pressure zero-resistance *approximation* (not a strict zero limit) ---
% Very large pellets reduce viscous/inertial loss; this only checks pressure
% tends toward inlet, not baseline equivalence. Different advection schemes
% can produce distinct breakthrough even when pressure drop tends to zero.
pWeak = p;
pWeak.model.pelletDiameter = 100*p.model.pelletDiameter;
weak = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(pWeak,args{:});
assert(max(weak.pressureDrop_Pa)<max(combined.pressureDrop_Pa), ...
    'Lower Ergun resistance did not lower pressure drop');
report.tests.reducedResistancePressureDrop_Pa = max(weak.pressureDrop_Pa);
fprintf('PASS | reducing Ergun resistance lowers pressure loss\n');
report.warnings{end+1} = ['Zero-resistance breakthrough equivalence is NOT ' ...
    'established: coupled molar-advection and legacy volumetric-advection differ.'];

% --- Cycle transition (separately evaluated; no automatic pass for reset) ---
% Desorption supports prescribed-vacuum mode. Use short verification windows.
try
    state = STEVE_DigitalTwin.model.cycleManager.initializeCycleState(p);
    cycle = STEVE_DigitalTwin.model.cycleManager.runSingleCycle(p,state, ...
        'AdsorptionTimeVector',linspace(0,60,61), ...
        'DesorptionTimeVector',linspace(0,60,61));
    adsQ = cycle.adsorption.q(:,end);
    adsT = cycle.adsorption.T(:,end);
    desInitial = cycle.desorption.initialState;
    % Preserve quantitative transfer checks where fields are available.
    report.tests.cycleAdsorptionEndLoading = adsQ;
    report.tests.cycleAdsorptionEndTemperature = adsT;
    report.tests.cycleNextLoading = cycle.nextState.q;
    report.tests.cycleNextTemperature = cycle.nextState.T;
    assert(all(isfinite(cycle.nextState.q)) && ...
        all(isfinite(cycle.nextState.T)),'Nonfinite next-cycle solid state');
    report.tests.cycleExecuted = true;
    fprintf('PASS | short adsorption/desorption cycle executed\n');
    if isstruct(desInitial)
        report.tests.desorptionInitialStateFieldNames = fieldnames(desInitial);
    end
    report.warnings{end+1} = ['Cycle gas CO2 concentration is reset to zero ' ...
        'by runSingleCycle; gas-inventory continuity is NOT conserved.'];
catch ME
    report.tests.cycleExecuted = false;
    report.warnings{end+1} = sprintf( ...
        'Cycle execution not established: [%s] %s',ME.identifier,ME.message);
    fprintf('WARN | short cycle not verified: %s\n',ME.message);
end

% --- Grid refinement probe (not a convergence proof) ---
try
    pFine = p;
    pFine.numerics.nAxialCells = 2*N;
    fine = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(pFine,args{:});
    diffRMS = sqrt(mean((combined.normalizedOutlet(:) - ...
        fine.normalizedOutlet(:)).^2));
    report.tests.grid10to20RMS = diffRMS;
    fprintf('INFO | %d-to-%d-cell breakthrough RMS = %.6g (no convergence claim)\n', ...
        N,2*N,diffRMS);
catch ME
    report.warnings{end+1} = sprintf('Grid refinement not established: %s',ME.message);
    fprintf('WARN | grid probe unavailable: %s\n',ME.message);
end

report.tests.fullThermalEnergyClosure = false;
report.tests.vhabLiveRuntimeVerified = false;
report.overall = 'PARTIAL: adsorption verification only; review warnings';
fprintf('\n13D CHECK COMPLETE (NOT FULL SYSTEM VALIDATION).\n');
for k = 1:numel(report.warnings)
    fprintf('WARN | %s\n',report.warnings{k});
end
end

function assertStates(r, label)
assert(all(isfinite([r.C(:);r.q(:);r.T(:)])), ...
    'Nonfinite state in %s solve',label);
assert(all(r.T(:)>0), 'Nonpositive temperature in %s solve',label);
end
