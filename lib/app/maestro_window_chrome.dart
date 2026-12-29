import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_mark.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/platform/window/desktop_window_port.dart';
import 'package:material_ui/material_ui.dart';

final class MaestroWindowChrome extends StatefulWidget {
  const MaestroWindowChrome({
    required this.window,
    required this.title,
    required this.child,
    this.actions = const <Widget>[],
    super.key = const Key('maestro-window-chrome'),
  });

  final DesktopWindowPort window;
  final String title;
  final List<Widget> actions;
  final Widget child;

  @override
  State<MaestroWindowChrome> createState() => _MaestroWindowChromeState();
}

final class _MaestroWindowChromeState extends State<MaestroWindowChrome> {
  bool _isMaximized = false;
  bool _isChangingWindowState = false;
  int _stateRequest = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshWindowState());
  }

  @override
  void didUpdateWidget(covariant MaestroWindowChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.window, widget.window)) {
      _isMaximized = false;
      unawaited(_refreshWindowState());
    }
  }

  @override
  void dispose() {
    _stateRequest++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MaestroThemeTokens.of(context);
    return ColoredBox(
      color: tokens.titleBarSurface,
      child: Column(
        children: <Widget>[
          SizedBox(
            key: const Key('maestro-title-bar'),
            height: tokens.titleBarHeight,
            child: Material(
              color: tokens.titleBarSurface,
              child: MaestroStrip(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (_) => unawaited(widget.window.beginDrag()),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: BifrostSpace.s16,
                          ),
                          // Aligned, so that the drag area is as tall as the
                          // bar and not only as tall as the name.
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: BifrostSpace.s8,
                              children: <Widget>[
                                const MaestroMark(size: maestroTitleMarkSize),
                                Flexible(
                                  child: Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    ...widget.actions,
                    _WindowControl(
                      label: 'Minimize Maestro',
                      icon: Icons.minimize,
                      hoverColor: tokens.hoverSurface,
                      size: tokens.controlHeight,
                      onPressed: () => unawaited(widget.window.minimize()),
                    ),
                    _WindowControl(
                      label: _isMaximized
                          ? 'Restore Maestro'
                          : 'Maximize Maestro',
                      icon: _isMaximized
                          ? Icons.filter_none
                          : Icons.crop_square,
                      hoverColor: tokens.hoverSurface,
                      size: tokens.controlHeight,
                      onPressed: () => unawaited(_toggleMaximize()),
                    ),
                    _WindowControl(
                      label: 'Close Maestro',
                      icon: Icons.close,
                      hoverColor: tokens.destructive,
                      hoverForeground: BifrostColors.of(context).onError,
                      size: tokens.controlHeight,
                      onPressed: () => unawaited(widget.window.close()),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }

  Future<void> _toggleMaximize() async {
    if (_isChangingWindowState) return;
    _isChangingWindowState = true;
    try {
      _stateRequest++;
      await widget.window.toggleMaximize();
      await _refreshWindowState();
    } finally {
      _isChangingWindowState = false;
    }
  }

  Future<void> _refreshWindowState() async {
    final request = ++_stateRequest;
    final isMaximized = await widget.window.isMaximized();
    if (!mounted || request != _stateRequest) return;
    if (isMaximized == _isMaximized) return;
    setState(() => _isMaximized = isMaximized);
  }
}

final class _WindowControl extends StatelessWidget {
  const _WindowControl({
    required this.label,
    required this.icon,
    required this.hoverColor,
    required this.size,
    required this.onPressed,
    this.hoverForeground,
  });

  final String label;
  final IconData icon;
  final Color hoverColor;

  /// The icon's colour on [hoverColor], when its own would not be seen there.
  final Color? hoverForeground;
  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Semantics(
        button: true,
        label: label,
        child: ExcludeSemantics(
          child: IconButton(
            tooltip: label,
            onPressed: onPressed,
            icon: Icon(icon, size: 16),
            style: maestroWindowControlStyle(
              context,
              hover: hoverColor,
              hoverForeground: hoverForeground,
            ),
          ),
        ),
      ),
    );
  }
}
