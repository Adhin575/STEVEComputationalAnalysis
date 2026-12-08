function files = phase23_export_figures(run,folder)
%PHASE23_EXPORT_FIGURES Journal-style figures from actual stored data only.
% Blue = nominal prediction; orange dashed = simulated pump fault;
% black points = measured nominal merged CSV (where available).
% PDF vector + 300-dpi PNG outputs. MATLAB exportgraphics required.
if ~isfolder(folder),mkdir(folder);end
cN=[0 0.447 0.741]; cF=[0.85 0.325 0.098];
files={};
N=run.nominalHistory;F=run.faultHistory;
% Complete history (NaNs intentionally mark undefined desorption breakthrough)
f=mk();plot(N.t/60,N.normalizedOutlet,'-','Color',cN,'LineWidth',1.5);hold on;
plot(F.t/60,F.normalizedOutlet,'--','Color',cF,'LineWidth',1.5);
markPhases(run);xlabel('Elapsed time (min)');ylabel('Outlet CO_2 / inlet CO_2 (-)');
title('Complete cyclic breakthrough: predictions');
legend('Nominal prediction','Reduced-pumping prediction','Location','best');
files=put(f,folder,'01_full_cycle_breakthrough',files);
f=mk();plot(N.t/60,N.meanLoading,'-','Color',cN,'LineWidth',1.6);hold on;
plot(F.t/60,F.meanLoading,'--','Color',cF,'LineWidth',1.6);
markPhases(run);xlabel('Elapsed time (min)');ylabel('Mean sorbent loading (mol kg^{-1})');
title('Complete adsorption-regeneration cycles');
legend('Nominal prediction','Reduced-pumping prediction','Location','best');
files=put(f,folder,'02_full_cycle_loading',files);
f=mk();plot(N.t/60,N.meanTemperature-273.15,'-','Color',cN,'LineWidth',1.5);hold on;
plot(F.t/60,F.meanTemperature-273.15,'--','Color',cF,'LineWidth',1.5);
markPhases(run);xlabel('Elapsed time (min)');ylabel('Mean bed temperature (deg C)');
title('Thermal history: model predictions');
legend('Nominal prediction','Reduced-pumping prediction','Location','best');
files=put(f,folder,'03_bed_temperature',files);
% Vacuum pressure: plot ONLY regeneration segments; no repeated atmospheric steps
maskN=strcmp(N.phase,'desorption');maskF=strcmp(F.phase,'desorption');
pNom=NaN(size(N.t));pFault=NaN(size(F.t));
pNom(maskN)=N.pressure_mmHg(maskN);pFault(maskF)=F.pressure_mmHg(maskF);
f=mk();plot(N.t/60,pNom,'-','Color',cN,'LineWidth',1.5);hold on;
plot(F.t/60,pFault,'--','Color',cF,'LineWidth',1.5);
markPhases(run);xlabel('Elapsed time (min)');ylabel('Regeneration absolute pressure (mmHg)');
title('Physics-generated vacuum pump-down');
legend('Nominal prediction','Reduced-pumping prediction','Location','best');
files=put(f,folder,'04_vacuum_pressure',files);
f=mk();plot(N.t/60,N.heaterPower,'-','Color',cN,'LineWidth',1.5);hold on;
plot(F.t/60,F.heaterPower,'--','Color',cF,'LineWidth',1.5);
markPhases(run);xlabel('Elapsed time (min)');ylabel('Modeled heater power (W)');
title('Heater duty (same control parameters)');
legend('Nominal','Reduced pumping','Location','best');
files=put(f,folder,'05_heater_power',files);
m=run.pair.summary;k=[m.cycle];
f=mk();plot(k,[m.nominalResidualLoading_mol_kg],'-o','Color',cN,'LineWidth',1.6);hold on;
plot(k,[m.faultResidualLoading_mol_kg],'--s','Color',cF,'LineWidth',1.6);
xlabel('Cycle index (-)');ylabel('Residual loading (mol kg^{-1})');
title('End-of-regeneration residual loading');
legend('Nominal prediction','Reduced-pumping prediction','Location','best');
files=put(f,folder,'06_residual_loading',files);
f=mk();plot(k,[m.nominalWorkingCapacity_mol_kg],'-o','Color',cN,'LineWidth',1.6);hold on;
plot(k,[m.faultWorkingCapacity_mol_kg],'--s','Color',cF,'LineWidth',1.6);
xlabel('Cycle index (-)');ylabel('Adsorption working capacity (mol kg^{-1})');
title('Working capacity by complete operating cycle');
legend('Nominal prediction','Reduced-pumping prediction','Location','best');
files=put(f,folder,'07_working_capacity',files);
a=[run.severity.vacuumEffectiveness];
f=mk();plot(a,[run.severity.finalPressure_Pa]/133.3224,'-o','Color',cF,'LineWidth',1.6);
xlabel('Vacuum effectiveness, alpha (-)');ylabel('Final regeneration pressure (mmHg)');
title('Pump degradation sensitivity: physics prediction');
files=put(f,folder,'08_severity_pressure',files);
f=mk();plot(a,[run.severity.residualLoading_mol_kg],'-s','Color',cF,'LineWidth',1.6);
xlabel('Vacuum effectiveness, alpha (-)');ylabel('Residual loading (mol kg^{-1})');
title('Pump degradation vs sorbent residual loading');
files=put(f,folder,'09_severity_loading',files);
if run.onsetComparison.available
    x=[run.onsetComparison.rows.onsetCycle];
    f=mk();plot(x,[run.onsetComparison.rows.lastWorkingCapacity_mol_kg],'-o', ...
        'Color',cF,'LineWidth',1.6);
    xlabel('First degraded cycle (-)');ylabel('Final-cycle working capacity (mol kg^{-1})');
    title('Fault onset effect: simulated physical cycle state');
    files=put(f,folder,'10_fault_onset',files);
