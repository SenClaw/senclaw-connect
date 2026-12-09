import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import '../screens/link_view_screen.dart';
import '../services/language_service.dart';
import '../theme/tokens.dart';
import 'widget_card.dart';

/// Markdown for agent replies and every other daemon text, on `gpt_markdown`
/// as the desktop app renders it: headings, lists (numbered, nested, task),
/// tables, block quotes, links, rules, inline and fenced code, math.
///
/// Fenced blocks tagged `widget` / `chart` / `weather` / `clock` whose body is
/// valid JSON render as an inline [WidgetCard] instead of a code block — the
/// channel-side fallback of the `chat:widget` feature, so widgets work purely
/// from the LLM's text. While a reply is still streaming the fence is open and
/// its JSON incomplete, so it shows as code until it closes.
class MarkdownText extends StatelessWidget {
  final String text;

  /// Body text color. When null, resolves to the theme's primary text color so
  /// the renderer adapts to light/dark automatically.
  final Color? color;
  final double fontSize;

  /// Italic body, for reasoning.
  final bool italic;

  const MarkdownText(
    this.text, {
    super.key,
    this.color,
    this.fontSize = 14,
    this.italic = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.textPrimary;
    // Task lists draw as Checkboxes, which need a Material directly above;
    // a transparent one keeps the bubble's own background.
    final c = context.colors;
    TextStyle h(double scale, FontWeight w) => TextStyle(
        fontFamily: AppTokens.fontSans,
        color: color,
        fontSize: fontSize * scale,
        fontWeight: w,
        height: 1.35);
    return Material(
      type: MaterialType.transparency,
      // Headings sized to the bubble's text, not the package's page-sized
      // defaults; links, rules and inline code in the app's own colors.
      child: GptMarkdownTheme(
        gptThemeData: GptMarkdownThemeData(
          brightness: Theme.of(context).brightness,
          h1: h(1.35, FontWeight.w700),
          h2: h(1.2, FontWeight.w700),
          h3: h(1.1, FontWeight.w600),
          h4: h(1, FontWeight.w600),
          h5: h(1, FontWeight.w600),
          h6: h(0.95, FontWeight.w600),
          linkColor: c.accent,
          linkHoverColor: c.accent,
          hrLineColor: c.border,
          highlightColor: c.surfaceAlt,
        ),
        child: _markdown(context, color),
      ),
    );
  }

  Widget _markdown(BuildContext context, Color color) {
    return GptMarkdown(
      text,
      style: TextStyle(
        fontFamily: AppTokens.fontSans,
        color: color,
        fontSize: fontSize,
        height: 1.5,
        fontStyle: italic ? FontStyle.italic : null,
      ),
      onLinkTap: (url, _) => openMarkdownLink(context, url),
      codeBuilder: (ctx, lang, code, closed) {
        if (closed) {
          final spec = WidgetCard.tryParseFence(lang, code);
          if (spec != null) return WidgetCard(spec: spec);
        }
        return MarkdownCodeBlock(lang: lang, code: code, fontSize: fontSize);
      },
    );
  }
}

/// Open a link from a reply in the in-app viewer. Only web links open; any
/// other scheme (a file path, an app deep link) is copied instead, since the
/// phone has nothing that could honor it.
void openMarkdownLink(BuildContext context, String url) {
  final raw = url.trim();
  var uri = Uri.tryParse(raw);
  if (uri != null && !uri.hasScheme && raw.startsWith('www.')) {
    uri = Uri.tryParse('https://$raw');
  }
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LinkViewScreen(url: uri.toString())));
    return;
  }
  Clipboard.setData(ClipboardData(text: raw));
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(tr('Đã chép liên kết', 'Link copied'))));
}

/// A fenced code block: the language and a copy button on a header line, the
/// code below in mono. Long lines scroll sideways instead of overflowing the
/// bubble.
class MarkdownCodeBlock extends StatelessWidget {
  const MarkdownCodeBlock(
      {super.key, required this.lang, required this.code, this.fontSize = 14});
  final String lang;
  final String code;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 32,
            padding: const EdgeInsets.only(left: 10),
            decoration:
                BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
            child: Row(children: [
              Expanded(
                child: Text(lang.trim(),
                    style: TextStyle(
                        fontFamily: AppTokens.fontMono,
                        fontSize: 11.5,
                        color: c.textMuted)),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: c.textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(44, 32),
                  textStyle: const TextStyle(
                      fontFamily: AppTokens.fontSans, fontSize: 11.5),
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: code));
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
                      content: Text(tr('Đã chép code', 'Code copied'))));
                },
                icon: const Icon(Icons.copy, size: 13),
                label: Text(tr('Chép', 'Copy')),
              ),
            ]),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(10),
            child: SelectableText(
              code,
              style: TextStyle(
                color: c.textPrimary,
                fontFamily: AppTokens.fontMono,
                fontSize: fontSize - 2.5,
                height: 1.5,
                fontFeatures: AppTokens.monoFeatures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
