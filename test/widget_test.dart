import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finetech_app/core/widgets/gradient_button.dart';

void main() {
  testWidgets('Gradient button handles tap', (tester) async {
    bool pressed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GradientButton(
            onPressed: () {
              pressed = true;
            },
            child: const Text('Continue'),
          ),
        ),
      ),
    );

    expect(find.text('Continue'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(pressed, isTrue);
  });

  testWidgets('Gradient button can be disabled', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GradientButton(onPressed: null, child: Text('Continue')),
        ),
      ),
    );

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));

    expect(button.onPressed, isNull);
  });
}
