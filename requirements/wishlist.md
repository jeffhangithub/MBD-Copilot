20260417

1. 对话窗口，输入提示词后，按enter没有发送，需要改成按enter可以发送
2. Sessions 列表不需要用text窗口列出了，模仿claude插件的形式，在setting齿轮边上放置“时钟“图标代表Session历史，点击后显示历史列表。“加号”图标代表添加新的Session。
3. Sessions用tab组展示，当前的session对话显示在最前方的tab里
4. Settings不需要占据一个按钮，放一个齿轮图标就行，放在左上角 MBD Copilot文字的右侧
对话框中，出现对模型的子模块，或组件的描述文字时，子模块或组件的名称要用颜色字符和表示，鼠标移动到文字上，对应的子模型要高亮
5. Role/Progress/Log的tab组区域，调整到“+new seesion”上方。
6. Role的tab，需要给客户去文件夹里选择 xxx.md的skill定义文件，并且为Role起一个名字，也提供根据Skill内容的默认role名字。因此，创建两个md文件，BuildModel.md, ValidateModel.md 用户调试。
7. Progress tab里，要显示当前session对话的过去的摘要，过一段时间更新一下，避免用户去爬楼翻阅对话历史
8. Log tab里，要完整记录本session下，所有的app发送给LLM的提示词和LLM的回复


20260418

1. Query 输入窗口要能够根据窗口宽度变化自动伸缩。当输入内容增加，输入窗口的行数可以从一行扩展到多行。参考截图C:\Users\Administrator\Documents\GitHub\MBD Copilot0410\requirements\SimulinkCopilotUIUX.png模仿原厂Simulink Copilot的UI/UX方案
2. send 按钮可以用“纸飞机”图标替代，放在对话框右侧
3. select role下方的选项区域太大了，缩到一行
4. 左侧栏Tab组要横向自动伸缩调整，不能溢出
5. 三个“历史”，“添加”和“settings”三个图标也要跟随Tab组伸缩右对齐