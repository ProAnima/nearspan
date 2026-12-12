import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/proxy_input.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// Opens the proxy form: a new proxy, or [route] to change (a route whose
/// [ExtraRoute.proxy] the core sent). True when the core took it.
Future<bool> showProxyForm(BuildContext context, AppState state, {ExtraRoute? route}) async =>
    await showPaDialog<bool>(
      context: context,
      builder: (_) => ProxyFormDialog(state: state, route: route),
    ) ??
    false;

/// A plain proxy by its fields: type, address, port, login, password, name
/// and, for a new one, what it is used for. The fields go to the core as
/// they are (no link is put together here), so a password may hold any
/// characters. A stored password is never shown: the core does not send it,
/// and an empty field keeps it.
class ProxyFormDialog extends StatefulWidget {
  const ProxyFormDialog({super.key, required this.state, this.route});
  final AppState state;

  /// The proxy to change; null adds a new one.
  final ExtraRoute? route;

  @override
  State<ProxyFormDialog> createState() => _ProxyFormDialogState();
}

class _ProxyFormDialogState extends State<ProxyFormDialog> {
  late final _host = TextEditingController(text: widget.route?.proxy?.host ?? '');
  late final _port = TextEditingController(text: widget.route?.proxy == null ? '' : '${widget.route!.proxy!.port}');
  late final _login = TextEditingController(text: widget.route?.proxy?.username ?? '');
  final _password = TextEditingController();
  late final _name = TextEditingController(text: _ownName(widget.route));
  late String _type = widget.route?.proxy?.type ?? 'socks5';
  String _lastHost = '';
  bool _services = false;
  bool _show = false;
  String? _error;

  bool get _editing => widget.route != null;

  /// What the form held when it opened, to tell typed input from none.
  late final List<Object> _initial;

  List<Object> get _fields => [_type, _host.text, _port.text, _login.text, _password.text, _name.text, _services];

