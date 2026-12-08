%% STEVE DIGITAL TWIN - PHASE 15B
% SIMULATED VACUUM-FAULT VS HEATER-FAULT MECHANISM COMPARISON
% Model-generated hypotheses; NOT experimental fault classification.
% The same nominal model, initial state and cycle schedule are used.
clear; clc; close all;
fprintf('\nPHASE 15B - PHYSICS-SIMULATED VACUUM AND HEATER DEGRADATION\n');
fprintf('Fault datasets are unavailable; differences are model predictions.\n');
p=STEVE_DigitalTwin.config.standaloneReferenceParameters('cyclic');
nCycles=3;onsetCycle=2;alpha=0.75;beta=0.75;
sharedArgs={'AdsorptionTimeVector',linspace(0,p.adsorption.duration,121), ...
    'DesorptionTimeVector',linspace(0,p.desorption.duration,121)};
% Vacuum fault changes only pumping effectiveness. Heater fault changes
% only heater effectiveness; neither case re-fits sorption parameters.
vac=STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
    p,nCycles,alpha,onsetCycle,sharedArgs{:});
heat=STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
    p,nCycles,1.0,onsetCycle,sharedArgs{:},'FaultHeaterEffectiveness',beta);
assert(~vac.experimentalFaultMeasurementsAvailable && ...
    ~heat.experimentalFaultMeasurementsAvailable, ...
    'This is a simulation-only fault mechanism comparison.');

k=onsetCycle;
a=vac.nominal.cycles{k}.desorption;
b=vac.degraded.cycles{k}.desorption;
c=heat.degraded.cycles{k}.desorption;
fprintf('\nIllustrative faults at cycle %d: alpha=%.2f (pump), beta=%.2f (heater).\n',k,alpha,beta);
fprintf('Case                 End P [mmHg]   End T [C]   Residual q [mol/kg]\n');
labels={'Nominal','Simulated pump fault','Simulated heater fault'};
for j=1:3
    v={a,b,c};t=v{j};
    fprintf('%-22s %10.3f    %10.3f    %10.5g\n',labels{j}, ...
        t.pressure_mmHg(end),t.meanTemperature(end)-273.15,mean(t.q(:,end)));
end

figure('Name','Phase 15B - Model-predicted fault mechanism differences','Color','w');
subplot(2,2,1);
plot(a.t/60,a.pressure_mmHg,'-','LineWidth',1.5);hold on;
plot(b.t/60,b.pressure_mmHg,'--','LineWidth',1.5);
plot(c.t/60,c.pressure_mmHg,':','LineWidth',1.7);hold off;
title('Regeneration pressure');xlabel('Time [min]');ylabel('mmHg');grid on;
legend(labels,'Location','best');
subplot(2,2,2);
plot(a.t/60,a.meanTemperature-273.15,'-','LineWidth',1.5);hold on;
plot(b.t/60,b.meanTemperature-273.15,'--','LineWidth',1.5);
plot(c.t/60,c.meanTemperature-273.15,':','LineWidth',1.7);hold off;
title('Bed temperature');xlabel('Time [min]');ylabel('C');grid on;
legend(labels,'Location','best');
subplot(2,2,3);
bar([mean(a.q(:,end)),mean(b.q(:,end)),mean(c.q(:,end))]);
set(gca,'XTick',1:3,'XTickLabel',{'Nominal','Pump','Heater'});
ylabel('Residual loading [mol/kg]');title('Post-regeneration loading');grid on;
subplot(2,2,4);
nextCycle=min(k+1,nCycles);
a2=vac.nominal.cycles{nextCycle}.adsorption;
b2=vac.degraded.cycles{nextCycle}.adsorption;
c2=heat.degraded.cycles{nextCycle}.adsorption;
plot(a2.t/60,a2.normalizedOutlet,'-','LineWidth',1.5);hold on;
plot(b2.t/60,b2.normalizedOutlet,'--','LineWidth',1.5);
plot(c2.t/60,c2.normalizedOutlet,':','LineWidth',1.7);hold off;
title(sprintf('Next adsorption cycle %d',nextCycle));
xlabel('Time [min]');ylabel('C_{out}/C_{in}');grid on;
legend(labels,'Location','best');
fprintf('No measured fault examples exist; classification accuracy was not evaluated.\n');
