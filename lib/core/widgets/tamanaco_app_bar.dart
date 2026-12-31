import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Branded AppBar showing the Tamanaco logo next to the screen title, plus a
/// subtle blue-to-green accent bar at the bottom.
class TamanacoAppBar extends StatelessWidget implements PreferredSizeWidget {
  const TamanacoAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.bottom,
    this.showLogo = true,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool showLogo;

  static const double _accentBarHeight = 2.5;

  @override
  Size get preferredSize => Size.fromHeight(
        kToolbarHeight + _accentBarHeight + (bottom?.preferredSize.height ?? 0),
      );

  @override
  Widget build(BuildContext context) {
    return AppBar(
      titleSpacing: showLogo && !(Navigator.of(context).canPop()) ? 16 : 0,
      title: Row(
        children: <Widget>[
          if (showLogo) ...<Widget>[
            Image.asset(
              'assets/images/tamanaco_logo.png',
              height: 34,
              fit: BoxFit.contain,
              semanticLabel: 'Logo Tamanaco',
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.headingColor(context),
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (subtitle != null && subtitle!.trim().isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textMuted(context),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: actions,
      bottom: _BrandedAppBarBottom(extra: bottom),
    );
  }
}

class _BrandedAppBarBottom extends StatelessWidget implements PreferredSizeWidget {
  const _BrandedAppBarBottom({this.extra});

  final PreferredSizeWidget? extra;

  @override
  Size get preferredSize => Size.fromHeight(
        TamanacoAppBar._accentBarHeight + (extra?.preferredSize.height ?? 0),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?extra,
        Container(
          height: TamanacoAppBar._accentBarHeight,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                scheme.primary,
                scheme.secondary,
              ],
            ),
          ),
        ),
      ],
    );
  }
}
