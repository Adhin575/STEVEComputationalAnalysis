function report = phase17D13B_check()
%PHASE17D13B_CHECK Source/runtime checks of optional pressure coupling.
% Does not establish full compressible transient gas conservation.
root = fileparts(mfilename('fullpath'));
f = which('STEVE_DigitalTwin.model.adsorptionCycle.coupledPressureProfile');
assert(~isempty(f), 'Install coupledPressureProfile.m in the adsorptionCycle package.');
p = STEVE_DigitalTwin.config.defaultParameters();
% Test uses explicitly declared verification-only properties, NOT calibration.
p.model.pelletDiameter = 2e-3;
p.model.gasViscosity = 1.8e-5;
g = STEVE_DigitalTwin.core.geometry.bedGeometry(p);
flow = STEVE_DigitalTwin.analysis.firstPrinciples.flowRates(p);
T = p.adsorption.T_in*ones(p.numerics.nAxialCells,1);
pr = STEVE_DigitalTwin.model.adsorptionCycle.coupledPressureProfile(p,g,flow,T);
assert(numel(pr.cellPressure)==p.numerics.nAxialCells);
assert(all(diff(pr.facePressure)<0), 'Pressure must decline along bed.');
assert(all(pr.cellPressure>0));
assert(pr.deltaPBed > 0);
flow2 = flow; flow2.nDotTotal = flow.nDotTotal*0.5;
pr2 = STEVE_DigitalTwin.model.adsorptionCycle.coupledPressureProfile(p,g,flow2,T);
assert(pr2.deltaPBed < pr.deltaPBed, 'Lower flow must reduce pressure drop.');
p.model.gasViscosity = 0;
try
    STEVE_DigitalTwin.model.adsorptionCycle.coupledPressureProfile(p,g,flow,T);
    error('STEVE:TestFailed','Expected invalid viscosity rejection.');
catch ME
    assert(strcmp(ME.identifier,'STEVE_DigitalTwin:InvalidPressureProperties'));
end
report = struct('pressureDrop_Pa', pr.deltaPBed, ...
    'outletPressure_Pa', pr.outletPressure, 'status','PASS');
fprintf('PASS: pressure monotonicity, positive pressure, flow sensitivity and validation.\n');
fprintf('NOTE: full solver regression, adsorption mass closure and GUI/V-HAB runtime remain pending.\n');
end
