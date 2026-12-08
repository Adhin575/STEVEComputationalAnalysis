classdef AppState < handle
    % AppState
    %
    % Central application state for the STEVE GUI.
    %
    % IMPORTANT:
    %
    % This class stores GUI/application state only.
    %
    % It does NOT contain:
    %
    %   adsorption equations
    %   Langmuir equations
    %   LDF kinetics
    %   thermal equations
    %   Ergun equations
    %   vacuum propagation equations
    %
    % Physics remains owned by STEVE_DigitalTwin / STEVE_VHAB.


    properties

        %% ================================================================
        % NAVIGATION
        % =================================================================

        ActiveWorkspace = ...
            'mission_overview'


        ActiveWorkspaceLabel = ...
            'Mission Overview'


        Breadcrumb = ...
            'STEVE Digital Twin / Mission Overview'


        %% ================================================================
        % BACKEND
        % =================================================================

        BackendReady = ...
            false


        BackendMessage = ...
            'Backend not yet checked'


        BackendDetails = ...
            struct()


        %% ================================================================
        % OPERATING STATE
        % =================================================================

        Scenario = ...
            'Nominal'


        SimulationStatus = ...
            'INITIALIZING'


        CurrentMode = ...
            'IDLE'


        CycleIndex = ...
            0


        NumberOfCycles = ...
            0


        CurrentTime_s = ...
            0


        TotalTime_s = ...
            0


        %% ================================================================
        % RESULT AVAILABILITY
        % =================================================================

        HasSimulationResults = ...
            false


        HasExperimentalData = ...
            false


        HasValidationResults = ...
            false


        HasDiagnosticResult = ...
            false

    end


    methods

        function resetRuntimeState(this)

            this.Scenario = ...
                'Nominal';


            this.SimulationStatus = ...
                'READY';


            this.CurrentMode = ...
                'IDLE';


            this.CycleIndex = ...
                0;


            this.NumberOfCycles = ...
                0;


            this.CurrentTime_s = ...
                0;


            this.TotalTime_s = ...
                0;


            this.HasSimulationResults = ...
                false;


            this.HasExperimentalData = ...
                false;


            this.HasValidationResults = ...
                false;


            this.HasDiagnosticResult = ...
                false;

        end

    end

end