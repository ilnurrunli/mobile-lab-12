import 'package:flutter/material.dart';

/// A round network picture that falls back to an icon instead of the red
/// error box when the image cannot be loaded (offline, bad URL, ...).
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.url, this.radius = 24});

  final String url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = radius * 2;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.surfaceContainerHighest,
      child: ClipOval(
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) =>
              Icon(Icons.person, size: radius, color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
