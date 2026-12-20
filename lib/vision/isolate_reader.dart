// Runs the display reader in one long-lived background isolate, so camera
// frames never block the UI thread (CLAUDE.md rule 4).
//
// Combines deterministic 7-segment geometry with the quantized TFLite CNN
// (assets/models/seven_segment.tflite) via flutter_litert inside the worker.

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_litert/flutter_litert.dart';

import 'digit_reader.dart';
import 'frame_crop.dart';
import 'reader/display_reader.dart';

const _mlLabels = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '.'];

class FrameResult {
  const FrameResult(this.reading, this.crop);
  final FrameReading reading;

  /// The guide-box crop the reader saw (debug overlay only).
  final GrayImage? crop;
}

class IsolateDigitReader implements DigitReader {
  Isolate? _isolate;
  SendPort? _send;
  ReceivePort? _receive;
  final _pending = <int, Completer<Object>>{};
  var _nextId = 0;
  var _disposed = false;

  @override
  Future<void> load() async {
    if (_send != null) return;

    Uint8List? modelBytes;
    try {
      final data = await rootBundle.load('assets/models/seven_segment.tflite');
      modelBytes = data.buffer.asUint8List();
    } catch (_) {
      // Pure unit tests without Flutter asset bundle fall back to bar reader.
      modelBytes = null;
    }

    final receive = ReceivePort();
    _receive = receive;
    final ready = Completer<SendPort>();
    receive.listen((msg) {
      if (msg is SendPort) {
        ready.complete(msg);
      } else if (msg is List && msg.length == 2) {
        final c = _pending.remove(msg[0] as int);
        c?.complete(msg[1] as Object);
      }
    });
    try {
      _isolate = await Isolate.spawn(
        _worker,
        [receive.sendPort, modelBytes],
        debugName: 'digit-reader',
        errorsAreFatal: false,
      );
      _send = await ready.future.timeout(const Duration(seconds: 5));
    } catch (e) {
      await dispose();
      throw DigitReaderUnavailable('reader isolate did not start: $e');
    }
  }

  Future<Object> _ask(Object request) {
    final send = _send;
    if (_disposed || send == null) {
      return Future.error(StateError('reader is not loaded'));
    }
    final id = _nextId++;
    final c = Completer<Object>();
    _pending[id] = c;
    send.send([id, request]);
    return c.future;
  }

  @override
  Future<FrameReading> read(GrayImage crop) async {
    final reply = await _ask(_GrayRequest(crop));
    if (reply is _Failure) throw StateError(reply.message);
    return (reply as FrameResult).reading;
  }

  /// Crops the guide box out of a camera frame and reads it, all in the
  /// background isolate. Copies Y (and optional U/V) bytes once.
  Future<FrameResult> readFrame(
    YPlane plane, {
    required int rotation,
    required NormRect box,
    bool withCrop = false,
  }) async {
    final uBytes = plane.uBytes;
    final vBytes = plane.vBytes;
    final reply = await _ask(
      _FrameRequest(
        TransferableTypedData.fromList([plane.bytes]),
        uBytes == null ? null : TransferableTypedData.fromList([uBytes]),
        vBytes == null ? null : TransferableTypedData.fromList([vBytes]),
        plane.width,
        plane.height,
        plane.rowStride,
        plane.uvRowStride,
        plane.uvPixelStride,
        rotation,
        box,
        withCrop,
      ),
    );
    if (reply is _Failure) throw StateError(reply.message);
    return reply as FrameResult;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _send = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _receive?.close();
    _receive = null;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(StateError('reader was closed'));
    }
    _pending.clear();
  }
}

class _GrayRequest {
  const _GrayRequest(this.image);
  final GrayImage image;
}

class _FrameRequest {
  const _FrameRequest(
    this.bytes,
    this.uBytes,
    this.vBytes,
    this.width,
    this.height,
    this.rowStride,
    this.uvRowStride,
    this.uvPixelStride,
    this.rotation,
    this.box,
    this.withCrop,
  );
  final TransferableTypedData bytes;
  final TransferableTypedData? uBytes;
  final TransferableTypedData? vBytes;
  final int width, height, rowStride, uvRowStride, uvPixelStride, rotation;
  final NormRect box;
  final bool withCrop;
}

class _Failure {
  const _Failure(this.message);
  final String message;
}

void _worker(List<Object?> init) {
  final toMain = init[0] as SendPort;
  final modelBytes = init[1] as Uint8List?;

  CompiledModel? model;
  if (modelBytes != null) {
    try {
      model = CompiledModel.fromBuffer(modelBytes);
      // ignore: avoid_print
      print('[SAHITAUL_ML] TFLite model loaded (${modelBytes.length} bytes)');
    } catch (e) {
      // ignore: avoid_print
      print('[SAHITAUL_ML] TFLite load failed: $e');
      model = null;
    }
  }

  DigitClassifier? mlClassifier;
  if (model != null) {
    final loadedModel = model;
    mlClassifier = (Float32List patch64x64) {
      try {
        final outputs = loadedModel.run([patch64x64]);
        if (outputs.isEmpty) return null;
        final probs = outputs[0];
        var bestIdx = 0;
        var bestProb = -1.0;
        for (var i = 0; i < probs.length && i < _mlLabels.length; i++) {
          final p = (probs[i] as num).toDouble();
          if (p > bestProb) {
            bestProb = p;
            bestIdx = i;
          }
        }
        if (bestProb <= 0) return null;
        return (char: _mlLabels[bestIdx], confidence: bestProb);
      } catch (_) {
        return null;
      }
    };
  }

  final inbox = ReceivePort();
  toMain.send(inbox.sendPort);
  inbox.listen((msg) {
    final list = msg as List;
    final id = list[0] as int;
    final req = list[1];
    Object reply;
    try {
      if (req is _GrayRequest) {
        reply = FrameResult(readDisplay(req.image, mlClassifier: mlClassifier), null);
      } else if (req is _FrameRequest) {
        final plane = YPlane(
          bytes: req.bytes.materialize().asUint8List(),
          width: req.width,
          height: req.height,
          rowStride: req.rowStride,
          uBytes: req.uBytes?.materialize().asUint8List(),
          vBytes: req.vBytes?.materialize().asUint8List(),
          uvRowStride: req.uvRowStride,
          uvPixelStride: req.uvPixelStride,
        );
        final crop = cropUpright(plane, rotation: req.rotation, box: req.box);
        reply = FrameResult(
          readDisplay(crop, mlClassifier: mlClassifier),
          req.withCrop ? crop : null,
        );
      } else {
        reply = const _Failure('unknown request');
      }
    } catch (e) {
      reply = _Failure('$e');
    }
    toMain.send([id, reply]);
  });
}
