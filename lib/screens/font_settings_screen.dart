import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/app_fonts.dart';
import '../providers/expense_provider.dart';
import '../widgets/home/dashboard_cards.dart';

/// Settings > Fonts: pick the English font, the Burmese font and the text
/// size. Each choice is shown in its own font so the person can compare.
class FontSettingsScreen extends StatelessWidget {
  const FontSettingsScreen({super.key});

  static const String _englishSample = 'Today you can spend Ks 12,500';
  static const String _burmeseSample = 'ယနေ့ သုံးနိုင်သည့် ပမာဏ ၁၂,၅၀၀ ကျပ်';

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);

    Widget choiceTile({
      required String label,
      required String sample,
      required String? family,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          title: Text(label, style: const TextStyle(fontSize: 14)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              sample,
              style: TextStyle(
                fontFamily: family,
                fontSize: 18,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          trailing: selected
              ? Icon(
                  CupertinoIcons.checkmark_alt_circle_fill,
                  color: Theme.of(context).colorScheme.primary,
                )
              : const Icon(CupertinoIcons.circle, color: Colors.grey),
        ),
      );
    }

    List<Widget> withDividers(List<Widget> tiles) => [
      for (var i = 0; i < tiles.length; i++) ...[
        if (i > 0) const Divider(height: 0),
        tiles[i],
      ],
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          provider.t('Fonts'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionHeader(title: provider.t('English font')),
          DashCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: withDividers([
                for (final f in AppFonts.english)
                  choiceTile(
                    label: f.id == AppFonts.defaultEnglishId
                        ? '${f.label}  •  ${provider.t('Default')}'
                        : (f.family == null
                              ? provider.t('Phone default')
                              : f.label),
                    sample: _englishSample,
                    family: f.family,
                    selected: provider.englishFontId == f.id,
                    onTap: () => provider.setEnglishFont(f.id),
                  ),
              ]),
            ),
          ),
          SectionHeader(title: provider.t('Burmese font')),
          DashCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: withDividers([
                for (final f in AppFonts.burmese)
                  choiceTile(
                    label: f.id == AppFonts.defaultBurmeseId
                        ? '${f.label}  •  ${provider.t('Default')}'
                        : f.label,
                    sample: _burmeseSample,
                    family: f.family,
                    selected: provider.burmeseFontId == f.id,
                    onTap: () => provider.setBurmeseFont(f.id),
                  ),
              ]),
            ),
          ),
          SectionHeader(title: provider.t('Text size')),
          DashCard(
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<double>(
                    groupValue: provider.fontScale,
                    children: {
                      0.9: Text(provider.t('Small')),
                      1.0: Text(provider.t('Normal')),
                      1.15: Text(provider.t('Large')),
                      1.3: Text(provider.t('Extra large')),
                    },
                    onValueChanged: (v) {
                      if (v != null) provider.setFontScale(v);
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  provider.isBurmese ? _burmeseSample : _englishSample,
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: TextButton(
              onPressed: provider.resetFonts,
              child: Text(provider.t('Reset to default')),
            ),
          ),
        ],
      ),
    );
  }
}
