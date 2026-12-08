function report = phase17D13F_check()
%PHASE17D13F_CHECK Final Level 2 verification gate (synthetic cases only).
% Does not change model code or declare live V-HAB / full-cycle validation.
% Run from V-HAB root after installing phases 13A--13E.
% MATLAB required. A failed mandatory check is recorded, not hidden.

fprintf('\nSTEVE 17D-13F | Level 2 validation gate\n');
report = struct();
report.provenance = 'SYNTHETIC verification ONLY; not calibrated';
report.timestamp = datestr(now,31);
report.checks = struct('name',{},'status',{},'detail',{});
report.metrics = struct();

% Verify source availability first. Do not silently use a stale class.
required = { ...
    'STEVE_DigitalTwin.verification.verificationParameters', ...
    'STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal', ...
    'STEVE_DigitalTwin.model.adsorptionCycle.axialDispersionFlux', ...
    'STEVE_DigitalTwin.model.adsorptionCycle.coupledPressureProfile', ...
    'STEVE_DigitalTwin.model.cycleManager.gasTransitionAccounting', ...
    'STEVE_App.views.PhysicsWorkspace', ...
    'STEVE_App.services.PhysicsVisualizationService', ...
    'STEVE_VHAB.runtime.AdsorptionAdapter'};
for i=1:numel(required)
    name=required{i}; f=which(name);
    if isempty(f)
        add('SOURCE '+string(name),'FAIL','Not found on MATLAB path');
    else
        add('SOURCE '+string(name),'PASS',f);
    end
end

% Independently execute the earlier verification phases where available.
% The check functions are authoritative for their own previously defined
% contracts; 13F does not relabel their warnings as passes.
prior = {'phase17D13A_check','phase17D13B_check', ...
    'phase17D13C_check','phase17D13D_check', ...
    'phase17D13D1_check','phase17D13D2_check','phase17D13E_check'};
for i=1:numel(prior)
    name=prior{i};
    if isempty(which(name))
        add(string(name),'WARN','Not on MATLAB path; not rerun');
        continue;
    end
    try
        x=feval(name); %#ok<NASGU>
        add(string(name),'PASS','Function completed without throwing; review its warnings');
    catch ME
        add(string(name),'FAIL',[ME.identifier ': ' ME.message]);
    end
end

% Independent, fixed-configuration comparisons that use same solver output.
try
    p = STEVE_DigitalTwin.verification.verificationParameters();
    p.adsorption.duration=180;
    p.model.axialDispersion=1e-5; % synthetic m^2/s
    p.model.pressureCouplingEnabled=true;
    p.model.adsorptionTemperatureKineticsEnabled=true;
    p.model.kLDFTref=p.adsorption.T_in;
    p.model.kLDFActivationEnergy=2e4; % synthetic J/mol
    t=linspace(0,180,181);
    n=[10 20 40]; curves=zeros(numel(t),numel(n));
    for j=1:numel(n)
        pj=p; pj.numerics.nAxialCells=n(j);
        r=STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(pj,'TimeVector',t);
        assert(all(isfinite([r.C(:);r.q(:);r.T(:)])),'Nonfinite state');
        assert(all(r.pressureFace_Pa(:)>0),'Nonpositive face pressure');
        assert(all(diff(r.pressureFace_Pa,1,1)<0,'all'),'Nonmonotonic pressure');
        assert(r.physics.axialDispersionEnabled && r.physics.pressureDropCoupled && ...
            r.physics.adsorptionTemperatureKineticsEnabled,'Physics switch missing');
        curves(:,j)=interp1(r.t(:),r.normalizedOutlet(:),t(:),'linear');
    end
    e1=sqrt(mean((curves(:,1)-curves(:,2)).^2));
    e2=sqrt(mean((curves(:,2)-curves(:,3)).^2));
    report.metrics.gridRMS10_20=e1;
    report.metrics.gridRMS20_40=e2;
    report.metrics.gridDifferenceRatio=e1/max(e2,eps);
    if e2<e1
        add('Three-grid refinement trend','PASS',sprintf('RMS: %.6g -> %.6g; formal order NOT established',e1,e2));
    else
        add('Three-grid refinement trend','FAIL',sprintf('RMS not decreasing: %.6g -> %.6g',e1,e2));
    end
    add('Combined physics and pressure monotonicity','PASS', ...
        'All 3 flags active; finite state and positive decreasing face pressures');

    % Independent integral CO2 closure for same output. This is for the
    % quasi-steady constant-total-molar-flow formulation, not full cycles.
    g=r.geometry; nv=g.cellGasVoidVolume;
    if isscalar(nv), gas=nv*sum(r.C,1).';
    else, assert(numel(nv)==size(r.C,1),'Void-volume size mismatch');
        gas=nv(:).'*r.C; gas=gas(:);
    end
    ms=p.bed.sorbentMass/size(r.q,1);
    inventory=gas+ms*sum(r.q,1).';
    fin=r.flow.nDotTotal*p.adsorption.yCO2_in*ones(numel(r.t),1);
    yout=r.C(end,:).'.*r.T(end,:).'*p.constants.R ./ r.pressureCell_Pa(end,:).';
    fout=r.flow.nDotTotal*yout;
    residual=(inventory(end)-inventory(1))-trapz(r.t,fin-fout);
    scale=max([abs(inventory(end)-inventory(1)),trapz(r.t,abs(fin)),1e-12]);
    rel=abs(residual)/scale;
    report.metrics.co2MassResidual_mol=residual;
    report.metrics.co2MassRelativeResidual=rel;
    if rel<0.01
        add('Coupled adsorption CO2 inventory closure','PASS',sprintf('Relative residual %.6g, absolute %.6g mol',rel,residual));
    else
        add('Coupled adsorption CO2 inventory closure','FAIL',sprintf('Relative residual %.6g exceeds 1%%',rel));
    end

    % Legacy thermal energy closure was built for the original prescribed
    % volumetric-flow energy balance. Report the result as diagnostic only.
    try
        ec=STEVE_DigitalTwin.analysis.thermal.energyClosure(r);
        report.metrics.legacyEnergyClosure=ec;
        add('Thermal energy closure for coupled flow','WARN', ...
            'Legacy energyClosure evaluated; its flow-enthalpy assumptions require independent review');
    catch ME
        add('Thermal energy closure for coupled flow','WARN', ...
            ['Existing diagnostic could not evaluate: ' ME.message]);
    end
