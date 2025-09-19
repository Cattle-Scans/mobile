import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> breeds = [];
  List<Map<String, dynamic>> filteredBreeds = [];
  bool loading = true;
  String search = "";

  // Filters - compulsory fields from your schema
  String species = "All"; // Cattle / Buffalo
  String status = "All"; // Indigenous / Purebred / Crossbreed / Composite
  String temperament = "All"; // Docile / Aggressive / Calm
  String conservation = "All"; // Commom / Rare / Endangered

  // UI
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    fetchBreeds();
  }

  Future<void> fetchBreeds() async {
    setState(() => loading = true);
    try {
      final response = await supabase.from("breeds").select().order('name');
      if (response == null) {
        throw Exception("No response from Supabase");
      }

      // Ensure typed maps
      final List<Map<String, dynamic>> list =
          (response as List).map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e as Map)).toList();

      setState(() {
        breeds = list;
        filteredBreeds = list;
        loading = false;
      });
    } catch (e, st) {
      debugPrint("Error fetching breeds: $e\n$st");
      setState(() {
        breeds = [];
        filteredBreeds = [];
        loading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to load breeds: $e")),
      );
    }
  }

  void applyFilters() {
    final q = search.trim().toLowerCase();

    setState(() {
      filteredBreeds = breeds.where((b) {
        // species filter
        if (species != "All" && (b['species']?.toString() ?? "") != species) {
          return false;
        }

        // status filter
        if (status != "All" && (b['status']?.toString() ?? "") != status) {
          return false;
        }

        // temperament filter
        if (temperament != "All" && (b['temperament']?.toString() ?? "") != temperament) {
          return false;
        }

        // conservation filter
        if (conservation != "All" && (b['conservation_status']?.toString() ?? "") != conservation) {
          return false;
        }

        // search filter (name)
        if (q.isNotEmpty && !(b['name']?.toString().toLowerCase().contains(q) ?? false)) {
          return false;
        }

        return true;
      }).toList();
    });
  }

  void resetFilters() {
    setState(() {
      species = "All";
      status = "All";
      temperament = "All";
      conservation = "All";
      search = "";
      filteredBreeds = List.from(breeds);
    });
  }

  // Helper for visually-friendly chips
  Widget _buildChoiceChip(String label, String current, VoidCallback onTap) {
    final bool selected = current == label;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: Colors.green.shade100,
      backgroundColor: Colors.grey.shade100,
      labelStyle: TextStyle(
        color: selected ? Colors.green.shade800 : Colors.grey.shade800,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }

  // Grid item
  Widget _buildBreedCard(Map<String, dynamic> b) {
    final String name = b['name']?.toString() ?? 'Unknown';
    final String speciesText = b['species']?.toString() ?? '-';
    final String statusText = b['status']?.toString() ?? '-';
    final String img = b['stock_img_url']?.toString() ?? "";

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BreedDetailPage(breed: b)),
        );
      },
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // image (lazy load + placeholder + error)
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: img.isEmpty
                    ? Container(
                        color: Colors.grey.shade100,
                        child: const Center(child: Icon(Icons.image_not_supported, size: 40, color: Colors.grey)),
                      )
                    : Image.network(
                        img,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            color: Colors.grey.shade50,
                            child: const Center(
                              child: SizedBox(
                                height: 32,
                                width: 32,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stack) {
                          return Container(
                            color: Colors.grey.shade50,
                            child: const Center(
                              child: Icon(Icons.broken_image, size: 40, color: Colors.grey),
                            ),
                          );
                        },
                      ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        speciesText,
                        style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        statusText,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // adaptive bottom padding to leave space for any floating button/navigation bar
    final extraBottomPad = MediaQuery.of(context).padding.bottom + 120.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text("🐄 Explore Breeds"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () => fetchBreeds(),
            icon: const Icon(Icons.refresh),
            tooltip: "Refresh",
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Search
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: TextField(
                    onChanged: (val) {
                      search = val;
                      applyFilters();
                    },
                    decoration: InputDecoration(
                      hintText: "Search breeds by name...",
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),

                // Filters toolbar (wrap)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        // Species dropdown
                        _buildSmallDropdown(
                          label: "Species",
                          value: species,
                          items: const ["All", "Cattle", "Buffalo"],
                          onChanged: (v) {
                            setState(() => species = v);
                            applyFilters();
                          },
                        ),
                        const SizedBox(width: 8),

                        // Status dropdown
                        _buildSmallDropdown(
                          label: "Status",
                          value: status,
                          items: const ["All", "Indigenous", "Purebred", "Crossbreed", "Composite"],
                          onChanged: (v) {
                            setState(() => status = v);
                            applyFilters();
                          },
                        ),
                        const SizedBox(width: 8),

                        // Temperament dropdown
                        _buildSmallDropdown(
                          label: "Temperament",
                          value: temperament,
                          items: const ["All", "Docile", "Aggressive", "Calm"],
                          onChanged: (v) {
                            setState(() => temperament = v);
                            applyFilters();
                          },
                        ),
                        const SizedBox(width: 8),

                        // Conservation dropdown
                        _buildSmallDropdown(
                          label: "Conservation",
                          value: conservation,
                          items: const ["All", "Commom", "Rare", "Endangered"],
                          onChanged: (v) {
                            setState(() => conservation = v);
                            applyFilters();
                          },
                        ),
                        const SizedBox(width: 12),

                        ElevatedButton.icon(
                          onPressed: () {
                            resetFilters();
                            applyFilters();
                          },
                          icon: const Icon(Icons.clear),
                          label: const Text("Reset"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey.shade200,
                            foregroundColor: Colors.black87,
                            elevation: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Grid
                Expanded(
                  child: filteredBreeds.isEmpty
                      ? const Center(child: Text("No results found...", style: TextStyle(fontSize: 16)))
                      : GridView.builder(
                          controller: _scrollController,
                          padding: EdgeInsets.fromLTRB(12, 0, 12, extraBottomPad),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.78,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          itemCount: filteredBreeds.length,
                          itemBuilder: (context, i) {
                            final b = filteredBreeds[i];
                            return _buildBreedCard(b);
                          },
                        ),
                ),
              ],
            ),
    );
  }

  // small dropdown widget used in filter toolbar
  Widget _buildSmallDropdown({
    required String label,
    required String value,
    required List<String> items,
    required void Function(String) onChanged,
  }) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          items: items.map((it) => DropdownMenuItem(value: it, child: Text(it))).toList(),
          onChanged: (v) => onChanged(v ?? items.first),
          hint: Text(label),
          style: const TextStyle(color: Colors.black87),
          dropdownColor: Colors.white,
        ),
      ),
    );
  }
}

