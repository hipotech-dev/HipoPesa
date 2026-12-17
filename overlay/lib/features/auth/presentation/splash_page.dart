import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/brand_logo.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandLogo(size: 52),
              SizedBox(height: 28),
              SizedBox(width: 120, child: LinearProgressIndicator()),
            ],
          ),
        ),
      );
}
