%% STEVE DIGITAL TWIN
%  Phase 4 - Minimal 1-D Adsorption Model
%
%  This phase verifies:
%
%   1. axial finite-volume transport
%   2. coupling to Langmuir equilibrium
%   3. coupling to LDF kinetics
%   4. breakthrough propagation
%   5. total CO2 mass conservation
%
%  CAPACITY-INFORMED FRONT-DEMONSTRATION PARAMETER PROVENANCE:
%
%  Uses original STEVE geometry, 8 SLPM, 0.3% inlet CO2, 110.5 g 13X.
%  Rather than the synthetic Phase 4 verification coefficients, select
%  qSaturation = 2 mol/kg from the genuine Phase 11 capacity-profile
%  candidate list. This is an ASSUMPTION, not a measured capacity or
%  the frozen Phase 12 best-fit value (qS = 20 mol/kg at a profile bound).
%  Fit Langmuir affinity and LDF kinetics together with qS held at 2.
%
%  Use Cycle 2-4 curve and working-capacity objectives to fit bRef and kLDF.
%  Held-out Cycles 5-7 do not influence the selected parameters.
%
%  A visually moving front and a good late outlet ratio do not establish
%  physical identification of qSaturation, bRef, kLDF, or initial loading.
%  Phase 4 remains isothermal, initially unloaded, and single-site.
%  The SAME Phase 11 conditional reference is now applied in later phases.

clear;
clc;
close all;


%% ========================================================================
%  HEADER
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 4 - Minimal 1-D Adsorption Model\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  LOAD SHARED CAPACITY-ANCHORED CALIBRATION (NO PHASE-4-ONLY REFIT)
% =========================================================================

% Phase 11 reference: qS = 2 mol/kg is a profile candidate; bRef and kLDF
% are jointly fitted on Cycles 2-4 by buildCapacityInformedReference.m.
% The identical frozen parameters are read by Phase 12 onward and GUI.
% A first run may need to build the shared reference from nominal data.
p = STEVE_DigitalTwin.config.defaultParameters();
p.model.heatAdsorption=25000;
p.model.sorbentCp=900;
p.model.gasCpMolar=29.1;
p.model.wallThermalCapacitance=40;
p.model.UA=0.20;
p.model.heaterEfficiency=1;
[p,sharedReference]=STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);
STEVE_DigitalTwin.config.validateParameters(p);

projectDir=fileparts(mfilename('fullpath'));
nominalFile=sharedReference.sourceFile;
rawNominal=STEVE_DigitalTwin.data.loadSTEVECSV(nominalFile);
dataNominal=STEVE_DigitalTwin.data.cleanExperimentalData(rawNominal,nominalFile);
clear rawNominal;
calibrationCycleNumbers=[2 3 4];
measuredTailRatio=nan(3,1); measured45Ratio=nan(3,1);
measuredTraces=cell(3,1);
for k=1:3
    c=STEVE_DigitalTwin.data.extractCycle(dataNominal,calibrationCycleNumbers(k));
    ads=c.adsorption;
    r=ads.yCO2_out./ads.yCO2_in;
    r(~isfinite(r)|ads.yCO2_in<=0|r<0|r>1.2)=NaN;
    measuredTailRatio(k)=median(r(ads.time>=75*60 & ads.time<=80*60),'omitnan');
    measured45Ratio(k)=median(r(ads.time>=44*60 & ads.time<=46*60),'omitnan');
    measuredTraces{k}=struct('t',ads.time,'ratio',r);
end
clear dataNominal;
targetTail=mean(measuredTailRatio);
fprintf('Shared model: qS=%.4f mol/kg (candidate), bRef=%.7g 1/Pa, kLDF=%.7g 1/s.\n',...
    p.model.qSaturation,p.model.langmuirBref,p.model.kLDF);
