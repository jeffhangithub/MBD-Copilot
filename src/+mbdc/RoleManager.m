% =============================================================================
% 文件: RoleManager.m
% 版本: 2026-04-16
% 路径: src/+mbdc/RoleManager.m
% -----------------------------------------------------------------------------
% 功能说明:
%   角色管理器。负责从 roles/ 文件夹加载角色定义，解析 Markdown 格式的角色
%   配置文件，提供角色选择和切换功能。
%
% 被主程序调用:
%   是 - 被 MBDCopilot 调用
%   - 右侧边栏 Tab 1 角色选择
%
% 死代码:
%   否 - 所有方法均被使用
% =============================================================================

classdef RoleManager < handle
% mbdc.RoleManager  Role management for MBD Copilot.
%
% Loads role definitions from Markdown files in the roles/ directory.
% Each role file contains: name, description, systemPrompt, skills, tools.
%
% Usage:
%   rm = mbdc.RoleManager();
%   rm.loadRoles();
%   names = rm.getRoleNames();
%   r = rm.loadRole('default');
%   current = rm.getCurrentRole();

    properties
        RolesFolder string = ""
    end

    properties (SetAccess = private)
        RolesList   cell
        CurrentRoleName string = ""
    end

    methods

        function obj = RoleManager(rolesFolder)
            if nargin < 1
                obj.RolesFolder = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), 'roles');
            else
                obj.RolesFolder = rolesFolder;
            end
            obj.RolesList = {};
        end

        function loadRoles(obj)
            obj.RolesList = {};
            if ~isfolder(obj.RolesFolder)
                warning('RoleManager:FolderNotFound', 'Roles folder not found: %s', obj.RolesFolder);
                return;
            end

            files = dir(fullfile(obj.RolesFolder, '*.md'));
            for idx = 1:numel(files)
                filepath = fullfile(obj.RolesFolder, files(idx).name);
                roleEntry = obj.parseRoleFile(filepath);
                if ~isempty(roleEntry)
                    obj.RolesList{end+1} = roleEntry;
                end
            end

            if isempty(obj.CurrentRoleName) && ~isempty(obj.RolesList)
                obj.CurrentRoleName = obj.RolesList{1}.name;
            end
        end

        function names = getRoleNames(obj)
            names = {};
            for idx = 1:numel(obj.RolesList)
                names{end+1} = obj.RolesList{idx}.name;
            end
        end

        function roleEntry = loadRole(obj, roleName)
            roleEntry = struct();
            for idx = 1:numel(obj.RolesList)
                if strcmp(obj.RolesList{idx}.name, roleName)
                    roleEntry = obj.RolesList{idx};
                    obj.CurrentRoleName = roleName;
                    return;
                end
            end
        end

        function currentRole = getCurrentRole(obj)
            currentRole = obj.loadRole(obj.CurrentRoleName);
        end

        function name = getCurrentRoleName(obj)
            name = obj.CurrentRoleName;
        end

        function setCurrentRole(obj, roleName)
            obj.CurrentRoleName = roleName;
        end

    end

    methods (Access = private)

        function roleEntry = parseRoleFile(obj, filepath)
            % Simple parser - just extract name and basic info
            roleEntry = [];

            if ~isfile(filepath)
                return;
            end

            txt = fileread(filepath);

            % Get name from first # heading
            nameStr = '';
            line1 = strtrim(splitlines(txt));
            if ~isempty(line1) && startsWith(line1{1}, '# ')
                nameStr = strtrim(line1{1}(3:end));
            end
            if isempty(nameStr)
                [~, nameStr, ~] = fileparts(filepath);
            end

            % Build simple struct
            roleEntry = struct('name', nameStr, 'description', '', 'systemPrompt', '', 'skills', {{}}, 'tools', {{}});
        end

    end
end
