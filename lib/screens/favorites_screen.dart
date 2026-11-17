import 'package:flutter/material.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'word_detail_screen.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kosakata Favorit')),
      body: ListenableBuilder(
        listenable: AppData.instance,
        builder: (context, _) {
          final items = AppData.instance.favorites;
          if (items.isEmpty) {
            return const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.favorite_border_rounded, size: 54, color: AppColors.muted),
                SizedBox(height: 12),
                Text('Belum ada favorit', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                SizedBox(height: 6),
                Text('Buka detail kosakata lalu tekan ikon hati untuk menyimpannya.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
              ]),
            ));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16), itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final word = items[i];
              return AppCard(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WordDetailScreen(word: word))),
                child: Row(children: [
                  const Icon(Icons.favorite_rounded, color: Colors.redAccent),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(word.word.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    Text(word.category, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ])),
                  IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => AppData.instance.toggleFavorite(word.id)),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}
