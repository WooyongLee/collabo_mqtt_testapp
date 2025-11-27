import 'dart:typed_data';

class CalibrationData {
  final int deviceSerial;     // 1 byte
  final int calibrationPath;  // 1 byte
  final int frequency;        // 8 bytes (Hz)
  final int preamp;           // 1 byte
  final int attenuatorLevel;  // 1 byte
  final int timeDelay;        // 4 bytes (ps x 100)
  final int phase;            // 4 bytes (deg x 100)
  final int ampLevel;         // 4 bytes (dB x 100)
  final int frameStartIndex;  // 4 bytes
  final int calStatus;        // 4 bytes (0/1)
  final int timestamp;        // 4 bytes (Unix time)
  final int captureResult;    // 4 bytes (S32)

  CalibrationData({
    required this.deviceSerial,
    required this.calibrationPath,
    required this.frequency,
    required this.preamp,
    required this.attenuatorLevel,
    required this.timeDelay,
    required this.phase,
    required this.ampLevel,
    required this.frameStartIndex,
    required this.calStatus,
    required this.timestamp,
    required this.captureResult,
  });

  /// Convert this object into a 40-byte Uint8List (Little Endian)
  Uint8List toBytes() {
    final buffer = ByteData(40);
    int offset = 0;

    buffer.setUint8(offset, deviceSerial); offset += 1;
    buffer.setUint8(offset, calibrationPath); offset += 1;
    buffer.setUint64(offset, frequency, Endian.little); offset += 8;
    buffer.setUint8(offset, preamp); offset += 1;
    buffer.setUint8(offset, attenuatorLevel); offset += 1;
    buffer.setInt32(offset, timeDelay, Endian.little); offset += 4;
    buffer.setInt32(offset, phase, Endian.little); offset += 4;
    buffer.setInt32(offset, ampLevel, Endian.little); offset += 4;
    buffer.setInt32(offset, frameStartIndex, Endian.little); offset += 4;
    buffer.setInt32(offset, calStatus, Endian.little); offset += 4;
    buffer.setUint32(offset, timestamp, Endian.little); offset += 4;
    buffer.setInt32(offset, captureResult, Endian.little); offset += 4;

    return buffer.buffer.asUint8List();
  }
}
