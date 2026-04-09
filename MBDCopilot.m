classdef MBDCopilot < handle
% MBDCopilot  Main app class for MBD Copilot.
%
% Provides a Simulink Copilot-style chat UI backed by Claude API + MATLAB MCP.
%
% Usage (from MATLAB command window or Apps Gallery):
%   MBDCopilot.run()
%   % or
%   app = MBDCopilot();

    properties (Access = private)
        % ── UI ──────────────────────────────────────────────────────────
        UIFigure        matlab.ui.Figure
        MainGrid        matlab.ui.container.GridLayout

        % Left sidebar
        SidePanel       matlab.ui.container.Panel
        SideGrid        matlab.ui.container.GridLayout
        TitleLabel      matlab.ui.control.Label
        NewSessionBtn   matlab.ui.control.Button
        SessionList     matlab.ui.control.ListBox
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

        % ── Backend ─────────────────────────────────────────────────────
        Session         mbdc.ConversationSession
        AgentLoop_      mbdc.AgentLoop      % underscore avoids name clash
        IsProcessing    logical = false

        % ── Resources ───────────────────────────────────────────────────
        ResourceDir     string
    end

    % ════════════════════════════════════════════════════════════════════
    methods

        function app = MBDCopilot()
            app.ResourceDir = fullfile(fileparts(mfilename('fullpath')), 'resources');
            app.buildUI();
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
        end

    end

    % ════════════════════════════════════════════════════════════════════
    methods (Access = private)

        % ── UI Construction ─────────────────────────────────────────────

        function buildUI(app)
            app.UIFigure = uifigure( ...
                'Name',     'MBD Copilot', ...
                'Position', [80 80 1100 720], ...
                'Color',    [0.13 0.13 0.13]);
            app.UIFigure.CloseRequestFcn = @(~,~) app.onClose();

            app.MainGrid = uigridlayout(app.UIFigure, [1 2]);
            app.MainGrid.ColumnWidth  = {220, '1x'};
            app.MainGrid.RowHeight    = {'1x'};
            app.MainGrid.Padding      = [0 0 0 0];
            app.MainGrid.ColumnSpacing = 0;
            app.MainGrid.BackgroundColor = [0.13 0.13 0.13];

            app.buildSidebar();
            app.buildChatArea();
        end

        function buildSidebar(app)
            app.SidePanel = uipanel(app.MainGrid, ...
                'BackgroundColor', [0.15 0.15 0.15], ...
                'BorderType', 'none');

            app.SideGrid = uigridlayout(app.SidePanel, [5 1]);
            app.SideGrid.RowHeight    = {44, 36, '1x', 1, 36};
            app.SideGrid.Padding      = [8 8 8 8];
            app.SideGrid.RowSpacing   = 6;
            app.SideGrid.BackgroundColor = [0.15 0.15 0.15];

            % Title
            app.TitleLabel = uilabel(app.SideGrid, ...
                'Text',      'MBD Copilot', ...
                'FontSize',  15, ...
                'FontWeight','bold', ...
                'FontColor', [0.9 0.9 0.9], ...
                'HorizontalAlignment', 'left');

            % New session button
            app.NewSessionBtn = uibutton(app.SideGrid, 'push', ...
                'Text',             '+ New Session', ...
                'FontSize',         12, ...
                'FontColor',        [0.9 0.9 0.9], ...
                'BackgroundColor',  [0.22 0.22 0.22], ...
                'ButtonPushedFcn',  @(~,~) app.onNewSession());

            % Session list
            app.SessionList = uilistbox(app.SideGrid, ...
                'Items',            {}, ...
                'FontSize',         11, ...
                'FontColor',        [0.8 0.8 0.8], ...
                'BackgroundColor',  [0.15 0.15 0.15], ...
                'ValueChangedFcn',  @(~,~) app.onSessionSelected());

            % Divider (empty panel)
            uipanel(app.SideGrid, 'BackgroundColor', [0.25 0.25 0.25], 'BorderType','none');

            % Settings button
            app.SettingsBtn = uibutton(app.SideGrid, 'push', ...
                'Text',             'Settings', ...
                'FontSize',         11, ...
                'FontColor',        [0.7 0.7 0.7], ...
                'BackgroundColor',  [0.20 0.20 0.20], ...
                'ButtonPushedFcn',  @(~,~) app.openSettings());
        end

        function buildChatArea(app)
            app.ChatPanel = uipanel(app.MainGrid, ...
                'BackgroundColor', [0.12 0.12 0.12], ...
                'BorderType', 'none');

            app.ChatGrid = uigridlayout(app.ChatPanel, [4 1]);
            app.ChatGrid.RowHeight    = {24, '1x', 110, 28};
            app.ChatGrid.Padding      = [10 8 10 8];
            app.ChatGrid.RowSpacing   = 6;
            app.ChatGrid.BackgroundColor = [0.12 0.12 0.12];

            % Model info bar
            app.ModelInfoLabel = uilabel(app.ChatGrid, ...
                'Text',      'No model attached', ...
                'FontSize',  10, ...
                'FontColor', [0.5 0.5 0.5], ...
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

            % Input row (textarea + buttons)
            inputGrid = uigridlayout(app.ChatGrid, [1 4]);
            inputGrid.ColumnWidth   = {'1x', 80, 80, 80};
            inputGrid.RowHeight     = {110};
            inputGrid.ColumnSpacing = 6;
            inputGrid.Padding       = [0 0 0 0];
            inputGrid.BackgroundColor = [0.12 0.12 0.12];

            app.InputArea = uitextarea(inputGrid, ...
                'Placeholder',      'Ask MBD Copilot... (Shift+Enter for newline, Enter to send)', ...
                'FontSize',         12, ...
                'FontColor',        [0.85 0.85 0.85], ...
                'BackgroundColor',  [0.18 0.18 0.18], ...
                'ValueChangedFcn',  @(~,~) []);
            % Key press handled via figure KeyPressFcn
            app.UIFigure.KeyPressFcn = @(~,e) app.onKeyPress(e);

            btnGrid = uigridlayout(inputGrid, [3 1]);
            btnGrid.RowHeight     = {'1x','1x','1x'};
            btnGrid.ColumnWidth   = {'1x'};
            btnGrid.RowSpacing    = 4;
            btnGrid.Padding       = [0 0 0 0];
            btnGrid.BackgroundColor = [0.12 0.12 0.12];
            btnGrid.Layout.Column = 2;

            app.AttachModelBtn = uibutton(btnGrid, 'push', ...
                'Text',            'Attach Model', ...
                'FontSize',        10, ...
                'FontColor',       [0.7 0.7 0.7], ...
                'BackgroundColor', [0.22 0.22 0.22], ...
                'ButtonPushedFcn', @(~,~) app.onAttachModel());

            app.ClearBtn = uibutton(btnGrid, 'push', ...
                'Text',            'Clear', ...
                'FontSize',        10, ...
                'FontColor',       [0.7 0.7 0.7], ...
                'BackgroundColor', [0.22 0.22 0.22], ...
                'ButtonPushedFcn', @(~,~) app.onClear());

            app.SendBtn = uibutton(btnGrid, 'push', ...
                'Text',            'Send', ...
                'FontSize',        11, ...
                'FontWeight',      'bold', ...
                'FontColor',       [1 1 1], ...
                'BackgroundColor', [0.05 0.39 0.61], ...
                'ButtonPushedFcn', @(~,~) app.onSend());

            % Status bar
            app.StatusLabel = uilabel(app.ChatGrid, ...
                'Text',      'Ready', ...
                'FontSize',  10, ...
                'FontColor', [0.45 0.45 0.45], ...
                'HorizontalAlignment', 'left');
        end

        % ── Backend Init ────────────────────────────────────────────────

        function initBackend(app)
            % Create a new session
            app.Session = mbdc.ConversationSession();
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
                    app.setStatus(['MCP start failed: ' ME.message]);
                end
            else
                app.setStatus('MCP not configured — set path in Settings');
            end

            % Build agent loop
            app.AgentLoop_ = mbdc.AgentLoop(claude, mcp, app.Session);
            app.AgentLoop_.OnEvent = @(ev) app.onAgentEvent(ev);
        end

        function postWelcome(app)
            app.chatAppend('system', ...
                'Welcome to MBD Copilot. Configure your API key in Settings, then start chatting.');
        end

        % ── Event Handlers ──────────────────────────────────────────────

        function onSend(app)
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
            try
                app.AgentLoop_.run(text);
            catch ME
                app.onAgentEvent(struct('type','error','message',ME.message));
            end
            app.setProcessing(false);
        end

        function onAgentEvent(app, ev)
            % Called from timer thread — use drawnow to update UI
            switch ev.type
                case 'assistantText'
                    app.chatAppend('assistant', ev.text);
                case 'toolCall'
                    app.chatToolCall(ev.toolName, ev.toolInput, [], false);
                case 'toolResult'
                    app.chatToolCall(ev.toolName, [], ev.result, ev.isError);
                case 'thinking'
                    app.chatSetTyping(ev.visible);
                case 'error'
                    app.chatAppend('system', ['Error: ' ev.message]);
                    app.setStatus(['Error: ' ev.message]);
                case 'done'
                    app.setStatus('Ready');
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
            app.Session = mbdc.ConversationSession();
            app.AgentLoop_.Session = app.Session;
            app.chatClear();
            app.chatAppend('system', 'New session started.');
            app.updateSessionList();
        end

        function onSessionSelected(app)
            % Placeholder: multi-session switching not yet implemented
        end

        function onClose(app)
            sel = uiconfirm(app.UIFigure, ...
                'Close MBD Copilot?', 'Confirm', ...
                'Options', {'Close', 'Cancel'}, ...
                'DefaultOption', 2, 'CancelOption', 2);
            if strcmp(sel, 'Close')
                delete(app);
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
            mbdc.SettingsManager.applyAll(s);
            try
                if ~isempty(app.AgentLoop_) && ~isempty(app.AgentLoop_.MCP)
                    app.AgentLoop_.MCP.stop();
                end
            catch; end
            app.initBackend();
            app.chatAppend('system', 'Settings saved.');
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

        function setStatus(app, txt)
            if isempty(app.StatusLabel) || ~isvalid(app.StatusLabel), return; end
            app.StatusLabel.Text = char(txt);
            drawnow limitrate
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
            % Simple: show one entry per session (extend for multi-session)
            app.SessionList.Items = {['Session ' char(app.Session.SessionId)]};
        end

    end

    % ════════════════════════════════════════════════════════════════════
    methods (Static)
        function run()
            MBDCopilot();
        end
    end

end
