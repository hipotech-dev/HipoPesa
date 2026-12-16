import 'package:material_ui/material_ui.dart';

/// Standard scrolling page with safe-area handling and a readable max width.
class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 20),
              for (final c in children) ...[c, const SizedBox(height: 16)],
            ],
          ),
        ),
      ),
    );
  }
}
