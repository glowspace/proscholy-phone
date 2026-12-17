import 'package:flutter/material.dart';
import 'package:proscholy_common/components/custom/back_button.dart';
import 'package:proscholy_common/components/highlightable_widget.dart';
import 'package:proscholy_common/components/navigation/hero_app_bar.dart';
import 'package:proscholy_common/components/navigation/scaffold.dart';
import 'package:proscholy_common/components/playlist/playlists_list_view.dart';
import 'package:proscholy_common/components/playlist/dialog_extensions.dart';
import 'package:proscholy_common/constants.dart';
import 'package:proscholy_common/utils/extensions.dart';
import 'package:proscholy_common/utils/hero_tags.dart';
import 'package:proscholy_common/utils/services/external_actions.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      appBar: HeroAppBar(
        tag: HeroTags.playlistsAppBar,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: context.isPlaylists ? const CustomBackButton() : null,
          titleSpacing: context.isPlaylists ? null : 2 * kDefaultPadding,
          title: const Text('Moje seznamy'),
          actions: [
            HighlightableWidget(
              onTap: ExternalActionsService.instance.pickPlaylist,
              padding: const EdgeInsets.symmetric(horizontal: 1.5 * kDefaultPadding),
              icon: const Icon(Icons.file_open_outlined),
            ),
          ],
        ),
      ),
      floatingActionButton: LayoutBuilder(
        builder: (_, constraints) => constraints.maxWidth > kTabletSizeBreakpoint
            ? FloatingActionButton.extended(
                heroTag: HeroTags.playlistsFAB,
                backgroundColor: Theme.of(context).colorScheme.surface,
                icon: const Icon(Icons.add),
                label: const Text('Vytvořit nový seznam'),
                onPressed: () => PlaylistDialogsExtension.createPlaylistWithDialog(context),
              )
            : FloatingActionButton(
                heroTag: HeroTags.playlistsFAB,
                backgroundColor: Theme.of(context).colorScheme.surface,
                child: const Icon(Icons.add),
                onPressed: () => PlaylistDialogsExtension.createPlaylistWithDialog(context),
              ),
      ),
      body: const Hero(
        tag: HeroTags.playlistsList,
        child: SafeArea(
          // must be wrapped in material widget, as there is no material in tree during hero transition
          child: Material(
            color: Colors.transparent,
            child: PlaylistsListView(),
          ),
        ),
      ),
    );
  }
}
