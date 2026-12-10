// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SuperComicsApp());
}

/// Root Application Widget
class SuperComicsApp extends StatelessWidget {
  const SuperComicsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SuperComicsApp',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD32F2F),
          brightness: Brightness.light,
          primary: const Color(0xFFD32F2F),
          secondary: const Color(0xFF1976D2),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 2,
          backgroundColor: Color(0xFFD32F2F),
          foregroundColor: Colors.white,
          titleTextStyle: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
            color: Colors.white,
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
          fillColor: Colors.grey.shade50,
        ),
      ),
      home: const MainNavigationScreen(),
    );
  }
}

// ============================================================================
// DATA MODEL
// ============================================================================

class Superhero {
  final String id;
  final String name;
  final String gender;
  final String intelligence;
  final String imageUrl;

  Superhero({
    required this.id,
    required this.name,
    required this.gender,
    required this.intelligence,
    required this.imageUrl,
  });

  factory Superhero.fromJson(Map<String, dynamic> json) {
    final appearance = json['appearance'] as Map<String, dynamic>?;
    final powerstats = json['powerstats'] as Map<String, dynamic>?;
    final image = json['image'] as Map<String, dynamic>?;

    return Superhero(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown',
      gender: appearance?['gender']?.toString() ?? 'Unknown',
      intelligence: powerstats?['intelligence']?.toString() ?? 'N/A',
      imageUrl: image?['url']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'gender': gender,
      'intelligence': intelligence,
      'imageUrl': imageUrl,
    };
  }

  factory Superhero.fromMap(Map<String, dynamic> map) {
    return Superhero(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Unknown',
      gender: map['gender']?.toString() ?? 'Unknown',
      intelligence: map['intelligence']?.toString() ?? 'N/A',
      imageUrl: map['imageUrl']?.toString() ?? '',
    );
  }
}