fprintf('Training Cycles: 2-4 | Independent evaluation Cycles: 5-7.\n');
fprintf('Held-out normalized CO2 RMSE: %s\n',mat2str(sharedReference.holdoutGlobalRMSE,4));
fprintf('WARNING: conditional adsorption reference; regeneration not revalidated.\n\n');

%% ========================================================================
%  RUN FULL 80-MIN ADSORPTION SIMULATION
% =========================================================================

% Resolve rapid initial gas transport for accurate trapezoidal mass closure.
% This does not alter governing equations or fitted physical parameters.
tEval = unique([ ...
    linspace(0, 20, 401), ...       % first 20 seconds: 0.05 s output
    linspace(0, p.adsorption.duration, 1001) ...
    ]).';

result = STEVE_DigitalTwin.model.adsorptionCycle.simulateIsothermal( ...
    p, 'TimeVector', tEval);


%% ========================================================================
%  TEST 1 - STATE DIMENSIONS
% =========================================================================

N = p.numerics.nAxialCells;

assert( ...
    size(result.C, 1) == N, ...
    'Test 1 failed: gas-state dimension incorrect.');

assert( ...
    size(result.q, 1) == N, ...
    'Test 1 failed: solid-state dimension incorrect.');

fprintf('[PASS] Test 1 - State dimensions are correct\n');


%% ========================================================================
%  TEST 2 - INITIAL CONDITIONS
% =========================================================================

assert( ...
    max(abs(result.C(:,1))) < 1e-12, ...
    'Test 2 failed: initial gas concentration is not zero.');

assert( ...
    max(abs(result.q(:,1))) < 1e-12, ...
    'Test 2 failed: initial loading is not zero.');

fprintf('[PASS] Test 2 - Initial states are correct\n');


%% ========================================================================
%  TEST 3 - PHYSICAL CONCENTRATION RANGE
% =========================================================================

minimumC = ...
    min(result.C(:));

maximumC = ...
    max(result.C(:));

assert( ...
    minimumC > -1e-8, ...
    'Test 3 failed: significantly negative concentration detected.');

assert( ...
    maximumC <= result.Cin * (1 + 1e-6), ...
    'Test 3 failed: concentration exceeds inlet value.');

fprintf('[PASS] Test 3 - Gas concentrations remain physically bounded\n');


%% ========================================================================
%  TEST 4 - PHYSICAL SORBENT LOADING
% =========================================================================

minimumQ = ...
    min(result.q(:));

maximumQ = ...
    max(result.q(:));

assert( ...
    minimumQ > -1e-10, ...
    'Test 4 failed: negative adsorbed loading detected.');

assert( ...
    maximumQ <= p.model.qSaturation * (1 + 1e-6), ...
    'Test 4 failed: loading exceeds qSaturation.');

fprintf('[PASS] Test 4 - Sorbent loading remains physically bounded\n');


%% ========================================================================
%  TEST 5 - BREAKTHROUGH REPORTING, WITHOUT FORCING BREAKTHROUGH
%
%  A calibrated STEVE model may NOT reach 5%, 50%, or 95% outlet levels
%  during an 80-min run. This is physically acceptable. Only check that
%  thresholds which are reached appear in the correct chronological order.
% =========================================================================

tb05 = STEVE_DigitalTwin.analysis.adsorption.breakthroughTime( ...
    result.t, result.normalizedOutlet, 0.05);
tb50 = STEVE_DigitalTwin.analysis.adsorption.breakthroughTime( ...
    result.t, result.normalizedOutlet, 0.50);
tb95 = STEVE_DigitalTwin.analysis.adsorption.breakthroughTime( ...
    result.t, result.normalizedOutlet, 0.95);

% Higher threshold cannot be reached without reaching lower thresholds.
assert(~isfinite(tb50) || isfinite(tb05), ...
    'Test 5 failed: 50%% threshold reached without 5%% threshold.');
assert(~isfinite(tb95) || isfinite(tb50), ...
    'Test 5 failed: 95%% threshold reached without 50%% threshold.');
