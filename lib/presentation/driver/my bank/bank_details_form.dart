import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/bank_account.dart';
import 'package:movera/core/payout/bank_details.dart';
import 'package:movera/presentation/driver/my%20bank/bank_details_page.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';

/// The one form for his bank (picture driver-bank-11, screen 2): the holder
/// and the IBAN, for Sweden and France alike. What he types is sent and is
/// never kept on the phone.
class BankDetailsForm extends StatefulWidget {
  const BankDetailsForm({super.key, required this.save});

  /// Saves; throws when the server refused. The key is the same while the
  /// answer of a save is unknown, so a second try is never a second change.
  final Future<void> Function(BankDetailsInput input, String key) save;

  @override
  State<BankDetailsForm> createState() => _BankDetailsFormState();
}

class _BankDetailsFormState extends State<BankDetailsForm> {
  final _holder = TextEditingController();
  final _iban = TextEditingController();
  bool _tried = false;
  bool _busy = false;

  /// Why the server refused; gone when he types again.
  String? _refused;
  String? _key;

  @override
  void dispose() {
    _holder.dispose();
    _iban.dispose();
    super.dispose();
  }

  /// Only that there is a name: whose it must be is the server's answer.
  String? get _holderProblem =>
      _holder.text.trim().isEmpty ? tr.bankAddHolderName : null;

  String? get _ibanProblem =>
      BankAccountRules.validIban(_iban.text) ? null : tr.bankCheckIban;

  Future<void> _save() async {
    if (_busy || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => _tried = true);
    if (_holderProblem != null || _ibanProblem != null) return;
    setState(() {
      _busy = true;
      _refused = null;
    });
    try {
      await widget.save(
        BankDetailsInput(holder: _holder.text, iban: _iban.text),
        _key ??= ApiClient.randomKey(),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      popOwned(context);
    } catch (error) {
      if (_answered(error)) _key = null;
      if (!mounted) return;
      setState(() {
        _busy = false;
        _refused = bankDetailsErrorText(error);
      });
    }
  }

  /// The server itself answered. A gateway's 502 or 504 says nothing about
  /// whether the save was stored.
  static bool _answered(Object error) =>
      error is ApiError &&
      error.statusCode != null &&
      error.statusCode != 502 &&
      error.statusCode != 504;

  /// Another text: another save, and the old refusal is not about it.
  void _changed(String _) => setState(() {
    _refused = null;
    _key = null;
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: MoveraPage(
      title: tr.bankAccount,
      white: true,
      flat: true,
      onBack: () => maybePopOwned(context),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          BankDetailsPage.side,
          26,
          BankDetailsPage.side,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              'holder',
              tr.bankHolder,
              _holder,
              problem: _holderProblem,
              capitals: TextCapitalization.words,
              action: TextInputAction.next,
            ),
            _field(
              'iban',
              'IBAN',
              _iban,
              problem: _ibanProblem,
              capitals: TextCapitalization.characters,
              formatters: const [IbanGroups()],
              // At large text the whole number is seen, on more lines.
              lines: null,
              action: TextInputAction.done,
            ),
            const SizedBox(height: 24),
            if (_refused case final refused?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Semantics(
                  liveRegion: true,
                  child: KeepWordsText(
                    refused,
                    textKey: const ValueKey<String>('bank-note'),
                    style: MoveraPageText.style(
                      14.5,
                      line: 21,
                      color: MoveraPageColors.red,
                    ),
                  ),
                ),
              ),
            KeepAboveKeyboard(
              child: MoveraButton(
                key: const ValueKey<String>('bank-save'),
                label: tr.acctSaveDetails,
                busy: _busy,
                height: 54,
                onTap: _save,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// The label over the words and a thin line under them. The keyboard
  /// neither learns nor suggests them.
  Widget _field(
    String name,
    String label,
    TextEditingController controller, {
    required String? problem,
    required TextCapitalization capitals,
    required TextInputAction action,
    List<TextInputFormatter>? formatters,
    int? lines = 1,
  }) {
    UnderlineInputBorder line(Color color, [double width = 1]) =>
        UnderlineInputBorder(
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      key: ValueKey<String>('bank-field-$name'),
      controller: controller,
      enabled: !_busy,
      onChanged: _changed,
      onSubmitted: action == TextInputAction.done ? (_) => _save() : null,
      keyboardType: TextInputType.text,
      minLines: 1,
      maxLines: lines,
      textCapitalization: capitals,
      textInputAction: action,
      inputFormatters: formatters,
      autocorrect: false,
      enableSuggestions: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      cursorColor: MoveraPageColors.blue,
      style: MoveraPageText.style(18.3, line: 28),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        // The label is drawn at 75 % of its size.
        floatingLabelStyle: MoveraPageText.style(
          13.7 / .75,
          line: 18 / .75,
          color: BankDetailsPage.grey,
        ),
        errorText: _tried ? problem : null,
        errorMaxLines: 4,
        errorStyle: MoveraPageText.style(13, color: MoveraPageColors.red),
        contentPadding: const EdgeInsets.only(top: 15, bottom: 13),
        filled: false,
        border: line(MoveraPageColors.thinLine),
        enabledBorder: line(MoveraPageColors.thinLine),
        disabledBorder: line(MoveraPageColors.thinLine),
        focusedBorder: line(MoveraPageColors.blue, 1.5),
        errorBorder: line(MoveraPageColors.red),
        focusedErrorBorder: line(MoveraPageColors.red, 1.5),
      ),
    );
  }
}

/// "SE45 5000 0000 …": capitals in groups of four, as on a bank statement;
/// the cursor stays behind the sign it was behind.
class IbanGroups extends TextInputFormatter {
  const IbanGroups();

  static String _group(String signs) => [
    for (var i = 0; i < signs.length; i += 4)
      signs.substring(i, i + 4 > signs.length ? signs.length : i + 4),
  ].join(' ');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    final at = newValue.selection.end.clamp(0, text.length);
    final before = BankAccountRules.compact(text.substring(0, at)).length;
    final grouped = _group(BankAccountRules.compact(text));
    var cursor = before == 0 ? 0 : before + (before - 1) ~/ 4;
    if (cursor > grouped.length) cursor = grouped.length;
    return TextEditingValue(
      text: grouped,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}
