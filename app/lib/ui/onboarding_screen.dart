import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/enroll_input.dart';
import '../core/enroll_links.dart';
import '../core/link_offer.dart';
import '../core/locale_controller.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'common.dart';
import 'feedback.dart' show openFeedback;
import 'motion.dart';
import 'network_setup.dart';
import 'qr_scan.dart';

/// First start (T3): language → how to connect (a relay's server address
/// and connection key, an own server or only a private network) → that
/// step. Once something is set up the shell shows the app with the
/// introduction tour over it (ui/tour.dart), so the "done" step is seen only
/// with [startAtCode], which opens the screen on the key step (re-enrolling
/// a revoked device).
///
/// A nearspan://enroll link the system opened the app with ([link], or one
/// that arrives while this screen is open, AppState.links) fills the key
/// step: the server, the key and the link's ingress addresses. It sends
/// nothing: the person presses Connect.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.state,
    required this.locale,
    this.startAtCode = false,
    this.link,
  });
  final AppState state;
  final LocaleController locale;
  final bool startAtCode;
  final EnrollInput? link;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  // 1 language, 2 the choice, 3 the chosen way, 4 done.
  late int _step = widget.startAtCode ? 3 : 1;

  /// The marks at the top count the steps this start really has: three on
  /// the first start, the code and "done" when re-enrolling.
  int get _marks => widget.startAtCode ? 2 : 3;
  int get _mark => widget.startAtCode ? _step - 2 : _step;
  String _way = 'code';
  final _code = TextEditingController();
  final _link = TextEditingController();
  final _server = TextEditingController();
  String? _error;

  /// What the fields held before the last change: a change that adds more
  /// than one character at once is a paste.
  String _codeBefore = '';
  String _serverBefore = '';
  bool _serverMissing = false;
  bool _codeMissing = false;

  /// The ingress addresses of a pasted link, and the server they lead to
  /// (as [serverHost] shows it): they go with the request only while the
  /// server field still names that server.
  List<String> _via = const [];
  String _viaServer = '';

  /// Phones: smaller margins and titles, so the text keeps its width.
  bool get _narrow => layoutWidth(context) < 480;
  TextStyle get _title => TextStyle(fontSize: _narrow ? 23 : 28, fontWeight: FontWeight.w700);

  @override
  void initState() {
    super.initState();
    widget.state.links.addTarget(this);
    widget.state.addListener(_linkArrived);
    final link = widget.link ?? _takeLink();
    if (link != null) _fillFromLink(link);
  }

  /// A link waiting for this screen: the latest connect step on screen takes
  /// it, on a device that is not enrolled (the shell explains it otherwise).
  EnrollInput? _takeLink() {
    final links = widget.state.links;
    if (links.pending == null || !links.isTarget(this)) return null;
    if (linkAction(widget.state.status, widget.state.enrollment) != LinkAction.fill) return null;
    return links.take();
  }

  bool _wasBusy = false;
  bool _wasDown = false;

  void _linkArrived() {
    final link = _takeLink();
    if (link != null && mounted) setState(() => _fillFromLink(link));
    // Opened as a page of its own (connect to another relay, a link), this
    // screen is outside the app's rebuilds: the Connect button and the
    // core-not-running notice follow the state from here.
    final busy = widget.state.busy;
    final down = widget.state.error == 'core-not-running';
    if ((busy != _wasBusy || down != _wasDown) && mounted) {
      setState(() {
        _wasBusy = busy;
        _wasDown = down;
      });
    }
  }

  /// The key step with the link's server, key and ingress addresses.
  void _fillFromLink(EnrollInput link) {
    _way = 'code';
    _step = 3;
    _error = null;
    _serverMissing = _codeMissing = false;
    _setField(_server, serverHost(link.server));
    _setField(_code, link.code);
    _serverBefore = _server.text;
    _codeBefore = _code.text;
    _keepVia(link);
  }

  @override
  void dispose() {
    widget.state.removeListener(_linkArrived);
    widget.state.links.removeTarget(this);
    _code.dispose();
    _link.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _enroll() async {
    final l = AppLocalizations.of(context);
    final key = parseEnrollInput(_code.text);
    // A key typed with its server ("KEY@host") into the key field.
    if (carriesBoth(key) && _server.text.trim().isEmpty) {
      _setField(_server, serverHost(key.server));
      _serverBefore = _server.text;
      _keepVia(key);
    }
    // Checked by the core's own rule: an address it would refuse is said
    // here, without asking it.
    final typed = _server.text.trim();
    final server = normalizeServer(typed);
    setState(() {
      _serverMissing = typed.isEmpty;
      _codeMissing = key.code.isEmpty;
      _error = typed.isNotEmpty && server == null ? l.errInvalidServer : null;
    });
    if (server == null || key.code.isEmpty) return;
    final via = serverHost(server) == _viaServer ? _via : const <String>[];
    final ok = await widget.state.enroll(key.code, server: server, via: via);
    if (!mounted) return;
    setState(() {
      // Name the server the person typed: a key works only on the relay
      // that issued it.
      _error = ok
          ? null
          : switch (widget.state.errorCode) {
              'invalid_code' => l.errKeyNotOnServer(serverHost(server)),
              'panel_unavailable' => l.errServerUnreachable(serverHost(server)),
              final code => errorText(l, code, widget.state.error),
            };
      if (ok) _step = 4;
    });
  }

  void _codeChanged(String text) {
    final pasted = text.length - _codeBefore.length > 1;
    _codeBefore = text;
    setState(() => _codeMissing = false);
    if (pasted) _pasted(text);
  }

  void _serverChanged(String text) {
    final pasted = text.length - _serverBefore.length > 1;
    _serverBefore = text;
    setState(() => _serverMissing = false);
    if (pasted) _pasted(text);
  }

  /// A pasted link or "KEY@server" fills both fields, whichever it went
  /// into, and keeps the link's ingress addresses.
  void _pasted(String text) {
    final input = parseEnrollInput(text);
    if (!carriesBoth(input)) return;
    setState(() {
      _serverMissing = _codeMissing = false;
      _setField(_server, serverHost(input.server));
      _setField(_code, input.code);
      _serverBefore = _server.text;
      _codeBefore = _code.text;
      _keepVia(input);
    });
  }

  void _keepVia(EnrollInput input) {
    _via = input.via;
    _viaServer = serverHost(input.server);
  }

  static void _setField(TextEditingController field, String text) =>
      field.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));

  /// A relay's QR code fills both fields, as a pasted link does.
  void _scannedKey(String text) {
    final input = parseEnrollInput(text);
    if (!carriesBoth(input)) {
      setState(() => _error = AppLocalizations.of(context).scanNotALink);
      return;
    }
    _error = null;
    _pasted(text);
  }

  /// A server's QR code (a link or a subscription) fills the field; the
  /// person sees it and presses Add. A relay's link opens the key step with
  /// it instead: it is never fetched as a subscription.
  void _scannedServer(String text) {
    final enroll = enrollOffer(text);
    setState(() {
      if (enroll != null) {
        _fillFromLink(enroll);
        return;
      }
      _error = null;
      _setField(_link, text);
    });
  }

  Future<void> _addServer() async {
    final l = AppLocalizations.of(context);
    // A relay's link with its key pasted here would go out in a GET as a
    // subscription: it belongs on the key step.
    final enroll = enrollOffer(_link.text);
    if (enroll != null) {
      setState(() => _fillFromLink(enroll));
      return;
    }
    final added = await widget.state.addRoutes(_link.text);
    if (!mounted) return;
    setState(() {
      if (added == null) {
        _error = errorText(l, widget.state.errorCode, widget.state.error);
      } else if (added == 0) {
        _error = l.serverNothingFound;
      } else {
        _error = null;
        _step = 4;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(_narrow ? 10 : 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            padding: EdgeInsets.all(_narrow ? 20 : 40),
            decoration: BoxDecoration(
              color: Pa.card,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Pa.line),
              boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 80, offset: Offset(0, 30))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const BrandMark(size: 40),
                    const SizedBox(width: 12),
                    const Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Wordmark(size: 18),
                      ),
                    ),
                    const Spacer(),
                    for (var i = 1; i <= _marks; i++)
                      AnimatedContainer(
                        duration: Pa.motion,
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsetsDirectional.only(start: 6),
                        width: i == _mark ? 28 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i <= _mark ? Pa.accent : Pa.trackOff,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 28),
                if (widget.state.error == 'core-not-running') ...[
          CoreUnavailable(onReport: () => openFeedback(context, widget.state, screen: 'onboarding')),
          const SizedBox(height: 20),
        ],
                // A step fades in over the one before it, and the card takes
                // its height smoothly.
                StepSwitcher(
                  child: Column(
                    key: ValueKey(_step == 3 ? _way : '$_step'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: switch (_step) {
                      1 => _language(l),
                      2 => _choose(l),
                      3 => switch (_way) {
                        'server' => _serverStep(l),
                        'network' => _networkStep(l),
                        _ => _enrollStep(l),
                      },
                      _ => _done(l),
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _language(AppLocalizations l) => [
    Text(l.welcomeTitle, style: _title),
    const SizedBox(height: 6),
    Text(l.welcomeBody, style: TextStyle(color: Pa.text2)),
    const SizedBox(height: 20),
    GridView(
      // Three in a row; two when a large font leaves no room for three. A
      // tile is as tall as its text needs, whatever its width.
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: layoutWidth(context) < 300 ? 2 : 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 28 + 24 * textScaleOf(context),
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final code in LocaleController.supported)
          _LangTile(
            label: LocaleController.nativeNames[code]!,
            selected: (widget.locale.code ?? LocaleController.codeOf(Localizations.localeOf(context))) == code,
            onTap: () => widget.locale.set(code),
          ),
      ],
    ),
    const SizedBox(height: 20),
    FilledButton(onPressed: () => setState(() => _step = 2), child: Text(l.next)),
  ];

  List<Widget> _choose(AppLocalizations l) => [
    Text(l.chooseTitle, style: _title),
    const SizedBox(height: 6),
    Text(l.chooseBody, style: TextStyle(color: Pa.text2)),
    const SizedBox(height: 18),
    for (final (way, icon, title, body) in [
      ('code', Icons.qr_code_2_rounded, l.chooseRelay, l.chooseRelayBody),
      ('server', Icons.vpn_key_outlined, l.chooseServer, l.chooseServerBody),
      ('network', Icons.lan_outlined, l.chooseNetwork, l.chooseNetworkBody),
    ]) ...[
      Reveal(
        order: ['code', 'server', 'network'].indexOf(way),
        child: _WayTile(
          icon: icon,
          title: title,
          body: body,
          onTap: () => setState(() {
            _way = way;
            _error = null;
            _step = 3;
          }),
        ),
      ),
      const SizedBox(height: 10),
    ],
    const SizedBox(height: 6),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: OutlinedButton(onPressed: () => setState(() => _step = 1), child: Text(l.back)),
    ),
  ];

  Widget _backRow(AppLocalizations l, {required String action, required VoidCallback? onAction}) => Row(
    children: [
      OutlinedButton(
        onPressed: () => widget.startAtCode ? Navigator.of(context).maybePop() : setState(() => _step = 2),
        child: Text(l.back),
      ),
      const SizedBox(width: 10),
      Expanded(child: FilledButton(onPressed: onAction, child: Text(action))),
    ],
  );

  List<Widget> _serverStep(AppLocalizations l) => [
    Text(l.serverTitle, style: _title),
    const SizedBox(height: 6),
    Text(l.serverBody, style: TextStyle(color: Pa.text2)),
    const SizedBox(height: 18),
    TextField(
      controller: _link,
      autofocus: true,
      minLines: 3,
      maxLines: 8,
      style: const TextStyle(fontFamily: fontMono, fontFamilyFallback: fontMonoFallback, fontSize: 13),
      decoration: InputDecoration(labelText: l.serverField, alignLabelWithHint: true),
    ),
    if (canScanQr) ...[
      const SizedBox(height: 10),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ScanQrButton(enabled: !widget.state.busy, onScanned: _scannedServer),
      ),
    ],
    if (_error != null) ...[
      const SizedBox(height: 10),
      Text(_error!, style: TextStyle(color: Pa.critical, fontSize: 13)),
    ],
    const SizedBox(height: 20),
    _backRow(l, action: l.serverAdd, onAction: widget.state.busy ? null : _addServer),
  ];

  List<Widget> _networkStep(AppLocalizations l) => [
    Text(l.networkTitle, style: _title),
    const SizedBox(height: 6),
    Text(l.networkBody, style: TextStyle(color: Pa.text2)),
    const SizedBox(height: 18),
    NetworkSetup(state: widget.state, allowNone: false, onJoined: () => setState(() => _step = 4)),
    const SizedBox(height: 16),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: OutlinedButton(onPressed: () => setState(() => _step = 2), child: Text(l.back)),
    ),
  ];

  List<Widget> _enrollStep(AppLocalizations l) => [
    Text(l.enrollTitle, style: _title),
    const SizedBox(height: 6),
    Text(l.enrollBody, style: TextStyle(color: Pa.text2)),
    const SizedBox(height: 20),
    // Both are required; a link or "KEY@server" pasted into either fills
    // both. Long enough for a link with all its ingress addresses.
    TextField(
      key: const Key('enroll-server'),
      controller: _server,
      autofocus: true,
      keyboardType: TextInputType.url,
      autocorrect: false,
      maxLength: 2000,
      decoration: InputDecoration(
        labelText: l.enrollServerLabel,
        hintText: 'relay.example.com',
        counterText: '',
        errorText: _serverMissing ? l.enrollServerRequired : null,
      ),
      onChanged: _serverChanged,
      onSubmitted: (_) => widget.state.busy ? null : _enroll(),
    ),
    const SizedBox(height: 14),
    TextField(
      key: const Key('enroll-key'),
      controller: _code,
      textAlign: TextAlign.center,
      textCapitalization: TextCapitalization.characters,
      autocorrect: false,
      maxLength: 2000,
      autofillHints: const [AutofillHints.oneTimeCode],
      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: 6),
      decoration: InputDecoration(
        labelText: l.enrollCodeLabel,
        hintText: 'XXXX-XXXX',
        counterText: '',
        errorText: _codeMissing ? l.enrollKeyRequired : null,
      ),
      onChanged: _codeChanged,
      onSubmitted: (_) => widget.state.busy ? null : _enroll(),
    ),
    if (canScanQr) ...[
      const SizedBox(height: 10),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ScanQrButton(enabled: !widget.state.busy, onScanned: _scannedKey),
      ),
    ],
    if (_error != null) ...[
      const SizedBox(height: 10),
      Text(_error!, style: TextStyle(color: Pa.critical, fontSize: 13)),
    ],
    const SizedBox(height: 20),
    Row(
      children: [
        OutlinedButton(
          onPressed: () => widget.startAtCode ? Navigator.of(context).maybePop() : setState(() => _step = 2),
          child: Text(l.back),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(onPressed: widget.state.busy ? null : _enroll, child: Text(l.enrollButton)),
        ),
      ],
    ),
  ];

  List<Widget> _done(AppLocalizations l) => [
    const Center(child: DrawnCheck()),
    const SizedBox(height: 14),
    Text(
      l.doneTitle,
      textAlign: TextAlign.center,
      style: _title,
    ),
    const SizedBox(height: 6),
    Text(
      l.doneBody,
      textAlign: TextAlign.center,
      style: TextStyle(color: Pa.text2),
    ),
    const SizedBox(height: 24),
    // Back to the app, nothing else: the VPN stays as it was (connecting is
    // one tap on the home screen, and toggling here could turn it off).
    FilledButton(
      onPressed: () async {
        if (await Navigator.of(context).maybePop()) return;
        // First run: the shell shows the app once the core reports enrolled.
        await widget.state.refresh();
      },
      child: Text(l.backToApp),
    ),
  ];
}

class _WayTile extends StatelessWidget {
  const _WayTile({required this.icon, required this.title, required this.body, required this.onTap});
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Pa.well,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: Pa.lineStrong),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: Pa.accentSurface, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: Pa.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(body, style: TextStyle(color: Pa.text2, fontSize: 13, height: 1.3)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Pa.muted),
          ],
        ),
      ),
    ),
  );
}

class _LangTile extends StatelessWidget {
  const _LangTile({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? Pa.accentSurface : Pa.well,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? Pa.accent : Pa.lineStrong),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ),
    ),
  );
}
