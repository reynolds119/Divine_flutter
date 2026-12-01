import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/auth_service.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../core/utils.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/top_header.dart';

enum _View { form, wire, result }

class GiveScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const GiveScreen({super.key, this.onBack});

  @override
  State<GiveScreen> createState() => _GiveScreenState();
}

class _GiveScreenState extends State<GiveScreen> with WidgetsBindingObserver {
  final _amount = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _transferRef = TextEditingController();

  _View _view = _View.form;
  String _method = 'paystack'; // 'paystack' | 'bank_transfer'
  List<BankAccountOption> _accounts = [];
  String? _accountId;
  String _availability = '';
  bool _accountsLoaded = false;
  bool _submitting = false;

  // result card
  String _resultTitle = '';
  String _resultMessage = '';
  bool _canRetry = false;

  // wire instructions
  String _wireAmountText = '';
  String _wireReference = '';
  List<(String, String)> _wireDetails = [];
  String _wireReportMessage = '';
  bool _wireReported = false;
  bool _reporting = false;

  /// Reference of a Paystack checkout the member was sent to. Verified when they come back to the app.
  String? _activeReference;

  static const _quick = [20, 50, 100];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = SessionScope.of(context).profile;
      if (p?.email != null && _email.text.isEmpty) _email.text = p!.email!;
      _loadWireAccounts();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final c in [_amount, _name, _email, _transferRef]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Back from the Paystack checkout in the browser: confirm the payment automatically.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _activeReference != null &&
        _view == _View.result &&
        !_submitting) {
      _verifyPayment(_activeReference!);
    }
  }

  Future<void> _loadWireAccounts() async {
    try {
      final rows = await supabase
          .from('donation_bank_accounts')
          .select('id,currency')
          .eq('is_active', true)
          .order('currency');
      if (!mounted) return;
      setState(() {
        _accounts = [
          for (final r in rows)
            BankAccountOption(r['id'] as String, r['currency'] as String)
        ];
        _accountId = _accounts.isEmpty ? null : _accounts.first.id;
        _accountsLoaded = true;
        _availability = _accounts.isEmpty
            ? 'International bank instructions are not available yet.'
            : 'Transfers are reviewed manually before being confirmed.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _accountsLoaded = true;
        _availability =
            'International bank instructions are not available yet.';
      });
      toast(context, toAppError(e).message, ToastType.error);
    }
  }

  bool get _isWire => _method == 'bank_transfer';
  String get _currency => _isWire
      ? (_accounts.where((a) => a.id == _accountId).firstOrNull?.currency ??
          'USD')
      : 'GHS';

  String _fmtMoney(num amount, String currency) =>
      NumberFormat.simpleCurrency(name: currency).format(amount);

  void _showResult(String title, String message, {bool retry = false}) {
    setState(() {
      _view = _View.result;
      _resultTitle = title;
      _resultMessage = message;
      _canRetry = retry;
    });
  }

  Future<void> _verifyPayment(String reference) async {
    _activeReference = reference;
    _showResult('Checking your payment',
        'Please wait while we confirm it with Paystack.');
    try {
      final data =
          await invokeFunction('verify-donation', {'reference': reference});
      switch (data['status']) {
        case 'success':
          _activeReference = null;
          final minor = (data['amount_minor'] as num?) ?? 0;
          _showResult('Thank you for your gift',
              '${_fmtMoney(minor / 100, 'GHS')} has been confirmed.');
        case 'failed':
          _activeReference = null;
          _showResult('Payment not completed',
              'No completed payment was found. Please try checkout again.');
        default:
          _showResult('Payment is processing',
              'We have not confirmed this gift yet. Check again shortly.',
              retry: true);
      }
    } catch (e) {
      _showResult('Could not confirm payment',
          e.toString().replaceFirst('Exception: ', ''),
          retry: true);
    }
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    if (amount == null || amount < 1 || amount > 100000) {
      return toast(
          context, 'Enter an amount between 1 and 100,000.', ToastType.error);
    }
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      return toast(
          context, 'Enter the email for your payment.', ToastType.error);
    }
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      if (_isWire) {
        final account = _accounts.where((a) => a.id == _accountId).firstOrNull;
        if (account == null) {
          throw Exception('Choose an available transfer currency.');
        }
        final data = await invokeFunction('create-wire-transfer', {
          'account_id': account.id,
          'currency': account.currency,
          'amount': amount,
          'email': email,
          'donor_name': _name.text.trim(),
        });
        _showWireInstructions(data);
      } else {
        final data = await invokeFunction('initialize-donation', {
          'amount': amount,
          'email': email,
          'donor_name': _name.text.trim()
        });
        final url = Uri.parse(data['authorization_url'] as String);
        if (url.scheme != 'https' || url.host != 'checkout.paystack.com') {
          throw Exception('Paystack returned an invalid checkout link.');
        }
        _activeReference = data['reference'] as String?;
        final opened =
            await launchUrl(url, mode: LaunchMode.externalApplication);
        if (!opened) {
          throw Exception('Could not open the secure checkout page.');
        }
        _showResult('Complete your payment',
            'Finish paying on the Paystack page. When you return to the app we will confirm your gift automatically.',
            retry: true);
      }
    } catch (e) {
      if (mounted) {
        toast(context, e.toString().replaceFirst('Exception: ', ''),
            ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showWireInstructions(Map<String, dynamic> data) {
    final a = Map<String, dynamic>.from(data['bank_account'] as Map);
    final reference = data['reference'] as String;
    final rows = <(String, String?)>[
      ('Beneficiary', a['beneficiary_name'] as String?),
      ('Bank', a['bank_name'] as String?),
      ('Account number', a['account_number'] as String?),
      ('IBAN', a['iban'] as String?),
      ('SWIFT / BIC', a['swift_bic'] as String?),
      ('Routing number', a['routing_number'] as String?),
      ('Bank address', a['bank_address'] as String?),
      ('Instructions', a['payment_instructions'] as String?),
      ('Donation reference', reference),
    ];
    setState(() {
      _view = _View.wire;
      _wireReference = reference;
      _wireAmountText =
          'Send ${_fmtMoney(data['amount'] as num, data['currency'] as String)}. Use donation reference $reference in your transfer description.';
      _wireDetails = [
        for (final r in rows)
          if (r.$2 != null && r.$2!.isNotEmpty) (r.$1, r.$2!)
      ];
      _wireReportMessage = '';
      _wireReported = false;
      _transferRef.clear();
    });
  }

  Future<void> _reportTransfer() async {
    if (_transferRef.text.trim().isEmpty) {
      return toast(
          context, 'Enter your bank transfer reference.', ToastType.error);
    }
    setState(() => _reporting = true);
    try {
      final data = await invokeFunction('report-wire-transfer', {
        'reference': _wireReference,
        'email': _email.text.trim(),
        'transfer_reference': _transferRef.text.trim(),
      });
      if (mounted) {
        setState(() {
          _wireReportMessage = (data['message'] as String?) ??
              'Thank you. We will confirm your transfer once the funds arrive.';
          _wireReported = true;
        });
      }
    } catch (e) {
      if (mounted) {
        toast(context, e.toString().replaceFirst('Exception: ', ''),
            ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _reporting = false);
    }
  }

  void _reset() {
    setState(() {
      _view = _View.form;
      _activeReference = null;
      _amount.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      TopHeader(
          caption: 'Divine Passport', title: 'Give', onBack: widget.onBack),
      Expanded(
        child: PageBody(
            children: switch (_view) {
          _View.form => [_form(context)],
          _View.wire => [_wire(context)],
          _View.result => [_result(context)],
        }),
      ),
    ]);
  }

  Widget _methodTile(
      BuildContext context, String value, String title, String subtitle,
      {bool enabled = true}) {
    final c = context.dp;
    final selected = _method == value;
    return Opacity(
      opacity: enabled ? 1 : .5,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? () => setState(() => _method = value) : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: selected ? const Color(0xFFEAF3FF) : Colors.white,
            border: Border.all(
                color: selected ? DP.blue : c.border,
                width: selected ? 1.5 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? DP.blue : c.muted, size: 21),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 12.5, color: c.muted, height: 1.35)),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final c = context.dp;
    final amountValue = _amount.text.trim();
    return DPCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          height: 104,
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0875E8), Color(0xFF063E9D)],
            ),
          ),
          child: Stack(children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Support the Ministry',
                    style: TextStyle(
                        color: Colors.white,
                        fontFamily: DP.serif, fontSize: 16,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 5),
                SizedBox(
                  width: 185,
                  child: Text(
                    'Help share a word of hope through Divine Passport.',
                    style: TextStyle(
                        color: Colors.white, fontSize: 11.5, height: 1.35),
                  ),
                ),
              ],
            ),
            Positioned(
              right: 3,
              top: 0,
              bottom: 0,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(Icons.wb_sunny_rounded,
                      color: Colors.white.withValues(alpha: .13), size: 78),
                  const Icon(Icons.volunteer_activism_rounded,
                      color: Color(0xFFFFD978), size: 43),
                  const Positioned(
                    top: 2,
                    right: 12,
                    child: Icon(Icons.add, color: Colors.white, size: 34),
                  ),
                ],
              ),
            ),
          ]),
        ),
        const Text('How would you like to give?',
            style: TextStyle(
                color: DP.navy, fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 7),
        _methodTile(context, 'paystack', 'Paystack checkout · GHS',
            'Cards, mobile money, and Ghana banks.'),
        _methodTile(context, 'bank_transfer', 'International bank transfer',
            'Manual wire transfer in USD, GBP, or EUR.',
            enabled: _accounts.isNotEmpty),
        if (_accountsLoaded &&
            _availability.isNotEmpty &&
            (_isWire || _accounts.isEmpty))
          Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(_availability,
                  style: TextStyle(fontSize: 12.5, color: c.muted))),
        if (_isWire && _accounts.isNotEmpty) ...[
          const FieldLabel('Transfer currency'),
          DropdownButtonFormField<String>(
            initialValue: _accountId,
            items: [
              for (final a in _accounts)
                DropdownMenuItem(value: a.id, child: Text(a.currency))
            ],
            onChanged: (v) => setState(() => _accountId = v),
          ),
        ],
        if (!_isWire) ...[
          const Text('Choose an amount',
              style: TextStyle(
                  color: DP.navy, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 7),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final q in _quick)
              ChoiceChip(
                label: Text('GHS $q'),
                selected: amountValue == '$q',
                showCheckmark: false,
                onSelected: (_) => setState(() => _amount.text = '$q'),
                labelStyle: TextStyle(
                  color: amountValue == '$q' ? Colors.white : DP.navy,
                  fontWeight: FontWeight.w700,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                side: BorderSide(
                  color: amountValue == '$q' ? DP.blue : c.border,
                ),
                selectedColor: DP.blue,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
          ]),
        ],
        FieldLabel('Amount in $_currency'),
        TextField(
          controller: _amount,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: 'Other amount'),
        ),
        const FieldLabel('Name', hint: '(optional)'),
        TextField(
            controller: _name,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(counterText: '')),
        const FieldLabel('Email for your payment'),
        TextField(
            controller: _email,
            maxLength: 254,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(counterText: '')),
        const SizedBox(height: 16),
        DPButton(
            _isWire ? 'Show bank instructions' : 'Continue to secure checkout',
            icon: _isWire ? Icons.account_balance_outlined : Icons.lock_outline,
            style: BtnStyle.primary,
            busy: _submitting,
            busyLabel: _isWire
                ? 'Loading bank instructions…'
                : 'Opening secure checkout…',
            onPressed: _submit),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.inputBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                  _isWire ? Icons.account_balance_outlined : Icons.lock_outline,
                  color: DP.gold,
                  size: 19),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  _isWire
                      ? 'Transfers are reviewed manually. Your gift is recorded after funds arrive and are confirmed.'
                      : 'Secure checkout is hosted by Paystack. Your payment details are never entered in this app.',
                  style: TextStyle(
                      fontSize: 12,
                      color: c.muted,
                      height: 1.4,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _wire(BuildContext context) {
    final c = context.dp;
    return DPCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Tag('Bank transfer'),
        const SizedBox(height: 10),
        const Text('Transfer your gift',
            style: TextStyle(fontFamily: DP.serif, fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(_wireAmountText, style: const TextStyle(height: 1.4)),
        const SizedBox(height: 12),
        for (final (label, value) in _wireDetails)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      color: c.muted,
                      fontWeight: FontWeight.w600)),
              SelectableText(value,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
            ]),
          ),
        Text(
            'Use the transfer reference exactly as shown. Your gift is recorded only after we verify the funds arrived.',
            style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.4)),
        const FieldLabel('Your bank transfer reference'),
        TextField(
            controller: _transferRef,
            maxLength: 120,
            enabled: !_wireReported,
            decoration: const InputDecoration(counterText: '')),
        const SizedBox(height: 12),
        DPButton(_wireReported ? 'Transfer submitted' : 'I sent the transfer',
            busy: _reporting,
            onPressed: _wireReported ? null : _reportTransfer),
        if (_wireReportMessage.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_wireReportMessage,
                  style: const TextStyle(
                      color: DP.ok, fontWeight: FontWeight.w600))),
        const SizedBox(height: 10),
        DPButton('Make another gift', style: BtnStyle.ghost, onPressed: _reset),
      ]),
    );
  }

  Widget _result(BuildContext context) {
    final c = context.dp;
    final confirmed = _resultTitle == 'Thank you for your gift';
    final checking = _resultTitle == 'Checking your payment';
    final failed = _resultTitle == 'Payment not completed' ||
        _resultTitle == 'Could not confirm payment';
    final statusColor = confirmed
        ? DP.ok
        : failed
            ? DP.danger
            : DP.gold;
    return DPCard(
      padding: const EdgeInsets.all(22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: statusColor.withValues(alpha: .12),
            ),
            child: checking
                ? const Padding(
                    padding: EdgeInsets.all(17),
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: DP.gold),
                  )
                : Icon(
                    confirmed
                        ? Icons.check_rounded
                        : failed
                            ? Icons.error_outline_rounded
                            : Icons.schedule_rounded,
                    color: statusColor,
                    size: 29,
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Center(child: Tag(confirmed ? 'GIFT CONFIRMED' : 'PAYMENT UPDATE')),
        const SizedBox(height: 13),
        Center(
          child: Text(_resultTitle,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontFamily: DP.serif, fontSize: 21, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 8),
        Text(_resultMessage,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, height: 1.5)),
        const SizedBox(height: 20),
        if (_canRetry && _activeReference != null) ...[
          DPButton('Check payment status',
              onPressed: () => _verifyPayment(_activeReference!)),
          const SizedBox(height: 10),
        ],
        DPButton('Make another gift', style: BtnStyle.ghost, onPressed: _reset),
      ]),
    );
  }
}
