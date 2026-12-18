import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart';
import '../widgets/vinyl.dart';

class Splash extends StatelessWidget {
  const Splash({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VinylRecord(size: 96, spinning: true, seed: 'vynt'),
            SizedBox(height: 24),
            Wordmark(size: 30),
          ],
        ),
      ),
    );
  }
}
