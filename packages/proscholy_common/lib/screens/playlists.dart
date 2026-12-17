import 'package:flutter/material.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:proscholy_common/components/custom/back_button.dart';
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
        ),
      ),
      floatingActionButton: LayoutBuilder(
        builder: (_, constraints) => Hero(
          tag: HeroTags.playlistsFAB,
          child: SpeedDial(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kDefaultRadius)),
            backgroundColor: Theme.of(context).colorScheme.surface,
            overlayColor: Colors.black,
            overlayOpacity: 0.1,
            spacing: kDefaultPadding / 2,
            label: constraints.maxWidth > kTabletSizeBreakpoint ? const Text('Přidat seznam') : null,
            icon: Icons.add,
            activeIcon: Icons.close,
            children: [
              SpeedDialChild(
                label: 'importovat existující',
                onTap: ExternalActionsService.instance.pickPlaylist,
                child: const Icon(Icons.file_open_outlined),
              ),
              SpeedDialChild(
                label: 'nový playlist',
                onTap: () => PlaylistDialogsExtension.createPlaylistWithDialog(context),
                child: const Icon(Icons.playlist_add),
              ),
            ],
          ),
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
