import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/delivery_stop.dart';

Future<void> openStopInMaps(BuildContext context, DeliveryStop stop) async {
  final encodedLabel = Uri.encodeComponent('${stop.customerName} - ${stop.address}');
  final candidates = [
    Uri.parse('google.navigation:q=${stop.lat},${stop.lng}&mode=d'),
    Uri.parse('geo:${stop.lat},${stop.lng}?q=${stop.lat},${stop.lng}($encodedLabel)'),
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

  // Browser fallback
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
        content: Text('Could not launch Google Maps or default Maps app.'),
        backgroundColor: AppColors.errorRed,
      ),
    );
  }
}

class RouteMapPreviewCard extends StatelessWidget {
  const RouteMapPreviewCard({
    super.key,
    required this.stop,
    this.height = 190,
    this.onTap,
  });

  final DeliveryStop stop;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap ?? () => openStopInMaps(context, stop),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _RoutePreviewPainter(),
                child: const SizedBox.expand(),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.lightBlueBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.my_location_rounded,
                          size: 14, color: AppColors.navyBlue),
                      const SizedBox(width: 6),
                      Text(
                        '${stop.neighborhood} • ${stop.lat.toStringAsFixed(4)}, ${stop.lng.toStringAsFixed(4)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.navyBlue,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.navyBlue.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        size: 26,
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.lightBlueBorder),
                      ),
                      child: Text(
                        stop.customerName,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navyBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 10,
                right: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.navyBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.directions_rounded,
                          size: 15, color: AppColors.white),
                      SizedBox(width: 5),
                      Text(
                        'Open Google Maps',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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
            const SizedBox(height: 12),
            Expanded(
              child: RouteMapPreviewCard(
                stop: stop,
                height: double.infinity,
                onTap: () => openStopInMaps(context, stop),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.timer_outlined,
                            color: AppColors.navyBlue),
                        const SizedBox(width: 8),
                        const Text(
                          '2 min (500 m)',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Stop #${stop.stopOrder}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => openStopInMaps(context, stop),
                      icon: const Icon(Icons.directions_rounded),
                      label: const Text('Open in Google Maps'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutePreviewPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFFE3ECF7);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // City blocks
    final blockPaint = Paint()..color = const Color(0xFFD5E2F2);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 4; col++) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            col * (size.width / 4) + 10,
            row * (size.height / 4) + 10,
            (size.width / 4) - 22,
            (size.height / 4) - 22,
          ),
          const Radius.circular(6),
        );
        canvas.drawRRect(rect, blockPaint);
      }
    }

    // Secondary streets
    final streetPaint = Paint()
      ..color = AppColors.white
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke;

    for (var i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), streetPaint);
      final x = size.width * (i / 4);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), streetPaint);
    }

    // Primary avenue
    final mainRoadPaint = Paint()
      ..color = AppColors.white
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final routePaint = Paint()
      ..color = AppColors.navyBlue
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(size.width * 0.16, size.height * 0.85)
      ..lineTo(size.width * 0.25, size.height * 0.62)
      ..lineTo(size.width * 0.50, size.height * 0.62)
      ..lineTo(size.width * 0.50, size.height * 0.50);

    canvas.drawPath(path, mainRoadPaint);
    canvas.drawPath(path, routePaint);

    // Rider origin dot
    canvas.drawCircle(
      Offset(size.width * 0.16, size.height * 0.85),
      7,
      Paint()..color = AppColors.successGreen,
    );
    canvas.drawCircle(
      Offset(size.width * 0.16, size.height * 0.85),
      3,
      Paint()..color = AppColors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