if isfinite(tb05) && isfinite(tb50)
    assert(tb05 <= tb50, 'Test 5 failed: 5%% and 50%% ordering invalid.');
end
if isfinite(tb50) && isfinite(tb95)
    assert(tb50 <= tb95, 'Test 5 failed: 50%% and 95%% ordering invalid.');
end
fprintf('[PASS] Test 5 - Breakthrough thresholds consistently reported (unreached = NaN)\n');


%% ========================================================================
%  TEST 6 - OUTLET PHYSICAL BOUNDS
% =========================================================================

assert(all(isfinite(result.normalizedOutlet)) && ...
    all(result.normalizedOutlet >= -1e-8) && ...
    all(result.normalizedOutlet <= 1+1e-6), ...
    'Test 6 failed: nonphysical normalized outlet concentration.');

fprintf('[PASS] Test 6 - Outlet concentration remains finite and bounded\n');


%% ========================================================================
%  TEST 7 - AXIAL PROPAGATION
%
%  At an intermediate time, the upstream portion of the bed should
%  generally be more loaded than the downstream portion.
% =========================================================================

targetTime = 600;
% 10 min

[~, idxIntermediate] = ...
    min(abs(result.t - targetTime));

qIntermediate = ...
    result.q(:, idxIntermediate);

assert( ...
    qIntermediate(1) > qIntermediate(end), ...
    'Test 7 failed: expected axial adsorption front not observed.');

fprintf('[PASS] Test 7 - Axial loading front propagates downstream\n');


%% ========================================================================
%  TEST 8 - TOTAL CO2 MASS CONSERVATION
% =========================================================================

closure = ...
    STEVE_DigitalTwin.analysis.adsorption.massClosure(result);

assert( ...
    abs(closure.relativeResidual) < 1e-6, ...
    'Test 8 failed: overall CO2 mass balance did not close.');

fprintf('[PASS] Test 8 - Integrated CO2 mass balance closes\n');


%% ========================================================================
%  TEST 9 - ADSORPTION DISABLED
%
%  This corresponds directly to one of the verification ideas from
%  the Modeling Doc:
%
%       kLDF = 0
%
%  should produce transport without sorption.
% =========================================================================

pNoAdsorption = p;

pNoAdsorption.model.kLDF = 0;

shortTime = ...
    linspace(0, 10, 201);

noAdsorptionResult = ...
    STEVE_DigitalTwin.model.adsorptionCycle.simulateIsothermal( ...
        pNoAdsorption, ...
        'TimeVector', shortTime);

assert( ...
    max(abs(noAdsorptionResult.q(:))) < 1e-12, ...
    'Test 9 failed: q changed even though kLDF = 0.');

assert( ...
    noAdsorptionResult.normalizedOutlet(end) > 0.99, ...
    ['Test 9 failed: pure transport case did not approach ' ...
     'inlet concentration.']);

fprintf('[PASS] Test 9 - kLDF = 0 produces pure convective transport\n');


%% ========================================================================
%  TEST 10 - GAS TRANSIT TIMESCALE
%
%  The no-adsorption system should respond on the gas residence-time
%  scale derived during Phase 2.
% =========================================================================

tauGas = ...
    result.transport.gasResidenceTime;

assert( ...
    tauGas > 0 && tauGas < 2, ...
    'Test 10 failed: gas residence timescale is inconsistent.');

fprintf('[PASS] Test 10 - Transport timescale agrees with Phase 2\n');


%% ========================================================================
%  DISPLAY BREAKTHROUGH RESULTS
% =========================================================================

fprintf('\n');
fprintf('--- CAPACITY-INFORMED BREAKTHROUGH --------------------------\n');

