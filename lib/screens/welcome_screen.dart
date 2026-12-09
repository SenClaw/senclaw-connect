import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main_shell.dart';
import 'pairing_screen.dart';
import '../services/pairing_link.dart';
import '../widgets/ui/sc_widgets.dart';
import '../services/language_service.dart';
import '../services/config_service.dart';
import '../theme/tokens.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(color: c.bg),
        child: ListenableBuilder(
          listenable: LanguageService(),
          builder: (context, _) {
            // Scrolls when the screen is short (landscape, small phones);
            // otherwise fills it so the Spacers center the content.
            return SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          // Language Selector at top right
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.settings,
                                    color: c.textSecondary,
                                  ),
                                  onPressed: () => _showSettingsDialog(context),
                                ),
                                Row(
                                  children: [
                                    _buildLanguageButton(context, 'vi', 'VN'),
                                    const SizedBox(width: 10),
                                    _buildLanguageButton(context, 'en', 'EN'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.asset(
                                    'assets/images/logo.png',
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  tr(
                                    'Kết nối với SenClaw',
                                    'Connect to SenClaw',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  tr(
                                    'Điều khiển agent trên máy tính của bạn từ điện thoại, ở bất cứ đâu.',
                                    'Drive the agents on your computer from your phone, from anywhere.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: c.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 32),
                                const _QrFrame(),
                                const SizedBox(height: 28),
                                _step(c, '1', [
                                  TextSpan(
                                    text: tr(
                                      'Trên desktop hoặc web, mở ',
                                      'On desktop or web, open ',
                                    ),
                                  ),
                                  TextSpan(
                                    text: tr(
                                      'Kênh → Ứng dụng di động',
                                      'Channels → Mobile app',
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ]),
                                const SizedBox(height: 14),
                                _step(c, '2', [
                                  TextSpan(
                                    text: tr(
                                      'Quét mã QR hiện ra. Mã cũ ',
                                      'Scan the QR it shows. Old ',
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'semaclaw://',
                                    style: scMono(size: 12),
                                  ),
                                  TextSpan(
                                    text: tr(
                                      ' vẫn dùng được.',
                                      ' codes still work.',
                                    ),
                                  ),
                                ]),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: FilledButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const PairingScreen(),
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  textStyle: const TextStyle(fontFamily: AppTokens.fontSans,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.qr_code_scanner,
                                  size: 20,
                                ),
                                label: Text(tr('Quét mã QR', 'Scan QR code')),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 24),
                            child: _PasteLinkButton(),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.lock_outline,
                                size: 14,
                                color: c.textMuted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                tr(
                                  'Mã hoá đầu-cuối qua relay hub',
                                  'End-to-end encrypted over the relay hub',
                                ),
                                style: TextStyle(
                                  color: c.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FutureBuilder<String?>(
                            future: ConfigService().hubUrl,
                            builder: (context, snapshot) {
                              final hub = (snapshot.data ?? '').trim();
                              final displayHub = hub.isEmpty
                                  ? 'https://senclaw-hub.bacnd.com'
                                  : hub;
                              return TextButton.icon(
                                onPressed: () => _showSettingsDialog(context),
                                icon: Icon(
                                  Icons.link,
                                  color: c.textSecondary,
                                  size: 18,
                                ),
                                label: Text(
                                  'Hub URL: $displayHub',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _step(AppColors c, String n, List<InlineSpan> text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.accent.withValues(alpha: 0.16),
          shape: BoxShape.circle,
        ),
        child: Text(
          n,
          style: TextStyle(
            color: c.accent,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text.rich(
          TextSpan(children: text),
          style: TextStyle(color: c.textPrimary, fontSize: 14, height: 1.45),
        ),
      ),
    ],
  );

  Widget _buildLanguageButton(BuildContext context, String code, String label) {
    final c = context.colors;
    final isSelected = LanguageService().currentLocale.languageCode == code;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => LanguageService().setLanguage(code),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? c.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? c.accent : c.border, width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? c.accent : c.textMuted,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Future<void> _showSettingsDialog(BuildContext context) async {
    final config = ConfigService();
    String? currentHub = await config.hubUrl;
    final controller = TextEditingController(
      text: currentHub ?? 'https://senclaw-hub.bacnd.com',
    );

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        final c = context.colors;
        return AlertDialog(
          backgroundColor: c.surface,
          title: Text(
            t('settings_hub_title'),
            style: TextStyle(color: c.textPrimary),
          ),
          content: TextField(
            controller: controller,
            style: TextStyle(color: c.textPrimary),
            decoration: InputDecoration(
              labelText: 'Hub URL',
              labelStyle: TextStyle(color: c.textMuted),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: c.border),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: c.accent),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('cancel'), style: TextStyle(color: c.textMuted)),
            ),
            TextButton(
              onPressed: () async {
                await config.setHubUrl(controller.text.trim());
                await config.setRelayUrl(
                  '',
                ); // Force recalculation/re-verification
                if (context.mounted) Navigator.pop(context);
              },
              child: Text(t('save'), style: TextStyle(color: c.accent)),
            ),
          ],
        );
      },
    );
  }
}

/// The 250×250 viewfinder from the design: accent corners, a QR glyph and a
/// scan line. Decorative; the camera opens on "Quét mã QR".
class _QrFrame extends StatelessWidget {
  const _QrFrame();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Container(
        width: 250,
        height: 250,
        decoration: BoxDecoration(
          color: c.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
        ),
        child: CustomPaint(
          painter: _CornersPainter(c.accent),
          child: Stack(alignment: Alignment.center, children: [
            Icon(Icons.qr_code_2,
                size: 88, color: c.accent.withValues(alpha: 0.55)),
            Positioned(
              left: 24,
              right: 24,
              top: 250 * 0.58,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _CornersPainter extends CustomPainter {
  _CornersPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const len = 34.0, r = 20.0, w = 3.0, h = w / 2;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    // Top-left corner: down the left edge, round the corner, along the top.
    final corner = Path()
      ..moveTo(h, len)
      ..lineTo(h, r)
      ..arcToPoint(const Offset(r, h), radius: const Radius.circular(r - h))
      ..lineTo(len, h);
    // The other three are the same stroke mirrored.
    for (final (sx, sy) in const [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
      canvas.save();
      canvas.translate(sx < 0 ? size.width : 0, sy < 0 ? size.height : 0);
      canvas.scale(sx, sy);
      canvas.drawPath(corner, p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CornersPainter old) => old.color != color;
}

/// "Dán liên kết kết nối": pairs from a `senclaw://connect` link on the
/// clipboard, through the same verify step as the scanner.
class _PasteLinkButton extends StatefulWidget {
  const _PasteLinkButton();

  @override
  State<_PasteLinkButton> createState() => _PasteLinkButtonState();
}

class _PasteLinkButtonState extends State<_PasteLinkButton> {
  bool _busy = false;

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Bộ nhớ tạm đang trống — sao chép liên kết trước',
              'The clipboard is empty — copy the link first'))));
      return;
    }
    setState(() => _busy = true);
    final error = await verifyAndSavePairing(text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShell()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.textPrimary,
          side: BorderSide(color: c.textPrimary.withValues(alpha: 0.14)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontFamily: AppTokens.fontSans, fontSize: 15, fontWeight: FontWeight.w600),
        ),
        onPressed: _busy ? null : _paste,
        child: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Text(tr('Dán liên kết kết nối', 'Paste connect link')),
      ),
    );
  }
}
