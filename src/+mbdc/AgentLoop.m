% =============================================================================
% 文件: AgentLoop.m
% 版本: 2026-04-11
% 路径: src/+mbdc/AgentLoop.m
% -----------------------------------------------------------------------------
% 功能说明:
%   Agent 对话循环的核心编排器。协调 Claude 与 MCPBridge 之间的通信。
%   每个用户 turn 的工作流程:
%   1. 将用户消息添加到会话
%   2. 构建带 Simulink 上下文的系统提示
%   3. 调用 Claude 并传递消息和工具定义
%   4. 如果响应包含 tool_use 块，通过 MCPBridge 执行
%   5. 追加助手内容和工具结果，循环直到 stop_reason == 'end_turn'
%
% 被主程序调用:
%   是 - 被 MBDCopilot 调用
%   - MBDCopilot.initBackend() 创建 AgentLoop 实例
%   - MBDCopilot.runAgent() 在定时器线程中调用 run()
%
% 死代码:
%   否 - 所有方法均被使用
% =============================================================================

classdef AgentLoop < handle
% mbdc.AgentLoop  Agentic conversation loop that wires Claude ↔ MCPBridge.
%
% Workflow per user turn:
%   1. Append user message to session
%   2. Build a system prompt with live Simulink context
%   3. Call Claude with all messages + tool definitions
%   4. If response contains tool_use blocks → execute each via MCPBridge
%      (or the internal get_simulink_context handler)
%   5. Append assistant content + tool results, go back to step 3
%   6. When stop_reason == 'end_turn', fire OnComplete callback
%
% All callbacks are optional function handles; set them before calling run().
%
% Callbacks receive (eventStruct) where eventStruct has a .type field:
%   'assistantText'   – .text (string)
%   'toolCall'        – .toolName, .toolInput (struct)
%   'toolResult'      – .toolName, .result (string), .isError (logical)
%   'thinking'        – .visible (logical)
%   'error'           – .message (string)
%   'done'            – (no extra fields)

    properties
        Claude      mbdc.ClaudeClient
        MCP         mbdc.MCPBridge      % may be [] if MCP not configured
        Session     mbdc.ConversationSession
        OnEvent     function_handle = @(~)[]  % unified event callback
        MaxToolRounds int32 = 20        % safety limit on tool-call iterations
        % Connection status properties
        LLMStatus   string = "disconnected"  % "connected" | "disconnected" | "error"
        MCPStatus   string = "disconnected"  % "connected" | "disconnected" | "error"
    end

    properties (SetAccess = private)
        IsRunning logical = false
    end

    % ------------------------------------------------------------------ %
    methods

        function obj = AgentLoop(claude, mcp, session)
        % AgentLoop  Construct the loop.
        %   claude  : mbdc.ClaudeClient (required)
        %   mcp     : mbdc.MCPBridge or [] (if not configured)
        %   session : mbdc.ConversationSession
            obj.Claude  = claude;
            obj.MCP     = mcp;
            obj.Session = session;
        end

        function run(obj, userMessage)
        % run  Process one user turn synchronously.
        %      Call this from a MATLAB timer or background thread
        %      to keep the UI responsive (the caller must use drawnow).
            if obj.IsRunning
                obj.emit('error', struct('message', ...
                    'A response is already in progress. Please wait.'));
                return
            end
            obj.IsRunning = true;
            try
                obj.runInternal(userMessage);
            catch ME
                obj.emit('error', struct('message', ME.message));
            end
            obj.IsRunning = false;
        end

        function finalResult = runReAct(obj, userMessage)
        % runReAct  Execute a full ReAct loop with tool calling and self-repair.
        %
        %   userMessage : string - the user's request
        %
        %   Returns struct:
        %     .history       - cell array of {thought, action, observation} structs
        %     .totalSteps   - number of steps executed
        %     .finalText    - final text response from Claude
        %     .isComplete   - logical (true if stop_reason was end_turn)
        %
        %   ReAct Loop:
        %     Step A (Think): Call Claude with tools, get next action
        %     Step B (Act):   Execute tool calls via MCPBridge
        %     Step C (Observe): Append results to history
        %
        %   Hard limit: maxSteps = 8
        %
        %   Defense:
        %     - UI feedback: Updates status label during loop
        %     - Error propagation: Captures full error messages
        %     - Result accumulation: Multiple tool results are concatenated

            % Initialize history
            history = {};
            step = 0;
            maxSteps = 8;
            isComplete = false;
            finalText = '';

            % Append user message to session
            obj.Session.addUserMessage(userMessage);

            % Build system prompt and get tools
            systemPrompt = obj.buildSystemPrompt();
            tools = mbdc.ToolRegistry.getClaudeToolDefinitions();

            % Notify start
            obj.emitThinking(0, maxSteps);

            % ReAct Loop
            while step < maxSteps
                step = step + 1;

                % === UI Feedback: Update status ===
                obj.updateStatus(sprintf('Agent executing step %d/%d...', step, maxSteps));
                drawnow;

                % === Step A: Think - Get next action from Claude ===
                try
                    % 直接调用 sendMessage（支持多轮对话）+ 手动解析
                    apiResp = obj.Claude.sendMessage( ...
                        obj.Session.getMessages(), systemPrompt, tools);
                    resp = obj.Claude.parseToolResponsePublic(apiResp);
                catch ME
                    % Network or API error - propagate to next round
                    errorObs = sprintf('[API Error] %s', ME.message);
                    obj.appendToolResult(errorObs, true);
                    history{end+1} = struct( ...
                        'thought', '', ...
                        'action', struct('toolName', 'API_CALL_FAILED', 'args', struct()), ...
                        'observation', errorObs);
                    continue;
                end

                % Extract thought (text) and actions (tool calls)
                thought = resp.text;
                actions = resp.toolCalls;

                % Check if Claude wants to stop
                if isempty(actions) || strcmp(resp.stopReason, 'end_turn')
                    isComplete = true;
                    finalText = thought;
                    break;
                end

                % === Step B: Act - Execute all tool calls (accumulate results) ===
                % 加固1: observation 累加机制 - 不覆盖，拼接多个工具结果
                allObservations = '';
                for aIdx = 1:numel(actions)
                    action = actions{aIdx};
                    toolName = action{1};
                    toolArgs = action{2};

                    % Emit tool call event
                    obj.emit('toolCall', struct('toolName', toolName, 'toolInput', toolArgs));

                    % Execute tool
                    execResult = obj.executeTool(toolName, toolArgs);

                    % Emit result event
                    obj.emit('toolResult', struct( ...
                        'toolName', toolName, ...
                        'result', execResult.content, ...
                        'isError', execResult.isError));

                    % === 加固2: 强制性错误透传 ===
                    if execResult.isError
                        % 错误信息必须完整返回给 Agent
                        obsText = sprintf('[Error] %s', execResult.content);
                        allObservations = [allObservations, obsText, newline]; %#ok<AGROW>
                    else
                        obsText = execResult.content;
                        allObservations = [allObservations, obsText, newline]; %#ok<AGROW>
                    end

                    % Append tool result to session for next round
                    obj.appendToolResult(execResult.content, execResult.isError);
                end

                % Trim trailing newline
                allObservations = strtrim(allObservations);

                % === Step C: Observe - Store in history ===
                history{end+1} = struct( ...
                    'thought', thought, ...
                    'action', actions, ...
                    'observation', allObservations);

                % Print step summary
                obj.printStepSummary(step, maxSteps, actions, allObservations);
            end

            % Final status
            obj.updateStatus(sprintf('Agent completed (%d steps)', step));
            drawnow;

            % Build final result
            finalResult.history = history;
            finalResult.totalSteps = step;
            finalResult.finalText = finalText;
            finalResult.isComplete = isComplete;
        end

        function setLLMStatus(obj, status)
        % setLLMStatus  Set LLM connection status and emit event.
        %   status: "connected" | "disconnected" | "error"
            obj.LLMStatus = status;
            switch status
                case "connected"
                    obj.emit('llmConnected', struct('status', status));
                case "disconnected"
                    obj.emit('llmDisconnected', struct('status', status));
                case "error"
                    obj.emit('llmError', struct('status', status));
            end
        end

        function setMCPStatus(obj, status)
        % setMCPStatus  Set MCP connection status and emit event.
        %   status: "connected" | "disconnected" | "error"
            obj.MCPStatus = status;
            switch status
                case "connected"
                    obj.emit('mcpConnected', struct('status', status));
                case "disconnected"
                    obj.emit('mcpDisconnected', struct('status', status));
                case "error"
                    obj.emit('mcpError', struct('status', status));
            end
        end

    end % public

    % ------------------------------------------------------------------ %
    methods (Access = private)

        function runInternal(obj, userMessage)
            % Append user message
            obj.Session.addUserMessage(userMessage);

            % Build system prompt with live Simulink context
            systemPrompt = obj.buildSystemPrompt();
            tools        = mbdc.ToolRegistry.getClaudeTools();

            obj.emit('thinking', struct('visible', true));

            for round = 1:obj.MaxToolRounds
                % --- Call Claude ---------------------------------------- %
                resp = obj.Claude.sendMessage( ...
                    obj.Session.getMessages(), systemPrompt, tools);

                % --- Extract text and tool_use blocks ------------------- %
                textParts   = {};
                toolCalls   = {};
                for k = 1:numel(resp.contentBlocks)
                    blk = resp.contentBlocks{k};
                    if strcmp(blk.type, 'text')
                        textParts{end+1} = blk.text; %#ok<AGROW>
                    elseif strcmp(blk.type, 'tool_use')
                        toolCalls{end+1} = blk; %#ok<AGROW>
                    end
                end

                % Emit any text content
                if ~isempty(textParts)
                    obj.emit('assistantText', ...
                        struct('text', strjoin(textParts, '')));
                end

                % --- Append assistant turn to session ------------------- %
                obj.Session.addAssistantContent(resp.contentBlocks);

                % --- Check stop condition ------------------------------- %
                if strcmp(resp.stopReason, 'end_turn') || isempty(toolCalls)
                    break
                end

                % --- Execute tool calls --------------------------------- %
                obj.emit('thinking', struct('visible', false));
                for k = 1:numel(toolCalls)
                    toolBlk = toolCalls{k};
                    toolName  = toolBlk.name;
                    toolInput = struct();
                    if isfield(toolBlk, 'input')
                        toolInput = toolBlk.input;
                    end

                    obj.emit('toolCall', struct('toolName', toolName, ...
                        'toolInput', toolInput));

                    result = obj.executeTool(toolName, toolInput);

                    obj.emit('toolResult', struct( ...
                        'toolName', toolName, ...
                        'result',   result.content, ...
                        'isError',  result.isError));

                    % Append tool result to session
                    obj.Session.addToolResult(toolBlk.id, result.content, result.isError);

                    drawnow limitrate
                end
                obj.emit('thinking', struct('visible', true));
            end

            obj.emit('thinking', struct('visible', false));
            obj.emit('done', struct());
        end

        function result = executeTool(obj, toolName, toolInput)
        % executeTool  Route a tool call to MCPBridge or internal handler.
        %
        %   All tools except 'get_simulink_context' are routed through the
        %   MATLAB MCP Server via callTool(). The MCP Server's
        %   evaluate_matlab_code tool can execute any MATLAB/Simulink API.
            result.content = '';
            result.isError = false;

            try
                if strcmp(toolName, 'get_simulink_context')
                    % Internal tool – does not go through MCP
                    info = mbdc.SimulinkContextReader.getCurrentModelInfo();
                    result.content = mbdc.SimulinkContextReader.toContextString(info);

                elseif mbdc.ToolRegistry.isMCPTool(toolName)
                    % Route through MATLAB MCP Core Server
                    if isempty(obj.MCP) || ~obj.MCP.IsRunning
                        error('MCP server is not running. Check Settings → MCP configuration.');
                    end
                    result = obj.MCP.callTool(toolName, toolInput);

                else
                    error('Unknown tool: %s', toolName);
                end
            catch ME
                result.isError = true;
                result.content = sprintf('[Tool Error] %s: %s', toolName, ME.message);
            end
        end

        function systemPrompt = buildSystemPrompt(obj)
        % buildSystemPrompt  Combine the stored system prompt with live Simulink context.
            base = obj.Session.SystemPrompt;
            if isempty(base)
                base = mbdc.SettingsManager.get('SystemPrompt', '');
            end

            try
                info    = mbdc.SimulinkContextReader.getCurrentModelInfo();
                context = mbdc.SimulinkContextReader.toContextString(info);
            catch
                context = 'Unable to read Simulink context.';
            end

            systemPrompt = sprintf('%s\n\n--- Current MATLAB/Simulink Context ---\n%s', ...
                base, context);
        end

        function emit(obj, type, data)
        % emit  Fire the OnEvent callback if it is set.
            if isempty(obj.OnEvent), return; end
            if nargin < 3, data = struct(); end
            data.type = type;
            try
                obj.OnEvent(data);
            catch
            end
        end

        function emitThinking(obj, currentStep, maxSteps)
        % emitThinking  Emit thinking state to UI.
            if currentStep == 0
                msg = 'Agent is thinking...';
            else
                msg = sprintf('Agent executing step %d/%d...', currentStep, maxSteps);
            end
            obj.emit('thinking', struct('visible', true, 'message', msg));
        end

        function updateStatus(obj, msg)
        % updateStatus  Update UI status label if available.
            obj.emit('statusUpdate', struct('message', msg));
        end

        function appendToolResult(obj, content, isError)
        % appendToolResult  Add tool result to session messages.
            try
                obj.Session.addToolResult('', content, isError);
            catch
                % Ignore if session doesn't support this
            end
        end

        function printStepSummary(obj, step, maxSteps, actions, observation)
        % printStepSummary  Print step summary to command window.
            fprintf('=== ReAct Step %d/%d ===\n', step, maxSteps);
            for aIdx = 1:numel(actions)
                action = actions{aIdx};
                fprintf('  Action[%d]: %s\n', aIdx, action{1});
            end
            if numel(observation) > 200
                fprintf('  Observation: %s...\n', observation(1:200));
            else
                fprintf('  Observation: %s\n', observation);
            end
            fprintf('\n');
        end

    end % private methods
end
