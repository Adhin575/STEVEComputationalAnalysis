classdef BackendService < handle
    % BackendService
    %
    % STEVE CO2 Removal Digital Twin
    %
    % Phase 17D-6
    %
    % Application-facing boundary to the validated STEVE / V-HAB backend.
    %
    % Responsibilities:
    %
    %   - backend readiness
    %   - Mission Overview data
    %   - packed-bed explorer data
    %   - persistent GUI configuration draft
    %   - configuration validation
    %   - scenario preset management
    %   - live simulation execution
    %   - recorded simulation-result extraction
    %
    % IMPORTANT:
    %
    % This class does not duplicate STEVE governing equations.

    properties (SetAccess = private)

        VHABRoot

        ProjectFolder

    end


    properties (Access = private)

        PackedBedCache = struct()

        FullCycleCache = struct()

        % Only actual operator-triggered predictive fault runs appear here.
        FaultResultsCache = struct()

        CurrentRunKind = 'none'

        ResultRevision = 0

        SensitivityResultsCache = struct()

        ConfigurationDraft = struct()

        LiveSession = []

        ExperimentalCycleCache = struct()

        NominalCalibration = struct()

    end


    events
        % Successful draft changes, resets, and scenario selections.
        % This does not execute a simulation or modify physical equations.
        ConfigurationChanged
    end

    methods

        %% =================================================================
        % CONSTRUCTOR
        % ==================================================================

        function this = BackendService( ...
            vhabRoot, ...
            projectFolder)

            this.VHABRoot = ...
                vhabRoot;


            this.ProjectFolder = ...
                projectFolder;


            this.ConfigurationDraft = ...
                this.buildDefaultConfigurationDraft();

        end


        %% =================================================================
        % BACKEND PROBE
        % ==================================================================

        function status = probe(this) %#ok<MANU>

            status = struct();

            status.digitalTwinReady = false;

            status.parameterValidationReady = false;

            status.runtimeStateReady = false;

            status.adsorptionAdapterReady = false;

            status.regenerationAdapterReady = false;

            status.transitionManagerReady = false;

            status.ready = false;

            status.message = ...
                'Backend verification incomplete';

            status.errorIdentifier = '';

            status.errorMessage = '';


            try

                p = ...
                    STEVE_DigitalTwin.config.defaultParameters();


                status.digitalTwinReady = ...
                    true;


                STEVE_DigitalTwin.config.validateParameters(p);


                status.parameterValidationReady = ...
                    true;

            catch ME

                status.errorIdentifier = ...
                    ME.identifier;


                status.errorMessage = ...
                    ME.message;


                status.message = ...
                    ['STEVE_DigitalTwin parameter API failed: ' ...
                     ME.message];


                return;

            end


            status.runtimeStatePath = ...
                which( ...
                    'STEVE_VHAB.runtime.RuntimeState');


            status.adsorptionAdapterPath = ...
                which( ...
                    'STEVE_VHAB.runtime.AdsorptionAdapter');


            status.regenerationAdapterPath = ...
                which( ...
                    'STEVE_VHAB.runtime.RegenerationAdapter');


            status.transitionManagerPath = ...
                which( ...
                    'STEVE_VHAB.runtime.ModeTransitionManager');


            status.runtimeStateReady = ...
                ~isempty(status.runtimeStatePath);


            status.adsorptionAdapterReady = ...
                ~isempty(status.adsorptionAdapterPath);


            status.regenerationAdapterReady = ...
                ~isempty(status.regenerationAdapterPath);


            status.transitionManagerReady = ...
                ~isempty(status.transitionManagerPath);


            status.ready = ...
                status.digitalTwinReady ...
                && ...
                status.parameterValidationReady ...
                && ...
                status.runtimeStateReady ...
                && ...
                status.adsorptionAdapterReady ...
                && ...
                status.regenerationAdapterReady ...
                && ...
                status.transitionManagerReady;


            status.fullVHABCoreAvailable = ...
                isfolder(fullfile(this.VHABRoot, 'core'));

            if status.ready

                if status.fullVHABCoreAvailable
                    status.message = 'STEVE / V-HAB backend ready';
                else
                    status.message = ...
                        'STEVE standalone runtime ready; full V-HAB core unavailable';
                end

            else

                missing = {};


                if ~status.runtimeStateReady

                    missing{end+1} = ...
                        'RuntimeState'; %#ok<AGROW>

                end


                if ~status.adsorptionAdapterReady

                    missing{end+1} = ...
                        'AdsorptionAdapter'; %#ok<AGROW>

                end


                if ~status.regenerationAdapterReady

                    missing{end+1} = ...
                        'RegenerationAdapter'; %#ok<AGROW>

                end


                if ~status.transitionManagerReady

                    missing{end+1} = ...
                        'ModeTransitionManager'; %#ok<AGROW>

                end


                status.message = ...
                    ['Missing backend component(s): ' ...
                     strjoin(missing,', ')];

            end

        end


        %% =================================================================
        % DEFAULT PARAMETERS
        % ==================================================================

        function p = getDefaultParameters(~)

            p = ...
                STEVE_DigitalTwin.config.defaultParameters();


            STEVE_DigitalTwin.config.validateParameters(p);

        end


        %% =================================================================
        % CONFIGURED ADSORPTION PARAMETERS
        % ==================================================================

        function p = getConfiguredAdsorptionParameters(this)

            p = ...
                this.getDefaultParameters();


            p.model.qSaturation = ...
                20.0;


            p.model.langmuirBref = ...
                8.78915717e-3;


            p.model.kLDF = ...
                1.53241493e-5;


            p.model.langmuirTref = ...
                294.0;


            p.model.heatAdsorption = ...
                25000;


            p.model.sorbentCp = ...
                900;


            p.model.gasCpMolar = ...
                29.1;


            p.model.wallThermalCapacitance = ...
                40;


            p.model.UA = ...
                0.20;


            p.model.heaterEfficiency = ...
                1.0;


            if isfield(this.NominalCalibration,'calibratedParameters')
                fitted = this.NominalCalibration.calibratedParameters.model;
                p.model.qSaturation = fitted.qSaturation;
                p.model.langmuirBref = fitted.langmuirBref;
                p.model.kLDF = fitted.kLDF;
                p.model.heatAdsorption = fitted.heatAdsorption;
                p.model.UA = fitted.UA;
            end
            % Same frozen Cycle 2-4 adsorption reference as Phases 4/12-16.
            p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);
            STEVE_DigitalTwin.config.validateParameters(p);

        end


        %% =================================================================
        % MISSION OVERVIEW
        % ==================================================================

        function overview = getMissionOverviewData(this)
            % Mission Overview and Architecture MUST read the same validated
            % configured parameters used by the actual cyclic model.
            % The prior defaultParameters() call silently discarded edits.
            p = this.getConfiguredCyclicParameters();
            draft = this.getConfigurationDataDraft();

            overview = struct();
            overview.source = ...
                'Current GUI configuration draft (basic parameter checks)';
            overview.scenarioLabel = draft.scenarioLabel;
            overview.isEdited = this.isConfigurationDraftEdited();
            [overview.resultStatus,overview.resultProvenance] = ...
                this.getOverviewResultStatus();

            overview.flowStdSLPM = ...
                p.adsorption.flowStdSLPM;


            overview.yCO2 = ...
                p.adsorption.yCO2_in;


            overview.CO2_percent = ...
                100 * p.adsorption.yCO2_in;


            overview.inletTemperature_K = ...
                p.adsorption.T_in;


            overview.inletPressure_Pa = ...
                p.adsorption.P_in;


            overview.inletPressure_kPa = ...
                p.adsorption.P_in / 1000;


            overview.adsorptionDuration_s = ...
                p.adsorption.duration;


            overview.adsorptionDuration_min = ...
                p.adsorption.duration / 60;


            overview.regenerationDuration_s = ...
                p.desorption.duration;


            overview.regenerationDuration_min = ...
                p.desorption.duration / 60;


            overview.targetTemperature_K = ...
                p.desorption.targetTemperature;


            overview.nominalPressureMax_mmHg = ...
                p.desorption.nominalPressureMax_mmHg;


            overview.bedLength_m = ...
                p.bed.length;


            overview.bedLength_in = ...
                p.bed.length / 0.0254;


            overview.bedInnerDiameter_m = ...
                p.bed.innerDiameter;


            overview.bedInnerDiameter_in = ...
                p.bed.innerDiameter / 0.0254;


            overview.sorbentMass_kg = ...
                p.bed.sorbentMass;


            overview.sorbentMass_g = ...
                1000 * p.bed.sorbentMass;


            overview.voidFraction = ...
                p.bed.voidFraction;


            overview.nAxialCells = ...
                p.numerics.nAxialCells;


            overview.nominalVacuumEffectiveness = ...
                p.fault.vacuumEffectivenessNominal;


            overview.parameters = ...
                p;

        end


        %% =================================================================
        % CURRENT CONFIGURATION SNAPSHOT
        % ==================================================================

        function draft = getConfigurationDataDraft(this)
            % Read-only snapshot for displays and regression checks.
            draft = this.ConfigurationDraft;
        end

        function edited = isConfigurationDraftEdited(this)
            % Compare user-editable values against the initial configuration.
            % The scenario preset is also an operator setting.
            base = this.buildDefaultConfigurationDraft();
            draft = this.ConfigurationDraft;
            keys = fieldnames(base);
            edited = false;
            for i = 1:numel(keys)
                key = keys{i};
                if ~isequaln(draft.(key),base.(key))
                    edited = true;
                    return;
                end
            end
        end

        %% =================================================================
        % OVERVIEW RESULT PROVENANCE (NO SOLVER EXECUTION)
        % ==================================================================

        function [label,description] = getOverviewResultStatus(this)
            % Never pretend that a stored result uses newly edited inputs.
            % Configuration edits invalidate the full-cycle/Explorer caches.
            label = 'No run loaded';
            description = 'No current result; click Run in an analysis tab';
            if isfield(this.FullCycleCache,'nominal')
                label = 'Full cycles saved';
                description = 'Completed simulation available in this session';
            elseif isfield(this.PackedBedCache,'ready') && ...
                    this.PackedBedCache.ready
                label = 'Explorer saved';
                description = 'Completed simulation available in this session';
            elseif ~isempty(this.LiveSession) && isvalid(this.LiveSession)
                state = this.LiveSession.getStatus();
                label = ['Live: ' char(state.status)];
                description = 'Recorded live session; check run settings';
            end
        end

        %% =================================================================
        % PACKED-BED EXPLORER
        % ==================================================================

        function data = getPackedBedExplorerData(this,request)
            % EXPLICIT-ONLY API. Reading existing results must never launch
            % a solver. Only request='run' may compute a new complete cycle.
            % Opening the workspace does not invoke this method.
            if nargin<2,request='existing';end
            assert(any(strcmp(request,{'run','existing'})), ...
                'STEVE:GUI:InvalidExplorerRequest', ...
                'Explorer request must be run or existing.');
            if strcmp(request,'existing') && isstruct(this.PackedBedCache) && ...
                    isfield(this.PackedBedCache,'ready') && this.PackedBedCache.ready
                data = this.PackedBedCache;
                return;
            end
            if strcmp(request,'existing')
                if ~(isstruct(this.FullCycleCache) && ...
                        isfield(this.FullCycleCache,'nominal'))
                    error('STEVE:GUI:NoExplorerResults', ...
                        ['No session results available. Click RUN NEW CYCLE, ' ...
                        'or run Full Cycle Analysis before loading.']);
                end
                study = this.FullCycleCache;
                if isfield(study,'selectedMode') && ...
                        strcmp(study.selectedMode,'Vacuum degraded')
                    res = study.degraded;
                else
                    res = study.nominal;
                end
                provenance = 'Explicitly loaded full-cycle session result';
            else
                % A new solve occurs ONLY after the operator clicks RUN.
                this.beginNewAnalysis('packed_bed');
                p = this.getConfiguredCyclicParameters();
                res = STEVE_DigitalTwin.model.cycleManager.runCycles(p,1, ...
                    'RegenerationMode','dynamic', ...
                    'AdsorptionTimeVector',(0:60:p.adsorption.duration).', ...
                    'DesorptionTimeVector',(0:60:p.desorption.duration).');
                provenance = 'Explicitly run 80+80 min dynamic cycle';
            end
            p = res.parameters;
            C = []; q = []; T = []; t = []; pr = []; modes = {};
            for k = 1:res.nCycles
                cy = res.cycles{k};
                ads = cy.adsorption; des = cy.desorption;
                offset = (k-1)*(p.adsorption.duration+p.desorption.duration);
                % A spatial snapshot every 10 minutes, plus both interfaces.
                ka = max(1,round(600/median(diff(ads.t))));
                kd = max(1,round(600/median(diff(des.t))));
                ia = unique([1:ka:numel(ads.t), numel(ads.t)]);
                id = unique([2:kd:numel(des.t), numel(des.t)]);
                C = [C,ads.C(:,ia),nan(size(des.q,1),numel(id))]; %#ok<AGROW>
                q = [q,ads.q(:,ia),des.q(:,id)]; %#ok<AGROW>
                T = [T,ads.T(:,ia),des.T(:,id)]; %#ok<AGROW>
                t = [t;offset+ads.t(ia);offset+p.adsorption.duration+des.t(id)]; %#ok<AGROW>
                pr = [pr;repmat(p.adsorption.P_in,numel(ia),1); ...
                    des.pressure_Pa(id)]; %#ok<AGROW>
                modes = [modes;repmat({'ADSORPTION'},numel(ia),1); ...
                    repmat({'DESORPTION'},numel(id),1)]; %#ok<AGROW>
            end
            data = struct('ready',true, ...
                'source',provenance, ...
                'mode',modes{1},'modes',{modes}, ...
                'numberOfCells',p.numerics.nAxialCells, ...
                't_s',t,'t_min',t/60,'z_m',res.cycles{1}.adsorption.z(:), ...
                'zNormalized',res.cycles{1}.adsorption.zNormalized(:), ...
                'C_mol_m3',C,'q_mol_kg',q,'T_K',T, ...
                'P_Pa',pr(1),'P_kPa',pr(1)/1000,'pressureHistory_Pa',pr, ...
                'Cin_mol_m3',res.cycles{1}.adsorption.Cin, ...
                'Cout_mol_m3',nan(numel(t),1), ...
                'normalizedOutlet',nan(numel(t),1), ...
                'snapshotCount',numel(t),'defaultSnapshotIndex',1, ...
                'pressureIsScalar',true,'regenerationCSpatialAvailable',false);
            this.PackedBedCache = data;
        end

        %% =================================================================
        % EXPLICIT WORKSPACE CACHES (never start a solver on read)
        % ==================================================================
        function beginNewAnalysis(this,kind)
            % A new explicit execution supersedes all session results from
            % earlier runs, including fault signatures and recorded live
            % history. Never blend results from different configurations.
            if this.isSimulationBusy()
                error('STEVE:GUI:SimulationBusy', ...
                    'Stop the running/paused simulation before starting a different analysis.');
            end
            this.stopLiveSimulation();
            this.PackedBedCache = struct();
            this.FullCycleCache = struct();
            this.SensitivityResultsCache = struct();
            this.FaultResultsCache = struct();
            this.ResultRevision = this.ResultRevision + 1;
            this.CurrentRunKind = char(string(kind));
        end

        function result = getCurrentFaultStudy(this)
            % This never starts the solver or loads archived Phase 17C data.
            result = this.FaultResultsCache;
        end

        function summary = getCurrentFaultStudySummary(this)
            % Lightweight report metadata; do not flatten entire ODE
            % trajectories into a nominally diagnostic CSV export.
            summary = struct('ready',false, ...
                'message','No explicitly run vacuum-fault study in this session.');
            if isfield(this.FaultResultsCache,'ready') && ...
                    this.FaultResultsCache.ready
                summary = rmfield(this.FaultResultsCache,'study');
                summary.scope = ...
                    'Predicted synthetic vacuum degradation; not measured faults';
            end
        end

        function clearCurrentFaultStudy(this)
            this.FaultResultsCache = struct();
        end

        function revision = getResultRevision(this)
            revision = this.ResultRevision;
        end

        function kind = getCurrentRunKind(this)
            kind = this.CurrentRunKind;
        end

        function clearPackedBedExplorerCache(this)
            this.PackedBedCache = struct();
        end

        function clearFullCycleComparisonCache(this)
            % Called when Full Cycle Analysis inputs change, so the
            % Explorer cannot silently reuse trajectories from old inputs.
            this.FullCycleCache = struct();
            this.PackedBedCache = struct();
            this.FaultResultsCache = struct();
        end

        function saveSensitivityResults(this,data)
            assert(isstruct(data) && isfield(data,'ready') && data.ready, ...
                'STEVE:GUI:IncompleteSensitivity', ...
                'Only completed sensitivity results may be cached.');
            this.SensitivityResultsCache = struct( ...
                'ready',true,'data',data,'savedAt',datestr(now,31));
        end

        function payload = getSavedSensitivityResults(this)
            payload = this.SensitivityResultsCache;
        end

        function clearSavedSensitivityResults(this)
            this.SensitivityResultsCache = struct();
        end

        %% =================================================================
        % CONFIGURATION DATA
        % ==================================================================

        function data = getConfigurationData(this)

            if isempty(fieldnames(this.ConfigurationDraft))

                this.ConfigurationDraft = ...
                    this.buildDefaultConfigurationDraft();

            end


            p = ...
                this.getDefaultParameters();


            % Show the coefficients that are used by the live cyclic
            % session, rather than the earlier standalone adsorption
            % calibration. Preserve the latter separately for traceability.
            calibrated = ...
                this.getConfiguredCyclicParameters();

            adsorptionLegacy = ...
                this.getConfiguredAdsorptionParameters();


            data = struct();


            data.source = ...
                'STEVE_App.services.BackendService.getConfiguredCyclicParameters';

            data.modelProvenance = ...
                'Active live cyclic model; legacy adsorption fit retained separately';

            data.legacyAdsorptionModel = adsorptionLegacy.model;


            data.draft = ...
                this.ConfigurationDraft;


            data.scenarios = ...
                this.getScenarioCatalog();


            data.activeScenario = ...
                this.getActiveScenario();


            data.effectiveHeaterPower_W = ...
                this.getDraftEffectiveHeaterPower();


            %% -------------------------------------------------------------
            % Locked physical testbed data
            % --------------------------------------------------------------

            data.reference = struct();


            data.reference.bedLength_m = ...
                p.bed.length;


            data.reference.bedInnerDiameter_m = ...
                p.bed.innerDiameter;


            data.reference.sorbentMass_kg = ...
                p.bed.sorbentMass;


            data.reference.sorbentMass_g = ...
                1000 * p.bed.sorbentMass;


            data.reference.voidFraction = ...
                p.bed.voidFraction;


            data.reference.sorbentDensity_kg_m3 = ...
                p.bed.sorbentDensity;


            data.reference.sorbentType = ...
                p.bed.sorbentType;


            data.reference.targetTemperature_K = ...
                p.desorption.targetTemperature;


            data.reference.nominalPressureMax_mmHg = ...
                p.desorption.nominalPressureMax_mmHg;


            data.reference.facilityNominalHeaterPower_W = ...
                p.desorption.nominalHeaterPower;


            data.reference.effectiveNominalHeaterPower_W = ...
                15.48460158;


            %% -------------------------------------------------------------
            % Calibrated model data
            % --------------------------------------------------------------

            data.calibrated = struct();


            data.calibrated.qSaturation_mol_kg = ...
                calibrated.model.qSaturation;


            data.calibrated.langmuirBref = ...
                calibrated.model.langmuirBref;


            data.calibrated.langmuirTref_K = ...
                calibrated.model.langmuirTref;


            data.calibrated.kLDF_s_inv = ...
                calibrated.model.kLDF;


            data.calibrated.heatAdsorption_J_mol = ...
                calibrated.model.heatAdsorption;


            data.calibrated.sorbentCp_J_kgK = ...
                calibrated.model.sorbentCp;


            data.calibrated.gasCpMolar_J_molK = ...
                calibrated.model.gasCpMolar;


            data.calibrated.wallThermalCapacitance_J_K = ...
                calibrated.model.wallThermalCapacitance;


            data.calibrated.UA_W_K = ...
                calibrated.model.UA;


            data.calibrated.heaterEfficiency = ...
                calibrated.model.heaterEfficiency;


            data.calibrated.nominalPumpSpeed_m3_s = ...
                calibrated.model.nominalPumpSpeed;


            data.rawModel = ...
                p.model;


            %% -------------------------------------------------------------
            % Classification
            % --------------------------------------------------------------

            data.classification = struct();


            data.classification.normalUserControls = ...
                { ...
                'flowStdSLPM', ...
                'inletCO2_percent', ...
                'inletTemperature_K', ...
                'inletPressure_kPa', ...
                'adsorptionDuration_min', ...
                'regenerationDuration_min' ...
                };


            data.classification.scenarioControls = ...
                { ...
                'vacuumEffectiveness', ...
                'heaterEffectiveness' ...
                };


            data.classification.advancedControls = ...
                { ...
                'nAxialCells' ...
                };


            data.classification.locked = ...
                { ...
                'bed geometry', ...
                'sorbent properties', ...
                'calibrated adsorption parameters', ...
                'calibrated thermal parameters', ...
                'nominal pump speed' ...
                };

        end


        %% =================================================================
        % CONFIGURATION EDIT
        % ==================================================================

        function result = setConfigurationValue( ...
            this, ...
            key, ...
            value)

            result = struct();

            if this.isSimulationBusy()

                result.success = false;

                result.message = ...
                    ['Configuration cannot be changed while a simulation ' ...
                     'is running or paused.'];

                return;

            end


            result.success = ...
                false;


            result.message = ...
                'Configuration value rejected.';


            if ...
                    ~isnumeric(value) ...
                    || ...
                    ~isscalar(value) ...
                    || ...
                    ~isfinite(value)

                result.message = ...
                    'Configuration value must be a finite scalar.';

                return;

            end


            switch key

                case 'flowStdSLPM'

                    valid = ...
                        value > 0 ...
                        && ...
                        value <= 50;


                    message = ...
                        'Flow must be greater than 0 and <= 50 SLPM.';


                case 'inletCO2_percent'

                    valid = ...
                        value >= 0 ...
                        && ...
                        value <= 10;


                    message = ...
                        'Inlet CO2 must be between 0 and 10 %.';


                case 'inletTemperature_K'

                    valid = ...
                        value >= 200 ...
                        && ...
                        value <= 400;


                    message = ...
                        'Inlet temperature must be between 200 and 400 K.';


                case 'inletPressure_kPa'

                    valid = ...
                        value >= 50 ...
                        && ...
                        value <= 200;


                    message = ...
                        'Inlet pressure must be between 50 and 200 kPa.';


                case 'adsorptionDuration_min'

                    valid = ...
                        value > 0 ...
                        && ...
                        value <= 240;


                    message = ...
                        'Adsorption duration must be > 0 and <= 240 min.';


                case 'regenerationDuration_min'

                    valid = ...
                        value > 0 ...
                        && ...
                        value <= 240;


                    message = ...
                        'Regeneration duration must be > 0 and <= 240 min.';


                case 'vacuumEffectiveness'

                    valid = ...
                        value > 0 ...
                        && ...
                        value <= 1;


                    message = ...
                        'Vacuum effectiveness must be > 0 and <= 1.';


                case 'heaterEffectiveness'

                    valid = ...
                        value > 0 ...
                        && ...
                        value <= 1;


                    message = ...
                        'Heater effectiveness must be > 0 and <= 1.';


                case 'nAxialCells'

                    valid = ...
                        value >= 2 ...
                        && ...
                        value <= 100 ...
                        && ...
                        abs(value-round(value)) < 1e-12;


                    message = ...
                        'Axial-cell count must be an integer from 2 to 100.';


                otherwise

                    result.message = ...
                        ['Unknown or locked configuration key: ' key];


                    return;

            end


            if ~valid

                result.message = ...
                    message;


                return;

            end


            this.ConfigurationDraft.(key) = ...
                value;


            %% -------------------------------------------------------------
            % Manual fault edits become CUSTOM
            % --------------------------------------------------------------

            if ...
                    strcmp(key,'vacuumEffectiveness') ...
                    || ...
                    strcmp(key,'heaterEffectiveness')

                this.ConfigurationDraft.scenarioKey = ...
                    'custom';


                this.ConfigurationDraft.scenarioLabel = ...
                    'Custom';

            end


            result.success = ...
                true;


            this.PackedBedCache = struct();
            this.FullCycleCache = struct();
            this.SensitivityResultsCache = struct();
            this.FaultResultsCache = struct();
            this.stopLiveSimulation();
            this.ResultRevision = this.ResultRevision + 1;
            this.CurrentRunKind = 'none';

            result.message = ...
                'Configuration draft updated.';

            notify(this,'ConfigurationChanged');
        end


        %% =================================================================
        % RESET CONFIGURATION
        % ==================================================================

        function resetConfigurationDraft(this)

            if this.isSimulationBusy()

                return;

            end

            this.PackedBedCache = struct();
            this.FullCycleCache = struct();
            this.SensitivityResultsCache = struct();
            this.FaultResultsCache = struct();
            this.stopLiveSimulation();
            this.ResultRevision = this.ResultRevision + 1;
            this.CurrentRunKind = 'none';
            this.ConfigurationDraft = ...
                this.buildDefaultConfigurationDraft();

            notify(this,'ConfigurationChanged');
        end


        %% =================================================================
        % EXPORT DRAFT
        % ==================================================================

        function p = getConfiguredDraftParameters(this)

            p = ...
                this.getDefaultParameters();


            d = ...
                this.ConfigurationDraft;


            p.adsorption.flowStdSLPM = ...
                d.flowStdSLPM;


            % Preserve the specified O2:N2 carrier-gas ratio whenever
            % the user adjusts the inlet CO2 percentage. The previous
            % code changed only CO2, leaving sum(y) ~= 1 and causing
            % validateParameters() to reject every nondefault CO2 value.
            carrierFraction = ...
                p.adsorption.yO2_in + p.adsorption.yN2_in;

            carrierO2Share = ...
                p.adsorption.yO2_in / carrierFraction;

            p.adsorption.yCO2_in = ...
                d.inletCO2_percent / 100;

            p.adsorption.yO2_in = ...
                (1 - p.adsorption.yCO2_in) * carrierO2Share;

            p.adsorption.yN2_in = ...
                1 - p.adsorption.yCO2_in - p.adsorption.yO2_in;


            p.adsorption.T_in = ...
                d.inletTemperature_K;


            p.adsorption.P_in = ...
                d.inletPressure_kPa * 1000;


            p.adsorption.duration = ...
                d.adsorptionDuration_min * 60;


            p.desorption.duration = ...
                d.regenerationDuration_min * 60;


            p.numerics.nAxialCells = ...
                round(d.nAxialCells);


            p.numerics.adsorptionDuration = ...
                p.adsorption.duration;


            p.numerics.desorptionDuration = ...
                p.desorption.duration;


            p.numerics.fullCycleDuration = ...
                p.adsorption.duration ...
                + ...
                p.desorption.duration;


            p.fault.vacuumEffectivenessNominal = ...
                d.vacuumEffectiveness;


            configured = ...
                this.getConfiguredAdsorptionParameters();


            p.model = ...
                configured.model;


            STEVE_DigitalTwin.config.validateParameters(p);

        end


        %% =================================================================
        % HEATER EFFECTIVE POWER
        % ==================================================================

        function value = getDraftEffectiveHeaterPower(this)

            nominalEffectivePower_W = ...
                15.48460158;


            value = ...
                nominalEffectivePower_W ...
                * ...
                this.ConfigurationDraft.heaterEffectiveness;

        end


        %% =================================================================
        % SCENARIO CATALOG
        % ==================================================================

        function catalog = getScenarioCatalog(~)

            catalog = struct( ...
                'key',{}, ...
                'label',{}, ...
                'vacuumEffectiveness',{}, ...
                'heaterEffectiveness',{}, ...
                'verifiedReference',{}, ...
                'description',{});


            %% -------------------------------------------------------------
            % Nominal
            % --------------------------------------------------------------

            catalog(1).key = ...
                'nominal';


            catalog(1).label = ...
                'Nominal';


            catalog(1).vacuumEffectiveness = ...
                1.0;


            catalog(1).heaterEffectiveness = ...
                1.0;


            catalog(1).verifiedReference = ...
                true;


            catalog(1).description = ...
                ['Historical nominal simulation reference. Vacuum and heater ' ...
                 'effectiveness are both unity.'];


            %% -------------------------------------------------------------
            % Vacuum degradation
            % --------------------------------------------------------------

            catalog(2).key = ...
                'vacuum_degradation';


            catalog(2).label = ...
                'Vacuum Degradation';


            catalog(2).vacuumEffectiveness = ...
                0.733905;


            catalog(2).heaterEffectiveness = ...
                1.0;


            catalog(2).verifiedReference = ...
                true;


            catalog(2).description = ...
                ['Historical Phase 17C simulated vacuum-degradation reference. ' ...
                 'alpha_v = 0.733905 with nominal heater effectiveness.'];


            %% -------------------------------------------------------------
            % Heater degradation
            % --------------------------------------------------------------

            catalog(3).key = ...
                'heater_degradation';


            catalog(3).label = ...
                'Heater Degradation';


            catalog(3).vacuumEffectiveness = ...
                1.0;


            catalog(3).heaterEffectiveness = ...
                0.95;


            catalog(3).verifiedReference = ...
                true;


            catalog(3).description = ...
                ['Historical simulated Phase 17C 95-percent heater-degradation ' ...
                 'reference. Vacuum effectiveness remains nominal.'];


            %% -------------------------------------------------------------
            % Combined degradation
            % --------------------------------------------------------------

            catalog(4).key = ...
                'combined_degradation';


            catalog(4).label = ...
                'Combined Degradation';


            catalog(4).vacuumEffectiveness = ...
                0.733905;


            catalog(4).heaterEffectiveness = ...
                0.95;


            catalog(4).verifiedReference = ...
                false;


            catalog(4).description = ...
                ['Configuration and diagnostic state only. The ' ...
                 'simultaneous vacuum-plus-heater physical case has ' ...
                 'not yet been independently validated as a long-run ' ...
                 'Phase 17C reference.'];


            %% -------------------------------------------------------------
            % Custom
            % --------------------------------------------------------------

            catalog(5).key = ...
                'custom';


            catalog(5).label = ...
                'Custom';


            catalog(5).vacuumEffectiveness = ...
                NaN;


            catalog(5).heaterEffectiveness = ...
                NaN;


            catalog(5).verifiedReference = ...
                false;


            catalog(5).description = ...
                ['User-defined vacuum and heater effectiveness values. ' ...
                 'Custom configurations are not automatically verified ' ...
                 'references.'];

        end


        %% =================================================================
        % APPLY SCENARIO PRESET
        % ==================================================================

        function result = applyScenarioPreset( ...
            this, ...
            scenarioKey)

            result = struct();


            if this.isSimulationBusy()

                result.success = ...
                    false;


                result.message = ...
                    ['Scenario presets cannot be changed while a ' ...
                     'simulation is running or paused.'];


                result.scenario = ...
                    struct();


                return;

            end


            result.success = ...
                false;


            result.message = ...
                'Scenario preset was not applied.';


            result.scenario = ...
                struct();


            catalog = ...
                this.getScenarioCatalog();


            index = ...
                find( ...
                    strcmp( ...
                        {catalog.key}, ...
                        scenarioKey), ...
                    1, ...
                    'first');


            if isempty(index)

                result.message = ...
                    ['Unknown scenario preset: ' scenarioKey];


                return;

            end


            scenario = ...
                catalog(index);

            % A valid operator scenario selection supersedes earlier run data.
            this.PackedBedCache = struct();
            this.FullCycleCache = struct();
            this.SensitivityResultsCache = struct();
            this.FaultResultsCache = struct();
            this.stopLiveSimulation();
            this.ResultRevision = this.ResultRevision + 1;
            this.CurrentRunKind = 'none';

            %% -------------------------------------------------------------
            % Custom preserves current values
            % --------------------------------------------------------------

            if strcmp(scenario.key,'custom')

                this.ConfigurationDraft.scenarioKey = ...
                    'custom';


                this.ConfigurationDraft.scenarioLabel = ...
                    'Custom';


                result.success = ...
                    true;


                result.message = ...
                    'Custom scenario mode enabled.';


                result.scenario = ...
                    scenario;

                notify(this,'ConfigurationChanged');
                return;

            end


            %% -------------------------------------------------------------
            % Apply preset
            % --------------------------------------------------------------

            this.ConfigurationDraft.vacuumEffectiveness = ...
                scenario.vacuumEffectiveness;


            this.ConfigurationDraft.heaterEffectiveness = ...
                scenario.heaterEffectiveness;


            this.ConfigurationDraft.scenarioKey = ...
                scenario.key;


            this.ConfigurationDraft.scenarioLabel = ...
                scenario.label;


            result.success = ...
                true;


            result.scenario = ...
                scenario;


            if scenario.verifiedReference

                result.message = ...
                    ['Verified reference preset applied: ' ...
                     scenario.label];

            else

                result.message = ...
                    ['Configuration preset applied: ' ...
                     scenario.label ...
                     '. This is not a validated simultaneous-fault ' ...
                     'reference.'];

            end

            notify(this,'ConfigurationChanged');
        end


        %% =================================================================
        % ACTIVE SCENARIO
        % ==================================================================

        function scenario = getActiveScenario(this)

            catalog = ...
                this.getScenarioCatalog();


            key = ...
                this.ConfigurationDraft.scenarioKey;


            index = ...
                find( ...
                    strcmp( ...
                        {catalog.key}, ...
                        key), ...
                    1, ...
                    'first');


            if isempty(index)

                scenario = ...
                    catalog(end);


                return;

            end


            scenario = ...
                catalog(index);


            if strcmp(scenario.key,'custom')

                scenario.vacuumEffectiveness = ...
                    this.ConfigurationDraft.vacuumEffectiveness;


                scenario.heaterEffectiveness = ...
                    this.ConfigurationDraft.heaterEffectiveness;

            end

        end


        %% =================================================================
        % PHASE 17D-5 - CYCLIC RUNTIME PARAMETERS
        % ==================================================================

        function p = getConfiguredCyclicParameters(this)

            p = ...
                this.getConfiguredDraftParameters();


            % Frozen Phase 17C effective cyclic parameter set. Both
            % runtime adapters now receive this identical parameter model.
            % This avoids silent phase-dependent changes to sorption
            % enthalpy, affinity, thermal loss, and adsorption kinetics.
            % Revalidate the combined calibration before calling it a
            % verified experimental prediction.

            p.model.qSaturation = ...
                20.0;


            p.model.langmuirBref = ...
                8.78915717e-3;


            p.model.langmuirTref = ...
                294.0;


            p.model.kLDF = ...
                1.53241493e-5;


            p.model.heatAdsorption = ...
                70000;


            p.model.kLDFTref = ...
                294.0;


            p.model.kLDFActivationEnergy = ...
                0;


            p.model.sorbentCp = ...
                900;


            p.model.gasCpMolar = ...
                29.1;


            p.model.wallThermalCapacitance = ...
                40;


            p.model.UA = ...
                0.08136885;


            p.model.nominalPumpSpeed = ...
                1.02457554e-5;


            p.model.heaterEfficiency = ...
                1.0;


            % Apply the identical physical parameters fitted on nominal
            % cycles, if a real current-session calibration was performed.
            if isfield(this.NominalCalibration,'calibratedParameters')
                fitted = this.NominalCalibration.calibratedParameters.model;
                for key = {'qSaturation','langmuirBref','kLDF'}
                    % Sorption-only calibration MUST NOT overwrite the
                    % independently defined Phase 13 thermal/vacuum model.
                    name = key{1};
                    p.model.(name) = fitted.(name);
                end
            end
            % Same frozen Cycle 2-4 adsorption reference as Phases 4/12-16.
            p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);
            STEVE_DigitalTwin.config.validateParameters(p);

        end


        %% =================================================================
        % CALIBRATE ON NOMINAL MERGED CSV; VALIDATE ON HELD-OUT CYCLES
        % ==================================================================
        function study = calibrateNominalFromMerged(this, varargin) %#ok<INUSD>
            % Unified conditional calibration uses the SAME Cycle 2-4 data
            % and qS=2 candidate as Phases 4/11/12, not a separate qS=20
            % optimizer or an unverified fault CSV. Method name retained for
            % UI/API compatibility with previous project releases.
            this.PackedBedCache = struct();
            this.FullCycleCache = struct();
            this.SensitivityResultsCache = struct();
            this.FaultResultsCache = struct();
            study = STEVE_DigitalTwin.calibration.buildCapacityInformedReference( ...
                this.ProjectFolder);
            this.NominalCalibration = study;
            this.ExperimentalCycleCache = struct();
        end

        function status = getNominalCalibrationStatus(this)
            availableInSession = isfield(this.NominalCalibration,'calibratedParameters');
            sharedFile = fullfile(this.ProjectFolder,'nominal_adsorption_reference.mat');
            status = struct('available',availableInSession || isfile(sharedFile), ...
                'source','','holdoutRMSE',[]);
            if availableInSession
                status.source = this.NominalCalibration.sourceFile;
                status.holdoutRMSE = this.NominalCalibration.holdoutGlobalRMSE;
            elseif isfile(sharedFile)
                shared = load(sharedFile,'nominalAdsorptionReference');
                if isfield(shared,'nominalAdsorptionReference')
                    status.source = shared.nominalAdsorptionReference.sourceFile;
                    status.holdoutRMSE = ...
                        shared.nominalAdsorptionReference.holdoutGlobalRMSE;
                end
            end
        end

        %% =================================================================
        % PHYSICS-BASED VACUUM FAULT STUDY (NO FAULT CSV)
        % ==================================================================
        function study = runPhysicsVacuumFault(this, numberOfCycles, ...
                alphaVacuum, onsetCycle, varargin)
            % No older fault result may survive an explicit rerun or failure.
            this.beginNewAnalysis('vacuum_fault');
            % Reuse current scenario parameters. These historically frozen
            % coefficients are NOT yet independently calibrated/validated
            % against the newly authorized merged dataset.
            p = this.getConfiguredCyclicParameters();
            % Preserve the configured (possibly calibrated) heater efficiency.
            % The fault runner changes only pump effectiveness between runs.
            study = STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
                p, numberOfCycles, alphaVacuum, onsetCycle, varargin{:});
            study.calibrationStatus = ...
                'Shared Cycle 2-4 adsorption fit; regeneration/fault results not experimentally validated';
            if isfield(this.NominalCalibration,'calibratedParameters')
                study.calibrationStatus = ...
                    'Conditional adsorption fit on nominal 20220122.csv Cycles 2-4, heldout 5-7; regeneration not revalidated';
                study.nominalEvidence = struct( ...
                    'source',this.NominalCalibration.sourceFile, ...
                    'calibrationCycles',[2 3 4], ...
                    'validationCycles',[5 6 7], ...
                    'holdoutRMSE',this.NominalCalibration.holdoutGlobalRMSE);
            end
            % Publish only after a successful physical simulated fault run.
            beta = study.provenance.heaterEffectivenessMultiplier;
            if alphaVacuum < 1 || beta < 1
                this.FaultResultsCache = struct('ready',true, ...
                    'study',study,'alpha',alphaVacuum,'beta',beta, ...
                    'onset',onsetCycle,'cycles',numberOfCycles, ...
                    'revision',this.ResultRevision, ...
                    'source','explicit model-generated fault comparison');
            end
        end

        %% =================================================================
        % FULL CYCLE ANALYSIS (independent from live preview)
        % ==================================================================
        function study = runCompleteCycleComparison(this,n,alpha,onset,duration,pumpScale,heaterEfficiency)
            validateattributes(n,{'numeric'},{'scalar','integer','>=',1,'<=',25});
            validateattributes(onset,{'numeric'},{'scalar','integer','>=',1,'<=',n});
            validateattributes(duration,{'numeric'},{'scalar','integer','>=',1,'<=',25});
            validateattributes(pumpScale,{'numeric'},{'scalar','real','finite','>',0});
            validateattributes(heaterEfficiency,{'numeric'},{'scalar','real','finite','>=',0,'<=',1});
            this.beginNewAnalysis('full_cycle');
            p = this.getConfiguredCyclicParameters();
            if abs(p.adsorption.duration-4800)>1e-8 || ...
                    abs(p.desorption.duration-4800)>1e-8
                error('STEVE:GUI:FullCycleDuration', ...
                    'Full Cycle Analysis requires configured durations 80+80 minutes.');
            end
            p.model.nominalPumpSpeed = p.model.nominalPumpSpeed*pumpScale;
            p.model.heaterEfficiency = heaterEfficiency;
            % Authoritative dynamic solver in both runs: 10-s output cadence.
            % Independent ODE adaptive integration occurs between samples.
            study = STEVE_DigitalTwin.analysis.fault.runPhysicsVacuumFault( ...
                p,n,alpha,onset,'FaultDurationCycles',duration, ...
                'AdsorptionTimeVector',(0:10:p.adsorption.duration).', ...
                'DesorptionTimeVector',(0:10:p.desorption.duration).');
            study.selectedMode = 'Nominal';
            if alpha < 1, study.selectedMode = 'Vacuum degraded'; end
            study.scope = ['Modeled boundary repressurization; synthetic pump fault. ' ...
                'Not experimentally validated.'];
            this.FullCycleCache = study;
            this.PackedBedCache = struct();
            if alpha < 1
                this.FaultResultsCache = struct('ready',true, ...
                    'study',study,'alpha',alpha,'onset',onset, ...
                    'cycles',n,'revision',this.ResultRevision, ...
                    'source','explicit full cycle degraded-vacuum comparison');
            end
        end

        %% =================================================================
        % PHASE 17D-5 - START LIVE SIMULATION
        % ==================================================================

        function result = startLiveSimulation( ...
            this, ...
            numberOfCycles)

            % A new live execution supersedes all earlier run histories.
            % Reset is performed after the busy check below.

            if nargin < 2 || isempty(numberOfCycles)

                numberOfCycles = ...
                    1;

            end


            validateattributes( ...
                numberOfCycles, ...
                {'numeric'}, ...
                {'scalar','integer','positive','finite','<=',100});


            result = ...
                struct();


            result.success = ...
                false;


            result.message = ...
                'Live simulation was not started.';


            if this.isSimulationBusy()

                result.message = ...
                    'A simulation is already running or paused.';


                return;

            end


            try

                this.beginNewAnalysis('live');
                p = ...
                    this.getConfiguredCyclicParameters();


                cycle = ...
                    this.getExperimentalCycle2();


                activeScenario = ...
                    this.getActiveScenario();


                effectiveHeaterPower_W = ...
                    this.getDraftEffectiveHeaterPower();


                this.LiveSession = ...
                    STEVE_App.services.LiveSimulationSession( ...
                        p, ...
                        cycle, ...
                        activeScenario.label, ...
                        this.ConfigurationDraft.vacuumEffectiveness, ...
                        effectiveHeaterPower_W, ...
                        this.ConfigurationDraft.heaterEffectiveness, ...
                        numberOfCycles);


                this.LiveSession.start();


                result.success = ...
                    true;


                result.message = ...
                    ['Live simulation started: ' ...
                     activeScenario.label];


                result.status = ...
                    this.LiveSession.getStatus();

            catch ME

                this.LiveSession = ...
                    [];


                result.errorIdentifier = ...
                    ME.identifier;


                result.errorMessage = ...
                    ME.message;


                result.message = ...
                    ['Unable to start live simulation: ' ...
                     ME.message];

            end

        end


        %% =================================================================
        % PHASE 17D-5 - PAUSE / RESUME / STOP
        % ==================================================================

        function result = pauseLiveSimulation(this)

            result = ...
                struct( ...
                    'success',false, ...
                    'message','No live simulation exists.');


            if ...
                    isempty(this.LiveSession) ...
                    || ...
                    ~isvalid(this.LiveSession)

                return;

            end


            this.LiveSession.pause();


            result.success = ...
                true;


            result.message = ...
                'Live simulation paused.';


            result.status = ...
                this.LiveSession.getStatus();

        end


        function result = resumeLiveSimulation(this)

            result = ...
                struct( ...
                    'success',false, ...
                    'message','No live simulation exists.');


            if ...
                    isempty(this.LiveSession) ...
                    || ...
                    ~isvalid(this.LiveSession)

                return;

            end


            this.LiveSession.resume();


            result.success = ...
                true;


            result.message = ...
                'Live simulation resumed.';


            result.status = ...
                this.LiveSession.getStatus();

        end


        function result = stopLiveSimulation(this)

            result = ...
                struct();


            result.success = ...
                true;


            result.message = ...
                'Live simulation stopped and runtime state cleared.';


            if ~isempty(this.LiveSession)

                try

                    if isvalid(this.LiveSession)

                        delete(this.LiveSession);

                    end

                catch
                end

            end


            this.LiveSession = ...
                [];

        end


        %% =================================================================
        % PHASE 17D-5 - STEP LIVE SIMULATION
        % ==================================================================

        function result = stepLiveSimulation( ...
            this, ...
            dt_s)

            if nargin < 2 || isempty(dt_s)

                dt_s = ...
                    60;

            end


            if ...
                    isempty(this.LiveSession) ...
                    || ...
                    ~isvalid(this.LiveSession)

                result = ...
                    this.getSimulationStatus();


                return;

            end


            result = ...
                this.LiveSession.step(dt_s);

        end


        %% =================================================================
        % PHASE 17D-5 - LIVE STATUS
        % ==================================================================

        function status = getSimulationStatus(this)

            if ...
                    isempty(this.LiveSession) ...
                    || ...
                    ~isvalid(this.LiveSession)

                active = ...
                    this.getActiveScenario();


                status = ...
                    struct();


                status.initialized = ...
                    false;


                status.status = ...
                    'IDLE';


                status.scenarioLabel = ...
                    active.label;


                status.mode = ...
                    'IDLE';


                status.runtimeCycleIndex = ...
                    0;


                status.displayCycleIndex = ...
                    0;


                status.numberOfCycles = ...
                    0;


                status.completedCycles = ...
                    0;


                status.currentTime_s = ...
                    0;


                status.totalTime_s = ...
                    0;


                status.progress = ...
                    0;


                status.modeElapsedTime_s = ...
                    0;


                status.vacuumEffectiveness = ...
                    this.ConfigurationDraft.vacuumEffectiveness;


                status.heaterEffectiveness = ...
                    this.ConfigurationDraft.heaterEffectiveness;


                status.effectiveHeaterPower_W = ...
                    this.getDraftEffectiveHeaterPower();


                status.lastTransition = ...
                    'NONE';


                status.state = ...
                    struct();


                return;

            end


            status = ...
                this.LiveSession.getStatus();

        end


        function tf = isSimulationBusy(this)

            tf = ...
                false;


            if isempty(this.LiveSession)

                return;

            end


            try

                if ~isvalid(this.LiveSession)

                    return;

                end


                status = ...
                    this.LiveSession.getStatus();


                tf = ...
                    strcmp(status.status,'RUNNING') ...
                    || ...
                    strcmp(status.status,'PAUSED');

            catch

                tf = ...
                    false;

            end

        end


        %% =================================================================
        % PHASE 17D-5 - LIVE PACKED-BED STATE
        % ==================================================================

        function data = getLivePackedBedExplorerData(this)

            if ...
                    isempty(this.LiveSession) ...
                    || ...
                    ~isvalid(this.LiveSession)

                data = ...
                    struct();


                data.ready = ...
                    false;


                data.live = ...
                    false;


                return;

            end


            data = ...
                this.LiveSession.getLivePackedBedData();

        end


        function history = getLiveSimulationHistory(this)

            if ...
                    isempty(this.LiveSession) ...
                    || ...
                    ~isvalid(this.LiveSession)

                history = ...
                    struct();


                return;

            end


            history = ...
                this.LiveSession.getHistory();

        end


        %% =================================================================
        % PHASE 17D-6 - SIMULATION RESULTS DATA
        % ==================================================================

        function data = getSimulationResultsData(this)

            data = ...
                struct();


            data.ready = ...
                false;


            data.message = ...
                'No live simulation history is currently available.';


            if ...
                    isempty(this.LiveSession) ...
                    || ...
                    ~isvalid(this.LiveSession)

                return;

            end


            history = ...
                this.LiveSession.getHistory();


            if ...
                    ~isstruct(history) ...
                    || ...
                    ~isfield(history,'time_s') ...
                    || ...
                    isempty(history.time_s)

                data.message = ...
                    ['The active simulation has not recorded any ' ...
                     'runtime samples.'];


                return;

            end


            status = ...
                this.LiveSession.getStatus();


            p = ...
                this.LiveSession.Parameters;


            time_s = ...
                history.time_s(:);


            nSamples = ...
                numel(time_s);


            modes = ...
                history.mode(:);


            cycleIndex = ...
                history.cycleIndex(:);


            meanLoading = ...
                history.meanLoading_mol_kg(:);


            meanTemperature = ...
                history.meanTemperature_K(:);


            pressure_Pa = ...
                history.pressure_Pa(:);


            pressure_mmHg = ...
                history.pressure_mmHg(:);


            nCO2_mol = ...
                history.nCO2_mol(:);


            %% -------------------------------------------------------------
            % Reconstruct directly recorded spatial matrices.
            %
            % These are not interpolated states. Each column corresponds to
            % an actual recorded runtime state from LiveSimulationSession.
            % --------------------------------------------------------------

            nCells = ...
                numel(history.q_mol_kg{1});


            C = ...
                NaN(nCells,nSamples);


            q = ...
                NaN(nCells,nSamples);


            T = ...
                NaN(nCells,nSamples);


            CSpatialAvailable = ...
                false(nSamples,1);


            outletCellCO2 = ...
                NaN(nSamples,1);


            for k = 1:nSamples

                qk = ...
                    history.q_mol_kg{k}(:);


                Tk = ...
                    history.T_K{k}(:);


                Ck = ...
                    history.C_mol_m3{k}(:);


                q(:,k) = ...
                    qk;


                T(:,k) = ...
                    Tk;


                % The regeneration adapter does not independently propagate
                % C(z). Never expose the carried adsorption concentration as
                % a regeneration concentration profile.

                if strcmp(modes{k},'ADSORPTION')

                    C(:,k) = ...
                        Ck;


                    CSpatialAvailable(k) = ...
                        true;


                    if ~isempty(Ck)

                        outletCellCO2(k) = ...
                            Ck(end);

                    end

                end

            end


            %% -------------------------------------------------------------
            % Include exact adsorption terminal state at transition
            % -------------------------------------------------------------

            transitionToRegen = ...
                false(nSamples,1);


            for k = 2:nSamples

                transitionToRegen(k) = ...
                    strcmp( ...
                        modes{k-1}, ...
                        'ADSORPTION') ...
                    && ...
                    strcmp( ...
                        modes{k}, ...
                        'REGENERATION');


                if transitionToRegen(k)

                    Ck = ...
                        history.C_mol_m3{k}(:);


                    if ...
                            ~isempty(Ck) ...
                            && ...
                            all(isfinite(Ck))

                        outletCellCO2(k) = ...
                            Ck(end);

                    end

                end

            end


            adsorptionMask = ...
                strcmp( ...
                    modes, ...
                    'ADSORPTION') ...
                | ...
                transitionToRegen;


            regenerationMask = ...
                strcmp( ...
                    modes, ...
                    'REGENERATION');


            %% -------------------------------------------------------------
            % Inlet concentration used by validated adsorption model
            % -------------------------------------------------------------

            Cin_mol_m3 = ...
                p.adsorption.yCO2_in ...
                * ...
                p.adsorption.P_in ...
                / ...
                ( ...
                p.constants.R ...
                * ...
                p.adsorption.T_in ...
                );


            normalizedOutlet = ...
                NaN(nSamples,1);


            removalEfficiency_percent = ...
                NaN(nSamples,1);


            if Cin_mol_m3 > 0

                normalizedOutlet(adsorptionMask) = ...
                    outletCellCO2(adsorptionMask) ...
                    / ...
                    Cin_mol_m3;


                removalEfficiency_percent(adsorptionMask) = ...
                    100 ...
                    * ...
                    ( ...
                    1 ...
                    - ...
                    normalizedOutlet(adsorptionMask) ...
                    );

            end


            %% -------------------------------------------------------------
            % Cycle-boundary results
            % -------------------------------------------------------------

            maxCycleCandidate = ...
                max( ...
                    [ ...
                    status.numberOfCycles, ...
                    max(cycleIndex), ...
                    1 ...
                    ]);


            cycleNumber = ...
                (1:maxCycleCandidate).';


            qAdsEnd = ...
                NaN(maxCycleCandidate,1);


            qRegEnd = ...
                NaN(maxCycleCandidate,1);


            TAdsEnd = ...
                NaN(maxCycleCandidate,1);


            TRegEnd = ...
                NaN(maxCycleCandidate,1);


            PRegEnd_mmHg = ...
                NaN(maxCycleCandidate,1);


            adsorptionEndTime_s = ...
                NaN(maxCycleCandidate,1);


            regenerationEndTime_s = ...
                NaN(maxCycleCandidate,1);


            for k = 2:nSamples

                previousMode = ...
                    modes{k-1};


                currentMode = ...
                    modes{k};


                if ...
                        strcmp(previousMode,'ADSORPTION') ...
                        && ...
                        strcmp(currentMode,'REGENERATION')

                    c = ...
                        max( ...
                            1, ...
                            cycleIndex(k));


                    if c <= maxCycleCandidate

                        qAdsEnd(c) = ...
                            meanLoading(k);


                        TAdsEnd(c) = ...
                            meanTemperature(k);


                        adsorptionEndTime_s(c) = ...
                            time_s(k);

                    end


                elseif ...
                        strcmp(previousMode,'REGENERATION') ...
                        && ...
                        strcmp(currentMode,'ADSORPTION')

                    c = ...
                        max( ...
                            1, ...
                            cycleIndex(k)-1);


                    if c <= maxCycleCandidate

                        qRegEnd(c) = ...
                            meanLoading(k);


                        TRegEnd(c) = ...
                            meanTemperature(k);


                        PRegEnd_mmHg(c) = ...
                            pressure_mmHg(k);


                        regenerationEndTime_s(c) = ...
                            time_s(k);

                    end

                end

            end


            workingCapacity = ...
                qAdsEnd ...
                - ...
                qRegEnd;


            cycleValidMask = ...
                isfinite(qAdsEnd) ...
                | ...
                isfinite(qRegEnd);


            %% -------------------------------------------------------------
            % Spatial coordinates
            % -------------------------------------------------------------

            zNormalized = ...
                ((1:nCells).' - 0.5) ...
                ./ ...
                nCells;


            z_m = ...
                zNormalized ...
                * ...
                p.bed.length;


            %% -------------------------------------------------------------
            % Package result
            % -------------------------------------------------------------

            data.ready = ...
                true;


            data.message = ...
                'Simulation result history available.';


            data.source = ...
                'Phase 17D-5 recorded STEVE_VHAB runtime history';


            data.status = ...
                status;


            data.parameters = ...
                p;


            data.time_s = ...
                time_s;


            data.time_min = ...
                time_s / 60;


            data.mode = ...
                modes;


            data.cycleIndex = ...
                cycleIndex;


            data.sampleCount = ...
                nSamples;


            data.meanLoading_mol_kg = ...
                meanLoading;


            data.meanTemperature_K = ...
                meanTemperature;


            data.pressure_Pa = ...
                pressure_Pa;


            data.pressure_kPa = ...
                pressure_Pa / 1000;


            data.pressure_mmHg = ...
                pressure_mmHg;


            data.nCO2_mol = ...
                nCO2_mol;


            data.C_mol_m3 = ...
                C;


            data.q_mol_kg = ...
                q;


            data.T_K = ...
                T;


            data.CSpatialAvailable = ...
                CSpatialAvailable;


            data.zNormalized = ...
                zNormalized;


            data.z_m = ...
                z_m;


            data.numberOfCells = ...
                nCells;


            data.Cin_mol_m3 = ...
                Cin_mol_m3;


            data.outletCellCO2_mol_m3 = ...
                outletCellCO2;


            data.normalizedOutlet = ...
                normalizedOutlet;


            data.removalEfficiency_percent = ...
                removalEfficiency_percent;


            data.adsorptionMask = ...
                adsorptionMask;


            data.regenerationMask = ...
                regenerationMask;


            data.transitionToRegenerationMask = ...
                transitionToRegen;


            data.cycle = ...
                struct();


            data.cycle.number = ...
                cycleNumber(cycleValidMask);


            data.cycle.qAdsEnd_mol_kg = ...
                qAdsEnd(cycleValidMask);


            data.cycle.qRegEnd_mol_kg = ...
                qRegEnd(cycleValidMask);


            data.cycle.workingCapacity_mol_kg = ...
                workingCapacity(cycleValidMask);


            data.cycle.TAdsEnd_K = ...
                TAdsEnd(cycleValidMask);


            data.cycle.TRegEnd_K = ...
                TRegEnd(cycleValidMask);


            data.cycle.PRegEnd_mmHg = ...
                PRegEnd_mmHg(cycleValidMask);


            data.cycle.adsorptionEndTime_s = ...
                adsorptionEndTime_s(cycleValidMask);


            data.cycle.regenerationEndTime_s = ...
                regenerationEndTime_s(cycleValidMask);


            %% -------------------------------------------------------------
            % Terminal summary
            % -------------------------------------------------------------

            data.summary = ...
                struct();


            data.summary.scenarioLabel = ...
                status.scenarioLabel;


            data.summary.status = ...
                status.status;


            data.summary.currentTime_s = ...
                status.currentTime_s;


            data.summary.totalTime_s = ...
                status.totalTime_s;


            data.summary.completedCycles = ...
                status.completedCycles;


            data.summary.numberOfCycles = ...
                status.numberOfCycles;


            data.summary.finalMeanLoading_mol_kg = ...
                meanLoading(end);


            data.summary.finalMeanTemperature_K = ...
                meanTemperature(end);


            data.summary.finalPressure_mmHg = ...
                pressure_mmHg(end);


            data.summary.peakTemperature_K = ...
                max( ...
                    meanTemperature, ...
                    [], ...
                    'omitnan');


            data.summary.minimumPressure_mmHg = ...
                min( ...
                    pressure_mmHg, ...
                    [], ...
                    'omitnan');


            adsorptionOutlet = ...
                normalizedOutlet( ...
                    isfinite(normalizedOutlet));


            if isempty(adsorptionOutlet)

                data.summary.finalNormalizedOutlet = ...
                    NaN;

            else

                data.summary.finalNormalizedOutlet = ...
                    adsorptionOutlet(end);

            end

        end


        %% =================================================================
        % PATH INFORMATION
        % ==================================================================

        function info = getPathInfo(this)

            info = ...
                struct();


            info.vhabRoot = ...
                this.VHABRoot;


            info.projectFolder = ...
                this.ProjectFolder;

        end

    end


    methods (Access = private)

        %% =================================================================
        % PHASE 17D-5 - EXPERIMENTAL CYCLE 2
        % ==================================================================

        function cycle = getExperimentalCycle2(this)

            if ...
                    isstruct(this.ExperimentalCycleCache) ...
                    && ...
                    isfield( ...
                        this.ExperimentalCycleCache, ...
                        'ready') ...
                    && ...
                    this.ExperimentalCycleCache.ready

                cycle = ...
                    this.ExperimentalCycleCache.cycle;


                return;

            end


            filePath = STEVE_DigitalTwin.data.locateNominalCSV(this.ProjectFolder);

            raw = ...
                STEVE_DigitalTwin.data.loadSTEVECSV( ...
                    filePath);


            cleaned = ...
                STEVE_DigitalTwin.data.cleanExperimentalData( ...
                    raw, ...
                    filePath);


            cycle = ...
                STEVE_DigitalTwin.data.extractCycle( ...
                    cleaned, ...
                    2);


            assert( ...
                isstruct(cycle) ...
                && ...
                isfield(cycle,'desorption'), ...
                'STEVE_App:BackendService:InvalidExperimentalCycle', ...
                'Cycle 2 could not be extracted from the authorized merged CSV.');


            this.ExperimentalCycleCache = ...
                struct();


            this.ExperimentalCycleCache.ready = ...
                true;


            this.ExperimentalCycleCache.filePath = ...
                filePath;


            this.ExperimentalCycleCache.cycle = ...
                cycle;

        end


        %% =================================================================
        % DEFAULT CONFIGURATION DRAFT
        % ==================================================================

        function draft = buildDefaultConfigurationDraft(this)

            p = ...
                this.getDefaultParameters();


            draft = ...
                struct();


            %% -------------------------------------------------------------
            % Scenario
            % -------------------------------------------------------------

            draft.scenarioKey = ...
                'nominal';


            draft.scenarioLabel = ...
                'Nominal';


            %% -------------------------------------------------------------
            % Operating conditions
            % -------------------------------------------------------------

            draft.flowStdSLPM = ...
                p.adsorption.flowStdSLPM;


            draft.inletCO2_percent = ...
                100 ...
                * ...
                p.adsorption.yCO2_in;


            draft.inletTemperature_K = ...
                p.adsorption.T_in;


            draft.inletPressure_kPa = ...
                p.adsorption.P_in ...
                / ...
                1000;


            draft.adsorptionDuration_min = ...
                p.adsorption.duration ...
                / ...
                60;


            draft.regenerationDuration_min = ...
                p.desorption.duration ...
                / ...
                60;


            %% -------------------------------------------------------------
            % Fault/scenario controls
            % -------------------------------------------------------------

            draft.vacuumEffectiveness = ...
                p.fault.vacuumEffectivenessNominal;


            draft.heaterEffectiveness = ...
                1.0;


            %% -------------------------------------------------------------
            % Numerical
            % -------------------------------------------------------------

            draft.nAxialCells = ...
                p.numerics.nAxialCells;

        end

    end

end