catch ME
    add('Combined physics independent gate','FAIL',[ME.identifier ': ' ME.message]);
end

% Source provenance and runtime coverage check. Static presence does not
% establish that the V-HAB live session enables/propagates these switches.
try
    sv=fileread(which('STEVE_App.services.PhysicsVisualizationService'));
    if contains(sv,'getAdvancedCouplingData') && ...
            contains(sv,'verification.verificationParameters')
        add('Advanced Coupling data provenance','PASS', ...
            'Service uses synthetic verification parameters; not live telemetry');
    else
        add('Advanced Coupling data provenance','FAIL', ...
            'Cannot confirm synthetic-data labeling/source in service');
    end
catch ME
    add('Advanced Coupling data provenance','FAIL',ME.message);
end
add('V-HAB live-session physics switches','WARN', ...
    'Not exercised by this script: inspect AdsorptionAdapter parameter forwarding and perform a live run');
add('Complete desorption/cycle CO2 conservation','WARN', ...
    'Transition difference is explicitly recorded; gas-phase fate during regeneration still not modeled');
add('GUI rendering, resizing and active-scenario matching','WARN', ...
    'Manual MATLAB GUI check required; static source checks are not render tests');
add('Experimental validation of enhanced Level 2','WARN', ...
    'Verification uses synthetic parameters, not calibrated material properties');

statuses=string({report.checks.status});
report.nPass=sum(statuses=="PASS");
report.nWarn=sum(statuses=="WARN");
report.nFail=sum(statuses=="FAIL");
if report.nFail>0, report.overall='FAIL: resolve failed checks';
elseif report.nWarn>0, report.overall='PARTIAL: numerical checks pass; system validation outstanding';
else, report.overall='PASS: all checks complete'; end
out=fullfile(pwd,'phase17D13F_report.txt');
fid=fopen(out,'w');
if fid<0
    warning('STEVE:13F:ReportWrite','Could not write report: %s',out);
else
    cleaner=onCleanup(@() fclose(fid));
    fprintf(fid,'STEVE 17D-13F | LEVEL 2 GATE\n%s\n%s\n\n',report.timestamp,report.provenance);
    for i=1:numel(report.checks)
        c=report.checks(i);
        fprintf(fid,'[%s] %s | %s\n',c.status,c.name,c.detail);
    end
    fprintf(fid,'\nPASS %d | WARN %d | FAIL %d\n%s\n', ...
        report.nPass,report.nWarn,report.nFail,report.overall);
    clear cleaner
end
fprintf('\n13F COMPLETE | PASS %d | WARN %d | FAIL %d\n%s\nReport: %s\n', ...
    report.nPass,report.nWarn,report.nFail,report.overall,out);

    function add(name,status,detail)
        record=struct('name',char(name),'status',char(status),'detail',char(detail));
        report.checks(end+1)=record;
        fprintf('[%s] %s | %s\n',record.status,record.name,record.detail);
    end
end
