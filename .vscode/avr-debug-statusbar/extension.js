const vscode = require("vscode");

// Per architecture (ARCH in project.mk): interfaces that can debug, the launch
// configuration in .vscode/launch.json, and the button label.
const TARGETS = {
  avr: {
    interfaces: new Set(["jtag", "pdi", "debugwire"]),
    launch: "Debug AVR (Atmel-ICE)",
    label: "AVR",
    requirement: "the Atmel-ICE with JTAG, PDI, or debugWIRE",
  },
  sam: {
    interfaces: new Set(["swd"]),
    launch: "Debug SAM (Atmel-ICE)",
    label: "SAM",
    requirement: "the Atmel-ICE over SWD",
  },
};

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
  let target = TARGETS.avr;
  const showTarget = () => {
    item.text = `$(debug-start) Debug ${target.label}`;
    item.tooltip = `Start the ${target.label} debug session`;
  };
  showTarget();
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
      const arch = readSetting(config, "ARCH") ?? "avr";
      target = TARGETS[arch] ?? TARGETS.avr;
      showTarget();
      const probe = readSetting(config, "PROBE");
      const debugInterface = readSetting(config, "INTERFACE");
      const supported =
        probe === "atmelice" && target.interfaces.has(debugInterface);
      if (supported) {
        item.show();
      } else {
        item.hide();
      }
      return supported;
    } catch (error) {
      item.hide();
      console.error("Unable to read project.mk for debug availability.", error);
      vscode.window.showErrorMessage(
        `Unable to read project.mk; the Debug button is unavailable: ${error}`,
      );
      return false;
    }
  };

  const startDebugging = async () => {
    const folder = vscode.workspace.workspaceFolders?.[0];
    if (!folder || !(await isDebugSupported())) {
      vscode.window.showErrorMessage(
        `${target.label} debugging requires ${target.requirement}.`,
      );
      return;
    }

    try {
      const started = await vscode.debug.startDebugging(
        folder,
        target.launch,
      );
      if (!started) {
        vscode.window.showErrorMessage(
          `VS Code could not start the ${target.label} debug session.`,
        );
      }
    } catch (error) {
      console.error(`Unable to start the ${target.label} debug session.`, error);
      vscode.window.showErrorMessage(
        `Unable to start the ${target.label} debug session: ${error}`,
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
