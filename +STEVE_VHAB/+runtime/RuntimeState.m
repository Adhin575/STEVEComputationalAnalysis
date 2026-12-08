classdef RuntimeState < handle
    % RUNTIMESTATE
    %
    % STEVE Digital Twin
    % Phase 17C-2 - Stateful V-HAB Runtime Interface
    %
    % Persistent physical state:
    %
    %   C(z)       gas-phase CO2 concentration [mol/m^3]
    %   q(z)       sorbent loading [mol/kg]
    %   T(z)       bed temperature [K]
    %   P          bed pressure [Pa]
    %   nCO2       gas-phase CO2 inventory [mol]
    %
    % Persistent operating state:
    %
    %   mode       IDLE / ADSORPTION / REGENERATION
    %   alpha_v    vacuum effectiveness
    %   cycle      cycle number
    %   time       V-HAB/runtime timing information
    %
    % IMPORTANT:
    %
    % This class stores state only.
    %
    % It does NOT reproduce or replace the validated STEVE governing
    % equations. Physics propagation is performed by the appropriate
    % STEVE_VHAB adapter using the existing STEVE_DigitalTwin model.


    properties (SetAccess = private)

        %% ================================================================
        % MODEL CONFIGURATION
        % =================================================================

        p

        nAxialCells


        %% ================================================================
        % PHYSICAL STATE
        % =================================================================

        C_mol_m3

        q_mol_kg

        T_K

        P_Pa

        nCO2_mol


        %% ================================================================
        % OPERATING STATE
        % =================================================================

        mode = 'IDLE'

        alpha_v = 1.0

        cycleIndex = 1


        %% ================================================================
        % TIME BOOKKEEPING
        % =================================================================

        simulationTime_s = 0

        modeStartTime_s = 0

        modeElapsedTime_s = 0

        lastUpdateTime_s = 0


        %% ================================================================
        % DIAGNOSTICS
        % =================================================================

        updateCount = 0

        initialized = false

    end


    methods

        %% =================================================================
        % CONSTRUCTOR
        % ==================================================================

        function this = RuntimeState(p, varargin)

            if nargin < 1 || isempty(p)

                error( ...
                    'STEVE_VHAB:RuntimeState:MissingParameters', ...
                    'A validated STEVE parameter structure is required.');

            end


            STEVE_DigitalTwin.config.validateParameters(p);


            this.p = ...
                p;


            this.nAxialCells = ...
                p.numerics.nAxialCells;


            %% -------------------------------------------------------------
            % Optional initial loading
            %
            % Default = 0 mol/kg.
            %
            % This is only the initial value for a fresh runtime object.
            % Cyclic residual loading will later be provided by the
            % regeneration/cycle state.
            % -------------------------------------------------------------

            qInitial_mol_kg = ...
                0;


            if nargin >= 2 && ~isempty(varargin{1})

                qInitial_mol_kg = ...
                    varargin{1};

            end


            validateattributes( ...
                qInitial_mol_kg, ...
                {'numeric'}, ...
                {'scalar','real','finite','nonnegative'});


            %% -------------------------------------------------------------
            % Initial temperature
            % -------------------------------------------------------------

            TInitial_K = ...
                p.adsorption.T_in;


            %% -------------------------------------------------------------
            % Initial adsorption pressure
            % -------------------------------------------------------------

            PInitial_Pa = ...
                p.adsorption.P_in;


            %% -------------------------------------------------------------
            % Initial distributed gas-phase CO2 concentration
            %
            % The existing reduced-order cycle architecture resets gas
            % concentration to zero before a new adsorption half-cycle.
            % -------------------------------------------------------------

            this.C_mol_m3 = ...
                zeros( ...
                    this.nAxialCells, ...
                    1);


            %% -------------------------------------------------------------
            % Initial sorbent loading
            % -------------------------------------------------------------

            this.q_mol_kg = ...
                qInitial_mol_kg * ...
                ones( ...
                    this.nAxialCells, ...
                    1);


            %% -------------------------------------------------------------
            % Initial temperature field
            % -------------------------------------------------------------

            this.T_K = ...
                TInitial_K * ...
                ones( ...
                    this.nAxialCells, ...
                    1);


            %% -------------------------------------------------------------
            % Initial pressure
            % -------------------------------------------------------------

            this.P_Pa = ...
                PInitial_Pa;


            %% -------------------------------------------------------------
            % Initial gas-phase CO2 inventory
            %
            % Since C(z) is initialized to zero, the corresponding
            % distributed inventory must also initially be zero.
            % -------------------------------------------------------------

            this.nCO2_mol = ...
                0;


            %% -------------------------------------------------------------
            % Nominal vacuum effectiveness
            % -------------------------------------------------------------

            if ...
                isfield(p,'fault') ...
                && ...
                isfield(p.fault,'vacuumEffectivenessNominal')

                this.alpha_v = ...
                    p.fault.vacuumEffectivenessNominal;

            else

                this.alpha_v = ...
                    1.0;

            end


            this.initialized = ...
                true;


            this.validateState();


            %% -------------------------------------------------------------
            % Report
            % -------------------------------------------------------------

            fprintf('\n');
            fprintf('------------------------------------------------------------\n');
            fprintf(' STEVE runtime state initialized\n');
            fprintf('------------------------------------------------------------\n');
            fprintf('Axial cells       : %d\n',this.nAxialCells);
            fprintf('Initial mode      : %s\n',this.mode);
            fprintf('Initial pressure  : %.3f Pa\n',this.P_Pa);
            fprintf('Initial mean C    : %.8e mol/m^3\n',mean(this.C_mol_m3));
            fprintf('Initial mean T    : %.3f K\n',mean(this.T_K));
            fprintf('Initial mean q    : %.6f mol/kg\n',mean(this.q_mol_kg));
            fprintf('Initial nCO2      : %.8e mol\n',this.nCO2_mol);
            fprintf('alpha_v           : %.6f\n',this.alpha_v);
            fprintf('------------------------------------------------------------\n\n');

        end


        %% =================================================================
        % SET OPERATING MODE
        % ==================================================================

        function setMode(this, newMode)

            newMode = ...
                upper( ...
                    char(newMode));


            validModes = ...
                { ...
                'IDLE', ...
                'ADSORPTION', ...
                'REGENERATION' ...
                };


            assert( ...
                any(strcmp(newMode,validModes)), ...
                'STEVE_VHAB:RuntimeState:InvalidMode', ...
                'Mode must be IDLE, ADSORPTION, or REGENERATION.');


            if ~strcmp(this.mode,newMode)

                this.mode = ...
                    newMode;


                this.modeStartTime_s = ...
                    this.simulationTime_s;


                this.modeElapsedTime_s = ...
                    0;

            end

        end


        %% =================================================================
        % SET VACUUM EFFECTIVENESS
        % ==================================================================

        function setVacuumEffectiveness(this, alpha_v)

            validateattributes( ...
                alpha_v, ...
                {'numeric'}, ...
                {'scalar','real','finite','>',0,'<=',1});


            this.alpha_v = ...
                alpha_v;

        end


        %% =================================================================
        % SET CYCLE INDEX
        % ==================================================================

        function setCycleIndex(this, cycleIndex)

            validateattributes( ...
                cycleIndex, ...
                {'numeric'}, ...
                {'scalar','integer','positive','finite'});


            this.cycleIndex = ...
                cycleIndex;

        end


        %% =================================================================
        % UPDATE SIMULATION CLOCK
        %
        % This function performs bookkeeping only.
        % ==================================================================

        function updateTime(this, simulationTime_s)

            validateattributes( ...
                simulationTime_s, ...
                {'numeric'}, ...
                {'scalar','real','finite','nonnegative'});


            if simulationTime_s < this.simulationTime_s

                error( ...
                    'STEVE_VHAB:RuntimeState:TimeReversal', ...
                    ['Runtime time cannot move backward. ' ...
                     'Previous = %.6f s, requested = %.6f s.'], ...
                    this.simulationTime_s, ...
                    simulationTime_s);

            end


            this.lastUpdateTime_s = ...
                this.simulationTime_s;


            this.simulationTime_s = ...
                simulationTime_s;


            this.modeElapsedTime_s = ...
                this.simulationTime_s ...
                - ...
                this.modeStartTime_s;


            this.updateCount = ...
                this.updateCount ...
                + 1;

        end


        %% =================================================================
        % GENERIC PHYSICAL-STATE UPDATE
        %
        % Retained primarily for later regeneration-side integration.
        % ==================================================================

        function setPhysicalState( ...
            this, ...
            q_mol_kg, ...
            T_K, ...
            P_Pa, ...
            nCO2_mol)


            validateattributes( ...
                q_mol_kg, ...
                {'numeric'}, ...
                {'vector','real','finite','nonnegative'});


            validateattributes( ...
                T_K, ...
                {'numeric'}, ...
                {'vector','real','finite','positive'});


            validateattributes( ...
                P_Pa, ...
                {'numeric'}, ...
                {'scalar','real','finite','nonnegative'});


            validateattributes( ...
                nCO2_mol, ...
                {'numeric'}, ...
                {'scalar','real','finite','nonnegative'});


            q_mol_kg = ...
                q_mol_kg(:);


            T_K = ...
                T_K(:);


            assert( ...
                numel(q_mol_kg) == this.nAxialCells, ...
                'STEVE_VHAB:RuntimeState:InvalidQSize', ...
                'q must contain exactly %d axial states.', ...
                this.nAxialCells);


            assert( ...
                numel(T_K) == this.nAxialCells, ...
                'STEVE_VHAB:RuntimeState:InvalidTSize', ...
                'T must contain exactly %d axial states.', ...
                this.nAxialCells);


            this.q_mol_kg = ...
                q_mol_kg;


            this.T_K = ...
                T_K;


            this.P_Pa = ...
                P_Pa;


            this.nCO2_mol = ...
                nCO2_mol;


            this.validateState();

        end


        %% =================================================================
        % ADSORPTION-STATE UPDATE
        %
        % Called by AdsorptionAdapter after one adsorption propagation.
        % ==================================================================

        function setAdsorptionState( ...
            this, ...
            C_mol_m3, ...
            q_mol_kg, ...
            T_K)


            validateattributes( ...
                C_mol_m3, ...
                {'numeric'}, ...
                {'vector','real','finite','nonnegative'});


            validateattributes( ...
                q_mol_kg, ...
                {'numeric'}, ...
                {'vector','real','finite','nonnegative'});


            validateattributes( ...
                T_K, ...
                {'numeric'}, ...
                {'vector','real','finite','positive'});


            C_mol_m3 = ...
                C_mol_m3(:);


            q_mol_kg = ...
                q_mol_kg(:);


            T_K = ...
                T_K(:);


            assert( ...
                numel(C_mol_m3) == this.nAxialCells, ...
                'STEVE_VHAB:RuntimeState:InvalidCSize', ...
                'C must contain exactly %d axial states.', ...
                this.nAxialCells);


            assert( ...
                numel(q_mol_kg) == this.nAxialCells, ...
                'STEVE_VHAB:RuntimeState:InvalidQSize', ...
                'q must contain exactly %d axial states.', ...
                this.nAxialCells);


            assert( ...
                numel(T_K) == this.nAxialCells, ...
                'STEVE_VHAB:RuntimeState:InvalidTSize', ...
                'T must contain exactly %d axial states.', ...
                this.nAxialCells);


            %% -------------------------------------------------------------
            % Store distributed adsorption states
            % -------------------------------------------------------------

            this.C_mol_m3 = ...
                C_mol_m3;


            this.q_mol_kg = ...
                q_mol_kg;


            this.T_K = ...
                T_K;


            %% -------------------------------------------------------------
            % Current reduced-order adsorption model uses prescribed
            % adsorption pressure.
            % -------------------------------------------------------------

            this.P_Pa = ...
                this.p.adsorption.P_in;


            %% -------------------------------------------------------------
            % Reconstruct gas-phase CO2 inventory
            % -------------------------------------------------------------

            Ac = ...
                pi * ...
                this.p.bed.innerDiameter^2 / ...
                4;


            Vbed = ...
                Ac * ...
                this.p.bed.length;


            Vvoid = ...
                this.p.bed.voidFraction * ...
                Vbed;


            VcellVoid = ...
                Vvoid / ...
                this.nAxialCells;


            this.nCO2_mol = ...
                sum(this.C_mol_m3) * ...
                VcellVoid;


            this.validateState();

        end


        %% =================================================================
        % COMPLETE STATE SNAPSHOT
        % ==================================================================

        function state = snapshot(this)

            state = ...
                struct();


            state.mode = ...
                this.mode;


            state.cycleIndex = ...
                this.cycleIndex;


            state.alpha_v = ...
                this.alpha_v;


            state.simulationTime_s = ...
                this.simulationTime_s;


            state.modeElapsedTime_s = ...
                this.modeElapsedTime_s;


            state.updateCount = ...
                this.updateCount;


            state.C_mol_m3 = ...
                this.C_mol_m3;


            state.q_mol_kg = ...
                this.q_mol_kg;


            state.T_K = ...
                this.T_K;


            state.P_Pa = ...
                this.P_Pa;


            state.nCO2_mol = ...
                this.nCO2_mol;


            state.meanGasConcentration_mol_m3 = ...
                mean(this.C_mol_m3);


            state.outletCO2Concentration_mol_m3 = ...
                this.C_mol_m3(end);


            state.meanLoading_mol_kg = ...
                mean(this.q_mol_kg);


            state.meanTemperature_K = ...
                mean(this.T_K);


            state.initialized = ...
                this.initialized;

        end


        %% =================================================================
        % VALIDATE STATE
        % ==================================================================

        function validateState(this)

            assert( ...
                this.initialized, ...
                'STEVE_VHAB:RuntimeState:NotInitialized', ...
                'Runtime state has not been initialized.');


            assert( ...
                numel(this.C_mol_m3) == this.nAxialCells, ...
                'Runtime gas-concentration state has incorrect size.');


            assert( ...
                numel(this.q_mol_kg) == this.nAxialCells, ...
                'Runtime loading state has incorrect size.');


            assert( ...
                numel(this.T_K) == this.nAxialCells, ...
                'Runtime temperature state has incorrect size.');


            assert( ...
                all(isfinite(this.C_mol_m3)) ...
                && ...
                all(this.C_mol_m3 >= 0), ...
                'Runtime gas concentration contains invalid values.');


            assert( ...
                all(isfinite(this.q_mol_kg)) ...
                && ...
                all(this.q_mol_kg >= 0), ...
                'Runtime loading contains invalid values.');


            assert( ...
                all(isfinite(this.T_K)) ...
                && ...
                all(this.T_K > 0), ...
                'Runtime temperature contains invalid values.');


            assert( ...
                isfinite(this.P_Pa) ...
                && ...
                this.P_Pa >= 0, ...
                'Runtime pressure is invalid.');


            assert( ...
                isfinite(this.nCO2_mol) ...
                && ...
                this.nCO2_mol >= 0, ...
                'Runtime CO2 inventory is invalid.');


            assert( ...
                isfinite(this.alpha_v) ...
                && ...
                this.alpha_v > 0 ...
                && ...
                this.alpha_v <= 1, ...
                'Runtime vacuum effectiveness is invalid.');

        end

    end

end