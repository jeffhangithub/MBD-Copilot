% =============================================================================
% 文件: ClaudeClient.m
% 版本: 2026-04-11
% 路径: src/+mbdc/ClaudeClient.m
% -----------------------------------------------------------------------------
% 功能说明:
%   Anthropic Messages API 的 HTTP 客户端。支持:
%   - Anthropic 原生 API (默认，base URL = https://api.anthropic.com)
%   - OpenRouter / 任何 OpenAI 兼容端点 (设置相应 BaseURL)
%   同时支持纯文本和工具使用响应的解析。
%
% 被主程序调用:
%   是 - 被 AgentLoop 调用
%   - AgentLoop.runInternal() 通过 ClaudeClient.sendMessage() 发送消息
%
% 死代码:
%   否 - 所有方法均被 AgentLoop 使用
% =============================================================================

classdef ClaudeClient < handle
% mbdc.ClaudeClient  HTTP client for the Anthropic Messages API.
%
% Supports:
%   - Anthropic native API  (default, base URL = https://api.anthropic.com)
%   - OpenRouter / any OpenAI-compatible endpoint  (set BaseURL accordingly)
%
% Both plain text and tool-use responses are parsed into a unified struct.
%
% Usage:
%   c = mbdc.ClaudeClient(apiKey, 'BaseURL', 'https://api.anthropic.com');
%   resp = c.sendMessage(messages, systemPrompt, tools);
%   % resp.stopReason   – 'end_turn' | 'tool_use' | 'max_tokens'
%   % resp.contentBlocks – cell array of block structs

    properties
        BaseURL  string = "https://api.anthropic.com"
        APIKey   string = ""
        Model    string = "claude-sonnet-4-6"
        MaxTokens int32 = 8096
        AnthropicVersion string = "2023-06-01"
    end

    % ------------------------------------------------------------------ %
    methods

        function obj = ClaudeClient(apiKey, opts)
        % ClaudeClient  Construct a client.
        %   apiKey        : your Anthropic (or third-party) API key
        %   opts.BaseURL  : base URL (default https://api.anthropic.com)
        %   opts.Model    : model ID
        %   opts.MaxTokens: integer
            arguments
                apiKey       string = ""
                opts.BaseURL  string = "https://api.anthropic.com"
                opts.Model    string = "claude-sonnet-4-6"
                opts.MaxTokens int32 = 8096
            end
            obj.APIKey    = apiKey;
            obj.BaseURL   = opts.BaseURL;
            obj.Model     = opts.Model;
            obj.MaxTokens = opts.MaxTokens;
        end

        function resp = sendMessage(obj, messages, systemPrompt, tools)
        % sendMessage  Send a full conversation to the API and return a parsed response.
        %
        %   messages     : cell array of message structs (role + content)
        %   systemPrompt : string (optional, pass "" to omit)
        %   tools        : cell array of tool-definition structs (optional)
        %
        %   Returns struct:
        %     .stopReason    – string
        %     .contentBlocks – cell array of content block structs
        %     .inputTokens   – integer
        %     .outputTokens  – integer

            if nargin < 3, systemPrompt = ""; end
            if nargin < 4, tools = {}; end

            obj.requireAPIKey();

            body   = obj.buildRequestBody(messages, systemPrompt, tools);
            headers = obj.buildHeaders();
            endpoint = obj.resolveEndpoint();

            try
                import matlab.net.http.*
                import matlab.net.http.field.*

                req = RequestMessage('POST', headers, MessageBody(body));

                opts = matlab.net.http.HTTPOptions( ...
                    'ConnectTimeout', 30, ...
                    'ResponseTimeout', 180);

                [response, ~, ~] = req.send(endpoint, opts);
            catch ME
                error('ClaudeClient:HTTPError', ...
                    'HTTP request failed: %s', ME.message);
            end

            if response.StatusCode ~= matlab.net.http.StatusCode.OK
                errMsg = obj.extractErrorMessage(response);

                % Log detailed error information
                fprintf('[ClaudeClient Error]\n');
                fprintf('  Status Code: %d\n', double(response.StatusCode));
                fprintf('  Endpoint: %s\n', char(endpoint));
                fprintf('  Error Message: %s\n', errMsg);

                % Try to show response body for debugging
                try
                    if isfield(response.Body, 'Data')
                        fprintf('  Response Body: %s\n', jsonencode(response.Body.Data));
                    end
                catch
                end

                error('ClaudeClient:APIError', ...
                    'Claude API returned %d: %s', ...
                    double(response.StatusCode), errMsg);
            end

            resp = obj.parseResponse(response.Body.Data);
        end

        function ok = testConnection(obj)
        % testConnection  Send a minimal message to verify credentials.
        %   Returns true on success, throws on failure.
            testMsg{1} = struct('role', 'user', 'content', 'Hello');
            try
                r = obj.sendMessage(testMsg, '', {});
                ok = ~isempty(r.contentBlocks);
            catch ME
                rethrow(ME);
            end
        end

        function resp = sendMessageWithTools(obj, userInput, tools)
        % sendMessageWithTools  Send a message with tools and parse tool calls.
        %
        %   userInput : string - the user's message
        %   tools     : cell array of tool definition structs from ToolRegistry
        %
        %   Returns struct:
        %     .text       – string (text response from Claude)
        %     .toolCalls – cell array of {toolName, arguments} pairs
        %     .stopReason – string ('end_turn', 'tool_use', etc.)
        %
        %   Note: Even if tools are not yet implemented in MATLAB, this method
        %   correctly extracts the tool name and arguments from the response.

            if nargin < 3, tools = {}; end

            % Build user message
            messages{1} = struct('role', 'user', 'content', userInput);

            % Send to API (with tools)
            apiResp = obj.sendMessage(messages, '', tools);

            % Parse response
            resp = obj.parseToolResponse(apiResp);
        end

        function resp = parseToolResponsePublic(obj, apiResp)
        % parseToolResponsePublic  Public wrapper for parseToolResponse.
        %   Allows external callers (like AgentLoop) to parse tool responses.
            resp = obj.parseToolResponse(apiResp);
        end

    end % public methods

    % ------------------------------------------------------------------ %
    methods (Access = private)

        function requireAPIKey(obj)
            if isempty(strtrim(obj.APIKey))
                error('ClaudeClient:NoAPIKey', ...
                    'No API key set. Configure it in MBD Copilot Settings.');
            end
        end

        function url = resolveEndpoint(obj)
        % resolveEndpoint  Append the appropriate path for the Messages API.
            base = strtrim(char(obj.BaseURL));
            if endsWith(base, '/')
                base = base(1:end-1);
            end
            % Anthropic-style: /v1/messages
            % OpenAI-style:    /v1/chat/completions  (handled by third-party proxies)
            % We always use /v1/messages (OpenRouter supports both)
            if ~endsWith(base, '/messages')
                base = [base, '/v1/messages'];
            end
            url = matlab.net.URI(base);
        end

        function headers = buildHeaders(obj)
        % buildHeaders  Build the HTTP headers array.
            import matlab.net.http.field.*

            headers = [
                GenericField('x-api-key',         char(obj.APIKey)), ...
                GenericField('anthropic-version',  char(obj.AnthropicVersion)), ...
                ContentTypeField('application/json')
            ];

            % OpenRouter compatibility: also send Authorization header
            base = lower(char(obj.BaseURL));
            if contains(base, 'openrouter') || contains(base, 'openai')
                headers(end+1) = GenericField('Authorization', ...
                    ['Bearer ', char(obj.APIKey)]);
            end
        end

        function bodyStruct = buildRequestBody(obj, messages, systemPrompt, tools, toolChoice)
        % buildRequestBody  Assemble the JSON request body struct.
        %
        %   toolChoice : string (optional) - 'auto', 'any', or specific tool name
        %                Default is 'auto' when tools are provided.

            if nargin < 4, tools = {}; end
            if nargin < 5, toolChoice = 'auto'; end

            bodyStruct.model      = char(obj.Model);
            bodyStruct.max_tokens = obj.MaxTokens;

            % System prompt
            if ~isempty(char(systemPrompt))
                bodyStruct.system = char(systemPrompt);
            end

            % Messages – convert to JSON-serializable form
            bodyStruct.messages = obj.messagesToSerializable(messages);

            % Tools
            if ~isempty(tools)
                bodyStruct.tools = tools;
                % Add tool_choice when tools are present
                if ischar(toolChoice) || isstring(toolChoice)
                    bodyStruct.tool_choice = struct('type', lower(toolChoice));
                end
            end
        end

        function serializable = messagesToSerializable(~, messages)
        % messagesToSerializable  Convert cell array of message structs to a
        %                         form that jsonencode will produce valid API JSON for.
            n = numel(messages);
            serializable = cell(1, n);
            for k = 1:n
                msg = messages{k};
                out.role = msg.role;
                % content can be a string or a cell array of content blocks
                if ischar(msg.content) || isstring(msg.content)
                    out.content = char(msg.content);
                elseif iscell(msg.content)
                    out.content = msg.content;
                else
                    out.content = msg.content;  % already struct array
                end
                serializable{k} = out;
            end
        end

        function resp = parseResponse(~, data)
        % parseResponse  Parse a decoded API response struct.
        %   data is the struct returned by matlab.net.http (auto-decoded from JSON).

            resp.stopReason    = '';
            resp.contentBlocks = {};
            resp.inputTokens   = 0;
            resp.outputTokens  = 0;

            if isfield(data, 'stop_reason')
                resp.stopReason = data.stop_reason;
            end
            if isfield(data, 'usage')
                if isfield(data.usage, 'input_tokens')
                    resp.inputTokens = data.usage.input_tokens;
                end
                if isfield(data.usage, 'output_tokens')
                    resp.outputTokens = data.usage.output_tokens;
                end
            end
            if isfield(data, 'content')
                c = data.content;
                if isstruct(c)
                    resp.contentBlocks = num2cell(c);
                elseif iscell(c)
                    resp.contentBlocks = c;
                end
            end
        end

        function msg = extractErrorMessage(~, response)
        % extractErrorMessage  Try to extract a readable error from an API error response.
            try
                body = response.Body.Data;
                if isfield(body, 'error') && isfield(body.error, 'message')
                    msg = body.error.message;
                else
                    msg = char(response.StatusCode);
                end
            catch
                msg = char(response.StatusCode);
            end
        end

        function resp = parseToolResponse(obj, apiResp)
        % parseToolResponse  Extract text and tool calls from API response.
        %
        %   apiResp : struct from sendMessage()
        %
        %   Returns struct:
        %     .text       – string (concatenated text blocks)
        %     .toolCalls – cell array of {toolName, arguments} pairs
        %     .stopReason – string

            resp.text       = '';
            resp.toolCalls = {};
            resp.stopReason = apiResp.stopReason;

            if isempty(apiResp.contentBlocks)
                return;
            end

            textParts = {};
            toolCalls = {};

            for k = 1:numel(apiResp.contentBlocks)
                block = apiResp.contentBlocks{k};

                % Handle text block
                if isfield(block, 'type') && strcmp(block.type, 'text')
                    if isfield(block, 'text')
                        textParts{end+1} = block.text;
                    end

                % Handle tool_use block
                elseif isfield(block, 'type') && strcmp(block.type, 'tool_use')
                    toolName = '';
                    toolArgs = struct();

                    if isfield(block, 'name')
                        toolName = block.name;
                    end
                    if isfield(block, 'input')
                        toolArgs = block.input;
                    end

                    % Store as {name, args} pair
                    toolCalls{end+1} = {toolName, toolArgs};

                % Handle other block types defensively
                elseif isfield(block, 'type')
                    % Skip unknown block types silently
                    continue;
                end
            end

            % Concatenate text
            if ~isempty(textParts)
                resp.text = strjoin(textParts, newline);
            end

            % Store tool calls
            resp.toolCalls = toolCalls;
        end

    end % private methods
end
