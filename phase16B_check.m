%% STEVE DIGITAL TWIN - PHASE 16B
% BOUNDED SIMULATION SENSITIVITY OF FAULT CONSEQUENCES
% No anomalous CSV, no experimental fault inference, no confidence intervals.
% One-at-a-time +/-10 percent screening of *model inputs* at fixed fault
% severity, with each nominal/fault pair sharing its initial conditions.
clear;clc;close all;
fprintf('\nPHASE 16B - MODEL-ONLY FAULT ROBUSTNESS SCREENING\n');
fprintf('Reported ranges are sensitivity bounds, NOT statistical intervals.\n');
p=STEVE_DigitalTwin.config.standaloneReferenceParameters('cyclic');
alpha=0.75;onset=2;nCycles=3;
steps=[0.9,1.1];
fields={'nominalPumpSpeed','sorbentCp','UA','kLDF','langmuirBref'};
names={'Pump speed','Sorbent heat capacity','Heat loss UA','LDF kinetics','Langmuir affinity'};
args={'AdsorptionTimeVector',linspace(0,p.adsorption.duration,81), ...
    'DesorptionTimeVector',linspace(0,p.desorption.duration,81)};
ref=STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
    p,nCycles,alpha,onset,args{:});
index=nCycles;
base=ref.summary(index);
baseDelta=[(base.faultFinalPressure_Pa-base.nominalFinalPressure_Pa)/p.constants.mmHg_to_Pa, ...
           base.faultResidualLoading_mol_kg-base.nominalResidualLoading_mol_kg, ...
           base.faultWorkingCapacity_mol_kg-base.nominalWorkingCapacity_mol_kg];
deltas=nan(numel(fields),numel(steps),3);
for j=1:numel(fields)
    for h=1:numel(steps)
        pp=p;
        pp.model.(fields{j})=pp.model.(fields{j})*steps(h);
        STEVE_DigitalTwin.config.validateParameters(pp);
        result=STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
            pp,nCycles,alpha,onset,args{:});
        s=result.summary(index);
        deltas(j,h,:)=reshape([ ...
            (s.faultFinalPressure_Pa-s.nominalFinalPressure_Pa)/p.constants.mmHg_to_Pa, ...
            s.faultResidualLoading_mol_kg-s.nominalResidualLoading_mol_kg, ...
            s.faultWorkingCapacity_mol_kg-s.nominalWorkingCapacity_mol_kg],1,1,3);
        fprintf('%s x%.2f: dP=%+.4g mmHg, dq=%+.4g mol/kg, dWC=%+.4g mol/kg\n', ...
            names{j},steps(h),deltas(j,h,1),deltas(j,h,2),deltas(j,h,3));
    end
end
fprintf('\nBaseline fault-minus-nominal: dP=%+.4g mmHg; dq=%+.4g; dWC=%+.4g mol/kg\n',baseDelta);
fprintf('Fault severity alpha_v %.2f is a USER-SELECTED SCENARIO, not a measured estimate.\n',alpha);
fprintf('No fault-file calibration and no probabilistic confidence intervals.\n');
figure('Name','Phase 16B - Model sensitivity of simulated fault impact','Color','w');
for m=1:3
    subplot(1,3,m);
    plot(1:numel(fields),squeeze(deltas(:,1,m)),'-o','LineWidth',1.4);hold on;
    plot(1:numel(fields),squeeze(deltas(:,2,m)),'--s','LineWidth',1.4);
    yline(baseDelta(m),':','Nominal input level');hold off;grid on;
    set(gca,'XTick',1:numel(fields),'XTickLabel',names,'XTickLabelRotation',38);
    if m==1,ylabel('Fault minus nominal: end pressure [mmHg]');end
    if m==2,ylabel('Fault minus nominal: residual loading [mol/kg]');end
    if m==3,ylabel('Fault minus nominal: working capacity [mol/kg]');end
    legend('90% input','110% input','Reference input','Location','best');
end