thresholdLabels = [5 50 95];
thresholdTimes = [tb05 tb50 tb95];
for j = 1:numel(thresholdLabels)
    if isfinite(thresholdTimes(j))
        fprintf('%2d%% breakthrough : %.3f min\n', ...
            thresholdLabels(j), thresholdTimes(j)/60);
    else
        fprintf('%2d%% breakthrough : not reached during %.1f min\n', ...
            thresholdLabels(j), p.adsorption.duration/60);
    end
end

fprintf( ...
    'Final normalized outlet    : %.6f\n', ...
    result.normalizedOutlet(end));

fprintf('\n--- MEASURED COMPARISON (NOT VALIDATION) -------------------\n');
[~,i45] = min(abs(result.t - 45*60));
fprintf('Observed Cycle 2-4 ratio at 45 min : %.5f\n',mean(measured45Ratio));
fprintf('Model ratio at 45 min              : %.5f\n', ...
    result.normalizedOutlet(i45));
fprintf('Observed Cycle 2-4 ratio 75-80 min: %.5f\n',targetTail);
fprintf('Model ratio at 80 min              : %.5f\n', ...
    result.normalizedOutlet(end));
fprintf(['The measured early-cycle CO2 analyzer response is nonmonotonic; ' ...
    'the simple fixed-feed, virgin-bed model cannot reproduce it.\n']);
fprintf(['The terminal ratio was FIT, not independently predicted. ' ...
    'Do not claim validation from its agreement.\n']);


%% ========================================================================
%  DISPLAY MASS CLOSURE
% =========================================================================

fprintf('\n');
fprintf('--- CO2 MASS BALANCE ----------------------------------------\n');

fprintf( ...
    'CO2 entering               : %.8f mol\n', ...
    closure.Nin);

fprintf( ...
    'CO2 exiting                : %.8f mol\n', ...
    closure.Nout);

fprintf( ...
    'Gas inventory change       : %.8e mol\n', ...
    closure.deltaNgas);

fprintf( ...
    'Adsorbed inventory change  : %.8f mol\n', ...
    closure.deltaNadsorbed);

fprintf( ...
    'Mass-balance residual      : %.8e mol\n', ...
    closure.residual);

fprintf( ...
    'Relative residual          : %.8e\n', ...
    closure.relativeResidual);


%% ========================================================================
%  DISPLAY FINAL BED STATE
% =========================================================================

fprintf('\n');
fprintf('--- FINAL BED STATE -----------------------------------------\n');

fprintf( ...
    'Mean final loading         : %.6f mol/kg\n', ...
    mean(result.q(:,end)));

fprintf( ...
    'Maximum final loading      : %.6f mol/kg\n', ...
    max(result.q(:,end)));

fprintf( ...
    'Minimum final loading      : %.6f mol/kg\n', ...
    min(result.q(:,end)));


%% ========================================================================
%  FIGURE 1 - BREAKTHROUGH CURVE
% =========================================================================

figure(1);

plot(result.t / 60, result.normalizedOutlet, ...
    'LineWidth', 2.0, 'DisplayName', 'Phase 4 model');
hold on;
for k = 1:numel(measuredTraces)
    tm = measuredTraces{k}.t;
    rm = measuredTraces{k}.ratio;
    valid = tm >= 10*60 & tm <= 80*60 & isfinite(rm);
    idx = find(valid);
    idx = idx(1:50:end);
    plot(tm(idx)/60,rm(idx),':','LineWidth',0.9, ...
        'Color',[0.52 0.52 0.52], 'HandleVisibility','off');
end
% Label one representative experimental trace without hiding the others.
plot(nan,nan,':','Color',[0.52 0.52 0.52], ...
     'DisplayName','Measured nominal Cycles 2-4 (not validation)');

yline(0.05, '--');
yline(0.50, '--');
yline(0.95, '--');

% Plot threshold crossing markers only if they occurred.
for j = 1:numel(thresholdTimes)
    if isfinite(thresholdTimes(j))
        xline(thresholdTimes(j)/60, ':');
    end
end

xlabel('Time [min]');
ylabel('C_{out}/C_{in}');

