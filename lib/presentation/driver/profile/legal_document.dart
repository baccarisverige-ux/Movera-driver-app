import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/material.dart';

/// Which legal document a page shows.
enum LegalKind { terms, privacy }

/// Contract v0.18.5 `legal` (owner G1-B2): the terms of use or the privacy
/// policy of the driver's country, as the admin published them (or
/// Movera's drafts), in the app's language. Opened from the sign-in screen
/// and from the menu, as two separate pages. The demo build (no server)
/// keeps its built-in short text.
class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({super.key, required this.kind, this.legal});

  final LegalKind kind;

  /// Null: [DriverLegal.instance].
  final DriverLegal? legal;

  static LegalDocumentScreen get privacy =>
      const LegalDocumentScreen(kind: LegalKind.privacy);

  static LegalDocumentScreen get terms =>
      const LegalDocumentScreen(kind: LegalKind.terms);

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  DriverLegal get _legal => widget.legal ?? DriverLegal.instance;

  @override
  void initState() {
    super.initState();
    // The latest version each time the page opens (no token needed).
    if (_legal.live) _legal.refresh();
  }

  String _fallbackTitle() => widget.kind == LegalKind.terms
      ? tr.termsOfService
      : tr.privacyPolicyTitle;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _legal,
      builder: (context, _) {
        final language = DriverAppTexts.language;
        final texts = _legal.current;
        final doc = texts == null
            ? null
            : widget.kind == LegalKind.terms
            ? texts.terms
            : texts.privacy;
        final title = doc?.titleIn(language) ?? _fallbackTitle();
        return MoveraPage(
          title: title,
          onBack: () => popOwned(context),
          body: _body(doc, language),
        );
      },
    );
  }

  Widget _body(LegalDocument? doc, String language) {
    if (doc != null) {
      return _text(
        doc.paragraphsIn(language),
        key: ValueKey('legal-${widget.kind.name}'),
      );
    }
    if (!_legal.live) {
      // The demo build has no server: its built-in short text.
      return _text([
        widget.kind == LegalKind.terms
            ? tr.legalTermsBody
            : tr.legalPrivacyBody,
      ]);
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: moveraSpaced([
        if (_legal.failed) ...[
          MoveraNotice(
            tr.legalCouldNotLoad,
            textKey: const ValueKey('legal-failed'),
          ),
          MoveraButtons([
            MoveraButton.white(label: tr.retry, onTap: _legal.refresh),
          ]),
        ] else
          const MoveraLoadingLine(),
      ]),
    );
  }

  /// The document in one white band, and under the terms who made the area
  /// outlines of preferred areas (v0.18.172,
  /// `contract.json#preferredAreas.attribution`: SCB CC0, IGN Licence
  /// Ouverte 2.0) in a second one.
  Widget _text(List<String> paragraphs, {Key? key}) {
    Widget band(List<Widget> words) => MoveraBand(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15.64, 13, 15.64, 13.6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: words,
          ),
        ),
      ],
    );
    return ListView(
      key: key,
      padding: EdgeInsets.only(
        top: 22.8,
        bottom: 28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        band([
          for (final (i, paragraph) in paragraphs.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10.8),
              child: Text(
                paragraph,
                style: bandSentenceOf(
                  context,
                ).copyWith(color: MoveraTokens.of(context).textSoft),
              ),
            ),
        ]),
        if (widget.kind == LegalKind.terms) ...[
          const SizedBox(height: 15.3),
          band([
            Semantics(
              header: true,
              child: Text(
                tr.legalMapDataSources,
                key: const ValueKey('legal-map-data-sources'),
                style: MoveraPageText.heading.copyWith(
                  color: MoveraTokens.of(context).text,
                  fontSize: 16,
                  height: 22 / 16,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr.legalMapDataSourcesBody,
              style: bandSentenceOf(
                context,
              ).copyWith(color: MoveraTokens.of(context).textSoft),
            ),
          ]),
        ],
      ],
    );
  }
}
