import 'package:material_ui/material_ui.dart';

import 'package:gyra/progression/cosmetics.dart';
import 'package:gyra/progression/player_save.dart';
import 'package:gyra/progression/shop.dart';
import 'package:gyra/shell/cosmetic_tile.dart';
import 'package:gyra/shell/strings.dart';
import 'package:gyra/shell/gyra_colors.dart';
import 'package:gyra/shell/gyra_page.dart';
import 'package:gyra/shell/gyra_scope.dart';
import 'package:gyra/shell/gyra_widgets.dart';

/// Owned looks. Tapping one selects it for the next round.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final services = GyraScope.watch(context);
    final PlayerSave save =
        services?.progress.save ?? const PlayerSave.initial();

    bool isSelected(Cosmetic cosmetic) => switch (cosmetic.slot) {
      CosmeticSlot.theme => save.selectedTheme == cosmetic.id,
      CosmeticSlot.objectSkin => save.selectedObjectSkin == cosmetic.id,
      CosmeticSlot.container => save.selectedContainer == cosmetic.id,
      CosmeticSlot.background => save.selectedBackground == cosmetic.id,
      CosmeticSlot.title => save.selectedTitle == cosmetic.id,
    };

    int owned(CosmeticSlot slot) => cosmeticCatalog
        .where((Cosmetic c) => c.slot == slot && save.owns(c.id))
        .length;
    int total(CosmeticSlot slot) =>
        cosmeticCatalog.where((Cosmetic c) => c.slot == slot).length;

    return GyraPage(
      title: s.collection,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          for (final CosmeticSlot slot in CosmeticSlot.values) ...<Widget>[
            SectionTitle(
              '${slotTitle(s, slot)} · ${owned(slot)}/${total(slot)}',
            ),
            for (final Cosmetic cosmetic in cosmeticCatalog)
              if (cosmetic.slot == slot && save.owns(cosmetic.id))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CosmeticTile(
                    cosmetic: cosmetic,
                    highlight: isSelected(cosmetic),
                    onTap: services == null
                        ? null
                        : () {
                            final PlayerSave next = selectCosmetic(
                              save,
                              cosmetic.id,
                            );
                            if (identical(next, save)) {
                              return;
                            }
                            services.progress.replaceSave(next);
                          },
                    action: Text(
                      isSelected(cosmetic) ? s.selected : s.equip,
                      style: TextStyle(
                        color: isSelected(cosmetic)
                            ? GyraColors.sun
                            : GyraColors.mist,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            for (final Cosmetic cosmetic in cosmeticCatalog)
              if (cosmetic.slot == slot && !save.owns(cosmetic.id))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Opacity(
                    opacity: 0.55,
                    child: CosmeticTile(
                      cosmetic: cosmetic,
                      action: const Icon(
                        Icons.lock_rounded,
                        color: GyraColors.mist,
                        size: 20,
                      ),
                      detail: s.unlockHint(cosmetic),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
