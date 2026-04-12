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
        % executeTool  Route a tool call to MCPBridge or the internal handler.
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

    end % private methods
end
