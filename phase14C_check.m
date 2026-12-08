%% STEVE DIGITAL TWIN
% PHASE 14C - PHYSICS-BASED VACUUM-DEGRADATION COMPARISON
%
% This full-project replacement DOES NOT require anomalous experimental
% data. Neither bundled CSV is a verified experimental vacuum-fault test.
% Phase 14C therefore compares nominal and reduced-pumping simulations
% using identical initial states and the same physical equations.
%
% IMPORTANT SCIENTIFIC LIMITS
%  - Results are MODEL-PREDICTED fault responses, not experimental fault
%    validation, measured fault severity, or a validated classifier.
%  - Parameters below are the historical conditional Phase 11/13 reference;
%    do not interpret them as independently measured material constants.
%  - A different fault mechanism or measured anomalous dataset would
%    require separate validation and an explicitly documented experiment.
%  - Dynamic-cyclic gas-transition conservation is reported rather than
%    assumed to pass.
%
% Uses the existing Phase 14+ support module:
%    STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault
% No CSV prompts. No files saved. No later phase-check scripts added.

clear;
clc;
close all;

fprintf('\n============================================================\n');
fprintf(' STEVE DIGITAL TWIN - PHASE 14C\n');
fprintf(' Physics-Based Simulated Vacuum Degradation\n');
fprintf(' NO experimental anomalous-CSV dataset is required\n');
fprintf('============================================================\n\n');

%% Conditional reference parameters (consistent with Phases 14A/14B)
p = STEVE_DigitalTwin.config.standaloneReferenceParameters('cyclic');
% Same conditional coefficients as the GUI cyclic source; not re-fitted.

%% Designed simulation scenario
nCycles = 3;
faultOnsetCycle = 2;
alphaVacuum = 0.75;  % 25% loss of effective pumping speed (hypothesis)

fprintf('MODEL-ONLY STUDY; experimentalFaultMeasurementsAvailable = false\n');
fprintf('Nominal S_eff   : %.9g m^3/s\n',p.model.nominalPumpSpeed);
fprintf('Fault S_eff     : %.9g m^3/s (alpha_v=%.2f)\n', ...
    alphaVacuum*p.model.nominalPumpSpeed,alphaVacuum);
fprintf('Fault begins    : cycle %d of %d\n\n',faultOnsetCycle,nCycles);

% A limited output grid does not relax the adaptive ODE solver tolerances.
% Use 80-minute adsorption and 80-minute regeneration in every cycle.
study = STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
    p,nCycles,alphaVacuum,faultOnsetCycle, ...
    'AdsorptionTimeVector',linspace(0,p.adsorption.duration,161), ...
    'DesorptionTimeVector',linspace(0,p.desorption.duration,161));

assert(~study.experimentalFaultMeasurementsAvailable, ...
    'Phase 14C must not label simulated faults as measured faults.');
assert(numel(study.summary)==nCycles, ...
    'Fault study did not return the expected number of cycles.');

%% Quantitative diagnostic table
fprintf('CYCLE  ALPHA  FINAL P NOM [mmHg]  FINAL P FAULT [mmHg]');
fprintf('  qRES NOM [mol/kg]  qRES FAULT [mol/kg]\n');
for k = 1:nCycles
    m = study.summary(k);
    fprintf('%5d  %5.2f  %18.4f  %20.4f  %17.6g  %19.6g\n', ...
        k,m.alpha, ...
        m.nominalFinalPressure_Pa/p.constants.mmHg_to_Pa, ...
        m.faultFinalPressure_Pa/p.constants.mmHg_to_Pa, ...
        m.nominalResidualLoading_mol_kg, ...
        m.faultResidualLoading_mol_kg);
end

if study.provenance.fullCycleGasMassClosureVerified
    fprintf('\nFull-cycle gas inventory closure: reported PASS.\n');
else
    fprintf('\nFull-cycle gas inventory closure: NOT VERIFIED.\n');
end
fprintf('Experimental fault validation: NOT PERFORMED (no fault measurements).\n');

%% Figure 1: identical-cycle model pressure responses
k = faultOnsetCycle;
nom = study.nominal.cycles{k}.desorption;
flt = study.degraded.cycles{k}.desorption;
figure('Name','Phase 14C - Simulated vacuum pressure comparison','Color','w');
semilogy(nom.t/60, nom.pressure_Pa/p.constants.mmHg_to_Pa, ...
    'LineWidth',1.8); hold on;
semilogy(flt.t/60, flt.pressure_Pa/p.constants.mmHg_to_Pa, ...
    '--','LineWidth',1.8);
grid on;
xlabel('Regeneration time [min]');
ylabel('Total gas pressure [mmHg]');
title(sprintf('Physics-only nominal vs degraded vacuum; Cycle %d',k));
legend('Nominal model (\alpha_v = 1)', ...
    sprintf('Simulated fault (\alpha_v = %.2f)',alphaVacuum), ...
    'Location','best');
hold off;

%% Figure 2: model-predicted propagation into cycle metrics
cycles = (1:nCycles).';
qNom = arrayfun(@(x)x.nominalResidualLoading_mol_kg,study.summary);
qFault = arrayfun(@(x)x.faultResidualLoading_mol_kg,study.summary);
wcNom = arrayfun(@(x)x.nominalWorkingCapacity_mol_kg,study.summary);
wcFault = arrayfun(@(x)x.faultWorkingCapacity_mol_kg,study.summary);
figure('Name','Phase 14C - Simulated cyclic impact','Color','w');
subplot(2,1,1);
plot(cycles,qNom,'-o','LineWidth',1.6); hold on;
plot(cycles,qFault,'--s','LineWidth',1.6); hold off;
ylabel('Post-regeneration loading [mol/kg]');
title('Model-predicted state carryover');
legend('Nominal model','Simulated vacuum fault','Location','best');
grid on;
subplot(2,1,2);
plot(cycles,wcNom,'-o','LineWidth',1.6); hold on;
plot(cycles,wcFault,'--s','LineWidth',1.6); hold off;
xlabel('Cycle number');
ylabel('Adsorption working capacity [mol/kg]');
legend('Nominal model','Simulated vacuum fault','Location','best');
grid on;

fprintf('\nPhase 14C comparison complete (simulation only).\n');
