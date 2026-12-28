import 'package:posora/db/staff_dao.dart';
import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:posora/lan/lan_config.dart';
import 'package:posora/lan/remote_database.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _db;

  final _changeController = StreamController<String>.broadcast();
  Stream<String> get onChange => _changeController.stream;
  void notifyChange(String table) => _changeController.add(table);

  // v6 adds purchase_orders + purchase_order_items
  // v7 adds sale_items.cost_price (real profit + returns)
  // v8 settings: store_type + setup_done (columns are self-healed in _onOpen)
  static const int _version = 8;
  static const String _dbName = 'dukanpos.db';

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _init();
    return _db!;
  }

  Future<Database> _init() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    // An extra PC in a shop network has no database of its own: every call
    // goes to the main PC (see lib/lan/).
    if (LanConfig.instance.isClient) {
      return RemoteDatabase.connect(LanConfig.instance);
    }
    final dbPath = await getDatabasePath();
    return openDatabase(
      dbPath,
      version: _version,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  // ── onOpen — runs every time DB opens, ensures supplier tables exist ───────
  Future<void> _onOpen(Database db) async {
    await db.execute('PRAGMA foreign_keys = OFF');
    await _healSettingsTable(db);
    await _healProductsTable(db);
    await _ensureAuthTables(db);
    await _ensureAssetTables(db);
    await StaffDao.ensureTables(db);

    // Safety net: create supplier tables if migration was missed
    await db.execute('''
      CREATE TABLE IF NOT EXISTS suppliers (
        id           TEXT PRIMARY KEY,
        name         TEXT NOT NULL,
        phone        TEXT NOT NULL DEFAULT '',
        company      TEXT NOT NULL DEFAULT '',
        address      TEXT NOT NULL DEFAULT '',
        notes        TEXT NOT NULL DEFAULT '',
        balance      REAL NOT NULL DEFAULT 0,
        total_billed REAL NOT NULL DEFAULT 0,
        total_paid   REAL NOT NULL DEFAULT 0,
        is_active    INTEGER NOT NULL DEFAULT 1,
        created_at   TEXT NOT NULL,
        updated_at   TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplier_payments (
        id             TEXT PRIMARY KEY,
        supplier_id    TEXT NOT NULL,
        amount         REAL NOT NULL DEFAULT 0,
        type           TEXT NOT NULL DEFAULT 'bill',
        payment_method TEXT NOT NULL DEFAULT '',
        reference      TEXT NOT NULL DEFAULT '',
        note           TEXT NOT NULL DEFAULT '',
        created_at     TEXT NOT NULL,
        FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_sup_pay_supplier ON supplier_payments(supplier_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS product_suppliers (
        product_id  TEXT NOT NULL,
        supplier_id TEXT NOT NULL,
        cost_price  REAL NOT NULL DEFAULT 0,
        is_primary  INTEGER NOT NULL DEFAULT 0,
        created_at  TEXT NOT NULL,
        PRIMARY KEY (product_id, supplier_id),
        FOREIGN KEY (product_id)  REFERENCES products(id)  ON DELETE CASCADE,
        FOREIGN KEY (supplier_id) REFERENCES suppliers(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_ps_product  ON product_suppliers(product_id)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_ps_supplier ON product_suppliers(supplier_id)');

    // ── NEW: purchase orders ────────────────────────────────────────────
    // status: pending → shipped → received  (or cancelled)
    // Nothing touches stock or supplier balance until status = received.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_orders (
        id          TEXT PRIMARY KEY,
        supplier_id TEXT NOT NULL,
        order_no    TEXT NOT NULL,
        status      TEXT NOT NULL DEFAULT 'pending',
        total       REAL NOT NULL DEFAULT 0,
        note        TEXT NOT NULL DEFAULT '',
        created_at  TEXT NOT NULL,
        expected_at TEXT,
        received_at TEXT,
        FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_po_supplier ON purchase_orders(supplier_id)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_po_status   ON purchase_orders(status)');

    // ── NEW: purchase order items ───────────────────────────────────────
    // qty = ordered, received_qty = what actually arrived (partial delivery)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_order_items (
        id           TEXT PRIMARY KEY,
        order_id     TEXT NOT NULL,
        product_id   TEXT NOT NULL,
        product_name TEXT NOT NULL,
        unit         TEXT NOT NULL DEFAULT 'pcs',
        qty          REAL NOT NULL DEFAULT 0,
        received_qty REAL NOT NULL DEFAULT 0,
        cost_price   REAL NOT NULL DEFAULT 0,
        subtotal     REAL NOT NULL DEFAULT 0,
        FOREIGN KEY (order_id)   REFERENCES purchase_orders(id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products(id)
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_poi_order   ON purchase_order_items(order_id)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_poi_product ON purchase_order_items(product_id)');
    await db.execute('''
    CREATE TABLE IF NOT EXISTS license_state (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      device_id TEXT NOT NULL,
      dukan_name TEXT NOT NULL DEFAULT '',
      phone TEXT NOT NULL DEFAULT '',
      registered INTEGER NOT NULL DEFAULT 0,
      activated_at TEXT,
      expires_at TEXT,
      last_seen_time TEXT,
      is_trial INTEGER NOT NULL DEFAULT 1
    )
  ''');
  }

  /// Makes sure the `settings` table has EVERY column the app writes, and
  /// that its single row exists. Databases created by older builds were
  /// missing columns added later (pin_hash, compact_mode, theme_mode, …), so
  /// saving the store name / phone failed or silently did nothing.
  Future<void> _healSettingsTable(Database db) async {
    const wanted = <String, String>{
      'owner_name': "TEXT NOT NULL DEFAULT ''",
      'phone': "TEXT NOT NULL DEFAULT ''",
      'address': "TEXT NOT NULL DEFAULT ''",
      'tax_number': "TEXT NOT NULL DEFAULT ''",
      'email': "TEXT NOT NULL DEFAULT ''",
      'currency': "TEXT NOT NULL DEFAULT 'PKR'",
      'tax_enabled': 'INTEGER NOT NULL DEFAULT 0',
      'tax_rate': 'REAL NOT NULL DEFAULT 17.0',
      'kata_enabled': 'INTEGER NOT NULL DEFAULT 1',
      'receipt_enabled': 'INTEGER NOT NULL DEFAULT 1',
      'low_stock_alert': 'INTEGER NOT NULL DEFAULT 1',
      'low_stock_qty': 'INTEGER NOT NULL DEFAULT 5',
      'notify_low_stock': 'INTEGER NOT NULL DEFAULT 1',
      'notify_kata_due': 'INTEGER NOT NULL DEFAULT 1',
      'kata_due_days': 'INTEGER NOT NULL DEFAULT 30',
      'notify_daily': 'INTEGER NOT NULL DEFAULT 1',
      'theme_mode': "TEXT NOT NULL DEFAULT 'dark'",
      'pin_hash': "TEXT NOT NULL DEFAULT ''",
      'compact_mode': 'INTEGER NOT NULL DEFAULT 0',
      'store_type': "TEXT NOT NULL DEFAULT ''",
      'setup_done': 'INTEGER NOT NULL DEFAULT 0',
    };
    try {
      final info = await db.rawQuery('PRAGMA table_info(settings)');
      final have = info.map((r) => r['name'] as String).toSet();
      for (final e in wanted.entries) {
        if (!have.contains(e.key)) {
          try {
            await db.execute(
                'ALTER TABLE settings ADD COLUMN ${e.key} ${e.value}');
          } catch (_) {}
        }
      }
      await db.execute(
          "INSERT OR IGNORE INTO settings (id, business_name, currency, kata_enabled) "
          "VALUES (1, 'DukanPOS', 'PKR', 1)");
    } catch (_) {}
  }

  /// Shoe / clothes products carry article no., colour and size.
  /// Added on open so old databases get the columns without a version bump.
  Future<void> _healProductsTable(Database db) async {
    for (final col in const [
      'article',
      'color',
      'size',
      'brand',
      'gender',
      'sku',
      'article_code'
    ]) {
      try {
        await db.execute(
            "ALTER TABLE products ADD COLUMN $col TEXT NOT NULL DEFAULT ''");
      } catch (_) {/* already there */}
    }
    try {
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_products_variant ON products(article, color, size)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_products_article_code ON products(article_code)');
      // Extra barcodes that also find a product (old manufacturer / old
      // in-store barcodes kept after a product gets the new format).
      await db.execute('''
        CREATE TABLE IF NOT EXISTS barcode_aliases (
          barcode    TEXT PRIMARY KEY,
          product_id TEXT NOT NULL
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_barcode_alias_product ON barcode_aliases(product_id)');
    } catch (_) {}
    await _ensureReceivingTables(db);
  }

  /// Users + who-sold columns. Created on open so old databases get them too.
  /// Small pictures kept in the database (the shop logo), so every PC on a
  /// shop network prints the same one.
  Future<void> _ensureAssetTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_assets (
        key  TEXT PRIMARY KEY,
        data BLOB
      )
    ''');
    // Small text settings that every PC of a shop shares (price code, ...).
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_kv (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL DEFAULT ''
      )
    ''');
    await _ensureSpeedIndexes(db);
  }

  /// Indexes that keep the POS fast with a very large product list.
  /// Created on open (IF NOT EXISTS) so old databases get them too.
  Future<void> _ensureSpeedIndexes(Database db) async {
    const stmts = [
      'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode)',
      'CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id)',
      'CREATE INDEX IF NOT EXISTS idx_products_name ON products(name COLLATE NOCASE)',
      'CREATE INDEX IF NOT EXISTS idx_products_sku ON products(sku)',
      'CREATE INDEX IF NOT EXISTS idx_sale_items_product ON sale_items(product_id)',
      'CREATE INDEX IF NOT EXISTS idx_sale_items_sale ON sale_items(sale_id)',
      'CREATE INDEX IF NOT EXISTS idx_sales_created_at ON sales(created_at)',
    ];
    for (final sql in stmts) {
      try {
        await db.execute(sql);
      } catch (_) {/* column or table not there yet: harmless */}
    }
  }

  Future<void> _ensureAuthTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id TEXT PRIMARY KEY, name TEXT NOT NULL, username TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'salesman',
        password_salt TEXT NOT NULL DEFAULT '', password_hash TEXT NOT NULL DEFAULT '',
        permissions TEXT NOT NULL DEFAULT '',
        is_active INTEGER NOT NULL DEFAULT 1,
        recovery_salt TEXT NOT NULL DEFAULT '', recovery_hash TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL, last_login TEXT
      )
    ''');
    await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username ON users(username)');
    for (final col in const ['user_id', 'user_name']) {
      try {
        await db.execute(
            "ALTER TABLE sales ADD COLUMN $col TEXT NOT NULL DEFAULT ''");
      } catch (_) {/* already there */}
    }
  }

  /// Bulk stock receiving: receipt header, receipt lines (per carton) and a
  /// stock-movement history. Created on open, so old databases get them too.
  Future<void> _ensureReceivingTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_receipts (
        id TEXT PRIMARY KEY, receipt_no TEXT NOT NULL,
        supplier_id TEXT, supplier_name TEXT NOT NULL DEFAULT '',
        invoice_no TEXT NOT NULL DEFAULT '', receive_date TEXT NOT NULL,
        cartons INTEGER NOT NULL DEFAULT 0, warehouse TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '', total_pairs INTEGER NOT NULL DEFAULT 0,
        total_variants INTEGER NOT NULL DEFAULT 0,
        total_amount REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_receipt_items (
        id TEXT PRIMARY KEY, receipt_id TEXT NOT NULL,
        carton_no INTEGER NOT NULL DEFAULT 1, product_id TEXT NOT NULL,
        article TEXT NOT NULL DEFAULT '', brand TEXT NOT NULL DEFAULT '',
        name TEXT NOT NULL DEFAULT '', color TEXT NOT NULL DEFAULT '',
        size TEXT NOT NULL DEFAULT '', qty INTEGER NOT NULL DEFAULT 0,
        cost_price REAL NOT NULL DEFAULT 0, sale_price REAL NOT NULL DEFAULT 0,
        barcode TEXT NOT NULL DEFAULT '', sku TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_rcv_items_receipt ON stock_receipt_items(receipt_id)');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_movements (
        id TEXT PRIMARY KEY, product_id TEXT NOT NULL,
        type TEXT NOT NULL, qty_change REAL NOT NULL,
        qty_before REAL NOT NULL, qty_after REAL NOT NULL,
        ref_type TEXT NOT NULL DEFAULT '', ref_id TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_stock_mov_product ON stock_movements(product_id)');
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    _createTables(batch);
    await batch.commit(noResult: true);
    await _seedSettings(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute(
            "ALTER TABLE settings ADD COLUMN email TEXT NOT NULL DEFAULT ''");
      } catch (_) {}
    }
    if (oldVersion < 3) {
      try {
        await db.execute('ALTER TABLE sales RENAME TO sales_old');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS sales (
            id TEXT PRIMARY KEY, invoice_no TEXT NOT NULL UNIQUE,
            customer_id TEXT, subtotal REAL NOT NULL,
            discount_pct REAL NOT NULL DEFAULT 0,
            discount_amount REAL NOT NULL DEFAULT 0,
            tax_pct REAL NOT NULL DEFAULT 0, tax_amount REAL NOT NULL DEFAULT 0,
            total REAL NOT NULL, cash_received REAL NOT NULL DEFAULT 0,
            change_amount REAL NOT NULL DEFAULT 0,
            payment_method TEXT NOT NULL, note TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL,
            FOREIGN KEY (customer_id) REFERENCES customers(id)
          )
        ''');
        await db.execute('INSERT OR IGNORE INTO sales SELECT * FROM sales_old');
        await db.execute('DROP TABLE IF EXISTS sales_old');
      } catch (_) {}
    }
    if (oldVersion < 4) {
      try {
        await db.execute('ALTER TABLE products ADD COLUMN expiry_date TEXT');
      } catch (_) {}
      try {
        await db.execute(
            'ALTER TABLE customers ADD COLUMN kata_limit REAL NOT NULL DEFAULT 0');
      } catch (_) {}
    }
    if (oldVersion < 5) {
      // Handled by onOpen safely with IF NOT EXISTS
    }
    if (oldVersion < 6) {
      // purchase_orders + purchase_order_items — handled by onOpen
    }
    if (oldVersion < 7) {
      // Cost price captured on every sale line at the moment of sale, so
      // profit stays correct even if a product's cost changes later.
      try {
        await db.execute(
            'ALTER TABLE sale_items ADD COLUMN cost_price REAL NOT NULL DEFAULT 0');
      } catch (_) {}
      // Old rows have no saved cost — best effort: use the product's
      // CURRENT cost price (can't know the historical one).
      try {
        await db.execute('''
          UPDATE sale_items
          SET cost_price = COALESCE(
            (SELECT p.cost_price FROM products p WHERE p.id = sale_items.product_id), 0)
          WHERE cost_price = 0
        ''');
      } catch (_) {}
    }
  }

  void _createTables(Batch b) {
    b.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        id INTEGER PRIMARY KEY DEFAULT 1,
        business_name TEXT NOT NULL DEFAULT 'DukanPOS',
        owner_name TEXT NOT NULL DEFAULT '', phone TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '', tax_number TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL DEFAULT '', currency TEXT NOT NULL DEFAULT 'PKR',
        tax_enabled INTEGER NOT NULL DEFAULT 0, tax_rate REAL NOT NULL DEFAULT 17.0,
        kata_enabled INTEGER NOT NULL DEFAULT 1, receipt_enabled INTEGER NOT NULL DEFAULT 1,
        low_stock_alert INTEGER NOT NULL DEFAULT 1, low_stock_qty INTEGER NOT NULL DEFAULT 5,
        notify_low_stock INTEGER NOT NULL DEFAULT 1, notify_kata_due INTEGER NOT NULL DEFAULT 1,
        kata_due_days INTEGER NOT NULL DEFAULT 30, notify_daily INTEGER NOT NULL DEFAULT 1,
        theme_mode TEXT NOT NULL DEFAULT 'dark', pin_hash TEXT NOT NULL DEFAULT '',
        compact_mode INTEGER NOT NULL DEFAULT 0,
        store_type TEXT NOT NULL DEFAULT '', setup_done INTEGER NOT NULL DEFAULT 0
      )
    ''');
    b.execute('''
      CREATE TABLE IF NOT EXISTS categories (
        id TEXT PRIMARY KEY, name TEXT NOT NULL,
        emoji TEXT NOT NULL DEFAULT '📦', color TEXT NOT NULL DEFAULT '#4F6EF7',
        created_at TEXT NOT NULL
      )
    ''');
    b.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id TEXT PRIMARY KEY, name TEXT NOT NULL, category_id TEXT NOT NULL,
        price REAL NOT NULL, cost_price REAL NOT NULL DEFAULT 0,
        stock INTEGER NOT NULL DEFAULT 0, low_stock_alert INTEGER NOT NULL DEFAULT 5,
        emoji TEXT NOT NULL DEFAULT '📦', is_active INTEGER NOT NULL DEFAULT 1,
        barcode TEXT NOT NULL DEFAULT '', unit TEXT NOT NULL DEFAULT 'pcs',
        expiry_date TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
        article TEXT NOT NULL DEFAULT '', color TEXT NOT NULL DEFAULT '',
        size TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (category_id) REFERENCES categories(id)
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_products_barcode  ON products(barcode)');
    b.execute('''
      CREATE TABLE IF NOT EXISTS customers (
        id TEXT PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL,
        address TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '',
        kata_balance REAL NOT NULL DEFAULT 0, kata_limit REAL NOT NULL DEFAULT 0,
        total_spent REAL NOT NULL DEFAULT 0, total_visits INTEGER NOT NULL DEFAULT 0,
        joined_date TEXT NOT NULL, last_visit TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_customers_phone ON customers(phone)');
    b.execute('''
      CREATE TABLE IF NOT EXISTS sales (
        id TEXT PRIMARY KEY, invoice_no TEXT NOT NULL UNIQUE,
        customer_id TEXT, subtotal REAL NOT NULL,
        discount_pct REAL NOT NULL DEFAULT 0, discount_amount REAL NOT NULL DEFAULT 0,
        tax_pct REAL NOT NULL DEFAULT 0, tax_amount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL, cash_received REAL NOT NULL DEFAULT 0,
        change_amount REAL NOT NULL DEFAULT 0, payment_method TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_sales_customer   ON sales(customer_id)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_sales_created_at ON sales(created_at)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_sales_invoice    ON sales(invoice_no)');
    b.execute('''
      CREATE TABLE IF NOT EXISTS sale_items (
        id TEXT PRIMARY KEY, sale_id TEXT NOT NULL, product_id TEXT NOT NULL,
        product_name TEXT NOT NULL, unit_price REAL NOT NULL,
        quantity INTEGER NOT NULL, discount_pct REAL NOT NULL DEFAULT 0,
        subtotal REAL NOT NULL, cost_price REAL NOT NULL DEFAULT 0,
        FOREIGN KEY (sale_id)    REFERENCES sales(id)    ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products(id)
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_sale_items_sale    ON sale_items(sale_id)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_sale_items_product ON sale_items(product_id)');
    b.execute('''
      CREATE TABLE IF NOT EXISTS kata_payments (
        id TEXT PRIMARY KEY, customer_id TEXT NOT NULL, sale_id TEXT,
        amount REAL NOT NULL, payment_method TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '', type TEXT NOT NULL, created_at TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (sale_id)     REFERENCES sales(id)
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_kata_customer   ON kata_payments(customer_id)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_kata_created_at ON kata_payments(created_at)');
    b.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id TEXT PRIMARY KEY, title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '', category TEXT NOT NULL,
        amount REAL NOT NULL, date TEXT NOT NULL,
        recurrence TEXT NOT NULL DEFAULT 'none', paid_to TEXT NOT NULL DEFAULT '',
        payment_method TEXT NOT NULL DEFAULT 'Cash', is_paid INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_expenses_date     ON expenses(date)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_expenses_category ON expenses(category)');
    b.execute('''
      CREATE TABLE IF NOT EXISTS suppliers (
        id TEXT PRIMARY KEY, name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '', company TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '',
        balance REAL NOT NULL DEFAULT 0, total_billed REAL NOT NULL DEFAULT 0,
        total_paid REAL NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL
      )
    ''');
    b.execute('''
      CREATE TABLE IF NOT EXISTS supplier_payments (
        id TEXT PRIMARY KEY, supplier_id TEXT NOT NULL,
        amount REAL NOT NULL DEFAULT 0, type TEXT NOT NULL DEFAULT 'bill',
        payment_method TEXT NOT NULL DEFAULT '', reference TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL,
        FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_sup_pay_supplier ON supplier_payments(supplier_id)');
    b.execute('''
      CREATE TABLE IF NOT EXISTS product_suppliers (
        product_id TEXT NOT NULL, supplier_id TEXT NOT NULL,
        cost_price REAL NOT NULL DEFAULT 0, is_primary INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        PRIMARY KEY (product_id, supplier_id),
        FOREIGN KEY (product_id)  REFERENCES products(id)  ON DELETE CASCADE,
        FOREIGN KEY (supplier_id) REFERENCES suppliers(id) ON DELETE CASCADE
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_ps_product  ON product_suppliers(product_id)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_ps_supplier ON product_suppliers(supplier_id)');

    // ── NEW: purchase orders ────────────────────────────────────────────
    b.execute('''
      CREATE TABLE IF NOT EXISTS purchase_orders (
        id TEXT PRIMARY KEY, supplier_id TEXT NOT NULL,
        order_no TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending',
        total REAL NOT NULL DEFAULT 0, note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL, expected_at TEXT, received_at TEXT,
        FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_po_supplier ON purchase_orders(supplier_id)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_po_status   ON purchase_orders(status)');

    // ── NEW: purchase order items ───────────────────────────────────────
    b.execute('''
      CREATE TABLE IF NOT EXISTS purchase_order_items (
        id TEXT PRIMARY KEY, order_id TEXT NOT NULL,
        product_id TEXT NOT NULL, product_name TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'pcs',
        qty REAL NOT NULL DEFAULT 0, received_qty REAL NOT NULL DEFAULT 0,
        cost_price REAL NOT NULL DEFAULT 0, subtotal REAL NOT NULL DEFAULT 0,
        FOREIGN KEY (order_id)   REFERENCES purchase_orders(id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products(id)
      )
    ''');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_poi_order   ON purchase_order_items(order_id)');
    b.execute(
        'CREATE INDEX IF NOT EXISTS idx_poi_product ON purchase_order_items(product_id)');
    b.execute('''
    CREATE TABLE IF NOT EXISTS license_state (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      device_id TEXT NOT NULL,
      dukan_name TEXT NOT NULL DEFAULT '',
      phone TEXT NOT NULL DEFAULT '',
      registered INTEGER NOT NULL DEFAULT 0,
      activated_at TEXT,
      expires_at TEXT,
      last_seen_time TEXT,
      is_trial INTEGER NOT NULL DEFAULT 1
    )
  ''');
  }

  Future<void> _seedSettings(Database db) async {
    await db.insert('settings', {
      'id': 1,
      'business_name': 'DukanPOS',
      'currency': 'PKR',
      'kata_enabled': 1,
    });
  }

  static String? _fixedPath;

  /// Where the database file lives.
  ///
  /// On Windows / Mac / Linux the SQLite default is a folder relative to the
  /// program's *current directory* (inside the install folder, which may be
  /// read-only and is not stable). The database now lives in the user's
  /// application-data folder instead. An existing database at the old place
  /// is copied there once, so nothing is lost.
  Future<String> getDatabasePath() async {
    final known = _fixedPath;
    if (known != null) return known;
    final old = p.join(await getDatabasesPath(), _dbName);
    if (!(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      return _fixedPath = old; // phones: the normal location is fine
    }
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'database'));
    await dir.create(recursive: true);
    final fresh = p.join(dir.path, _dbName);
    if (!File(fresh).existsSync() && File(old).existsSync()) {
      for (final ext in ['', '-wal', '-shm']) {
        final f = File('$old$ext');
        if (f.existsSync()) await f.copy('$fresh$ext');
      }
    }
    return _fixedPath = fresh;
  }

  Future<void> close() async {
    final db = _db;
    if (db != null) {
      await db.close();
      _db = null;
    }
  }
}