  bool _dirty() {
    final now = _fields;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _initial[i]) return true;
    }
    return false;
  }

  /// The name the user gave the route; a route named after its address has
  /// none (the core names it after the new address when that changes).
  static String _ownName(ExtraRoute? route) {
    final proxy = route?.proxy;
    if (route == null || proxy == null) return '';
    final byAddress = {'${proxy.host}:${proxy.port}', '[${proxy.host}]:${proxy.port}'};
    return byAddress.contains(route.label) ? '' : route.label;
  }

  @override
  void initState() {
    super.initState();
    _lastHost = _host.text;
    _initial = _fields;
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _login.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  /// A seller's line or a link pasted into the address fills the form. Only
  /// text that arrives at once is read that way, whether it makes the field
  /// longer or shorter (a line pasted over a longer one): an address typed
  /// letter by letter stays what it is.
  void _hostChanged(String text) {
    final pasted = insertedLength(_lastHost, text) >= 2;
    _lastHost = text;
    if (!pasted) return;
    final p = parseProxyLine(text);
    if (p == null) return;
    setState(() {
      _host.text = p.host;
      _lastHost = p.host;
      _port.text = '${p.port}';
      if (p.type != null) _type = p.type!;
      if (p.username.isNotEmpty || p.password.isNotEmpty) {
        _login.text = p.username;
        _password.text = p.password;
      }
      if (p.name.isNotEmpty && _name.text.trim().isEmpty) _name.text = p.name;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim()) ?? 0;
    final login = _login.text.trim();
    // The stored password goes only to the server it was given for: moved to
    // another type, address or port, the proxy needs it typed again (the
    // core refuses the edit otherwise).
    final stored = _editing ? widget.route!.proxy : null;
    final bare = host.startsWith('[') && host.endsWith(']') ? host.substring(1, host.length - 1) : host;
    final moved =
        stored != null &&
        (stored.type != _type || stored.host.toLowerCase() != bare.toLowerCase() || stored.port != port);
    // The core's rules (links.Proxy), checked here so that what is wrong is
    // said in the user's language.
    final problem = host.isEmpty
        ? l.proxyAddressRequired
        : !isProxyHost(host)
        ? l.proxyAddressInvalid
        : port < 1 || port > 65535
        ? l.proxyPortInvalid
        : login.isEmpty && _password.text.isNotEmpty
        ? l.proxyLoginRequired
        : utf8.encode(login).length > maxProxyCredential || utf8.encode(_password.text).length > maxProxyCredential
        ? l.proxyCredentialsTooLong(maxProxyCredential)
        : _type != 'socks5' && login.contains(':')
        ? l.proxyLoginColon
        : moved && stored.hasPassword && login.isNotEmpty && _password.text.isEmpty
        ? l.proxyPasswordAgain
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _error = null);
    // The password goes as typed, spaces and all.
    final input = ProxyInput(
      type: _type,
      host: host,
      port: port,
      username: login,
      password: _password.text,
      name: _name.text.trim(),
    );
    final state = widget.state;
    final ok = _editing
        ? await state.editProxy(widget.route!.id, input)
        : await state.addProxy(input, services: _services);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = _failure(l, state));
    }
  }

  static String _failure(AppLocalizations l, AppState state) => switch (state.errorCode) {
    'not_proxy' || 'route_not_found' => l.errNotProxy,
    _ => errorText(l, state.errorCode, state.error),
  };

  @override
  Widget build(BuildContext context) => UnsavedGuard(dirty: _dirty, child: _form(context));

  Widget _form(BuildContext context) {
    final l = AppLocalizations.of(context);
    final keepsPassword = _editing && (widget.route!.proxy?.hasPassword ?? false);
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final busy = widget.state.busy;
        return AlertDialog(
          backgroundColor: Pa.card,
          title: Text(_editing ? l.proxyEdit : l.proxyAdd),
          contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    label: l.proxyType,
                    container: true,
                    child: FitWidth(
                      child: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'socks5', label: Text('SOCKS5')),
                          ButtonSegment(value: 'http', label: Text('HTTP')),
                          ButtonSegment(value: 'https', label: Text('HTTPS')),
                        ],
                        selected: {_type},
                        onSelectionChanged: (v) => setState(() => _type = v.first),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('proxy-host'),
                          controller: _host,
                          autofocus: !_editing,
                          autocorrect: false,
                          enableSuggestions: false,
                          keyboardType: TextInputType.url,
                          onChanged: _hostChanged,
                          decoration: InputDecoration(labelText: l.proxyAddress),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 104,
                        child: TextField(
                          key: const ValueKey('proxy-port'),
                          controller: _port,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(5),
                          ],
                          decoration: InputDecoration(labelText: l.proxyPort),
                        ),
                      ),
                    ],
                  ),
                  if (!_editing) ...[
                    const SizedBox(height: 6),
                    Text(l.proxyAddressHint, style: TextStyle(color: Pa.muted, fontSize: 12)),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('proxy-login'),
                    controller: _login,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(labelText: l.proxyLogin),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('proxy-password'),
                    controller: _password,
                    obscureText: !_show,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: l.proxyPassword,
                      helperText: keepsPassword ? l.proxyPasswordKeep : null,
                      helperMaxLines: 2,
                      suffixIcon: IconButton(
                        tooltip: _show ? l.proxyPasswordHide : l.proxyPasswordShow,
                        icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                        onPressed: () => setState(() => _show = !_show),
                      ),
                    ),
                  ),
                  if (_type != 'https') ...[
                    const SizedBox(height: 8),
                    Text(l.proxyPlainHint, style: TextStyle(color: Pa.warning, fontSize: 13)),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('proxy-name'),
                    controller: _name,
                    decoration: InputDecoration(labelText: l.proxyName),
                  ),
                  if (!_editing) ...[
                    const SizedBox(height: 10),
                    _UseChoice(
                      title: l.proxyUseAll,
                      body: l.proxyUseAllBody,
                      selected: !_services,
                      onTap: () => setState(() => _services = false),
                    ),
                    _UseChoice(
                      title: l.proxyUseServices,
                      body: l.proxyUseServicesBody,
                      selected: _services,
                      onTap: () => setState(() => _services = true),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: TextStyle(color: Pa.critical, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.close)),
            FilledButton(onPressed: busy ? null : _submit, child: Text(_editing ? l.save : l.add)),
          ],
        );
      },
    );
  }
}

/// One of the two uses of a new proxy: a row that is chosen like a radio
/// button, with a line saying what the choice means.
class _UseChoice extends StatelessWidget {
  const _UseChoice({required this.title, required this.body, required this.selected, required this.onTap});
  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: selected,
    child: InkWell(
      borderRadius: BorderRadius.circular(Pa.radiusControl),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: selected ? Pa.accent : Pa.muted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(body, style: TextStyle(color: Pa.text2, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
