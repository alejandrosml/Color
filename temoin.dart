import 'dart:async';
import 'package:flutter/widgets.dart';
import 'mark.dart';

void main() {
  mark('main');
  WidgetsFlutterBinding.ensureInitialized();
  mark('binding');
  watchFrames();
  runApp(const Temoin());
}
class Temoin extends StatefulWidget {
  const Temoin({super.key});
  @override
  State<Temoin> createState() => _TemoinState();
}
class _TemoinState extends State<Temoin> {
  var _n = 0;
  @override
  void initState() {
    super.initState();
    mark('initState');
    WidgetsBinding.instance.addPostFrameCallback((_) => ready());
    Timer.periodic(const Duration(milliseconds: 30), (_) => setState(() => _n++));
  }
  @override
  Widget build(BuildContext context) => ColoredBox(color: Color(0xff307e00 + _n % 200));
}
