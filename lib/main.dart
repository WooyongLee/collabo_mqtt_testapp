import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'collabo_simulator/CollaboFwSimulator.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MQTT Connect Demo',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const MqttConnectPage(),
    );
  }
}

class MqttConnectPage extends StatefulWidget {
  const MqttConnectPage({super.key});

  @override
  State<MqttConnectPage> createState() => _MqttConnectPageState();
}

class _MqttConnectPageState extends State<MqttConnectPage> {
  FwSimulator? fw;
  final List<String> logLines = [];
  final TextEditingController _ipCtrl = TextEditingController();
  final TextEditingController _cmdCtrl = TextEditingController(
    text: "0x01 0x0b 1228800 1",
  );

  bool isConnected = false;
  bool isConnecting = false;

  List<int> iList = [];
  List<int> qList = [];
  int maxSamples = 10000;
  int maxLogLines = 200; // 최대 저장할 로그 라인 수

  @override
  void initState() {
    super.initState();
    _ipCtrl.text = '192.168.0.10';
  }

  void addLog(String text) {
    setState(() {
      logLines.add(text);

      // maxLogLines 초과 시 가장 오래된 것부터 삭제
      while (logLines.length > maxLogLines) {
        logLines.removeAt(0);
      }
    });
  }

  Future<void> _connect() async {
    fw = FwSimulator(
      ip: _ipCtrl.text,
      onLog: (msg) => addLog(msg),
      onConnState: (ok) => setState(() => isConnected = ok),
      onData2: (iData, qData) => addIQData(iData, qData),
    );
    await fw!.init();
  }

  Future<void> _disconnect() async {
    if (fw != null) {
      await fw?.disconnect();
    }
  }

  void addIQData(List<int> iData, List<int> qData) {
    setState(() {

      iList.clear();
      qList.clear();

      var iLength = iData.length;
      for (int i = 0 ; i < iLength ; i++) {
        iList.add(iData[i]);
        if (i > maxSamples) break;
      }

      var qLength = iData.length;
      for (int i = 0 ; i < qLength ; i++) {
        qList.add(qData[i]);
        if (i > maxSamples) break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("MQTT Connect Demo")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _ipCtrl,
              decoration: const InputDecoration(
                labelText: "Broker IP",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            // Connect / Disconnect Button Row
            Row(
              children: [
                ElevatedButton(
                  onPressed: isConnected ? null : _connect,
                  child: const Text("Connect"),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: isConnected ? _disconnect : null,
                  child: const Text("Disconnect"),
                ),
                const SizedBox(width: 20),
                Text(
                  isConnected ? "🟢 Connected" : "🔴 Disconnected",
                  style: TextStyle(
                    color: isConnected ? Colors.green : Colors.red,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const Divider(height: 24),

            // wrp/command Send UI
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cmdCtrl,
                    decoration: const InputDecoration(
                      labelText: "wrp/command payload",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: isConnected
                      ? () => fw?.publishCommand(_cmdCtrl.text)
                      : null,
                  child: const Text("Send"),
                ),
              ],
            ),

            const SizedBox(height: 20),
            const Text(
              "Received Log",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            // Log Output
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                ),
                child: ListView.builder(
                  itemCount: logLines.length,
                  itemBuilder: (ctx, idx) => Text(logLines[idx]),
                ),
              ),
            ),

            const SizedBox(height: 10),

            Expanded(child: buildIQChart()),
            const SizedBox(height: 4),
            buildLegend(),
          ],
        ),
      ),
    );
  }

  Widget buildIQChart() {
    if (iList.isEmpty) {
      return const Center(child: Text("No IQ data"));
    }

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: iList.length.toDouble(),
        minY: -32767,
        maxY: 32767,
        lineBarsData: [
          // I-Channel (Red)
          LineChartBarData(
            spots: List.generate(
              iList.length,
              (i) => FlSpot(i.toDouble(), iList[i].toDouble()),
            ),
            isCurved: false,
            color: Colors.red,
            barWidth: 1,
            dotData: const FlDotData(show: false),
          ),
          // Q-Channel (Blue)
          LineChartBarData(
            spots: List.generate(
              qList.length,
              (i) => FlSpot(i.toDouble(), qList[i].toDouble()),
            ),
            isCurved: false,
            color: Colors.blue,
            barWidth: 1,
            dotData: const FlDotData(show: false),
          ),
        ],
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: true),titlesData: FlTitlesData(
          show: true,
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: 2000, // X축 라벨 간격 (샘플 단위)
              getTitlesWidget: (value, meta) {
                return Text(value.toInt().toString(),
                    style: const TextStyle(fontSize: 10));
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: 17000, // Y축 단위
              getTitlesWidget: (value, meta) {
                return Text(value.toInt().toString(),
                    style: const TextStyle(fontSize: 10));
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: const [
            Icon(Icons.circle, color: Colors.red, size: 12),
            SizedBox(width: 4),
            Text("I-Channel"),
          ],
        ),
        const SizedBox(width: 16),
        Row(
          children: const [
            Icon(Icons.circle, color: Colors.blue, size: 12),
            SizedBox(width: 4),
            Text("Q-Channel"),
          ],
        ),
      ],
    );
  }
}