end
mesh=run.numerical.mesh;
f=mk();plot([mesh.cells],[mesh.finalLoading_mol_kg],'-o','Color',cN,'LineWidth',1.6);hold on;
plot(mesh(end).cells,mesh(end).finalLoading_mol_kg,'s','Color',cF,'MarkerSize',9);
xlabel('Axial finite volumes (-)');ylabel('Final mean loading (mol kg^{-1})');
title('Spatial discretization study (finest mesh = comparison reference)');
files=put(f,folder,'11_axial_convergence',files);
S=run.numerical.normalizedCentralSensitivities;
f=mk();imagesc(S);colorbar;colormap(parula);
xticks(1:3);xticklabels({'Outlet CO_2','Final loading','Peak T'});
yticks(1:5);yticklabels({'k_{LDF}','q_s','b_{ref}','Delta H','UA'});
ylabel('Physical parameter');title('Local response to +/-10% parameter changes');
files=put(f,folder,'12_local_sensitivity',files);
f=mk();plot(1:3,abs([run.numerical.odeAdsorption.massClosureRelative]),'-o', ...
    'Color',cN,'LineWidth',1.6);hold on;
plot(1:3,abs([run.numerical.odeVacuum.CO2RelativeResidual]),'--s', ...
    'Color',cF,'LineWidth',1.6);
set(gca,'YScale','log');xticks(1:3);xticklabels({'Loose','Default','Tight'});
xlabel('Adaptive solver setting');ylabel('Absolute CO_2 mass residual fraction (-)');
title('Numerical CO_2 conservation residuals');
legend('Adsorption','Dynamic vacuum','Location','best');
files=put(f,folder,'13_conservation_residuals',files);
if isfield(run,'nominalHoldout')
    r=run.nominalHoldout;
    % Black circles are actual measured outlet ratio, not a fabricated trend.
    k=1;v=r.holdout{k};
    f=mk();plot(v.sim.t/60,v.sim.normalizedOutlet,'-','Color',cN,'LineWidth',1.6);hold on;
    valid=find(isfinite(v.measuredNormalizedOutlet));
    sel=valid(1:max(1,round(numel(valid)/300)):end);
    plot(v.time(sel)/60,v.measuredNormalizedOutlet(sel),'o', ...
        'Color',[0.15 0.15 0.15],'MarkerSize',3);
    xlabel('Elapsed adsorption time (min)');ylabel('C_{out}/C_{in} (-)');
    title(sprintf('Held-out adsorption breakthrough, measured cycle %d',r.metrics(k).cycle));
    legend('Frozen-model prediction','Nominal merged CSV measurement','Location','best');
    files=put(f,folder,'14_measured_vs_model_breakthrough',files);
    % Residuals are returned by the validation workflow at common times.
    f=mk();valid=isfinite(v.measuredNormalizedOutlet)&isfinite(v.sim.normalizedOutlet);
    plot(v.time(valid)/60,v.sim.normalizedOutlet(valid)- ...
        v.measuredNormalizedOutlet(valid),'-','Color',cN,'LineWidth',1.2);hold on;
    yline(0,'k:');xlabel('Elapsed adsorption time (min)');
    ylabel('Model - measured CO_2 ratio (-)');
    title('Held-out outlet CO_2 residuals');
    files=put(f,folder,'15_heldout_CO2_residuals',files);
    % Experimental measured TC mean is a different physical observable from
    % lumped/axial simulated mean. Explicitly label this approximation.
    raw=STEVE_DigitalTwin.data.loadSTEVECSV(r.sourceFile);
    cleaned=STEVE_DigitalTwin.data.cleanExperimentalData(raw,r.sourceFile);
    c=STEVE_DigitalTwin.data.extractCycle(cleaned,r.metrics(k).cycle);
    f=mk();plot(v.sim.t/60,v.sim.meanTemperature-273.15,'-','Color',cN,'LineWidth',1.6);hold on;
    tt=c.adsorption.time;tm=c.adsorption.temperatureMean_K;
    idx=1:max(1,round(numel(tt)/500)):numel(tt);
    plot(tt(idx)/60,tm(idx)-273.15,'.','Color',[0.15 0.15 0.15]);
    xlabel('Elapsed adsorption time (min)');ylabel('Temperature (deg C)');
    title('Axial-model mean vs mean of five measured thermocouples');
    legend('Model mean (approximation)','Measured TC arithmetic mean','Location','best');
    files=put(f,folder,'16_measured_vs_model_temperature',files);