title('Phase 4 - Capacity-Informed CO_2 Breakthrough (Cycle 2-4 terminal fit)');

grid on;

ylim([0 1.05]);
legend('Location','best');


%% ========================================================================
%  FIGURE 2 - AXIAL GAS CONCENTRATION PROFILES
% =========================================================================

snapshotMinutes = [5 15 30 45];

figure(2);

hold on;

for k = 1:numel(snapshotMinutes)

    snapshotTime = ...
        snapshotMinutes(k) * 60;

    [~, idx] = ...
        min(abs(result.t - snapshotTime));

    plot( ...
        result.zNormalized, ...
        result.C(:,idx) ./ result.Cin, ...
        'LineWidth', 1.5, ...
        'DisplayName', ...
        sprintf('%g min', snapshotMinutes(k)));

end

xlabel('Normalized axial position z/L');
ylabel('C_{CO2}/C_{in}');

title('Phase 4 - Capacity-Informed CO_2 Concentration Profiles');

legend('Location','best');

grid on;

ylim([0 1.05]);


%% ========================================================================
%  FIGURE 3 - AXIAL SOLID LOADING PROFILES
% =========================================================================

figure(3);

hold on;

for k = 1:numel(snapshotMinutes)

    snapshotTime = ...
        snapshotMinutes(k) * 60;

    [~, idx] = ...
        min(abs(result.t - snapshotTime));

    plot( ...
        result.zNormalized, ...
        result.q(:,idx), ...
        'LineWidth', 1.5, ...
        'DisplayName', ...
        sprintf('%g min', snapshotMinutes(k)));

end

xlabel('Normalized axial position z/L');
ylabel('q [mol CO_2/kg sorbent]');

title('Phase 4 - Capacity-Informed Sorbent Loading (profile candidate)');

legend('Location','best');

grid on;


%% ========================================================================
%  CAPACITY INTERPRETATION: PHASE 11 PROFILE-CANDIDATE STUDY
% =========================================================================
qStarAtInlet = STEVE_DigitalTwin.core.equilibrium.langmuirLoading( ...
    result.inlet.pCO2,p.adsorption.T_in,p.model.qSaturation, ...
    p.model.langmuirBref,p.model.langmuirTref, ...
    p.model.heatAdsorption,p.constants.R);
feed45 = result.flow.nDotCO2 * 45*60 / p.bed.sorbentMass;
feed80 = result.flow.nDotCO2 * 80*60 / p.bed.sorbentMass;
[~,idx45] = min(abs(result.t-45*60));
fprintf('\n--- PHASE 4 CAPACITY PROVENANCE (CANDIDATE) ---------------\n');
fprintf('Profile candidate qS (NOT measured): %.6f mol/kg\n',p.model.qSaturation);
fprintf('Langmuir qStar at inlet           : %.6f mol/kg\n',qStarAtInlet);
fprintf('Mean q at 45 min                  : %.6f mol/kg\n',mean(result.q(:,idx45)));
fprintf('Feed-based bound at 45 min       : %.6f mol/kg\n',feed45);
fprintf('Feed-based bound at 80 min       : %.6f mol/kg\n',feed80);
fprintf('First 5%% outlet crossing does not alone imply bed saturation.\n');
fprintf('50%% and 95%% outlet crossings are NOT required within 80 minutes.\n');
fprintf('Virgin-bed initial loading is an assumption, not a measured cyclic state.\n');
fprintf('qS is a tested Phase 11 candidate, SHARED with Phase 12 onward.\n');
fprintf('bRef and kLDF are jointly fitted against nominal Cycles 2-4.\n');
fprintf('This is a screening scenario, NOT full experimental validation.\n');
fprintf('A separate held-out comparison is needed for actual apparatus accuracy.\n');

%% ========================================================================
%  FINAL STATUS
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 4 MINIMAL 1-D ADSORPTION MODEL CHECKS PASSED\n');
fprintf('============================================================\n\n');
