classdef Controller < handle
    % Controller
    %
    % Central orchestration layer for the STEVE application.
    %
    % Responsibilities:
    %
    %   - backend coordination
    %   - navigation
    %   - application state changes
    %   - GUI refresh requests
    %
    % No simulation physics is implemented here.


    properties (SetAccess = private)

        State

        BackendService

        App = []

    end


    methods

        %% =================================================================
        % CONSTRUCTOR
        % ==================================================================

        function this = Controller( ...
            state, ...
            backendService)


            this.State = ...
                state;


            this.BackendService = ...
                backendService;

        end


        %% =================================================================
        % GUI ATTACHMENT
        % ==================================================================

        function attachApp(this,app)

            this.App = ...
                app;


            this.refreshBackendStatus();

        end


        %% =================================================================
        % BACKEND
        % ==================================================================

        function refreshBackendStatus(this)

            status = ...
                this.BackendService.probe();


            this.State.BackendDetails = ...
                status;


            this.State.BackendReady = ...
                status.ready;


            this.State.BackendMessage = ...
                status.message;


            if status.ready

                this.State.SimulationStatus = ...
                    'READY';

            else

                this.State.SimulationStatus = ...
                    'BACKEND ERROR';

            end


            if ~isempty(this.App)

                this.App.refreshApplicationState();

            end

        end


        %% =================================================================
        % NAVIGATION
        % ==================================================================

        function navigate( ...
            this, ...
            workspaceKey, ...
            workspaceLabel)


            this.State.ActiveWorkspace = ...
                workspaceKey;


            this.State.ActiveWorkspaceLabel = ...
                workspaceLabel;


            this.State.Breadcrumb = ...
                ['STEVE Digital Twin / ' workspaceLabel];


            if ~isempty(this.App)

                this.App.showWorkspace( ...
                    workspaceKey, ...
                    workspaceLabel);

            end

        end

    end

end