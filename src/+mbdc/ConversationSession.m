classdef ConversationSession < handle
% mbdc.ConversationSession  Manages the message history for one chat session.
%
% Messages are stored in the Anthropic Messages API format:
%   role    : 'user' | 'assistant'
%   content : string (simple) OR cell array of content-block structs
%
% Content block types:
%   {type:'text',        text:'...'}
%   {type:'tool_use',    id:'toolu_x', name:'...', input:struct}
%   {type:'tool_result', tool_use_id:'toolu_x', content:'...'}

    properties (SetAccess = private)
        SessionId   string
        Messages    cell = {}   % Row cell array of message structs
        CreatedAt   datetime
    end

    properties
        SystemPrompt string = ''
    end

    % ------------------------------------------------------------------ %
    methods

        function obj = ConversationSession(systemPrompt)
            if nargin > 0
                obj.SystemPrompt = systemPrompt;
            end
            obj.SessionId = "sess_" + string(java.util.UUID.randomUUID());
            obj.CreatedAt = datetime('now');
        end

        % --- Message appenders ---------------------------------------- %

        function addUserMessage(obj, text)
        % addUserMessage  Append a plain user text turn.
            obj.Messages{end+1} = struct('role', 'user', 'content', char(text));
        end

        function addAssistantText(obj, text)
        % addAssistantText  Append an assistant turn containing only text.
            obj.Messages{end+1} = struct('role', 'assistant', 'content', char(text));
        end

        function addAssistantContent(obj, contentBlocks)
        % addAssistantContent  Append an assistant turn with a cell array of
        %                      content blocks (text and/or tool_use blocks).
        %   contentBlocks : cell array of structs
            obj.Messages{end+1} = struct('role', 'assistant', 'content', {contentBlocks});
        end

        function addToolResult(obj, toolUseId, resultText, isError)
        % addToolResult  Append a user turn carrying a tool_result block.
            if nargin < 4, isError = false; end
            block.type        = 'tool_result';
            block.tool_use_id = char(toolUseId);
            block.content     = char(resultText);
            if isError
                block.is_error = true;
            end
            obj.Messages{end+1} = struct('role', 'user', 'content', {{block}});
        end

        % --- Accessors ------------------------------------------------ %

        function msgs = getMessages(obj)
        % getMessages  Return all stored messages as a cell array.
            msgs = obj.Messages;
        end

        function n = messageCount(obj)
            n = numel(obj.Messages);
        end

        function clear(obj)
        % clear  Wipe all messages (keeps SystemPrompt and SessionId).
            obj.Messages  = {};
            obj.SessionId = "sess_" + string(java.util.UUID.randomUUID());
            obj.CreatedAt = datetime('now');
        end

        % --- Persistence ---------------------------------------------- %

        function save(obj, filepath)
        % save  Serialise session to a JSON file.
            data.sessionId   = obj.SessionId;
            data.createdAt   = char(obj.CreatedAt);
            data.systemPrompt = obj.SystemPrompt;
            data.messages    = obj.Messages;
            fid = fopen(filepath, 'w', 'n', 'UTF-8');
            if fid < 0
                error('ConversationSession:SaveFailed', ...
                      'Cannot open file for writing: %s', filepath);
            end
            cleanup = onCleanup(@() fclose(fid));
            fprintf(fid, '%s', jsonencode(data));
        end

        function load(obj, filepath)
        % load  Restore session from a JSON file saved by save().
            raw  = fileread(filepath);
            data = jsondecode(raw);
            obj.SessionId    = string(data.sessionId);
            obj.SystemPrompt = string(data.systemPrompt);
            if isfield(data, 'messages') && ~isempty(data.messages)
                obj.Messages = num2cell(data.messages);
            else
                obj.Messages = {};
            end
        end

    end % public methods
end
