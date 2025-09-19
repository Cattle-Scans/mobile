import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_heatmap/flutter_map_heatmap.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BreedMapPage extends StatefulWidget {
  const BreedMapPage({super.key});

  @override
  State<BreedMapPage> createState() => _BreedMapPageState();
}

class _BreedMapPageState extends State<BreedMapPage> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> breedsData = [];
  List<String> allBreeds = ["All"];
  String selectedBreed = "All";
  String viewMode = "points"; // "points" | "heatmap"

  bool loading = true;
  String? error;

  // default center = India
  LatLng mapCenter = const LatLng(20.5937, 78.9629);

  @override
  void initState() {
    super.initState();
    _fetchConfirmedBreeds();
  }

  Future<void> _fetchConfirmedBreeds() async {
    try {
      final response = await supabase
          .from("confirmed_cattle_breeds")
          .select("""
            id,
            image_url,
            breeds(name),
            cattle_scans(location)
          """);

      final processed = <Map<String, dynamic>>[];
      final breedSet = <String>{};

      for (final row in response) {
        final loc = row["cattle_scans"]?["location"];
        final breedName = row["breeds"]?["name"];
        if (loc == null || breedName == null) continue;

        processed.add({
          "id": row["id"],
          "lat": loc["latitude"],
          "lng": loc["longitude"],
          "breed": breedName,
          "image_url": row["image_url"] ?? "",
        });
        breedSet.add(breedName);
      }

      setState(() {
        breedsData = processed;
        allBreeds = ["All", ...breedSet.toList()..sort()];
        loading = false;
      });
    } catch (e) {
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = selectedBreed == "All"
        ? breedsData
        : breedsData.where((b) => b["breed"] == selectedBreed).toList();

    final heatmapPoints = filtered
        .map((b) => WeightedLatLng(LatLng(b["lat"], b["lng"]), 1))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("🐄 Breed Map"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Map
          FlutterMap(
            options: MapOptions(
              initialCenter: mapCenter,
              initialZoom: 5,
            ),
            children: [
              TileLayer(
                urlTemplate:
                    "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png",
                subdomains: const ["a", "b", "c"],
              ),
              if (viewMode == "heatmap")
                HeatMapLayer(
                  heatMapDataSource:
                      InMemoryHeatMapDataSource(data: heatmapPoints),
                  heatMapOptions: HeatMapOptions(
                    minOpacity: 0.3,
                    radius: 30,
                  ),
                ),
              if (viewMode == "points")
                MarkerLayer(
                  markers: filtered
                      .map(
                        (b) => Marker(
                          point: LatLng(b["lat"], b["lng"]),
                          width: 50,
                          height: 50,
                          child: GestureDetector(
                            onTap: () => _showBreedPopup(context, b),
                            child: _buildPulseMarker(b["breed"]),
                          ),
                        ),
                      )
                      .toList(),
                ),
            ],
          ),

          if (loading)
            Container(
              color: Colors.white.withOpacity(0.7),
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),

          if (error != null)
            Positioned(
              top: 20,
              left: 20,
              right: 20,
              child: Card(
                color: Colors.red.shade100,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text("❌ Error: $error"),
                ),
              ),
            ),

          Positioned(
            top: 20,
            right: 20,
            child: _buildControlPanel(),
          ),
        ],
      ),
    );
  }

  // ---------------- UI ----------------
  Widget _buildControlPanel() {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white.withOpacity(0.9),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<String>(
              value: selectedBreed,
              items: allBreeds
                  .map((b) =>
                      DropdownMenuItem(value: b, child: Text(b.toString())))
                  .toList(),
              onChanged: (v) => setState(() => selectedBreed = v ?? "All"),
            ),
            const SizedBox(height: 10),
            ToggleButtons(
              isSelected: [viewMode == "points", viewMode == "heatmap"],
              onPressed: (i) =>
                  setState(() => viewMode = i == 0 ? "points" : "heatmap"),
              borderRadius: BorderRadius.circular(8),
              children: const [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text("Points"),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text("Heatmap"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPulseMarker(String breed) {
    final color = _getBreedColor(breed);
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: Colors.white, width: 2),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
              color: color.withOpacity(0.7), blurRadius: 6, spreadRadius: 2)
        ],
      ),
    );
  }

  Color _getBreedColor(String breed) {
    const colors = {
      "Gir": Colors.red,
      "Sahiwal": Colors.green,
      "Red Sindhi": Colors.orange,
      "Ongole": Colors.blue,
      "Murrah": Colors.purple,
    };
    return colors[breed] ?? Colors.grey;
  }

  void _showBreedPopup(BuildContext context, Map<String, dynamic> b) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(b["breed"]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if ((b["image_url"] as String).isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  b["image_url"],
                  height: 150,
                  fit: BoxFit.cover,
                ),
              ),
            const SizedBox(height: 12),
            Text("Location: ${b["lat"]}, ${b["lng"]}"),
          ],
        ),
        actions: [
          TextButton(
            child: const Text("Close"),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
