const fs = require('node:fs');
const path = require('node:path');
const { spawn } = require('node:child_process');
const vscode = require('vscode');

function activate(context) {
  const output = vscode.window.createOutputChannel('Keil 编译');
  context.subscriptions.push(output);

  context.subscriptions.push(vscode.commands.registerCommand('keilContext.buildCurrentProject', async (resource) => {
    if (!resource || resource.scheme !== 'file') {
      vscode.window.showErrorMessage('请在已打开的 Keil 工程源文件正文中右键编译。');
      return;
    }

    const workspaceFolder = vscode.workspace.getWorkspaceFolder(resource);
    if (!workspaceFolder) {
      vscode.window.showErrorMessage('该文件夹不在当前 VS Code 工作区中。');
      return;
    }

    const saved = await vscode.workspace.saveAll(false);
    if (!saved) {
      vscode.window.showErrorMessage('保存文件失败，已取消 Keil 编译。');
      return;
    }

    const workspacePath = workspaceFolder.uri.fsPath;
    let projectDirectory = resource.fsPath;
    if (fs.existsSync(projectDirectory) && fs.statSync(projectDirectory).isFile()) {
      projectDirectory = path.dirname(projectDirectory);
    }

    while (true) {
      if (fs.existsSync(path.join(projectDirectory, 'Project.uvproj'))) {
        break;
      }
      if (projectDirectory === workspacePath) {
        vscode.window.showErrorMessage('所选文件不属于包含 Project.uvproj 的 Keil 工程。');
        return;
      }
      const parentDirectory = path.dirname(projectDirectory);
      if (parentDirectory === projectDirectory) {
        vscode.window.showErrorMessage('找不到所属的 Keil 工程。');
        return;
      }
      projectDirectory = parentDirectory;
    }

    const relativeDirectory = path.relative(workspacePath, projectDirectory);
    const outsideWorkspace = relativeDirectory === '..'
      || relativeDirectory.startsWith(`..${path.sep}`)
      || path.isAbsolute(relativeDirectory);
    if (outsideWorkspace) {
      vscode.window.showErrorMessage('工程文件夹必须位于当前工作区内。');
      return;
    }

    const buildScript = path.join(workspaceFolder.uri.fsPath, '.vscode', 'build-keil.ps1');
    if (!fs.existsSync(buildScript)) {
      vscode.window.showErrorMessage('找不到 .vscode/build-keil.ps1 编译脚本。');
      return;
    }

    output.clear();
    output.show(true);
    output.appendLine(`工程：${relativeDirectory}`);
    output.appendLine('正在调用 Keil C51 编译……');

    const args = [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      buildScript,
      '-ProjectDir',
      relativeDirectory,
    ];

    const process = spawn('powershell.exe', args, {
      cwd: workspacePath,
      windowsHide: true,
    });

    process.stdout.setEncoding('utf8');
    process.stderr.setEncoding('utf8');
    process.stdout.on('data', (data) => output.append(data));
    process.stderr.on('data', (data) => output.append(data));
    process.on('error', (error) => {
      output.appendLine(`无法启动编译任务：${error.message}`);
      vscode.window.showErrorMessage(`Keil 编译任务启动失败：${error.message}`);
    });
    process.on('close', (code) => {
      if (code === 0) {
        output.appendLine('编译完成。');
        vscode.window.showInformationMessage('Keil 编译完成，烧录 HEX 已更新。');
      } else {
        output.appendLine(`编译失败，退出代码：${code}`);
        vscode.window.showErrorMessage(`Keil 编译失败（退出代码 ${code}），请查看“Keil 编译”输出。`);
      }
    });
  }));
}

function deactivate() {}

module.exports = { activate, deactivate };