// ============================================================================
// SQLITE DATABASE HELPER
// ============================================================================

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database?> get database async {
    if (_database != null) return _database;
    try {
      _database = await _initDB('superheroes.db');
      return _database;
    } catch (_) {
      return null;
    }
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE favorites (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        gender TEXT NOT NULL,
        intelligence TEXT NOT NULL,
        imageUrl TEXT NOT NULL
      )
    ''');
  }

  Future<int> insertFavorite(Superhero hero) async {
    try {
      final db = await instance.database;
      if (db == null) return 0;
      return await db.insert(
        'favorites',
        hero.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {
      return 0;
    }
  }

  Future<int> deleteFavorite(String id) async {
    try {
      final db = await instance.database;
      if (db == null) return 0;
      return await db.delete(
        'favorites',
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (_) {
      return 0;
    }
  }

  Future<List<Superhero>> getFavorites() async {
    try {
      final db = await instance.database;
      if (db == null) return [];
      final result = await db.query('favorites');
      return result.map((map) => Superhero.fromMap(map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> isFavorite(String id) async {
    try {
      final db = await instance.database;
      if (db == null) return false;
      final result = await db.query(
        'favorites',
        where: 'id = ?',
        whereArgs: [id],
      );
      return result.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

// ============================================================================
// SHARED PREFERENCES HELPER
// ============================================================================

class PreferencesHelper {
  static const String _keyLastSearchCount = 'last_search_count';

  static Future<void> saveLastSearchCount(int count) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyLastSearchCount, count);
    } catch (_) {}
  }

  static Future<int?> getLastSearchCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.containsKey(_keyLastSearchCount)
          ? prefs.getInt(_keyLastSearchCount)
          : null;
    } catch (_) {
      return null;
    }
  }
}

// ============================================================================
// API SERVICE
// ============================================================================

class SuperheroService {
  static const List<String> _tokens = [
    '10157703717092094',
    '7019859888057850',
    '595812947742582',
  ];

  static Future<List<Superhero>> searchByName(String name) async {
    if (name.trim().isEmpty) return [];

    for (final token in _tokens) {
      final url = Uri.parse(
          'https://superheroapi.com/api/$token/search/${Uri.encodeComponent(name.trim())}');
      try {
        final response =
            await http.get(url).timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['response'] == 'success' && data['results'] != null) {
            final List results = data['results'];
            return results.map((e) => Superhero.fromJson(e)).toList();
          } else {
            return [];
          }
        }
      } catch (_) {
        continue;
      }
    }
    return [];
  }
}

// ============================================================================
// MAIN NAVIGATION SCREEN (BottomNavigationBar + IndexedStack)
// ============================================================================

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  void _navigateToTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      HomeScreen(
        onNavigateToSearch: () => _navigateToTab(1),
        onNavigateToFavorites: () => _navigateToTab(2),
      ),
      const SearchScreen(),
      const FavoritesScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _navigateToTab,
        selectedItemColor: const Color(0xFFD32F2F),
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Inicio',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Buscar',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite),
            label: 'Favoritos',
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// VISTA 1: HOME SCREEN
// ============================================================================

class HomeScreen extends StatelessWidget {
  final VoidCallback onNavigateToSearch;
  final VoidCallback onNavigateToFavorites;

  const HomeScreen({
    super.key,
    required this.onNavigateToSearch,
    required this.onNavigateToFavorites,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SuperComicsApp'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            // Comic Banner Image
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                'https://cdn.pixabay.com/photo/2020/07/02/04/31/comic-5361668_1280.png',
                height: 220,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.auto_awesome,
                            size: 80, color: Color(0xFFD32F2F)),
                        SizedBox(height: 10),
                        Text(
                          'Universo DC & Marvel',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD32F2F),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              '¡Bienvenido a SuperComicsApp!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFF212121),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Explora la base de datos de superhéroes del universo cómic, realiza búsquedas detalladas y guarda tus personajes favoritos.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 32),
            // Button 1
            ElevatedButton.icon(
              onPressed: onNavigateToSearch,
              icon: const Icon(Icons.search, size: 24),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'Consulta de SuperHéroe por nombre',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD32F2F),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Button 2
            OutlinedButton.icon(
              onPressed: onNavigateToFavorites,
              icon: const Icon(Icons.favorite,
                  size: 24, color: Color(0xFFD32F2F)),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'Listado de SuperHéroes Favoritos',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD32F2F),
                  ),
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFD32F2F), width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// VISTA 2: CONSULTA DE SUPERHÉROE (SEARCH SCREEN)
// ============================================================================

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Superhero> _searchResults = [];
  Set<String> _favoriteIds = {};
  bool _isLoading = false;
  int? _lastSearchCount;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final count = await PreferencesHelper.getLastSearchCount();
    final favorites = await DatabaseHelper.instance.getFavorites();
    if (mounted) {
      setState(() {
        _lastSearchCount = count;
        _favoriteIds = favorites.map((e) => e.id).toSet();
      });
    }
  }

  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    final results = await SuperheroService.searchByName(query);
    final count = results.length;

    // Save search results count into SharedPreferences
    await PreferencesHelper.saveLastSearchCount(count);

    // Refresh favorites set
    final favorites = await DatabaseHelper.instance.getFavorites();

    if (mounted) {
      setState(() {
        _searchResults = results;
        _lastSearchCount = count;
        _favoriteIds = favorites.map((e) => e.id).toSet();
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleFavorite(Superhero hero) async {
    final isFav = _favoriteIds.contains(hero.id);
    if (isFav) {
      await DatabaseHelper.instance.deleteFavorite(hero.id);
      if (mounted) {
        setState(() {
          _favoriteIds.remove(hero.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${hero.name} eliminado de favoritos'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } else {
      await DatabaseHelper.instance.insertFavorite(hero);
      if (mounted) {
        setState(() {
          _favoriteIds.add(hero.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${hero.name} agregado a favoritos'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Consulta de SuperHéroe'),
      ),
      body: Column(
        children: [
          // Header displaying SharedPreferences stored query count
          Container(
            width: double.infinity,
            color: Colors.red.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.storage, color: Color(0xFFD32F2F)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _lastSearchCount == null
                        ? 'Última consulta: Sin búsquedas anteriores'
                        : 'Última consulta realizada: $_lastSearchCount elemento(s) encontrado(s)',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFD32F2F),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      labelText: 'Nombre del SuperHéroe',
                      hintText: 'Ej. Batman, Superman, Spider-man...',
                      prefixIcon: const Icon(Icons.person_search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                    onChanged: (text) => setState(() {}),
                    onSubmitted: (_) => _performSearch(),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  onPressed: _performSearch,
                  icon: const Icon(Icons.search),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFD32F2F),
                    padding: const EdgeInsets.all(16),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Color(0xFFD32F2F)),
                        SizedBox(height: 12),
                        Text('Buscando en la base de datos de cómics...'),
                      ],
                    ),
                  )
                : _searchResults.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.search_off,
                                size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              _searchController.text.isEmpty
                                  ? 'Ingrese un nombre para consultar'
                                  : 'No se encontraron resultados',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final hero = _searchResults[index];
                          final isFav = _favoriteIds.contains(hero.id);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Row(
                                children: [
                                  // Superhero Image
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      hero.imageUrl,
                                      width: 70,
                                      height: 70,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        width: 70,
                                        height: 70,
                                        color: Colors.grey.shade200,
                                        child: const Icon(
                                          Icons.person,
                                          size: 40,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  // Hero Details
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hero.name,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.wc,
                                                size: 16, color: Colors.blue),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Género: ${hero.gender}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            const Icon(Icons.psychology,
                                                size: 16, color: Colors.amber),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Inteligencia: ${hero.intelligence}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Favorite Icon Button
                                  IconButton(
                                    icon: Icon(
                                      isFav
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color: isFav ? Colors.red : Colors.grey,
                                      size: 30,
                                    ),
                                    onPressed: () => _toggleFavorite(hero),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// VISTA 3: LISTADO DE SUPERHÉROES FAVORITOS (FAVORITES SCREEN)
// ============================================================================

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<Superhero> _favoriteHeroes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    setState(() {
      _isLoading = true;
    });
    final favorites = await DatabaseHelper.instance.getFavorites();
    if (mounted) {
      setState(() {
        _favoriteHeroes = favorites;
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteFavorite(Superhero hero) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar de Favoritos'),
        content: Text('¿Desea eliminar a "${hero.name}" de sus favoritos local?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteFavorite(hero.id);
      await _loadFavorites();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${hero.name} eliminado de la base de datos'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SuperHéroes Favoritos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadFavorites,
            tooltip: 'Actualizar lista',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFD32F2F)),
            )
          : _favoriteHeroes.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.favorite_border,
                          size: 70, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        'No hay superhéroes guardados en favoritos',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Agregue héroes desde la pantalla de consulta.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _favoriteHeroes.length,
                  itemBuilder: (context, index) {
                    final hero = _favoriteHeroes[index];

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(
                                hero.imageUrl,
                                width: 70,
                                height: 70,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Container(
                                  width: 70,
                                  height: 70,
                                  color: Colors.grey.shade200,
                                  child: const Icon(
                                    Icons.person,
                                    size: 40,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hero.name,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.wc,
                                          size: 16, color: Colors.blue),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Género: ${hero.gender}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      const Icon(Icons.psychology,
                                          size: 16, color: Colors.amber),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Inteligencia: ${hero.intelligence}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete,
                                color: Colors.red,
                                size: 28,
                              ),
                              onPressed: () => _deleteFavorite(hero),
                              tooltip: 'Eliminar de favoritos',
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
