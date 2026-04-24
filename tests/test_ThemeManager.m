% =============================================================================
% 文件: test_ThemeManager.m
% 版本: 2026-04-15
% 功能说明:
%   ThemeManager 类的单元测试
%   验证主题检测、颜色方案、主题切换等功能
%
% 使用方法:
%   在 MATLAB 命令窗口运行: test_ThemeManager
%   或使用 MATLAB 测试运行器: runtests test_ThemeManager.m
% =============================================================================

classdef test_ThemeManager < matlab.unittest.TestCase

    properties
        OriginalTheme
        OriginalPath
    end

    methods (TestClassSetup)
        function setupClass(testCase)
            % 保存原始路径并添加 src/+mbdc
            testCase.OriginalPath = path;
            srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
            addpath(genpath(srcPath));

            % 保存原始主题设置
            testCase.OriginalTheme = mbdc.ThemeManager.getCurrentTheme();
        end
    end

    methods (TestClassTeardown)
        function teardownClass(testCase)
            % 恢复原始主题
            try
                mbdc.ThemeManager.setTheme(testCase.OriginalTheme);
            catch
                % 忽略恢复失败
            end
            % 恢复原始路径
            path(testCase.OriginalPath);
        end
    end

    methods (Test)

        %% === getCurrentTheme 测试 ===

        function test_getCurrentTheme_returnsValidTheme(testCase)
            % 测试返回有效主题
            theme = mbdc.ThemeManager.getCurrentTheme();
            testCase.verifyTrue(strcmp(theme, 'dark') || strcmp(theme, 'light'));
        end

        %% === setTheme 测试 ===

        function test_setTheme_dark(testCase)
            % 测试设置暗色主题
            mbdc.ThemeManager.setTheme('dark');
            testCase.verifyEqual(mbdc.ThemeManager.getCurrentTheme(), 'dark');
        end

        function test_setTheme_light(testCase)
            % 测试设置亮色主题
            mbdc.ThemeManager.setTheme('light');
            testCase.verifyEqual(mbdc.ThemeManager.getCurrentTheme(), 'light');
        end

        function test_setTheme_invalidTheme(testCase)
            % 测试设置无效主题
            testCase.verifyError(@() mbdc.ThemeManager.setTheme('blue'), ...
                'ThemeManager:InvalidTheme');
        end

        %% === getColors 测试 ===

        function test_getColors_darkTheme(testCase)
            % 测试获取暗色主题颜色
            colors = mbdc.ThemeManager.getColors('dark');
            testCase.verifyInstanceOf(colors, 'struct');
            testCase.verifyColorValue(colors.background, [0.13 0.13 0.13]);
        end

        function test_getColors_lightTheme(testCase)
            % 测试获取亮色主题颜色
            colors = mbdc.ThemeManager.getColors('light');
            testCase.verifyInstanceOf(colors, 'struct');
            testCase.verifyColorValue(colors.background, [0.95 0.95 0.95]);
        end

        function test_getColors_noArgUsesCurrent(testCase)
            % 测试不传参数时使用当前主题
            colors = mbdc.ThemeManager.getColors();
            testCase.verifyInstanceOf(colors, 'struct');
        end

        function test_getColors_hasAllRequiredFields(testCase)
            % 测试颜色结构包含所有必需字段
            colors = mbdc.ThemeManager.getColors('dark');

            requiredFields = {'background', 'sidebarBg', 'chatBg', 'panelBg', ...
                             'buttonBg', 'primaryButton', 'textPrimary', ...
                             'textSecondary', 'textTertiary', 'accent', ...
                             'success', 'error', 'warning'};

            for i = 1:numel(requiredFields)
                testCase.verifyTrue(isfield(colors, requiredFields{i}), ...
                    sprintf('Missing color field: %s', requiredFields{i}));
            end
        end

        %% === getDarkColors 测试 ===

        function test_getDarkColors_background(testCase)
            % 测试暗色主题背景色
            colors = mbdc.ThemeManager.getDarkColors();
            testCase.verifyColorValue(colors.background, [0.13 0.13 0.13]);
        end

        function test_getDarkColors_primaryButton(testCase)
            % 测试暗色主题主按钮颜色
            colors = mbdc.ThemeManager.getDarkColors();
            % 主按钮颜色应该是蓝色系
            testCase.verifyTrue(colors.primaryButton(3) > colors.primaryButton(1));
        end

        function test_getDarkColors_textPrimary(testCase)
            % 测试暗色主题主文字颜色（应该较亮）
            colors = mbdc.ThemeManager.getDarkColors();
            testCase.verifyTrue(mean(colors.textPrimary) > 0.5);
        end

        %% === getLightColors 测试 ===

        function test_getLightColors_background(testCase)
            % 测试亮色主题背景色
            colors = mbdc.ThemeManager.getLightColors();
            testCase.verifyColorValue(colors.background, [0.95 0.95 0.95]);
        end

        function test_getLightColors_textPrimary(testCase)
            % 测试亮色主题主文字颜色（应该较暗）
            colors = mbdc.ThemeManager.getLightColors();
            testCase.verifyTrue(mean(colors.textPrimary) < 0.5);
        end

        %% === 主题对比测试 ===

        function test_darkAndLight_themesAreDifferent(testCase)
            % 测试暗色和亮色主题确实不同
            darkColors = mbdc.ThemeManager.getDarkColors();
            lightColors = mbdc.ThemeManager.getLightColors();

            testCase.verifyFalse(isequal(darkColors.background, lightColors.background));
            testCase.verifyFalse(isequal(darkColors.textPrimary, lightColors.textPrimary));
        end

        %% === getChatHTMLPath 测试 ===

        function test_getChatHTMLPath_returnsChar(testCase)
            % 测试返回 HTML 路径
            path = mbdc.ThemeManager.getChatHTMLPath('dark');
            testCase.verifyInstanceOf(path, 'char');
            testCase.verifyTrue(endsWith(path, '.html'));
        end

        function test_getChatHTMLPath_noArgUsesCurrent(testCase)
            % 测试不传参数时使用当前主题
            path = mbdc.ThemeManager.getChatHTMLPath();
            testCase.verifyInstanceOf(path, 'char');
        end

        %% === 边界情况测试 ===

        function test_invalidThemeFallsBack(testCase)
            % 测试无效主题名时返回回退值而非抛出错误
            % getColors 在无效主题时返回默认（亮色）主题的颜色
            colors = mbdc.ThemeManager.getColors('invalid_theme');
            testCase.verifyInstanceOf(colors, 'struct');
            % 应该返回亮色主题的默认颜色
            testCase.verifyTrue(isfield(colors, 'background'));
        end

    end

    %% === 辅助方法 ===

    methods
        function verifyColorValue(testCase, actual, expected)
            % 辅助方法：验证颜色值（在容差范围内）
            tolerance = 0.01;
            testCase.verifyEqual(size(actual), size(expected));
            testCase.verifyTrue(all(abs(actual - expected) < tolerance));
        end
    end

end