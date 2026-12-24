// lib/src/store/store_profile.dart
//
// One "recipe" per store type. The rest of the app asks the active profile
// what to show instead of hard-coding shop types — so a new store type later
// is just a new entry here (plus whatever building blocks it switches on).
//
// Building blocks (switched on per type, built phase by phase):
//   variants      → size / colour options with their own stock + barcode
//   serialTracked → every unit has its own IMEI / serial number
//   batchExpiry   → stock arrives in batches with expiry dates
//   byLength      → sold by metre / gaz (fractions allowed)
//
// Kata (customer credit) is available in EVERY store type — it is not a
// per-type block.

enum StoreType { general, fabric, shoes, clothes, mobile }

/// A starter category created for a new shop of this type.
class StoreCategorySeed {
  final String name;
  final String emoji;
  final String color;
  const StoreCategorySeed(this.name, this.emoji, this.color);
}

class StoreProfile {
  final StoreType type;
  final String label;
  final String emoji;
  final String description;

  /// false → shown in the wizard as "Coming soon" and cannot be picked yet.
  final bool available;

  // Building blocks
  final bool variants;
  final bool serialTracked;
  final bool batchExpiry;
  final bool byLength;

  /// Units offered first in the product form for this store type.
  final List<String> suggestedUnits;

  /// Categories created when the shop picks this type in the setup wizard.
  final List<StoreCategorySeed> defaultCategories;

  /// Icons offered in the product / category forms. Empty = the general
  /// (grocery) icon list.
  final List<String> productEmojis;

  const StoreProfile({
    required this.type,
    required this.label,
    required this.emoji,
    required this.description,
    this.available = true,
    this.variants = false,
    this.serialTracked = false,
    this.batchExpiry = false,
    this.byLength = false,
    this.suggestedUnits = const ['pcs', 'kg', 'liter'],
    this.defaultCategories = const [],
    this.productEmojis = const [],
  });

  String get key => type.name;

  /// Icon a brand-new product / category starts with.
  String get defaultEmoji => productEmojis.isEmpty ? '📦' : productEmojis.first;

  static const List<StoreProfile> all = [
    StoreProfile(
      type: StoreType.general,
      label: 'General / Kiryana Store',
      emoji: '🛒',
      description: 'Groceries and daily-use items, weighted goods, expiry dates.',
      batchExpiry: true,
      suggestedUnits: ['pcs', 'kg', 'g', 'liter', 'ml', 'dozen', 'pack', 'box'],
      defaultCategories: [
        StoreCategorySeed('Groceries', '🛒', '#4F6EF7'),
        StoreCategorySeed('Beverages', '🥤', '#00C896'),
        StoreCategorySeed('Snacks', '🍟', '#FF8C42'),
        StoreCategorySeed('Personal Care', '🧴', '#9B59B6'),
      ],
    ),
    StoreProfile(
      type: StoreType.fabric,
      label: 'Fabric / Cloth Shop',
      emoji: '🧵',
      description: 'Sell by metre or gaz, suit pieces and thaan rolls.',
      byLength: true,
      suggestedUnits: ['meter', 'gaz', 'pcs'],
      defaultCategories: [
        StoreCategorySeed('Lawn', '🌸', '#E91E8C'),
        StoreCategorySeed('Cotton', '🧵', '#4F6EF7'),
        StoreCategorySeed('Khaddar', '🧶', '#FF8C42'),
        StoreCategorySeed('Wash & Wear', '👔', '#00C896'),
        StoreCategorySeed('Silk & Chiffon', '🎀', '#9B59B6'),
        StoreCategorySeed('Suiting', '🥼', '#607D8B'),
        StoreCategorySeed('Shawls & Dupatta', '🧣', '#FF4D6A'),
        StoreCategorySeed('Accessories', '🪡', '#FFB300'),
      ],
      productEmojis: [
        '🧵', '🧶', '🌸', '👔', '🎀', '🥼', '🧣', '🪡',
        '👗', '🧥', '🪢', '✂️', '📏', '🎽', '👘', '🧷',
      ],
    ),
    StoreProfile(
      type: StoreType.shoes,
      label: 'Shoe Store',
      emoji: '👟',
      description: 'Sizes and colours, brands, article numbers.',
      variants: true,
      suggestedUnits: ['pcs'],
      defaultCategories: [
        StoreCategorySeed('Men Shoes', '👞', '#4F6EF7'),
        StoreCategorySeed('Women Shoes', '👠', '#E91E8C'),
        StoreCategorySeed('Kids Shoes', '🧒', '#00C896'),
        StoreCategorySeed('Sports Shoes', '👟', '#FF8C42'),
        StoreCategorySeed('Slippers', '🩴', '#9B59B6'),
        StoreCategorySeed('Sandals', '🥿', '#FFB300'),
        StoreCategorySeed('Boots', '🥾', '#607D8B'),
        StoreCategorySeed('Socks & Shoe Care', '🧦', '#FF4D6A'),
      ],
      productEmojis: [
        '👟', '👞', '👠', '🥿', '🩴', '🥾', '👢', '🩰',
        '👡', '🧦', '🧒', '🎒', '🧴', '🛍️',
      ],
    ),
    StoreProfile(
      type: StoreType.clothes,
      label: 'Clothes / Dress Store',
      emoji: '👗',
      description: 'Sizes and colours, brands, seasons.',
      available: false,
      variants: true,
      suggestedUnits: ['pcs'],
      defaultCategories: [
        StoreCategorySeed('Men Wear', '👔', '#4F6EF7'),
        StoreCategorySeed('Women Wear', '👗', '#E91E8C'),
        StoreCategorySeed('Kids Wear', '🧒', '#00C896'),
        StoreCategorySeed('Winter Wear', '🧥', '#607D8B'),
        StoreCategorySeed('Accessories', '👜', '#FFB300'),
      ],
      productEmojis: [
        '👕', '👔', '👗', '👖', '🧥', '🧣', '🧢', '👜', '🩳', '🧦', '👚', '🥻',
      ],
    ),
    StoreProfile(
      type: StoreType.mobile,
      label: 'Mobile Shop',
      emoji: '📱',
      description: 'IMEI tracking, repairs, installments, accessories.',
      available: false,
      serialTracked: true,
      suggestedUnits: ['pcs'],
      defaultCategories: [
        StoreCategorySeed('Phones', '📱', '#4F6EF7'),
        StoreCategorySeed('Chargers & Cables', '🔌', '#00C896'),
        StoreCategorySeed('Cases & Covers', '🛡️', '#FF8C42'),
        StoreCategorySeed('Headphones', '🎧', '#9B59B6'),
        StoreCategorySeed('Repair Parts', '🛠️', '#607D8B'),
      ],
      productEmojis: [
        '📱', '🔌', '🔋', '🎧', '🛡️', '🛠️', '💾', '⌚', '🔊', '📷',
      ],
    ),
  ];

  /// Looks a profile up by its saved key. Unknown / empty → General.
  static StoreProfile of(String? key) {
    for (final p in all) {
      if (p.key == key) return p;
    }
    return all.first;
  }
}