class BreedDetailPage extends StatelessWidget {
  final Map<String, dynamic> breed;
  const BreedDetailPage({super.key, required this.breed});

  @override
  Widget build(BuildContext context) {
    final images = <String>[
      if ((breed['stock_img_url'] ?? "") != "") breed['stock_img_url'].toString(),
      // fallback sample images (replace with real storage urls if available)
      "https://placekitten.com/800/450",
      "https://placekitten.com/801/450",
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(breed['name'] ?? "Breed"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 260,
            child: PageView.builder(
              itemCount: images.length,
              itemBuilder: (context, idx) {
                final url = images[idx];
                if (url.isEmpty) {
                  return Container(
                    color: Colors.grey.shade100,
                    child: const Center(child: Icon(Icons.image_not_supported, size: 56, color: Colors.grey)),
                  );
                }
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        color: Colors.grey.shade100,
                        child: const Center(
                          child: SizedBox(width: 36, height: 36, child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stack) {
                      return Container(
                        color: Colors.grey.shade100,
                        child: const Center(child: Icon(Icons.broken_image, size: 56, color: Colors.grey)),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Text(breed['name'] ?? '', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(breed['description'] ?? "No description provided."),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _infoTile("Species", breed['species'] ?? "-"),
              _infoTile("Status", breed['status'] ?? "-"),
              _infoTile("Temperament", breed['temperament'] ?? "-"),
              _infoTile("Conservation", breed['conservation_status'] ?? "-"),
            ],
          ),
          const SizedBox(height: 16),
          Text("Origin: ${breed['origin'] ?? 'Unknown'}"),
          const SizedBox(height: 8),
          Text("Adaptability: ${breed['adaptability'] ?? 'N/A'}"),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _statTile("Milk Yield (min)", breed['avg_milk_yield_min']?.toString() ?? "-")),
              const SizedBox(width: 12),
              Expanded(child: _statTile("Milk Yield (max)", breed['avg_milk_yield_max']?.toString() ?? "-")),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _statTile("Weight (min)", breed['avg_body_weight_min']?.toString() ?? "-")),
              const SizedBox(width: 12),
              Expanded(child: _statTile("Weight (max)", breed['avg_body_weight_max']?.toString() ?? "-")),
            ],
          ),
          const SizedBox(height: 48), // extra bottom space so UI doesn't get overlapped by floating buttons
        ],
      ),
    );
  }

  Widget _infoTile(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ]),
    );
  }

  Widget _statTile(String title, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.white, boxShadow: [
        BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 2))
      ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ]),
    );
  }
}
