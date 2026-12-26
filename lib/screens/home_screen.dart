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
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../state/gebruikers_provider.dart';
import '../state/language_provider.dart';
import '../state/theme_provider.dart';
import '../widgets/app_versie.dart';
import 'boom_screen.dart';
import 'catalogus_screen.dart';
import 'correctiefactoren_screen.dart';
import 'invoer_screen.dart';
import 'privacy_screen.dart';
import 'projecten_screen.dart';
import 'resultaten_screen.dart';
import 'handleiding_screen.dart';
import 'uitleg_screen.dart';
import 'verjonging_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // DefaultTabController aanwezig op alle layouts zodat InvoerScreen._bereken()
    // DefaultTabController.of(context).animateTo(1) altijd kan aanroepen.
    return DefaultTabController(
      length: 2,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 720) {
            return const _BreedLayout();
          }
          return const _SmalLayout();
        },
      ),
    );
  }
}

// ── Gedeelde helpers ─────────────────────────────────────────────────────────

Widget _catalogusKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.table_chart_outlined),
      tooltip: context.l10n.navKabelcatalogus,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CatalogusScreen()),
      ),
    );

Widget _correctiefactorenKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.calculate_outlined),
      tooltip: context.l10n.navCorrectiefactoren,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CorrectiefactorenScreen()),
      ),
    );

Widget _handleidingKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.help_outline),
      tooltip: context.l10n.navHandleiding,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const HandleidingScreen()),
      ),
    );

Widget _uitlegKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.menu_book_outlined),
      tooltip: context.l10n.navBerekeningswijze,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const UitlegScreen()),
      ),
    );

Widget _privacyKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.privacy_tip_outlined),
      tooltip: 'Privacy Policy',
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PrivacyScreen()),
      ),
    );

Widget _projectenKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.folder_outlined),
      tooltip: context.l10n.navProjecten,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ProjectenScreen()),
      ),
    );

Widget _verjongingKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.unfold_less),
      tooltip: context.l10n.navVerjonging,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const VerjongingScreen()),
      ),
    );

Widget _boomKnop(BuildContext context) => IconButton(
      icon: const Icon(Icons.account_tree_outlined),
      tooltip: context.l10n.navBoomberekening,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const BoomScreen()),
      ),
    );

class _GebruikerKnop extends StatelessWidget {
  const _GebruikerKnop();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GebruikersProvider>();
    final gebruiker = provider.actieveGebruiker;
    final initiaal =
        (gebruiker?.naam.isNotEmpty == true) ? gebruiker!.naam[0].toUpperCase() : '?';
    return Tooltip(
      message: context.l10n.gebruikerWisselen,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.read<GebruikersProvider>().wisselGebruiker(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
            child: Text(
              initiaal,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _taalKnop(BuildContext context) {
  final lang = context.watch<LanguageProvider>();
  final isNL = lang.locale.languageCode == 'nl';
  return TextButton(
    onPressed: () => lang.setLocale(
      isNL ? const Locale('en') : const Locale('nl'),
    ),
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
    ),
    child: Text(
      isNL ? 'EN' : 'NL',
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
    ),
  );
}

Widget _themaKnop(BuildContext context) {
  final theme = context.watch<ThemeProvider>();
  return IconButton(
    tooltip: theme.isDark ? 'Licht thema' : 'Donker thema',
    icon: Icon(theme.isDark ? Icons.light_mode : Icons.dark_mode),
    onPressed: theme.toggle,
  );
}

/// Menu met de knoppen die op een smal scherm niet in de AppBar passen.
class _MeerMenu extends StatelessWidget {
  const _MeerMenu();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = context.watch<ThemeProvider>();
    final lang = context.watch<LanguageProvider>();
    final isNL = lang.locale.languageCode == 'nl';

    PopupMenuItem<VoidCallback> item(
            IconData icoon, String tekst, VoidCallback actie) =>
        PopupMenuItem(
          value: actie,
          child: ListTile(
            leading: Icon(icoon),
            title: Text(tekst),
            contentPadding: EdgeInsets.zero,
          ),
        );

    PopupMenuItem<VoidCallback> pagina(
            IconData icoon, String tekst, Widget scherm) =>
        item(
          icoon,
          tekst,
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => scherm),
          ),
        );

    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.more_vert),
      tooltip: l10n.navMeer,
      onSelected: (actie) => actie(),
      itemBuilder: (_) => [
        pagina(Icons.unfold_less, l10n.navVerjonging, const VerjongingScreen()),
        pagina(Icons.account_tree_outlined, l10n.navBoomberekening,
            const BoomScreen()),
        pagina(Icons.table_chart_outlined, l10n.navKabelcatalogus,
            const CatalogusScreen()),
        pagina(Icons.calculate_outlined, l10n.navCorrectiefactoren,
            const CorrectiefactorenScreen()),
        pagina(Icons.menu_book_outlined, l10n.navBerekeningswijze,
            const UitlegScreen()),
        pagina(
            Icons.help_outline, l10n.navHandleiding, const HandleidingScreen()),
        const PopupMenuDivider(),
        item(
          theme.isDark ? Icons.light_mode : Icons.dark_mode,
          isNL
              ? (theme.isDark ? 'Licht thema' : 'Donker thema')
              : (theme.isDark ? 'Light theme' : 'Dark theme'),
          theme.toggle,
        ),
        item(
          Icons.language,
          isNL ? 'English' : 'Nederlands',
          () => lang.setLocale(Locale(isNL ? 'en' : 'nl')),
        ),
        const PopupMenuDivider(),
        pagina(Icons.privacy_tip_outlined, l10n.privacyTitel,
            const PrivacyScreen()),
      ],
    );
  }
}

// ── BREED (iPad landscape / desktop) ─────────────────────────────────────────
class _BreedLayout extends StatelessWidget {
  const _BreedLayout();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.appTitle, overflow: TextOverflow.ellipsis),
            const AppVersie(),
          ],
        ),
        centerTitle: false,
        actions: [
          const _GebruikerKnop(),
          _themaKnop(context),
          _taalKnop(context),
          _privacyKnop(context),
          _handleidingKnop(context),
          _uitlegKnop(context),
          _correctiefactorenKnop(context),
          _catalogusKnop(context),
          _verjongingKnop(context),
          _boomKnop(context),
          _projectenKnop(context),
        ],
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Invoerpaneel: vaste breedte (scrollbaar)
          SizedBox(
            width: 430,
            child: Material(
              elevation: 1,
              child: const InvoerScreen(),
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          // Resultatenspaneel: neemt resterende ruimte
          const Expanded(child: ResultatenScreen()),
        ],
      ),
    );
  }
}

// ── SMAL (telefoon / iPad portrait) ──────────────────────────────────────────
class _SmalLayout extends StatelessWidget {
  const _SmalLayout();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitleShort),
        centerTitle: false,
        // Op een telefoon passen alleen de belangrijkste knoppen naast de titel;
        // de rest staat in het menu.
        actions: [
          const _GebruikerKnop(),
          _projectenKnop(context),
          const _MeerMenu(),
        ],
        bottom: TabBar(
          tabs: [
            Tab(icon: const Icon(Icons.edit_note), text: l10n.tabInvoer),
            Tab(icon: const Icon(Icons.assessment), text: l10n.tabResultaten),
          ],
        ),
      ),
      // Versie onderaan: naast de titel is op een telefoon geen ruimte.
      body: const Column(
        children: [
          Expanded(
            child: TabBarView(
              children: [
                InvoerScreen(),
                ResultatenScreen(),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: AppVersie(),
            ),
          ),
        ],
      ),
    );
  }
}
