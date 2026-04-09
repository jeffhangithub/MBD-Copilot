classdef SessionManager
% mbdc.SessionManager  Manages multiple conversation sessions with persistence.
%
% Handles saving, loading, and switching between conversation sessions.
% Sessions are stored in a dedicated directory as JSON files.
%
% Usage:
%   mgr = mbdc.SessionManager();
%   mgr.saveSession(session);
%   sessions = mgr.listSessions();
%   session = mgr.loadSession(sessionId);

    properties (Constant, Access = private)
        SESSION_DIR = fullfile(prefdir, 'MBDCopilot', 'sessions')
    end

    methods

        function obj = SessionManager()
        % SessionManager  Constructor - ensures session directory exists.
            if ~isfolder(obj.SESSION_DIR)
                mkdir(obj.SESSION_DIR);
            end
        end

        function saveSession(obj, session)
        % saveSession  Save a conversation session to disk.
        %   session : mbdc.ConversationSession object
            if isempty(session) || ~isvalid(session)
                error('SessionManager:InvalidSession', 'Invalid session object');
            end

            filename = obj.getSessionFilename(session.SessionId);
            filepath = fullfile(obj.SESSION_DIR, filename);

            try
                session.save(filepath);
            catch ME
                error('SessionManager:SaveFailed', ...
                    'Failed to save session %s: %s', session.SessionId, ME.message);
            end
        end

        function session = loadSession(obj, sessionId)
        % loadSession  Load a conversation session from disk.
        %   sessionId : string session identifier
        %   Returns a new mbdc.ConversationSession object
            filename = obj.getSessionFilename(sessionId);
            filepath = fullfile(obj.SESSION_DIR, filename);

            if ~isfile(filepath)
                error('SessionManager:SessionNotFound', ...
                    'Session file not found: %s', sessionId);
            end

            session = mbdc.ConversationSession();
            try
                session.load(filepath);
            catch ME
                error('SessionManager:LoadFailed', ...
                    'Failed to load session %s: %s', sessionId, ME.message);
            end
        end

        function list = listSessions(obj)
        % listSessions  Get a list of all saved sessions.
        %   Returns a struct array with fields:
        %     .sessionId   - session identifier
        %     .createdAt   - creation timestamp
        %     .messageCount - number of messages
        %     .filepath    - full path to session file
        %     .lastModified - file modification time

            files = dir(fullfile(obj.SESSION_DIR, 'session_*.json'));

            if isempty(files)
                list = struct('sessionId', {}, 'createdAt', {}, ...
                    'messageCount', {}, 'filepath', {}, 'lastModified', {});
                return;
            end

            list = repmat(struct('sessionId', '', 'createdAt', '', ...
                'messageCount', 0, 'filepath', '', 'lastModified', datetime()), ...
                numel(files), 1);

            for k = 1:numel(files)
                filepath = fullfile(files(k).folder, files(k).name);
                list(k).filepath = filepath;
                list(k).lastModified = datetime(files(k).datenum, 'ConvertFrom', 'datenum');

                try
                    % Quick parse to get metadata without loading full session
                    raw = fileread(filepath);
                    data = jsondecode(raw);

                    if isfield(data, 'sessionId')
                        list(k).sessionId = string(data.sessionId);
                    end
                    if isfield(data, 'createdAt')
                        list(k).createdAt = string(data.createdAt);
                    end
                    if isfield(data, 'messages')
                        if iscell(data.messages)
                            list(k).messageCount = numel(data.messages);
                        elseif isstruct(data.messages)
                            list(k).messageCount = numel(data.messages);
                        end
                    end
                catch
                    % If parsing fails, use filename
                    list(k).sessionId = strrep(files(k).name, '.json', '');
                end
            end

            % Sort by last modified (newest first)
            [~, idx] = sort([list.lastModified], 'descend');
            list = list(idx);
        end

        function deleteSession(obj, sessionId)
        % deleteSession  Delete a saved session from disk.
        %   sessionId : string session identifier
            filename = obj.getSessionFilename(sessionId);
            filepath = fullfile(obj.SESSION_DIR, filename);

            if isfile(filepath)
                try
                    delete(filepath);
                catch ME
                    error('SessionManager:DeleteFailed', ...
                        'Failed to delete session %s: %s', sessionId, ME.message);
                end
            end
        end

        function count = getSessionCount(obj)
        % getSessionCount  Return the number of saved sessions.
            files = dir(fullfile(obj.SESSION_DIR, 'session_*.json'));
            count = numel(files);
        end

        function clearAllSessions(obj)
        % clearAllSessions  Delete all saved sessions (use with caution).
            files = dir(fullfile(obj.SESSION_DIR, 'session_*.json'));
            for k = 1:numel(files)
                filepath = fullfile(files(k).folder, files(k).name);
                try
                    delete(filepath);
                catch
                end
            end
        end

    end

    methods (Access = private)

        function filename = getSessionFilename(~, sessionId)
        % getSessionFilename  Convert session ID to filename.
            % Remove 'sess_' prefix if present
            sid = char(sessionId);
            if startsWith(sid, 'sess_')
                sid = sid(6:end);
            end
            filename = sprintf('session_%s.json', sid);
        end

    end
end
