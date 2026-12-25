import 'package:flutter_test/flutter_test.dart';
import 'package:rose_note/main.dart';
void main() { testWidgets('app boots', (tester) async { await tester.pumpWidget(const RoseNote()); expect(find.text('ROSE NOTE'), findsOneWidget); }); }
