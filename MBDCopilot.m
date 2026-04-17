% =============================================================================
% 文件: MBDCopilot.m
% 版本: 2026-04-11
% -----------------------------------------------------------------------------
% 功能说明:
%   MBD Copilot 主应用程序类。管理整个应用的 UI 和后端协调。
%   提供 Simulink Copilot 风格的聊天界面，通过 Claude API 和 MATLAB MCP
%   与用户进行 AI 对话交互。
%
% 被主程序调用:
%   是 - 入口点文件。用户通过 MBDCopilot.run() 或 MBDCopilot.run('standalone') 启动。
%
% 死代码:
%   否 - 所有方法均被使用，无死代码。
%   注意: onHTMLDataChanged 方法为空但保留用于兼容性。
% =============================================================================

classdef MBDCopilot < handle
% MBDCopilot  Main app class for MBD Copilot.
%
% Provides a Simulink Copilot-style chat UI backed by Claude API + MATLAB MCP.
%
% Usage (from MATLAB command window or Apps Gallery):
%   MBDCopilot.run()
%   % or
%   app = MBDCopilot();

    % ════════════════════════════════════════════════════════════════════
    % ════════════════════════════════════════════════════════════════════
    % ════════════════════════════════════════════════════════════════════
    % 单例模式：确保只有一个实例
    properties (Constant, Access = private)
        globalAppInstance = []  % 全局单一实例
    end
    % ════════════════════════════════════════════════════════════════════
    % ════════════════════════════════════════════════════════════════════
    % ════════════════════════════════════════════════════════════════════

    properties (Access = private)
        % ── UI ──────────────────────────────────────────────────────────
        UIFigure        matlab.ui.Figure
        MainGrid        matlab.ui.container.GridLayout

        % Left sidebar
        SidePanel       matlab.ui.container.Panel
        SideGrid        matlab.ui.container.GridLayout
        TitleLabel      matlab.ui.control.Label
        NewSessionBtn   matlab.ui.control.Button
        SessionList     matlab.ui.control.Button
        DeleteSessionBtn matlab.ui.control.Button
        SettingsBtn     matlab.ui.control.Button

        % Right chat area
        ChatPanel       matlab.ui.container.Panel
        ChatGrid        matlab.ui.container.GridLayout
        ChatHTML        matlab.ui.control.HTML
        ModelInfoLabel  matlab.ui.control.Label
        InputArea       matlab.ui.control.TextArea
        SendBtn         matlab.ui.control.Button
        ClearBtn        matlab.ui.control.Button
        AttachModelBtn  matlab.ui.control.Button
        StatusLabel     matlab.ui.control.Label

        % Right sidebar
        RightPanel      matlab.ui.container.Panel
        RightTabGroup   matlab.ui.container.TabGroup
        RoleDropDown   matlab.ui.control.DropDown
        ProgressText   matlab.ui.control.TextArea
        LogTextArea    matlab.ui.control.TextArea
        RoleManager_   mbdc.RoleManager

        % ── Backend ─────────────────────────────────────────────────────
        Session         mbdc.ConversationSession
        SessionMgr      mbdc.SessionManager
        AgentLoop_      mbdc.AgentLoop      % underscore avoids name clash
        IsProcessing    logical = false
        IsInitializing  logical = true      % blocks input during initBackend

        % ── Debug Window ──────────────────────────────────────────────
        DebugFigure     matlab.ui.Figure
        DebugTextArea   matlab.ui.control.TextArea
        DebugBtn        matlab.ui.control.Button

        % ── Right Sidebar Components ──────────────────────────────────
        ActivityLog     mbdc.ActivityLogPanel
        ProgressReporter_ mbdc.ProgressReporter

        % ── Resources ───────────────────────────────────────────────────
        ResourceDir     string
        ThemeColors     struct
    end

    % ════════════════════════════════════════════════════════════════════
    methods

        function app = MBDCopilot(varargin)
            % Parse docked option
            p = inputParser;
            p.addParameter('Docked', true, @islogical);
            p.parse(varargin{:});

            app.ResourceDir = fullfile(fileparts(mfilename('fullpath')), 'resources');
            app.ThemeColors = mbdc.ThemeManager.getColors();
            app.buildUI(p.Results.Docked);
            app.initBackend();
            app.postWelcome();
        end

        function delete(app)
            try
                if ~isempty(app.AgentLoop_) && isvalid(app.AgentLoop_)
                    if ~isempty(app.AgentLoop_.MCP)
                        app.AgentLoop_.MCP.stop();
                    end
                end
            catch; end
            try
                if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                    delete(app.UIFigure);
                end
            catch; end
            try
                if ~isempty(app.DebugFigure) && isvalid(app.DebugFigure)
                    delete(app.DebugFigure);
                end
            catch; end
        end

    end

    % ════════════════════════════════════════════════════════════════════
    methods (Access = private)

        % ── UI Construction ─────────────────────────────────────────────

        function buildUI(app, docked)
            c = app.ThemeColors;

            if nargin < 2
                docked = false;
            end

            if docked
                app.UIFigure = uifigure( ...
                    'Name',        'MBD Copilot', ...
                    'Position',    [80 80 1100 720], ...
                    'Color',       c.background, ...
                    'WindowStyle', 'docked');
            else
                app.UIFigure = uifigure( ...
                    'Name',     'MBD Copilot', ...
                    'Position', [80 80 1100 720], ...
                    'Color',    c.background);
            end
            app.UIFigure.CloseRequestFcn = @(~,~) app.onClose();

            app.MainGrid = uigridlayout(app.UIFigure, [1 3]);
            app.MainGrid.ColumnWidth  = {220, '1x', 280};
            app.MainGrid.RowHeight    = {'1x'};
            app.MainGrid.Padding      = [0 0 0 0];
            app.MainGrid.ColumnSpacing = 0;
            app.MainGrid.BackgroundColor = c.background;

            app.buildSidebar();
            app.buildChatArea();
            app.buildRightSidebar();
        end

        function buildSidebar(app)
            c = app.ThemeColors;

            app.SidePanel = uipanel(app.MainGrid, ...
                'BackgroundColor', c.sidebarBg, ...
                'BorderType', 'none');

            app.SideGrid = uigridlayout(app.SidePanel, [6 2]);
            app.SideGrid.RowHeight    = {44, 36, '1x', 36, 1, 36};
            app.SideGrid.ColumnWidth  = {'1x', 36};
            app.SideGrid.Padding      = [8 8 8 8];
            app.SideGrid.RowSpacing   = 6;
            app.SideGrid.ColumnSpacing = 4;
            app.SideGrid.BackgroundColor = c.sidebarBg;

            % Title (left column)
            app.TitleLabel = uilabel(app.SideGrid, ...
                'Text',      'MBD Copilot', ...
                'FontSize',  15, ...
                'FontWeight','bold', ...
                'FontColor', c.textPrimary, ...
                'HorizontalAlignment', 'left');

            % Settings gear icon (right column)
            app.SettingsBtn = uibutton(app.SideGrid, 'push', ...
                'Text',             '⚙', ...
                'FontSize',         14, ...
                'FontColor',        c.textTertiary, ...
                'Tooltip',          'Settings', ...
                'ButtonPushedFcn',  @(~,~) app.openSettings());

            % New session button
            app.NewSessionBtn = uibutton(app.SideGrid, 'push', ...
                'Text',             '+ New Session', ...
                'FontSize',         12, ...
                'FontColor',        c.textPrimary, ...
                'BackgroundColor',  c.buttonBg, ...
                'ButtonPushedFcn',  @(~,~) app.onNewSession());
            app.NewSessionBtn.Layout.Row = 2;
            app.NewSessionBtn.Layout.Column = [1 2];

            % Session history icon (replaces SessionList)
            app.SessionList = uibutton(app.SideGrid, 'push', ...
                'Text',             '📋', ...
                'FontSize',         12, ...
                'FontColor',        c.textSecondary, ...
                'Tooltip',          'Session History', ...
                'ButtonPushedFcn',  @(~,~) app.onShowSessionHistory());
            app.SessionList.Layout.Row = 3;
            app.SessionList.Layout.Column = 1;

            % + icon for new session (next to history)
            newSessionIconBtn = uibutton(app.SideGrid, 'push', ...
                'Text',             '+', ...
                'FontSize',         14, ...
                'FontColor',        c.textSecondary, ...
                'Tooltip',          'New Session', ...
                'ButtonPushedFcn',  @(~,~) app.onNewSession());
            newSessionIconBtn.Layout.Row = 3;
            newSessionIconBtn.Layout.Column = 2;

            % Delete session button
            app.DeleteSessionBtn = uibutton(app.SideGrid, 'push', ...
                'Text',             'Delete Session', ...
                'FontSize',         10, ...
                'FontColor',        c.error, ...
                'BackgroundColor',  c.buttonBg, ...
                'ButtonPushedFcn',  @(~,~) app.onDeleteSession());
            app.DeleteSessionBtn.Layout.Row = 4;
            app.DeleteSessionBtn.Layout.Column = [1 2];

            % Divider (empty panel)
            dividerPanel = uipanel(app.SideGrid, 'BackgroundColor', c.divider, 'BorderType','none');
            dividerPanel.Layout.Row = 5;
            dividerPanel.Layout.Column = [1 2];

            % Debug button
            app.DebugBtn = uibutton(app.SideGrid, 'push', ...
                'Text',             'Debug Window', ...
                'FontSize',         11, ...
                'FontColor',        c.textTertiary, ...
                'BackgroundColor',  c.buttonBg, ...
                'ButtonPushedFcn',  @(~,~) app.toggleDebugWindow());
            app.DebugBtn.Layout.Row = 6;
            app.DebugBtn.Layout.Column = [1 2];
        end

        function buildChatArea(app)
            c = app.ThemeColors;

            app.ChatPanel = uipanel(app.MainGrid, ...
                'BackgroundColor', c.chatBg, ...
                'BorderType', 'none');

            app.ChatGrid = uigridlayout(app.ChatPanel, [4 1]);
            app.ChatGrid.RowHeight    = {24, '1x', 110, 28};
            app.ChatGrid.Padding      = [10 8 10 8];
            app.ChatGrid.RowSpacing   = 6;
            app.ChatGrid.BackgroundColor = c.chatBg;

            % Model info bar
            app.ModelInfoLabel = uilabel(app.ChatGrid, ...
                'Text',      'No model attached', ...
                'FontSize',  10, ...
                'FontColor', c.textMuted, ...
                'HorizontalAlignment', 'left');

            % HTML chat panel
            htmlFile = fullfile(app.ResourceDir, 'chat_view.html');
            if isfile(htmlFile)
                app.ChatHTML = uihtml(app.ChatGrid, 'HTMLSource', htmlFile);
            else
                % Fallback: inline minimal HTML
                app.ChatHTML = uihtml(app.ChatGrid, 'HTMLSource', ...
                    '<html><body style="background:#1e1e1e;color:#d4d4d4;font-family:sans-serif;padding:10px"><div id="chat-container"></div></body></html>');
            end
            % Set up data bridge: when Data changes, execute JavaScript
            app.ChatHTML.DataChangedFcn = @(src,~) app.onHTMLDataChanged(src);

            % Apply current theme to HTML
            pause(0.5);  % Wait for HTML to load
            app.chatSetTheme(mbdc.ThemeManager.getCurrentTheme());

            % Input row (textarea + buttons)
            inputGrid = uigridlayout(app.ChatGrid, [1 4]);
            inputGrid.ColumnWidth   = {'1x', 80, 80, 80};
            inputGrid.RowHeight     = {110};
            inputGrid.ColumnSpacing = 6;
            inputGrid.Padding       = [0 0 0 0];
            inputGrid.BackgroundColor = c.chatBg;

            app.InputArea = uitextarea(inputGrid, ...
                'Placeholder',      'Ask MBD Copilot... (Shift+Enter for newline, Enter to send)', ...
                'FontSize',         12, ...
                'FontColor',        c.textSecondary, ...
                'BackgroundColor',  c.panelBg, ...
                'ValueChangedFcn',  @(~,~) []);
            % Key press handled via figure KeyPressFcn
            app.UIFigure.KeyPressFcn = @(~,e) app.onKeyPress(e);

            btnGrid = uigridlayout(inputGrid, [3 1]);
            btnGrid.RowHeight     = {'1x','1x','1x'};
            btnGrid.ColumnWidth   = {'1x'};
            btnGrid.RowSpacing    = 4;
            btnGrid.Padding       = [0 0 0 0];
            btnGrid.BackgroundColor = c.chatBg;
            btnGrid.Layout.Column = 2;

            app.AttachModelBtn = uibutton(btnGrid, 'push', ...
                'Text',            'Attach Model', ...
                'FontSize',        10, ...
                'FontColor',       c.textTertiary, ...
                'BackgroundColor', c.buttonBg, ...
                'ButtonPushedFcn', @(~,~) app.onAttachModel());

            app.ClearBtn = uibutton(btnGrid, 'push', ...
                'Text',            'Clear', ...
                'FontSize',        10, ...
                'FontColor',       c.textTertiary, ...
                'BackgroundColor', c.buttonBg, ...
                'ButtonPushedFcn', @(~,~) app.onClear());

            app.SendBtn = uibutton(btnGrid, 'push', ...
                'Text',            'Send', ...
                'FontSize',        11, ...
                'FontWeight',      'bold', ...
                'FontColor',       [1 1 1], ...
                'BackgroundColor', c.primaryButton, ...
                'ButtonPushedFcn', @(~,~) app.onSend());

            % Status bar
            app.StatusLabel = uilabel(app.ChatGrid, ...
                'Text',      'Ready', ...
                'FontSize',  10, ...
                'FontColor', c.textDim, ...
                'HorizontalAlignment', 'left');
        end

        function buildRightSidebar(app)
            c = app.ThemeColors;

            app.RightPanel = uipanel(app.MainGrid, ...
                'BackgroundColor', c.sidebarBg, ...
                'BorderType', 'none');

            % Tab group for right sidebar
            app.RightTabGroup = uitabgroup(app.RightPanel);
            app.RightTabGroup.TabLocation = 'top';

            % Tab 1: Role Selection
            tab1 = uitab(app.RightTabGroup, 'Title', 'Role');
            tab1.BackgroundColor = c.sidebarBg;
            app.buildRoleTab(tab1);

            % Tab 2: Progress
            tab2 = uitab(app.RightTabGroup, 'Title', 'Progress');
            tab2.BackgroundColor = c.sidebarBg;
            app.buildProgressTab(tab2);

            % Tab 3: Activity Log
            tab3 = uitab(app.RightTabGroup, 'Title', 'Log');
            tab3.BackgroundColor = c.sidebarBg;
            app.buildLogTab(tab3);
        end

        function buildRoleTab(app, parent)
            c = app.ThemeColors;

            grid = uigridlayout(parent, [3 1]);
            grid.Padding = [8 8 8 8];
            grid.RowSpacing = 8;
            grid.BackgroundColor = c.sidebarBg;

            % Title
            titleLbl = uilabel(grid, ...
                'Text', 'Select Role', ...
                'FontSize', 11, ...
                'FontWeight', 'bold', ...
                'FontColor', c.textPrimary);

            % Role dropdown
            app.RoleDropDown = uidropdown(grid, ...
                'Placeholder', 'Loading roles...', ...
                'FontSize', 10, ...
                'FontColor', c.textPrimary, ...
                'BackgroundColor', c.panelBg, ...
                'ValueChangedFcn', @(~,~) app.onRoleSelected());

            % Role description
            descLbl = uilabel(grid, ...
                'Text', 'Choose a role for the AI assistant', ...
                'FontSize', 9, ...
                'FontColor', c.textMuted, ...
                'WordWrap', 'on');

            % Initialize role manager and populate dropdown
            app.RoleManager_ = mbdc.RoleManager();
            app.RoleManager_.loadRoles();
            roleNames = app.RoleManager_.getRoleNames();
            if ~isempty(roleNames)
                app.RoleDropDown.Items = roleNames;
                app.RoleDropDown.Value = roleNames{1};
            end
        end

        function buildProgressTab(app, parent)
            c = app.ThemeColors;

            grid = uigridlayout(parent, [1 1]);
            grid.Padding = [8 8 8 8];
            grid.BackgroundColor = c.sidebarBg;

            app.ProgressText = uitextarea(grid, ...
                'Editable', false, ...
                'FontSize', 9, ...
                'FontColor', c.textSecondary, ...
                'BackgroundColor', c.panelBg, ...
                'Value', {'No active task'});
        end

        function buildLogTab(app, parent)
            c = app.ThemeColors;

            grid = uigridlayout(parent, [1 1]);
            grid.Padding = [8 8 8 8];
            grid.BackgroundColor = c.sidebarBg;

            app.LogTextArea = uitextarea(grid, ...
                'Editable', false, ...
                'FontSize', 8, ...
                'FontName', 'Courier New', ...
                'FontColor', c.textSecondary, ...
                'BackgroundColor', c.panelBg);
        end

        function onRoleSelected(app)
        % onRoleSelected  Handle role dropdown selection change.
            if isempty(app.RoleDropDown.Value) || isempty(app.RoleManager_)
                return;
            end

            roleName = app.RoleDropDown.Value;
            role = app.RoleManager_.loadRole(roleName);

            if ~isempty(role) && ~isempty(role.systemPrompt)
                % Update session system prompt
                app.Session.SystemPrompt = role.systemPrompt;

                % Update AgentLoop if exists
                if ~isempty(app.AgentLoop_)
                    app.AgentLoop_.Session.SystemPrompt = role.systemPrompt;
                end

                % Show confirmation
                app.chatAppend('system', sprintf('Switched to role: %s', roleName));
            end
        end

        % ── Backend Init ────────────────────────────────────────────────

        function initBackend(app)
            % Create session manager
            app.SessionMgr = mbdc.SessionManager();

            % Try to load the most recent session, or create new
            sessions = app.SessionMgr.listSessions();
            if ~isempty(sessions)
                try
                    app.Session = app.SessionMgr.loadSession(sessions(1).sessionId);
                    app.chatAppend('system', sprintf('Loaded session from %s', sessions(1).createdAt));
                catch
                    app.Session = mbdc.ConversationSession();
                end
            else
                app.Session = mbdc.ConversationSession();
            end

            % Set default system prompt if not already set
            if isempty(app.Session.SystemPrompt)
                app.Session.SystemPrompt = mbdc.SettingsManager.defaultSystemPrompt();
            end

            app.updateSessionList();

            % Build Claude client from saved settings
            s = mbdc.SettingsManager.getAll();
            claude = mbdc.ClaudeClient(s.APIKey, ...
                'BaseURL',   s.BaseURL, ...
                'Model',     s.Model, ...
                'MaxTokens', s.MaxTokens);

            % Try to start MCP bridge
            mcp = [];
            if ~isempty(s.MCPBinaryPath) && isfile(s.MCPBinaryPath)
                try
                    mcp = mbdc.MCPBridge(s.MCPBinaryPath, ...
                        'MATLABRoot',  s.MATLABRoot, ...
                        'DisplayMode', s.DisplayMode);
                    mcp.start();
                    app.setStatus('MCP connected');
                catch ME
                    app.setStatus(['MCP failed: ' ME.message]);
                    fprintf('MCP initialization failed: %s\n', ME.message);
                end
            else
                app.setStatus('MCP not configured');
            end

            % Create agent loop
            app.AgentLoop_ = mbdc.AgentLoop(claude, mcp, app.Session);
            app.AgentLoop_.OnEvent = @(ev) app.onAgentEvent(ev);

            % Set initial LLM status (connected if we got here without error)
            app.AgentLoop_.setLLMStatus('connected');

            % Set MCP status based on whether MCP started successfully
            if ~isempty(mcp) && mcp.IsRunning
                app.AgentLoop_.setMCPStatus('connected');
            end

            % Initialize right sidebar components
            app.ActivityLog = mbdc.ActivityLogPanel();
            app.ProgressReporter_ = mbdc.ProgressReporter();
            app.ProgressReporter_.setTask('MBD Copilot Session', 0);
            app.ProgressReporter_.addMilestone('Initialization', 'completed');
            app.updateProgressDisplay();
        end

        function postWelcome(app)
            app.IsInitializing = false;  % Allow user input now
            app.chatAppend('system', ...
                'Welcome to MBD Copilot. Configure your API key in Settings, then start chatting.');
        end

        % ── Event Handlers ──────────────────────────────────────────────

        function onSend(app)
            if app.IsInitializing
                app.setStatus('Still initializing, please wait...');
                return;
            end
            if app.IsProcessing, return; end
            text = strtrim(strjoin(app.InputArea.Value, newline));
            if isempty(text), return; end

            app.InputArea.Value = {''};
            app.chatAppend('user', text);
            app.setProcessing(true);

            % Run agent loop in a timer to keep UI responsive
            t = timer('ExecutionMode','singleShot','StartDelay',0.01, ...
                'TimerFcn', @(~,~) app.runAgent(text));
            start(t);
        end

        function runAgent(app, text)
            % Use onCleanup to ensure IsProcessing is always reset
            cleanup = onCleanup(@() app.setProcessing(false));
            try
                % Check if AgentLoop is initialized
                if isempty(app.AgentLoop_) || ~isvalid(app.AgentLoop_)
                    app.dispatchError('Agent is still initializing. Please wait a moment and try again.');
                    return;
                end
                if app.AgentLoop_.IsRunning
                    app.dispatchError('A response is already in progress. Please wait.');
                    return;
                end
                app.AgentLoop_.run(text);
            catch ME
                % Show full error with stack trace in command window
                fprintf('[runAgent Error]\n');
                fprintf('  Message: %s\n', ME.message);
                fprintf('  Stack:\n');
                for i = 1:numel(ME.stack)
                    fprintf('    [%d] %s (line %d)\n', i, ME.stack(i).name, ME.stack(i).line);
                end
                app.dispatchError(ME.message);
            end
            % onCleanup will call setProcessing(false)
        end

        function dispatchError(app, msg)
        % dispatchError  Safely dispatch an error message to the UI.
            try
                app.onAgentEvent(struct('type','error','message', msg));
            catch
                % If UI dispatch fails, at least show in command window
                fprintf('[dispatchError] Failed to update UI: %s\n', msg);
            end
        end

        function onAgentEvent(app, ev)
            % Called from timer thread — use drawnow to update UI
            if ~isstruct(ev) || ~isfield(ev, 'type')
                return;
            end

            % Log to debug window (if open)
            app.onDebugEvent(ev);

            % Log to activity log (right sidebar)
            app.logEventToActivityLog(ev);

            switch ev.type
                case 'assistantText'
                    if isfield(ev, 'text')
                        app.chatAppend('assistant', ev.text);
                    end
                case 'toolCall'
                    if isfield(ev, 'toolName') && isfield(ev, 'toolInput')
                        app.chatToolCall(ev.toolName, ev.toolInput, [], false);
                    end
                case 'toolResult'
                    if isfield(ev, 'toolName') && isfield(ev, 'result') && isfield(ev, 'isError')
                        app.chatToolCall(ev.toolName, [], ev.result, ev.isError);
                    end
                case 'thinking'
                    if isfield(ev, 'visible')
                        app.chatSetTyping(ev.visible);
                    end
                case 'error'
                    if isfield(ev, 'message')
                        app.chatAppend('system', ['Error: ' ev.message]);
                        app.setStatus(['Error: ' ev.message], 'error');
                    end
                case 'done'
                    app.setStatus('Ready', 'connected');
                case 'llmConnected'
                    app.updateConnectionStatus('llm', 'connected');
                case 'llmDisconnected'
                    app.updateConnectionStatus('llm', 'disconnected');
                case 'llmError'
                    app.updateConnectionStatus('llm', 'error');
                case 'mcpConnected'
                    app.updateConnectionStatus('mcp', 'connected');
                case 'mcpDisconnected'
                    app.updateConnectionStatus('mcp', 'disconnected');
                case 'mcpError'
                    app.updateConnectionStatus('mcp', 'error');
            end
            drawnow limitrate
        end

        function onKeyPress(app, event)
            % Enter (without Shift) sends the message
            if strcmp(event.Key, 'return') && ~any(strcmp(event.Modifier, 'shift'))
                app.onSend();
            end
        end

        function onAttachModel(app)
            try
                m = string(bdroot(gcs));
                if m == ""
                    app.setStatus('No active Simulink model (gcs).');
                    return;
                end
                app.ModelInfoLabel.Text = ['Attached: ' char(m)];
                app.ModelInfoLabel.FontColor = [0.3 0.8 0.5];
                app.chatAppend('system', ['Attached model: ' char(m)]);
                app.setStatus(['Model attached: ' char(m)]);
            catch ME
                app.setStatus(['Cannot attach model: ' ME.message]);
            end
        end

        function onClear(app)
            sel = uiconfirm(app.UIFigure, ...
                'Clear the current conversation? This cannot be undone.', ...
                'Clear Chat', ...
                'Options', {'Clear', 'Cancel'}, ...
                'DefaultOption', 2, 'CancelOption', 2);
            if strcmp(sel, 'Clear')
                app.Session.clear();
                app.chatClear();
                app.chatAppend('system', 'Conversation cleared.');
            end
        end

        function onNewSession(app)
            % Save current session before creating new one
            if ~isempty(app.Session) && app.Session.messageCount() > 0
                try
                    app.SessionMgr.saveSession(app.Session);
                catch ME
                    fprintf('Warning: Failed to save current session: %s\n', ME.message);
                end
            end

            % Create new session
            app.Session = mbdc.ConversationSession();
            app.AgentLoop_.Session = app.Session;
            app.chatClear();
            app.chatAppend('system', 'New session started.');
            app.updateSessionList();
        end

        function onShowSessionHistory(app)
            % Show session history in a popup list
            sessions = app.SessionMgr.listSessions();
            if isempty(sessions)
                uialert(app.UIFigure, 'No session history found.', 'Session History');
                return;
            end

            % Convert to string array for listdlg
            sessionNames = strings(length(sessions), 1);
            for i = 1:length(sessions)
                sessionNames(i) = string(sessions(i).sessionId);
            end

            % Create selection dialog
            [selection, confirmed] = listdlg(...
                'PromptString', 'Select a session:', ...
                'SelectionMode', 'single', ...
                'ListString', sessionNames, ...
                'ListSize', [300, 200], ...
                'CancelString', 'Cancel');

            if confirmed && selection > 0
                % Save current session first
                if ~isempty(app.Session) && app.Session.messageCount() > 0
                    app.SessionMgr.saveSession(app.Session);
                end

                % Load selected session
                sessionId = sessions(selection).sessionId;
                app.Session = app.SessionMgr.loadSession(sessionId);
                app.AgentLoop_.Session = app.Session;

                % Update UI
                app.chatClear();
                app.chatAppend('system', sprintf('Loaded session: %s', char(sessionId)));
                app.updateSessionList();
            end
        end

        function onSessionSelected(app)
            % Switch to selected session
            if isempty(app.SessionList.Value)
                return;
            end

            % Save current session first
            if ~isempty(app.Session) && app.Session.messageCount() > 0
                try
                    app.SessionMgr.saveSession(app.Session);
                catch ME
                    fprintf('Warning: Failed to save current session: %s\n', ME.message);
                end
            end

            % Extract session ID from list item
            selectedItem = app.SessionList.Value;
            % Format is "Session <id> - <date> (<count> msgs)"
            tokens = split(selectedItem, ' ');
            if numel(tokens) >= 2
                sessionId = tokens{2};

                try
                    % Load selected session
                    app.Session = app.SessionMgr.loadSession(sessionId);
                    app.AgentLoop_.Session = app.Session;

                    % Rebuild chat UI from session messages
                    app.chatClear();
                    app.rebuildChatFromSession();
                    app.chatAppend('system', sprintf('Switched to session %s', sessionId));
                catch ME
                    app.chatAppend('system', sprintf('Failed to load session: %s', ME.message));
                end
            end
        end

        function onDeleteSession(app)
            % Delete selected session
            if isempty(app.SessionList.Value)
                uialert(app.UIFigure, 'Please select a session to delete.', 'No Selection');
                return;
            end

            % Extract session ID from list item
            selectedItem = app.SessionList.Value;
            tokens = split(selectedItem, ' ');
            if numel(tokens) >= 2
                sessionId = tokens{2};

                % Confirm deletion
                sel = uiconfirm(app.UIFigure, ...
                    sprintf('Delete session %s? This cannot be undone.', sessionId), ...
                    'Delete Session', ...
                    'Options', {'Delete', 'Cancel'}, ...
                    'DefaultOption', 2, 'CancelOption', 2, ...
                    'Icon', 'warning');

                if strcmp(sel, 'Delete')
                    try
                        % Don't delete current session
                        if strcmp(sessionId, char(app.Session.SessionId))
                            uialert(app.UIFigure, ...
                                'Cannot delete the current active session. Switch to another session first.', ...
                                'Cannot Delete');
                            return;
                        end

                        app.SessionMgr.deleteSession(sessionId);
                        app.updateSessionList();
                        app.chatAppend('system', sprintf('Deleted session %s', sessionId));
                    catch ME
                        uialert(app.UIFigure, ...
                            sprintf('Failed to delete session: %s', ME.message), ...
                            'Delete Failed', 'Icon', 'error');
                    end
                end
            end
        end

        function onClose(app)
            % Save current session before closing
            if ~isempty(app.Session) && app.Session.messageCount() > 0
                try
                    app.SessionMgr.saveSession(app.Session);
                catch ME
                    fprintf('Warning: Failed to save session on close: %s\n', ME.message);
                end
            end

            sel = uiconfirm(app.UIFigure, ...
                'Close MBD Copilot?', 'Confirm', ...
                'Options', {'Close', 'Cancel'}, ...
                'DefaultOption', 2, 'CancelOption', 2);
            if strcmp(sel, 'Close')
                delete(app);
            end
        end

        % ── Debug Window ──────────────────────────────────────────────

        function toggleDebugWindow(app)
            if isempty(app.DebugFigure) || ~isvalid(app.DebugFigure)
                app.openDebugWindow();
            else
                figure(app.DebugFigure);
            end
        end

        function openDebugWindow(app)
            c = app.ThemeColors;

            app.DebugFigure = uifigure( ...
                'Name',        'MBD Copilot - Debug Console', ...
                'Position',    [100 100 800 600], ...
                'Color',       c.background, ...
                'WindowStyle', 'docked');

            debugGrid = uigridlayout(app.DebugFigure, [1 1]);
            debugGrid.Padding = [5 5 5 5];

            toolbarGrid = uigridlayout(debugGrid, [1 4]);
            toolbarGrid.RowHeight = {30};
            toolbarGrid.ColumnSpacing = 5;

            uilabel(toolbarGrid, ...
                'Text', 'Debug Console - LLM Conversation Log', ...
                'FontSize', 11, 'FontColor', c.textPrimary);

            uibutton(toolbarGrid, 'push', ...
                'Text', 'Clear', ...
                'FontSize', 10, ...
                'ButtonPushedFcn', @(~,~) app.clearDebugLog());

            uibutton(toolbarGrid, 'push', ...
                'Text', 'Copy', ...
                'FontSize', 10, ...
                'ButtonPushedFcn', @(~,~) app.copyDebugLog());

            uilabel(toolbarGrid, 'Text', '');

            app.DebugTextArea = uitextarea(debugGrid, ...
                'Editable',     false, ...
                'FontName',    'Courier New', ...
                'FontSize',    9, ...
                'FontColor',   c.textPrimary, ...
                'BackgroundColor', c.panelBg, ...
                'Value',       {app.getDebugHeader()}, ...
                'Layout',     matlab.ui.layout.GridLayoutOptions('Row', 2, 'Column', 1));
        end

        function txt = getDebugHeader(app)
            % Ensure we have a system prompt
            sysPrompt = '';
            try
                if ~isempty(app.Session) && ~isempty(app.Session.SystemPrompt)
                    sysPrompt = app.Session.SystemPrompt;
                end
            catch
                % Fallback to default
            end
            if isempty(sysPrompt)
                sysPrompt = mbdc.SettingsManager.defaultSystemPrompt();
            end

            txt = sprintf([...
                '================================================================================\n', ...
                'MBD Copilot - Debug Console\n', ...
                '================================================================================\n', ...
                'Time: %s\n', ...
                'API: %s\n', ...
                'Model: %s\n', ...
                '--------------------------------------------------------------------------------\n', ...
                'SYSTEM PROMPT:\n', ...
                '--------------------------------------------------------------------------------\n', ...
                '%s\n', ...
                '================================================================================\n', ...
                'CONVERSATION LOG:\n', ...
                '================================================================================\n'], ...
                char(datetime('now')), ...
                mbdc.SettingsManager.get('BaseURL', 'https://api.anthropic.com'), ...
                mbdc.SettingsManager.get('Model', 'claude-sonnet-4-6'), ...
                sysPrompt);
        end

        function onDebugEvent(app, ev)
            if isempty(app.DebugTextArea) || ~isvalid(app.DebugTextArea)
                return;
            end

            try
                ts = char(datetime('now', 'Format', 'HH:mm:ss.SSS'));
                line = '';

                switch ev.type
                    case 'thinking'
                        msg = '';
                        if isfield(ev, 'message'), msg = ev.message; end
                        line = sprintf('[%s] THINKING: %s', ts, msg);

                    case 'toolCall'
                        toolName = '';
                        if isfield(ev, 'toolName'), toolName = ev.toolName; end
                        line = sprintf('[%s] TOOL_CALL: %s', ts, toolName);
                        if isfield(ev, 'toolInput') && ~isempty(fieldnames(ev.toolInput))
                            argsJson = jsonencode(ev.toolInput);
                            line = sprintf('%s\n         Args: %s', line, argsJson);
                        end

                    case 'toolResult'
                        toolName = '';
                        if isfield(ev, 'toolName'), toolName = ev.toolName; end
                        isError = false;
                        if isfield(ev, 'isError'), isError = ev.isError; end
                        result = '';
                        if isfield(ev, 'result'), result = ev.result; end
                        status = 'OK';
                        if isError, status = 'ERROR'; end
                        if length(result) > 300
                            result = [result(1:300), '...'];
                        end
                        line = sprintf('[%s] TOOL_RESULT [%s]: %s\n         Tool: %s', ts, status, result, toolName);

                    case 'statusUpdate'
                        msg = '';
                        if isfield(ev, 'message'), msg = ev.message; end
                        line = sprintf('[%s] STATUS: %s', ts, msg);

                    case 'error'
                        msg = '';
                        if isfield(ev, 'message'), msg = ev.message; end
                        line = sprintf('[%s] ERROR: %s', ts, msg);

                    case 'done'
                        line = sprintf('[%s] DONE', ts);

                    case 'assistantText'
                        txt = '';
                        if isfield(ev, 'text'), txt = ev.text; end
                        if length(txt) > 200
                            txt = [txt(1:200), '...'];
                        end
                        line = sprintf('[%s] ASSISTANT_TEXT: %s', ts, txt);
                end

                if ~isempty(line)
                    currentValue = app.DebugTextArea.Value;
                    if iscell(currentValue)
                        currentValue{end+1} = line;
                    else
                        currentValue = {currentValue; line};
                    end
                    app.DebugTextArea.Value = currentValue;
                    drawnow;
                end
            catch
            end
        end

        function clearDebugLog(app)
            if ~isempty(app.DebugTextArea) && isvalid(app.DebugTextArea)
                app.DebugTextArea.Value = {app.getDebugHeader()};
            end
        end

        function copyDebugLog(app)
            if ~isempty(app.DebugTextArea) && isvalid(app.DebugTextArea)
                clipContent = strjoin(app.DebugTextArea.Value, newline);
                clipboard('copy', clipContent);
                app.setStatus('Debug log copied to clipboard');
            end
        end

        % ── Settings Panel ──────────────────────────────────────────────

        function openSettings(app)
            try
                mbdc.SettingsDialog.open(app.UIFigure, @(s) app.applySettings(s));
            catch ME
                fprintf('Error opening settings dialog: %s\n', ME.message);
                fprintf('Stack trace:\n');
                for k = 1:length(ME.stack)
                    fprintf('  %s (line %d)\n', ME.stack(k).name, ME.stack(k).line);
                end
                uialert(app.UIFigure, ['Cannot open settings: ' ME.message], ...
                    'Settings Error', 'Icon', 'error');
            end
        end

        function applySettings(app, s)
            oldTheme = mbdc.SettingsManager.get('Theme', 'dark');
            mbdc.SettingsManager.applyAll(s);
            newTheme = s.Theme;

            try
                if ~isempty(app.AgentLoop_) && ~isempty(app.AgentLoop_.MCP)
                    app.AgentLoop_.MCP.stop();
                end
            catch; end

            % If theme changed, rebuild UI
            if ~strcmp(oldTheme, newTheme)
                app.ThemeColors = mbdc.ThemeManager.getColors(newTheme);
                app.rebuildUIWithTheme();
            end

            app.initBackend();
            app.chatAppend('system', 'Settings saved.');
        end

        function rebuildUIWithTheme(app)
        % rebuildUIWithTheme  Rebuild UI components with new theme colors.
            c = app.ThemeColors;

            % Update main window
            app.UIFigure.Color = c.background;
            app.MainGrid.BackgroundColor = c.background;

            % Update sidebar
            app.SidePanel.BackgroundColor = c.sidebarBg;
            app.SideGrid.BackgroundColor = c.sidebarBg;
            app.TitleLabel.FontColor = c.textPrimary;
            app.NewSessionBtn.FontColor = c.textPrimary;
            app.NewSessionBtn.BackgroundColor = c.buttonBg;
            app.SessionList.FontColor = c.textSecondary;
            app.SessionList.BackgroundColor = c.sidebarBg;
            app.DeleteSessionBtn.FontColor = c.error;
            app.DeleteSessionBtn.BackgroundColor = c.buttonBg;

            % Update chat area
            app.ChatPanel.BackgroundColor = c.chatBg;
            app.ChatGrid.BackgroundColor = c.chatBg;
            app.ModelInfoLabel.FontColor = c.textMuted;
            app.InputArea.FontColor = c.textSecondary;
            app.InputArea.BackgroundColor = c.panelBg;
            app.AttachModelBtn.FontColor = c.textTertiary;
            app.AttachModelBtn.BackgroundColor = c.buttonBg;
            app.ClearBtn.FontColor = c.textTertiary;
            app.ClearBtn.BackgroundColor = c.buttonBg;
            app.SendBtn.BackgroundColor = c.primaryButton;
            app.StatusLabel.FontColor = c.textDim;

            drawnow;
        end

        % ── Chat UI Helpers ─────────────────────────────────────────────

        function chatAppend(app, role, text)
            if isempty(app.ChatHTML) || ~isvalid(app.ChatHTML), return; end
            % Escape text for JavaScript
            textEscaped = strrep(text, '\', '\\');
            textEscaped = strrep(textEscaped, '''', '\''');
            textEscaped = strrep(textEscaped, newline, '\n');
            jsCode = sprintf('appendMessage(''%s'', ''%s'');', role, textEscaped);
            try
                app.ChatHTML.executeScript(jsCode);
            catch
                % Fallback: set Data property
                app.ChatHTML.Data = struct('action','appendMessage','role',role,'text',text);
            end
            drawnow;
        end

        function onHTMLDataChanged(~, ~)
            % Not used - kept for compatibility
        end

        function chatToolCall(app, toolName, args, result, isError)
            if isempty(app.ChatHTML) || ~isvalid(app.ChatHTML), return; end
            argsStr = '';
            if ~isempty(args)
                try; argsStr = jsonencode(args); catch; argsStr = char(string(args)); end
            end
            resultStr = '';
            if ~isempty(result)
                resultStr = char(string(result));
            end

            % Escape for JavaScript
            toolNameEsc = strrep(toolName, '''', '\''');
            argsEsc = strrep(argsStr, '''', '\''');
            argsEsc = strrep(argsEsc, newline, '\n');
            resultEsc = strrep(resultStr, '''', '\''');
            resultEsc = strrep(resultEsc, newline, '\n');

            isErrorStr = 'false';
            if isError, isErrorStr = 'true'; end

            if isempty(resultStr)
                resultParam = 'null';
            else
                resultParam = sprintf('''%s''', resultEsc);
            end

            jsCode = sprintf('appendToolCall(''%s'', ''%s'', %s, %s);', ...
                toolNameEsc, argsEsc, resultParam, isErrorStr);

            try
                app.ChatHTML.executeScript(jsCode);
            catch
                app.ChatHTML.Data = struct('action','appendToolCall', ...
                    'toolName', toolName, 'args', argsStr, ...
                    'result', resultStr, 'isError', isError);
            end
            drawnow;
        end

        function chatSetTyping(app, visible)
            if isempty(app.ChatHTML) || ~isvalid(app.ChatHTML), return; end
            if visible
                visStr = 'true';
            else
                visStr = 'false';
            end
            jsCode = sprintf('setTyping(%s);', visStr);
            try
                app.ChatHTML.executeScript(jsCode);
            catch
                app.ChatHTML.Data = struct('action','setTyping','visible',visible);
            end
            drawnow;
        end

        function chatClear(app)
            if isempty(app.ChatHTML) || ~isvalid(app.ChatHTML), return; end
            try
                app.ChatHTML.executeScript('clearChat();');
            catch
                app.ChatHTML.Data = struct('action','clearChat');
            end
            drawnow;
        end

        function chatSetTheme(app, theme)
            if isempty(app.ChatHTML) || ~isvalid(app.ChatHTML), return; end
            jsCode = sprintf('setTheme(''%s'');', theme);
            try
                app.ChatHTML.executeScript(jsCode);
            catch
                app.ChatHTML.Data = struct('action','setTheme','theme',theme);
            end
            drawnow;
        end

        function setStatus(app, txt, severity)
        % setStatus  Update status label text and optionally color.
        %   severity: 'connected' (green), 'disconnected' (red), 'error' (red),
        %             'waiting' (yellow), or 'ready' (default dim)
            if nargin < 3, severity = 'ready'; end

            try
                if isempty(app.StatusLabel) || ~isvalid(app.StatusLabel), return; end
                app.StatusLabel.Text = char(txt);

                % Set color based on severity
                switch severity
                    case 'connected'
                        app.StatusLabel.FontColor = [0.30 0.80 0.50];  % Green
                    case {'disconnected', 'error'}
                        app.StatusLabel.FontColor = [0.90 0.50 0.50];  % Red
                    case 'waiting'
                        app.StatusLabel.FontColor = [0.90 0.70 0.30];  % Yellow
                    otherwise
                        app.StatusLabel.FontColor = app.ThemeColors.textDim;
                end

                drawnow limitrate
            catch
                % Silently ignore status update errors
            end
        end

        function updateConnectionStatus(app, connectionType, status)
        % updateConnectionStatus  Update LLM/MCP connection status display.
        %   connectionType: 'llm' or 'mcp'
        %   status: 'connected', 'disconnected', or 'error'
            if isempty(app.AgentLoop_), return; end

            % Update the appropriate status property
            if strcmp(connectionType, 'llm')
                app.AgentLoop_.LLMStatus = status;
            else
                app.AgentLoop_.MCPStatus = status;
            end

            % Build composite status string
            llmStatus = app.AgentLoop_.LLMStatus;
            mcpStatus = app.AgentLoop_.MCPStatus;

            llmStr = 'LLM: ';
            switch llmStatus
                case 'connected', llmStr = [llmStr '✓ 已连接']; %#ok<AGROW>
                case 'disconnected', llmStr = [llmStr '✗ 已断开']; %#ok<AGROW>
                case 'error', llmStr = [llmStr '⚠ 错误']; %#ok<AGROW>
                otherwise, llmStr = [llmStr '? 未知']; %#ok<AGROW>
            end

            mcpStr = 'MCP: ';
            switch mcpStatus
                case 'connected', mcpStr = [mcpStr '✓ 已连接']; %#ok<AGROW>
                case 'disconnected', mcpStr = [mcpStr '✗ 已断开']; %#ok<AGROW>
                case 'error', mcpStr = [mcpStr '⚠ 错误']; %#ok<AGROW>
                otherwise, mcpStr = [mcpStr '? 未知']; %#ok<AGROW>
            end

            statusText = [llmStr, ' | ', mcpStr];

            % Determine worst-case color
            if strcmp(llmStatus, 'error') || strcmp(mcpStatus, 'error')
                app.setStatus(statusText, 'error');
            elseif strcmp(llmStatus, 'disconnected') || strcmp(mcpStatus, 'disconnected')
                app.setStatus(statusText, 'disconnected');
            elseif strcmp(llmStatus, 'connected') && strcmp(mcpStatus, 'connected')
                app.setStatus(statusText, 'connected');
            else
                app.setStatus(statusText);
            end
        end

        function updateProgressDisplay(app)
        % updateProgressDisplay  Update the progress text area in right sidebar.
            if isempty(app.ProgressReporter_) || ~isvalid(app.ProgressReporter_)
                return;
            end
            if isempty(app.ProgressText) || ~isvalid(app.ProgressText)
                return;
            end

            try
                report = app.ProgressReporter_.getFormattedReport();
                app.ProgressText.Value = report;
            catch
                % Silently ignore
            end
        end

        function logEventToActivityLog(app, ev)
        % logEventToActivityLog  Log an event to the activity log panel.
            if isempty(app.ActivityLog) || ~isvalid(app.ActivityLog)
                return;
            end

            try
                switch ev.type
                    case 'thinking'
                        if isfield(ev, 'message')
                            app.ActivityLog.appendLog('THOUGHT', ev.message);
                        else
                            app.ActivityLog.appendLog('THOUGHT', 'Processing...');
                        end

                    case 'toolCall'
                        if isfield(ev, 'toolName')
                            argsStr = '';
                            if isfield(ev, 'toolInput') && ~isempty(fieldnames(ev.toolInput))
                                argsStr = jsonencode(ev.toolInput);
                            end
                            app.ActivityLog.appendLog('TOOL_CALL', ...
                                sprintf('%s %s', ev.toolName, argsStr));
                        end

                    case 'toolResult'
                        if isfield(ev, 'toolName')
                            status = 'OK';
                            if isfield(ev, 'isError') && ev.isError
                                status = 'ERROR';
                            end
                            resultStr = '';
                            if isfield(ev, 'result')
                                resultStr = ev.result;
                                if length(resultStr) > 200
                                    resultStr = [resultStr(1:200), '...'];
                                end
                            end
                            app.ActivityLog.appendLog('TOOL_RESULT', ...
                                sprintf('[%s] %s: %s', status, ev.toolName, resultStr));
                        end

                    case 'assistantText'
                        if isfield(ev, 'text')
                            txt = ev.text;
                            if length(txt) > 200
                                txt = [txt(1:200), '...'];
                            end
                            app.ActivityLog.appendLog('RESPONSE', txt);
                        end

                    case 'error'
                        if isfield(ev, 'message')
                            app.ActivityLog.appendLog('ERROR', ev.message);
                        end

                    case 'statusUpdate'
                        if isfield(ev, 'message')
                            app.ActivityLog.appendLog('STATUS', ev.message);
                        end

                    case 'llmConnected'
                        app.ActivityLog.appendLog('STATUS', 'LLM connected');

                    case 'llmDisconnected'
                        app.ActivityLog.appendLog('STATUS', 'LLM disconnected');

                    case 'mcpConnected'
                        app.ActivityLog.appendLog('STATUS', 'MCP connected');

                    case 'mcpDisconnected'
                        app.ActivityLog.appendLog('STATUS', 'MCP disconnected');

                    case 'done'
                        app.ActivityLog.appendLog('STATUS', 'Session complete');
                end

                % Update the log display
                app.updateActivityLog();
            catch
                % Silently ignore
            end
        end

        function updateActivityLog(app)
        % updateActivityLog  Update the activity log text area in right sidebar.
            if isempty(app.ActivityLog) || ~isvalid(app.ActivityLog)
                return;
            end
            if isempty(app.LogTextArea) || ~isvalid(app.LogTextArea)
                return;
            end

            try
                logText = app.ActivityLog.getFormattedLogLimited(200);
                app.LogTextArea.Value = logText;
                drawnow;
            catch
                % Silently ignore
            end
        end

        function setProcessing(app, tf)
            app.IsProcessing = tf;
            if isvalid(app.SendBtn)
                app.SendBtn.Enable = ~tf;
            end
            app.chatSetTyping(tf);
            if tf
                app.setStatus('Processing...');
            else
                app.setStatus('Ready');
            end
            drawnow limitrate
        end

        function updateSessionList(app)
            if isempty(app.SessionList) || ~isvalid(app.SessionList), return; end

            % Get all saved sessions
            sessions = app.SessionMgr.listSessions();

            % Update tooltip with session count
            if isempty(sessions)
                app.SessionList.Tooltip = 'Session History (0 sessions)';
            else
                app.SessionList.Tooltip = sprintf('Session History (%d sessions)', numel(sessions));
            end
        end

        function rebuildChatFromSession(app)
        % rebuildChatFromSession  Rebuild chat UI from loaded session messages.
            messages = app.Session.getMessages();

            for k = 1:numel(messages)
                msg = messages{k};

                if strcmp(msg.role, 'user')
                    % User message
                    if ischar(msg.content) || isstring(msg.content)
                        app.chatAppend('user', char(msg.content));
                    end

                elseif strcmp(msg.role, 'assistant')
                    % Assistant message - may contain text and tool_use blocks
                    if ischar(msg.content) || isstring(msg.content)
                        app.chatAppend('assistant', char(msg.content));
                    elseif iscell(msg.content)
                        for b = 1:numel(msg.content)
                            blk = msg.content{b};
                            if isstruct(blk) && isfield(blk, 'type')
                                if strcmp(blk.type, 'text') && isfield(blk, 'text')
                                    app.chatAppend('assistant', blk.text);
                                elseif strcmp(blk.type, 'tool_use')
                                    % Show tool call (without result for now)
                                    app.chatToolCall(blk.name, blk.input, '', false);
                                end
                            end
                        end
                    end
                end
            end
        end

    end

    % ════════════════════════════════════════════════════════════════════
    methods (Static)
        function addSrcPath()
        % addSrcPath  Ensure src folder is in MATLAB path
            srcPath = fileparts(mfilename('fullpath'));
            srcPath = fullfile(srcPath, 'src');
            if ~contains(path, srcPath)
                addpath(genpath(srcPath));
            end
        end

        function closeAllInstances()
        % closeAllInstances  Close all MBD Copilot windows
            figs = findall(0, 'Type', 'figure', 'Name', 'MBD Copilot');
            for i = 1:numel(figs)
                try delete(figs(i)); end
            end
        end

        function app = run(varargin)
        % run  Launch MBD Copilot
        %   MBDCopilot.run()                - Opens as docked panel (default)
        %   MBDCopilot.run('standalone')    - Opens as standalone window

            % Ensure src path is available
            MBDCopilot.addSrcPath();

            % Check if already running
            existingFigs = findall(0, 'Type', 'figure', 'Name', 'MBD Copilot');
            if ~isempty(existingFigs)
                % Ask user if they want to close existing instance
                answer = questdlg(...
                    'MBD Copilot is already running. Close existing window and open new one?',...
                    'MBD Copilot Already Running',...
                    'Yes, Close and Reopen', 'Cancel', 'Cancel');

                if strcmp(answer, 'Cancel')
                    disp('MBD Copilot launch cancelled.');
                    app = [];
                    return;
                end

                % Close existing instances
                MBDCopilot.closeAllInstances();
                pause(0.3);  % Wait for cleanup
            end

            docked = true;  % Default to docked
            if nargin > 0 && strcmpi(varargin{1}, 'standalone')
                docked = false;
            end

            app = MBDCopilot('Docked', docked);
        end
    end

end
