function report = phase20_audit_smoke_check()
%PHASE20_AUDIT_SMOKE_CHECK Synthetic, no-experiment physics regression.
% Run from the PROJECT directory after adding it to the MATLAB path.
% Checks basic FV adsorption closure, pressure-aware breakthrough and
% predictive vacuum gas+solid+pump CO2 conservation. Does not validate the
% fitted parameters, physical experiment or V-HAB integration.

p = STEVE_DigitalTwin.config.defaultParameters();
p.numerics.nAxialCells = 10;
p.model.qSaturation = 20;
p.model.langmuirBref = 8.78915717e-3;
p.model.langmuirTref = 294;
p.model.heatAdsorption = 25000;
p.model.kLDF = 1.53241493e-5;
p.model.kLDFTref = 294;
p.model.kLDFActivationEnergy = 0;
p.model.sorbentCp = 900;
p.model.gasCpMolar = 29.1;
p.model.wallThermalCapacitance = 40;
p.model.UA = 0.08136885;
p.model.heaterEfficiency = 1;
p.model.axialDispersion = 0;
p.model.pelletDiameter = 0.002; % synthetic test-only value, not STEVE fit
p.model.gasViscosity = 1.8e-5; % synthetic test-only value, not STEVE fit
p.model.nominalPumpSpeed = 1.02457554e-5;
p.model.pressureCouplingEnabled = false;

STEVE_DigitalTwin.config.validateParameters(p);
pDefault = STEVE_DigitalTwin.config.defaultParameters();
assert(isnan(pDefault.model.pelletDiameter) && ...
    isnan(pDefault.model.gasViscosity));
assert(STEVE_DigitalTwin.core.equilibrium.temperatureAffinity(473.15, ...
    p.model.langmuirBref,294,p.model.heatAdsorption,p.constants.R) < ...
    p.model.langmuirBref, 'Increasing temperature must reduce affinity.');

tAds = (0:5:400).';
a = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p, ...
    'TimeVector',tAds,'InitialLoading',0.1);
ma = STEVE_DigitalTwin.analysis.adsorption.massClosure(a);
assert(abs(ma.relativeResidual) < 0.03, ...
    'Uncoupled adsorption FV conservation failed (3%% numeric tolerance).');

p.model.pressureCouplingEnabled = true;
ap = STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal(p, ...
    'TimeVector',tAds,'InitialLoading',0.1);
mp = STEVE_DigitalTwin.analysis.adsorption.massClosure(ap);
assert(abs(mp.relativeResidual) < 0.03, ...
    'Ergun-coupled FV conservation failed (3%% numeric tolerance).');
yout = ap.C(end,:).' .* p.constants.R .* ap.T(end,:).' ./ ...
    ap.pressureCell_Pa(end,:).';
assert(max(abs(ap.normalizedOutlet - yout./p.adsorption.yCO2_in)) < 1e-8, ...
    'Pressure-coupled breakthrough must be the outlet mole-fraction ratio.');

p.model.pressureCouplingEnabled = false;
tDes = (0:2:300).';
d = STEVE_DigitalTwin.model.desorptionCycle.simulateDynamicVacuum(p, ...
    'InitialLoading',15,'InitialTemperature',294, ...
    'InitialPressure',p.adsorption.P_in, ...
    'InitialCO2MoleFraction',p.adsorption.yCO2_in, ...
    'TimeVector',tDes);
assert(d.conservation.validInterpretation, ...
    'Regeneration gas composition/inventories are not physically valid.');
assert(abs(d.conservation.relativeResidual) < 0.03, ...
    'Regeneration CO2 inventory did not close within 3%% quadrature tolerance.');

p.fault.vacuumEffectivenessNominal = 0;
d0 = STEVE_DigitalTwin.model.desorptionCycle.simulateDynamicVacuum(p, ...
    'InitialLoading',15,'InitialTemperature',294, ...
    'InitialPressure',p.adsorption.P_in, ...
    'InitialCO2MoleFraction',p.adsorption.yCO2_in, ...
    'TimeVector',tDes);
assert(abs(d0.conservation.pumpedCO2_mol) < 1e-14, ...
    'Zero-effective-speed vacuum should not discharge CO2 through the pump.');
assert(abs(d0.conservation.relativeResidual) < 0.03, ...
    'Zero-speed gas+solid inventory balance failed.');

caught = false;
try
    STEVE_DigitalTwin.model.desorptionCycle.simulateDynamicVacuum(p, ...
        'TimeVector',[0;1]);
catch ME
    caught = strcmp(ME.identifier,'STEVE_DigitalTwin:MissingInitialLoading');
end
assert(caught, 'Predictive dynamic vacuum must reject missing initial loading.');
report = struct('passed',true,'adsorptionClosure',ma.relativeResidual, ...
    'pressureCoupledClosure',mp.relativeResidual, ...
    'dynamicVacuumClosure',d.conservation.relativeResidual, ...
    'zeroSpeedVacuumClosure',d0.conservation.relativeResidual, ...
    'experimentalValidationPerformed',false);
fprintf('Phase 20 physics smoke check passed (synthetic parameters only).\n');
end
