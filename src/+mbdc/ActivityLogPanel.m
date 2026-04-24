% =============================================================================
% 文件: ActivityLogPanel.m
% 版本: 2026-04-16
% 路径: src/+mbdc/ActivityLogPanel.m
% -----------------------------------------------------------------------------
% 功能说明:
%   活动日志面板。实时记录和显示与 LLM 的交互内容，包括思考过程、
%   工具调用、响应结果等。
%
% 被主程序调用:
%   是 - 被 MBDCopilot 调用
%   - 右侧边栏 Tab 3 活动日志
%
% 死代码:
%   否 - 所有方法均被使用
% =============================================================================

classdef ActivityLogPanel < handle
% mbdc.ActivityLogPanel  Activity log panel for MBD Copilot.
%
% Records and displays real-time interaction with LLM including:
%   - THOUGHT: Thinking process
%   - TOOL_CALL: Tool invocation
%   - TOOL_RESULT: Tool execution result
%   - RESPONSE: Final response
%   - ERROR: Error message
%
% Usage:
%   logPanel = mbdc.ActivityLogPanel();
%   logPanel.appendLog('THOUGHT', 'Analyzing the problem...');
%   logPanel.appendLog('TOOL_CALL', 'detect_matlab_toolboxes {}');
%   logPanel.getFormattedLog();

    properties
        MaxEntries int32 = 500  % Maximum number of log entries to keep
    end

    properties (SetAccess = private)
        Entries     cell   % Cell array of log entry structs
        EntryCount  int32 = 0
    end

    methods

        function obj = ActivityLogPanel()
        % ActivityLogPanel  Construct the activity log panel.
            obj.Entries = {};
        end

        function appendLog(obj, type, message)
        % appendLog  Add a log entry.
        %   type: 'THOUGHT', 'TOOL_CALL', 'TOOL_RESULT', 'RESPONSE', 'ERROR'
        %   message: string - the log message
            obj.EntryCount = obj.EntryCount + 1;

            entry = struct();
            entry.timestamp = datetime('now');
            entry.type = upper(type);
            entry.message = char(message);

            obj.Entries{end+1} = entry; %#ok<AGROW>

            % Trim if exceeds max entries
            if obj.EntryCount > obj.MaxEntries
                obj.Entries = obj.Entries(end-obj.MaxEntries+1:end);
                obj.EntryCount = numel(obj.Entries);
            end
        end

        function clearLog(obj)
        % clearLog  Clear all log entries.
            obj.Entries = {};
            obj.EntryCount = 0;
        end

        function logText = getFormattedLog(obj)
        % getFormattedLog  Get formatted log as cell array of strings.
            logText = {};
            for i = 1:numel(obj.Entries)
                entry = obj.Entries{i};
                ts = char(entry.timestamp, 'HH:mm:ss.SSS');
                logText{end+1} = sprintf('[%s] %s: %s', ts, entry.type, entry.message); %#ok<AGROW>
            end
        end

        function logText = getFormattedLogLimited(obj, maxLines)
        % getFormattedLogLimited  Get last N lines of formatted log.
            if nargin < 2, maxLines = 100; end

            allLog = obj.getFormattedLog();
            if numel(allLog) <= maxLines
                logText = allLog;
            else
                logText = allLog(end-maxLines+1:end);
            end
        end

        function jsonStr = exportJSON(obj)
        % exportJSON  Export log entries as JSON string.
            jsonStruct = struct('entries', obj.Entries, 'count', obj.EntryCount);
            jsonStr = jsonencode(jsonStruct);
        end

        function entryCount = getEntryCount(obj)
        % getEntryCount  Return number of log entries.
            entryCount = obj.EntryCount;
        end

    end % public methods
end
