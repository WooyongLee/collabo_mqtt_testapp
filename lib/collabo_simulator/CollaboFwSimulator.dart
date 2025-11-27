import 'dart:typed_data';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

class FwSimulator {
  final String ip;
  late MqttServerClient client;

  Function(String)? onLog; // UI 에 로그 전달
  Function(bool)? onConnState;
  Function(List<int> iData, List<int> qData)? onData2;

  FwSimulator({required this.ip, this.onLog, this.onConnState, this.onData2});

  Future<bool> init() async{

    client = MqttServerClient(ip, 'fw_simulator');
    client.port = 1883;
    client.logging(on: false);

    client.onConnected = () {
      onLog?.call("[MQTT] Connected");
      onConnState?.call(true);
    };
    client.onDisconnected = () {
      onLog?.call("[MQTT] Disconnected");
      onConnState?.call(false);
    };

    final connMsg = MqttConnectMessage()
      .withClientIdentifier("fw_simulator")
      .startClean();

    client.connectionMessage = connMsg;

    try {
      await client.connect();
    } catch (e) {
      onLog?.call("MQTT Connection failed: $e");
      client.disconnect();
      return false;
    }

    // Subscribe
    client.subscribe("wrp/command", MqttQos.atMostOnce);
    client.subscribe("wrp/data1", MqttQos.atMostOnce);
    client.subscribe("wrp/data2", MqttQos.atMostOnce);

    client.updates!.listen((messages) {
      final recMess = messages[0].payload as MqttPublishMessage;
      final topic = messages[0].topic;

      final bytes = Uint8List.view(recMess.payload.message.buffer, 0, recMess.payload.message.length);

      if (topic == "wrp/command") {
        final msgStr = MqttPublishPayload.bytesToStringAsString(
          recMess.payload.message);
        onLog?.call("[wrp/command] $msgStr");
        _handleCommand(msgStr);
      }

      if (topic == "wrp/data1") {
        _handleData1(bytes);
      } else if (topic == "wrp/data2") {
        _handleData2(bytes);
      }
    });

    return true;
  }

  Future<void> disconnect() async => client.disconnect();

  /// Handle wrp/command messages
  void _handleCommand(String message) {
    // Expected: "0x01 0x0b 1228800 1"
    final parts = message.split(" ");
    onLog?.call("Parsed Command: $parts");
  }

  void _handleData1(Uint8List bytes) {
    final str = String.fromCharCodes(bytes);
    onLog?.call("[RECV] [wrp/data1] $str");
  }

  void _handleData2(Uint8List bytes) {
    if (bytes.length < 6) {
      onLog?.call("[RECV] [wrp/data2] Invalid frame");
      return;
    }

    final mode = bytes[0];
    final type = bytes[1];
    final sampleLength = bytes[2] |
    (bytes[3] << 8) |
    (bytes[4] << 16) |
    (bytes[5] << 24);

    int totalIQ = (bytes.length - 6) ~/ 4;  // 4 bytes per IQ pair
    List<int> iVals = [];
    List<int> qVals = [];

    onLog?.call(
        "[RECV] [wrp/data2] mode=$mode type=$type len=$sampleLength ");

    // 최소 3쌍 = 3 × 4byte = 12byte 필요
    final pairs = <String>[];
    int availableIQ = (bytes.length - 6) ~/ 4;
    int extractCount = availableIQ < 3 ? availableIQ : 3;

    for (int i = 0; i < totalIQ; i++) {
      int base = 6 + (i * 4);
      int iVal = bytes[base] | (bytes[base + 1] << 8);
      int qVal = bytes[base + 2] | (bytes[base + 3] << 8);
      if (i < extractCount)
      {
        pairs.add("($iVal,$qVal)");
      }

      if (i == extractCount - 1) {
        onLog?.call("  I, Q samples (3 pairs): ${pairs.join(", ")}");
      }
      iVals.add(iVal);
      qVals.add(qVal);
    }
    onData2?.call(iVals, qVals);  // UI 쪽으로 전달
  }

  void publishCommand(String cmd) {
    final builder = MqttClientPayloadBuilder();
    builder.addString(cmd);

    client.publishMessage(
      "wrp/command",
      MqttQos.atLeastOnce,
      builder.payload!,
    );

    onLog?.call("[SEND] [wrp/command] $cmd");
  }

  /// Make binary message according to 표 3.1-2
  ///
  /// Byte0  : Mode = 1
  /// Byte1  : Type = 0x0b
  /// Byte2~5: Sample Length (Little Endian)
  /// Byte6~ : I/Q Data (2byte I + 2byte Q) * sampleLength
  Uint8List _makeTimeRecordBinary(int sampleLength) {
    // 총 크기 = 6 + sampleLength * 4
    final totalSize = 6 + sampleLength * 4;
    final bytes = Uint8List(totalSize);
    final byteData = ByteData.view(bytes.buffer);

    // [0] Mode
    byteData.setUint8(0, 1);

    // [1] Type
    byteData.setUint8(1, 0x0b);

    // [2]~[5] Sample Length (little endian)
    byteData.setUint32(2, sampleLength, Endian.little);

    // -----------------------------------------------------------
    // Generate mock I/Q values
    // I, Q: 2-byte signed integer
    // -----------------------------------------------------------
    int offset = 6;

    for (int i = 0; i < sampleLength; i++) {
      int iValue = (1000 * (i % 10));    // 임의 I 값
      int qValue = (2000 * (i % 10));    // 임의 Q 값

      // clamp to int16
      iValue = iValue.clamp(-32768, 32767);
      qValue = qValue.clamp(-32768, 32767);

      byteData.setInt16(offset, iValue, Endian.little);
      byteData.setInt16(offset + 2, qValue, Endian.little);
      offset += 4;
    }

    return bytes;
  }
}