end
if isfield(run,'regenerationValidation')
    r=run.regenerationValidation;
    if isfield(r,'thermal')
        h=r.thermal.holdout{1};
        % This is an independently fitted reduced-order model driven by
        % RECORDED heater duty, not blind heater-controller prediction.
        source=r.thermal.sourceFile;
        raw=STEVE_DigitalTwin.data.loadSTEVECSV(source);
        dat=STEVE_DigitalTwin.data.cleanExperimentalData(raw,source);
        e=STEVE_DigitalTwin.data.extractCycle(dat,r.thermal.validationCycles(1));
        f=mk();plot(h.sim.t_s/60,h.sim.temperature_K-273.15,'-', ...
            'Color',cN,'LineWidth',1.5);hold on;
        plot(e.desorption.time/60,e.desorption.temperatureMean_K-273.15, ...
            '.','Color',[0.2 0.2 0.2],'MarkerSize',4);
        xlabel('Time since regeneration onset (min)');ylabel('Mean temperature (deg C)');
        title('Held-out regeneration: measured-duty thermal model vs TC mean');
        legend('Measured-duty model prediction','Measured mean TC','Location','best');
        files=put(f,folder,'17_measured_duty_regeneration_temperature',files);
    end
    if isfield(r,'pressure')
        d=r.pressure.validationDetail;
        sim=d.sim{1};meas=d.measured{1};
        f=mk();plot(sim.t/60,sim.pressure_Pa/133.3224,'-', ...
            'Color',cN,'LineWidth',1.5);hold on;
        plot(meas.time/60,meas.pressure_Pa/133.3224,'.', ...
            'Color',[0.2 0.2 0.2],'MarkerSize',5);
        xlabel('Time since pump-down onset (min)');ylabel('Absolute pressure (mmHg)');
        title('Held-out conditional early pump-down pressure comparison');
        legend('Model (estimated q_0, y_{CO2,0})','Measured pressure','Location','best');
        files=put(f,folder,'18_heldout_pumpdown_pressure',files);
    end
end
end
function f=mk()
f=figure('Visible','off','Color','w','Position',[100 100 1100 620]);
ax=axes('Parent',f);ax.FontSize=12;ax.LineWidth=1;grid(ax,'on');box(ax,'on');
end
function markPhases(run)
p=run.parameters;d=p.adsorption.duration/60;cycle=(p.adsorption.duration+p.desorption.duration)/60;
ax=gca;
for k=1:run.manifest.cycles
    x=(k-1)*cycle+d;
    xline(ax,x,':','Color',[0.55 0.55 0.55],'HandleVisibility','off');
end
end
function files=put(f,folder,name,files)
file=fullfile(folder,[name '.png']);
try
    exportgraphics(f,file,'Resolution',300);
    exportgraphics(f,fullfile(folder,[name '.pdf']),'ContentType','vector');
    files{end+1}=file;
catch ME
    close(f);rethrow(ME);
end
close(f);
end
