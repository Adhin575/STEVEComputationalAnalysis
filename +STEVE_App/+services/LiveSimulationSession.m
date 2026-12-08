classdef LiveSimulationSession < handle
    % LiveSimulationSession
    %
    % STEVE CO2 Removal Digital Twin
    % Phase 17D-5 - Integrated Live Simulation Execution
    %
    % This class orchestrates the already-validated STEVE_VHAB runtime
    % components. It does not duplicate governing adsorption or regeneration
    % equations.

    properties (SetAccess = private)

        RuntimeState
        AdsorptionAdapter
        RegenerationAdapter
        TransitionManager

        Parameters
        ExperimentalCycle

        ScenarioLabel = 'Nominal'
        VacuumEffectiveness = 1.0
        HeaterEffectiveness = 1.0
        EffectiveHeaterPower_W = 15.48460158

        AdsorptionDuration_s = 4800
        RegenerationDuration_s = 4800
        NumberOfCycles = 1
        CompletedCycles = 0

        PhysicsStep_s = 60
        SimulationTime_s = 0
        TotalTime_s = 9600

        Status = 'READY'
        LastTransition = 'INITIALIZED'
        History = struct()

    end


    methods

        function this = LiveSimulationSession( ...
            p, ...
            cycle, ...
            scenarioLabel, ...
            vacuumEffectiveness, ...
            effectiveHeaterPower_W, ...
            heaterEffectiveness, ...
            numberOfCycles)

            STEVE_DigitalTwin.config.validateParameters(p);

            validateattributes( ...
                vacuumEffectiveness, ...
                {'numeric'}, ...
                {'scalar','real','finite','>',0,'<=',1});

            validateattributes( ...
                effectiveHeaterPower_W, ...
                {'numeric'}, ...
                {'scalar','real','finite','positive'});

            validateattributes( ...
                heaterEffectiveness, ...
                {'numeric'}, ...
                {'scalar','real','finite','>',0,'<=',1});

            validateattributes( ...
                numberOfCycles, ...
                {'numeric'}, ...
                {'scalar','real','finite','integer','positive'});

            assert( ...
                isstruct(cycle) && isfield(cycle,'desorption'), ...
                'STEVE_App:LiveSimulationSession:InvalidCycle', ...
                'A valid experimental cycle with desorption data is required.');

            this.Parameters = p;
            this.ExperimentalCycle = cycle;
            this.ScenarioLabel = char(string(scenarioLabel));
            this.VacuumEffectiveness = vacuumEffectiveness;
            this.HeaterEffectiveness = heaterEffectiveness;
            this.EffectiveHeaterPower_W = effectiveHeaterPower_W;
            this.AdsorptionDuration_s = p.adsorption.duration;
            this.RegenerationDuration_s = p.desorption.duration;
            this.NumberOfCycles = numberOfCycles;
            this.TotalTime_s = ...
                numberOfCycles ...
                * ...
                (this.AdsorptionDuration_s + this.RegenerationDuration_s);

            dutyTime = ...
                cycle.desorption.time(:);

            dutyTime = ...
                dutyTime(isfinite(dutyTime));

            assert( ...
                numel(dutyTime) >= 2, ...
                'STEVE_App:LiveSimulationSession:InsufficientDutyTime', ...
                'Experimental Cycle 2 does not contain a usable regeneration time base.');

            availableDutyDuration_s = ...
                max(dutyTime) - min(dutyTime);

            assert( ...
                this.RegenerationDuration_s <= availableDutyDuration_s + 1.0, ...
                'STEVE_App:LiveSimulationSession:RegenerationDurationUnsupported', ...
                ['The selected regeneration duration (%.1f s) exceeds the ' ...
                 'validated measured-duty history available from Cycle 2 ' ...
                 '(%.1f s).'], ...
                this.RegenerationDuration_s, ...
                availableDutyDuration_s);

            this.RuntimeState = ...
                STEVE_VHAB.runtime.RuntimeState(p);

            this.RuntimeState.setVacuumEffectiveness( ...
                vacuumEffectiveness);

            this.RuntimeState.setCycleIndex(1);

            initialState = ...
                this.RuntimeState.snapshot();

            C0 = ...
                zeros(size(initialState.C_mol_m3));

            q0 = ...
                zeros(size(initialState.q_mol_kg));

            T0 = ...
                p.adsorption.T_in ...
                * ...
                ones(size(initialState.T_K));

            this.RuntimeState.setAdsorptionState( ...
                C0, ...
                q0, ...
                T0);

            this.RuntimeState.setMode('ADSORPTION');

            this.AdsorptionAdapter = ...
                STEVE_VHAB.runtime.AdsorptionAdapter(p);

            this.RegenerationAdapter = ...
                STEVE_VHAB.runtime.RegenerationAdapter( ...
                    p, ...
                    cycle, ...
                    effectiveHeaterPower_W);

            this.TransitionManager = ...
                STEVE_VHAB.runtime.ModeTransitionManager();

            this.History = ...
                this.initializeHistory();

            this.recordState();

        end


        function start(this)

            if strcmp(this.Status,'COMPLETE')
                return;
            end

            this.Status = 'RUNNING';

        end


        function pause(this)

            if strcmp(this.Status,'RUNNING')
                this.Status = 'PAUSED';
            end

        end


        function resume(this)

            if strcmp(this.Status,'PAUSED')
                this.Status = 'RUNNING';
            end

        end


        function result = step(this, requestedStep_s)

            if nargin < 2 || isempty(requestedStep_s)
                requestedStep_s = this.PhysicsStep_s;
            end

            validateattributes( ...
                requestedStep_s, ...
                {'numeric'}, ...
                {'scalar','real','finite','positive'});

            result = this.getStatus();

            if ~strcmp(this.Status,'RUNNING')
                return;
            end

            if this.CompletedCycles >= this.NumberOfCycles
                this.Status = 'COMPLETE';
                result = this.getStatus();
                return;
            end

            stateBefore = ...
                this.RuntimeState.snapshot();

            switch stateBefore.mode

                case 'ADSORPTION'

                    remainingMode_s = ...
                        this.AdsorptionDuration_s ...
                        - ...
                        stateBefore.modeElapsedTime_s;

                case 'REGENERATION'

                    remainingMode_s = ...
                        this.RegenerationDuration_s ...
                        - ...
                        stateBefore.modeElapsedTime_s;

                otherwise

                    error( ...
                        'STEVE_App:LiveSimulationSession:InvalidRuntimeMode', ...
                        'Unsupported runtime mode: %s', ...
                        stateBefore.mode);

            end

            remainingRun_s = ...
                this.TotalTime_s ...
                - ...
                this.SimulationTime_s;

            dt_s = ...
                min( ...
                    [requestedStep_s, remainingMode_s, remainingRun_s]);

            if dt_s <= 1e-12

                this.performBoundaryTransition(stateBefore);
                this.recordState();
                result = this.getStatus();
                return;

            end

            switch stateBefore.mode

                case 'ADSORPTION'

                    this.AdsorptionAdapter.advance( ...
                        this.RuntimeState, ...
                        dt_s);

                case 'REGENERATION'

                    this.RegenerationAdapter.advance( ...
                        this.RuntimeState, ...
                        dt_s);

            end

            this.SimulationTime_s = ...
                this.SimulationTime_s ...
                + ...
                dt_s;

            this.RuntimeState.updateTime( ...
                this.SimulationTime_s);

            stateAfterPropagation = ...
                this.RuntimeState.snapshot();

            this.performBoundaryTransition( ...
                stateAfterPropagation);

            this.recordState();

            result = ...
                this.getStatus();

        end


        function status = getStatus(this)

            state = ...
                this.RuntimeState.snapshot();

            status = struct();

            status.initialized = true;
            status.status = this.Status;
            status.scenarioLabel = this.ScenarioLabel;
            status.mode = state.mode;
            status.runtimeCycleIndex = state.cycleIndex;
            status.displayCycleIndex = ...
                min(state.cycleIndex,this.NumberOfCycles);
            status.numberOfCycles = this.NumberOfCycles;
            status.completedCycles = this.CompletedCycles;
            status.currentTime_s = this.SimulationTime_s;
            status.totalTime_s = this.TotalTime_s;
            status.progress = ...
                min(1,max(0,this.SimulationTime_s/max(this.TotalTime_s,eps)));
            status.modeElapsedTime_s = state.modeElapsedTime_s;
            status.adsorptionDuration_s = this.AdsorptionDuration_s;
            status.regenerationDuration_s = this.RegenerationDuration_s;
            status.vacuumEffectiveness = this.VacuumEffectiveness;
            status.heaterEffectiveness = this.HeaterEffectiveness;
            status.effectiveHeaterPower_W = this.EffectiveHeaterPower_W;
            status.lastTransition = this.LastTransition;
            % Phase 17D-13G: actual adapter configuration, not the
            % pre-adapter session input (the adapter fills model values).
            status.adsorptionPhysics = ...
                this.AdsorptionAdapter.getPhysicsSettings();
            status.adsorptionPhysicsRuntimeVerified = false;
            if ~isempty(this.AdsorptionAdapter.lastResult)
                status.adsorptionPhysicsRuntimeVerified = true;
                status.adsorptionPhysicsSolverFlags = ...
                    this.AdsorptionAdapter.lastResult.physics;
            end
            status.state = state;

        end


        function data = getLivePackedBedData(this)

            status = ...
                this.getStatus();

            state = ...
                status.state;

            N = ...
                numel(state.q_mol_kg);

            zNormalized = ...
                ((1:N).' - 0.5) ./ N;

            data = struct();
            data.ready = true;
            data.live = true;
            data.source = ...
                'STEVE_VHAB runtime state via Phase 17D-5 live session';
            data.mode = state.mode;
            data.numberOfCells = N;
            data.t_s = this.SimulationTime_s;
            data.t_min = this.SimulationTime_s / 60;
            data.zNormalized = zNormalized;
            data.z_m = zNormalized * this.Parameters.bed.length;

            if strcmp(state.mode,'REGENERATION')

                data.C_mol_m3 = NaN(N,1);
                data.regenerationCSpatialAvailable = false;

            else

                data.C_mol_m3 = state.C_mol_m3(:);
                data.regenerationCSpatialAvailable = true;

            end

            data.q_mol_kg = state.q_mol_kg(:);
            data.T_K = state.T_K(:);
            data.P_Pa = state.P_Pa;
            data.P_kPa = state.P_Pa / 1000;
            data.P_mmHg = state.P_Pa / 133.32236842105263;
            data.pressureIsScalar = true;
            data.snapshotCount = 1;
            data.defaultSnapshotIndex = 1;
            data.status = this.Status;
            data.currentTime_s = this.SimulationTime_s;
            data.currentTime_min = this.SimulationTime_s / 60;
            data.cycleIndex = status.displayCycleIndex;
            data.numberOfCycles = this.NumberOfCycles;

        end


        function history = getHistory(this)

            history = this.History;

        end

    end


    methods (Access = private)

        function performBoundaryTransition( ...
            this, ...
            state)

            switch state.mode

                case 'ADSORPTION'

                    if ...
                            state.modeElapsedTime_s ...
                            >= ...
                            this.AdsorptionDuration_s - 1e-9

                        this.TransitionManager. ...
                            transitionToRegeneration( ...
                                this.RuntimeState);

                        this.LastTransition = ...
                            'ADSORPTION_TO_REGENERATION';

                    end

                case 'REGENERATION'

                    if ...
                            state.modeElapsedTime_s ...
                            >= ...
                            this.RegenerationDuration_s - 1e-9

                        this.TransitionManager. ...
                            transitionToAdsorption( ...
                                this.RuntimeState);

                        this.CompletedCycles = ...
                            this.CompletedCycles + 1;

                        this.LastTransition = ...
                            'REGENERATION_TO_ADSORPTION';

                        if ...
                                this.CompletedCycles ...
                                >= ...
                                this.NumberOfCycles

                            this.Status = 'COMPLETE';

                        end

                    end

            end

        end


        function history = initializeHistory(~)

            history = struct();
            history.time_s = zeros(0,1);
            history.mode = cell(0,1);
            history.cycleIndex = zeros(0,1);
            history.meanLoading_mol_kg = zeros(0,1);
            history.meanTemperature_K = zeros(0,1);
            history.pressure_Pa = zeros(0,1);
            history.pressure_mmHg = zeros(0,1);
            history.nCO2_mol = zeros(0,1);
            history.C_mol_m3 = cell(0,1);
            history.q_mol_kg = cell(0,1);
            history.T_K = cell(0,1);

        end


        function recordState(this)

            state = ...
                this.RuntimeState.snapshot();

            k = ...
                numel(this.History.time_s) + 1;

            this.History.time_s(k,1) = ...
                this.SimulationTime_s;

            this.History.mode{k,1} = ...
                state.mode;

            this.History.cycleIndex(k,1) = ...
                state.cycleIndex;

            this.History.meanLoading_mol_kg(k,1) = ...
                state.meanLoading_mol_kg;

            this.History.meanTemperature_K(k,1) = ...
                state.meanTemperature_K;

            this.History.pressure_Pa(k,1) = ...
                state.P_Pa;

            this.History.pressure_mmHg(k,1) = ...
                state.P_Pa / 133.32236842105263;

            this.History.nCO2_mol(k,1) = ...
                state.nCO2_mol;

            this.History.C_mol_m3{k,1} = ...
                state.C_mol_m3(:);

            this.History.q_mol_kg{k,1} = ...
                state.q_mol_kg(:);

            this.History.T_K{k,1} = ...
                state.T_K(:);

        end

    end

end
