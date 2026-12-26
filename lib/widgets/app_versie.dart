// Copyright (C) 2026 Jay Smeekes
//
// This file is part of MijnKabelberekening.
//
// MijnKabelberekening is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// MijnKabelberekening is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with MijnKabelberekening. If not, see <https://www.gnu.org/licenses/>.

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Toont het versienummer van de geïnstalleerde app, bijv. "v1.0.6 (7)".
/// Het nummer komt uit de build zelf en volgt dus `version` in pubspec.yaml.
class AppVersie extends StatefulWidget {
  const AppVersie({super.key});

  @override
  State<AppVersie> createState() => _AppVersieState();
}

class _AppVersieState extends State<AppVersie> {
  final Future<PackageInfo> _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<PackageInfo>(
      future: _info,
      builder: (context, snapshot) {
        final info = snapshot.data;
        // Lege tekst tijdens het laden houdt de regelhoogte gelijk.
        final tekst = info == null
            ? ''
            : info.buildNumber.isEmpty
                ? 'v${info.version}'
                : 'v${info.version} (${info.buildNumber})';
        return Text(
          tekst,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        );
      },
    );
  }
}
