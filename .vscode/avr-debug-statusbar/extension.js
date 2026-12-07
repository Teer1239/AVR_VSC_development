const vscode = require("vscode");

const DEBUG_INTERFACES = new Set(["jtag", "pdi", "debugwire"]);
const LAUNCH_CONFIGURATION = "Debug AVR (Atmel-ICE)";

function readSetting(text, name) {
  const match = text.match(
    new RegExp(`^\\s*${name}\\s*[:?+]?=\\s*([^\\s#]+)`, "m"),
  );
  return match ? match[1].toLowerCase() : undefined;
}

async function activate(context) {
  const item = vscode.window.createStatusBarItem(
    vscode.StatusBarAlignment.Left,
    100,
  );
  item.text = "$(debug-start) Debug AVR";
  item.tooltip = "Start the AVR debug session";
  item.command = "avrDebugStatusbar.start";
  context.subscriptions.push(item);

  const isDebugSupported = async () => {
    const folder = vscode.workspace.workspaceFolders?.[0];
    if (!folder) {
      item.hide();
      return false;
    }

    try {
      const uri = vscode.Uri.joinPath(folder.uri, "project.mk");
      const contents = await vscode.workspace.fs.readFile(uri);
      const config = new TextDecoder().decode(contents);
      const probe = readSetting(config, "PROBE");
      const debugInterface = readSetting(config, "INTERFACE");
      const supported =
        probe === "atmelice" && DEBUG_INTERFACES.has(debugInterface);
      if (supported) {
        item.show();
      } else {
        item.hide();
      }
      return supported;
    } catch (error) {
      item.hide();
      console.error("Unable to read project.mk for AVR debug availability.", error);
      vscode.window.showErrorMessage(
        `Unable to read project.mk; the AVR Debug button is unavailable: ${error}`,
      );
      return false;
    }
  };

  const startDebugging = async () => {
    const folder = vscode.workspace.workspaceFolders?.[0];
    if (!folder || !(await isDebugSupported())) {
      vscode.window.showErrorMessage(
        "AVR debugging requires the Atmel-ICE with JTAG, PDI, or debugWIRE.",
      );
      return;
    }

    try {
      const started = await vscode.debug.startDebugging(
        folder,
        LAUNCH_CONFIGURATION,
      );
      if (!started) {
        vscode.window.showErrorMessage(
          "VS Code could not start the AVR debug session.",
        );
      }
    } catch (error) {
      console.error("Unable to start the AVR debug session.", error);
      vscode.window.showErrorMessage(
        `Unable to start the AVR debug session: ${error}`,
      );
    }
  };

  context.subscriptions.push(
    vscode.commands.registerCommand(
      "avrDebugStatusbar.start",
      startDebugging,
    ),
  );

  const folder = vscode.workspace.workspaceFolders?.[0];
  if (folder) {
    const watcher = vscode.workspace.createFileSystemWatcher(
      new vscode.RelativePattern(folder, "project.mk"),
    );
    context.subscriptions.push(
      watcher,
      watcher.onDidChange(() => void isDebugSupported()),
      watcher.onDidCreate(() => void isDebugSupported()),
      watcher.onDidDelete(() => void isDebugSupported()),
    );
  }

  await isDebugSupported();
}

function deactivate() {}

module.exports = { activate, deactivate };
