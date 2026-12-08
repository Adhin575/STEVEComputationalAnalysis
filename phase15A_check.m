%% STEVE DIGITAL TWIN - PHASE 15A
% SIMULATED MULTI-CYCLE VACUUM-DEGRADATION CONSEQUENCES
% No experimental fault data are available. No fault CSV is requested.
% This is predictive fault propagation, NOT held-out fault validation.
% Common initial state, heater, flow, sorbent and cycle durations.
clear; clc; close all;
fprintf('\nPHASE 15A - MULTI-CYCLE PHYSICS-SIMULATED VACUUM FAULT\n');
fprintf('No experimental fault dataset; no fault validation is claimed.\n');
p = STEVE_DigitalTwin.config.standaloneReferenceParameters('cyclic');
alphaVacuum = 0.75;     % Illustrative 25 percent pump degradation
onsetCycle = 2;
nCycles = 4;
study = STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
    p,nCycles,alphaVacuum,onsetCycle, ...
    'AdsorptionTimeVector',linspace(0,p.adsorption.duration,121), ...
    'DesorptionTimeVector',linspace(0,p.desorption.duration,121));
assert(~study.experimentalFaultMeasurementsAvailable, ...
    'This study must not claim fault experimental measurements.');

fprintf('\nCycle  alpha  End pressure [mmHg] (nom/fault)   Residual q [mol/kg] (nom/fault)   Working capacity (nom/fault)\n');
for k=1:nCycles
    s=study.summary(k);
    fprintf('%5d  %.2f   %8.3f / %8.3f             %8.5f / %8.5f              %8.5f / %8.5f\n', ...
        k,s.alpha,s.nominalFinalPressure_Pa/p.constants.mmHg_to_Pa, ...
        s.faultFinalPressure_Pa/p.constants.mmHg_to_Pa, ...
        s.nominalResidualLoading_mol_kg,s.faultResidualLoading_mol_kg, ...
        s.nominalWorkingCapacity_mol_kg,s.faultWorkingCapacity_mol_kg);
end
fprintf('Fault onset is cycle %d; model-only comparison, not fault validation.\n',onsetCycle);

sNom=study.nominal.cycles{onsetCycle}.desorption;
sFault=study.degraded.cycles{onsetCycle}.desorption;
figure('Name','Phase 15A - Nominal and simulated degraded-vacuum pressure','Color','w');
plot(sNom.t/60,sNom.pressure_mmHg,'-','LineWidth',1.7); hold on;
plot(sFault.t/60,sFault.pressure_mmHg,'--','LineWidth',1.7);
plot(sNom.t(end)/60,sNom.pressure_mmHg(end),'o','LineWidth',1.3);
hold off; grid on; xlabel('Regeneration time [min]');
ylabel('Total pressure [mmHg]'); title('Model-predicted vacuum degradation');
legend('Nominal simulation','Simulated degraded vacuum','Nominal endpoint','Location','best');

k=(1:nCycles).';
figure('Name','Phase 15A - Simulated cyclic consequences','Color','w');
subplot(2,1,1);
plot(k,[study.summary.nominalResidualLoading_mol_kg],'-o','LineWidth',1.5); hold on;
plot(k,[study.summary.faultResidualLoading_mol_kg],'--s','LineWidth',1.5); hold off;
ylabel('Residual loading [mol/kg]');grid on;
title('Sorbent loading retained after regeneration (model prediction)');
legend('Nominal','Degraded vacuum','Location','best');
subplot(2,1,2);
plot(k,[study.summary.nominalWorkingCapacity_mol_kg],'-o','LineWidth',1.5);hold on;
plot(k,[study.summary.faultWorkingCapacity_mol_kg],'--s','LineWidth',1.5);hold off;
grid on;xlabel('Cycle number');ylabel('Adsorption working capacity [mol/kg]');
legend('Nominal','Degraded vacuum','Location','best');
if study.provenance.fullCycleGasMassClosureVerified
    fprintf('Full-cycle gas-transition closure: reported verified by current model.\n');
else
    fprintf('Full-cycle gas-transition closure: not verified; interpret results conditionally.\n');
end
