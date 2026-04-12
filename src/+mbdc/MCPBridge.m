% =============================================================================
% 文件: MCPBridge.m
% 版本: 2026-04-11
% 路径: src/+mbdc/MCPBridge.m
% -----------------------------------------------------------------------------
% 功能说明:
%   MCP (Model Context Protocol) 的 stdio 客户端。通过 stdin/stdout 使用
%   换行分隔的 JSON-RPC 2.0 协议与 MATLAB MCP Core Server 通信。
%   日志输出到 stderr（由定时器排出），JSON-RPC 通信使用 stdout。
%
% 被主程序调用:
%   是 - 被 MBDCopilot 和 AgentLoop 调用
%   - MBDCopilot.initBackend() 创建 MCPBridge 实例并启动
%   - AgentLoop.executeTool() 通过 MCPBridge 调用工具
%
% 死代码:
%   否 - 所有方法均被使用
% =============================================================================

classdef MCPBridge < handle
% mbdc.MCPBridge  MCP (Model Context Protocol) stdio client.
%
% Uses newline-delimited JSON-RPC 2.0 over stdin/stdout.
% Logs go to stderr (drained by timer), JSON-RPC to stdout.

    properties (SetAccess = private)
        BinaryPath     string
        MATLABRoot     string  = ""
        DisplayMode    string  = "desktop"
        IsRunning      logical = false
        AvailableTools struct  = struct([])
    end

    properties (Access = private)
        Process        % java.lang.Process
        StdIn          % java.io.OutputStream
        StdOutBuf      % java.io.BufferedInputStream (wraps stdout)
        StderrTimer    % MATLAB timer draining stderr
        NextId         int32 = 0
        PendingReqs    containers.Map
        ReadBuf        char = ''
    end

    methods

        function obj = MCPBridge(binaryPath, opts)
            arguments
                binaryPath       string
                opts.MATLABRoot  string = ""
                opts.DisplayMode string = "desktop"
            end
            obj.BinaryPath  = binaryPath;
            obj.MATLABRoot  = opts.MATLABRoot;
            obj.DisplayMode = opts.DisplayMode;
            obj.PendingReqs = containers.Map('KeyType','int32','ValueType','any');
        end

        function start(obj)
            if obj.IsRunning, return; end

            if ~isfile(obj.BinaryPath)
                error('MCPBridge:BinaryNotFound', ...
                    'MCP binary not found:\n  %s\nSet the path in Settings.', ...
                    obj.BinaryPath);
            end

            args = {};
            mroot = strtrim(obj.MATLABRoot);
            if strlength(mroot) > 0
                args{end+1} = "--matlab-root=" + mroot;
            end
            if obj.DisplayMode == "nodesktop"
                args{end+1} = "--matlab-display-mode=nodesktop";
            end
            args{end+1} = "--disable-telemetry=true";
            args{end+1} = "--initialize-matlab-on-startup=true";

            cmdList = [{char(obj.BinaryPath)}, args];
            jCmd = javaArray('java.lang.String', numel(cmdList));
            for k = 1:numel(cmdList)
                jCmd(k) = java.lang.String(cmdList{k});
            end

            pb = java.lang.ProcessBuilder(jCmd);
            pb.redirectErrorStream(false);
            try
                obj.Process = pb.start();
            catch ME
                error('MCPBridge:StartFailed', 'Failed to start: %s', ME.message);
            end

            obj.StdIn    = obj.Process.getOutputStream();
            obj.StdOutBuf = java.io.BufferedInputStream(obj.Process.getInputStream());
            obj.ReadBuf   = '';

            obj.startStderrDrain();

            % Wait longer for MATLAB to start (especially first launch)
            fprintf('Waiting for MATLAB MCP server to initialize...\n');
            pause(20.0);  % Increased from 5 to 20 seconds

            % Verify process is alive
            try
                code = obj.Process.exitValue();
                obj.IsRunning = false;
                obj.stopStderrDrain();
                error('MCPBridge:ProcessDied', ...
                    'MCP server exited immediately (code %d).\nCommand: %s', ...
                    code, strjoin(cmdList, ' '));
            catch ME
                if strcmp(ME.identifier, 'MCPBridge:ProcessDied'), rethrow(ME); end
            end

            obj.IsRunning = true;

            % Initialize with retry logic (MATLAB may still be starting)
            maxRetries = 3;
            retryDelay = 5.0;
            lastError = [];

            for attempt = 1:maxRetries
                try
                    obj.initialize();
                    fprintf('MCP server initialized successfully.\n');
                    break;
                catch ME
                    lastError = ME;
                    if attempt < maxRetries
                        fprintf('Initialization attempt %d/%d failed, retrying in %.1fs...\n', ...
                            attempt, maxRetries, retryDelay);
                        pause(retryDelay);
                    else
                        obj.IsRunning = false;
                        obj.stopStderrDrain();
                        try; obj.Process.destroy(); catch; end
                        error('MCPBridge:InitFailed', ...
                            'Failed to initialize after %d attempts: %s', ...
                            maxRetries, lastError.message);
                    end
                end
            end

            obj.AvailableTools = obj.fetchToolList();
        end

        function stop(obj)
            if ~obj.IsRunning, return; end
            obj.stopStderrDrain();
            try; obj.sendNotification('notifications/cancelled', struct()); catch; end
            try; obj.Process.destroy(); catch; end
            obj.IsRunning = false;
        end

        function tools = listTools(obj)
            obj.requireRunning();
            tools = obj.AvailableTools;
        end

        function result = callTool(obj, toolName, toolArgs)
            obj.requireRunning();
            if nargin < 3, toolArgs = struct(); end
            params.name      = char(toolName);
            params.arguments = toolArgs;
            resp = obj.sendRequest('tools/call', params);

            result.isError = false;
            result.content = '';
            if isfield(resp, 'error')
                result.isError = true;
                result.content = sprintf('[MCP Error %d] %s', ...
                    resp.error.code, resp.error.message);
                return
            end
            if isfield(resp, 'result')
                r = resp.result;
                if isfield(r, 'isError') && r.isError
                    result.isError = true;
                end
                if isfield(r, 'content')
                    parts = r.content;
                    if isstruct(parts), parts = num2cell(parts); end
                    texts = {};
                    for k = 1:numel(parts)
                        blk = parts{k};
                        if isfield(blk, 'text'), texts{end+1} = blk.text; end %#ok<AGROW>
                    end
                    result.content = strjoin(texts, '');
                end
            end
        end

        function delete(obj)
            obj.stop();
        end

    end

    methods (Access = private)

        function initialize(obj)
            p.protocolVersion    = '2024-11-05';
            p.capabilities       = struct();
            p.clientInfo.name    = 'MBDCopilot';
            p.clientInfo.version = '1.0.0';

            fprintf('Sending initialize request to MCP server...\n');
            resp = obj.sendRequest('initialize', p);

            if isfield(resp, 'error')
                errMsg = sprintf('Code %d: %s', resp.error.code, resp.error.message);
                fprintf('MCP initialization error: %s\n', errMsg);
                error('MCPBridge:InitFailed', 'MCP initialize failed: %s', errMsg);
            end

            % Wait a bit before sending initialized notification
            pause(2.0);

            fprintf('Sending initialized notification...\n');
            obj.sendNotification('notifications/initialized', struct());
        end

        function tools = fetchToolList(obj)
            resp  = obj.sendRequest('tools/list', struct());
            tools = struct([]);
            if isfield(resp,'result') && isfield(resp.result,'tools')
                raw = resp.result.tools;
                if iscell(raw) && ~isempty(raw)
                    % Convert cell array to struct array, handling missing fields
                    tools = struct([]);
                    for i = 1:numel(raw)
                        tools(i).name = raw{i}.name;
                        tools(i).description = raw{i}.description;
                        if isfield(raw{i}, 'inputSchema')
                            tools(i).inputSchema = raw{i}.inputSchema;
                        else
                            tools(i).inputSchema = struct();
                        end
                    end
                elseif isstruct(raw) && ~isempty(raw)
                    tools = raw;
                end
            end
        end

        function resp = sendRequest(obj, method, params)
            obj.NextId = obj.NextId + 1;
            id = obj.NextId;
            msg.jsonrpc = '2.0';
            msg.id      = id;
            msg.method  = char(method);
            if ~isempty(fieldnames(params))
                msg.params = params;
            end
            obj.writeMessage(msg);
            resp = obj.readUntilId(id);
        end

        function sendNotification(obj, method, params)
            msg.jsonrpc = '2.0';
            msg.method  = char(method);
            if nargin > 2 && ~isempty(fieldnames(params))
                msg.params = params;
            end
            obj.writeMessage(msg);
        end

        function writeMessage(obj, msg)
        % Newline-delimited JSON: one JSON object per line
            line  = [jsonencode(msg), char(10)];
            bytes = uint8(line);
            obj.StdIn.write(bytes, 0, numel(bytes));
            obj.StdIn.flush();
        end

        function resp = readUntilId(obj, targetId)
            % Increased timeout for MATLAB initialization (especially first launch)
            timeout_s = 600;  % 10 minutes (increased from 5)
            t0 = tic;
            lastProgressTime = tic;

            while toc(t0) < timeout_s
                obj.pumpBuffer();
                [ok, msg, obj.ReadBuf] = obj.tryParseLine(obj.ReadBuf);
                if ok
                    if isfield(msg,'id') && msg.id == targetId
                        resp = msg;
                        return
                    end
                    if isfield(msg,'id')
                        obj.PendingReqs(int32(msg.id)) = msg;
                    end
                    % Log unexpected messages for debugging
                    if isfield(msg, 'method')
                        fprintf('Received notification: %s\n', msg.method);
                    end
                else
                    java.lang.Thread.sleep(50);

                    % Progress indicator every 10 seconds
                    if toc(lastProgressTime) > 10
                        fprintf('Still waiting for response (id=%d), elapsed: %.0fs...\n', ...
                            targetId, toc(t0));
                        lastProgressTime = tic;
                    end

                    try
                        obj.Process.exitValue();
                        error('MCPBridge:ProcessDied', 'MCP server terminated unexpectedly.');
                    catch ME
                        if strcmp(ME.identifier, 'MCPBridge:ProcessDied'), rethrow(ME); end
                    end
                end
            end
            error('MCPBridge:Timeout', 'Timed out waiting for MCP response (id=%d) after %.0fs.', ...
                targetId, toc(t0));
        end

        function pumpBuffer(obj)
        % Read all available bytes from BufferedInputStream into ReadBuf.
            avail = obj.StdOutBuf.available();
            if avail <= 0, return; end

            % Read bytes one at a time (slower but reliable)
            bytes = uint8(zeros(1, avail));
            for i = 1:avail
                b = obj.StdOutBuf.read();  % read() with no args returns single byte
                if b == -1
                    bytes = bytes(1:i-1);
                    break;
                end
                % Convert signed byte to unsigned
                if b < 0
                    bytes(i) = uint8(256 + b);
                else
                    bytes(i) = uint8(b);
                end
            end

            if ~isempty(bytes)
                newChars = char(bytes);
                obj.ReadBuf = [obj.ReadBuf, newChars];

                fprintf('[MCP stdout] Received %d bytes, buffer now %d chars\n', length(bytes), length(obj.ReadBuf));

                % Debug: show first 500 chars
                if length(obj.ReadBuf) >= 500
                    fprintf('[MCP stdout] First 500 chars:\n%s\n', obj.ReadBuf(1:500));
                else
                    fprintf('[MCP stdout] Full buffer:\n%s\n', obj.ReadBuf);
                end

                % Check for newline
                nlIdx = find(obj.ReadBuf == char(10), 1);
                if ~isempty(nlIdx)
                    fprintf('[MCP stdout] Found newline at position %d\n', nlIdx);
                    firstLine = strtrim(obj.ReadBuf(1:nlIdx-1));
                    fprintf('[MCP stdout] First line: %s\n', firstLine);
                end
            end
        end

        function [ok, msg, remaining] = tryParseLine(~, buf)
        % Extract one LF-terminated JSON line from buf.
            ok        = false;
            msg       = [];
            remaining = buf;

            nlIdx = find(buf == char(10), 1);
            if isempty(nlIdx), return; end

            line      = strtrim(buf(1:nlIdx-1));
            remaining = buf(nlIdx+1:end);

            if isempty(line), return; end

            try
                msg = jsondecode(line);
                ok  = true;
            catch ME
                fprintf('[MCP Parse Error] Failed to decode JSON:\n');
                fprintf('  Error: %s\n', ME.message);
                fprintf('  Line length: %d chars\n', length(line));
                fprintf('  First 200 chars: %s\n', line(1:min(200,end)));
            end
        end

        function startStderrDrain(obj)
            stderrStream = obj.Process.getErrorStream();
            reader = java.io.BufferedReader( ...
                java.io.InputStreamReader(stderrStream));
            obj.StderrTimer = timer( ...
                'ExecutionMode', 'fixedRate', ...
                'Period', 0.2, ...
                'TimerFcn', @(~,~) drainOnce(reader), ...
                'ErrorFcn', @(t,~) stop(t));
            start(obj.StderrTimer);

            function drainOnce(r)
                try
                    while r.ready()
                        line = char(r.readLine());
                        % Print stderr to help diagnose issues
                        fprintf('[MCP stderr] %s\n', line);
                    end
                catch
                end
            end
        end

        function stopStderrDrain(obj)
            if ~isempty(obj.StderrTimer)
                try; stop(obj.StderrTimer);   catch; end
                try; delete(obj.StderrTimer); catch; end
                obj.StderrTimer = [];
            end
        end

        function requireRunning(obj)
            if ~obj.IsRunning
                error('MCPBridge:NotRunning', 'MCPBridge not started. Call start() first.');
            end
        end

    end
end
