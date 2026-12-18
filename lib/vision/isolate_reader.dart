// Runs the display reader in one long-lived background isolate, so camera
// frames never block the UI thread (CLAUDE.md rule 4).
//
// One ReceivePort stays open for the life of the reader and every reply
// carries the id of its request. (The old code used ReceivePort.first,
// which closes after one message, and never sent a reply port, so the
// first frame hung forever: AUDIT scanner cause A.)

import 'dart:async';
import 'dart:isolate';

import 'digit_reader.dart';
import 'frame_crop.dart';
import 'reader/display_reader.dart';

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
        receive.sendPort,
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
  Future<FrameReading> read(GrayImage crop, {required bool kgDisplay}) async {
    final reply = await _ask(_GrayRequest(crop, kgDisplay));
    if (reply is _Failure) throw StateError(reply.message);
    return (reply as FrameResult).reading;
  }

  /// Crops the guide box out of a camera frame and reads it, all in the
  /// background isolate. The frame bytes are copied once, so the
  /// camera can reuse its buffer.
  Future<FrameResult> readFrame(
    YPlane plane, {
    required int rotation,
    required NormRect box,
    required bool kgDisplay,
    bool withCrop = false,
  }) async {
    final reply = await _ask(
      _FrameRequest(
        TransferableTypedData.fromList([plane.bytes]),
        plane.width,
        plane.height,
        plane.rowStride,
        rotation,
        box,
        kgDisplay,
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
  const _GrayRequest(this.image, this.kg);
  final GrayImage image;
  final bool kg;
}

class _FrameRequest {
  const _FrameRequest(
    this.bytes,
    this.width,
    this.height,
    this.rowStride,
    this.rotation,
    this.box,
    this.kg,
    this.withCrop,
  );
  final TransferableTypedData bytes;
  final int width, height, rowStride, rotation;
  final NormRect box;
  final bool kg;
  final bool withCrop;
}

class _Failure {
  const _Failure(this.message);
  final String message;
}

void _worker(SendPort toMain) {
  final inbox = ReceivePort();
  toMain.send(inbox.sendPort);
  inbox.listen((msg) {
    final list = msg as List;
    final id = list[0] as int;
    final req = list[1];
    Object reply;
    try {
      if (req is _GrayRequest) {
        reply = FrameResult(readDisplay(req.image, kgDisplay: req.kg), null);
      } else if (req is _FrameRequest) {
        final plane = YPlane(
          bytes: req.bytes.materialize().asUint8List(),
          width: req.width,
          height: req.height,
          rowStride: req.rowStride,
        );
        final crop = cropUpright(plane, rotation: req.rotation, box: req.box);
        reply = FrameResult(
          readDisplay(crop, kgDisplay: req.kg),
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
