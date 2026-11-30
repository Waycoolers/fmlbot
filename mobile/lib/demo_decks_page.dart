import 'package:flutter/material.dart';

import 'models.dart';
import 'pet_catalog.dart';
import 'pet_models.dart';
import 'ui.dart';

const _descriptions = {
  'little_joys':
      'Завтраки в выходные, находки на барахолке и другие повседневные выборы.',
  'funny_times':
      'Смешные и неловкие ситуации, в которых каждый выкручивается по-своему.',
  'small_rituals': 'Утренние привычки, паузы в делах и повседневные ритуалы.',
  'playful_worlds':
      'Воображаемые миры, необычные способности и смелые «а что, если».',
  'closer': 'Как вы замечаете заботу, радуете друг друга и сближаетесь.',
  'our_memories':
      'Первые разговоры, любимые моменты и дни, которые хочется вспомнить.',
  'flirting': 'Комплименты, кокетливые знаки и маленькие искры на свиданиях.',
  'growing_wishes': 'Новые традиции, совместные планы и желания на двоих.',
  'close_talk': 'Желания, границы и разговоры об интимной близости.',
  'private_fantasies':
      'Фантазии, образы и то, чем хочется поделиться в доверительном разговоре.',
  'daring_questions':
      'Щекотливые темы в паре, от личного пространства до ревности.',
  'deep_talk':
      'Поддержка, трудные разговоры и то, что важно сохранить в отношениях.',
};

class DemoDecksPage extends StatelessWidget {
  const DemoDecksPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Колоды квиза')),
    body: FutureBuilder(
      future: loadPetDemoCatalog(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Не удалось открыть каталог.'));
        }
        final catalog = snapshot.data;
        if (catalog == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _DeckList(decks: (catalog['decks'] as List).cast<Json>());
      },
    ),
  );
}

class _DeckList extends StatelessWidget {
  const _DeckList({required this.decks});

  final List<Json> decks;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Открой любую колоду, чтобы почитать вопросы.',
            style: mutedText,
          ),
          const SizedBox(height: 8),
          for (final deck in decks)
            ListTile(
              key: ValueKey(deck['id']),
              title: Text(deck['title'] as String),
              subtitle: Text(_descriptions[deck['id']] ?? 'Читать вопросы'),
              trailing: deck['adult_only'] == true
                  ? const StatusLabel('18+')
                  : const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => _ReadDeck(deck: deck)),
              ),
            ),
        ],
      ),
    ),
  );
}

class _ReadDeck extends StatelessWidget {
  const _ReadDeck({required this.deck});

  final Json deck;

  @override
  Widget build(BuildContext context) {
    final cards = (deck['cards'] as List).cast<Json>();
    return Scaffold(
      appBar: AppBar(title: Text(deck['title'] as String)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: cards.length,
            itemBuilder: (context, index) {
              final card = PetCard.fromJson(cards[index]);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      Text(card.text, style: titleStyle(19)),
                      for (final option in card.options) Text(option.label),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
