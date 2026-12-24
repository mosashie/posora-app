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
  });

  String get key => type.name;

  static const List<StoreProfile> all = [
    StoreProfile(
      type: StoreType.general,
      label: 'General / Kiryana Store',
      emoji: '🛒',
      description: 'Groceries and daily-use items, weighted goods, expiry dates.',
      batchExpiry: true,
      suggestedUnits: ['pcs', 'kg', 'g', 'liter', 'ml', 'dozen', 'pack', 'box'],
    ),
    StoreProfile(
      type: StoreType.fabric,
      label: 'Fabric / Cloth Shop',
      emoji: '🧵',
      description: 'Sell by metre or gaz, suit pieces and thaan rolls.',
      byLength: true,
      suggestedUnits: ['meter', 'gaz', 'pcs'],
    ),
    StoreProfile(
      type: StoreType.shoes,
      label: 'Shoe Store',
      emoji: '👟',
      description: 'Sizes and colours, brands, article numbers.',
      variants: true,
      suggestedUnits: ['pcs'],
    ),
    StoreProfile(
      type: StoreType.clothes,
      label: 'Clothes / Dress Store',
      emoji: '👗',
      description: 'Sizes and colours, brands, seasons.',
      available: false,
      variants: true,
      suggestedUnits: ['pcs'],
    ),
    StoreProfile(
      type: StoreType.mobile,
      label: 'Mobile Shop',
      emoji: '📱',
      description: 'IMEI tracking, repairs, installments, accessories.',
      available: false,
      serialTracked: true,
      suggestedUnits: ['pcs'],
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
