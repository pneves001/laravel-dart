/// Illuminate\Process ported to Dart.
library;

import 'dart:io' as io;

import '../support/support.dart';

/// Process execution result (`Illuminate\Process\ProcessResult`).
class ProcessResult {
  final int exitCode;
  final String output;
  final String errorOutput;
  final String command;

  const ProcessResult({
    required this.exitCode,
    required this.output,
    required this.errorOutput,
    required this.command,
  });

  bool get successful => exitCode == 0;
  bool get failed => exitCode != 0;

  ProcessResult throwIfFailed() {
    if (failed) {
      throw io.ProcessException(command, const [], errorOutput, exitCode);
    }
    return this;
  }
}

/// Pending process builder (`Illuminate\Process\PendingProcess`).
class PendingProcess {
  String? _workingDirectory;
  final Map<String, String> _env = {};
  final ProcessManager? _manager;

  PendingProcess([this._manager]);

  PendingProcess path(String directory) {
    _workingDirectory = directory;
    return this;
  }

  PendingProcess env(Map<String, String> environment) {
    _env.addAll(environment);
    return this;
  }

  Future<ProcessResult> run(String executable, [List<String> arguments = const []]) async {
    final cmdLine = ([executable, ...arguments]).join(' ');
    final stub = _manager?.matchStub(cmdLine);
    if (stub != null) {
      _manager?.recorded.add(cmdLine);
      return stub;
    }

    final result = await io.Process.run(
      executable,
      arguments,
      workingDirectory: _workingDirectory,
      environment: _env.isEmpty ? null : _env,
    );
    return ProcessResult(
      exitCode: result.exitCode,
      output: result.stdout.toString(),
      errorOutput: result.stderr.toString(),
      command: cmdLine,
    );
  }
}

/// Process Manager (`Illuminate\Process\Factory`).
class ProcessManager {
  final Map<String, ProcessResult> _stubs = {};
  final List<String> recorded = [];

  PendingProcess path(String directory) => PendingProcess(this).path(directory);

  Future<ProcessResult> run(String executable, [List<String> arguments = const []]) =>
      PendingProcess(this).run(executable, arguments);

  void fake(Map<String, ProcessResult> stubs) => _stubs.addAll(stubs);

  ProcessResult? matchStub(String cmd) {
    for (final e in _stubs.entries) {
      if (Str.isMatch(e.key, cmd)) return e.value;
    }
    return null;
  }
}
