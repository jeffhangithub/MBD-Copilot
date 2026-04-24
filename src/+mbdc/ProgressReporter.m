% =============================================================================
% 文件: ProgressReporter.m
% 版本: 2026-04-16
% 路径: src/+mbdc/ProgressReporter.m
% -----------------------------------------------------------------------------
% 功能说明:
%   工作进展汇报组件。显示当前任务的完成度、关键里程碑状态等信息。
%
% 被主程序调用:
%   是 - 被 MBDCopilot 调用
%   - 右侧边栏 Tab 2 工作进展
%
% 死代码:
%   否 - 所有方法均被使用
% =============================================================================

classdef ProgressReporter < handle
% mbdc.ProgressReporter  Progress reporter for MBD Copilot.
%
% Displays task completion progress and milestone status.
%
% Usage:
%   reporter = mbdc.ProgressReporter();
%   reporter.setTask('Implement Feature X', 0.8);
%   reporter.setMilestone('Design', 'completed');
%   reporter.setMilestone('Implementation', 'in_progress');
%   reporter.getFormattedReport();

    properties
        TaskName       string = ""
        TaskCompletion double = 0.0  % 0.0 to 1.0
        Milestones     cell   % Cell array of milestone structs
    end

    properties (SetAccess = private)
        LastUpdate datetime = datetime('now')
    end

    methods

        function obj = ProgressReporter()
        % ProgressReporter  Construct the progress reporter.
            obj.Milestones = {};
        end

        function setTask(obj, taskName, completion)
        % setTask  Set the current task name and completion percentage.
        %   completion: double between 0.0 and 1.0
            obj.TaskName = taskName;
            obj.TaskCompletion = max(0, min(1, completion));
            obj.LastUpdate = datetime('now');
        end

        function addMilestone(obj, name, status)
        % addMilestone  Add or update a milestone.
        %   status: 'pending', 'in_progress', 'completed', 'blocked'
            milestone = struct('name', name, 'status', status);
            obj.Milestones{end+1} = milestone; %#ok<AGROW>
            obj.LastUpdate = datetime('now');
        end

        function updateMilestone(obj, name, status)
        % updateMilestone  Update status of an existing milestone by name.
            for i = 1:numel(obj.Milestones)
                if strcmp(obj.Milestones{i}.name, name)
                    obj.Milestones{i}.status = status;
                    obj.LastUpdate = datetime('now');
                    return;
                end
            end
            % If not found, add it
            obj.addMilestone(name, status);
        end

        function clearMilestones(obj)
        % clearMilestones  Clear all milestones.
            obj.Milestones = {};
            obj.LastUpdate = datetime('now');
        end

        function report = getFormattedReport(obj)
        % getFormattedReport  Get formatted progress report as cell array.
            report = {};

            % Task section
            if ~isempty(obj.TaskName)
                report{end+1} = sprintf('## Task: %s', obj.TaskName); %#ok<AGROW>

                % Progress bar
                pct = round(obj.TaskCompletion * 100);
                barLen = 10;
                filled = round(barLen * obj.TaskCompletion);
                barStr = [repmat('█', 1, filled), repmat('░', 1, barLen-filled)];
                report{end+1} = sprintf('  Progress: %s %d%%', barStr, pct); %#ok<AGROW>
                report{end+1} = ''; %#ok<AGROW>
            end

            % Milestones section
            if ~isempty(obj.Milestones)
                report{end+1} = '## Milestones'; %#ok<AGROW>
                for i = 1:numel(obj.Milestones)
                    m = obj.Milestones{i};
                    icon = obj.getStatusIcon(m.status);
                    report{end+1} = sprintf('  %s %s: %s', icon, m.name, m.status); %#ok<AGROW>
                end
            end

            % Last update time
            report{end+1} = ''; %#ok<AGROW>
            report{end+1} = sprintf('(Updated: %s)', char(obj.LastUpdate, 'HH:mm:ss')); %#ok<AGROW>
        end

        function reset(obj)
        % reset  Reset all progress to initial state.
            obj.TaskName = "";
            obj.TaskCompletion = 0.0;
            obj.Milestones = {};
            obj.LastUpdate = datetime('now');
        end

    end % public methods

    methods (Access = private)

        function icon = getStatusIcon(~, status)
        % getStatusIcon  Get icon for milestone status.
            switch lower(status)
                case 'completed'
                    icon = '✅';
                case 'in_progress'
                    icon = '🔄';
                case 'pending'
                    icon = '⏳';
                case 'blocked'
                    icon = '🚫';
                otherwise
                    icon = '❓';
            end
        end

    end % private methods
end
