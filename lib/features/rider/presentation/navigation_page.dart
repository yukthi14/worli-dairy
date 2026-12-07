import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/delivery_stop.dart';

Future<void> openStopInMaps(BuildContext context, DeliveryStop stop) async {
  final encodedLabel =
      Uri.encodeComponent('${stop.customerName} - ${stop.address}');
  final candidates = [
    Uri.parse(
      'geo:${stop.lat},${stop.lng}?q=${stop.lat},${stop.lng}($encodedLabel)',
    ),
    Uri.parse('google.navigation:q=${stop.lat},${stop.lng}&mode=d'),
    Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${stop.lat},${stop.lng}',
    ),
  ];

  for (final uri in candidates) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
  }

  try {
    final webUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${stop.lat},${stop.lng}',
    );
    if (await launchUrl(webUri, mode: LaunchMode.platformDefault)) {
      return;
    }
  } catch (_) {}

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open Maps app on this device.'),
        backgroundColor: AppColors.errorRed,
      ),
    );
  }
}

class NavigationPage extends StatelessWidget {
  const NavigationPage({super.key, required this.stop});
  final DeliveryStop stop;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Navigation')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.location_on_rounded,
                    color: AppColors.navyBlue),
                title: Text(
                  stop.address,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${stop.customerName} • GPS: ${stop.lat.toStringAsFixed(4)}, ${stop.lng.toStringAsFixed(4)}',
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => openStopInMaps(context, stop),
              icon: const Icon(Icons.directions_rounded),
              label: const Text('Open in Maps'),
            ),
          ],
        ),
      ),
    );
  }
}
