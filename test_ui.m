% 测试脚本
cd 'C:\Users\Administrator\Documents\GitHub\MBD Copilot0410'
rehash

fprintf('启动 MBDCopilot...\n');
MBDCopilot.closeAllInstances();
pause(0.5);

app = MBDCopilot();
pause(2);

fig = gcf;
frame = getframe(fig);
img = frame.cdata;
imwrite(img, 'test_screenshot3.png');
fprintf('截图已保存\n');

MBDCopilot.closeAllInstances();
fprintf('完成\n');